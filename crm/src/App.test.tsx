import type { SupabaseClient } from '@supabase/supabase-js';
import { cleanup, render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, expect, test, vi } from 'vitest';
import { App } from './App';

afterEach(cleanup);

type Options = { signedIn?: boolean; admin?: boolean; role?: string; aal?: 'aal1' | 'aal2'; hasFactor?: boolean; mfaRequired?: boolean; saveFails?: boolean };

const settings = {
  name: 'Asha Kitchen', tagline: '', address: '', phone: null, hours_text: '', logo_path: null,
  is_open: false, closed_message: '',
  offers_delivery: true, offers_pickup: true,
  min_order_paise: 0, delivery_fee_paise: 0, free_delivery_above_paise: null, upi_id: null,
};

const MEMBERS = [
  { user_id: 'u1', email: 'owner@example.com', full_name: 'Owner', role: 'owner', mfa_enabled: true, mfa_required: true, created_at: '2026-12-01T00:00:00Z' },
  { user_id: 'u2', email: 'cook@example.com', full_name: 'Cook', role: 'staff', mfa_enabled: false, mfa_required: true, created_at: '2026-12-10T00:00:00Z' },
];

/** A small stand-in for the parts of Supabase the CRM calls. */
function fakeDb(options: Options) {
  const state = { ...options };
  const factors = state.hasFactor ? [{ id: 'f1', status: 'verified' }] : [];
  const update = vi.fn((changes: object) => ({
    eq: () => ({
      select: () => ({
        single: async () =>
          state.saveFails ? { data: null, error: new Error('no') } : { data: { ...settings, ...changes }, error: null },
      }),
    }),
  }));
  const calls: [string, object | undefined][] = [];
  const db = {
    auth: {
      getSession: async () => ({
        data: { session: state.signedIn ? { user: { id: 'u1', email: 'owner@example.com' } } : null },
        error: null,
      }),
      onAuthStateChange: () => ({ data: { subscription: { unsubscribe() {} } } }),
      signInWithPassword: async ({ password }: { password: string }) => {
        if (password !== 'right') return { error: { code: 'invalid_credentials' } };
        state.signedIn = true;
        return { error: null };
      },
      signOut: async () => {
        state.signedIn = false;
        return { error: null };
      },
      mfa: {
        getAuthenticatorAssuranceLevel: async () => ({ data: { currentLevel: state.aal ?? 'aal1' }, error: null }),
        listFactors: async () => ({ data: { all: factors, totp: factors }, error: null }),
        enroll: async () => ({ data: { id: 'f2', totp: { qr_code: 'data:,', secret: 'KEY123' } }, error: null }),
        challengeAndVerify: async ({ code }: { code: string }) => {
          if (code !== '123456') return { error: { code: 'mfa_verification_failed' } };
          state.aal = 'aal2';
          return { error: null };
        },
      },
    },
    from: (table: string) => ({
      select: () => {
        if (table === 'admin_users')
          return { eq: () => ({ maybeSingle: async () => ({ data: state.admin ? { user_id: 'u1', role: state.role ?? 'owner', mfa_required: state.mfaRequired } : null, error: null }) }) };
        if (table === 'categories' || table === 'dishes')
          return Promise.resolve({ data: [], error: null });
        if (table === 'orders')
          return { or: () => ({ order: () => Promise.resolve({ data: [], error: null }) }) };
        return { single: async () => ({ data: settings, error: null }) };
      },
      update,
    }),
    rpc: (name: string, params?: object) => {
      calls.push([name, params]);
      const answer = name === 'admin_members' ? { data: MEMBERS, error: null } : { data: null, error: null };
      const alerts = { data: { connected: false, chat_name: null, last_failed: false }, error: null };
      return Object.assign(Promise.resolve(answer), { single: async () => alerts });
    },
    channel: () => {
      const ch = { on: () => ch, subscribe: () => ch };
      return ch;
    },
    removeChannel: () => {},
  };
  return { db: db as unknown as SupabaseClient, update, calls };
}

test('explains what to do when no database is set', () => {
  render(<App db={null} />);
  expect(screen.getByRole('heading', { name: 'Connect the database' })).toBeTruthy();
});

test('goes from password to code to the admin console', async () => {
  const user = userEvent.setup();
  render(<App db={fakeDb({ admin: true, hasFactor: true }).db} />);

  await user.type(await screen.findByLabelText('Email'), 'owner@example.com');
  await user.type(screen.getByLabelText('Password'), 'wrong');
  await user.click(screen.getByRole('button', { name: 'Sign in' }));
  expect((await screen.findByRole('alert')).textContent).toBe('Wrong email or password.');

  await user.clear(screen.getByLabelText('Password'));
  await user.type(screen.getByLabelText('Password'), 'right');
  await user.click(screen.getByRole('button', { name: 'Sign in' }));

  await user.type(await screen.findByLabelText('6-digit code'), '000000');
  await user.click(screen.getByRole('button', { name: 'Continue' }));
  expect((await screen.findByRole('alert')).textContent).toMatch(/not right/);

  await user.type(screen.getByLabelText('6-digit code'), '123456');
  await user.click(screen.getByRole('button', { name: 'Continue' }));
  await user.click(await screen.findByRole('button', { name: 'Kitchen' }));
  expect(await screen.findByRole('heading', { name: 'The kitchen is closed' })).toBeTruthy();
});

