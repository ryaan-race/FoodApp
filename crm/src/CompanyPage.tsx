import type { SupabaseClient } from '@supabase/supabase-js';
import { useCallback, useEffect, useState, type FormEvent } from 'react';
import { AlertsCard } from './AlertsCard';
import { BackupCard } from './BackupCard';
import { photoUrl, rupees, toPaise, uploadPhoto } from './menu';
import { ErrorText } from './ui';

type Settings = {
  name: string;
  tagline: string;
  address: string;
  phone: string | null;
  hours_text: string;
  logo_path: string | null;
  is_open: boolean;
  closed_message: string;
  offers_delivery: boolean;
  offers_pickup: boolean;
  min_order_paise: number;
  delivery_fee_paise: number;
  free_delivery_above_paise: number | null;
  upi_id: string | null;
};

const COLUMNS =
  'name, tagline, address, phone, hours_text, logo_path, is_open, closed_message, ' +
  'offers_delivery, offers_pickup, min_order_paise, delivery_fee_paise, free_delivery_above_paise, upi_id';

export function CompanyPage({ db, owner }: { db: SupabaseClient; owner: boolean }) {
  const [saved, setSaved] = useState<Settings | null>(null);
  const [failed, setFailed] = useState(false);

  const load = useCallback(async () => {
    setFailed(false);
    const { data, error } = await db.from('kitchen_settings').select(COLUMNS).single<Settings>();
    if (error) setFailed(true);
    else setSaved(data);
  }, [db]);

  useEffect(() => void load(), [load]);

  const save = async (changes: Partial<Settings>) => {
    const { data, error } = await db
      .from('kitchen_settings')
      .update(changes)
      .eq('id', true)
      .select(COLUMNS)
      .single<Settings>();
    if (error) return false;
    setSaved(data);
    return true;
  };

  if (failed) {
    return (
      <section className="panel">
        <ErrorText>Could not load the company settings.</ErrorText>
        <button onClick={() => void load()}>Try again</button>
      </section>
    );
  }
  if (!saved) return <p role="status">Loading…</p>;

  return (
    <div className="grid2">
      <ProfileCard db={db} initial={saved} save={save} />
      <StatusCard initial={saved} save={save} />
      <DeliveryCard initial={saved} save={save} />
      <PaymentsCard initial={saved} save={save} />
      {owner && <AlertsCard db={db} />}
      {owner && <BackupCard db={db} />}
    </div>
  );
}

type Save = (changes: Partial<Settings>) => Promise<boolean>;
type State = 'idle' | 'saving' | 'saved' | 'failed';

function Saver({ state }: { state: State }) {
  if (state === 'failed') return <ErrorText>Not saved. Check your connection and try again.</ErrorText>;
  if (state === 'saved') return <p className="saved-note" role="status">Saved ✓</p>;
  return null;
}

function ProfileCard({ db, initial, save }: { db: SupabaseClient; initial: Settings; save: Save }) {
  const [name, setName] = useState(initial.name);
  const [tagline, setTagline] = useState(initial.tagline ?? '');
  const [address, setAddress] = useState(initial.address ?? '');
  const [phone, setPhone] = useState(initial.phone ?? '');
  const [hours, setHours] = useState(initial.hours_text ?? '');
  const [logoPath, setLogoPath] = useState<string | null>(initial.logo_path ?? null);
  const [uploading, setUploading] = useState(false);
  const [state, setState] = useState<State>('idle');

  const pickLogo = async (file: File) => {
    setUploading(true);
    const path = await uploadPhoto(db, file).catch(() => null);
    if (path) {
      setLogoPath(path);
      await save({ logo_path: path });
    }
    setUploading(false);
  };

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    setState('saving');
    const ok = await save({
      name: name.trim(),
      tagline: tagline.trim(),
      address: address.trim(),
      phone: phone.replace(/[\s-]/g, '') || null,
      hours_text: hours.trim(),
      logo_path: logoPath,
    });
    setState(ok ? 'saved' : 'failed');
  };

  const logo = photoUrl(db, logoPath);
  return (
    <section className="panel">
      <h2>🏪 Business profile</h2>
      <form onSubmit={submit} onChange={() => setState('idle')}>
        <label>
          Logo
          <div className="logo-up">
            <span className="logo-prev">{logo ? <img src={logo} alt="" /> : '🍲'}</span>
            <input type="file" accept="image/*" aria-label="Upload logo" onChange={(e) => { const f = e.target.files?.[0]; if (f) void pickLogo(f); }} />
          </div>
        </label>
        {uploading && <p role="status">Adding logo…</p>}
        <label>
          Kitchen name
          <input required maxLength={60} pattern=".*\S.*" value={name} onChange={(e) => setName(e.target.value)} />
        </label>
        <label>
          Tagline
          <input maxLength={120} value={tagline} onChange={(e) => setTagline(e.target.value)} />
        </label>
        <label>
          Address
          <input maxLength={200} value={address} onChange={(e) => setAddress(e.target.value)} />
        </label>
        <label>
          Phone number for customers
          <input type="tel" pattern="\+?[0-9 \-]{10,20}" title="10 to 15 digits" value={phone} onChange={(e) => setPhone(e.target.value)} />
        </label>
        <label>
          Opening hours (shown to customers)
          <input maxLength={200} placeholder="e.g. Mon–Sat 11am–10pm, Sun closed" value={hours} onChange={(e) => setHours(e.target.value)} />
        </label>
        <button disabled={state === 'saving' || uploading}>{state === 'saving' ? 'Saving…' : 'Save profile'}</button>
        <Saver state={state} />
      </form>
    </section>
  );
}

