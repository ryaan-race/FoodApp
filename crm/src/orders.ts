export type OrderStatus =
  | 'placed'
  | 'accepted'
  | 'preparing'
  | 'ready'
  | 'out_for_delivery'
  | 'delivered'
  | 'rejected'
  | 'cancelled';

export type OrderItem = {
  id: string;
  name: string;
  quantity: number;
  unit_price_paise: number;
  line_total_paise: number;
  /** Ticked off by the cook. Missing until the database update is run. */
  is_done?: boolean;
};

export type Order = {
  id: string;
  code: string;
  status: OrderStatus;
  fulfilment: 'delivery' | 'pickup';
  payment_method: 'cash' | 'upi';
  payment_status: 'pending' | 'paid';
  customer_name: string;
  customer_phone: string;
  address: string | null;
  note: string;
  items_total_paise: number;
  delivery_fee_paise: number;
  total_paise: number;
  created_at: string;
  /** When the kitchen promised the food. */
  ready_by?: string | null;
  items: OrderItem[];
};

export const STATUS_LABEL: Record<OrderStatus, string> = {
  placed: 'New',
  accepted: 'Accepted',
  preparing: 'Preparing',
  ready: 'Ready',
  out_for_delivery: 'Out for delivery',
  delivered: 'Delivered',
  rejected: 'Rejected',
  cancelled: 'Cancelled',
};

/** Where an order is in the kitchen: just in, cooking, packed, or finished. */
export type Lane = 'new' | 'stove' | 'packed' | 'done';

export function laneOf(status: OrderStatus): Lane {
  if (status === 'placed') return 'new';
  if (status === 'accepted' || status === 'preparing') return 'stove';
  if (status === 'ready' || status === 'out_for_delivery') return 'packed';
  return 'done';
}

export function isLive(status: OrderStatus): boolean {
  return status !== 'delivered' && status !== 'rejected' && status !== 'cancelled';
}

/**
 * The next status the kitchen moves an order to, and the word for the button.
 * Pickup orders skip "out for delivery" and go straight to delivered.
 */
export function nextStep(order: Pick<Order, 'status' | 'fulfilment'>): { to: OrderStatus; label: string } | null {
  switch (order.status) {
    case 'placed':
      return { to: 'accepted', label: 'Accept' };
    case 'accepted':
      return { to: 'preparing', label: 'Start cooking' };
    case 'preparing':
      return { to: 'ready', label: 'Food is ready' };
    case 'ready':
      return order.fulfilment === 'delivery'
        ? { to: 'out_for_delivery', label: 'Send out' }
        : { to: 'delivered', label: 'Mark picked up' };
    case 'out_for_delivery':
      return { to: 'delivered', label: 'Mark delivered' };
    default:
      return null;
  }
}

/** Whole minutes an order has waited. */
export function waited(order: Pick<Order, 'created_at'>, now: number): number {
  return Math.max(0, Math.floor((now - Date.parse(order.created_at)) / 60_000));
}

/** How worried to be: against the promised time, or how long a new order has sat. */
export function urgency(order: Pick<Order, 'status' | 'created_at' | 'ready_by'>, now: number): 'ok' | 'soon' | 'late' {
  if (order.status !== 'placed' && order.ready_by) {
    const left = (Date.parse(order.ready_by) - now) / 60_000;
    return left < 0 ? 'late' : left <= 5 ? 'soon' : 'ok';
  }
  const [soon, late] = order.status === 'placed' ? [3, 8] : [20, 35];
  const minutes = waited(order, now);
  return minutes >= late! ? 'late' : minutes >= soon! ? 'soon' : 'ok';
}

/** What is still to cook across all open orders, biggest batch first. */
export function cookNow(orders: Order[]): { name: string; quantity: number }[] {
  const totals = new Map<string, number>();
  for (const order of orders) {
    const lane = laneOf(order.status);
    if (lane !== 'new' && lane !== 'stove') continue;
    for (const item of order.items) if (!item.is_done) totals.set(item.name, (totals.get(item.name) ?? 0) + item.quantity);
  }
  return [...totals].map(([name, quantity]) => ({ name, quantity })).sort((a, b) => b.quantity - a.quantity || a.name.localeCompare(b.name));
}

export type Today = { sales: number; orders: number; toCollect: number; hours: number[]; best: { name: string; quantity: number }[] };

/** Today's numbers. Rejected and cancelled orders do not count. */
export function today(orders: Order[], now: Date): Today {
  const counted = orders.filter(
    (o) => new Date(o.created_at).toDateString() === now.toDateString() && o.status !== 'rejected' && o.status !== 'cancelled',
  );
  const hours = Array.from({ length: 24 }, () => 0);
  const dishes = new Map<string, number>();
  for (const o of counted) {
    hours[new Date(o.created_at).getHours()]! += 1;
    for (const i of o.items) dishes.set(i.name, (dishes.get(i.name) ?? 0) + i.quantity);
  }
  return {
    sales: counted.reduce((sum, o) => sum + o.total_paise, 0),
    orders: counted.length,
    toCollect: counted.filter((o) => o.payment_status !== 'paid').reduce((sum, o) => sum + o.total_paise, 0),
    hours,
    best: [...dishes].map(([name, quantity]) => ({ name, quantity })).sort((a, b) => b.quantity - a.quantity || a.name.localeCompare(b.name)).slice(0, 5),
  };
}

export function rupees(paise: number): string {
  const sign = paise < 0 ? '-' : '';
  const whole = Math.floor(Math.abs(paise) / 100);
  const part = Math.abs(paise) % 100;
  return part === 0 ? `${sign}${whole}` : `${sign}${whole}.${part.toString().padStart(2, '0')}`;
}

/** A short, local clock time like "7:05 PM" for when the order came in. */
export function clockTime(iso: string): string {
  return new Date(iso).toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
}

type OrderRow = Omit<Order, 'items'> & { items: OrderItem[] | null };

export function toOrder(row: OrderRow): Order {
  return { ...row, items: (row.items ?? []).slice().sort((a, b) => a.name.localeCompare(b.name)) };
}
