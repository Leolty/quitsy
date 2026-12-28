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
const chrome = spawn(process.env.CHROME ?? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', ['--headless=new', '--user-data-dir=' + profile, '--no-first-run', '--disable-sync', '--use-angle=metal', '--ignore-gpu-blocklist', '--remote-debugging-port=0', 'about:blank']);
const port = await new Promise(r => chrome.stderr.on('data', d => { const m = /ws:\/\/127.0.0.1:(\d+)/.exec(d); if (m) r(m[1]); })); await wait(500);
const tab = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(t => t.type === 'page'), socket = new WebSocket(tab.webSocketDebuggerUrl);
await new Promise(r => socket.onopen = r); let id = 0; const asked = {};
socket.onmessage = e => { const m = JSON.parse(e.data); asked[m.id]?.(m.result ?? m.error); };
const send = (method, params = {}) => new Promise(r => { asked[++id] = r; socket.send(JSON.stringify({ id, method, params })); });
const ask = async expression => { const r = await send('Runtime.evaluate', { expression, returnByValue: true, awaitPromise: true }); if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description); return r.result.value; };
await send('Page.enable'); await send('Runtime.enable');
const home = `http://127.0.0.1:${server.address().port}/`;
const quit = async () => { await send('Browser.close'); await wait(300); chrome.kill(); server.close(); rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 }); process.exit(0); };
export { send, ask, wait, quit, home };
