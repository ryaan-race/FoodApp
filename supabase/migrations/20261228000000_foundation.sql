-- Phase 1: customer profiles, admin access and kitchen settings.

create schema if not exists private;
revoke all on schema private from public;

-- Tables -------------------------------------------------------------------

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text check (char_length(full_name) <= 100),
  phone text check (phone ~ '^\+?[0-9]{10,15}$'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Rows are added by hand in the Supabase dashboard, never through the API.
create table public.admin_users (
  user_id uuid primary key references auth.users (id) on delete cascade,
  created_at timestamptz not null default now()
);

-- Always exactly one row: the primary key can only be true.
create table public.kitchen_settings (
  id boolean primary key default true check (id),
  name text not null check (char_length(trim(name)) between 1 and 60),
  tagline text not null default '' check (char_length(tagline) <= 120),
  phone text check (phone ~ '^\+?[0-9]{10,15}$'),
  is_open boolean not null default false,
  closed_message text not null default '' check (char_length(closed_message) <= 200),
  updated_at timestamptz not null default now()
);

insert into public.kitchen_settings (name) values ('My Home Kitchen');

-- Functions ----------------------------------------------------------------

-- An admin counts as one only after the second verification step (aal2), so a
-- stolen password alone cannot change anything.
create function private.is_admin() returns boolean
language sql stable security definer set search_path = ''
as $$
  select coalesce((select auth.jwt()) ->> 'aal', '') = 'aal2'
    and exists (
      select 1 from public.admin_users where user_id = (select auth.uid())
    );
$$;

create function private.touch_updated_at() returns trigger
language plpgsql set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create function private.create_profile() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.profiles (id, full_name)
  values (new.id, left(new.raw_user_meta_data ->> 'full_name', 100));
  return new;
end;
$$;

revoke all on all functions in schema private from public;
grant usage on schema private to authenticated;
grant execute on function private.is_admin() to authenticated;

create trigger profiles_touch before update on public.profiles
  for each row execute function private.touch_updated_at();
create trigger kitchen_settings_touch before update on public.kitchen_settings
  for each row execute function private.touch_updated_at();
create trigger create_profile after insert on auth.users
  for each row execute function private.create_profile();

-- Access rules -------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.admin_users enable row level security;
alter table public.kitchen_settings enable row level security;

revoke all on public.profiles, public.admin_users, public.kitchen_settings
  from anon, authenticated;

grant select on public.profiles to authenticated;
grant update (full_name, phone) on public.profiles to authenticated;
grant select on public.admin_users to authenticated;
grant select on public.kitchen_settings to anon, authenticated;
grant update (name, tagline, phone, is_open, closed_message)
  on public.kitchen_settings to authenticated;

create policy "Read own profile, admins read all" on public.profiles
  for select to authenticated
  using (id = (select auth.uid()) or (select private.is_admin()));

create policy "Update own profile" on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- Lets the CRM tell a signed-in person whether they are an admin.
create policy "Read own admin row" on public.admin_users
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy "Everyone reads kitchen settings" on public.kitchen_settings
  for select to anon, authenticated
  using (true);

create policy "Admins update kitchen settings" on public.kitchen_settings
  for update to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));

-- Live updates -------------------------------------------------------------

alter publication supabase_realtime add table public.kitchen_settings;
