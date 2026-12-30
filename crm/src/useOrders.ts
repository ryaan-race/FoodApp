import type { SupabaseClient } from '@supabase/supabase-js';
import { useCallback, useEffect, useState } from 'react';
import { nextStep, type Order, type OrderStatus, toOrder } from './orders';

// Everything, so the board keeps working while a new database column is not there yet.
const ORDER_COLUMNS = '*, items:order_items (*)';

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
  const setStatus = (id: string, to: OrderStatus) => db.rpc('set_order_status', { order_id: id, new_status: to });
  return {
    /** Accepts a new order, promises it in some minutes and starts cooking. */
    accept: async (id: string, minutes: number) => {
      const { error } = await db.rpc('accept_order', { order_id: id, minutes });
      // Before the database update is run, orders are accepted without a time.
      if (error?.code === 'PGRST202') {
        const accepted = await setStatus(id, 'accepted');
        return accepted.error ? accepted.error.message : run(setStatus(id, 'preparing'));
      }
      if (error) return error.message;
      await reload();
      return null;
    },
    /** Moves an order one step on. Packing one that was only accepted passes through cooking. */
    advance: async (order: Order) => {
      if (order.status === 'accepted') {
        const { error } = await setStatus(order.id, 'preparing');
        return error ? error.message : run(setStatus(order.id, 'ready'));
      }
      const step = nextStep(order);
      return step ? run(setStatus(order.id, step.to)) : null;
    },
    setItemDone: (itemId: string, done: boolean) => run(db.rpc('set_item_done', { item_id: itemId, done })),
    reject: (id: string) => run(setStatus(id, 'rejected')),
    cancel: (id: string) => run(setStatus(id, 'cancelled')),
    markPaid: (id: string, paid: boolean) => run(db.rpc('mark_order_paid', { order_id: id, paid })),
  };
}
