import type { SupabaseClient } from '@supabase/supabase-js';
import { clockTime, rupees, STATUS_LABEL, today, type Order, type Today } from './orders';
import { foodArt } from './shared/foodArt';
import { ErrorText } from './ui';
import { useOrders } from './useOrders';

const hourLabel = (h: number) => `${h % 12 || 12} ${h < 12 ? 'am' : 'pm'}`;

function Numbers({ t }: { t: Today }) {
  return (
    <section className="panel numbers">
      <div className="main-number">
        <span className="muted">Sales</span>
        <b>₹{rupees(t.sales)}</b>
      </div>
      <div>
        <span className="muted">Orders</span>
        <b>{t.orders}</b>
      </div>
      <div>
        <span className="muted">To collect</span>
        <b>₹{rupees(t.toCollect)}</b>
      </div>
    </section>
  );
}

function BusyHours({ hours }: { hours: number[] }) {
  const used = hours.flatMap((n, h) => (n > 0 ? [h] : []));
  // Always show the usual day, and more when orders fall outside it.
  const from = Math.min(10, ...used);
  const to = Math.max(22, ...used);
  const shown = hours.slice(from, to + 1);
  const top = Math.max(1, ...shown);
  return (
    <section className="panel">
      <h2>Busy hours</h2>
      <div className="bars" role="img" aria-label={used.map((h) => `${hourLabel(h)}: ${hours[h]} orders`).join(', ') || 'No orders yet today'}>
        {shown.map((n, i) => (
          <span key={i} className={n === top ? 'peak' : ''} style={{ height: `${(n / top) * 100}%` }} title={`${hourLabel(from + i)}: ${n}`}>
            {n > 0 && <i>{n}</i>}
          </span>
        ))}
      </div>
      <div className="bars-axis muted">
        <span>{hourLabel(from)}</span>
        <span>{hourLabel(to)}</span>
      </div>
    </section>
  );
}

function Best({ best }: { best: Today['best'] }) {
  return (
    <section className="panel">
      <h2>Selling most</h2>
      {best.length === 0 && <p className="muted">Nothing sold yet today.</p>}
      <ul className="best">
        {best.map((d) => (
          <li key={d.name}>
            <img src={foodArt(d.name, true)} alt="" />
            <span>{d.name}</span>
            <b>{d.quantity}</b>
          </li>
        ))}
      </ul>
    </section>
  );
}

export function TodayPage({ db }: { db: SupabaseClient }) {
  const { state, reload } = useOrders(db);
  if (state.status === 'loading') return <p role="status">Loading…</p>;
  if (state.status === 'error') {
    return (
      <section className="panel">
        <ErrorText>Could not load today's numbers.</ErrorText>
        <button onClick={() => void reload()}>Try again</button>
      </section>
    );
  }
  const now = new Date();
  const t = today(state.orders, now);
  const list = state.orders.filter((o) => new Date(o.created_at).toDateString() === now.toDateString());
  return (
    <div className="today">
      <Numbers t={t} />
      <div className="grid2">
        <BusyHours hours={t.hours} />
        <Best best={t.best} />
      </div>
      <OrderTable orders={list} />
    </div>
  );
}

/** The short version that sits beside the menu on a wide screen. */
export function TodayAside({ db }: { db: SupabaseClient }) {
  const { state } = useOrders(db);
  if (state.status !== 'ready') return null;
  const t = today(state.orders, new Date());
  return (
    <aside className="today-aside">
      <h2>Today so far</h2>
      <Numbers t={t} />
      <BusyHours hours={t.hours} />
      <Best best={t.best.slice(0, 3)} />
    </aside>
  );
}

function OrderTable({ orders }: { orders: Order[] }) {
  return (
    <section>
      <h2>Today's orders</h2>
      {orders.length === 0 ? (
        <p className="muted">No orders yet today.</p>
      ) : (
        <div className="panel table-wrap scroll-x">
          <table>
            <thead>
              <tr>
                <th>Order</th>
                <th>Customer</th>
                <th>Type</th>
                <th>Status</th>
                <th>Total</th>
                <th>Time</th>
              </tr>
            </thead>
            <tbody>
              {orders.map((o) => (
                <tr key={o.id}>
                  <td>
                    <b>{o.code}</b>
                  </td>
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
  );
}
