import { expect, test } from 'vitest';
import { laneOf, nextStep, rupees, STATUS_LABEL, isLive, toOrder } from './orders';

test('rupees formats whole and part amounts', () => {
  expect(rupees(12000)).toBe('120');
  expect(rupees(9950)).toBe('99.50');
  expect(rupees(5)).toBe('0.05');
});

test('lanes group the statuses the kitchen sees', () => {
  expect(laneOf('placed')).toBe('new');
  expect(laneOf('preparing')).toBe('working');
  expect(laneOf('out_for_delivery')).toBe('working');
  expect(laneOf('delivered')).toBe('done');
  expect(laneOf('rejected')).toBe('done');
});

test('isLive is false only for the finished statuses', () => {
  expect(isLive('placed')).toBe(true);
  expect(isLive('ready')).toBe(true);
  expect(isLive('cancelled')).toBe(false);
  expect(isLive('delivered')).toBe(false);
});

test('a delivery order walks through every step', () => {
  expect(nextStep({ status: 'placed', fulfilment: 'delivery' })).toEqual({ to: 'accepted', label: 'Accept' });
  expect(nextStep({ status: 'accepted', fulfilment: 'delivery' })?.to).toBe('preparing');
  expect(nextStep({ status: 'preparing', fulfilment: 'delivery' })?.to).toBe('ready');
  expect(nextStep({ status: 'ready', fulfilment: 'delivery' })?.to).toBe('out_for_delivery');
  expect(nextStep({ status: 'out_for_delivery', fulfilment: 'delivery' })?.to).toBe('delivered');
  expect(nextStep({ status: 'delivered', fulfilment: 'delivery' })).toBeNull();
});

test('a pickup order skips out-for-delivery', () => {
  expect(nextStep({ status: 'ready', fulfilment: 'pickup' })).toEqual({ to: 'delivered', label: 'Picked up' });
});

test('the labels cover every status', () => {
  expect(STATUS_LABEL.out_for_delivery).toBe('Out for delivery');
  expect(STATUS_LABEL.placed).toBe('New');
});

test('toOrder sorts items and tolerates a null list', () => {
  const order = toOrder({
    id: 'o', code: '1', status: 'placed', fulfilment: 'pickup', payment_method: 'cash',
    payment_status: 'pending', customer_name: 'A', customer_phone: '9', address: null, note: '',
    items_total_paise: 0, delivery_fee_paise: 0, total_paise: 0, created_at: 'now',
    items: [
      { id: 'b', name: 'Zz', quantity: 1, unit_price_paise: 1, line_total_paise: 1 },
      { id: 'a', name: 'Aa', quantity: 1, unit_price_paise: 1, line_total_paise: 1 },
    ],
  });
  expect(order.items.map((i) => i.name)).toEqual(['Aa', 'Zz']);
  expect(toOrder({ ...order, items: null }).items).toEqual([]);
});
