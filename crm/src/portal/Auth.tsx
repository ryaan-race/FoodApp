import type { SupabaseClient } from '@supabase/supabase-js';
import { useState, type FormEvent } from 'react';

const WEB_GOOGLE = import.meta.env.VITE_GOOGLE_ENABLED === 'true';

export function Auth({ db, compact = false }: { db: SupabaseClient; compact?: boolean }) {
  const [mode, setMode] = useState<'in' | 'up'>('in');
  const [name, setName] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [busy, setBusy] = useState(false);
  const [msg, setMsg] = useState<string | null>(null);

  async function submit(e: FormEvent) {
    e.preventDefault();
    setMsg(null);
    if (!email.includes('@')) return setMsg('Enter a valid email address.');
    if (password.length < 6) return setMsg('Password must be at least 6 characters.');
    if (mode === 'up' && !name.trim()) return setMsg('Please enter your name.');
    setBusy(true);
    try {
      if (mode === 'up') {
        const { data, error } = await db.auth.signUp({
          email,
          password,
          options: { data: { full_name: name.trim() } },
        });
        if (error) throw error;
        if (!data.session) {
          setMode('in');
          setMsg('Account created. Check your email to confirm, then sign in.');
        }
      } else {
        const { error } = await db.auth.signInWithPassword({ email, password });
        if (error) throw error;
      }
    } catch (err) {
      setMsg(err instanceof Error ? err.message : 'Something went wrong. Please try again.');
    } finally {
      setBusy(false);
    }
  }

  async function google() {
    await db.auth.signInWithOAuth({ provider: 'google', options: { redirectTo: window.location.origin } });
  }

  return (
    <div className={compact ? 'auth' : 'auth auth-full'}>
      {!compact && <h2>Sign in to order</h2>}
      <div className="segment">
        <button type="button" className={mode === 'in' ? 'on' : ''} onClick={() => setMode('in')}>
          Sign in
        </button>
        <button type="button" className={mode === 'up' ? 'on' : ''} onClick={() => setMode('up')}>
          Create account
        </button>
      </div>
      <form onSubmit={submit}>
        {mode === 'up' && (
          <label>
            Your name
            <input value={name} onChange={(e) => setName(e.target.value)} autoComplete="name" />
          </label>
        )}
        <label>
          Email
          <input type="email" value={email} onChange={(e) => setEmail(e.target.value)} autoComplete="email" />
        </label>
        <label>
          Password
          <input
            type="password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            autoComplete={mode === 'up' ? 'new-password' : 'current-password'}
          />
        </label>
        {msg && <p className="warn">{msg}</p>}
        <button type="submit" className="btn" disabled={busy}>
          {busy ? 'Please wait…' : mode === 'up' ? 'Create account' : 'Sign in'}
        </button>
      </form>
      {WEB_GOOGLE && (
        <>
          <div className="or">
            <span>or</span>
          </div>
          <button type="button" className="btn soft" onClick={google}>
            Continue with Google
          </button>
        </>
      )}
    </div>
  );
}
