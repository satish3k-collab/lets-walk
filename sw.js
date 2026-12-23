// The whole app is cached as one set, so it opens with no signal and never mixes old and new files.
// Change CACHE on every release: phones fetch the new set in the background and use it on a later open.
const CACHE = "lets-walk-v4";
const FILES = ["./", "index.html", "style.css", "app.js", "manifest.webmanifest", "fonts/manrope.woff2", "fonts/zen-500.woff2", "icons/icon-180.png", "icons/icon-192.png", "icons/icon-512.png"];
self.addEventListener("install", e => e.waitUntil(
  caches.open(CACHE).then(c => c.addAll(FILES.map(f => new Request(f, { cache: "reload" }))))));
self.addEventListener("activate", e => e.waitUntil(
  caches.keys().then(ks => Promise.all(ks.filter(k => k.startsWith("lets-walk-") && k !== CACHE).map(k => caches.delete(k)))).then(() => self.clients.claim())));
self.addEventListener("fetch", e => {
  if (e.request.method !== "GET" || !e.request.url.startsWith(self.registration.scope)) return;
  e.respondWith(caches.open(CACHE).then(c => c.match(e.request, { ignoreSearch: true })).then(hit => hit || fetch(e.request)));
});
