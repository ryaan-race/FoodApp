import type { SupabaseClient } from '@supabase/supabase-js';

// ---- Menu ----
export type Category = { id: string; name: string; sort_order: number; is_hidden: boolean };

export type Dish = {
  id: string;
  category_id: string;
  name: string;
  description: string;
  price_paise: number;
  is_veg: boolean;
  is_special: boolean;
  is_sold_out: boolean;
  is_hidden: boolean;
  photo_path: string | null;
  sort_order: number;
};

export const CATEGORY_COLUMNS = 'id, name, sort_order, is_hidden';
export const DISH_COLUMNS =
  'id, category_id, name, description, price_paise, is_veg, is_special, is_sold_out, is_hidden, photo_path, sort_order';

export function photoUrl(db: SupabaseClient, path: string | null): string | null {
  return path ? db.storage.from('menu').getPublicUrl(path).data.publicUrl : null;
}

// ---- Kitchen settings ----
export type Kitchen = {
  name: string;
  tagline: string;
  is_open: boolean;
  closed_message: string;
  address: string;
  phone: string;
  hours_text: string;
  logo_path: string | null;
  min_order_paise: number;
  delivery_fee_paise: number;
  free_delivery_above_paise: number | null;
  offers_delivery: boolean;
  offers_pickup: boolean;
  upi_id: string | null;
};

export const KITCHEN_COLUMNS =
  'name, tagline, is_open, closed_message, address, phone, hours_text, logo_path, min_order_paise, ' +
  'delivery_fee_paise, free_delivery_above_paise, offers_delivery, offers_pickup, upi_id';

export function deliveryFeeFor(k: Kitchen, itemsPaise: number): number {
  if (k.free_delivery_above_paise != null && itemsPaise >= k.free_delivery_above_paise) return 0;
  return k.delivery_fee_paise;
}

// ---- Orders ----
export type OrderStatus =
  | 'placed'
  | 'accepted'
  | 'preparing'
  | 'ready'
  | 'out_for_delivery'
  | 'delivered'
  | 'rejected'
  | 'cancelled';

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
  items_total_paise: number;
  delivery_fee_paise: number;
  total_paise: number;
  created_at: string;
  /** When the kitchen promised the food, set as it accepts the order. */
  ready_by?: string | null;
};

export type OrderLine = { name: string; quantity: number; line_total_paise: number };

// Everything, so the site keeps working while a new database column is not there yet.
export const ORDER_COLUMNS = '*';

export const STATUS_LABEL: Record<OrderStatus, string> = {
  placed: 'Order placed',
  accepted: 'Accepted',
  preparing: 'Being prepared',
  ready: 'Ready',
  out_for_delivery: 'Out for delivery',
  delivered: 'Delivered',
  rejected: 'Rejected',
  cancelled: 'Cancelled',
};

export function isOver(status: OrderStatus): boolean {
  return status === 'delivered' || status === 'rejected' || status === 'cancelled';
}

/** The timeline steps for an order, with which are done and which is current. */
export function trackSteps(order: Order): { label: string; done: boolean; now: boolean }[] {
  const flow: OrderStatus[] =
    order.fulfilment === 'delivery'
      ? ['placed', 'accepted', 'preparing', 'ready', 'out_for_delivery', 'delivered']
      : ['placed', 'accepted', 'preparing', 'ready', 'delivered'];
  const labels: Record<string, string> = {
    placed: 'Order received',
    accepted: 'Accepted',
    preparing: 'On the stove',
    ready: order.fulfilment === 'delivery' ? 'Packed' : 'Ready to pick up',
    out_for_delivery: 'On the way',
    delivered: order.fulfilment === 'delivery' ? 'Delivered' : 'Picked up',
  };
  const at = flow.indexOf(order.status);
  return flow.map((s, i) => ({ label: labels[s] ?? s, done: at >= 0 && i < at, now: i === at }));
}

/** The one line a waiting customer wants to read. */
export function headline(order: Order, now: number): { title: string; text: string } {
  switch (order.status) {
    case 'placed':
      return { title: 'Waiting for the kitchen', text: 'We will tell you when your order is accepted' };
    case 'accepted':
    case 'preparing': {
      const text = order.status === 'accepted' ? 'The kitchen accepted your order' : 'Your food is being cooked now';
      if (!order.ready_by) return { title: 'In the kitchen', text };
      const minutes = Math.ceil((Date.parse(order.ready_by) - now) / 60_000);
      return { title: minutes > 0 ? `Ready in about ${minutes} min` : 'Almost ready', text };
    }
    case 'ready':
      return order.fulfilment === 'pickup'
        ? { title: 'Ready to pick up', text: 'Your food is packed and hot' }
        : { title: 'Packed and ready', text: 'It leaves the kitchen soon' };
    case 'out_for_delivery':
      return { title: 'On the way', text: 'Keep your phone close' };
    default:
      return { title: STATUS_LABEL[order.status], text: '' };
  }
}

export function rupees(paise: number): string {
  const whole = Math.floor(Math.abs(paise) / 100);
  const part = Math.abs(paise) % 100;
  return part === 0 ? `${whole}` : `${whole}.${part.toString().padStart(2, '0')}`;
}

export function clockTime(iso: string): string {
  return new Date(iso).toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
}

export type PlaceOrderInput = {
  items: { dish_id: string; quantity: number }[];
  delivery: boolean;
  paymentMethod: 'cash' | 'upi';
  name: string;
  phone: string;
  address?: string | null;
  note?: string;
};

/** Places an order on the server, which prices it from the live menu. */
export async function placeOrder(db: SupabaseClient, input: PlaceOrderInput): Promise<{ code: string }> {
  const { data, error } = await db.rpc('place_order', {
    items: input.items,
    fulfilment: input.delivery ? 'delivery' : 'pickup',
    payment_method: input.paymentMethod,
    customer_name: input.name,
    customer_phone: input.phone,
    address: input.address ?? null,
    note: input.note ?? '',
  });
  if (error) throw error;
  return data as { code: string };
}

export async function cancelOrder(db: SupabaseClient, orderId: string): Promise<void> {
  const { error } = await db.rpc('cancel_order', { order_id: orderId });
  if (error) throw error;
}

export async function orderLines(db: SupabaseClient, orderId: string): Promise<OrderLine[]> {
  const { data, error } = await db
    .from('order_items')
    .select('name, quantity, line_total_paise')
    .eq('order_id', orderId);
  if (error) throw error;
  return (data as OrderLine[]) ?? [];
}
