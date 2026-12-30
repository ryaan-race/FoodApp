import type { Session, SupabaseClient } from '@supabase/supabase-js';
import { useEffect, useMemo, useState } from 'react';
import { Auth } from './Auth';
import { CartProvider, reconcile, useCart } from './cart';
import {
  cancelOrder,
  deliveryFeeFor,
  dishGlyph,
  isOver,
  orderLines,
  photoUrl,
  placeOrder,
  rupees,
  tileGradient,
  trackSteps,
  type Dish,
  type Kitchen,
  type Order,
  type OrderLine,
} from './data';
import { NotifyButton, OrderNotices } from './notices';
import { useKitchen, useMenu, useMyOrders, useSession, type Menu } from './hooks';

type View = 'menu' | 'cart' | 'orders' | 'account';

export function App({ db }: { db: SupabaseClient | null }) {
  if (!db) {
    return (
      <div className="center">
        <div className="card">
          <h2>Not configured yet</h2>
          <p className="muted">This site needs its kitchen database settings to run.</p>
        </div>
      </div>
    );
  }
  return (
    <CartProvider>
      <Shell db={db} />
    </CartProvider>
  );
}

function Shell({ db }: { db: SupabaseClient }) {
  const kitchen = useKitchen(db);
  const menu = useMenu(db);
  const session = useSession(db);
  const orders = useMyOrders(db, session);
  const cart = useCart();
  const [view, setView] = useState<View>('menu');

  // Keep the cart honest against the live menu.
  useEffect(() => {
    if (!menu) return;
    const next = reconcile(cart.lines, menu.dishes);
    if (Object.keys(next).length !== Object.keys(cart.lines).length) cart.replace(next);
  }, [menu]); // eslint-disable-line react-hooks/exhaustive-deps

  const liveCount = orders.filter((o) => !isOver(o.status)).length;
  const logoUrl = kitchen ? photoUrl(db, kitchen.logo_path) : null;

  return (
    <div className="app">
      <Header kitchen={kitchen} logoUrl={logoUrl} view={view} setView={setView} cartCount={cart.count} liveOrders={liveCount} />
      <OrderNotices key={session?.user.id ?? 'guest'} orders={orders} />
      <main className="wrap">
        {view === 'menu' && <MenuView db={db} kitchen={kitchen} logoUrl={logoUrl} menu={menu} onGoCart={() => setView('cart')} />}
        {view === 'cart' && (
          <CartView
            db={db}
            kitchen={kitchen}
            menu={menu}
            session={session}
            onBrowse={() => setView('menu')}
            onSignIn={() => setView('account')}
            onPlaced={() => setView('orders')}
          />
        )}
        {view === 'orders' && <OrdersView db={db} session={session} orders={orders} onBrowse={() => setView('menu')} onSignIn={() => setView('account')} />}
        {view === 'account' && <AccountView db={db} session={session} />}
      </main>
      <BottomNav view={view} setView={setView} cartCount={cart.count} />
    </div>
  );
}

// ---------- Header ----------
function Header(props: {
  kitchen: Kitchen | null;
  logoUrl: string | null;
  view: View;
  setView: (v: View) => void;
  cartCount: number;
  liveOrders: number;
}) {
  const { kitchen, logoUrl, view, setView, cartCount } = props;
  return (
    <header className="appbar">
      <div className="brand" onClick={() => setView('menu')}>
        <div className="logo">{logoUrl ? <img src={logoUrl} alt="" /> : '🍲'}</div>
        <div>
          <b>{kitchen?.name ?? 'My Home Kitchen'}</b>
          {kitchen && (
            <span className={`status ${kitchen.is_open ? 'open' : 'closed'}`}>
              {kitchen.is_open ? '● Open now' : '● Closed'}
            </span>
          )}
        </div>
      </div>
      <nav className="top-nav">
        <button className={view === 'menu' ? 'on' : ''} onClick={() => setView('menu')}>
          Menu
        </button>
        <button className={view === 'orders' ? 'on' : ''} onClick={() => setView('orders')}>
          Orders
        </button>
        <button className={view === 'account' ? 'on' : ''} onClick={() => setView('account')}>
          Account
        </button>
      </nav>
      <ThemeToggle />
      <button className="cart-btn" onClick={() => setView('cart')}>
        🛒 Cart{cartCount > 0 && <span className="badge">{cartCount}</span>}
      </button>
      <a className="admin-link" href="/admin/" title="Kitchen staff login">
        🔐<span className="admin-label">Admin</span>
      </a>
    </header>
  );
}

