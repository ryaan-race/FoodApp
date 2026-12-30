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
create function tests.rejected(statement text) returns text language plpgsql as $$
begin execute statement; return null;
exception when others then return sqlerrm;
end $$;
create function tests.changed(statement text) returns bigint language plpgsql as $$
declare n bigint; begin execute statement; get diagnostics n = row_count; return n; end $$;
grant usage on schema tests to authenticated;

\set owner '00000000-0000-0000-0000-0000000000b1'
\set adm   '00000000-0000-0000-0000-0000000000b2'
\set stf   '00000000-0000-0000-0000-0000000000b3'
\set asha  '00000000-0000-0000-0000-0000000000b4'
insert into auth.users (id, email) values (:'owner', 'owner@k.com'), (:'adm', 'adm@k.com'),
  (:'stf', 'staff@k.com'), (:'asha', 'asha@k.com');
insert into public.admin_users (user_id, role) values (:'owner', 'owner'), (:'adm', 'admin'), (:'stf', 'staff');
insert into auth.mfa_factors (user_id, status) values (:'stf', 'verified'), (:'asha', 'verified');
update public.kitchen_settings set is_open = true;
insert into public.categories (id, name) values ('44444444-0000-0000-0000-000000000001', 'Thali'),
  ('44444444-0000-0000-0000-000000000002', 'Empty');
insert into public.dishes (id, category_id, name, price_paise) values
  ('55555555-0000-0000-0000-000000000001', '44444444-0000-0000-0000-000000000001', 'Veg Thali', 12050);
insert into storage.objects (bucket_id, name) values ('menu', 'a.webp');

-- Staff: orders only ----------------------------------------------------
select tests.act_as('authenticated', :'stf');
select tests.ok(tests.changed($$update public.kitchen_settings set upi_id = 'thief@bank'$$) = 0, 'staff cannot change the UPI ID');
select tests.ok(tests.changed($$update public.dishes set price_paise = 1$$) = 0, 'staff cannot change a price');
select tests.ok(tests.changed($$delete from public.categories$$) = 0, 'staff cannot delete a category');
select tests.ok(tests.rejected($$insert into public.categories (name) values ('X')$$) is not null, 'staff cannot add a category');
select tests.ok(tests.rejected($$insert into storage.objects (bucket_id, name) values ('menu', 'x')$$) is not null, 'staff cannot add photos');
select tests.ok(tests.changed($$delete from storage.objects$$) = 0, 'staff cannot delete photos');
select tests.ok((select count(*) from public.admin_members()) = 0, 'staff cannot list the team');
select tests.ok((select count(*) from public.profiles) = 1, 'staff see only their own profile');
reset role;
select tests.act_as('authenticated', :'adm');
select tests.ok(tests.changed($$update public.kitchen_settings set upi_id = 'kitchen@bank'$$) = 1, 'an admin still edits settings');
select tests.ok(tests.changed($$update public.dishes set price_paise = 12050$$) = 1, 'an admin still edits dishes');
select tests.ok(tests.changed($$delete from public.categories where name = 'Empty'$$) = 1, 'an admin still deletes a category');
select tests.ok(tests.changed($$delete from storage.objects$$) = 1, 'an admin still deletes photos');
select tests.ok(tests.rejected($$select public.start_order_alerts('123456:abcdefghijklmnopqrstuvwxyz0123456789')$$) like '%Super Admin%', 'an admin cannot redirect alerts');
reset role;
select tests.act_as('authenticated', :'adm', 'aal1');
select tests.ok(tests.changed($$update public.kitchen_settings set upi_id = null$$) = 0, 'an admin without 2FA changes nothing');
reset role;

-- Team safety -----------------------------------------------------------
select tests.act_as('authenticated', :'owner');
select tests.ok(tests.rejected($$select public.add_admin('OWNER@k.com', 'staff')$$) like '%already a Super Admin%', 'the owner cannot demote themselves by accident');
select tests.ok(private.is_owner(), 'the owner is still the owner');
select tests.ok(tests.rejected($$select public.revoke_super_admin('00000000-0000-0000-0000-0000000000b1')$$) like '%at least one%', 'the last owner stays');
select public.add_admin('adm@k.com', 'staff');
select public.grant_super_admin(:'adm');
select public.revoke_super_admin(:'adm');
select public.reset_member_mfa(:'stf');
select tests.ok(tests.rejected($$select public.reset_member_mfa('00000000-0000-0000-0000-0000000000b4')$$) like '%not a team member%', 'a customer''s 2FA is out of reach');
reset role;
select tests.ok((select role from public.admin_users where user_id = :'adm') = 'admin', 'promote then step down ends as admin');
select tests.ok((select count(*) from auth.mfa_factors) = 1, 'only the staff factor was reset');
select tests.act_as('authenticated', :'stf');
select tests.ok(tests.rejected($$select public.grant_super_admin('00000000-0000-0000-0000-0000000000b3')$$) like '%Super Admin%', 'staff cannot promote themselves');
reset role;

-- Alerts: connecting ------------------------------------------------------
select tests.act_as('authenticated', :'owner');
select tests.ok(tests.rejected($$select public.start_order_alerts('hello')$$) like '%bot token%', 'a wrong token is refused');
select tests.ok(not (select connected from public.order_alerts_status()), 'alerts start off');
select public.start_order_alerts('123456:abcdefghijklmnopqrstuvwxyz0123456789') as code \gset
select public.check_order_alerts();
select tests.ok(public.finish_order_alerts() = 'waiting', 'waits for Telegram');
select tests.ok(tests.rejected('select * from private.order_alerts') like '%permission denied%', 'the token cannot be read through the API');
reset role;
insert into net._http_response select max(id), 200,
  '{"ok":true,"result":[{"update_id":1,"message":{"text":"hi","chat":{"id":999,"first_name":"Stranger"}}}]}' from net.sent;
