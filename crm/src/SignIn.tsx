import type { SupabaseClient } from '@supabase/supabase-js';
import { useState, type FormEvent } from 'react';
import { Card, ErrorText } from './ui';

type StepProps = { db: SupabaseClient; onDone: () => Promise<void> };
type SignedInStepProps = StepProps & { onSignOut: () => Promise<void> };

const NETWORK_ERROR = 'Something went wrong. Check your connection and try again.';

export function SignInForm({ db, onDone }: StepProps) {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError('');
    const { error } = await db.auth.signInWithPassword({ email: email.trim(), password });
    if (error) {
      setError(error.code === 'invalid_credentials' ? 'Wrong email or password.' : NETWORK_ERROR);
    } else {
      await onDone();
    }
    setBusy(false);
  };

  return (
    <Card title="Kitchen Admin">
      <form onSubmit={submit}>
        <label>
          Email
          <input type="email" autoComplete="username" required value={email} onChange={(e) => setEmail(e.target.value)} />
        </label>
        <label>
          Password
          <input type="password" autoComplete="current-password" required value={password} onChange={(e) => setPassword(e.target.value)} />
        </label>
        {error && <ErrorText>{error}</ErrorText>}
        <button disabled={busy}>{busy ? 'Signing in…' : 'Sign in'}</button>
      </form>
      <a className="back-shop" href="/">← Back to the shop</a>
    </Card>
  );
}

export function EnrollForm({ db, onDone, onSignOut }: SignedInStepProps) {
  const [factor, setFactor] = useState<{ id: string; qr: string; secret: string } | null>(null);
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);

  const start = async () => {
    setBusy(true);
    setError('');
    try {
      // An abandoned earlier attempt would block a new one.
      const { data: factors, error: listError } = await db.auth.mfa.listFactors();
      if (listError) throw listError;
      for (const old of factors.all.filter((f) => f.status === 'unverified')) {
        const { error: removeError } = await db.auth.mfa.unenroll({ factorId: old.id });
        if (removeError) throw removeError;
      }
      const { data, error: enrollError } = await db.auth.mfa.enroll({ factorType: 'totp', issuer: 'Kitchen Admin' });
      if (enrollError) throw enrollError;
      setFactor({ id: data.id, qr: data.totp.qr_code, secret: data.totp.secret });
    } catch {
      setError(NETWORK_ERROR);
    }
    setBusy(false);
  };

  return (
    <Card title="Protect your account">
      <p>Admin access needs a code from an authenticator app, such as Google Authenticator.</p>
      {factor ? (
        <>
          <p>Scan this with the app, then type the code it shows.</p>
          <img className="qr" src={factor.qr} alt="QR code for your authenticator app" />
          <p className="muted">Can't scan? Enter this key: <code>{factor.secret}</code></p>
          <CodeForm db={db} factorId={factor.id} onDone={onDone} />
        </>
      ) : (
        <button disabled={busy} onClick={() => void start()}>{busy ? 'Preparing…' : 'Set up'}</button>
      )}
      {error && <ErrorText>{error}</ErrorText>}
      <button className="quiet" onClick={() => void onSignOut()}>Sign out</button>
    </Card>
  );
}

export function VerifyForm({ db, factorId, onDone, onSignOut }: SignedInStepProps & { factorId: string }) {
  return (
    <Card title="Enter your code">
      <p>Open your authenticator app and type the 6-digit code.</p>
      <CodeForm db={db} factorId={factorId} onDone={onDone} />
      <button className="quiet" onClick={() => void onSignOut()}>Sign out</button>
    </Card>
  );
}

function CodeForm({ db, factorId, onDone }: StepProps & { factorId: string }) {
  const [code, setCode] = useState('');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError('');
    const { error } = await db.auth.mfa.challengeAndVerify({ factorId, code });
    if (error) {
      setError(error.code === 'mfa_verification_failed' ? 'That code is not right. Try the newest one.' : NETWORK_ERROR);
      setCode('');
    } else {
      await onDone();
    }
    setBusy(false);
  };

  return (
    <form onSubmit={submit}>
      <label>
        6-digit code
        <input
          className="code"
          inputMode="numeric"
          autoComplete="one-time-code"
          pattern="[0-9]{6}"
          maxLength={6}
          required
          value={code}
          onChange={(e) => setCode(e.target.value.replace(/\D/g, ''))}
        />
      </label>
      {error && <ErrorText>{error}</ErrorText>}
      <button disabled={busy}>{busy ? 'Checking…' : 'Continue'}</button>
    </form>
  );
}
