import type { SupabaseClient } from '@supabase/supabase-js';
import { cleanup, render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, expect, test, vi } from 'vitest';
import { App } from './App';

afterEach(cleanup);

type Options = { signedIn?: boolean; admin?: boolean; aal?: 'aal1' | 'aal2'; hasFactor?: boolean; saveFails?: boolean };

const settings = { name: 'Asha Kitchen', tagline: '', phone: null, is_open: false, closed_message: '' };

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
          return { eq: () => ({ maybeSingle: async () => ({ data: state.admin ? { user_id: 'u1' } : null, error: null }) }) };
        if (table === 'categories' || table === 'dishes')
          return Promise.resolve({ data: [], error: null });
        if (table === 'orders')
          return { or: () => ({ order: () => Promise.resolve({ data: [], error: null }) }) };
        return { single: async () => ({ data: settings, error: null }) };
      },
      update,
    }),
    rpc: async () => ({ error: null }),
    channel: () => {
      const ch = { on: () => ch, subscribe: () => ch };
      return ch;
    },
    removeChannel: () => {},
  };
  return { db: db as unknown as SupabaseClient, update };
}

test('explains what to do when no database is set', () => {
  render(<App db={null} />);
  expect(screen.getByRole('heading', { name: 'Connect the database' })).toBeTruthy();
});

test('goes from password to code to the kitchen page', async () => {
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

test('opens the kitchen and saves details', async () => {
  const user = userEvent.setup();
  const { db, update } = fakeDb({ signedIn: true, admin: true, aal: 'aal2' });
  render(<App db={db} />);

  await user.click(await screen.findByRole('button', { name: 'Kitchen' }));
  await user.click(await screen.findByRole('button', { name: 'Open kitchen' }));
  expect(await screen.findByRole('heading', { name: 'The kitchen is open' })).toBeTruthy();
  expect(update).toHaveBeenLastCalledWith({ is_open: true });

  await user.type(screen.getByLabelText('Phone number for customers'), '98765 43210');
  await user.click(screen.getByRole('button', { name: 'Save details' }));
  expect((await screen.findByRole('status')).textContent).toBe('Saved.');
  expect(update).toHaveBeenLastCalledWith({ name: 'Asha Kitchen', tagline: '', phone: '9876543210', closed_message: '' });
});

test('says so when a change was not saved', async () => {
  const user = userEvent.setup();
  render(<App db={fakeDb({ signedIn: true, admin: true, aal: 'aal2', saveFails: true }).db} />);
  await user.click(await screen.findByRole('button', { name: 'Kitchen' }));
  await user.click(await screen.findByRole('button', { name: 'Open kitchen' }));
  expect((await screen.findByRole('alert')).textContent).toBe('Not saved. Try again.');
  expect(screen.getByRole('heading', { name: 'The kitchen is closed' })).toBeTruthy();
});
