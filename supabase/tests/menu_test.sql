\set ON_ERROR_STOP on
begin;
create schema tests;

create function tests.act_as(role_name text, user_id text default null, aal text default 'aal2')
returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    case when user_id is null then '' else json_build_object('sub', user_id, 'aal', aal)::text end, true);
  perform set_config('role', role_name, true);
end $$;

create function tests.ok(passed boolean, label text) returns void language plpgsql as $$
begin
  if passed is not true then raise exception 'FAILED: %', label; end if;
  raise notice 'ok: %', label;
end $$;

create function tests.refused(statement text) returns boolean language plpgsql as $$
begin
  execute statement;
  return false;
exception
  -- Any rejection (permissions, row rules, a constraint) counts as refused.
  when others then return true;
end $$;

create function tests.changed(statement text) returns bigint language plpgsql as $$
declare n bigint;
begin execute statement; get diagnostics n = row_count; return n; end $$;

grant usage on schema tests to anon, authenticated;

\set owner '00000000-0000-0000-0000-000000000003'
\set asha '00000000-0000-0000-0000-000000000001'
insert into auth.users (id) values (:'owner'), (:'asha');
insert into public.admin_users (user_id) values (:'owner');

-- The owner builds the menu.
select tests.act_as('authenticated', :'owner');
insert into public.categories (id, name, sort_order) values
  ('11111111-0000-0000-0000-000000000001', 'Thali', 1),
  ('11111111-0000-0000-0000-000000000002', 'Snacks', 2),
  ('11111111-0000-0000-0000-000000000003', 'Hidden draft', 3);
update public.categories set is_hidden = true where name = 'Hidden draft';
insert into public.dishes (category_id, name, price_paise, is_veg, is_sold_out, is_hidden) values
  ('11111111-0000-0000-0000-000000000001', 'Veg Thali', 12000, true, false, false),
  ('11111111-0000-0000-0000-000000000001', 'Paneer Thali', 16000, true, true, false),
  ('11111111-0000-0000-0000-000000000002', 'Samosa', 2000, true, false, false),
  ('11111111-0000-0000-0000-000000000002', 'Secret dish', 5000, true, false, true),
  ('11111111-0000-0000-0000-000000000003', 'In hidden cat', 9900, true, false, false);
select tests.ok(tests.changed('select 1 from public.dishes') = 5, 'admin sees every dish');
select tests.ok(tests.refused('insert into public.dishes (category_id, name, price_paise) values (gen_random_uuid(), ''X'', 100)'), 'a dish needs a real category');
select tests.ok(tests.refused('insert into public.dishes (category_id, name, price_paise) values (''11111111-0000-0000-0000-000000000001'', ''X'', -5)'), 'a negative price is refused');
select tests.ok(tests.refused('insert into public.categories (name) values ('' '')'), 'a blank category name is refused');
reset role;

-- A visitor sees only what is shown.
select tests.act_as('anon');
select tests.ok(tests.changed('select 1 from public.categories') = 2, 'visitor sees only shown categories');
select tests.ok(tests.changed('select 1 from public.dishes') = 3, 'visitor sees only shown dishes in shown categories');
select tests.ok((select bool_and(not is_hidden) from public.categories), 'no hidden category reaches a visitor');
select tests.ok((select bool_or(is_sold_out) from public.dishes), 'a sold-out dish is still shown');
select tests.ok(tests.refused('update public.dishes set price_paise = 1'), 'visitor cannot change a dish');
select tests.ok(tests.refused('insert into public.categories (name) values (''Mine'')'), 'visitor cannot add a category');
reset role;

-- A signed-in customer is no different from a visitor for the menu.
select tests.act_as('authenticated', :'asha');
select tests.ok(tests.changed('select 1 from public.dishes') = 3, 'customer sees only shown dishes');
select tests.ok(tests.changed('update public.dishes set is_sold_out = true') = 0, 'customer cannot mark sold out');
reset role;

-- An admin who has not done the second step manages nothing.
select tests.act_as('authenticated', :'owner', 'aal1');
select tests.ok(tests.changed('update public.dishes set is_sold_out = true') = 0, 'admin before second step cannot edit the menu');
reset role;

-- Back to the admin: everyday menu work.
select tests.act_as('authenticated', :'owner');
select tests.ok(tests.changed('update public.dishes set is_sold_out = true where name = ''Veg Thali''') = 1, 'admin marks a dish sold out');
select tests.ok(tests.refused('delete from public.categories where name = ''Thali'''), 'a category with dishes cannot be deleted');
select tests.ok(tests.changed('delete from public.dishes where category_id = ''11111111-0000-0000-0000-000000000001''') = 2, 'admin empties a category');
select tests.ok(tests.changed('delete from public.categories where name = ''Thali''') = 1, 'an empty category can be deleted');
reset role;

select tests.ok((select count(*) = 3 from pg_publication_tables
  where pubname = 'supabase_realtime' and tablename in ('kitchen_settings','categories','dishes')), 'menu tables are sent live');
select tests.ok(exists (select 1 from storage.buckets where id = 'menu' and public), 'the public photo bucket exists');

rollback;
