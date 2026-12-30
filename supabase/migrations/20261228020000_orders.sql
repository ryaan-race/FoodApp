-- Phase 3: ordering. Customers place orders; the server, not the app, sets
-- the price, so a changed app cannot alter a bill. Admins run the order board.

-- Settings the checkout needs ---------------------------------------------

alter table public.kitchen_settings
  add column min_order_paise integer not null default 0 check (min_order_paise >= 0),
  add column delivery_fee_paise integer not null default 0 check (delivery_fee_paise >= 0),
  add column free_delivery_above_paise integer check (free_delivery_above_paise >= 0),
  add column offers_delivery boolean not null default true,
  add column offers_pickup boolean not null default true,
  add column upi_id text check (upi_id is null or upi_id ~ '^[a-zA-Z0-9.\-_]{2,64}@[a-zA-Z]{2,64}$');

grant update (min_order_paise, delivery_fee_paise, free_delivery_above_paise,
  offers_delivery, offers_pickup, upi_id) on public.kitchen_settings to authenticated;

-- Orders -------------------------------------------------------------------

create table public.orders (
  id uuid primary key default gen_random_uuid(),
  code text not null unique default to_char(now(), 'MMDD') || '-' || lpad((floor(random() * 10000))::int::text, 4, '0'),
  customer_id uuid not null references auth.users (id) on delete cascade,
  status text not null default 'placed'
    check (status in ('placed', 'accepted', 'preparing', 'ready', 'out_for_delivery', 'delivered', 'rejected', 'cancelled')),
  fulfilment text not null check (fulfilment in ('delivery', 'pickup')),
  payment_method text not null check (payment_method in ('cash', 'upi')),
  payment_status text not null default 'pending' check (payment_status in ('pending', 'paid')),
  customer_name text not null check (char_length(trim(customer_name)) between 1 and 100),
  customer_phone text not null check (customer_phone ~ '^\+?[0-9]{10,15}$'),
  address text check (char_length(address) <= 400),
  note text not null default '' check (char_length(note) <= 300),
  scheduled_for timestamptz,
  items_total_paise integer not null check (items_total_paise >= 0),
  delivery_fee_paise integer not null default 0 check (delivery_fee_paise >= 0),
  total_paise integer not null check (total_paise >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index orders_by_customer on public.orders (customer_id, created_at desc);
create index orders_open_board on public.orders (created_at desc)
  where status not in ('delivered', 'rejected', 'cancelled');

create table public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders (id) on delete cascade,
  dish_id uuid references public.dishes (id) on delete set null,
  name text not null,
  unit_price_paise integer not null check (unit_price_paise >= 0),
  quantity integer not null check (quantity between 1 and 50),
  line_total_paise integer not null check (line_total_paise >= 0)
);

create index order_items_by_order on public.order_items (order_id);

create trigger orders_touch before update on public.orders
  for each row execute function private.touch_updated_at();

-- Placing an order ---------------------------------------------------------

-- Runs as the owner so it can read live prices and write the order in one go.
-- It trusts nothing from the app but the dish ids and quantities: every price,
-- and whether a dish can be ordered at all, is read from the database here.
create function public.place_order(
  items jsonb,
  fulfilment text,
  payment_method text,
  customer_name text,
  customer_phone text,
  address text default null,
  note text default '',
  scheduled_for timestamptz default null
) returns public.orders
language plpgsql security definer set search_path = ''
as $$
declare
  buyer uuid := (select auth.uid());
  settings public.kitchen_settings;
  line record;
  items_total integer := 0;
  fee integer := 0;
  new_order public.orders;
begin
  if buyer is null then
    raise exception 'Please sign in to order.' using errcode = 'P0001';
  end if;
  select * into settings from public.kitchen_settings where id;
  if not settings.is_open then
    raise exception 'The kitchen is closed right now.' using errcode = 'P0010';
  end if;
  if fulfilment = 'delivery' and not settings.offers_delivery then
    raise exception 'Delivery is not available.' using errcode = 'P0011';
  end if;
  if fulfilment = 'pickup' and not settings.offers_pickup then
    raise exception 'Pickup is not available.' using errcode = 'P0011';
  end if;
  if fulfilment = 'delivery' and coalesce(trim(address), '') = '' then
    raise exception 'A delivery address is needed.' using errcode = 'P0012';
  end if;

  if jsonb_typeof(items) is distinct from 'array' or jsonb_array_length(items) = 0 then
    raise exception 'Your cart is empty.' using errcode = 'P0013';
  end if;

  -- Price every line from the live menu, refusing anything not on sale.
  for line in
    select x.dish_id,
           greatest(1, least(50, x.quantity)) as quantity,
           d.name, d.price_paise, d.is_sold_out, d.is_hidden,
           c.is_hidden as category_hidden
    from jsonb_to_recordset(items) as x(dish_id uuid, quantity integer)
    left join public.dishes d on d.id = x.dish_id
    left join public.categories c on c.id = d.category_id
  loop
    if line.name is null then
      raise exception 'A dish is no longer on the menu.' using errcode = 'P0014';
    end if;
    if line.is_sold_out or line.is_hidden or line.category_hidden then
      raise exception '% is not available right now.', line.name using errcode = 'P0015';
    end if;
    items_total := items_total + line.price_paise * line.quantity;
  end loop;

  if items_total < settings.min_order_paise then
    raise exception 'The smallest order is %.', settings.min_order_paise using errcode = 'P0016';
  end if;

  if fulfilment = 'delivery'
     and (settings.free_delivery_above_paise is null or items_total < settings.free_delivery_above_paise) then
    fee := settings.delivery_fee_paise;
  end if;

  insert into public.orders (
    customer_id, fulfilment, payment_method, customer_name, customer_phone,
    address, note, scheduled_for, items_total_paise, delivery_fee_paise, total_paise
  ) values (
    buyer, fulfilment, payment_method, customer_name, customer_phone,
    case when fulfilment = 'delivery' then address end,
    coalesce(note, ''), scheduled_for, items_total, fee, items_total + fee
  ) returning * into new_order;

  insert into public.order_items (order_id, dish_id, name, unit_price_paise, quantity, line_total_paise)
  select new_order.id, x.dish_id, d.name, d.price_paise,
         greatest(1, least(50, x.quantity)), d.price_paise * greatest(1, least(50, x.quantity))
  from jsonb_to_recordset(items) as x(dish_id uuid, quantity integer)
  join public.dishes d on d.id = x.dish_id;

  return new_order;
end;
$$;

-- Access rules -------------------------------------------------------------

alter table public.orders enable row level security;
alter table public.order_items enable row level security;

revoke all on public.orders, public.order_items from anon, authenticated;
grant select on public.orders, public.order_items to authenticated;
grant execute on function public.place_order(jsonb, text, text, text, text, text, text, timestamptz) to authenticated;

create policy "Read own orders, admins read all" on public.orders
  for select to authenticated
  using (customer_id = (select auth.uid()) or (select private.is_admin()));

-- Orders change only through the functions below, so no one can set a price or
-- mark their own order paid by writing a column directly.
create function public.cancel_order(order_id uuid) returns public.orders
language plpgsql security definer set search_path = ''
as $$
declare result public.orders;
begin
  update public.orders set status = 'cancelled'
  where id = order_id and customer_id = (select auth.uid()) and status = 'placed'
  returning * into result;
  if result.id is null then
    raise exception 'This order can no longer be cancelled.' using errcode = 'P0020';
  end if;
  return result;
end;
$$;

create function public.set_order_status(order_id uuid, new_status text) returns public.orders
language plpgsql security definer set search_path = ''
as $$
declare result public.orders;
begin
  if not (select private.is_admin()) then
    raise exception 'Only an admin can change an order.' using errcode = 'P0021';
  end if;
  if new_status not in ('accepted', 'preparing', 'ready', 'out_for_delivery', 'delivered', 'rejected') then
    raise exception 'Unknown status %.', new_status using errcode = 'P0022';
  end if;
  update public.orders set status = new_status where id = order_id returning * into result;
  if result.id is null then
    raise exception 'That order was not found.' using errcode = 'P0023';
  end if;
  return result;
end;
$$;

create function public.mark_order_paid(order_id uuid, paid boolean) returns public.orders
language plpgsql security definer set search_path = ''
as $$
declare result public.orders;
begin
  if not (select private.is_admin()) then
    raise exception 'Only an admin can change payment.' using errcode = 'P0021';
  end if;
  update public.orders set payment_status = case when paid then 'paid' else 'pending' end
  where id = order_id returning * into result;
  if result.id is null then
    raise exception 'That order was not found.' using errcode = 'P0023';
  end if;
  return result;
end;
$$;

grant execute on function public.cancel_order(uuid) to authenticated;
grant execute on function public.set_order_status(uuid, text) to authenticated;
grant execute on function public.mark_order_paid(uuid, boolean) to authenticated;

create policy "Read items of a visible order" on public.order_items
  for select to authenticated
  using (exists (
    select 1 from public.orders o
    where o.id = order_id and (o.customer_id = (select auth.uid()) or (select private.is_admin()))
  ));

alter publication supabase_realtime add table public.orders;