test('a new admin has to set up the authenticator app', async () => {
  const user = userEvent.setup();
  render(<App db={fakeDb({ signedIn: true, admin: true }).db} />);
  await user.click(await screen.findByRole('button', { name: 'Set up' }));
  expect(await screen.findByText('KEY123')).toBeTruthy();
  await user.type(screen.getByLabelText('6-digit code'), '123456');
  await user.click(screen.getByRole('button', { name: 'Continue' }));
  await user.click(await screen.findByRole('button', { name: 'Kitchen' }));
  expect(await screen.findByRole('heading', { name: 'The kitchen is closed' })).toBeTruthy();
});

test('a customer account is turned away', async () => {
  const user = userEvent.setup();
  render(<App db={fakeDb({ signedIn: true, admin: false }).db} />);
  expect(await screen.findByRole('heading', { name: 'No admin access' })).toBeTruthy();
  await user.click(screen.getByRole('button', { name: 'Sign out' }));
  expect(await screen.findByLabelText('Email')).toBeTruthy();
});

test('opens the kitchen and saves the profile', async () => {
  const user = userEvent.setup();
  const { db, update } = fakeDb({ signedIn: true, admin: true, aal: 'aal2' });
  render(<App db={db} />);

  await user.click(await screen.findByRole('button', { name: 'Kitchen' }));
  await user.click(await screen.findByRole('button', { name: 'Open kitchen' }));
  expect(await screen.findByRole('heading', { name: 'The kitchen is open' })).toBeTruthy();
  expect(update).toHaveBeenLastCalledWith({ is_open: true });

  await user.type(screen.getByLabelText('Phone number for customers'), '98765 43210');
  await user.click(screen.getByRole('button', { name: 'Save profile' }));
  expect((await screen.findByRole('status')).textContent).toMatch(/Saved/);
  expect(update).toHaveBeenLastCalledWith({
    name: 'Asha Kitchen', tagline: '', address: '', phone: '9876543210', hours_text: '', logo_path: null,
  });
});

test('says so when a change was not saved', async () => {
  const user = userEvent.setup();
  render(<App db={fakeDb({ signedIn: true, admin: true, aal: 'aal2', saveFails: true }).db} />);
  await user.click(await screen.findByRole('button', { name: 'Kitchen' }));
  await user.click(await screen.findByRole('button', { name: 'Open kitchen' }));
  expect((await screen.findByRole('alert')).textContent).toMatch(/Not saved/);
  expect(screen.getByRole('heading', { name: 'The kitchen is closed' })).toBeTruthy();
});

test('the team page lists members and lets the owner add one', async () => {
  const user = userEvent.setup();
  render(<App db={fakeDb({ signedIn: true, admin: true, aal: 'aal2' }).db} />);
  await user.click(await screen.findByRole('button', { name: 'Team' }));
  expect(await screen.findByText('cook@example.com')).toBeTruthy();
  expect(screen.getByText('Cook')).toBeTruthy();
  await user.click(screen.getByRole('button', { name: 'Add a person' }));
  expect(screen.getByRole('heading', { name: 'Add a person' })).toBeTruthy();
});

test('2FA can be switched off for anyone, the Super Admin included, after a warning', async () => {
  const ask = vi.spyOn(window, 'confirm').mockReturnValueOnce(false).mockReturnValue(true);
  const user = userEvent.setup();
  const { db, calls } = fakeDb({ signedIn: true, admin: true, aal: 'aal2' });
  render(<App db={db} />);
  await user.click(await screen.findByRole('button', { name: 'Team' }));
  await user.click(await screen.findByRole('switch', { name: '2FA for Owner' }));
  expect(calls.some(([name]) => name === 'set_member_mfa')).toBe(false);
  await user.click(screen.getByRole('switch', { name: '2FA for Owner' }));
  expect(ask).toHaveBeenCalledTimes(2);
  expect(calls).toContainEqual(['set_member_mfa', { p_user: 'u1', p_required: false }]);
});

test('with 2FA off, the password alone opens the console', async () => {
  render(<App db={fakeDb({ signedIn: true, admin: true, mfaRequired: false }).db} />);
  expect(await screen.findByRole('heading', { name: 'Orders' })).toBeTruthy();
});

test('kitchen staff see orders and nothing else', async () => {
  render(<App db={fakeDb({ signedIn: true, admin: true, role: 'staff', aal: 'aal2' }).db} />);
  expect(await screen.findByRole('button', { name: 'Orders' })).toBeTruthy();
  for (const name of ['Menu', 'Today', 'Kitchen', 'Team']) expect(screen.queryByRole('button', { name })).toBeNull();
});

test('only the Super Admin sees alerts and backup', async () => {
  const user = userEvent.setup();
  render(<App db={fakeDb({ signedIn: true, admin: true, role: 'admin', aal: 'aal2' }).db} />);
  await user.click(await screen.findByRole('button', { name: 'Kitchen' }));
  await screen.findByRole('heading', { name: 'The kitchen is closed' });
  expect(screen.queryByRole('heading', { name: /Backup/ })).toBeNull();
  cleanup();
  render(<App db={fakeDb({ signedIn: true, admin: true, aal: 'aal2' }).db} />);
  await user.click(await screen.findByRole('button', { name: 'Kitchen' }));
  expect(await screen.findByRole('heading', { name: /Backup/ })).toBeTruthy();
  expect(await screen.findByLabelText('Bot token')).toBeTruthy();
});
