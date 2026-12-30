import type { SupabaseClient } from '@supabase/supabase-js';
import { expect, test } from 'vitest';
import { makeBackup, ordersCsv } from './backup';

test('a backup reads past the 1000-row limit', async () => {
  const orders = Array.from({ length: 2300 }, (_, id) => ({ id }));
  const db = {
    from: (table: string) => ({
      select: () => ({
        order: () => ({
          range: async (from: number, to: number) => ({ data: table === 'orders' ? orders.slice(from, to + 1) : [], error: null }),
        }),
      }),
    }),
  } as unknown as SupabaseClient;
  const backup = await makeBackup(db);
  expect(backup.tables['orders']).toHaveLength(2300);
  expect(Object.keys(backup.tables)).toContain('dishes');
});

test('a backup that fails part way is not passed off as complete', async () => {
  const db = {
    from: () => ({ select: () => ({ order: () => ({ range: async () => ({ data: null, error: new Error('offline') }) }) }) }),
  } as unknown as SupabaseClient;
  await expect(makeBackup(db)).rejects.toThrow('offline');
});

test('the Excel file is safe against formulas and quotes', () => {
  const csv = ordersCsv(
    [{ id: 'o', code: '1', customer_name: '=HYPERLINK("x")', customer_phone: '+919876543210', total_paise: 27050 }],
    [{ order_id: 'o', quantity: 2, name: 'Veg Thali' }],
  );
  expect(csv).toContain(`"'=HYPERLINK(""x"")"`);
  expect(csv).toContain(`"'+919876543210"`);
  expect(csv).toContain('"2 x Veg Thali","270.50"');
});