select tests.act_as('authenticated', :'owner');
select tests.ok(public.finish_order_alerts() = 'no_message', 'a stranger''s message does not connect');
select public.check_order_alerts();
reset role;
insert into net._http_response select max(id), 200,
  '{"ok":true,"result":[{"update_id":1,"message":{"text":"hi","chat":{"id":999,"first_name":"Stranger"}}},{"update_id":2,"message":{"text":"'
  || lower(:'code') || '","chat":{"id":42,"first_name":"Owner"}}}]}' from net.sent;
select tests.act_as('authenticated', :'owner');
select tests.ok(public.finish_order_alerts() = 'connected', 'the code connects the right chat');
select tests.ok((select connected and chat_name = 'Owner' from public.order_alerts_status()), 'the CRM shows who gets alerts');
-- A failed reconnect must not break the working one.
select public.start_order_alerts('999999:abcdefghijklmnopqrstuvwxyz0123456789');
select public.check_order_alerts();
reset role;
insert into net._http_response select max(id), 401, '{"ok":false}' from net.sent;
select tests.act_as('authenticated', :'owner');
select tests.ok(public.finish_order_alerts() = 'bad_token', 'a rejected token is reported');
select tests.ok((select connected from public.order_alerts_status()), 'the old connection still works');
reset role;

-- Alerts: orders ----------------------------------------------------------
select tests.act_as('authenticated', :'asha');
select id as d_order, code as d_code from public.place_order(
  '[{"dish_id":"55555555-0000-0000-0000-000000000001","quantity":2}]', 'delivery', 'upi', 'Asha', '9876543210', '12 MG Road') \gset
select id as p_order from public.place_order(
  '[{"dish_id":"55555555-0000-0000-0000-000000000001","quantity":1}]', 'pickup', 'cash', 'Asha', '9876543210') \gset
select id as c_order from public.place_order(
  '[{"dish_id":"55555555-0000-0000-0000-000000000001","quantity":1}]', 'pickup', 'cash', 'Asha', '9876543210') \gset
reset role;
set constraints all immediate;
select body ->> 'text' as alert from net.sent where body ->> 'text' like '%' || :'d_code' || '%' \gset
select tests.ok(:'alert' like '%2 × Veg Thali%' and :'alert' like '%₹241.00%' and :'alert' like '%Delivery%UPI%', 'the alert lists dishes, total and type');
select tests.ok(:'alert' not like '%Asha%' and :'alert' not like '%98765%' and :'alert' not like '%MG Road%', 'the alert leaves out personal details');
select tests.ok((select body ->> 'chat_id' = '42' and url like '%bot123456:%' from net.sent order by id desc limit 1), 'it goes to the owner''s chat');
select tests.act_as('authenticated', :'asha');
select public.cancel_order(:'c_order');
reset role;
select tests.ok((select body ->> 'text' like '%cancelled by the customer%' from net.sent order by id desc limit 1), 'a customer cancelling is alerted');

-- Order steps, as staff ---------------------------------------------------
select tests.act_as('authenticated', :'stf');
select tests.ok(tests.rejected(format('select public.set_order_status(%L, ''delivered'')', :'d_order')) like '%cannot change%', 'a new order cannot jump to delivered');
select public.set_order_status(:'d_order', 'accepted');
select public.set_order_status(:'d_order', 'accepted');
select tests.ok(tests.rejected(format('select public.set_order_status(%L, ''rejected'')', :'d_order')) like '%cannot change%', 'an accepted order is cancelled, not rejected');
select public.set_order_status(:'d_order', 'preparing');
select public.set_order_status(:'d_order', 'ready');
select tests.ok(tests.rejected(format('select public.set_order_status(%L, ''delivered'')', :'d_order')) like '%cannot change%', 'a delivery goes out before it is delivered');
select public.set_order_status(:'d_order', 'out_for_delivery');
select public.set_order_status(:'d_order', 'delivered');
select tests.ok(tests.rejected(format('select public.set_order_status(%L, ''preparing'')', :'d_order')) like '%cannot change%', 'a delivered order is final');
select tests.ok(tests.rejected(format('select public.set_order_status(%L, ''accepted'')', :'c_order')) like '%cannot change%', 'a cancelled order stays cancelled');
select public.set_order_status(:'p_order', 'accepted');
select public.set_order_status(:'p_order', 'preparing');
select public.set_order_status(:'p_order', 'cancelled');
select tests.ok((select status = 'cancelled' from public.orders where id = :'p_order'), 'the kitchen can cancel an accepted order');
reset role;

-- A broken sender never blocks an order ------------------------------------
drop function net.http_post(text, jsonb, jsonb, jsonb, integer);
set constraints all deferred;
select tests.act_as('authenticated', :'asha');
select id as safe_order from public.place_order(
  '[{"dish_id":"55555555-0000-0000-0000-000000000001","quantity":1}]', 'pickup', 'cash', 'Asha', '9876543210') \gset
reset role;
set constraints all immediate;
select tests.ok(exists (select 1 from public.orders where id = :'safe_order'), 'an order is saved when alerts fail');
select tests.act_as('authenticated', :'owner');
select public.stop_order_alerts();
select tests.ok(not (select connected from public.order_alerts_status()), 'alerts can be turned off');
reset role;
rollback;
