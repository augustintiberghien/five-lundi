/* Service worker des notifications push (décembre 2026).
   Aucun cache, aucune interception réseau : il ne sert qu'à afficher les messages
   envoyés par l'Edge Function push-send et à ouvrir la bonne session au clic.
   Payload : {title, body, url, tag} — url relative au site (« ./#ins_dec_14 »). */
self.addEventListener('install', function () { self.skipWaiting(); });
self.addEventListener('activate', function (event) { event.waitUntil(self.clients.claim()); });

self.addEventListener('push', function (event) {
  var data = {};
  try { data = event.data ? event.data.json() : {}; }
  catch (e) { data = { body: event.data ? event.data.text() : '' }; }
  event.waitUntil(
    self.registration.showNotification(data.title || 'Vestiaire · Five Lundi', {
      body: data.body || '',
      icon: './icon-192.png',
      badge: './icon-192.png',
      tag: data.tag || 'five-lundi',      // un message par sujet : le plus récent remplace l'ancien
      renotify: true,
      data: { url: data.url || './' },
    })
  );
});

self.addEventListener('notificationclick', function (event) {
  event.notification.close();
  var url = new URL((event.notification.data && event.notification.data.url) || './', self.registration.scope).href;
  event.waitUntil(
    self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then(function (list) {
      for (var i = 0; i < list.length; i++) {
        var c = list[i];
        if (c.url.indexOf(self.registration.scope) === 0 && 'focus' in c) {
          c.postMessage({ type: 'push-open', url: url });   // la page recharge sur la session
          return c.focus();
        }
      }
      return self.clients.openWindow(url);
    })
  );
});
