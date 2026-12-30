import type { Session, SupabaseClient } from '@supabase/supabase-js';
import { useEffect, useMemo, useState, type ReactNode } from 'react';
import { foodArt } from '../shared/foodArt';
import { DishImage, Icon, VegMark } from '../shared/ui';
import { Auth } from './Auth';
import { CartProvider, reconcile, useCart } from './cart';
import {
  cancelOrder,
  deliveryFeeFor,
  headline,
  isOver,
  orderLines,
  photoUrl,
  placeOrder,
  rupees,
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

  const logoUrl = kitchen ? photoUrl(db, kitchen.logo_path) : null;

  return (
    <div className="app">
      <Header kitchen={kitchen} logoUrl={logoUrl} view={view} setView={setView} cartCount={cart.count} />
      <OrderNotices key={session?.user.id ?? 'guest'} orders={orders} />
      <main className="wrap">
        {view === 'menu' && <MenuView db={db} kitchen={kitchen} logoUrl={logoUrl} menu={menu} onGoCart={() => setView('cart')} />}
        {view === 'cart' && (
          <CartView
            db={db}
            kitchen={kitchen}
            menu={menu}
            session={session}
            last={orders[0] ?? null}
            onBrowse={() => setView('menu')}
            onSignIn={() => setView('account')}
            onPlaced={() => setView('orders')}
          />
        )}
        {view === 'orders' && <OrdersView db={db} kitchen={kitchen} menu={menu} session={session} orders={orders} onBrowse={() => setView('menu')} onSignIn={() => setView('account')} />}
        {view === 'account' && <AccountView db={db} session={session} />}
      </main>
      <BottomNav view={view} setView={setView} cartCount={cart.count} />
    </div>
  );
}

// ---------- Header ----------
function Header(props: { kitchen: Kitchen | null; logoUrl: string | null; view: View; setView: (v: View) => void; cartCount: number }) {
  const { kitchen, logoUrl, view, setView, cartCount } = props;
  const link = (v: View, label: string) => (
    <button className={view === v ? 'on' : ''} aria-current={view === v ? 'page' : undefined} onClick={() => setView(v)}>
      {label}
    </button>
  );
  return (
    <header className="appbar">
      <button className="brand" onClick={() => setView('menu')}>
        {logoUrl && <img src={logoUrl} alt="" />}
        <b>{kitchen?.name ?? 'My Home Kitchen'}</b>
      </button>
      <nav className="top-nav" aria-label="Main">
        {link('menu', 'Menu')}
        {link('orders', 'Orders')}
        {link('account', 'Account')}
        <button className={`cart-btn ${view === 'cart' ? 'on' : ''}`} onClick={() => setView('cart')}>
          Cart{cartCount > 0 && <span className="badge">{cartCount}</span>}
        </button>
      </nav>
      <ThemeToggle />
      <a className="admin-link" href="/admin/" title="Kitchen staff sign-in" aria-label="Kitchen staff sign-in">
        <Icon name="lock" size={18} />
        <span className="admin-label">Staff</span>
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
      <Icon name={theme === 'dark' ? 'sun' : 'moon'} />
    </button>
  );
}

function BottomNav({ view, setView, cartCount }: { view: View; setView: (v: View) => void; cartCount: number }) {
  const items = [
    ['menu', 'menu', 'Menu'],
    ['cart', 'cart', 'Cart'],
    ['orders', 'ticket', 'Orders'],
    ['account', 'user', 'Account'],
  ] as const;
  return (
    <nav className="bottom-nav" aria-label="Main">
      {items.map(([v, icon, label]) => (
        <button key={v} className={view === v ? 'on' : ''} onClick={() => setView(v)}>
          <span className="bn-icon">
            <Icon name={icon} />
            {v === 'cart' && cartCount > 0 && <span className="badge">{cartCount}</span>}
          </span>
          {label}
        </button>
      ))}
    </nav>
  );
}

