import type { SupabaseClient } from '@supabase/supabase-js';
import { useEffect, useRef, useState } from 'react';
import {
  clockTime,
  laneOf,
  nextStep,
  rupees,
  STATUS_LABEL,
  type Lane,
  type Order,
} from './orders';
import { useOrders, type OrderActions } from './useOrders';
import { ErrorText } from './ui';

const LANES: { key: Lane; title: string; dot: string }[] = [
  { key: 'new', title: 'New', dot: '#ff5200' },
  { key: 'working', title: 'In the kitchen', dot: '#f59e0b' },
  { key: 'done', title: 'Finished (last 24h)', dot: '#1ba672' },
];

export function OrdersPage({ db }: { db: SupabaseClient }) {
  const { state, reload, actions } = useOrders(db);
  const [muted, setMuted] = useState(() => localStorage.getItem('orders_muted') === '1');
  const orders = state.status === 'ready' ? state.orders : [];
  useNewOrderChime(orders, muted);

  if (state.status === 'loading') return <p role="status">Loading orders…</p>;
  if (state.status === 'error') {
    return (
      <section className="panel">
        <ErrorText>Could not load orders.</ErrorText>
        <button onClick={() => void reload()}>Try again</button>
      </section>
    );
  }

  const toggleMute = () => {
    const next = !muted;
    setMuted(next);
    localStorage.setItem('orders_muted', next ? '1' : '0');
  };

  const newCount = orders.filter((o) => o.status === 'placed').length;
  return (
    <div className="board">
      <div className="board-bar">
        <strong>
          {newCount > 0 ? `${newCount} new order${newCount > 1 ? 's' : ''}` : 'No new orders'}
        </strong>
        <button className="quiet" onClick={toggleMute} aria-pressed={muted}>
          {muted ? '🔕 Sound off' : '🔔 Sound on'}
        </button>
      </div>
      <div className="lanes">
        {LANES.map((lane) => {
          const inLane = orders.filter((o) => laneOf(o.status) === lane.key);
          return (
            <section key={lane.key} className="lane">
              <h2>
                <span className="ldot" style={{ background: lane.dot }} aria-hidden="true" />
                {lane.title} <span className="muted">{inLane.length}</span>
              </h2>
              <div className="lane-body">
                {inLane.length === 0 && <p className="empty muted">Nothing here.</p>}
                {inLane.map((order) => (
                  <OrderCard key={order.id} order={order} actions={actions} />
                ))}
              </div>
            </section>
          );
        })}
      </div>
    </div>
  );
}

function OrderCard({ order, actions }: { order: Order; actions: OrderActions }) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const act = (work: Promise<string | null>) => {
    setBusy(true);
    setError(null);
    void work.then((message) => {
      setError(message);
      setBusy(false);
    });
  };

  const step = nextStep(order);
  const paid = order.payment_status === 'paid';
  const done = laneOf(order.status) === 'done';
  return (
    <article className={`order ${order.status === 'placed' ? 'is-new' : ''}`}>
      <header className="order-head">
        <span className="code">#{order.code}</span>
        <span className="muted">{clockTime(order.created_at)}</span>
        <span className="spacer" />
        <span className={`tag ${order.fulfilment}`}>
          {order.fulfilment === 'delivery' ? 'Delivery' : 'Pickup'}
        </span>
        {done && <span className="tag">{STATUS_LABEL[order.status]}</span>}
      </header>

      <div className="order-who">
        <strong>{order.customer_name}</strong>
        <a href={`tel:${order.customer_phone}`}>{order.customer_phone}</a>
      </div>
      {order.fulfilment === 'delivery' && order.address && <p className="order-addr">{order.address}</p>}
      {order.note && <p className="order-note">“{order.note}”</p>}

      <ul className="order-items">
        {order.items.map((item) => (
          <li key={item.id}>
            <span className="qty">{item.quantity}×</span> {item.name}
            <span className="spacer" />₹{rupees(item.line_total_paise)}
          </li>
        ))}
      </ul>

      <div className="order-total">
        {order.delivery_fee_paise > 0 && (
          <span className="muted">
            Items ₹{rupees(order.items_total_paise)} + delivery ₹{rupees(order.delivery_fee_paise)}
          </span>
        )}
        <span className="spacer" />
        <strong>₹{rupees(order.total_paise)}</strong>
      </div>

      <div className={`pay ${paid ? 'paid' : 'unpaid'}`}>
        {order.payment_method === 'cash' ? 'Cash' : 'UPI'} · {paid ? 'Paid' : 'Not paid'}
      </div>

      {error && <ErrorText>{error}</ErrorText>}

      <div className="order-actions">
        {order.status === 'placed' && (
          <>
            <button className="primary" disabled={busy} onClick={() => act(actions.setStatus(order.id, 'accepted'))}>
              Accept
            </button>
            <button className="danger" disabled={busy} onClick={() => act(actions.reject(order.id))}>
              Reject
            </button>
          </>
        )}
        {order.status !== 'placed' && step && (
          <button className="primary" disabled={busy} onClick={() => act(actions.setStatus(order.id, step.to))}>
            {step.label}
          </button>
        )}
        {!done && order.status !== 'placed' && (
          <button className="quiet" disabled={busy} onClick={() => act(actions.cancel(order.id))}>
            Cancel
          </button>
        )}
        <button
          className="quiet"
          disabled={busy}
          onClick={() => act(actions.markPaid(order.id, !paid))}
        >
          {paid ? 'Mark unpaid' : 'Mark paid'}
        </button>
        <button className="quiet" onClick={() => printSlip(order)}>
          Print slip
        </button>
      </div>
    </article>
  );
}

