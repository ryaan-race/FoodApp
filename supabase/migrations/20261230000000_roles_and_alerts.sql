-- Phase 5: staff limited to orders, safer team and order rules, order alerts.
-- Safe to run more than once. It also contains everything that
-- crm-admin-upgrades.sql had, so that file is not needed any more.

-- 1. Kitchen staff handle orders only ---------------------------------------

-- private.is_admin() stays "anyone on the team" and guards the order board.
-- Everything else needs a manager: the owner (Super Admin) or an admin.
create or replace function private.is_manager() returns boolean
language sql stable security definer set search_path = ''
as $$
  select coalesce((select auth.jwt()) ->> 'aal', '') = 'aal2'
    and exists (
      select 1 from public.admin_users
      where user_id = (select auth.uid()) and role in ('owner', 'admin')
    );
$$;

revoke all on function private.is_manager() from public;
grant execute on function private.is_manager() to authenticated;

alter policy "Read own profile, admins read all" on public.profiles
  using (id = (select auth.uid()) or (select private.is_manager()));
alter policy "Admins update kitchen settings" on public.kitchen_settings
  using ((select private.is_manager())) with check ((select private.is_manager()));
alter policy "Admins manage categories" on public.categories
  using ((select private.is_manager())) with check ((select private.is_manager()));
alter policy "Admins manage dishes" on public.dishes
  using ((select private.is_manager())) with check ((select private.is_manager()));
alter policy "Admins add menu photos" on storage.objects
  with check (bucket_id = 'menu' and (select private.is_manager()));
alter policy "Admins replace menu photos" on storage.objects
  using (bucket_id = 'menu' and (select private.is_manager()));
alter policy "Admins remove menu photos" on storage.objects
  using (bucket_id = 'menu' and (select private.is_manager()));

create or replace function public.admin_members()
returns table (user_id uuid, email text, full_name text, role text, mfa_enabled boolean, created_at timestamptz)
language sql stable security definer set search_path = ''
as $$
  select a.user_id, u.email, p.full_name, a.role,
         exists (select 1 from auth.mfa_factors f where f.user_id = a.user_id and f.status = 'verified'),
         a.created_at
  from public.admin_users a
  join auth.users u on u.id = a.user_id
  left join public.profiles p on p.id = a.user_id
  where (select private.is_manager())
  order by case a.role when 'owner' then 0 when 'admin' then 1 else 2 end, a.created_at;
$$;

-- 2. Team management --------------------------------------------------------

-- Adding someone who is already a Super Admin used to demote them, which could
-- lock the last owner out.
create or replace function public.add_admin(p_email text, p_role text default 'staff')
returns void language plpgsql security definer set search_path = ''
as $$
declare target uuid;
begin
  if not (select private.is_owner()) then
    raise exception 'Only the owner can add team members' using errcode = '42501';
  end if;
  if p_role is null or p_role not in ('admin', 'staff') then
    raise exception 'Role must be admin or staff';
  end if;
  select id into target from auth.users where lower(email) = lower(trim(p_email));
  if target is null then
    raise exception 'No account with that email yet. Create their login first in Supabase (Authentication, Add user), then add them here.';
  end if;
  insert into public.admin_users as a (user_id, role) values (target, p_role)
    on conflict (user_id) do update set role = excluded.role where a.role <> 'owner';
  if not found then
    raise exception 'That person is already a Super Admin';
  end if;
end $$;

create or replace function public.grant_super_admin(p_user uuid)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if not (select private.is_owner()) then
    raise exception 'Only a Super Admin can do this' using errcode = '42501';
  end if;
  update public.admin_users set role = 'owner' where user_id = p_user;
  if not found then
    raise exception 'That person is not a team member';
  end if;
end $$;

create or replace function public.revoke_super_admin(p_user uuid)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if not (select private.is_owner()) then
    raise exception 'Only a Super Admin can do this' using errcode = '42501';
  end if;
  -- Lock the owners so two of them cannot step each other down at once.
  perform 1 from public.admin_users where role = 'owner' order by user_id for update;
  if (select count(*) from public.admin_users where role = 'owner') <= 1 then
    raise exception 'There must always be at least one Super Admin';
  end if;
  update public.admin_users set role = 'admin' where user_id = p_user and role = 'owner';
end $$;

-- For someone who lost their phone: they set up 2FA again at the next sign-in.
create or replace function public.reset_member_mfa(p_user uuid)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if not (select private.is_owner()) then
    raise exception 'Only a Super Admin can reset 2FA' using errcode = '42501';
  end if;
  -- Team members only, never a customer's account.
  if not exists (select 1 from public.admin_users where user_id = p_user) then
    raise exception 'That person is not a team member';
  end if;
  delete from auth.mfa_factors where user_id = p_user;
end $$;

revoke all on function public.grant_super_admin(uuid), public.revoke_super_admin(uuid),
  public.reset_member_mfa(uuid) from public;
