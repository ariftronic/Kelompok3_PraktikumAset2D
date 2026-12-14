const prefix = "astra-" + self.registration.scope + "-";
const version = prefix + "0AEB8911F9E9433FD2BB653430B1764E54779999FE043F5E496363A28B6B9687668216290D2994CA01316A2CC409653BFBFC2EDE3174C2623C4AD09F7AD1AB9DF41CAE5F5004D0F82AB52C5CA22DCE2D6426F20320C6F965C63FB33F249105E4FC74679E3B97F76878947FCD4FBE1268CBFA6188182A2E33BBC3F5DC9BFA57D033C94CB3175F3333B82E2A3BE5E8E86F77986F0AA2042B1631F6367A4E5BB6BA2673AE783E0F438785156E18769EEDB9586269085DF077D354C0F8729067AD188DE4272E5C3D6741CDFA79C5BE9191B465B8C422560999C64F129E95A0DABE76";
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

