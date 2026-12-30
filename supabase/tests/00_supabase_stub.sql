-- The parts of Supabase the migrations rely on, for a plain Postgres test run.
-- Never run this against a real Supabase project.
create role anon nologin;
create role authenticated nologin;
grant usage on schema public to anon, authenticated;
-- Older Supabase projects grant everything by default; migrations must undo it.
alter default privileges in schema public grant all on tables to anon, authenticated;

create schema auth;
grant usage on schema auth to anon, authenticated;
create table auth.users (
  id uuid primary key,
  email text,
  raw_user_meta_data jsonb not null default '{}',
  last_sign_in_at timestamptz
);
create table auth.sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users (id) on delete cascade
);
-- Enough of the MFA table for the team page to read who has a verified factor.
create table auth.mfa_factors (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users (id) on delete cascade,
  status text not null default 'unverified'
);
create function auth.jwt() returns jsonb language sql stable as
  $$ select coalesce(nullif(current_setting('request.jwt.claims', true), ''), '{}')::jsonb $$;
create function auth.uid() returns uuid language sql stable as
  $$ select (auth.jwt() ->> 'sub')::uuid $$;

create publication supabase_realtime;

-- Minimal Supabase Storage, enough for the menu bucket and its photo policies.
create schema storage;
create table storage.buckets (
  id text primary key, name text, public boolean default false,
  file_size_limit bigint, allowed_mime_types text[]
);
create table storage.objects (
  id uuid primary key default gen_random_uuid(),
  bucket_id text references storage.buckets (id),
  name text, owner uuid default auth.uid()
);
alter table storage.objects enable row level security;
grant usage on schema storage to anon, authenticated;
grant select, insert, update, delete on storage.objects to anon, authenticated;

-- pg_net, recording requests instead of sending them.
create schema net;
create table net.sent (id bigserial primary key, method text, url text, body jsonb);
create table net._http_response (id bigint, status_code integer, content text);
create function net.http_post(url text, body jsonb default '{}', params jsonb default '{}',
  headers jsonb default '{}', timeout_milliseconds integer default 2000) returns bigint language sql as
  $$ insert into net.sent (method, url, body) values ('POST', url, body) returning id $$;
create function net.http_get(url text, params jsonb default '{}', headers jsonb default '{}',
  timeout_milliseconds integer default 2000) returns bigint language sql as
  $$ insert into net.sent (method, url) values ('GET', url) returning id $$;
