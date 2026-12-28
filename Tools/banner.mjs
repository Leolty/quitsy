// Films the name at the top of the web page, picture by picture, for the
// README. Needs Google Chrome and Node 22.
//
//   node Tools/banner.mjs <folder> <hour: 0 day, 1 sunset, 2 night> [card]
import { spawn } from 'node:child_process';
import { createServer } from 'node:http';
import { mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, normalize } from 'node:path';

const [, , folder, hour = '0', only] = process.argv, docs = new URL('../docs/', import.meta.url).pathname, card = only === 'card';
const kinds = { js: 'text/javascript', html: 'text/html', css: 'text/css', webp: 'image/webp', png: 'image/png', woff2: 'font/woff2' };
const server = createServer((q, r) => {
  let p = normalize(decodeURIComponent(new URL(q.url, 'http://x').pathname)); if (p.endsWith('/')) p += 'index.html';
  try { const d = readFileSync(docs + p); r.writeHead(200, { 'Content-Type': kinds[p.split('.').pop()] ?? 'application/octet-stream' }); r.end(d); } catch { r.writeHead(404); r.end(); }
}).listen(0, '127.0.0.1');
await new Promise(r => server.on('listening', r));

const wait = ms => new Promise(r => setTimeout(r, ms)), profile = join(tmpdir(), 'quitsy-banner-' + process.pid);
const chrome = spawn(process.env.CHROME ?? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', ['--headless=new', '--user-data-dir=' + profile, '--no-first-run', '--disable-sync', '--use-angle=metal', '--ignore-gpu-blocklist', '--remote-debugging-port=0', 'about:blank']);
const port = await new Promise(r => chrome.stderr.on('data', d => { const m = /ws:\/\/127.0.0.1:(\d+)/.exec(d); if (m) r(m[1]); })); await wait(500);
const tab = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(t => t.type === 'page'), socket = new WebSocket(tab.webSocketDebuggerUrl);
await new Promise(r => socket.onopen = r); let id = 0; const asked = {};
socket.onmessage = e => { const m = JSON.parse(e.data); asked[m.id]?.(m.result ?? m.error); };
const send = (method, params = {}) => new Promise(r => { asked[++id] = r; socket.send(JSON.stringify({ id, method, params })); });
const ask = async expression => { const r = await send('Runtime.evaluate', { expression, returnByValue: true, awaitPromise: true }); if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description); return r.result.value; };

// The page's own clock, which only moves when we say so. Nothing waits for long.
const clock = `{
  const real = { now: performance.now.bind(performance), timeout: setTimeout, frame: requestAnimationFrame };
  let time = 0, held = false, count = 1e6, due = [], frames = [];
  performance.now = () => held ? time : real.now();
  window.setTimeout = (f, ms = 0) => held ? (due.push({ id: ++count, at: time + Math.min(ms, 2600), f }), count) : real.timeout.call(window, f, ms);
  const clear = clearTimeout; window.clearTimeout = n => { due = due.filter(d => d.id !== n); clear.call(window, n); };
  window.requestAnimationFrame = f => held ? frames.push(f) : real.frame.call(window, t => held ? frames.push(f) : f(t));
  const settle = async () => { for (let i = 0; i < 12; i++) await null; };
  window.hold = () => { time = real.now(); held = true; };
  window.go = async ms => {
    time += ms;
    for (;;) { const next = due.filter(d => d.at <= time).sort((a, b) => a.at - b.at)[0]; if (!next) break; due = due.filter(d => d !== next); next.f(); await settle(); }
    const all = frames; frames = []; all.forEach(f => f(time)); await settle();
  };
  Date.prototype.getHours = () => [10, 17, 22][${hour}];
  Math.random = (s => () => (s = s * 16807 % 2147483647) / 2147483647)(7);
}`;
await send('Page.enable'); await send('Runtime.enable'); await send('Page.addScriptToEvaluateOnNewDocument', { source: clock });
const W = card ? 1200 : 1440;
await send('Emulation.setDeviceMetricsOverride', { width: W, height: card ? 630 : 900, deviceScaleFactor: card ? 1 : 0.85, mobile: false });
await send('Page.navigate', { url: `http://127.0.0.1:${server.address().port}/` });
for (let i = 0; !(await ask(`document.documentElement.classList.contains('ready')`)); i++) { if (i > 100) throw new Error('The page never got ready'); await wait(150); }
rmSync(folder, { recursive: true, force: true }); mkdirSync(folder, { recursive: true });
await ask(`{ const s = document.createElement('style'); s.textContent = '.top, .more, .buy, .hint { display: none !important } html { scrollbar-width: none } ${card ? '.lead { font-size: 46px !important } .hero { min-height: 0 !important; height: 630px !important }' : ''}'; document.head.append(s); quitsy.lay(); }`);

if (card) {
  await wait(2600); const r = await send('Page.captureScreenshot', { format: 'png' }); writeFileSync(join(folder, 'card.png'), Buffer.from(r.data, 'base64'));
} else {
  // Everything hangs still first. The spider bites soon after, and the loop closes when all six are back.
  await ask(`hold()`);
  await ask(`window.shot = async () => { const c = quitsy.letters.canvas; return new Promise(r => c.toBlob(async b => { const u = new Uint8Array(await b.arrayBuffer()); let s = ''; for (let i = 0; i < u.length; i += 32768) s += String.fromCharCode(...u.subarray(i, i + 32768)); r(btoa(s)); }, 'image/png')); }`);
  let n = 0, story = 0, back = -1; const times = [];
  for (let i = 0; i < 1500; i++) {
    const now = JSON.parse(await ask(`go(20).then(() => JSON.stringify({ n: quitsy.letters.cords.filter(c => c.cut === null).length, all: quitsy.letters.cords.length, state: quitsy.letters.spider.state, quick: quitsy.letters.spider.state !== 'still' || quitsy.letters.cords.some(c => c.brisk > 0.12) }))`));
    if (!story && now.state === 'look') story = i;
    if (!story && i < 90) continue;
    if (story && i > story + 400 && now.n === 6 && now.all === 6 && now.state === 'still' && back < 0) back = i;
    // Breathing is slow: 25 pictures a second will do. Everything else gets 50.
    if (!now.quick && i % 2) { if (times.length) times[times.length - 1] += 20; continue; }
    times.push(20); writeFileSync(join(folder, String(n++).padStart(4, '0') + '.png'), Buffer.from(await ask('shot()'), 'base64'));
    if (back >= 0 && i > back + 40) break;
  }
  writeFileSync(join(folder, 'times.txt'), times.join('\n')); console.log(n, 'pictures');
}
await send('Browser.close'); await wait(300); chrome.kill(); server.close(); rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 }); process.exit(0);