// ---------- Menu ----------
function Stepper({ id }: { id: string }) {
  const cart = useCart();
  const q = cart.qty(id);
  if (q === 0) {
    return (
      <button className="add" onClick={() => cart.add(id)}>
        Add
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
  return (
    <article className={`dish ${dish.is_sold_out ? 'sold-out' : ''}`}>
      <DishImage name={dish.name} isVeg={dish.is_veg} photo={photoUrl(db, dish.photo_path)} />
      <div className="dish-info">
        <h3>
          <VegMark veg={dish.is_veg} />
          {dish.name}
        </h3>
        {dish.description && <p className="muted">{dish.description}</p>}
        <div className="dish-foot">
          <b>₹{rupees(dish.price_paise)}</b>
          {dish.is_sold_out ? <span className="sold-tag">Sold out</span> : <Stepper id={dish.id} />}
        </div>
      </div>
    </article>
  );
}

type Section = { id: string; label: string; dishes: Dish[]; cover: Dish };

/** Follows the page as it scrolls, so the right bowl is marked. */
function useActiveSection(ids: string): string | null {
  const [active, setActive] = useState<string | null>(null);
  useEffect(() => {
    const list = ids.split(' ').filter(Boolean);
    const onScroll = () => {
      let at = list[0] ?? null;
      for (const id of list) {
        const top = document.getElementById(id)?.getBoundingClientRect().top;
        if (top !== undefined && top < 260) at = id;
      }
      setActive(at);
    };
    onScroll();
    window.addEventListener('scroll', onScroll, { passive: true });
    return () => window.removeEventListener('scroll', onScroll);
  }, [ids]);
  return active;
}

function CategoryNav({ sections, active }: { sections: Section[]; active: string | null }) {
  if (sections.length <= 1) return null;
  return (
    <nav className="catnav" aria-label="Menu categories">
      {sections.map((s) => (
        <button
          key={s.id}
          className={s.id === active ? 'on' : ''}
          onClick={() => document.getElementById(s.id)?.scrollIntoView({ behavior: 'smooth', block: 'start' })}
        >
          <span className="bowl">
            <img src={foodArt(s.cover.name, s.cover.is_veg)} alt="" />
          </span>
          {s.label}
        </button>
      ))}
    </nav>
  );
}

function MenuView(props: { db: SupabaseClient; kitchen: Kitchen | null; logoUrl: string | null; menu: Menu | null; onGoCart: () => void }) {
  const { db, kitchen, logoUrl, menu } = props;
  const cart = useCart();
  const [query, setQuery] = useState('');
  const [vegOnly, setVegOnly] = useState(false);

  const words = query.trim().toLowerCase();
  const sections = useMemo<Section[]>(() => {
    if (!menu) return [];
    const shown = menu.dishes.filter((d) => !d.is_hidden && (!vegOnly || d.is_veg) && d.name.toLowerCase().includes(words));
    const make = (id: string, label: string, dishes: Dish[]): Section[] => (dishes[0] ? [{ id, label, dishes, cover: dishes[0] }] : []);
    return [
      ...(words ? [] : make('sec-specials', "Today's specials", shown.filter((d) => d.is_special))),
      ...menu.categories
        .filter((c) => !c.is_hidden)
        .flatMap((c) => make(`sec-${c.id}`, c.name, shown.filter((d) => d.category_id === c.id))),
    ];
  }, [menu, vegOnly, words]);
  const active = useActiveSection(sections.map((s) => s.id).join(' '));

  if (!menu) return <Loading />;

  const lines = cartLines(menu, cart.lines);
  const total = lines.reduce((sum, l) => sum + l.dish.price_paise * l.q, 0);

  return (
    <div className="menu-view">
      {kitchen && <Hero kitchen={kitchen} />}
      <div className="menu-cols">
        <div className="menu-main">
          <CategoryNav sections={sections} active={active} />
          <div className="menu-tools">
            <input className="search" type="search" aria-label="Search for a dish" placeholder="Search for a dish" value={query} onChange={(e) => setQuery(e.target.value)} />
            <button type="button" className="veg-toggle" aria-pressed={vegOnly} onClick={() => setVegOnly((v) => !v)}>
              <VegMark veg /> Veg only
            </button>
          </div>
          {sections.map((s) => (
            <section key={s.id} id={s.id}>
              <h2>{s.label}</h2>
              <div className="dish-list">
                {s.dishes.map((d) => (
                  <DishCard key={d.id} db={db} dish={d} />
                ))}
              </div>
            </section>
          ))}
          {sections.length === 0 && <Empty text={words || vegOnly ? 'No dishes match. Try another word.' : 'The menu is being prepared. Please look again soon.'} />}
        </div>
        <aside className="side-slip">
          {kitchen && lines.length > 0 ? (
            <Slip kitchen={kitchen} lines={lines} delivery={kitchen.offers_delivery}>
              <button className="btn" onClick={props.onGoCart}>
                Check out
              </button>
            </Slip>
          ) : (
            <div className="slip">
              <h2>Your order</h2>
              <p className="muted">Add a dish and your bill appears here.</p>
            </div>
          )}
        </aside>
      </div>

      {cart.count > 0 && (
        <button className="cart-bar" onClick={props.onGoCart}>
          <span>
            {cart.count} item{cart.count > 1 ? 's' : ''}, ₹{rupees(total)}
          </span>
          <span>View cart</span>
        </button>
      )}

      {kitchen && <Footer kitchen={kitchen} logoUrl={logoUrl} />}
    </div>
  );
}

function Hero({ kitchen }: { kitchen: Kitchen }) {
  const ways = kitchen.offers_delivery && kitchen.offers_pickup ? 'Delivery or pickup' : kitchen.offers_delivery ? 'Delivery' : 'Pickup';
  const deal =
    kitchen.offers_delivery && kitchen.free_delivery_above_paise != null
      ? `, free delivery over ₹${rupees(kitchen.free_delivery_above_paise)}`
      : '';
  return (
    <div className="hero">
      <div className="hero-text">
        <h1>{kitchen.tagline || 'Cooked at home, today.'}</h1>
        <p className={`status ${kitchen.is_open ? 'open' : 'closed'}`}>{kitchen.is_open ? 'Open now' : 'Closed now'}</p>
        <p className="muted">{kitchen.is_open ? `${ways}${deal}` : kitchen.closed_message || 'Orders open again soon.'}</p>
      </div>
      <div className="hero-food" aria-hidden="true">
        <img src={foodArt('Butter Roti', true)} alt="" />
        <img src={foodArt('Deluxe Thali', true)} alt="" />
        <img src={foodArt('Butter Chicken', false)} alt="" />
      </div>
    </div>
  );
}

type CartLine = { dish: Dish; q: number };

function cartLines(menu: Menu | null, lines: Record<string, number>): CartLine[] {
  const byId = new Map((menu?.dishes ?? []).map((d) => [d.id, d]));
  return Object.entries(lines)
    .map(([id, q]) => ({ dish: byId.get(id), q }))
    .filter((l): l is CartLine => !!l.dish);
}

/** The bill, on the kind of paper it is printed on. */
function Slip({ kitchen, lines, delivery, edit, children }: { kitchen: Kitchen; lines: CartLine[]; delivery: boolean; edit?: boolean; children?: ReactNode }) {
  const items = lines.reduce((sum, l) => sum + l.dish.price_paise * l.q, 0);
  const fee = delivery ? deliveryFeeFor(kitchen, items) : 0;
  return (
    <div className="slip">
      <h2>Your order</h2>
      {lines.map((l) => (
        <div key={l.dish.id} className="slip-line">
          <img src={foodArt(l.dish.name, l.dish.is_veg)} alt="" />
          <span className="slip-name">{l.dish.name}</span>
          {edit ? <Stepper id={l.dish.id} /> : <span className="muted">× {l.q}</span>}
          <b>₹{rupees(l.dish.price_paise * l.q)}</b>
        </div>
      ))}
      <hr />
      <div className="slip-line">
        <span className="slip-name muted">Food</span>₹{rupees(items)}
      </div>
      {delivery && (
        <div className="slip-line">
          <span className="slip-name muted">Delivery</span>
          {fee === 0 ? 'Free' : `₹${rupees(fee)}`}
        </div>
      )}
      <hr />
      <div className="slip-line slip-total">
        <span className="slip-name">To pay</span>₹{rupees(items + fee)}
      </div>
      {children}
    </div>
  );
}

function Footer({ kitchen, logoUrl }: { kitchen: Kitchen; logoUrl: string | null }) {
  const hasContact = kitchen.address || kitchen.phone || kitchen.hours_text;
  return (
    <footer className="shop-footer">
      <div className="foot-brand">
        {logoUrl && <img src={logoUrl} alt="" />}
        <b>{kitchen.name}</b>
      </div>
      {hasContact && (
        <div className="foot-info">
          {kitchen.address && <span>{kitchen.address}</span>}
          {kitchen.phone && (
            <span>
              <a href={`tel:${kitchen.phone}`}>{kitchen.phone}</a>
            </span>
          )}
          {kitchen.hours_text && <span>{kitchen.hours_text}</span>}
        </div>
      )}
    </footer>
  );
}

// ---------- Cart + checkout ----------
function CartView(props: {
  db: SupabaseClient;
  kitchen: Kitchen | null;
  menu: Menu | null;
  session: Session | null;
  last: Order | null;
  onBrowse: () => void;
  onSignIn: () => void;
  onPlaced: () => void;
}) {
  const { db, kitchen, menu, session, last } = props;
  const cart = useCart();
  const [delivery, setDelivery] = useState(true);
  const [name, setName] = useState('');
  const [phone, setPhone] = useState('');
  const [address, setAddress] = useState('');
  const [note, setNote] = useState('');
  const [payment, setPayment] = useState<'cash' | 'upi'>('cash');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const lines = cartLines(menu, cart.lines);

  // Start from the details of the last order; never over something being typed.
  const lastId = last?.id;
  useEffect(() => {
    if (!last) return;
    setName((v) => v || last.customer_name || '');
    setPhone((v) => v || last.customer_phone || '');
    setAddress((v) => v || last.address || '');
  }, [lastId]); // eslint-disable-line react-hooks/exhaustive-deps

  useEffect(() => {
    if (kitchen) {
      if (!kitchen.offers_delivery && kitchen.offers_pickup) setDelivery(false);
      if (!kitchen.offers_pickup && kitchen.offers_delivery) setDelivery(true);
    }
  }, [kitchen]);

  if (lines.length === 0) {
    return <Empty text="Your cart is empty." action={{ label: 'See the menu', onClick: props.onBrowse }} />;
  }
  if (!kitchen) return <Loading />;

  const itemsTotal = lines.reduce((sum, l) => sum + l.dish.price_paise * l.q, 0);
  const fee = delivery ? deliveryFeeFor(kitchen, itemsTotal) : 0;
  const total = itemsTotal + fee;
  const belowMin = itemsTotal < kitchen.min_order_paise;
  const closed = !kitchen.is_open;

  const canUpi = !!kitchen.upi_id;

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
        paymentMethod: canUpi ? payment : 'cash',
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
      <Slip kitchen={kitchen} lines={lines} delivery={delivery} edit />
      {belowMin && (
        <p className="warn">The smallest order is ₹{rupees(kitchen.min_order_paise)}. Add a little more to check out.</p>
      )}
      {closed && <p className="warn">The kitchen is closed right now, so it can't take new orders.</p>}

      {!session ? (
        <div className="panel">
          <h2>Sign in to order</h2>
          <Auth db={db} compact />
        </div>
      ) : (
        <div className="checkout">
          {kitchen.offers_delivery && kitchen.offers_pickup && (
            <div className="segment" role="group" aria-label="How to get it">
              <button className={delivery ? 'on' : ''} aria-pressed={delivery} onClick={() => setDelivery(true)}>
                Delivery
              </button>
              <button className={delivery ? '' : 'on'} aria-pressed={!delivery} onClick={() => setDelivery(false)}>
                Pickup
              </button>
            </div>
          )}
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
              Deliver to
              <textarea value={address} onChange={(e) => setAddress(e.target.value)} rows={2} />
            </label>
          )}
          <label>
            Note for the cook
            <input placeholder="For example, less spicy" value={note} onChange={(e) => setNote(e.target.value)} />
          </label>

          {canUpi ? (
            <div className="segment" role="group" aria-label="How to pay">
              <button className={payment === 'cash' ? 'on' : ''} aria-pressed={payment === 'cash'} onClick={() => setPayment('cash')}>
                Cash
              </button>
              <button className={payment === 'upi' ? 'on' : ''} aria-pressed={payment === 'upi'} onClick={() => setPayment('upi')}>
                UPI
              </button>
            </div>
          ) : (
            <p className="muted">Pay in cash when you get your food.</p>
          )}
          {payment === 'upi' && canUpi && (
            <p className="muted">
              Pay to UPI ID <b>{kitchen.upi_id}</b>. The kitchen marks it received.
            </p>
          )}

          {error && <p className="warn">{error}</p>}
          <button className="btn place" disabled={busy || belowMin || closed} onClick={place}>
            {busy ? 'Placing your order…' : `Place order, ₹${rupees(total)}`}
          </button>
        </div>
      )}
    </div>
  );
}

