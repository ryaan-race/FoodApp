-- Each check raises an exception on failure, which stops psql.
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

-- True when the statement is refused by permissions, row rules or constraints.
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
begin
  execute statement;
  get diagnostics n = row_count;
  return n;
end $$;

grant usage on schema tests to anon, authenticated;

\set asha '00000000-0000-0000-0000-000000000001'
\set ravi '00000000-0000-0000-0000-000000000002'
\set owner '00000000-0000-0000-0000-000000000003'
insert into auth.users (id, raw_user_meta_data) values
  (:'asha', '{"full_name": "Asha"}'), (:'ravi', '{}'), (:'owner', '{}');
insert into public.admin_users (user_id) values (:'owner');

select tests.ok((select count(*) = 3 from public.profiles), 'signing up creates a profile');
select tests.ok((select full_name = 'Asha' from public.profiles where id = :'asha'), 'profile takes the Google name');

-- Visitor
select tests.act_as('anon');
select tests.ok((select count(*) = 1 from public.kitchen_settings), 'visitor reads kitchen settings');
select tests.ok(tests.refused('select * from public.profiles'), 'visitor cannot read profiles');
select tests.ok(tests.refused('select * from public.admin_users'), 'visitor cannot read admins');
select tests.ok(tests.refused('update public.kitchen_settings set is_open = true'), 'visitor cannot change settings');
reset role;

-- Customer
select tests.act_as('authenticated', :'asha', 'aal2');
select tests.ok((select count(*) = 1 and bool_and(id = :'asha') from public.profiles), 'customer sees only own profile');
select tests.ok(tests.changed('update public.profiles set phone = ''9876543210''') = 1, 'customer updates only own profile');
select tests.ok(tests.refused('update public.profiles set phone = ''abc'''), 'bad phone number is refused');
select tests.ok(tests.refused('update public.profiles set created_at = now()'), 'customer cannot change other columns');
select tests.ok(tests.changed('update public.kitchen_settings set is_open = true') = 0, 'customer cannot change settings');
select tests.ok((select count(*) = 0 from public.admin_users), 'customer cannot see admins');
select tests.ok(tests.refused('insert into public.admin_users values (auth.uid())'), 'customer cannot become admin');
reset role;

-- Admin with the password only
select tests.act_as('authenticated', :'owner', 'aal1');
select tests.ok((select count(*) = 1 from public.admin_users), 'admin sees own admin row before second step');
select tests.ok(tests.changed('update public.kitchen_settings set is_open = true') = 0, 'admin without second step cannot change settings');
select tests.ok((select count(*) = 1 from public.profiles), 'admin without second step cannot list customers');
reset role;

-- Admin after the second step
select tests.act_as('authenticated', :'owner', 'aal2');
select tests.ok(tests.changed('update public.kitchen_settings set is_open = true') = 1, 'admin changes settings');
select tests.ok((select count(*) = 3 from public.profiles), 'admin lists customers');
select tests.ok(tests.changed('update public.profiles set full_name = ''x'' where id <> auth.uid()') = 0, 'admin cannot edit customer profiles');
select tests.ok(tests.refused('delete from public.kitchen_settings'), 'settings row cannot be deleted');
select tests.ok(tests.refused('update public.kitchen_settings set name = '' '''), 'kitchen name cannot be blank');
reset role;

select tests.ok(exists (select 1 from pg_publication_tables
  where pubname = 'supabase_realtime' and tablename = 'kitchen_settings'), 'settings are sent live');

rollback;
