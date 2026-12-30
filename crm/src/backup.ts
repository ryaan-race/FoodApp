import type { SupabaseClient } from '@supabase/supabase-js';

type Row = Record<string, unknown>;

/** The tables a kitchen could not rebuild by hand, with a column to page by. */
const TABLES = [
  ['kitchen_settings', 'id'],
  ['categories', 'id'],
  ['dishes', 'id'],
  ['profiles', 'id'],
  ['orders', 'id'],
  ['order_items', 'id'],
] as const;

/** Reads a whole table. The API returns at most 1000 rows at a time. */
async function readAll(db: SupabaseClient, table: string, key: string): Promise<Row[]> {
  const rows: Row[] = [];
  for (;;) {
    const { data, error } = await db.from(table).select('*').order(key).range(rows.length, rows.length + 999);
    if (error) throw error;
    if (data.length === 0) return rows;
    rows.push(...(data as Row[]));
  }
}

export async function makeBackup(db: SupabaseClient, now = new Date()): Promise<{ made_at: string; tables: Record<string, Row[]> }> {
  const tables: Record<string, Row[]> = {};
  for (const [table, key] of TABLES) tables[table] = await readAll(db, table, key);
  return { made_at: now.toISOString(), tables };
}

const CSV_COLUMNS = [
  'code', 'created_at', 'status', 'fulfilment', 'payment_method', 'payment_status',
  'customer_name', 'customer_phone', 'address', 'note', 'items', 'total_rupees',
] as const;

/** One line per order, for Excel. */
export function ordersCsv(orders: Row[], items: Row[]): string {
  const byOrder = new Map<unknown, string[]>();
  for (const i of items) {
    const list = byOrder.get(i['order_id']) ?? [];
    list.push(`${String(i['quantity'])} x ${String(i['name'])}`);
    byOrder.set(i['order_id'], list);
  }
  const cell = (value: unknown) => {
    let text = value == null ? '' : String(value);
    // Customers type some of these; Excel would run a leading = + - @ as a formula.
    if (/^[=+\-@\t\r]/.test(text)) text = `'${text}`;
    return `"${text.replace(/"/g, '""')}"`;
  };
  const lines = [...orders]
    .sort((a, b) => String(b['created_at']).localeCompare(String(a['created_at'])))
    .map((o) => {
      const row: Row = { ...o, items: (byOrder.get(o['id']) ?? []).join('; '), total_rupees: (Number(o['total_paise']) / 100).toFixed(2) };
      return CSV_COLUMNS.map((c) => cell(row[c])).join(',');
    });
  // The mark at the start tells Excel the file is UTF-8.
  return '\uFEFF' + [CSV_COLUMNS.join(','), ...lines].join('\r\n');
}
