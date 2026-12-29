-- Company profile columns and admin team roles / management.
\set ON_ERROR_STOP on
begin;

create schema tests;

create function tests.act_as(role_name text, user_id text default null, aal text default 'aal1')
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
  when others then return true;
end $$;

create function tests.changed(statement text) returns bigint language plpgsql as $$
declare n bigint;
begin
  execute statement;
  get diagnostics n = row_count;
  return n;
end $$;

grant usage on schema tests to anon, authenticated;

\set owner '00000000-0000-0000-0000-0000000000a1'
\set adm   '00000000-0000-0000-0000-0000000000a2'
\set stf   '00000000-0000-0000-0000-0000000000a3'
\set guest '00000000-0000-0000-0000-0000000000a4'

insert into auth.users (id, email, raw_user_meta_data) values
  (:'owner', 'owner@kitchen.com', '{"full_name": "Owner"}'),
  (:'adm',   'adm@kitchen.com',   '{"full_name": "Admin"}'),
  (:'stf',   'staff@kitchen.com', '{}'),
  (:'guest', 'guest@kitchen.com', '{}');
insert into public.admin_users (user_id, role) values
  (:'owner', 'owner'), (:'adm', 'admin'), (:'stf', 'staff');
insert into auth.mfa_factors (user_id, status) values (:'owner', 'verified'), (:'adm', 'unverified');

-- is_owner --------------------------------------------------------------
select tests.act_as('authenticated', :'owner', 'aal2');
select tests.ok(private.is_owner(), 'the owner is recognised as owner');
reset role;
select tests.act_as('authenticated', :'adm', 'aal2');
select tests.ok(not private.is_owner(), 'an admin is not the owner');
reset role;
select tests.act_as('authenticated', :'owner', 'aal1');
select tests.ok(not private.is_owner(), 'the owner needs the second step to count');
reset role;

-- admin_members visibility ---------------------------------------------
select tests.act_as('authenticated', :'owner', 'aal2');
select tests.ok((select count(*) from public.admin_members()) = 3, 'the owner sees the whole team');
select tests.ok((select role from public.admin_members() limit 1) = 'owner', 'the owner is listed first');
select tests.ok((select email from public.admin_members() where user_id = :'owner') = 'owner@kitchen.com', 'members carry their email');
select tests.ok((select mfa_enabled from public.admin_members() where user_id = :'owner'), 'a verified factor shows as 2FA on');
select tests.ok(not (select mfa_enabled from public.admin_members() where user_id = :'adm'), 'no verified factor shows as 2FA off');
reset role;
select tests.act_as('authenticated', :'adm', 'aal2');
select tests.ok((select count(*) from public.admin_members()) = 3, 'an admin also sees the team');
reset role;
select tests.act_as('authenticated', :'guest', 'aal2');
select tests.ok((select count(*) from public.admin_members()) = 0, 'a non-admin sees no team');
reset role;
select tests.act_as('anon');
select tests.ok(tests.refused('select * from public.admin_members()'), 'a visitor cannot call admin_members');
reset role;

-- Company profile columns ----------------------------------------------
select tests.act_as('authenticated', :'adm', 'aal2');
select tests.ok(
  tests.changed($$update public.kitchen_settings set address = '12 MG Road', hours_text = 'Mon-Sat 11-22'$$) = 1,
  'an admin edits the company profile');
select tests.ok(tests.refused($$update public.kitchen_settings set logo_path = repeat('a', 400)$$), 'an over-long logo path is refused');
reset role;
select tests.act_as('authenticated', :'guest', 'aal2');
select tests.ok(tests.changed($$update public.kitchen_settings set address = 'x'$$) = 0, 'a non-admin cannot edit the company profile');
reset role;

-- set_admin_role --------------------------------------------------------
select tests.act_as('authenticated', :'adm', 'aal2');
select tests.ok(tests.refused($$select public.set_admin_role('$$ || :'stf' || $$', 'admin')$$), 'a non-owner cannot change roles');
reset role;
select tests.act_as('authenticated', :'owner', 'aal2');
select public.set_admin_role(:'stf', 'admin');
select tests.ok(tests.refused($$select public.set_admin_role('$$ || :'owner' || $$', 'admin')$$), 'the owner role cannot be changed here');
select tests.ok(tests.refused($$select public.set_admin_role('$$ || :'adm' || $$', 'king')$$), 'an unknown role is refused');
reset role;
select tests.ok((select role from public.admin_users where user_id = :'stf') = 'admin', 'the owner promoted staff to admin');

-- add_admin by email ----------------------------------------------------
select tests.act_as('authenticated', :'adm', 'aal2');
select tests.ok(tests.refused($$select public.add_admin('guest@kitchen.com', 'staff')$$), 'a non-owner cannot add members');
reset role;
select tests.act_as('authenticated', :'owner', 'aal2');
select tests.ok(tests.refused($$select public.add_admin('nobody@nowhere.com', 'staff')$$), 'adding an unknown email is refused');
select tests.ok(tests.refused($$select public.add_admin('guest@kitchen.com', 'owner')$$), 'adding someone as owner is refused');
select public.add_admin('guest@kitchen.com', 'staff');
reset role;
select tests.ok((select role from public.admin_users where user_id = :'guest') = 'staff', 'the owner added a member by email');

-- remove_admin ----------------------------------------------------------
select tests.act_as('authenticated', :'adm', 'aal2');
select tests.ok(tests.refused($$select public.remove_admin('$$ || :'guest' || $$')$$), 'a non-owner cannot remove members');
reset role;
select tests.act_as('authenticated', :'owner', 'aal2');
select tests.ok(tests.refused($$select public.remove_admin('$$ || :'owner' || $$')$$), 'the owner cannot be removed');
select public.remove_admin(:'guest');
reset role;
select tests.ok((select count(*) from public.admin_users where user_id = :'guest') = 0, 'the owner removed a member');

rollback;