function ThemeToggle() {
  const [theme, setTheme] = useState<'light' | 'dark'>(
    () => (document.documentElement.dataset.theme as 'light' | 'dark') || 'dark',
  );
  useEffect(() => {
    document.documentElement.dataset.theme = theme;
    try {
      localStorage.setItem('hk_theme', theme);
    } catch {
      // Private mode may block storage; the theme still applies for this visit.
    }
  }, [theme]);
  return (
    <button
      className="theme-toggle"
      onClick={() => setTheme((t) => (t === 'dark' ? 'light' : 'dark'))}
      aria-label={theme === 'dark' ? 'Switch to light mode' : 'Switch to dark mode'}
      title={theme === 'dark' ? 'Light mode' : 'Dark mode'}
    >
      {theme === 'dark' ? '☀️' : '🌙'}
    </button>
  );
}

function BottomNav({ view, setView, cartCount }: { view: View; setView: (v: View) => void; cartCount: number }) {
  const items: [View, string, string][] = [
    ['menu', '🍽️', 'Menu'],
    ['cart', '🛒', 'Cart'],
    ['orders', '🧾', 'Orders'],
    ['account', '👤', 'Account'],
  ];
  return (
    <nav className="bottom-nav">
      {items.map(([v, icon, label]) => (
        <button key={v} className={view === v ? 'on' : ''} onClick={() => setView(v)}>
          <span className="bn-icon">
            {icon}
            {v === 'cart' && cartCount > 0 && <span className="badge">{cartCount}</span>}
          </span>
          {label}
        </button>
      ))}
    </nav>
  );
}

// ---------- Menu ----------
function VegDot({ veg }: { veg: boolean }) {
  return <span className={`veg-dot ${veg ? 'veg' : 'nonveg'}`} aria-label={veg ? 'Veg' : 'Non-veg'} />;
}

function Stepper({ id }: { id: string }) {
  const cart = useCart();
  const q = cart.qty(id);
  if (q === 0) {
    return (
      <button className="add" onClick={() => cart.add(id)}>
        ADD
      </button>
    );
  }
  return (
    <div className="stepper">
      <button onClick={() => cart.dec(id)} aria-label="Remove one">
        −
      </button>
      <b>{q}</b>
      <button onClick={() => cart.add(id)} aria-label="Add one">
        +
      </button>
    </div>
  );
}

function DishCard({ db, dish }: { db: SupabaseClient; dish: Dish }) {
  const url = photoUrl(db, dish.photo_path);
  return (
    <div className={`dish ${dish.is_sold_out ? 'sold-out' : ''}`}>
      <div className="dish-info">
        <div className="dish-head">
          <VegDot veg={dish.is_veg} />
          {dish.is_special && <span className="bestseller">★ Special</span>}
        </div>
        <div className="dish-name">{dish.name}</div>
        <div className="dish-price">₹{rupees(dish.price_paise)}</div>
        {dish.description && <p className="dish-desc">{dish.description}</p>}
      </div>
      <div className="dish-thumb">
        {url ? (
          <img src={url} alt="" loading="lazy" />
        ) : (
          <div className="thumb-fallback" style={{ background: tileGradient(dish.name) }}>
            <span className="glyph">{dishGlyph(dish.name)}</span>
          </div>
        )}
        {dish.is_sold_out ? <span className="sold-tag">Sold out</span> : <Stepper id={dish.id} />}
      </div>
    </div>
  );
}

function CategoryNav({ items, onJump }: { items: { id: string; label: string; count: number }[]; onJump: (id: string) => void }) {
  if (items.length <= 1) return null;
  return (
    <nav className="catnav" aria-label="Menu categories">
      {items.map((it) => (
        <button key={it.id} className="chip" onClick={() => onJump(it.id)}>
          {it.label} <span className="chip-count">{it.count}</span>
        </button>
      ))}
    </nav>
  );
}

