import type { SupabaseClient } from '@supabase/supabase-js';
import { cleanup, render, screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, beforeEach, expect, test, vi } from 'vitest';
import type { Category, Dish } from './menu';
import { MenuPage } from './MenuPage';

afterEach(cleanup);
beforeEach(() => {
  vi.spyOn(window, 'confirm').mockReturnValue(true);
});

type Row = Record<string, unknown> & { id: string };

/** A small in-memory stand-in for the two menu tables. */
function fakeDb(categories: Category[], dishes: Dish[]) {
  const tables: { categories: Row[]; dishes: Row[] } = {
    categories: categories.map((c) => ({ ...c })),
    dishes: dishes.map((d) => ({ ...d })),
  };
  let newId = 100;
  const resolved = <T,>(value: T) => ({ then: (f: (v: T) => unknown) => Promise.resolve(f(value)) });

  const from = (table: string) => {
    const rows = tables[table as keyof typeof tables];
    return {
      select: () => resolved({ data: rows.map((r) => ({ ...r })), error: null }),
      insert: (values: Record<string, unknown>) => {
        rows.push({ id: `id-${newId++}`, ...values });
        return resolved({ error: null });
      },
      update: (patch: Row) => ({
        eq: (_col: string, id: string) => {
          const row = rows.find((r) => r.id === id);
          if (row) Object.assign(row, patch);
          return resolved({ error: null });
        },
      }),
      delete: () => ({
        eq: (_col: string, id: string) => {
          tables[table as keyof typeof tables] = rows.filter((r) => r.id !== id);
          return resolved({ error: null });
        },
      }),
    };
  };

  const db = {
    from,
    channel: () => {
      const ch = { on: () => ch, subscribe: () => ch };
      return ch;
    },
    removeChannel: () => {},
    storage: { from: () => ({ getPublicUrl: (path: string) => ({ data: { publicUrl: `https://cdn/${path}` } }) }) },
  };
  return { db: db as unknown as SupabaseClient, tables };
}

const thali: Category = { id: 'c1', name: 'Thali', sort_order: 1, is_hidden: false };
const dish = (over: Partial<Dish>): Dish => ({
  id: 'd1', category_id: 'c1', name: 'Veg Thali', description: '', price_paise: 12000,
  is_veg: true, is_special: false, is_sold_out: false, is_hidden: false, photo_path: null, sort_order: 1, ...over,
});

test('adds a dish to a category', async () => {
  const user = userEvent.setup();
  const { db, tables } = fakeDb([thali], []);
  render(<MenuPage db={db} />);

  await user.click(await screen.findByRole('button', { name: 'Add a dish to Thali' }));
  await user.type(screen.getByLabelText('Name'), 'Samosa');
  await user.type(screen.getByLabelText('Price in rupees'), '20');
  await user.click(screen.getByRole('button', { name: 'Save dish' }));

  expect(await screen.findByText('Samosa')).toBeTruthy();
  expect(tables.dishes).toHaveLength(1);
  expect(tables.dishes[0]).toMatchObject({ name: 'Samosa', price_paise: 2000, category_id: 'c1' });
});

test('a non-number price is refused before saving', async () => {
  const user = userEvent.setup();
  const { db, tables } = fakeDb([thali], []);
  render(<MenuPage db={db} />);
  await user.click(await screen.findByRole('button', { name: 'Add a dish to Thali' }));
  await user.type(screen.getByLabelText('Name'), 'Samosa');
  await user.type(screen.getByLabelText('Price in rupees'), 'twenty');
  await user.click(screen.getByRole('button', { name: 'Save dish' }));
  expect((await screen.findByRole('alert')).textContent).toMatch(/price in rupees/i);
  expect(tables.dishes).toHaveLength(0);
});

test('marks a dish sold out and back', async () => {
  const user = userEvent.setup();
  const { db, tables } = fakeDb([thali], [dish({})]);
  render(<MenuPage db={db} />);
  await user.click(await screen.findByRole('switch', { name: 'Veg Thali on sale' }));
  expect(tables.dishes[0]!.is_sold_out).toBe(true);
  expect(await screen.findByText('Sold out')).toBeTruthy();
  await user.click(screen.getByRole('switch', { name: 'Veg Thali on sale' }));
  expect(tables.dishes[0]!.is_sold_out).toBe(false);
});

test('reorders two dishes with the arrows', async () => {
  const user = userEvent.setup();
  const { db, tables } = fakeDb([thali], [dish({ id: 'd1', name: 'First', sort_order: 1 }), dish({ id: 'd2', name: 'Second', sort_order: 2 })]);
  render(<MenuPage db={db} />);
  const second = (await screen.findByText('Second')).closest('.tile')!;
  await user.click(within(second as HTMLElement).getByRole('button', { name: 'Move up' }));
  expect(tables.dishes.find((d) => d.id === 'd2')!.sort_order).toBe(1);
  expect(tables.dishes.find((d) => d.id === 'd1')!.sort_order).toBe(2);
});

test('hides a category and a dog-eared empty one can be removed', async () => {
  const user = userEvent.setup();
  const { db, tables } = fakeDb([thali], []);
  render(<MenuPage db={db} />);
  const block = (await screen.findByRole('heading', { name: 'Thali' })).closest('.category')!;
  await user.click(within(block as HTMLElement).getByRole('button', { name: 'Hide' }));
  expect(tables.categories[0]!.is_hidden).toBe(true);
  await user.click(within(block as HTMLElement).getByRole('button', { name: 'Delete' }));
  expect(tables.categories).toHaveLength(0);
});

test('adds a category', async () => {
  const user = userEvent.setup();
  const { db, tables } = fakeDb([], []);
  render(<MenuPage db={db} />);
  await user.type(await screen.findByPlaceholderText('New category name'), 'Snacks');
  await user.click(screen.getByRole('button', { name: 'Add category' }));
  expect(tables.categories).toHaveLength(1);
  expect(tables.categories[0]).toMatchObject({ name: 'Snacks', sort_order: 1 });
});

test('deletes a dish from its edit form', async () => {
  const { db, tables } = fakeDb([thali], [dish({})]);
  render(<MenuPage db={db} />);
  await userEvent.click(await screen.findByRole('button', { name: 'Edit' }));
  await userEvent.click(within(screen.getByRole('dialog')).getByRole('button', { name: 'Delete' }));
  expect(tables.dishes).toHaveLength(0);
});
