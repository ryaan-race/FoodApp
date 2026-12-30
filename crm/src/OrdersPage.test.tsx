import type { SupabaseClient } from '@supabase/supabase-js';
import { cleanup, render, screen, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, expect, test, vi } from 'vitest';
import type { Order } from './orders';
import { OrdersPage, printSlip } from './OrdersPage';

afterEach(cleanup);

type Row = Order & Record<string, unknown>;

const order = (over: Partial<Order>): Row => ({
  id: 'o1', code: '1227-0001', status: 'placed', fulfilment: 'delivery', payment_method: 'cash',
  payment_status: 'pending', customer_name: 'Asha', customer_phone: '9876543210', address: '12 MG Road',
  note: '', items_total_paise: 24000, delivery_fee_paise: 3000, total_paise: 27000,
  created_at: '2026-12-27T13:30:00Z',
  items: [{ id: 'i1', name: 'Veg Thali', quantity: 2, unit_price_paise: 12000, line_total_paise: 24000 }],
  ...over,
});

/** A stand-in for the orders table and its RPCs, held in memory. */
function fakeDb(orders: Row[]) {
  const rows = orders.map((o) => ({ ...o }));
  const resolved = <T,>(value: T) => ({ then: (f: (v: T) => unknown) => Promise.resolve(f(value)) });
  const byId = (id: string) => rows.find((r) => r.id === id);

  const db = {
    from: () => ({
      select: () => ({ or: () => ({ order: () => resolved({ data: rows.map((r) => ({ ...r })), error: null }) }) }),
    }),
    rpc: (name: string, params: Record<string, unknown>) => {
      const row = byId(params['order_id'] as string);
      if (row) {
        if (name === 'set_order_status') row.status = params['new_status'] as Order['status'];
        // Like the server: cancel_order is for customers, while the order is new.
        if (name === 'cancel_order') return resolved({ error: { message: 'This order can no longer be cancelled.' } });
        if (name === 'mark_order_paid') row.payment_status = params['paid'] ? 'paid' : 'pending';
      }
      return resolved({ error: null });
    },
    channel: () => {
      const ch = { on: () => ch, subscribe: () => ch };
      return ch;
    },
    removeChannel: () => {},
  };
  return { db: db as unknown as SupabaseClient, rows };
}

test('a new order shows its details and totals', async () => {
  const { db } = fakeDb([order({})]);
  render(<OrdersPage db={db} />);
  expect(await screen.findByText('#1227-0001')).toBeTruthy();
  expect(screen.getByText('Asha')).toBeTruthy();
  expect(screen.getByText('12 MG Road')).toBeTruthy();
  expect(screen.getByText('₹270')).toBeTruthy();
  expect(screen.getByText('1 new order')).toBeTruthy();
});

test('accepting an order moves it into the kitchen', async () => {
  const { db, rows } = fakeDb([order({})]);
  render(<OrdersPage db={db} />);
  await userEvent.click(await screen.findByRole('button', { name: 'Accept' }));
  expect(rows[0]!.status).toBe('accepted');
  expect(await screen.findByRole('button', { name: 'Start cooking' })).toBeTruthy();
});

test('a pickup order ready for the customer is picked up, not delivered', async () => {
  const { db, rows } = fakeDb([order({ status: 'ready', fulfilment: 'pickup', address: null })]);
  render(<OrdersPage db={db} />);
  await userEvent.click(await screen.findByRole('button', { name: 'Picked up' }));
  expect(rows[0]!.status).toBe('delivered');
});

test('payment can be marked paid', async () => {
  const { db, rows } = fakeDb([order({})]);
  render(<OrdersPage db={db} />);
  await userEvent.click(await screen.findByRole('button', { name: 'Mark paid' }));
  expect(rows[0]!.payment_status).toBe('paid');
  expect(await screen.findByRole('button', { name: 'Mark unpaid' })).toBeTruthy();
});

test('rejecting an order removes it from the new lane', async () => {
  const { db, rows } = fakeDb([order({})]);
  render(<OrdersPage db={db} />);
  const card = (await screen.findByText('#1227-0001')).closest('.order')!;
  await userEvent.click(within(card as HTMLElement).getByRole('button', { name: 'Reject' }));
  expect(rows[0]!.status).toBe('rejected');
});

test('the kitchen slip is written to a print window', () => {
  const doc = { write: vi.fn(), close: vi.fn() };
  const print = vi.fn();
  const win = { document: doc, focus: vi.fn(), print } as unknown as Window;
  printSlip(order({ note: 'No onion' }), () => win);
  const html = doc.write.mock.calls[0]![0] as string;
  expect(html).toContain('#1227-0001');
  expect(html).toContain('Veg Thali');
  expect(html).toContain('No onion');
  expect(html).toContain('₹270');
  expect(print).toHaveBeenCalledOnce();
});

test('the kitchen can cancel an order it already accepted', async () => {
  const { db, rows } = fakeDb([order({ status: 'preparing' })]);
  render(<OrdersPage db={db} />);
  await userEvent.click(await screen.findByRole('button', { name: 'Cancel' }));
  expect(rows[0]!.status).toBe('cancelled');
});
