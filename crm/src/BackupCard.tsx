import type { SupabaseClient } from '@supabase/supabase-js';
import { useState } from 'react';
import { makeBackup, ordersCsv } from './backup';
import { ErrorText } from './ui';

function save(name: string, type: string, text: string) {
  const url = URL.createObjectURL(new Blob([text], { type }));
  const link = document.createElement('a');
  link.href = url;
  link.download = name;
  link.click();
  setTimeout(() => URL.revokeObjectURL(url), 10_000);
}

/** The free Supabase plan keeps no backups, so the owner downloads their own. */
export function BackupCard({ db }: { db: SupabaseClient }) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(false);
  const [last, setLast] = useState(() => localStorage.getItem('last_backup'));

  const download = async (kind: 'all' | 'orders') => {
    setBusy(true);
    setError(false);
    try {
      const backup = await makeBackup(db);
      const day = backup.made_at.slice(0, 10);
      if (kind === 'orders') {
        save(`orders-${day}.csv`, 'text/csv', ordersCsv(backup.tables['orders'] ?? [], backup.tables['order_items'] ?? []));
      } else {
        save(`kitchen-backup-${day}.json`, 'application/json', JSON.stringify(backup, null, 1));
        localStorage.setItem('last_backup', backup.made_at);
        setLast(backup.made_at);
      }
    } catch {
      setError(true);
    }
    setBusy(false);
  };

  return (
    <section className="panel">
      <h2>💾 Backup</h2>
      <p className="muted">
        The free database plan has no automatic backups. Download one every week and keep it private: it holds customer
        names, phones and addresses. Photos and passwords are not included.
      </p>
      <p className="muted">Last backup from this device: {last ? new Date(last).toLocaleString() : 'never'}</p>
      <div className="row-actions">
        <button disabled={busy} onClick={() => void download('all')}>{busy ? 'Preparing…' : 'Download backup'}</button>
        <button className="quiet" disabled={busy} onClick={() => void download('orders')}>Orders for Excel</button>
      </div>
      {error && <ErrorText>The backup did not finish. Check your connection and try again.</ErrorText>}
    </section>
  );
}
