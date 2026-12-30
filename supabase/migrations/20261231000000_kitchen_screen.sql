-- Phase 6: 2FA per person, cook times and ticking off dishes.
-- Safe to run more than once. Run staff-and-alerts.sql first.

-- 1. 2FA can be switched on or off for each team member ---------------------
-- On for everyone until a Super Admin turns it off.

alter table public.admin_users add column if not exists mfa_required boolean not null default true;

create or replace function private.is_admin() returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.admin_users
    where user_id = (select auth.uid())
      and (not mfa_required or coalesce((select auth.jwt()) ->> 'aal', '') = 'aal2')
  );
$$;

create or replace function private.is_manager() returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.admin_users
    where user_id = (select auth.uid()) and role in ('owner', 'admin')
      and (not mfa_required or coalesce((select auth.jwt()) ->> 'aal', '') = 'aal2')
  );
$$;

create or replace function private.is_owner() returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.admin_users
    where user_id = (select auth.uid()) and role = 'owner'
      and (not mfa_required or coalesce((select auth.jwt()) ->> 'aal', '') = 'aal2')
  );
$$;

create or replace function public.set_member_mfa(p_user uuid, p_required boolean)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if not (select private.is_owner()) then
    raise exception 'Only a Super Admin can change 2FA' using errcode = '42501';
  end if;
  if p_required is null then
    raise exception 'Choose on or off';
  end if;
  update public.admin_users set mfa_required = p_required where user_id = p_user;
  if not found then
    raise exception 'That person is not a team member';
  end if;
end $$;

-- For a lost phone or a shared computer. Supabase lets an already open page
-- run until its current pass ends, usually within an hour.
create or replace function public.sign_out_member(p_user uuid)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if not (select private.is_owner()) then
    raise exception 'Only a Super Admin can sign someone out' using errcode = '42501';
  end if;
  if not exists (select 1 from public.admin_users where user_id = p_user) then
    raise exception 'That person is not a team member';
  end if;
  delete from auth.sessions where user_id = p_user;
end $$;

-- New columns need a new function.
drop function if exists public.admin_members();
create function public.admin_members()
returns table (user_id uuid, email text, full_name text, role text, mfa_enabled boolean,
  created_at timestamptz, mfa_required boolean, last_sign_in_at timestamptz)
language sql stable security definer set search_path = ''
as $$
  select a.user_id, u.email, p.full_name, a.role,
         exists (select 1 from auth.mfa_factors f where f.user_id = a.user_id and f.status = 'verified'),
         a.created_at, a.mfa_required, u.last_sign_in_at
  from public.admin_users a
  join auth.users u on u.id = a.user_id
  left join public.profiles p on p.id = a.user_id
  where (select private.is_manager())
  order by case a.role when 'owner' then 0 when 'admin' then 1 else 2 end, a.created_at;
$$;

revoke all on function public.set_member_mfa(uuid, boolean), public.sign_out_member(uuid),
  public.admin_members() from public;
grant execute on function public.set_member_mfa(uuid, boolean), public.sign_out_member(uuid),
  public.admin_members() to authenticated;

-- 2. Cook times -------------------------------------------------------------

alter table public.orders add column if not exists ready_by timestamptz;

-- One tap: the order is accepted, promised for a time, and on the stove.
create or replace function public.accept_order(order_id uuid, minutes integer) returns public.orders
language plpgsql security definer set search_path = ''
as $$
declare result public.orders;
begin
  if not (select private.is_admin()) then
    raise exception 'Only an admin can change an order.' using errcode = 'P0021';
  end if;
  if minutes is null or minutes not between 5 and 180 then
    raise exception 'Choose a cook time from 5 to 180 minutes.' using errcode = 'P0025';
  end if;
  select * into result from public.orders where id = order_id for update;
  -- A second tap keeps the time the customer was already promised.
  if result.status = 'preparing' then return result; end if;
  perform public.set_order_status(order_id, 'accepted');
  update public.orders set ready_by = coalesce(ready_by, now() + make_interval(mins => minutes)) where id = order_id;
  return public.set_order_status(order_id, 'preparing');
end $$;

-- 3. Ticking off dishes -----------------------------------------------------

alter table public.order_items add column if not exists is_done boolean not null default false;

create or replace function public.set_item_done(item_id uuid, done boolean) returns void
language plpgsql security definer set search_path = ''
as $$
declare parent uuid;
begin
  if not (select private.is_admin()) then
    raise exception 'Only an admin can change an order.' using errcode = 'P0021';
  end if;
  update public.order_items set is_done = coalesce(done, false) where id = item_id returning order_id into parent;
  if parent is null then
    raise exception 'That dish was not found.' using errcode = 'P0023';
  end if;
  -- The live connection watches orders, so this tells the other screens.
  update public.orders set updated_at = now() where id = parent;
end $$;

grant execute on function public.accept_order(uuid, integer), public.set_item_done(uuid, boolean) to authenticated;