grant execute on function public.grant_super_admin(uuid), public.revoke_super_admin(uuid),
  public.reset_member_mfa(uuid) to authenticated;

-- 3. Orders move one step at a time -----------------------------------------

create or replace function public.set_order_status(order_id uuid, new_status text) returns public.orders
language plpgsql security definer set search_path = ''
as $$
declare
  result public.orders;
  allowed text[];
begin
  if not (select private.is_admin()) then
    raise exception 'Only an admin can change an order.' using errcode = 'P0021';
  end if;
  if new_status is null
     or new_status not in ('accepted', 'preparing', 'ready', 'out_for_delivery', 'delivered', 'rejected', 'cancelled') then
    raise exception 'Unknown status %.', new_status using errcode = 'P0022';
  end if;
  select * into result from public.orders where id = order_id for update;
  if result.id is null then
    raise exception 'That order was not found.' using errcode = 'P0023';
  end if;
  -- The same button pressed twice, or on two screens, is not a mistake.
  if result.status = new_status then
    return result;
  end if;
  allowed := case result.status
    when 'placed' then array['accepted', 'rejected']
    when 'accepted' then array['preparing', 'cancelled']
    when 'preparing' then array['ready', 'cancelled']
    when 'ready' then array[case when result.fulfilment = 'delivery' then 'out_for_delivery' else 'delivered' end, 'cancelled']
    when 'out_for_delivery' then array['delivered', 'cancelled']
    else array[]::text[]
  end;
  if new_status <> all (allowed) then
    raise exception 'This order is already "%" and cannot change to "%".',
      replace(result.status, '_', ' '), replace(new_status, '_', ' ') using errcode = 'P0024';
  end if;
  update public.orders set status = new_status where id = order_id returning * into result;
  return result;
end;
$$;

-- 4. New-order alerts on Telegram -------------------------------------------

-- pg_net sends web requests in the background, after the order is saved.
do $$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_net') then
    create extension if not exists pg_net with schema extensions;
  end if;
end $$;

-- At most one row. No API role can read it: it holds the bot's password.
create table if not exists private.order_alerts (
  id boolean primary key default true check (id),
  bot_token text,
  chat_id text,
  chat_name text,
  -- A new connection stays here until the owner's code arrives, so a failed
  -- attempt never breaks alerts that already work.
  pending_token text,
  pending_code text,
  pending_request bigint,
  last_request bigint
);
alter table private.order_alerts enable row level security;
revoke all on private.order_alerts from public, anon, authenticated;

create or replace function private.send_order_alert(message text) returns void
language plpgsql security definer set search_path = ''
as $$
declare
  config private.order_alerts;
  request bigint;
begin
  select * into config from private.order_alerts where id;
  if config.chat_id is null then return; end if;
  request := net.http_post(
    url := 'https://api.telegram.org/bot' || config.bot_token || '/sendMessage',
    body := jsonb_build_object('chat_id', config.chat_id, 'text', left(message, 4000)),
    timeout_milliseconds := 10000
  );
  update private.order_alerts set last_request = request where id;
end $$;

-- Leaves out the customer's name, phone and address: those stay in the CRM.
create or replace function private.alert_new_order() returns trigger
language plpgsql security definer set search_path = ''
as $$
declare dishes text;
begin
  if tg_op = 'UPDATE' then
    perform private.send_order_alert('❌ Order #' || new.code || ' was cancelled by the customer.');
    return null;
  end if;
  select string_agg(quantity || ' × ' || name, E'\n' order by name) into dishes
    from public.order_items where order_id = new.id;
  perform private.send_order_alert(
    '🔔 New order #' || new.code || E'\n' || coalesce(dishes, '') || E'\n'
    || 'Total ₹' || to_char(new.total_paise / 100.0, 'FM99999990.00')
    || ' · ' || case new.fulfilment when 'delivery' then 'Delivery' else 'Pickup' end
    || ' · ' || case new.payment_method when 'upi' then 'UPI (check it arrived)' else 'Cash' end
    || E'\nOpen the CRM to accept it.');
  return null;
exception when others then
  -- An alert problem must never stop a customer's order.
  raise warning 'Order alert not sent: %', sqlerrm;
  return null;
end $$;

-- Deferred to the end of the transaction, when the order's dishes are saved too.
drop trigger if exists orders_alert_new on public.orders;
create constraint trigger orders_alert_new after insert on public.orders
  deferrable initially deferred
  for each row execute function private.alert_new_order();

drop trigger if exists orders_alert_cancelled on public.orders;
create trigger orders_alert_cancelled after update of status on public.orders
  for each row when (old.status = 'placed' and new.status = 'cancelled')
  execute function private.alert_new_order();

