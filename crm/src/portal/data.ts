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

// ---- Appetising fallback art for dishes without a photo ----
const GLYPH_RULES: [RegExp, string][] = [
  [/biry|pulao|pilaf/i, '🍛'],
  [/thali|combo|\bmeal\b|platter/i, '🍱'],
  [/paneer|cheese/i, '🧀'],
  [/tikka|tandoor|kebab|seekh|grill|roast/i, '🍢'],
  [/paratha|roti|naan|kulcha|chapati|bread|puri|poori/i, '🫓'],
  [/dosa|uttapam|utthapam/i, '🥞'],
  [/idli/i, '🍥'],
  [/samosa|pakora|pakoda|\bvada\b|bhaji|bhajji|fritter|cutlet/i, '🧆'],
  [/chaat|pani ?puri|golgappa|bhel|sev/i, '🥘'],
  [/noodle|hakka|chow ?mein|chowmein/i, '🍜'],
  [/manchur|spring ?roll|momo|dumpling/i, '🥟'],
  [/chicken|murgh/i, '🍗'],
  [/mutton|lamb|goat|keema|kheema/i, '🍖'],
  [/fish|prawn|shrimp|seafood/i, '🐟'],
  [/egg|omelet|omelette|bhurji/i, '🥚'],
  [/pizza/i, '🍕'],
  [/burger/i, '🍔'],
  [/sandwich|toast/i, '🥪'],
  [/wrap|frankie|\broll\b/i, '🌯'],
  [/fries|french/i, '🍟'],
  [/salad|sprout/i, '🥗'],
  [/soup|shorba/i, '🍵'],
  [/lassi|shake|smoothie|milkshake/i, '🥤'],
  [/juice|mojito|cooler/i, '🧃'],
  [/coffee|cappucc|latte/i, '☕'],
  [/tea|chai/i, '🫖'],
  [/soda|cola|drink|beverage|water/i, '🥤'],
  [/gulab|jamun|rasgulla|rasmalai|mithai|halwa|kheer|barfi|burfi|laddu|ladoo|jalebi|\bsweet\b|dessert/i, '🍮'],
  [/cake|pastry|brownie|muffin/i, '🍰'],
  [/ice ?cream|kulfi|falooda/i, '🍨'],
  [/fruit|mango|apple|banana|watermelon/i, '🍉'],
  [/dal|daal|lentil|sambar|rasam|curry|masala|gravy|korma|kadai|makhan|butter|rajma|chole|chana/i, '🍲'],
  [/rice|jeera|fried ?rice/i, '🍚'],
];

/** Picks an emoji that suits a dish name, for tiles with no photo. */
export function dishGlyph(name: string): string {
  for (const [re, glyph] of GLYPH_RULES) if (re.test(name)) return glyph;
  return '🍲';
}

const TILE_PALETTES: [string, string][] = [
  ['#ffe2c2', '#ffb270'],
  ['#ffd7cf', '#ff9f8c'],
  ['#ffe9a6', '#ffcb57'],
  ['#dcf0d2', '#9fd98a'],
  ['#ffd9e6', '#ff9ec2'],
  ['#e6e0ff', '#b7a9ff'],
  ['#d6eefc', '#8fcff2'],
];

/** A stable warm gradient per dish, so photoless tiles look varied, not blank. */
export function tileGradient(name: string): string {
  let h = 0;
  for (let i = 0; i < name.length; i++) h = (h * 31 + name.charCodeAt(i)) >>> 0;
  const pair = TILE_PALETTES[h % TILE_PALETTES.length]!;
  return `linear-gradient(135deg, ${pair[0]}, ${pair[1]})`;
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
  address: string | null;
  items_total_paise: number;
  delivery_fee_paise: number;
  total_paise: number;
  created_at: string;
};

export type OrderLine = { name: string; quantity: number; line_total_paise: number };

export const ORDER_COLUMNS =
  'id, code, status, fulfilment, payment_method, payment_status, address, ' +
  'items_total_paise, delivery_fee_paise, total_paise, created_at';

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
    placed: 'Order placed',
    accepted: 'Accepted',
    preparing: 'Being prepared',
    ready: order.fulfilment === 'delivery' ? 'Ready' : 'Ready for pickup',
    out_for_delivery: 'Out for delivery',
    delivered: order.fulfilment === 'delivery' ? 'Delivered' : 'Picked up',
  };
  const at = flow.indexOf(order.status);
  return flow.map((s, i) => ({ label: labels[s] ?? s, done: at >= 0 && i < at, now: i === at }));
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
