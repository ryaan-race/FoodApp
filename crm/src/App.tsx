import type { SupabaseClient } from '@supabase/supabase-js';
import { useCallback, useEffect, useRef, useState } from 'react';
import { getAccess, type Access } from './access';
import { CompanyPage } from './CompanyPage';
import { MenuPage } from './MenuPage';
import { OrdersPage } from './OrdersPage';
import { EnrollForm, SignInForm, VerifyForm } from './SignIn';
import type { Role } from './members';
import { Icon, Switch } from './shared/ui';
import { TeamPage } from './TeamPage';
import { TodayAside, TodayPage } from './TodayPage';
import { Card, ErrorText } from './ui';

export function App({ db }: { db: SupabaseClient | null }) {
  if (!db) {
    return (
      <Card title="Connect the database">
        <p>
          The CRM is installed correctly but has no database yet. Set <code>VITE_SUPABASE_URL</code> and{' '}
          <code>VITE_SUPABASE_PUBLISHABLE_KEY</code>, then build it again. The README has the steps.
        </p>
      </Card>
    );
  }
  return <Gate db={db} />;
}

function Gate({ db }: { db: SupabaseClient }) {
  const [access, setAccess] = useState<Access | null>(null);
  const [failed, setFailed] = useState(false);
  const latest = useRef(0);

  const refresh = useCallback(async () => {
    const run = ++latest.current;
    setFailed(false);
    try {
      const next = await getAccess(db);
      if (run === latest.current) setAccess(next);
    } catch {
      if (run === latest.current) setFailed(true);
    }
  }, [db]);

  useEffect(() => {
    void refresh();
    const { data } = db.auth.onAuthStateChange((event) => {
      // Supabase calls made inside this callback can deadlock, so step out of it first.
      if (event === 'SIGNED_OUT' || event === 'SIGNED_IN') setTimeout(() => void refresh(), 0);
    });
    return () => data.subscription.unsubscribe();
  }, [db, refresh]);

  const signOut = async () => {
    await db.auth.signOut({ scope: 'local' });
    await refresh();
  };

  if (failed) {
    return (
      <Card title="Could not connect">
        <ErrorText>Check your internet connection and try again.</ErrorText>
        <button onClick={() => void refresh()}>Try again</button>
      </Card>
    );
  }
  if (!access) return <Card title="Deepu Kitchen"><p role="status">Loading…</p></Card>;

  switch (access.step) {
    case 'signed-out':
      return <SignInForm db={db} onDone={refresh} />;
    case 'not-admin':
      return (
        <Card title="No admin access">
          <p>{access.email} is signed in but is not on the admin list.</p>
          <button onClick={() => void signOut()}>Sign out</button>
        </Card>
      );
    case 'enroll':
      return <EnrollForm db={db} onDone={refresh} onSignOut={signOut} />;
    case 'verify':
      return <VerifyForm db={db} factorId={access.factorId} onDone={refresh} onSignOut={signOut} />;
    case 'ready':
      return <Home db={db} email={access.email} role={access.role} onSignOut={signOut} onAccessChange={() => void refresh()} />;
  }
}

type Tab = 'orders' | 'menu' | 'today' | 'kitchen' | 'team';

const TABS = [
  ['orders', 'ticket', 'Orders'],
  ['menu', 'menu', 'Menu'],
  ['today', 'chart', 'Today'],
  ['kitchen', 'store', 'Kitchen'],
  ['team', 'team', 'Team'],
] as const;

type HomeProps = { db: SupabaseClient; email: string; role: Role; onSignOut: () => Promise<void>; onAccessChange: () => void };

function Home({ db, email, role, onSignOut, onAccessChange }: HomeProps) {
  const [tab, setTab] = useState<Tab>('orders');
  // The database refuses everything but orders for staff; this only tidies the screen.
  const manager = role !== 'staff';
  const tabs = manager ? TABS : TABS.slice(0, 1);
  return (
    <div className="admin">
      <nav className={`nav ${manager ? '' : 'single'}`} aria-label="Main">
        {tabs.map(([key, icon, label]) => (
          <button key={key} className={tab === key ? 'on' : ''} aria-current={tab === key ? 'page' : undefined} onClick={() => setTab(key)}>
            <Icon name={icon} size={25} />
            {label}
          </button>
        ))}
      </nav>
      <div className="main">
        <header className="top">
          <h1>{TABS.find(([key]) => key === tab)![2]}</h1>
          <OpenSwitch db={db} canChange={manager} />
          <a className="top-link" href="/" title="Open the website" aria-label="View shop">
            <Icon name="shop" size={21} />
          </a>
          <button className="top-link" title={`Sign out ${email}`} aria-label="Sign out" onClick={() => void onSignOut()}>
            <Icon name="out" size={21} />
          </button>
        </header>
        <main className="content">
          {tab === 'orders' && <OrdersPage db={db} />}
          {tab === 'menu' && (
            <div className="with-aside">
              <MenuPage db={db} />
              <TodayAside db={db} />
            </div>
          )}
          {tab === 'today' && <TodayPage db={db} />}
          {tab === 'kitchen' && <CompanyPage db={db} owner={role === 'owner'} />}
          {tab === 'team' && <TeamPage db={db} email={email} onAccessChange={onAccessChange} />}
        </main>
      </div>
    </div>
  );
}

/** Opens or closes the kitchen from any page. Staff see it but cannot change it. */
function OpenSwitch({ db, canChange }: { db: SupabaseClient; canChange: boolean }) {
  const [open, setOpen] = useState<boolean | null>(null);
  const [busy, setBusy] = useState(false);
  const [failed, setFailed] = useState(false);

  useEffect(() => {
    const load = async () => {
      const { data } = await db.from('kitchen_settings').select('is_open').single<{ is_open: boolean }>();
      if (data) setOpen(data.is_open);
    };
    void load();
    const live = db
      .channel('kitchen-open')
      .on('postgres_changes', { event: '*', schema: 'public', table: 'kitchen_settings' }, () => void load())
      .subscribe();
    return () => void db.removeChannel(live);
  }, [db]);

  if (open === null) return null;
  const change = async (next: boolean) => {
    setBusy(true);
    const { error } = await db.from('kitchen_settings').update({ is_open: next }).eq('id', true).select('is_open').single();
    setFailed(!!error);
    if (!error) setOpen(next);
    setBusy(false);
  };
  return (
    <div className="open-switch">
      <b className={failed ? 'unpaid' : open ? 'paid' : 'unpaid'}>{failed ? 'Not saved' : open ? 'Open' : 'Closed'}</b>
      {canChange && <Switch on={open} label="Kitchen open" disabled={busy} onChange={(next) => void change(next)} />}
    </div>
  );
}
