import type { RealtimeChannel, SupabaseClient } from '@supabase/supabase-js';
import { useCallback, useEffect, useRef, useState } from 'react';
import type { Category, Dish, DishInput } from './menu';

const CATEGORY_COLUMNS = 'id, name, sort_order, is_hidden';
const DISH_COLUMNS =
  'id, category_id, name, description, price_paise, is_veg, is_special, is_sold_out, is_hidden, photo_path, sort_order';

export type Menu = { categories: Category[]; dishes: Dish[] };

type State =
  | { status: 'loading' }
  | { status: 'error' }
  | { status: 'ready'; menu: Menu };

const byOrder = <T extends { sort_order: number; name: string }>(a: T, b: T) =>
  a.sort_order - b.sort_order || a.name.localeCompare(b.name);

/**
 * The whole menu for the admin, kept in step with the database. Any change,
 * from this screen or another, reloads it, so two open tabs never disagree.
 */
export function useMenu(db: SupabaseClient) {
  const [state, setState] = useState<State>({ status: 'loading' });
  const channel = useRef<RealtimeChannel | null>(null);

  const load = useCallback(async () => {
    const [categories, dishes] = await Promise.all([
      db.from('categories').select(CATEGORY_COLUMNS),
      db.from('dishes').select(DISH_COLUMNS),
    ]);
    if (categories.error || dishes.error) {
      setState({ status: 'error' });
      return;
    }
    setState({
      status: 'ready',
      menu: {
        categories: (categories.data as Category[]).sort(byOrder),
        dishes: (dishes.data as Dish[]).sort(byOrder),
      },
    });
  }, [db]);

  useEffect(() => {
    void load();
    const live = db
      .channel('menu-admin')
      .on('postgres_changes', { event: '*', schema: 'public', table: 'categories' }, () => void load())
      .on('postgres_changes', { event: '*', schema: 'public', table: 'dishes' }, () => void load())
      .subscribe();
    channel.current = live;
    return () => void db.removeChannel(live);
  }, [db, load]);

  return { state, reload: load, actions: menuActions(db, load) };
}

export type MenuActions = ReturnType<typeof menuActions>;

/** Each action resolves to true on success. The screen shows the result. */
function menuActions(db: SupabaseClient, reload: () => Promise<void>) {
  const ran = async (work: PromiseLike<{ error: unknown }>) => {
    const { error } = await work;
    if (!error) await reload();
    return !error;
  };
  const nextOrder = (rows: { sort_order: number }[]) =>
    rows.reduce((top, row) => Math.max(top, row.sort_order), 0) + 1;

  return {
    addCategory: (name: string, existing: Category[]) =>
      ran(db.from('categories').insert({ name: name.trim(), sort_order: nextOrder(existing) })),
    renameCategory: (id: string, name: string) =>
      ran(db.from('categories').update({ name: name.trim() }).eq('id', id)),
    setCategoryHidden: (id: string, is_hidden: boolean) =>
      ran(db.from('categories').update({ is_hidden }).eq('id', id)),
    deleteCategory: (id: string) => ran(db.from('categories').delete().eq('id', id)),

    addDish: (input: DishInput, siblings: Dish[]) =>
      ran(db.from('dishes').insert({ ...input, sort_order: nextOrder(siblings) })),
    updateDish: (id: string, patch: Partial<DishInput>) =>
      ran(db.from('dishes').update(patch).eq('id', id)),
    deleteDish: (id: string) => ran(db.from('dishes').delete().eq('id', id)),

    /** Swaps a dish's order with its neighbour, moving it up or down its list. */
    moveDish: async (dishes: Dish[], id: string, delta: -1 | 1) => {
      const ordered = [...dishes].sort(byOrder);
      const at = ordered.findIndex((d) => d.id === id);
      const other = ordered[at + delta];
      const self = ordered[at];
      if (!other || !self) return true;
      const ok = await ran(db.from('dishes').update({ sort_order: other.sort_order }).eq('id', self.id));
      return ok && ran(db.from('dishes').update({ sort_order: self.sort_order }).eq('id', other.id));
    },
  };
}
