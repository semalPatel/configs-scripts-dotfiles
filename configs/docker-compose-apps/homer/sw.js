// Homer runs behind forward auth. A cached page can skip the login redirect
// and leave fetch("assets/config.yml") trying to follow it across origins.
// Replace the old Workbox worker without intercepting future requests.
self.addEventListener("install", event => event.waitUntil(self.skipWaiting()));

self.addEventListener("activate", event => event.waitUntil((async () => {
  const oldCaches = (await caches.keys()).filter(name =>
    name.startsWith("workbox-precache-") && name.endsWith(self.registration.scope)
  );
  await Promise.all(oldCaches.map(name => caches.delete(name)));
  await self.clients.claim();
  if (!oldCaches.length) return;

  // Reload only dashboard tabs during migration. Leave SSO callbacks alone.
  const windows = await self.clients.matchAll({ type: "window" });
  await Promise.allSettled(windows
    .filter(client => ["/", "/index.html"].includes(new URL(client.url).pathname))
    .map(client => client.navigate(client.url)));
})()));
