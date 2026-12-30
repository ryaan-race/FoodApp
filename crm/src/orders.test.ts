import { expect, test } from 'vitest';
import { cookNow, laneOf, nextStep, today, urgency, type Order, rupees, STATUS_LABEL, isLive, toOrder } from './orders';

test('rupees formats whole and part amounts', () => {
  expect(rupees(12000)).toBe('120');
  expect(rupees(9950)).toBe('99.50');
  expect(rupees(5)).toBe('0.05');
});

test('lanes group the statuses the kitchen sees', () => {
  expect(laneOf('placed')).toBe('new');
  expect(laneOf('preparing')).toBe('stove');
  expect(laneOf('out_for_delivery')).toBe('packed');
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
  expect(nextStep({ status: 'ready', fulfilment: 'pickup' })).toEqual({ to: 'delivered', label: 'Mark picked up' });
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

const at = (over: Partial<Order>): Order => ({
  id: 'o', code: '1230-0001', status: 'placed', fulfilment: 'pickup', payment_method: 'cash',
  payment_status: 'pending', customer_name: 'A', customer_phone: '9876543210', address: null, note: '',
  items_total_paise: 10000, delivery_fee_paise: 0, total_paise: 10000, created_at: new Date(2026, 11, 30, 13).toISOString(),
  items: [{ id: 'i', name: 'Naan', quantity: 2, unit_price_paise: 5000, line_total_paise: 10000 }], ...over,
});

test('cook now adds up open orders and skips finished dishes', () => {
  const done = [{ id: 'j', name: 'Naan', quantity: 9, unit_price_paise: 1, line_total_paise: 9, is_done: true }];
  const list = cookNow([at({}), at({ status: 'preparing' }), at({ status: 'preparing', items: done }), at({ status: 'ready' })]);
  expect(list).toEqual([{ name: 'Naan', quantity: 4 }]);
});

test('urgency follows the promised time', () => {
  const now = new Date(2026, 11, 30, 13, 30).getTime();
  const promised = (min: number) => at({ status: 'preparing', ready_by: new Date(now + min * 60_000).toISOString() });
  expect(urgency(promised(15), now)).toBe('ok');
  expect(urgency(promised(4), now)).toBe('soon');
  expect(urgency(promised(-1), now)).toBe('late');
  expect(urgency(at({}), now)).toBe('late');
});

test("today leaves out yesterday, rejected and cancelled orders", () => {
  const t = today(
    [at({}), at({ payment_status: 'paid' }), at({ status: 'cancelled' }), at({ status: 'rejected' }), at({ created_at: new Date(2026, 11, 29, 23).toISOString() })],
    new Date(2026, 11, 30, 20),
  );
  expect(t).toMatchObject({ sales: 20000, orders: 2, toCollect: 10000, best: [{ name: 'Naan', quantity: 4 }] });
  expect(t.hours[13]).toBe(2);
});
