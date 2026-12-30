import type { SupabaseClient } from '@supabase/supabase-js';
import { useCallback, useEffect, useRef, useState } from 'react';
import { getAccess, type Access } from './access';
import { CompanyPage } from './CompanyPage';
import { DashboardPage } from './DashboardPage';
import { MenuPage } from './MenuPage';
import { OrdersPage } from './OrdersPage';
import { EnrollForm, SignInForm, VerifyForm } from './SignIn';
import type { Role } from './members';
import { UsersPage } from './UsersPage';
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
  if (!access) return <Card title="Kitchen Admin"><p role="status">Loading…</p></Card>;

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
      return <Home db={db} email={access.email} role={access.role} onSignOut={signOut} />;
  }
}

type Tab = 'dashboard' | 'orders' | 'menu' | 'company' | 'users';

const TITLES: Record<Tab, [string, string]> = {
  dashboard: ['Dashboard', 'Your kitchen at a glance'],
  orders: ['Live Orders', 'Updates in real time'],
  menu: ['Menu', 'Dishes, categories & photos'],
  company: ['Company settings', 'Profile, hours, delivery & payments'],
  users: ['Team & access', 'Who can sign in to the admin console'],
};

function Home({ db, email, role, onSignOut }: { db: SupabaseClient; email: string; role: Role; onSignOut: () => Promise<void> }) {
  // The database refuses everything but orders for staff; this only tidies the screen.
  const manager = role !== 'staff';
  const [tab, setTab] = useState<Tab>('orders');
  const [title, subtitle] = TITLES[tab];
  const navButton = (key: Tab, icon: string, label: string) => (
    <button className={tab === key ? 'on' : ''} aria-current={tab === key} onClick={() => setTab(key)}>
      <span className="i" aria-hidden="true">{icon}</span>
      {label}
    </button>
  );
  return (
    <div className="admin">
      <aside className="side">
        <div className="brand">
          <span className="logo" aria-hidden="true">🍲</span>
          <div><b>Kitchen Admin</b><small>Home Kitchen</small></div>
        </div>
        <nav className="nav">
          {manager && navButton('dashboard', '▦', 'Dashboard')}
          {navButton('orders', '🧾', 'Orders')}
          {manager && (
            <>
              {navButton('menu', '🍽️', 'Menu')}
              <div className="group">Settings</div>
              {navButton('company', '🏪', 'Company')}
              {navButton('users', '👥', 'Users')}
            </>
          )}
        </nav>
        <a className="view-shop" href="/" title="Open the customer shop in this tab">
          🛍️ View shop
        </a>
        <div className="me">
          <span className="av" aria-hidden="true">{(email[0] ?? '?').toUpperCase()}</span>
          <div className="who"><b>Signed in</b><small>{email}</small></div>
          <button title="Sign out" aria-label="Sign out" onClick={() => void onSignOut()}>⎋</button>
        </div>
      </aside>
      <div className="main">
        <header className="appbar">
          <div className="title"><h1>{title}</h1><p>{subtitle}</p></div>
          <span className="sp" />
        </header>
        <div className="content">
          {tab === 'dashboard' && <DashboardPage db={db} onGoToOrders={() => setTab('orders')} />}
          {tab === 'orders' && <OrdersPage db={db} />}
          {tab === 'menu' && <MenuPage db={db} />}
          {tab === 'company' && <CompanyPage db={db} owner={role === 'owner'} />}
          {tab === 'users' && <UsersPage db={db} email={email} />}
        </div>
      </div>
    </div>
  );
}
