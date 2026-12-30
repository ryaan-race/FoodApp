import type { SupabaseClient } from '@supabase/supabase-js';
import { useCallback, useEffect, useState } from 'react';
import { type Order, type OrderStatus, toOrder } from './orders';

const ORDER_COLUMNS =
  'id, code, status, fulfilment, payment_method, payment_status, customer_name, customer_phone, ' +
  'address, note, items_total_paise, delivery_fee_paise, total_paise, created_at, ' +
  'items:order_items (id, name, quantity, unit_price_paise, line_total_paise)';

/** Gives every subscription its own name: two with the same name crash the page. */
let channelCount = 0;

type State =
  | { status: 'loading' }
  | { status: 'error' }
  | { status: 'ready'; orders: Order[] };

/**
 * Every order the kitchen still cares about: the live ones, and the last day
 * of finished ones for reference. Any change, here or from the app, reloads the
 * board, so two open admin tabs never disagree.
 */
export function useOrders(db: SupabaseClient) {
  const [state, setState] = useState<State>({ status: 'loading' });

  const load = useCallback(async () => {
    const dayAgo = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString();
    const { data, error } = await db
      .from('orders')
      .select(ORDER_COLUMNS)
      .or(`status.not.in.(delivered,rejected,cancelled),created_at.gte.${dayAgo}`)
      .order('created_at', { ascending: false });
    if (error) {
      // Keep showing the orders we have if a background refresh fails.
      setState((now) => (now.status === 'ready' ? now : { status: 'error' }));
      return;
    }
    setState({ status: 'ready', orders: (data as unknown as Parameters<typeof toOrder>[0][]).map(toOrder) });
  }, [db]);

  useEffect(() => {
    void load();
    const live = db
      .channel(`orders-admin-${++channelCount}`)
      // An order's dishes are saved in the same step as the order, so watching orders is enough.
      .on('postgres_changes', { event: '*', schema: 'public', table: 'orders' }, () => void load())
      .subscribe();
    // A safety net for a dropped live connection: a missed order is a lost customer.
    const timer = setInterval(() => void load(), 60_000);
    const onShow = () => {
      if (!document.hidden) void load();
    };
    document.addEventListener('visibilitychange', onShow);
    return () => {
      clearInterval(timer);
      document.removeEventListener('visibilitychange', onShow);
      void db.removeChannel(live);
    };
  }, [db, load]);

  return { state, reload: load, actions: orderActions(db, load) };
}

export type OrderActions = ReturnType<typeof orderActions>;

/** Each action resolves to an error message, or null on success. */
function orderActions(db: SupabaseClient, reload: () => Promise<void>) {
  const run = async (work: PromiseLike<{ error: { message: string } | null }>) => {
    const { error } = await work;
    if (error) return error.message;
    await reload();
    return null;
  };
  return {
    setStatus: (id: string, to: OrderStatus) =>
      run(db.rpc('set_order_status', { order_id: id, new_status: to })),
    reject: (id: string) => run(db.rpc('set_order_status', { order_id: id, new_status: 'rejected' })),
    cancel: (id: string) => run(db.rpc('set_order_status', { order_id: id, new_status: 'cancelled' })),
    markPaid: (id: string, paid: boolean) => run(db.rpc('mark_order_paid', { order_id: id, paid })),
  };
}