// ---------- Orders ----------
function OrdersView(props: { db: SupabaseClient; kitchen: Kitchen | null; menu: Menu | null; session: Session | null; orders: Order[]; onBrowse: () => void; onSignIn: () => void }) {
  const { db, session, orders } = props;

  if (!session) {
    return <Empty text="Sign in to see your orders." action={{ label: 'Sign in', onClick: props.onSignIn }} />;
  }
  if (orders.length === 0) {
    return <Empty text="No orders yet." action={{ label: 'See the menu', onClick: props.onBrowse }} />;
  }

  const live = orders.filter((o) => !isOver(o.status));
  const past = orders.filter((o) => isOver(o.status));

  return (
    <div className="orders-view">
      <h1>Your orders</h1>
      {live.length > 0 && <NotifyButton />}
      {live.map((o) => (
        <TrackCard key={o.id} db={db} order={o} menu={props.menu} phone={props.kitchen?.phone ?? null} />
      ))}
      {past.length > 0 && <h2>Earlier</h2>}
      {past.map((o) => (
        <PastCard key={o.id} db={db} order={o} />
      ))}
    </div>
  );
}

/** A gas ring seen from above. The flame burns only while the food is cooking. */
function Stove({ lit, name, isVeg }: { lit: boolean; name: string; isVeg: boolean }) {
  return (
    <div className={`stove ${lit ? 'lit' : ''}`} aria-hidden="true">
      <svg viewBox="0 0 290 236">
        <g className="grate">
          <path d="M145 6V34M145 202v28M24 118h28M238 118h28" />
          <circle cx="145" cy="118" r="100" />
        </g>
        <g className="flames">
          {Array.from({ length: 24 }, (_, k) => (
            <path key={k} transform={`rotate(${k * 15} 145 118) translate(145 12)`} d="M0-9C5-2 4 4 0 7-4 4-5-2 0-9Z" />
          ))}
        </g>
      </svg>
      <img src={foodArt(name, isVeg)} alt="" />
    </div>
  );
}

