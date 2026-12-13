const prefix = "astra-" + self.registration.scope + "-";
const version = prefix + "BUILD_ID";
const files = ["index.html", "index.js", "index.png", "index.pck", "index.wasm",
  "index.audio.position.worklet.js", "index.audio.worklet.js",
  "manifest.webmanifest", "icon-192.png", "icon-512.png"];
self.addEventListener("install", event => {
  event.waitUntil(caches.open(version).then(cache =>
    cache.addAll(files.map(path => new Request(path, {cache: "reload"})))));
});
self.addEventListener("activate", event => {
  event.waitUntil((async () => {
    for (const key of await caches.keys()) {
      if (key.startsWith(prefix) && key !== version) await caches.delete(key);
    }
    await self.clients.claim();
  })());
});
self.addEventListener("fetch", event => {
  if (event.request.method !== "GET" || !event.request.url.startsWith(self.registration.scope)) return;
  const relative = event.request.url.slice(self.registration.scope.length).split("?")[0] || "index.html";
  if (!files.includes(relative)) return;
  event.respondWith(caches.open(version).then(async cache => (await cache.match(relative)) || fetch(event.request)));
});
