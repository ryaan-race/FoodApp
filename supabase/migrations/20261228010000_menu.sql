-- Phase 2: the menu. Categories and dishes, with photos in storage.
-- Customers read only what is visible; admins (after the second login step) manage all.

-- Tables -------------------------------------------------------------------

create table public.categories (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(trim(name)) between 1 and 50),
  sort_order integer not null default 0,
  is_hidden boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.dishes (
  id uuid primary key default gen_random_uuid(),
  category_id uuid not null references public.categories (id) on delete restrict,
  name text not null check (char_length(trim(name)) between 1 and 80),
  description text not null default '' check (char_length(description) <= 300),
  -- Whole paise, so there is no rounding. 12000 is Rs 120.00.
  price_paise integer not null check (price_paise between 0 and 10000000),
  is_veg boolean not null default true,
  is_special boolean not null default false,
  is_sold_out boolean not null default false,
  is_hidden boolean not null default false,
  photo_path text check (char_length(photo_path) <= 300),
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index dishes_by_category on public.dishes (category_id);

create trigger categories_touch before update on public.categories
  for each row execute function private.touch_updated_at();
create trigger dishes_touch before update on public.dishes
  for each row execute function private.touch_updated_at();

-- Access rules -------------------------------------------------------------
-- The public read policies below call private.is_admin(), so visitors must be
-- able to run it. For a visitor it simply returns false.
grant usage on schema private to anon;
grant execute on function private.is_admin() to anon;


alter table public.categories enable row level security;
alter table public.dishes enable row level security;

revoke all on public.categories, public.dishes from anon, authenticated;
grant select on public.categories, public.dishes to anon, authenticated;
grant insert, update, delete on public.categories, public.dishes to authenticated;

-- Customers and visitors see only what is not hidden. A sold-out dish is still
-- shown, with its label; a hidden one is not shown at all.
create policy "Anyone reads shown categories" on public.categories
  for select to anon, authenticated
  using (not is_hidden or (select private.is_admin()));

create policy "Anyone reads shown dishes" on public.dishes
  for select to anon, authenticated
  using (
    (not is_hidden and exists (
      select 1 from public.categories c where c.id = category_id and not c.is_hidden
    ))
    or (select private.is_admin())
  );

create policy "Admins manage categories" on public.categories
  for all to authenticated
  using ((select private.is_admin())) with check ((select private.is_admin()));

create policy "Admins manage dishes" on public.dishes
  for all to authenticated
  using ((select private.is_admin())) with check ((select private.is_admin()));

-- Live updates -------------------------------------------------------------

alter publication supabase_realtime add table public.categories;
alter publication supabase_realtime add table public.dishes;

-- Photo storage ------------------------------------------------------------

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('menu', 'menu', true, 2097152, array['image/webp', 'image/jpeg', 'image/png'])
on conflict (id) do nothing;

create policy "Anyone views menu photos" on storage.objects
  for select to anon, authenticated using (bucket_id = 'menu');

create policy "Admins add menu photos" on storage.objects
  for insert to authenticated with check (bucket_id = 'menu' and (select private.is_admin()));

create policy "Admins replace menu photos" on storage.objects
  for update to authenticated using (bucket_id = 'menu' and (select private.is_admin()));

create policy "Admins remove menu photos" on storage.objects
  for delete to authenticated using (bucket_id = 'menu' and (select private.is_admin()));
