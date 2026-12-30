import type { SupabaseClient } from '@supabase/supabase-js';
import { cleanup, render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, expect, test } from 'vitest';
import { AlertsCard } from './AlertsCard';

afterEach(cleanup);

test('connects alerts with a token and a code', async () => {
  const answers = ['waiting', 'no_message', 'waiting', 'connected'];
  let connected = false;
  const db = {
    rpc: (name: string) => {
      let data: unknown = null;
      if (name === 'start_order_alerts') data = 'HK-1234ABCD';
      if (name === 'finish_order_alerts') {
        data = answers.shift();
        connected = data === 'connected';
      }
      return Object.assign(Promise.resolve({ data, error: null }), {
        single: async () => ({ data: { connected, chat_name: 'Owner', last_failed: false }, error: null }),
      });
    },
  } as unknown as SupabaseClient;
  const user = userEvent.setup();
  render(<AlertsCard db={db} waitMs={1} />);
  await user.type(await screen.findByLabelText('Bot token'), '123:abc');
  await user.click(screen.getByRole('button', { name: 'Next' }));
  expect(await screen.findByText('HK-1234ABCD')).toBeTruthy();
  await user.click(screen.getByRole('button', { name: 'Check' }));
  expect((await screen.findByRole('alert')).textContent).toMatch(/not arrived/);
  await user.click(screen.getByRole('button', { name: 'Check' }));
  expect(await screen.findByText('On. Orders go to Owner.')).toBeTruthy();
});
