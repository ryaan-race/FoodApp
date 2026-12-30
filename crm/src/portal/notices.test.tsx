import { cleanup, render, screen } from '@testing-library/react';
import { afterEach, expect, test } from 'vitest';
import type { Order } from './data';
import { OrderNotices } from './notices';

afterEach(cleanup);

const order = (status: Order['status']) => ({ id: 'o', code: '1230-0001', status, fulfilment: 'delivery' }) as Order;

test('tells the customer when an order moves, not on first load', () => {
  const view = render(<OrderNotices orders={[order('placed')]} />);
  expect(screen.queryByText('#1230-0001')).toBeNull();
  view.rerender(<OrderNotices orders={[order('accepted')]} />);
  expect(screen.getByRole('status').textContent).toMatch(/accepted your order/);
  view.rerender(<OrderNotices orders={[order('out_for_delivery')]} />);
  expect(screen.getByRole('status').textContent).toMatch(/on the way/);
});

test('says nothing when the customer cancels their own new order', () => {
  const view = render(<OrderNotices orders={[order('placed')]} />);
  view.rerender(<OrderNotices orders={[order('cancelled')]} />);
  expect(screen.queryByText('#1230-0001')).toBeNull();
});
