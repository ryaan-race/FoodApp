import type { SupabaseClient } from '@supabase/supabase-js';
import { useCallback, useEffect, useState, type FormEvent } from 'react';
import { ErrorText } from './ui';

type Settings = {
  name: string;
  tagline: string;
  phone: string | null;
  is_open: boolean;
  closed_message: string;
};

const COLUMNS = 'name, tagline, phone, is_open, closed_message';

export function KitchenPage({ db }: { db: SupabaseClient }) {
  const [saved, setSaved] = useState<Settings | null>(null);
  const [failed, setFailed] = useState(false);

  const load = useCallback(async () => {
    setFailed(false);
    const { data, error } = await db.from('kitchen_settings').select(COLUMNS).single<Settings>();
    if (error) setFailed(true);
    else setSaved(data);
  }, [db]);

  useEffect(() => void load(), [load]);

  /** Returns false when nothing was saved. */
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
        <ErrorText>Could not load the kitchen settings.</ErrorText>
        <button onClick={() => void load()}>Try again</button>
      </section>
    );
  }
  if (!saved) return <p role="status">Loading…</p>;

  return (
    <>
      <OpenSwitch isOpen={saved.is_open} save={save} />
      <DetailsForm initial={saved} save={save} />
    </>
  );
}

type Save = (changes: Partial<Settings>) => Promise<boolean>;

function OpenSwitch({ isOpen, save }: { isOpen: boolean; save: Save }) {
  const [busy, setBusy] = useState(false);
  const [failed, setFailed] = useState(false);

  const toggle = async () => {
    setBusy(true);
    setFailed(!(await save({ is_open: !isOpen })));
    setBusy(false);
  };

  return (
    <section className={`panel status ${isOpen ? 'open' : 'closed'}`}>
      <div>
        <h1>The kitchen is {isOpen ? 'open' : 'closed'}</h1>
        <p>Customers see this change in the app straight away.</p>
        {failed && <ErrorText>Not saved. Try again.</ErrorText>}
      </div>
      <button disabled={busy} onClick={() => void toggle()}>{isOpen ? 'Close kitchen' : 'Open kitchen'}</button>
    </section>
  );
}

function DetailsForm({ initial, save }: { initial: Settings; save: Save }) {
  const [name, setName] = useState(initial.name);
  const [tagline, setTagline] = useState(initial.tagline);
  const [phone, setPhone] = useState(initial.phone ?? '');
  const [closedMessage, setClosedMessage] = useState(initial.closed_message);
  const [state, setState] = useState<'idle' | 'saving' | 'saved' | 'failed'>('idle');

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    setState('saving');
    const ok = await save({
      name: name.trim(),
      tagline: tagline.trim(),
      phone: phone.replace(/[\s-]/g, '') || null,
      closed_message: closedMessage.trim(),
    });
    setState(ok ? 'saved' : 'failed');
  };

  return (
    <section className="panel">
      <h2>Kitchen details</h2>
      <form onSubmit={submit} onChange={() => setState('idle')}>
        <label>
          Kitchen name
          <input required maxLength={60} pattern=".*\S.*" value={name} onChange={(e) => setName(e.target.value)} />
        </label>
        <label>
          Tagline
          <input maxLength={120} value={tagline} onChange={(e) => setTagline(e.target.value)} />
        </label>
        <label>
          Phone number for customers
          <input
            type="tel"
            pattern="\+?[0-9 \-]{10,20}"
            title="10 to 15 digits"
            value={phone}
            onChange={(e) => setPhone(e.target.value)}
          />
        </label>
        <label>
          Message shown while closed
          <textarea rows={2} maxLength={200} value={closedMessage} onChange={(e) => setClosedMessage(e.target.value)} />
        </label>
        {state === 'failed' && <ErrorText>Not saved. Check the phone number and your connection, then try again.</ErrorText>}
        <button disabled={state === 'saving'}>{state === 'saving' ? 'Saving…' : 'Save details'}</button>
        {state === 'saved' && <p role="status">Saved.</p>}
      </form>
    </section>
  );
}
