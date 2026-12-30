import type { SupabaseClient } from '@supabase/supabase-js';
import { useEffect, useRef, useState } from 'react';
import { foodArt } from './shared/foodArt';
import { Icon, Switch } from './shared/ui';
import { clockTime, cookNow, laneOf, nextStep, rupees, STATUS_LABEL, urgency, waited, type Lane, type Order } from './orders';
import { ErrorText } from './ui';
import { useOrders, type OrderActions } from './useOrders';

const COOK_TIMES = [20, 30, 45];

/** The kitchen screen: tickets on a rail, what to cook now, and what is packed. */
export function OrdersPage({ db }: { db: SupabaseClient }) {
  const { state, reload, actions } = useOrders(db);
  const [muted, setMuted] = useState(() => localStorage.getItem('orders_muted') === '1');
  const [show, setShow] = useState<Lane>('new');
  const now = useNow();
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

  const toggleSound = (on: boolean) => {
    setMuted(!on);
    localStorage.setItem('orders_muted', on ? '0' : '1');
  };

  const oldestFirst = [...orders].sort((a, b) => a.created_at.localeCompare(b.created_at));
  const lane = (key: Lane) => oldestFirst.filter((o) => laneOf(o.status) === key);
  const fresh = lane('new');
  const stove = lane('stove');
  const packed = lane('packed');
  const done = lane('done').reverse();
  const toCook = cookNow(orders);
  const tabs: [Lane, string, number][] = [
    ['new', 'New', fresh.length],
    ['stove', 'Stove', stove.length],
    ['packed', 'Packed', packed.length],
  ];

  return (
    <div className="board" data-show={show}>
      <div className="board-tabs" role="group" aria-label="Show">
        {tabs.map(([key, label, count]) => (
          <button key={key} className={show === key ? '' : 'quiet'} aria-pressed={show === key} onClick={() => setShow(key)}>
            {label} {count}
          </button>
        ))}
      </div>

      <div className="board-main">
        <div className={`rails ${fresh.length > 0 ? 'has-new' : ''}`}>
          <section className="lane-new">
            <h2>
              New <span className="muted">{fresh.length}</span>
            </h2>
            {fresh.length === 0 && <p className="muted">No new orders. They appear here with a sound.</p>}
            <div className="tickets">
              {fresh.map((o) => (
                <Ticket key={o.id} order={o} now={now} actions={actions} />
              ))}
            </div>
          </section>
          <section className="lane-stove">
            <h2>
              On the stove <span className="muted">{stove.length}</span>
            </h2>
            {stove.length === 0 && <p className="muted">Nothing is cooking.</p>}
            <div className="tickets">
              {stove.map((o) => (
                <Ticket key={o.id} order={o} now={now} actions={actions} />
              ))}
            </div>
          </section>
        </div>

        <section className="lane-packed">
          <h2>
            Packed, waiting <span className="muted">{packed.length}</span>
          </h2>
          {packed.length === 0 && <p className="muted">Nothing is waiting to go out.</p>}
          <div className="packed">
            {packed.map((o) => (
              <Packed key={o.id} order={o} actions={actions} />
            ))}
          </div>
        </section>

        {done.length > 0 && (
          <details className="finished">
            <summary>Finished in the last 24 hours ({done.length})</summary>
            {done.map((o) => (
              <Finished key={o.id} order={o} actions={actions} />
            ))}
          </details>
        )}
      </div>

      <aside className="cook-now">
        <h2>Cook now</h2>
        {toCook.length === 0 ? (
          <p className="muted">All caught up.</p>
        ) : (
          <>
            <ul className="panel">
              {toCook.map((d) => (
                <li key={d.name}>
                  <img src={foodArt(d.name, true)} alt="" />
                  <span>{d.name}</span>
                  <b>{d.quantity}</b>
                </li>
              ))}
            </ul>
            <p className="muted">Total across all open orders, so you can cook in one batch.</p>
          </>
        )}
        <div className="sound">
          <Icon name={muted ? 'mute' : 'bell'} size={20} />
          <span>Sound for new orders</span>
          <Switch on={!muted} label="Sound for new orders" onChange={toggleSound} />
        </div>
      </aside>
    </div>
  );
}

/** The time, refreshed often enough for a minute display. */
function useNow(): number {
  const [now, setNow] = useState(() => Date.now());
  useEffect(() => {
    const timer = setInterval(() => setNow(Date.now()), 15_000);
    return () => clearInterval(timer);
  }, []);
  return now;
}

function useAct() {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const act = (work: Promise<string | null>) => {
    setBusy(true);
    setError(null);
    void work
      .catch(() => 'Could not connect. Check your internet and try again.')
      .then((message) => {
        setError(message);
        setBusy(false);
      });
  };
  return { busy, error, act };
}

/** The last part of the code is what people call out in a kitchen. */
const shortCode = (order: Order) => order.code.split('-').pop() ?? order.code;
const kind = (order: Order) => (order.fulfilment === 'delivery' ? 'Delivery' : 'Pickup');

