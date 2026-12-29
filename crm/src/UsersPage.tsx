import type { SupabaseClient } from '@supabase/supabase-js';
import { useCallback, useEffect, useState, type FormEvent } from 'react';
import { addAdmin, loadMembers, removeAdmin, ROLE_LABEL, setRole, type Member, type Role } from './members';
import { ErrorText } from './ui';

const AV_COLORS = ['#2f6bff', '#1ba672', '#f59e0b', '#8b5cf6', '#e5484d', '#0ea5e9'];
function colorFor(id: string) {
  return AV_COLORS[id.split('').reduce((a, c) => a + c.charCodeAt(0), 0) % AV_COLORS.length];
}

export function UsersPage({ db, email }: { db: SupabaseClient; email: string }) {
  const [members, setMembers] = useState<Member[] | null>(null);
  const [failed, setFailed] = useState(false);

  const load = useCallback(async () => {
    setFailed(false);
    try {
      setMembers(await loadMembers(db));
    } catch {
      setFailed(true);
    }
  }, [db]);

  useEffect(() => void load(), [load]);

  if (failed) {
    return (
      <section className="panel">
        <ErrorText>Could not load the team.</ErrorText>
        <button onClick={() => void load()}>Try again</button>
      </section>
    );
  }
  if (!members) return <p role="status">Loading…</p>;

  const youOwner = members.some((m) => m.email === email && m.role === 'owner');
  const mfaOn = members.filter((m) => m.mfa_enabled).length;

  return (
    <>
      <div className="tiles">
        <Tile icon="👥" bg="var(--indigo-soft)" k="Team members" v={String(members.length)} />
        <Tile icon="🔐" bg="var(--green-soft)" k="2-factor on" v={`${mfaOn} / ${members.length}`} d="Required for admins" />
        <Tile icon="👑" bg="var(--amber-soft)" k="Your role" v={youOwner ? 'Owner' : 'Admin'} />
      </div>

      {youOwner && <InviteForm db={db} onDone={load} />}

      <div className="section-head"><h2>Members</h2></div>
      <div className="table-wrap">
        <table className="members">
          <thead>
            <tr><th>User</th><th>Email</th><th>Role</th><th>2-factor</th>{youOwner && <th>Manage</th>}</tr>
          </thead>
          <tbody>
            {members.map((m) => (
              <MemberRow key={m.user_id} db={db} member={m} youOwner={youOwner} isYou={m.email === email} onDone={load} />
            ))}
          </tbody>
        </table>
      </div>

      <div className="legend">
        <span><b>Owner</b> — full access, team &amp; settings</span>
        <span><b>Admin</b> — menu, orders, settings</span>
        <span><b>Kitchen staff</b> — orders only</span>
      </div>
    </>
  );
}

function MemberRow({ db, member, youOwner, isYou, onDone }: { db: SupabaseClient; member: Member; youOwner: boolean; isYou: boolean; onDone: () => Promise<void>; }) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const name = member.full_name?.trim() || member.email.split('@')[0] || member.email;

  const change = async (role: Role) => {
    setBusy(true);
    setError(await setRole(db, member.user_id, role));
    setBusy(false);
    await onDone();
  };

  const remove = async () => {
    setBusy(true);
    const err = await removeAdmin(db, member.user_id);
    setError(err);
    setBusy(false);
    await onDone();
  };

  const canManage = youOwner && member.role !== 'owner';
  return (
    <tr>
      <td>
        <div className="member">
          <span className="av" style={{ background: colorFor(member.user_id) }}>{name.charAt(0).toUpperCase()}</span>
          <span>{name}{isYou && <span className="muted"> (you)</span>}</span>
        </div>
      </td>
      <td className="muted">{member.email}</td>
      <td><span className={`role-badge ${member.role}`}>{ROLE_LABEL[member.role]}</span></td>
      <td>{member.mfa_enabled ? <span className="mfa-on">🔒 Enabled</span> : <span className="mfa-off">⚠ Not set</span>}</td>
      {youOwner && (
        <td>
          {canManage ? (
            <div style={{ display: 'flex', gap: 8, alignItems: 'center', flexWrap: 'wrap' }}>
              <select className="role-select" disabled={busy} value={member.role} onChange={(e) => void change(e.target.value as Role)}>
                <option value="admin">Admin</option>
                <option value="staff">Kitchen staff</option>
              </select>
              <button className="danger small" disabled={busy} onClick={() => void remove()}>Remove</button>
              {error && <ErrorText>{error}</ErrorText>}
            </div>
          ) : (
            <span className="muted">—</span>
          )}
        </td>
      )}
    </tr>
  );
}

function InviteForm({ db, onDone }: { db: SupabaseClient; onDone: () => Promise<void> }) {
  const [email, setEmail] = useState('');
  const [role, setRoleValue] = useState<Role>('staff');
  const [state, setState] = useState<'idle' | 'saving'>('idle');
  const [error, setError] = useState<string | null>(null);
  const [done, setDone] = useState(false);

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    setState('saving');
    setError(null);
    setDone(false);
    const err = await addAdmin(db, email, role);
    setState('idle');
    if (err) {
      setError(err);
    } else {
      setEmail('');
      setDone(true);
      await onDone();
    }
  };

  return (
    <section className="panel" style={{ marginBottom: 18 }}>
      <h2>Add a team member</h2>
      <p className="muted" style={{ marginBottom: 14 }}>Create their login first in Supabase (Authentication → Add user), then add them here by that email. They sign in to this console with that email, a password and an authenticator app.</p>
      <form onSubmit={submit} style={{ gridTemplateColumns: '1fr', gap: 12 }}>
        <div className="two" style={{ gridTemplateColumns: '2fr 1fr' }}>
          <label>Email<input type="email" required placeholder="name@gmail.com" value={email} onChange={(e) => { setEmail(e.target.value); setDone(false); setError(null); }} /></label>
          <label>Role<select value={role} onChange={(e) => setRoleValue(e.target.value as Role)}><option value="staff">Kitchen staff</option><option value="admin">Admin</option></select></label>
        </div>
        {error && <ErrorText>{error}</ErrorText>}
        {done && <p className="saved-note" role="status">Added ✓</p>}
        <div><button disabled={state === 'saving'}>{state === 'saving' ? 'Adding…' : 'Add member'}</button></div>
      </form>
    </section>
  );
}

function Tile({ icon, bg, k, v, d }: { icon: string; bg: string; k: string; v: string; d?: string }) {
  return (
    <div className="tile">
      <div className="k"><span className="ic" style={{ background: bg }}>{icon}</span>{k}</div>
      <div className="v">{v}</div>
      {d && <div className="d">{d}</div>}
    </div>
  );
}
