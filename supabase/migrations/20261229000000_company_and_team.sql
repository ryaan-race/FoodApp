-- Phase 4: a fuller company profile, and admin team roles with management.

-- Company profile extras ---------------------------------------------------

alter table public.kitchen_settings
  add column address text not null default '' check (char_length(address) <= 200),
  add column logo_path text check (logo_path is null or char_length(logo_path) <= 300),
  add column hours_text text not null default '' check (char_length(hours_text) <= 200);

grant update (address, logo_path, hours_text) on public.kitchen_settings to authenticated;

-- Admin team roles ---------------------------------------------------------

alter table public.admin_users
  add column role text not null default 'admin' check (role in ('owner', 'admin', 'staff'));

-- The earliest admin becomes the owner, so there is always exactly one.
update public.admin_users a set role = 'owner'
  where a.user_id = (select user_id from public.admin_users order by created_at limit 1);

-- The caller is the owner only after the second verification step (aal2).
create function private.is_owner() returns boolean
language sql stable security definer set search_path = ''
as $$
  select coalesce((select auth.jwt()) ->> 'aal', '') = 'aal2'
    and exists (
      select 1 from public.admin_users where user_id = (select auth.uid()) and role = 'owner'
    );
$$;

revoke all on function private.is_owner() from public;
grant execute on function private.is_owner() to authenticated;

-- The admin team, with the emails that live in auth and that the API cannot
-- read directly. Readable only by an admin; everyone else gets no rows.
create function public.admin_members()
returns table (user_id uuid, email text, full_name text, role text, mfa_enabled boolean, created_at timestamptz)
language sql stable security definer set search_path = ''
as $$
  select a.user_id, u.email, p.full_name, a.role,
         exists (select 1 from auth.mfa_factors f where f.user_id = a.user_id and f.status = 'verified'),
         a.created_at
  from public.admin_users a
  join auth.users u on u.id = a.user_id
  left join public.profiles p on p.id = a.user_id
  where (select private.is_admin())
  order by case a.role when 'owner' then 0 when 'admin' then 1 else 2 end, a.created_at;
$$;

revoke all on function public.admin_members() from public;
grant execute on function public.admin_members() to authenticated;

-- Add someone who has already signed in, by email. Owner only.
create function public.add_admin(p_email text, p_role text default 'staff')
returns void language plpgsql security definer set search_path = ''
as $$
declare target uuid;
begin
  if not (select private.is_owner()) then
    raise exception 'Only the owner can add team members' using errcode = '42501';
  end if;
  if p_role not in ('admin', 'staff') then
    raise exception 'Role must be admin or staff';
  end if;
  select id into target from auth.users where lower(email) = lower(trim(p_email));
  if target is null then
    raise exception 'No account with that email yet. Create their login first in Supabase (Authentication, Add user), then add them here.';
  end if;
  insert into public.admin_users (user_id, role) values (target, p_role)
    on conflict (user_id) do update set role = excluded.role;
end $$;

revoke all on function public.add_admin(text, text) from public;
grant execute on function public.add_admin(text, text) to authenticated;

-- Change a member's role (admin or staff). Owner only; the owner is untouched here.
create function public.set_admin_role(p_user uuid, p_role text)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if not (select private.is_owner()) then
    raise exception 'Only the owner can change roles' using errcode = '42501';
  end if;
  if p_role not in ('admin', 'staff') then
    raise exception 'Role must be admin or staff';
  end if;
  if exists (select 1 from public.admin_users where user_id = p_user and role = 'owner') then
    raise exception 'The owner role cannot be changed here';
  end if;
  update public.admin_users set role = p_role where user_id = p_user;
end $$;

revoke all on function public.set_admin_role(uuid, text) from public;
grant execute on function public.set_admin_role(uuid, text) to authenticated;

-- Remove a member. Owner only; the owner cannot be removed.
create function public.remove_admin(p_user uuid)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  if not (select private.is_owner()) then
    raise exception 'Only the owner can remove team members' using errcode = '42501';
  end if;
  if exists (select 1 from public.admin_users where user_id = p_user and role = 'owner') then
    raise exception 'The owner cannot be removed';
  end if;
  delete from public.admin_users where user_id = p_user;
end $$;

revoke all on function public.remove_admin(uuid) from public;
grant execute on function public.remove_admin(uuid) to authenticated;
