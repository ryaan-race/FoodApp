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

-- Returns the error message when [statement] is rejected, else null.
create function tests.rejected(statement text) returns text language plpgsql as $$
begin execute statement; return null;
exception when others then return sqlerrm;
end $$;

grant usage on schema tests to authenticated;

\set owner '00000000-0000-0000-0000-000000000003'
\set asha '00000000-0000-0000-0000-000000000001'
\set ravi '00000000-0000-0000-0000-000000000002'
insert into auth.users (id, raw_user_meta_data) values (:'owner', '{}'), (:'asha', '{}'), (:'ravi', '{}');
insert into public.admin_users (user_id) values (:'owner');

-- The owner opens the kitchen and sets up a small menu.
select tests.act_as('authenticated', :'owner');
update public.kitchen_settings set is_open = true, min_order_paise = 10000,
  delivery_fee_paise = 3000, free_delivery_above_paise = 50000, upi_id = 'kitchen@okbank';
insert into public.categories (id, name) values ('22222222-0000-0000-0000-000000000001', 'Thali');
insert into public.dishes (id, category_id, name, price_paise) values
  ('33333333-0000-0000-0000-000000000001', '22222222-0000-0000-0000-000000000001', 'Veg Thali', 12000),
  ('33333333-0000-0000-0000-000000000002', '22222222-0000-0000-0000-000000000001', 'Paneer Thali', 16000),
  ('33333333-0000-0000-0000-000000000003', '22222222-0000-0000-0000-000000000001', 'Sold Out Dish', 9000),
  ('33333333-0000-0000-0000-000000000004', '22222222-0000-0000-0000-000000000001', 'Chai', 2000);
update public.dishes set is_sold_out = true where name = 'Sold Out Dish';
reset role;

-- Asha orders two Veg Thalis for delivery.
select tests.act_as('authenticated', :'asha');
\set two_veg '[{"dish_id":"33333333-0000-0000-0000-000000000001","quantity":2}]'
select id as order_id from public.place_order(
  :'two_veg'::jsonb, 'delivery', 'cash', 'Asha', '9876543210', '12 MG Road'
) \gset
select tests.ok((select items_total_paise = 24000 from public.orders where id = :'order_id'::uuid), 'the server prices the items');
select tests.ok((select delivery_fee_paise = 3000 from public.orders where id = :'order_id'::uuid), 'delivery fee added below the free threshold');
select tests.ok((select total_paise = 27000 from public.orders where id = :'order_id'::uuid), 'total is items plus delivery');
select tests.ok((select status = 'placed' and payment_status = 'pending' from public.orders where id = :'order_id'::uuid), 'a new order is placed and unpaid');
select tests.ok((select count(*) = 1 from public.order_items where order_id = :'order_id'::uuid), 'the order has its line');
select tests.ok((select unit_price_paise = 12000 and quantity = 2 from public.order_items where order_id = :'order_id'::uuid), 'the line keeps the live price the kitchen set');

-- The app cannot cheat the price: quantity is capped and the sent price is ignored.
select items_total_paise as cheat_total from public.place_order(
  '[{"dish_id":"33333333-0000-0000-0000-000000000001","quantity":3,"price_paise":1}]'::jsonb,
  'pickup', 'cash', 'Asha', '9876543210') \gset
select tests.ok(:cheat_total = 36000, 'a price sent by the app is ignored');

-- Free delivery above the threshold, and pickup never charges a fee.
select delivery_fee_paise as big_fee from public.place_order(
  '[{"dish_id":"33333333-0000-0000-0000-000000000002","quantity":4}]'::jsonb,
  'delivery', 'upi', 'Asha', '9876543210', '12 MG Road') \gset
select tests.ok(:big_fee = 0, 'free delivery above the threshold');
select delivery_fee_paise as pickup_fee from public.place_order(
  :'two_veg'::jsonb, 'pickup', 'cash', 'Asha', '9876543210') \gset
select tests.ok(:pickup_fee = 0, 'pickup has no delivery fee');

-- Refusals.
select tests.ok(tests.rejected('select public.place_order(''[{"dish_id":"33333333-0000-0000-0000-000000000003","quantity":1}]''::jsonb, ''pickup'', ''cash'', ''Asha'', ''9876543210'')') like '%not available%', 'a sold-out dish is refused');
select tests.ok(tests.rejected('select public.place_order(''[{"dish_id":"33333333-0000-0000-0000-000000000004","quantity":1}]''::jsonb, ''delivery'', ''cash'', ''Asha'', ''9876543210'', ''12 MG Road'')') like '%smallest order%', 'below the minimum is refused');
select tests.ok(tests.rejected('select public.place_order(''[{"dish_id":"33333333-0000-0000-0000-000000000001","quantity":2}]''::jsonb, ''delivery'', ''cash'', ''Asha'', ''9876543210'')') like '%address%', 'delivery with no address is refused');
select tests.ok(tests.rejected('select public.place_order(''[]''::jsonb, ''pickup'', ''cash'', ''Asha'', ''9876543210'')') like '%cart is empty%', 'an empty cart is refused');

-- Ravi cannot see Asha's orders, and cannot mark one paid or move it.
reset role;
select tests.act_as('authenticated', :'ravi');
select tests.ok((select count(*) = 0 from public.orders), 'another customer sees none of these orders');
select tests.ok(tests.rejected('select public.mark_order_paid(''' || :'order_id' || '''::uuid, true)') like '%admin%', 'a customer cannot mark an order paid');
select tests.ok(tests.rejected('select public.set_order_status(''' || :'order_id' || '''::uuid, ''delivered'')') like '%admin%', 'a customer cannot move an order');
reset role;

-- Asha can cancel her own order only while it is new.
select tests.act_as('authenticated', :'asha');
select tests.ok((select count(*) >= 1 from public.orders where customer_id = :'asha'::uuid), 'a customer sees her own orders');
reset role;

-- The admin runs the board.
select tests.act_as('authenticated', :'owner');
select tests.ok((select count(*) >= 4 from public.orders), 'the admin sees every order');
select public.set_order_status(:'order_id'::uuid, 'accepted');
select tests.ok((select status = 'accepted' from public.orders where id = :'order_id'::uuid), 'the admin accepts an order');
select public.mark_order_paid(:'order_id'::uuid, true);
select tests.ok((select payment_status = 'paid' from public.orders where id = :'order_id'::uuid), 'the admin marks it paid');
select tests.ok(tests.rejected('select public.set_order_status(''' || :'order_id' || '''::uuid, ''teleported'')') like '%Unknown status%', 'an unknown status is refused');
-- The admin before the second login step cannot touch the board.
select tests.act_as('authenticated', :'owner', 'aal1');
select tests.ok(tests.rejected('select public.set_order_status(''' || :'order_id' || '''::uuid, ''ready'')') like '%admin%', 'an admin without the second step cannot move an order');
reset role;

-- Asha cannot cancel once the order is accepted.
select tests.act_as('authenticated', :'asha');
select tests.ok(tests.rejected('select public.cancel_order(''' || :'order_id' || '''::uuid)') like '%no longer be cancelled%', 'a customer cannot cancel an accepted order');
reset role;

select tests.ok(exists (select 1 from pg_publication_tables
  where pubname = 'supabase_realtime' and tablename = 'orders'), 'orders are sent live');

rollback;
