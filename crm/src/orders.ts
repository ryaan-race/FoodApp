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

/** The three live columns of the board, plus everything that is finished. */
export type Lane = 'new' | 'working' | 'done';

export function laneOf(status: OrderStatus): Lane {
  if (status === 'placed') return 'new';
  if (status === 'accepted' || status === 'preparing' || status === 'ready' || status === 'out_for_delivery') {
    return 'working';
  }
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
      return { to: 'ready', label: 'Mark ready' };
    case 'ready':
      return order.fulfilment === 'delivery'
        ? { to: 'out_for_delivery', label: 'Out for delivery' }
        : { to: 'delivered', label: 'Picked up' };
    case 'out_for_delivery':
      return { to: 'delivered', label: 'Delivered' };
    default:
      return null;
  }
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