function Ticket({ order, now, actions }: { order: Order; now: number; actions: OrderActions }) {
  const { busy, error, act } = useAct();
  const isNew = order.status === 'placed';
  return (
    <article className="ticket" aria-label={`Order ${order.code}`}>
      <header>
        <b>{shortCode(order)}</b>
        <span className={`age ${urgency(order, now)}`}>{waited(order, now)} min</span>
      </header>
      <p className="ticket-kind">
        {kind(order)}
        {order.ready_by && <span>, promised {clockTime(order.ready_by)}</span>}
      </p>
      <ul>
        {order.items.map((item) => {
          const text = (
            <>
              <b>{item.quantity}</b>
              <span>{item.name}</span>
            </>
          );
          return (
            <li key={item.id}>
              {isNew || item.is_done === undefined ? (
                <div className="ticket-item">{text}</div>
              ) : (
                <button
                  className="ticket-item"
                  aria-pressed={item.is_done}
                  title={item.is_done ? 'Tap to put back' : 'Tap when cooked'}
                  disabled={busy}
                  onClick={() => act(actions.setItemDone(item.id, !item.is_done))}
                >
                  {text}
                </button>
              )}
            </li>
          );
        })}
      </ul>
      {order.note && <p className="ticket-note">{order.note}</p>}

      {isNew ? (
        <>
          <p className="ticket-ask">Accept, and cook in:</p>
          <div className="times">
            {COOK_TIMES.map((m) => (
              <button key={m} disabled={busy} onClick={() => act(actions.accept(order.id, m))}>
                {m} min
              </button>
            ))}
          </div>
          <button
            className="danger"
            disabled={busy}
            onClick={() => {
              if (confirm(`Reject order ${shortCode(order)}? The customer is told.`)) act(actions.reject(order.id));
            }}
          >
            Reject
          </button>
        </>
      ) : (
        <button className="gn" disabled={busy} onClick={() => act(actions.advance(order))}>
          Food is ready
        </button>
      )}
      {error && <ErrorText>{error}</ErrorText>}
      <Details order={order} actions={actions} busy={busy} act={act} />
    </article>
  );
}

/** Who ordered and what they owe: needed at the door, not at the stove. */
function Details({ order, actions, busy, act }: { order: Order; actions: OrderActions; busy: boolean; act: (work: Promise<string | null>) => void }) {
  const paid = order.payment_status === 'paid';
  const open = laneOf(order.status) !== 'done';
  return (
    <details className="order-more">
      <summary>
        {order.customer_name}, ₹{rupees(order.total_paise)}
      </summary>
      <p>
        <a href={`tel:${order.customer_phone}`}>{order.customer_phone}</a>
      </p>
      {order.address && <p>{order.address}</p>}
      <p className={paid ? 'paid' : 'unpaid'}>
        {order.payment_method === 'cash' ? 'Cash' : 'UPI'}, {paid ? 'paid' : 'not paid'}
        {order.delivery_fee_paise > 0 && `, includes ₹${rupees(order.delivery_fee_paise)} delivery`}
      </p>
      <div className="row-actions">
        <button className="quiet small" disabled={busy} onClick={() => act(actions.markPaid(order.id, !paid))}>
          {paid ? 'Mark unpaid' : 'Mark paid'}
        </button>
        <button className="quiet small" onClick={() => printSlip(order)}>
          Print slip
        </button>
        {open && order.status !== 'placed' && (
          <button
            className="danger small"
            disabled={busy}
            onClick={() => {
              if (confirm(`Cancel order ${shortCode(order)}? The customer is told.`)) act(actions.cancel(order.id));
            }}
          >
            Cancel order
          </button>
        )}
      </div>
    </details>
  );
}

function Packed({ order, actions }: { order: Order; actions: OrderActions }) {
  const { busy, error, act } = useAct();
  const step = nextStep(order);
  const place = order.status === 'out_for_delivery' ? 'On the way' : kind(order);
  return (
    <article className="panel packed-row" aria-label={`Order ${order.code}`}>
      <b className="big">{shortCode(order)}</b>
      <div className="packed-who">
        <b>
          {place}, {order.fulfilment === 'delivery' ? order.address : order.customer_name}
        </b>
        <span className={order.payment_status === 'paid' ? 'paid' : 'unpaid'}>
          {order.payment_status === 'paid' ? 'Paid' : `Collect ₹${rupees(order.total_paise)}${order.payment_method === 'cash' ? ' cash' : ' UPI'}`}
        </span>
      </div>
      {step && (
        <button className="quiet" disabled={busy} onClick={() => act(actions.advance(order))}>
          {step.label}
        </button>
      )}
      {error && <ErrorText>{error}</ErrorText>}
      <Details order={order} actions={actions} busy={busy} act={act} />
    </article>
  );
}

function Finished({ order, actions }: { order: Order; actions: OrderActions }) {
  const { busy, error, act } = useAct();
  return (
    <div className="finished-row">
      <b>{shortCode(order)}</b>
      <span className="muted">{clockTime(order.created_at)}</span>
      <span>{STATUS_LABEL[order.status]}</span>
      {error && <ErrorText>{error}</ErrorText>}
      <Details order={order} actions={actions} busy={busy} act={act} />
    </div>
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