function TrackCard({ db, order, menu, phone }: { db: SupabaseClient; order: Order; menu: Menu | null; phone: string | null }) {
  const steps = trackSteps(order);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(false);
  const [lines, setLines] = useState<OrderLine[]>([]);
  const [now, setNow] = useState(() => Date.now());
  const canCancel = order.status === 'placed'; // The server refuses once the kitchen has accepted.

  useEffect(() => {
    let alive = true;
    orderLines(db, order.id).then(
      (got) => alive && setLines(got),
      () => {}, // The order still shows without its dish list.
    );
    return () => {
      alive = false;
    };
  }, [db, order.id]);
  useEffect(() => {
    const timer = setInterval(() => setNow(Date.now()), 20_000);
    return () => clearInterval(timer);
  }, []);

  const main = lines[0]?.name ?? 'Curry';
  const { title, text } = headline(order, Math.max(now, Date.now()));

  async function cancel() {
    setBusy(true);
    setError(false);
    try {
      await cancelOrder(db, order.id);
    } catch {
      setError(true);
    } finally {
      setBusy(false);
    }
  }

  return (
    <article className="track">
      <div className="track-head">
        <span>Order #{order.code}</span>
        <span>₹{rupees(order.total_paise)}</span>
      </div>
      <Stove lit={order.status === 'preparing'} name={main} isVeg={menu?.dishes.find((d) => d.name === main)?.is_veg ?? true} />
      <h2>{title}</h2>
      <p className="muted track-text">{text}</p>
      <ol className="steps">
        {steps.map((s, i) => (
          <li key={i} className={s.done ? 'done' : s.now ? 'now' : ''} aria-current={s.now ? 'step' : undefined}>
            <span className="mk">{(s.done || s.now) && <Icon name={s.now && order.status === 'preparing' ? 'menu' : 'check'} size={18} />}</span>
            {s.label}
          </li>
        ))}
      </ol>
      {lines.length > 0 && (
        <p className="muted track-items">{lines.map((l) => `${l.quantity} × ${l.name}`).join(', ')}</p>
      )}
      {error && <p className="warn">The order could not be cancelled. The kitchen may have started it.</p>}
      <div className="track-actions">
        {phone && (
          <a className="btn soft" href={`tel:${phone}`}>
            <Icon name="phone" size={18} /> Call the kitchen
          </a>
        )}
        {canCancel && (
          <button className="btn danger" disabled={busy} onClick={cancel}>
            Cancel order
          </button>
        )}
      </div>
    </article>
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
      <button className="btn soft" onClick={() => db.auth.signOut()}>
        Sign out
      </button>
    </div>
  );
}

// ---------- Small shared bits ----------
function Loading() {
  return <div className="loading">Loading the menu…</div>;
}

function Empty({ text, action }: { text: string; action?: { label: string; onClick: () => void } }) {
  return (
    <div className="empty">
      <img src={foodArt('Veg Thali', true)} alt="" />
      <p>{text}</p>
      {action && (
        <button className="btn" onClick={action.onClick}>{action.label}</button>
      )}
    </div>
  );
}
