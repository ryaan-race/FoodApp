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

\set owner '00000000-0000-0000-0000-0000000000c1'
\set adm   '00000000-0000-0000-0000-0000000000c2'
\set stf   '00000000-0000-0000-0000-0000000000c3'
\set asha  '00000000-0000-0000-0000-0000000000c4'
insert into auth.users (id, email) values (:'owner', 'owner@k.com'), (:'adm', 'adm@k.com'),
  (:'stf', 'staff@k.com'), (:'asha', 'asha@k.com');
insert into public.admin_users (user_id, role) values (:'owner', 'owner'), (:'adm', 'admin'), (:'stf', 'staff');
insert into auth.sessions (user_id) values (:'stf'), (:'stf'), (:'asha');
update public.kitchen_settings set is_open = true;
insert into public.categories (id, name) values ('66666666-0000-0000-0000-000000000001', 'Thali');
insert into public.dishes (id, category_id, name, price_paise) values
  ('77777777-0000-0000-0000-000000000001', '66666666-0000-0000-0000-000000000001', 'Veg Thali', 14000);

-- 2FA switch --------------------------------------------------------------
select tests.act_as('authenticated', :'stf', 'aal1');
select tests.ok(not private.is_admin(), '2FA is on by default: a password alone is not enough');
reset role;
select tests.act_as('authenticated', :'adm');
select tests.ok(tests.rejected(format('select public.set_member_mfa(%L, false)', :'adm')) like '%Super Admin%', 'an admin cannot turn off 2FA');
select tests.ok(tests.rejected('update public.admin_users set mfa_required = false') like '%permission denied%', 'nobody writes the switch directly');
reset role;
select tests.act_as('authenticated', :'owner', 'aal1');
select tests.ok(tests.rejected(format('select public.set_member_mfa(%L, false)', :'owner')) like '%Super Admin%', 'a stolen password cannot turn off 2FA');
reset role;
select tests.act_as('authenticated', :'owner');
select public.set_member_mfa(:'stf', false);
select tests.ok((select not mfa_required from public.admin_members() where email = 'staff@k.com'), 'the team page shows 2FA off');
select tests.ok(tests.rejected(format('select public.set_member_mfa(%L, false)', :'asha')) like '%not a team member%', 'only team members have the switch');
reset role;
select tests.act_as('authenticated', :'stf', 'aal1');
select tests.ok(private.is_admin(), 'with 2FA off, staff work with a password');
select tests.ok(not private.is_manager(), 'and still cannot reach the menu or settings');
reset role;
select tests.act_as('authenticated', :'adm', 'aal1');
select tests.ok(not private.is_manager(), 'others still need their code');
reset role;
select tests.act_as('authenticated', :'owner');
select public.set_member_mfa(:'owner', false);
reset role;
select tests.act_as('authenticated', :'owner', 'aal1');
select tests.ok(private.is_owner(), 'a Super Admin can switch their own 2FA off');
select public.set_member_mfa(:'stf', true);
select public.sign_out_member(:'stf');
select tests.ok(tests.rejected(format('select public.sign_out_member(%L)', :'asha')) like '%not a team member%', 'customers cannot be signed out here');
reset role;
select tests.ok((select count(*) = 1 from auth.sessions), 'only that person was signed out');
select tests.act_as('authenticated', :'stf', 'aal1');
select tests.ok(not private.is_admin(), 'turning 2FA back on takes effect at once');
reset role;
select tests.act_as('authenticated', :'asha', 'aal1');
select tests.ok(not private.is_admin() and not private.is_owner(), 'a customer is never an admin');

-- Cook times and dishes ----------------------------------------------------
select id as o1 from public.place_order('[{"dish_id":"77777777-0000-0000-0000-000000000001","quantity":2}]',
  'pickup', 'cash', 'Asha', '9876543210') \gset
select id as i1 from public.order_items where order_id = :'o1' \gset
select tests.ok(tests.rejected(format('select public.accept_order(%L, 20)', :'o1')) like '%admin%', 'a customer cannot accept an order');
select tests.ok(tests.rejected(format('select public.set_item_done(%L, true)', :'i1')) like '%admin%', 'a customer cannot tick off a dish');
reset role;
select tests.act_as('authenticated', :'stf');
select tests.ok(tests.rejected(format('select public.accept_order(%L, 0)', :'o1')) like '%cook time%', 'a cook time of zero is refused');
select public.accept_order(:'o1', 30);
select tests.ok((select status = 'preparing' and ready_by = now() + interval '30 minutes' from public.orders where id = :'o1'), 'accepting sets the ready time and starts cooking');
select public.accept_order(:'o1', 45);
select tests.ok((select ready_by = now() + interval '30 minutes' from public.orders where id = :'o1'), 'a second tap keeps the promised time');
select public.set_item_done(:'i1', true);
select tests.ok((select is_done from public.order_items where id = :'i1'), 'a dish is ticked off');
select public.set_item_done(:'i1', false);
reset role;
select tests.act_as('authenticated', :'asha');
select tests.ok((select ready_by is not null from public.orders where id = :'o1'), 'the customer sees the ready time');
reset role;
select tests.act_as('authenticated', :'stf');
select public.set_order_status(:'o1', 'ready');
select tests.ok(tests.rejected(format('select public.accept_order(%L, 20)', :'o1')) like '%cannot change%', 'a packed order cannot be accepted again');
reset role;
rollback;
