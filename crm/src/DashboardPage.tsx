import type { SupabaseClient } from '@supabase/supabase-js';
import { clockTime, rupees, STATUS_LABEL, type Order } from './orders';
import { useOrders } from './useOrders';
import { ErrorText } from './ui';

export function DashboardPage({ db, onGoToOrders }: { db: SupabaseClient; onGoToOrders: () => void }) {
  const { state, reload } = useOrders(db);

  if (state.status === 'loading') return <p role="status">Loading…</p>;
  if (state.status === 'error') {
    return (
      <section className="panel">
        <ErrorText>Could not load the dashboard.</ErrorText>
        <button onClick={() => void reload()}>Try again</button>
      </section>
    );
  }

  const orders = state.orders;
  const today = new Date().toDateString();
  const isToday = (iso: string) => new Date(iso).toDateString() === today;
  const live = (o: Order) => !['delivered', 'rejected', 'cancelled'].includes(o.status);
  const counted = (o: Order) => !['rejected', 'cancelled'].includes(o.status);

  const todays = orders.filter((o) => isToday(o.created_at));
  const revenue = todays.filter(counted).reduce((s, o) => s + o.total_paise, 0);
  const newCount = orders.filter((o) => o.status === 'placed').length;
  const working = orders.filter((o) => live(o) && o.status !== 'placed').length;
  const recent = orders.slice(0, 6);

  return (
    <>
      <div className="tiles">
        <Tile icon="🧾" bg="var(--brand-soft)" k="Orders today" v={String(todays.filter(counted).length)} />
        <Tile icon="💰" bg="var(--green-soft)" k="Revenue today" v={`₹${rupees(revenue)}`} />
        <Tile icon="🆕" bg="var(--amber-soft)" k="New, waiting" v={String(newCount)} d={newCount > 0 ? 'Needs attention' : 'All caught up'} />
        <Tile icon="🍳" bg="var(--indigo-soft)" k="In the kitchen" v={String(working)} />
      </div>

      <div className="section-head">
        <h2>Recent orders</h2>
        <span className="sp" />
        <button className="quiet small" onClick={onGoToOrders}>Open board</button>
      </div>
      <section className="panel" style={{ padding: 0, overflow: 'hidden' }}>
        {recent.length === 0 ? (
          <p className="muted" style={{ padding: 20 }}>No orders yet. They will appear here as they come in.</p>
        ) : (
          <div className="table-wrap" style={{ border: 0 }}>
            <table className="members">
              <thead>
                <tr><th>Order</th><th>Customer</th><th>Type</th><th>Status</th><th>Total</th><th>Time</th></tr>
              </thead>
              <tbody>
                {recent.map((o) => (
                  <tr key={o.id}>
                    <td className="code">#{o.code}</td>
                    <td>{o.customer_name}</td>
                    <td>{o.fulfilment === 'delivery' ? 'Delivery' : 'Pickup'}</td>
                    <td>{STATUS_LABEL[o.status]}</td>
                    <td>₹{rupees(o.total_paise)}</td>
                    <td className="muted">{clockTime(o.created_at)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </>
  );
}

function Tile({ icon, bg, k, v, d }: { icon: string; bg: string; k: string; v: string; d?: string }) {
  return (
    <div className="tile">
      <div className="k"><span className="ic" style={{ background: bg }}>{icon}</span>{k}</div>
      <div className="v">{v}</div>
      {d && <div className="d">{d}</div>}
    </div>
  );
}
