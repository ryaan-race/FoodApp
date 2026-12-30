import type { Session, SupabaseClient } from '@supabase/supabase-js';
import { useEffect, useState } from 'react';
import {
  CATEGORY_COLUMNS,
  DISH_COLUMNS,
  KITCHEN_COLUMNS,
  ORDER_COLUMNS,
  type Category,
  type Dish,
  type Kitchen,
  type Order,
} from './data';

/** The signed-in Supabase session, or null when signed out. */
export function useSession(db: SupabaseClient | null): Session | null {
  const [session, setSession] = useState<Session | null>(null);
  useEffect(() => {
    if (!db) return;
    void db.auth.getSession().then(({ data }) => setSession(data.session));
    const { data } = db.auth.onAuthStateChange((_event, s) => setSession(s));
    return () => data.subscription.unsubscribe();
  }, [db]);
  return session;
}

export type Menu = { categories: Category[]; dishes: Dish[] };

const byOrder = <T extends { sort_order: number; name: string }>(a: T, b: T) =>
  a.sort_order - b.sort_order || a.name.localeCompare(b.name);

/** The public menu, kept in step with the kitchen's changes. */
export function useMenu(db: SupabaseClient | null): Menu | null {
  const [menu, setMenu] = useState<Menu | null>(null);
  useEffect(() => {
    if (!db) return;
    let alive = true;
    const load = async () => {
      const [cats, dishes] = await Promise.all([
        db.from('categories').select(CATEGORY_COLUMNS),
        db.from('dishes').select(DISH_COLUMNS),
      ]);
      if (!alive || cats.error || dishes.error) return;
      setMenu({
        categories: (cats.data as Category[]).sort(byOrder),
        dishes: (dishes.data as Dish[]).sort(byOrder),
      });
    };
    void load();
    const live = db
      .channel('menu-web')
      .on('postgres_changes', { event: '*', schema: 'public', table: 'categories' }, () => void load())
      .on('postgres_changes', { event: '*', schema: 'public', table: 'dishes' }, () => void load())
      .subscribe();
    return () => {
      alive = false;
      void db.removeChannel(live);
    };
  }, [db]);
  return menu;
}

/** The kitchen's current details (name, hours, delivery rules), kept live. */
export function useKitchen(db: SupabaseClient | null): Kitchen | null {
  const [kitchen, setKitchen] = useState<Kitchen | null>(null);
  useEffect(() => {
    if (!db) return;
    let alive = true;
    const load = async () => {
      const { data, error } = await db.from('kitchen_settings').select(KITCHEN_COLUMNS).limit(1).maybeSingle();
      if (!alive || error || !data) return;
      setKitchen(data as unknown as Kitchen);
    };
    void load();
    const live = db
      .channel('kitchen-web')
      .on('postgres_changes', { event: '*', schema: 'public', table: 'kitchen_settings' }, () => void load())
      .subscribe();
    return () => {
      alive = false;
      void db.removeChannel(live);
    };
  }, [db]);
  return kitchen;
}

/** The signed-in customer's own orders, newest first, kept live. */
export function useMyOrders(db: SupabaseClient | null, session: Session | null): Order[] {
  const [orders, setOrders] = useState<Order[]>([]);
  const userId = session?.user.id;
  useEffect(() => {
    if (!db || !userId) {
      setOrders([]);
      return;
    }
    let alive = true;
    // An admin may read every order, so ask only for this person's own.
    const load = async () => {
      const { data, error } = await db.from('orders').select(ORDER_COLUMNS).eq('customer_id', userId).order('created_at', { ascending: false });
      if (!alive || error || !data) return;
      setOrders(data as unknown as Order[]);
    };
    void load();
    const live = db
      .channel('orders-web')
      .on('postgres_changes', { event: '*', schema: 'public', table: 'orders' }, () => void load())
      .subscribe();
    // Phones pause a page in the background, so catch up when it is looked at again.
    const onShow = () => {
      if (!document.hidden) void load();
    };
    document.addEventListener('visibilitychange', onShow);
    return () => {
      alive = false;
      document.removeEventListener('visibilitychange', onShow);
      void db.removeChannel(live);
    };
  }, [db, userId]);
  return orders;
}
