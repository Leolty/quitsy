// A web server for this project and a Chrome without a window to look at it with.
import { spawn } from 'node:child_process';
import { createServer } from 'node:http';
import { readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, normalize } from 'node:path';

const root = new URL('../', import.meta.url).pathname;
const kinds = { js: 'text/javascript', html: 'text/html', css: 'text/css', webp: 'image/webp', png: 'image/png', woff2: 'font/woff2' };
const server = createServer((q, r) => {
  let p = normalize(decodeURIComponent(new URL(q.url, 'http://x').pathname)); if (p.endsWith('/')) p += 'index.html';
  try { const d = readFileSync((p.startsWith('/Tools/') ? root : root + 'docs') + p); r.writeHead(200, { 'Content-Type': kinds[p.split('.').pop()] ?? 'application/octet-stream' }); r.end(d); } catch { r.writeHead(404); r.end(); }
}).listen(0, '127.0.0.1');
await new Promise(r => server.on('listening', r));

const wait = ms => new Promise(r => setTimeout(r, ms)), profile = join(tmpdir(), 'quitsy-banner-' + process.pid);
const chrome = spawn(process.env.CHROME ?? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', ['--headless=new', '--user-data-dir=' + profile, '--no-first-run', '--use-mock-keychain', '--password-store=basic', '--disable-sync', '--use-angle=metal', '--ignore-gpu-blocklist', '--remote-debugging-port=0', 'about:blank']);
const port = await new Promise(r => chrome.stderr.on('data', d => { const m = /ws:\/\/127.0.0.1:(\d+)/.exec(d); if (m) r(m[1]); })); await wait(500);
const tab = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(t => t.type === 'page'), socket = new WebSocket(tab.webSocketDebuggerUrl);
await new Promise(r => socket.onopen = r); let id = 0; const asked = {};
socket.onmessage = e => { const m = JSON.parse(e.data); asked[m.id]?.(m.result ?? m.error); };
const send = (method, params = {}) => new Promise(r => { asked[++id] = r; socket.send(JSON.stringify({ id, method, params })); });
const ask = async expression => { const r = await send('Runtime.evaluate', { expression, returnByValue: true, awaitPromise: true }); if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description); return r.result.value; };
await send('Page.enable'); await send('Runtime.enable');
const home = `http://127.0.0.1:${server.address().port}/`;
const quit = async (code = 0) => { await send('Browser.close'); await wait(300); chrome.kill(); server.close(); rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 }); process.exit(code); };
export { send, ask, wait, quit, home };

// The page's own clock, which only moves when we say so. Nothing waits for long.
export const clock = hour => `{
  const real = { now: performance.now.bind(performance), timeout: setTimeout, frame: requestAnimationFrame };
  let time = 0, held = false, count = 1e6, due = [], frames = [];
  performance.now = () => held ? time : real.now();
  window.setTimeout = (f, ms = 0) => held ? (due.push({ id: ++count, at: time + Math.min(ms, 2600), f }), count) : real.timeout.call(window, f, ms);
  const clear = clearTimeout; window.clearTimeout = n => { due = due.filter(d => d.id !== n); clear.call(window, n); };
  window.requestAnimationFrame = f => held ? frames.push(f) : real.frame.call(window, t => held ? frames.push(f) : f(t));
  const settle = async () => { for (let i = 0; i < 12; i++) await null; };
  window.hold = () => { time = real.now(); held = true; return new Promise(r => { const look = () => frames.length ? r() : real.timeout.call(window, look, 20); look(); }); };
  window.go = async ms => {
    time += ms;
    for (;;) { const next = due.filter(d => d.at <= time).sort((a, b) => a.at - b.at)[0]; if (!next) break; due = due.filter(d => d !== next); next.f(); await settle(); }
    const all = frames; frames = []; all.forEach(f => f(time)); await settle();
  };
  Date.prototype.getHours = () => [10, 17, 22][${hour}];
  Math.random = (s => () => (s = s * 16807 % 2147483647) / 2147483647)(7);
}`;