function StatusCard({ initial, save }: { initial: Settings; save: Save }) {
  const [isOpen, setIsOpen] = useState(initial.is_open);
  const [message, setMessage] = useState(initial.closed_message);
  const [busy, setBusy] = useState(false);
  const [state, setState] = useState<State>('idle');

  const toggle = async () => {
    setBusy(true);
    const ok = await save({ is_open: !isOpen });
    if (ok) setIsOpen(!isOpen);
    setState(ok ? 'idle' : 'failed');
    setBusy(false);
  };

  const saveMessage = async (event: FormEvent) => {
    event.preventDefault();
    setState('saving');
    setState((await save({ closed_message: message.trim() })) ? 'saved' : 'failed');
  };

  return (
    <section className={`panel status-card ${isOpen ? 'open' : 'closed'}`} style={{ display: 'block' }}>
      <div className="status-card" style={{ marginBottom: 16 }}>
        <div className="sp">
          <h1>The kitchen is {isOpen ? 'open' : 'closed'}</h1>
          <p className="muted">Customers see this in the app straight away. Orders are only accepted while open.</p>
        </div>
        <button className={isOpen ? 'quiet' : 'gn'} disabled={busy} onClick={() => void toggle()}>
          {isOpen ? 'Close kitchen' : 'Open kitchen'}
        </button>
      </div>
      <form onSubmit={saveMessage} onChange={() => setState('idle')}>
        <label>
          Message shown while closed
          <textarea rows={2} maxLength={200} value={message} onChange={(e) => setMessage(e.target.value)} />
        </label>
        <button className="quiet" disabled={state === 'saving'}>Save message</button>
        <Saver state={state} />
      </form>
    </section>
  );
}

function DeliveryCard({ initial, save }: { initial: Settings; save: Save }) {
  const [delivery, setDelivery] = useState(initial.offers_delivery);
  const [pickup, setPickup] = useState(initial.offers_pickup);
  const [minOrder, setMinOrder] = useState(rupees(initial.min_order_paise ?? 0));
  const [fee, setFee] = useState(rupees(initial.delivery_fee_paise ?? 0));
  const [freeAbove, setFreeAbove] = useState(initial.free_delivery_above_paise == null ? '' : rupees(initial.free_delivery_above_paise));
  const [state, setState] = useState<State>('idle');
  const [error, setError] = useState('');

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    const min = toPaise(minOrder) ?? 0;
    const feePaise = toPaise(fee) ?? 0;
    const free = freeAbove.trim() === '' ? null : toPaise(freeAbove);
    if (free === null && freeAbove.trim() !== '') { setError('Enter the free-delivery amount in rupees, or leave it blank.'); return; }
    setError('');
    setState('saving');
    const ok = await save({
      offers_delivery: delivery,
      offers_pickup: pickup,
      min_order_paise: min,
      delivery_fee_paise: feePaise,
      free_delivery_above_paise: free,
    });
    setState(ok ? 'saved' : 'failed');
  };

  return (
    <section className="panel">
      <h2>🛵 Delivery &amp; orders</h2>
      <form onSubmit={submit} onChange={() => setState('idle')}>
        <div className="switch-row">
          <div className="tx"><b>Home delivery</b><p>Deliver orders to customers</p></div>
          <label style={{ margin: 0 }}><input type="checkbox" checked={delivery} aria-label="Home delivery" onChange={(e) => setDelivery(e.target.checked)} /></label>
        </div>
        <div className="switch-row">
          <div className="tx"><b>Self pickup</b><p>Customers collect from the kitchen</p></div>
          <label style={{ margin: 0 }}><input type="checkbox" checked={pickup} aria-label="Self pickup" onChange={(e) => setPickup(e.target.checked)} /></label>
        </div>
        <label>
          Minimum order (₹)
          <input inputMode="decimal" value={minOrder} onChange={(e) => setMinOrder(e.target.value)} />
        </label>
        <div className="two">
          <label>Delivery fee (₹)<input inputMode="decimal" value={fee} onChange={(e) => setFee(e.target.value)} /></label>
          <label>Free delivery above (₹)<input inputMode="decimal" placeholder="optional" value={freeAbove} onChange={(e) => setFreeAbove(e.target.value)} /></label>
        </div>
        {error && <ErrorText>{error}</ErrorText>}
        <button disabled={state === 'saving'}>{state === 'saving' ? 'Saving…' : 'Save delivery settings'}</button>
        <Saver state={state} />
      </form>
    </section>
  );
}

function PaymentsCard({ initial, save }: { initial: Settings; save: Save }) {
  const [upi, setUpi] = useState(initial.upi_id ?? '');
  const [state, setState] = useState<State>('idle');

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    setState('saving');
    setState((await save({ upi_id: upi.trim() || null })) ? 'saved' : 'failed');
  };

  return (
    <section className="panel">
      <h2>💳 Payments</h2>
      <form onSubmit={submit} onChange={() => setState('idle')}>
        <p className="muted">Customers always pay cash on delivery or pickup. Add a UPI ID to also accept UPI.</p>
        <label>
          UPI ID
          <input placeholder="e.g. myhomekitchen@upi" pattern="[a-zA-Z0-9.\-_]{2,64}@[a-zA-Z]{2,64}" title="Like name@bank" value={upi} onChange={(e) => setUpi(e.target.value)} />
        </label>
        <button disabled={state === 'saving'}>{state === 'saving' ? 'Saving…' : 'Save payments'}</button>
        <Saver state={state} />
      </form>
    </section>
  );
}
