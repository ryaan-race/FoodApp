import type { SupabaseClient } from '@supabase/supabase-js';
import { useCallback, useEffect, useState, type FormEvent } from 'react';
import {
  addAdmin,
  grantSuperAdmin,
  loadMembers,
  removeAdmin,
  resetMemberMfa,
  revokeSuperAdmin,
  ROLE_LABEL,
  setMemberMfa,
  setRole,
  signOutMember,
  type Member,
  type Role,
} from './members';
import { Icon, Switch } from './shared/ui';
import { ErrorText } from './ui';

const nameOf = (m: Member) => m.full_name?.trim() || m.email.split('@')[0] || m.email;
const needsCode = (m: Member) => m.mfa_required !== false;

function mfaState(m: Member): { word: string; tone: 'on' | 'wait' | 'off'; text: string } {
  if (!needsCode(m)) return { word: 'Off', tone: 'off', text: 'Password only' };
  if (!m.mfa_enabled) return { word: 'Waiting', tone: 'wait', text: 'Sets it up at next sign-in' };
  return { word: 'On', tone: 'on', text: 'Password and phone code' };
}

type Props = { db: SupabaseClient; email: string; onAccessChange: () => void };

export function TeamPage({ db, email, onAccessChange }: Props) {
  const [members, setMembers] = useState<Member[] | null>(null);
  const [failed, setFailed] = useState(false);
  const [picked, setPicked] = useState<string | null>(null);
  const [adding, setAdding] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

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

  const isYou = (m: Member) => m.email === email;
  const youOwn = members.some((m) => isYou(m) && m.role === 'owner');
  const ready = members.every((m) => m.mfa_required !== undefined);
  const person = members.find((m) => m.user_id === picked) ?? null;

  const run = async (work: Promise<string | null>) => {
    setBusy(true);
    setError(null);
    const problem = await work.catch(() => 'Could not connect. Check your internet and try again.');
    setError(problem);
    await load();
    setBusy(false);
    return problem === null;
  };

  const switchMfa = async (m: Member, on: boolean) => {
    const who = isYou(m) ? 'your account' : nameOf(m);
    const risk =
      m.role === 'staff'
        ? 'see customer names, phones and addresses'
        : m.role === 'admin'
          ? 'see customer details and change your menu, prices and UPI ID'
          : 'see everything, change your UPI ID and remove the team';
    if (!on && !confirm(`Turn off 2FA for ${who}? Anyone who learns the password could ${risk}.`)) return;
    if (on && isYou(m) && !confirm('Turn on 2FA for your account? You will need your authenticator app right away.')) return;
    if ((await run(setMemberMfa(db, m.user_id, on))) && isYou(m) && on) onAccessChange();
  };

  return (
    <div className="team">
      {youOwn && !ready && <p className="notice">Run the latest database update in Supabase to switch 2FA on or off for each person.</p>}
      {youOwn && (
        <div className="team-add">
          {adding ? <AddPerson db={db} onDone={load} onClose={() => setAdding(false)} /> : <button onClick={() => setAdding(true)}>Add a person</button>}
        </div>
      )}
      {error && <ErrorText>{error}</ErrorText>}

      <div className={`team-cols ${person ? 'open' : ''}`}>
        <div>
          <div className="panel people">
            <div className="people-head muted" aria-hidden="true">
              <span>Person</span>
              <span>Role</span>
              <span>2FA (code from phone)</span>
            </div>
            {members.map((m) => {
              const state = mfaState(m);
              return (
                <div key={m.user_id} className={`person ${m.user_id === picked ? 'picked' : ''}`}>
                  <div className="person-id">
                    <span className="av" aria-hidden="true">{nameOf(m).charAt(0).toUpperCase()}</span>
                    {youOwn ? (
                      <button className="link" onClick={() => setPicked(m.user_id === picked ? null : m.user_id)}>
                        {nameOf(m)}
                        {isYou(m) && ' (you)'}
                      </button>
                    ) : (
                      <b>
                        {nameOf(m)}
                        {isYou(m) && ' (you)'}
                      </b>
                    )}
                    <small className="muted">{m.email}</small>
                  </div>
                  <span className="person-role">{ROLE_LABEL[m.role]}</span>
                  <div className="person-mfa">
                    <Switch on={needsCode(m)} label={`2FA for ${nameOf(m)}`} disabled={!youOwn || !ready || busy} onChange={(on) => void switchMfa(m, on)} />
                    <div>
                      <b className={`mfa-${state.tone}`}>{state.word}</b>
                      <small className="muted">{state.text}</small>
                    </div>
                  </div>
                </div>
              );
            })}
          </div>

          <h2>What each role can do</h2>
          <div className="panel table-wrap scroll-x">
            <table className="roles">
              <thead>
                <tr>
                  <th />
                  <th>Super Admin</th>
                  <th>Admin</th>
                  <th>Kitchen staff</th>
                </tr>
              </thead>
              <tbody>
                {(
                  [
                    ['Orders', true, true, true],
                    ['Menu, prices and photos', true, true, false],
                    ['Kitchen settings and UPI', true, true, false],
                    ['Team, 2FA, alerts and backup', true, false, false],
                  ] as const
                ).map(([what, ...can]) => (
                  <tr key={what}>
                    <td>{what}</td>
                    {can.map((yes, i) => (
                      <td key={i}>{yes ? <span className="yes" role="img" aria-label="Yes"><Icon name="check" /></span> : <span className="muted">No</span>}</td>
                    ))}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>

        {person && youOwn && (
          <section className="panel person-card" aria-label={nameOf(person)}>
            <div className="person-top">
              <span className="av big" aria-hidden="true">{nameOf(person).charAt(0).toUpperCase()}</span>
              <div>
                <h2>{nameOf(person)}</h2>
                <span className="muted">
                  {person.last_sign_in_at ? `Last signed in ${new Date(person.last_sign_in_at).toLocaleString([], { dateStyle: 'medium', timeStyle: 'short' })}` : person.email}
                </span>
              </div>
            </div>

            {!isYou(person) && (
              <>
                <span className="muted">Role</span>
                <div className="segment" role="group" aria-label="Role">
                  {(['owner', 'admin', 'staff'] as const).map((role) => (
                    <button
                      key={role}
                      className={person.role === role ? 'on' : ''}
                      aria-pressed={person.role === role}
                      disabled={busy || person.role === role}
                      onClick={() => {
                        if (role === 'owner' && !confirm(`Make ${nameOf(person)} a Super Admin? They can then change everything, including the team.`)) return;
                        void run(changeRole(db, person, role));
                      }}
                    >
                      {ROLE_LABEL[role]}
                    </button>
                  ))}
                </div>
              </>
            )}

            <div className="mfa-row">
              <div>
                <b>2FA</b>
                <small className="muted">Ask for a phone code at sign-in</small>
              </div>
              <Switch on={needsCode(person)} label={`2FA for ${nameOf(person)}, details`} disabled={!ready || busy} onChange={(on) => void switchMfa(person, on)} />
            </div>
            {!needsCode(person) && (
              <p className="notice bad">
                <Icon name="warn" size={21} />
                <span>Off: anyone who learns this password can get in. Turn it on to stop that.</span>
              </p>
            )}

            {!isYou(person) && (
              <div className="person-acts">
                {person.mfa_enabled && (
                  <button
                    className="quiet"
                    disabled={busy}
                    onClick={() => {
                      if (confirm(`Set up 2FA again for ${nameOf(person)}? Their old codes stop working.`)) void run(resetMemberMfa(db, person.user_id));
                    }}
                  >
                    Lost phone? Set up 2FA again
                  </button>
                )}
                {ready && (
                  <button
                    className="quiet"
                    disabled={busy}
                    onClick={() => {
                      if (confirm(`Sign ${nameOf(person)} out from all devices? A page that is open now can keep working for up to an hour.`)) void run(signOutMember(db, person.user_id));
                    }}
                  >
                    Sign out from all devices
                  </button>
                )}
                {person.role !== 'owner' && (
                  <button
                    className="danger"
                    disabled={busy}
                    onClick={() => {
                      if (confirm(`Remove ${nameOf(person)} from the team?`)) void run(removeAdmin(db, person.user_id)).then((ok) => ok && setPicked(null));
                    }}
                  >
                    Remove from team
                  </button>
                )}
              </div>
            )}
          </section>
        )}
      </div>
    </div>
  );
}

async function changeRole(db: SupabaseClient, m: Member, role: Role): Promise<string | null> {
  if (role === 'owner') return grantSuperAdmin(db, m.user_id);
  // A Super Admin first steps down to Admin; the database keeps the last one.
  if (m.role === 'owner') {
    const problem = await revokeSuperAdmin(db, m.user_id);
    if (problem || role === 'admin') return problem;
  }
  return setRole(db, m.user_id, role);
}

function AddPerson({ db, onDone, onClose }: { db: SupabaseClient; onDone: () => Promise<void>; onClose: () => void }) {
  const [email, setEmail] = useState('');
  const [role, setRoleValue] = useState<Role>('staff');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    setBusy(true);
    const problem = await addAdmin(db, email, role).catch(() => 'Could not connect. Check your internet and try again.');
    setBusy(false);
    setError(problem);
    if (problem) return;
    await onDone();
    onClose();
  };

  return (
    <section className="panel">
      <h2>Add a person</h2>
      <p className="muted">
        They need a login first. They can create an account on your website, or you can add one in Supabase (Authentication, Add user). Then add the same email here.
      </p>
      <form onSubmit={submit}>
        <div className="two">
          <label>
            Email
            <input type="email" required value={email} onChange={(e) => setEmail(e.target.value)} />
          </label>
          <label>
            Role
            <select value={role} onChange={(e) => setRoleValue(e.target.value as Role)}>
              <option value="staff">Kitchen staff</option>
              <option value="admin">Admin</option>
            </select>
          </label>
        </div>
        {error && <ErrorText>{error}</ErrorText>}
        <div className="row-actions">
          <button disabled={busy}>{busy ? 'Adding…' : 'Add to team'}</button>
          <button type="button" className="quiet" onClick={onClose}>Cancel</button>
        </div>
      </form>
    </section>
  );
}