/** Beeps once whenever an order id appears in 'placed' that was not there before. */
function useNewOrderChime(orders: Order[], muted: boolean) {
  const known = useRef<Set<string> | null>(null);
  useEffect(() => {
    const placed = new Set(orders.filter((o) => o.status === 'placed').map((o) => o.id));
    if (known.current === null) {
      known.current = placed; // First load: learn the state, do not beep.
      return;
    }
    let fresh = false;
    for (const id of placed) if (!known.current.has(id)) fresh = true;
    known.current = placed;
    if (fresh && !muted) chime();
  }, [orders, muted]);
}

function chime() {
  try {
    const Ctor = window.AudioContext ?? (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
    if (!Ctor) return;
    const ctx = new Ctor();
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.type = 'sine';
    osc.frequency.value = 880;
    gain.gain.setValueAtTime(0.0001, ctx.currentTime);
    gain.gain.exponentialRampToValueAtTime(0.2, ctx.currentTime + 0.02);
    gain.gain.exponentialRampToValueAtTime(0.0001, ctx.currentTime + 0.4);
    osc.start();
    osc.stop(ctx.currentTime + 0.4);
    osc.onended = () => void ctx.close();
  } catch {
    // No audio available (e.g. before the admin has interacted with the page).
  }
}

/** Opens a clean, narrow kitchen ticket and sends it to the printer. */
export function printSlip(order: Order, open: typeof window.open = window.open.bind(window)) {
  const esc = (s: string) => s.replace(/[&<>]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;' })[c] ?? c);
  const lines = order.items
    .map((i) => `<tr><td>${i.quantity}×</td><td>${esc(i.name)}</td><td class="r">₹${rupees(i.line_total_paise)}</td></tr>`)
    .join('');
  const addr = order.fulfilment === 'delivery' && order.address ? `<p>${esc(order.address)}</p>` : '';
  const note = order.note ? `<p><em>${esc(order.note)}</em></p>` : '';
  const html = `<!doctype html><html><head><meta charset="utf-8"><title>Order ${esc(order.code)}</title>
<style>
  body { font: 13px/1.5 ui-monospace, monospace; width: 280px; margin: 0 auto; padding: 12px; }
  h1 { font-size: 18px; margin: 0; } .muted { color: #555; }
  table { width: 100%; border-collapse: collapse; margin: 8px 0; }
  td { padding: 2px 0; vertical-align: top; } .r { text-align: right; }
  hr { border: none; border-top: 1px dashed #999; }
  .total { display: flex; justify-content: space-between; font-weight: 700; }
</style></head><body>
  <h1>#${esc(order.code)}</h1>
  <p class="muted">${esc(clockTime(order.created_at))} · ${order.fulfilment === 'delivery' ? 'Delivery' : 'Pickup'}</p>
  <hr />
  <p><strong>${esc(order.customer_name)}</strong><br />${esc(order.customer_phone)}</p>
  ${addr}${note}
  <hr />
  <table>${lines}</table>
  <hr />
  <div class="total"><span>Total</span><span>₹${rupees(order.total_paise)}</span></div>
  <p class="muted">${order.payment_method === 'cash' ? 'Cash' : 'UPI'} · ${order.payment_status === 'paid' ? 'Paid' : 'Not paid'}</p>
</body></html>`;
  const win = open('', '_blank', 'width=320,height=600');
  if (!win) return;
  win.document.write(html);
  win.document.close();
  // Called from here because the site's security rules block scripts inside the slip.
  win.focus();
  win.print();
}
