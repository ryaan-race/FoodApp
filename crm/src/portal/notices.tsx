import { useEffect, useRef, useState } from 'react';
import { Icon } from '../shared/ui';
import type { Order } from './data';

/** What to tell the customer when an order moves, or null when they already know. */
export function noticeFor(before: Order['status'], order: Order): string | null {
  if (before === order.status) return null;
  switch (order.status) {
    case 'accepted':
      return 'The kitchen accepted your order.';
    case 'preparing':
      return before === 'placed' ? 'The kitchen accepted your order and is cooking it.' : 'Your food is being cooked.';
    case 'ready':
      return order.fulfilment === 'pickup' ? 'Your order is ready to pick up.' : 'Your order is packed and ready.';
    case 'out_for_delivery':
      return 'Your order is on the way.';
    case 'delivered':
      return order.fulfilment === 'pickup' ? 'Order picked up. Enjoy your meal!' : 'Order delivered. Enjoy your meal!';
    case 'rejected':
      return 'Sorry, the kitchen could not take this order.';
    case 'cancelled':
      // A new order can only be cancelled by the customer.
      return before === 'placed' ? null : 'Sorry, the kitchen cancelled this order.';
    default:
      return null;
  }
}

async function systemNotice(order: Order, text: string) {
  if (!('Notification' in window) || Notification.permission !== 'granted') return;
  const options = { body: text, icon: '/icon.svg', tag: order.id };
  try {
    await navigator.serviceWorker.register('/sw.js');
    const worker = await navigator.serviceWorker.ready;
    await worker.showNotification(`Order #${order.code}`, options);
  } catch {
    // The message on the page still shows.
  }
}

/** Shows a message on the page, and a phone or desktop notification if allowed. */
export function OrderNotices({ orders }: { orders: Order[] }) {
  const known = useRef(new Map<string, Order['status']>());
  const [message, setMessage] = useState<{ code: string; text: string } | null>(null);

  useEffect(() => {
    for (const order of orders) {
      const before = known.current.get(order.id);
      const text = before && noticeFor(before, order);
      if (text) {
        setMessage({ code: order.code, text });
        void systemNotice(order, text);
      }
    }
    known.current = new Map(orders.map((o) => [o.id, o.status]));
  }, [orders]);

  useEffect(() => {
    if (!message) return;
    const timer = setTimeout(() => setMessage(null), 10_000);
    return () => clearTimeout(timer);
  }, [message]);

  return (
    <div role="status" aria-live="polite">
      {message && (
        <div className="order-toast">
          <span><b>#{message.code}</b> {message.text}</span>
          <button onClick={() => setMessage(null)} aria-label="Close">✕</button>
        </div>
      )}
    </div>
  );
}

/** Asks once, and only after a tap, for permission to notify. */
export function NotifyButton() {
  const [permission, setPermission] = useState(() => ('Notification' in window ? Notification.permission : 'unsupported'));
  if (permission === 'granted') return <p className="muted notify-note">Updates are on. Keep this page open to get them.</p>;
  if (permission !== 'default') return null;
  return (
    <button className="btn soft notify" onClick={() => void Notification.requestPermission().then(setPermission)}>
      <Icon name="bell" size={19} /> Notify me about my order
    </button>
  );
}