-- Step 1: keep the bot token and hand back a code to send to the bot. The code
-- proves the chat is the owner's: anyone can find and message a Telegram bot.
create or replace function public.start_order_alerts(p_token text) returns text
language plpgsql security definer set search_path = ''
as $$
declare code text := 'HK-' || upper(left(replace(gen_random_uuid()::text, '-', ''), 8));
begin
  if not (select private.is_owner()) then
    raise exception 'Only a Super Admin can set up alerts' using errcode = '42501';
  end if;
  if to_regnamespace('net') is null then
    raise exception 'Turn on the pg_net extension in Supabase first (Database, Extensions)';
  end if;
  if p_token is null or trim(p_token) !~ '^[0-9]{5,15}:[A-Za-z0-9_-]{30,80}$' then
    raise exception 'That does not look like a bot token. Copy the whole line BotFather gave you.';
  end if;
  insert into private.order_alerts as a (id, pending_token, pending_code) values (true, trim(p_token), code)
    on conflict (id) do update set pending_token = excluded.pending_token,
      pending_code = excluded.pending_code, pending_request = null;
  return code;
end $$;

-- Step 2: ask Telegram for the bot's messages. The answer arrives in the background.
create or replace function public.check_order_alerts() returns void
language plpgsql security definer set search_path = ''
as $$
declare config private.order_alerts;
begin
  if not (select private.is_owner()) then
    raise exception 'Only a Super Admin can set up alerts' using errcode = '42501';
  end if;
  select * into config from private.order_alerts where id;
  if config.pending_token is null then
    raise exception 'Enter the bot token first';
  end if;
  update private.order_alerts set pending_request = net.http_get(
    url := 'https://api.telegram.org/bot' || config.pending_token || '/getUpdates?offset=-50',
    timeout_milliseconds := 10000
  ) where id;
end $$;

-- Step 3: 'waiting', 'connected', 'no_message', 'bad_token' or 'failed'.
create or replace function public.finish_order_alerts() returns text
language plpgsql security definer set search_path = ''
as $$
declare
  config private.order_alerts;
  reply record;
  chat jsonb;
begin
  if not (select private.is_owner()) then
    raise exception 'Only a Super Admin can set up alerts' using errcode = '42501';
  end if;
  select * into config from private.order_alerts where id for update;
  if config.pending_request is null then
    return case when config.chat_id is not null and config.pending_token is null then 'connected' else 'failed' end;
  end if;
  select status_code, content into reply from net._http_response where id = config.pending_request;
  if not found then return 'waiting'; end if;
  if reply.status_code in (401, 404) then return 'bad_token'; end if;
  if reply.status_code is distinct from 200 then return 'failed'; end if;

  select u -> 'message' -> 'chat' into chat
    from jsonb_array_elements(reply.content::jsonb -> 'result') u
    where upper(u -> 'message' ->> 'text') like '%' || config.pending_code || '%'
    order by (u ->> 'update_id')::bigint desc limit 1;
  if chat is null then return 'no_message'; end if;

  update private.order_alerts set
    bot_token = pending_token, chat_id = chat ->> 'id',
    chat_name = coalesce(chat ->> 'title', chat ->> 'first_name', 'Telegram'),
    pending_token = null, pending_code = null, pending_request = null
  where id;
  perform private.send_order_alert('✅ Order alerts are on. New orders will appear here.');
  return 'connected';
end $$;

create or replace function public.order_alerts_status()
returns table (connected boolean, chat_name text, last_failed boolean)
language plpgsql stable security definer set search_path = ''
as $$
declare
  config private.order_alerts;
  failed boolean := false;
begin
  if not (select private.is_owner()) then
    raise exception 'Only a Super Admin can see alerts' using errcode = '42501';
  end if;
  select * into config from private.order_alerts where id;
  if config.last_request is not null and to_regnamespace('net') is not null then
    select r.status_code is distinct from 200 into failed from net._http_response r where r.id = config.last_request;
  end if;
  return query select config.chat_id is not null, config.chat_name, coalesce(failed, false);
end $$;

create or replace function public.test_order_alerts() returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not (select private.is_owner()) then
    raise exception 'Only a Super Admin can test alerts' using errcode = '42501';
  end if;
  perform private.send_order_alert('🧪 Test alert from your kitchen CRM.');
end $$;

create or replace function public.stop_order_alerts() returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not (select private.is_owner()) then
    raise exception 'Only a Super Admin can turn off alerts' using errcode = '42501';
  end if;
  delete from private.order_alerts where id;
end $$;

revoke all on function private.send_order_alert(text), private.alert_new_order() from public;
revoke all on function public.start_order_alerts(text), public.check_order_alerts(), public.finish_order_alerts(),
  public.order_alerts_status(), public.test_order_alerts(), public.stop_order_alerts() from public;
grant execute on function public.start_order_alerts(text), public.check_order_alerts(), public.finish_order_alerts(),
  public.order_alerts_status(), public.test_order_alerts(), public.stop_order_alerts() to authenticated;
