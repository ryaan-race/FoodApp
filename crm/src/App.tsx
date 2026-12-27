import type { SupabaseClient } from '@supabase/supabase-js';
import { useCallback, useEffect, useRef, useState } from 'react';
import { getAccess, type Access } from './access';
import { KitchenPage } from './KitchenPage';
import { MenuPage } from './MenuPage';
import { OrdersPage } from './OrdersPage';
import { EnrollForm, SignInForm, VerifyForm } from './SignIn';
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
      return <Home db={db} email={access.email} onSignOut={signOut} />;
  }
}

function Home({ db, email, onSignOut }: { db: SupabaseClient; email: string; onSignOut: () => Promise<void> }) {
  const [tab, setTab] = useState<'orders' | 'menu' | 'kitchen'>('orders');
  return (
    <div className="shell">
      <header className="topbar">
        <strong>Kitchen Admin</strong>
        <nav className="tabs">
          <button className={tab === 'orders' ? 'tab on' : 'tab'} onClick={() => setTab('orders')}>Orders</button>
          <button className={tab === 'menu' ? 'tab on' : 'tab'} onClick={() => setTab('menu')}>Menu</button>
          <button className={tab === 'kitchen' ? 'tab on' : 'tab'} onClick={() => setTab('kitchen')}>Kitchen</button>
        </nav>
        <span className="muted email">{email}</span>
        <button className="quiet" onClick={() => void onSignOut()}>Sign out</button>
      </header>
      <main>
        {tab === 'orders' && <OrdersPage db={db} />}
        {tab === 'menu' && <MenuPage db={db} />}
        {tab === 'kitchen' && <KitchenPage db={db} />}
      </main>
    </div>
  );
}
