const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

const handlers = {};
const scope = 'https://example.test/visitlog/';
const stores = new Map();
const cache = {
  entries: new Map(),
  async addAll(urls) { for (const url of urls) this.entries.set(url, `cached:${url}`); },
  async match(request) { return this.entries.get(typeof request === 'string' ? request : request.url); },
};
const caches = {
  async open(name) { if (!stores.has(name)) stores.set(name, cache); return stores.get(name); },
  async keys() { return [...stores.keys()]; },
  async delete(name) { return stores.delete(name); },
};
const self = {
  registration: {scope},
  clients: {claim: async () => {}},
  addEventListener(name, callback) { handlers[name] = callback; },
};
const source = fs.readFileSync('tool/web_service_worker.js', 'utf8')
  .replace('__VERSION__', 'test')
  .replace('__FILES__', JSON.stringify(['index.html', 'main.dart.js']));
vm.runInNewContext(source, {self, caches, URL, fetch: async () => { throw Error('offline'); }});

(async () => {
  let work;
  handlers.install({waitUntil: (promise) => { work = promise; }});
  await work;
  assert.equal(cache.entries.size, 2);
  stores.set(`visitlog:${scope}:old`, {});
  stores.set('visitlog:https://example.test/another/:old', {});
  handlers.activate({waitUntil: (promise) => { work = promise; }});
  await work;
  assert.equal(stores.has(`visitlog:${scope}:old`), false);
  assert.equal(stores.has('visitlog:https://example.test/another/:old'), true);
  handlers.fetch({request: {method: 'GET', url: scope, mode: 'navigate'}, respondWith: (promise) => { work = promise; }});
  assert.equal(await work, `cached:${scope}index.html`);
  handlers.fetch({request: {method: 'GET', url: `${scope}main.dart.js`, mode: 'same-origin'}, respondWith: (promise) => { work = promise; }});
  assert.equal(await work, `cached:${scope}main.dart.js`);
  console.log('Offline service worker checks passed.');
})().catch((error) => { console.error(error); process.exitCode = 1; });
