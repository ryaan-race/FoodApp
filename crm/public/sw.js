// Only shows order updates: phones allow a page to notify through a worker, not directly.
self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  event.waitUntil(
    self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then((open) => {
      const shop = open.find((c) => new URL(c.url).pathname === '/');
      return shop ? shop.focus() : self.clients.openWindow('/');
    }),
  );
});