function MenuView(props: {
  db: SupabaseClient;
  kitchen: Kitchen | null;
  logoUrl: string | null;
  menu: Menu | null;
  onGoCart: () => void;
}) {
  const { db, kitchen, logoUrl, menu } = props;
  const cart = useCart();
  const [query, setQuery] = useState('');
  const [vegOnly, setVegOnly] = useState(false);

  if (!menu) return <Loading />;

  const visibleCats = menu.categories.filter((c) => !c.is_hidden);
  const match = (d: Dish) =>
    !d.is_hidden &&
    (!vegOnly || d.is_veg) &&
    (query.trim() === '' || d.name.toLowerCase().includes(query.trim().toLowerCase()));
  const dishesIn = (catId: string) => menu.dishes.filter((d) => d.category_id === catId && match(d));
  const specials = menu.dishes.filter((d) => d.is_special && match(d));
  const showSpecials = specials.length > 0 && query.trim() === '';
  const anything = menu.dishes.some(match);
  const totalShown = menu.dishes.filter(match).length;

  const navItems = [
    ...(showSpecials ? [{ id: 'sec-specials', label: '★ Specials', count: specials.length }] : []),
    ...visibleCats
      .map((c) => ({ id: `sec-${c.id}`, label: c.name, count: dishesIn(c.id).length }))
      .filter((c) => c.count > 0),
  ];
  const jump = (id: string) => document.getElementById(id)?.scrollIntoView({ behavior: 'smooth', block: 'start' });

  const feeLabel =
    kitchen && kitchen.offers_delivery
      ? kitchen.free_delivery_above_paise != null
        ? `Free delivery over ₹${rupees(kitchen.free_delivery_above_paise)}`
        : kitchen.delivery_fee_paise === 0
          ? 'Free delivery'
          : `Delivery ₹${rupees(kitchen.delivery_fee_paise)}`
      : null;

  return (
    <div className="menu-view">
      {kitchen && (
        <div className="hero">
          <div className="hero-top">
            {logoUrl && <img className="hero-logo" src={logoUrl} alt="" />}
            <div className="hero-id">
              <h1>{kitchen.name}</h1>
              {kitchen.tagline && <p>{kitchen.tagline}</p>}
            </div>
            <span className={`hero-status ${kitchen.is_open ? 'open' : 'closed'}`}>
              {kitchen.is_open ? '● Open now' : '● Closed'}
            </span>
          </div>
          {!kitchen.is_open && kitchen.closed_message && <p className="closed-note">{kitchen.closed_message}</p>}
          <div className="hero-meta">
            {kitchen.offers_delivery && <span className="hero-chip">🛵 Delivery</span>}
            {kitchen.offers_pickup && <span className="hero-chip">🏃 Pickup</span>}
            {kitchen.hours_text && <span className="hero-chip">🕑 {kitchen.hours_text}</span>}
            {kitchen.min_order_paise > 0 && <span className="hero-chip">🧾 Min ₹{rupees(kitchen.min_order_paise)}</span>}
            {feeLabel && <span className="hero-chip">💸 {feeLabel}</span>}
          </div>
        </div>
      )}

      <div className="menu-tools">
        <input
          className="search"
          placeholder="Search for a dish…"
          value={query}
          onChange={(e) => setQuery(e.target.value)}
        />
        <button
          type="button"
          className={`veg-toggle ${vegOnly ? 'on' : ''}`}
          aria-pressed={vegOnly}
          onClick={() => setVegOnly((v) => !v)}
        >
          <span className="veg-dot veg" /> Veg only
        </button>
      </div>

      {query.trim() === '' && <CategoryNav items={navItems} onJump={jump} />}

      {query.trim() !== '' && (
        <p className="result-count">
          {totalShown} dish{totalShown === 1 ? '' : 'es'} found
        </p>
      )}

      {showSpecials && (
        <section id="sec-specials">
          <h2 className="section-title">
            Today's specials <span className="sec-count">{specials.length}</span>
          </h2>
          <div className="dish-list">
            {specials.map((d) => (
              <DishCard key={d.id} db={db} dish={d} />
            ))}
          </div>
        </section>
      )}

      {visibleCats.map((cat) => {
        const dishes = dishesIn(cat.id);
        if (dishes.length === 0) return null;
        return (
          <section key={cat.id} id={`sec-${cat.id}`}>
            <h2 className="section-title">
              {cat.name} <span className="sec-count">{dishes.length}</span>
            </h2>
            <div className="dish-list">
              {dishes.map((d) => (
                <DishCard key={d.id} db={db} dish={d} />
              ))}
            </div>
          </section>
        );
      })}

      {!anything && <Empty icon="🍽️" text="No dishes match your search yet." />}

      {cart.count > 0 && (
        <button className="cart-bar" onClick={props.onGoCart}>
          <span>
            {cart.count} item{cart.count > 1 ? 's' : ''}
          </span>
          <span>View cart →</span>
        </button>
      )}

      {kitchen && <Footer kitchen={kitchen} logoUrl={logoUrl} />}
    </div>
  );
}

