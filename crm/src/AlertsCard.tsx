import type { SupabaseClient } from '@supabase/supabase-js';
import { useCallback, useEffect, useState, type FormEvent } from 'react';
import { ErrorText } from './ui';

type Status = { connected: boolean; chat_name: string | null; last_failed: boolean };
type Result = 'waiting' | 'connected' | 'no_message' | 'bad_token' | 'failed';

const PROBLEM: Record<Exclude<Result, 'connected'>, string> = {
  waiting: 'Telegram is taking too long. Press Check again in a minute.',
  no_message: 'The code has not arrived yet. Send it to your bot, then press Check.',
  bad_token: 'Telegram did not accept that token. Copy it again from BotFather.',
  failed: 'Could not reach Telegram. Please try again.',
};

const sleep = (ms: number) => new Promise((done) => setTimeout(done, ms));

/** Sends new orders to the owner's Telegram, also when the CRM is closed. Super Admin only. */
export function AlertsCard({ db, waitMs = 1000 }: { db: SupabaseClient; waitMs?: number }) {
  const [status, setStatus] = useState<Status | null>(null);
  const [setupNeeded, setSetupNeeded] = useState(false);
  const [token, setToken] = useState('');
  const [code, setCode] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [note, setNote] = useState<string | null>(null);

  const load = useCallback(async () => {
    const { data, error } = await db.rpc('order_alerts_status').single<Status>();
    if (error) setSetupNeeded(true);
    else setStatus(data);
  }, [db]);
  useEffect(() => void load(), [load]);

  const run = async (work: () => Promise<string | null>) => {
    setBusy(true);
    setError(null);
    setNote(null);
    try {
      setError(await work());
    } catch {
      setError('Could not connect. Check your internet and try again.');
    }
    setBusy(false);
  };

  const start = (event: FormEvent) => {
    event.preventDefault();
    void run(async () => {
      const { data, error } = await db.rpc('start_order_alerts', { p_token: token });
      if (error) return error.message;
      setCode(data as string);
      setToken('');
      return null;
    });
  };

  const check = () =>
    run(async () => {
      const asked = await db.rpc('check_order_alerts');
      if (asked.error) return asked.error.message;
      let result: Result = 'waiting';
      for (let i = 0; i < 12 && result === 'waiting'; i++) {
        await sleep(waitMs);
        const { data, error } = await db.rpc('finish_order_alerts');
        if (error) return error.message;
        result = data as Result;
      }
      if (result === 'bad_token') setCode(null);
      if (result !== 'connected') return PROBLEM[result];
      setCode(null);
      await load();
      return null;
    });

  const test = () =>
    run(async () => {
      const { error } = await db.rpc('test_order_alerts');
      if (error) return error.message;
      setNote('Test sent. Look at Telegram.');
      return null;
    });

  const stop = () => {
    if (!confirm('Turn off order alerts?')) return;
    void run(async () => {
      const { error } = await db.rpc('stop_order_alerts');
      if (error) return error.message;
      await load();
      return null;
    });
  };

  return (
    <section className="panel">
      <h2>🔔 New-order alerts</h2>
      <p className="muted">Get every new order on your phone in Telegram, even when this page is closed. Free.</p>
      {setupNeeded ? (
        <p className="muted">Run the latest database update in Supabase to use this.</p>
      ) : !status ? (
        <p role="status">Loading…</p>
      ) : code ? (
        <>
          <p>Open your new bot in Telegram, press <b>Start</b>, and send it this code:</p>
          <p className="alert-code"><code>{code}</code></p>
          <div className="row-actions">
            <button disabled={busy} onClick={() => void check()}>{busy ? 'Checking…' : 'Check'}</button>
            <button className="quiet" disabled={busy} onClick={() => { setCode(null); setError(null); }}>Back</button>
          </div>
        </>
      ) : status.connected ? (
        <>
          <p className="saved-note">On. Orders go to {status.chat_name}.</p>
          {status.last_failed && <ErrorText>The last alert was not delivered. Send a test, or turn alerts off and connect again.</ErrorText>}
          <div className="row-actions">
            <button className="quiet" disabled={busy} onClick={() => void test()}>Send a test</button>
            <button className="danger" disabled={busy} onClick={stop}>Turn off</button>
          </div>
        </>
      ) : (
        <form onSubmit={start}>
          <ol className="alert-steps">
            <li>In Telegram, search for <b>@BotFather</b> and send <code>/newbot</code>.</li>
            <li>Choose any name. BotFather replies with a token.</li>
            <li>Paste the token here.</li>
          </ol>
          <label>
            Bot token
            <input required autoComplete="off" type="password" value={token} onChange={(e) => setToken(e.target.value)} />
          </label>
          <button disabled={busy}>{busy ? 'Saving…' : 'Next'}</button>
        </form>
      )}
      {note && <p className="saved-note" role="status">{note}</p>}
      {error && <ErrorText>{error}</ErrorText>}
    </section>
  );
}