function Footer({ kitchen, logoUrl }: { kitchen: Kitchen; logoUrl: string | null }) {
  const hasContact = kitchen.address || kitchen.phone || kitchen.hours_text;
  return (
    <footer className="shop-footer">
      <div className="foot-brand">
        <div className="foot-logo">{logoUrl ? <img src={logoUrl} alt="" /> : '🍲'}</div>
        <b>{kitchen.name}</b>
      </div>
      {hasContact && (
        <div className="foot-info">
          {kitchen.address && <span>📍 {kitchen.address}</span>}
          {kitchen.phone && (
            <span>
              📞 <a href={`tel:${kitchen.phone}`}>{kitchen.phone}</a>
            </span>
          )}
          {kitchen.hours_text && <span>🕑 {kitchen.hours_text}</span>}
        </div>
      )}
      <p className="foot-note">Powered by {kitchen.name} · Home-cooked with care</p>
    </footer>
  );
}

// ---------- Cart + checkout ----------
function CartView(props: {
  db: SupabaseClient;
  kitchen: Kitchen | null;
  menu: Menu | null;
  session: Session | null;
  onBrowse: () => void;
  onSignIn: () => void;
  onPlaced: () => void;
}) {
  const { db, kitchen, menu, session } = props;
  const cart = useCart();
  const [delivery, setDelivery] = useState(true);
  const [name, setName] = useState('');
  const [phone, setPhone] = useState('');
  const [address, setAddress] = useState('');
  const [note, setNote] = useState('');
  const [payment, setPayment] = useState<'cash' | 'upi'>('cash');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const byId = useMemo(() => new Map((menu?.dishes ?? []).map((d) => [d.id, d])), [menu]);
  const lines = Object.entries(cart.lines)
    .map(([id, q]) => ({ dish: byId.get(id), q }))
    .filter((l): l is { dish: Dish; q: number } => !!l.dish);

  useEffect(() => {
    if (kitchen) {
      if (!kitchen.offers_delivery && kitchen.offers_pickup) setDelivery(false);
      if (!kitchen.offers_pickup && kitchen.offers_delivery) setDelivery(true);
    }
  }, [kitchen]);

  if (lines.length === 0) {
    return <Empty icon="🛒" text="Your cart is empty." action={{ label: 'Browse the menu', onClick: props.onBrowse }} />;
  }

  const itemsTotal = lines.reduce((sum, l) => sum + l.dish.price_paise * l.q, 0);
  const fee = kitchen && delivery ? deliveryFeeFor(kitchen, itemsTotal) : 0;
  const total = itemsTotal + fee;
  const belowMin = kitchen ? itemsTotal < kitchen.min_order_paise : false;
  const closed = kitchen ? !kitchen.is_open : false;

  async function place() {
    setError(null);
    if (!name.trim()) return setError('Please enter your name.');
    const phoneDigits = phone.replace(/[\s-]/g, '');
    if (!/^\+?[0-9]{10,15}$/.test(phoneDigits)) return setError('Please enter a phone number with at least 10 digits.');
    if (delivery && address.trim().length < 6) return setError('Please enter a delivery address.');
    setBusy(true);
    try {
      await placeOrder(db, {
        items: lines.map((l) => ({ dish_id: l.dish.id, quantity: l.q })),
        delivery,
        paymentMethod: kitchen?.upi_id ? payment : 'cash',
        name: name.trim(),
        phone: phoneDigits,
        address: delivery ? address.trim() : null,
        note: note.trim(),
      });
      cart.clear();
      props.onPlaced();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'The kitchen could not take this order.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="cart-view">
      <h1>Your cart</h1>

      <div className="panel">
        {lines.map((l) => (
          <div key={l.dish.id} className="cart-line">
            <VegDot veg={l.dish.is_veg} />
            <div className="cart-line-name">
              {l.dish.name}
              <span className="muted"> · ₹{rupees(l.dish.price_paise)}</span>
            </div>
            <div className="stepper">
              <button onClick={() => cart.dec(l.dish.id)}>−</button>
              <b>{l.q}</b>
              <button onClick={() => cart.add(l.dish.id)}>+</button>
            </div>
            <div className="cart-line-total">₹{rupees(l.dish.price_paise * l.q)}</div>
          </div>
        ))}
      </div>

      {kitchen && (kitchen.offers_delivery || kitchen.offers_pickup) && (
        <div className="segment wide">
          {kitchen.offers_delivery && (
            <button className={delivery ? 'on' : ''} onClick={() => setDelivery(true)}>
              🛵 Delivery
            </button>
          )}
          {kitchen.offers_pickup && (
            <button className={!delivery ? 'on' : ''} onClick={() => setDelivery(false)}>
              🏃 Pickup
            </button>
          )}
        </div>
      )}

      <div className="panel bill">
        <div className="bill-row">
          <span>Item total</span>
          <span>₹{rupees(itemsTotal)}</span>
        </div>
        {delivery && (
          <div className="bill-row">
            <span>Delivery fee</span>
            <span>{fee === 0 ? 'Free' : `₹${rupees(fee)}`}</span>
          </div>
        )}
        <div className="bill-row total">
          <span>To pay</span>
          <span>₹{rupees(total)}</span>
        </div>
        {belowMin && kitchen && (
          <p className="warn">Minimum order is ₹{rupees(kitchen.min_order_paise)}. Add a little more to check out.</p>
        )}
      </div>

      {closed && <p className="warn">The kitchen is closed right now, so new orders can't be placed.</p>}

      {!session ? (
        <div className="panel">
          <p className="muted" style={{ marginBottom: 12 }}>Sign in to place your order and track it live.</p>
          <Auth db={db} compact />
        </div>
      ) : (
        <div className="panel checkout">
          <h2>Your details</h2>
          <label>
            Name
            <input value={name} onChange={(e) => setName(e.target.value)} autoComplete="name" />
          </label>
          <label>
            Phone
            <input value={phone} onChange={(e) => setPhone(e.target.value)} inputMode="tel" autoComplete="tel" />
          </label>
          {delivery && (
            <label>
              Delivery address
              <textarea value={address} onChange={(e) => setAddress(e.target.value)} rows={2} />
            </label>
          )}
          <label>
            Note for the kitchen (optional)
            <input value={note} onChange={(e) => setNote(e.target.value)} />
          </label>

          <div className="pay-row">
            <button className={`pay ${payment === 'cash' ? 'on' : ''}`} onClick={() => setPayment('cash')}>
              💵 Cash
            </button>
            {kitchen?.upi_id && (
              <button className={`pay ${payment === 'upi' ? 'on' : ''}`} onClick={() => setPayment('upi')}>
                📲 UPI
              </button>
            )}
          </div>
          {payment === 'upi' && kitchen?.upi_id && (
            <p className="muted">Pay to UPI: <b>{kitchen.upi_id}</b></p>
          )}

          {error && <p className="warn">{error}</p>}
          <button className="place" disabled={busy || belowMin || closed} onClick={place}>
            {busy ? 'Placing…' : `Place order · ₹${rupees(total)}`}
          </button>
        </div>
      )}
    </div>
  );
}

// ---------- Orders ----------
function OrdersView(props: { db: SupabaseClient; session: Session | null; orders: Order[]; onBrowse: () => void; onSignIn: () => void }) {
  const { db, session, orders } = props;

  if (!session) {
    return <Empty icon="🧾" text="Sign in to see your orders." action={{ label: 'Go to account', onClick: props.onSignIn }} />;
  }
  if (orders.length === 0) {
    return <Empty icon="🧾" text="No orders yet." action={{ label: 'Browse the menu', onClick: props.onBrowse }} />;
  }

  const live = orders.filter((o) => !isOver(o.status));
  const past = orders.filter((o) => isOver(o.status));

  return (
    <div className="orders-view">
      <h1>Your orders</h1>
      {live.length > 0 && <NotifyButton />}
      {live.map((o) => (
        <TrackCard key={o.id} db={db} order={o} />
      ))}
      {past.length > 0 && <h2 className="section-title">Earlier</h2>}
      {past.map((o) => (
        <PastCard key={o.id} db={db} order={o} />
      ))}
    </div>
  );
}

function TrackCard({ db, order }: { db: SupabaseClient; order: Order }) {
  const steps = trackSteps(order);
  const [busy, setBusy] = useState(false);
  const canCancel = order.status === 'placed'; // The server refuses once the kitchen has accepted.

  async function cancel() {
    setBusy(true);
    try {
      await cancelOrder(db, order.id);
    } catch {
      // The list refreshes live; a failed cancel simply leaves it live.
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="panel track">
      <div className="track-head">
        <b className="code">#{order.code}</b>
        <span className="tag">{order.fulfilment === 'delivery' ? 'Delivery' : 'Pickup'}</span>
        <span className="spacer" />
        <b>₹{rupees(order.total_paise)}</b>
      </div>
      <ol className="steps">
        {steps.map((s, i) => (
          <li key={i} className={s.done ? 'done' : s.now ? 'now' : ''}>
            <span className="mk" />
            {s.label}
          </li>
        ))}
      </ol>
      {canCancel && (
        <button className="danger" disabled={busy} onClick={cancel}>
          Cancel order
        </button>
      )}
    </div>
  );
}

function PastCard({ db, order }: { db: SupabaseClient; order: Order }) {
  const [lines, setLines] = useState<OrderLine[] | null>(null);
  const [open, setOpen] = useState(false);
  useEffect(() => {
    if (open && !lines) void orderLines(db, order.id).then(setLines);
  }, [open, lines, db, order.id]);
  return (
    <div className="panel past">
      <button className="past-head" onClick={() => setOpen((o) => !o)}>
        <b className="code">#{order.code}</b>
        <span className="muted">{new Date(order.created_at).toLocaleDateString()}</span>
        <span className="spacer" />
        <span className={`statewd ${order.status}`}>
          {order.status === 'delivered' ? 'Delivered' : order.status === 'cancelled' ? 'Cancelled' : 'Rejected'}
        </span>
        <b>₹{rupees(order.total_paise)}</b>
      </button>
      {open && lines && (
        <ul className="past-lines">
          {lines.map((l, i) => (
            <li key={i}>
              {l.quantity}× {l.name}
              <span className="spacer" />₹{rupees(l.line_total_paise)}
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}

// ---------- Account ----------
function AccountView({ db, session }: { db: SupabaseClient; session: Session | null }) {
  if (!session) {
    return (
      <div className="account-view">
        <Auth db={db} />
      </div>
    );
  }
  const name = (session.user.user_metadata?.full_name as string | undefined) ?? '';
  const email = session.user.email ?? '';
  const initial = (name || email || '?').charAt(0).toUpperCase();
  return (
    <div className="account-view">
      <div className="profile">
        <div className="av">{initial}</div>
        <div>
          <b>{name || 'Your account'}</b>
          <p className="muted">{email}</p>
        </div>
      </div>
      <button className="quiet" onClick={() => db.auth.signOut()}>
        Sign out
      </button>
    </div>
  );
}

// ---------- Small shared bits ----------
function Loading() {
  return <div className="loading">Loading the menu…</div>;
}

function Empty({ icon, text, action }: { icon: string; text: string; action?: { label: string; onClick: () => void } }) {
  return (
    <div className="empty">
      <div className="empty-icon">{icon}</div>
      <p>{text}</p>
      {action && (
        <button onClick={action.onClick}>{action.label}</button>
      )}
    </div>
  );
}
