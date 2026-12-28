// Films the name at the top of the web page, picture by picture, for the
// README. Needs Google Chrome and Node 22.
//
//   node Tools/banner.mjs <folder> <hour: 0 day, 1 sunset, 2 night> [card]
import { mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { send, ask, wait, quit, home, clock } from './chrome.mjs';

const [, , folder, hour = '0', only] = process.argv, card = only === 'card';

await send('Page.addScriptToEvaluateOnNewDocument', { source: clock(hour) });
const W = card ? 1200 : 1440;
await send('Emulation.setDeviceMetricsOverride', { width: W, height: card ? 630 : 900, deviceScaleFactor: card ? 1 : 1760 / 1440, mobile: false });
await send('Page.navigate', { url: home });
for (let i = 0; !(await ask(`document.documentElement.classList.contains('ready')`)); i++) { if (i > 100) throw new Error('The page never got ready'); await wait(150); }
rmSync(folder, { recursive: true, force: true }); mkdirSync(folder, { recursive: true });
await ask(`{ const s = document.createElement('style'); s.textContent = '.top, .more, .buy, .hint { display: none !important } html { scrollbar-width: none } ${card ? '.lead { font-size: 46px !important } .hero { min-height: 0 !important; height: 630px !important }' : ''}'; document.head.append(s); quitsy.lay(); }`);

if (card) {
  await wait(2600); const r = await send('Page.captureScreenshot', { format: 'png' }); writeFileSync(join(folder, 'card.png'), Buffer.from(r.data, 'base64'));
} else {
  // Everything hangs still first. The Q is clicked, a little later the B, and the loop closes when all six are back.
  await ask(`hold()`);
  await ask(`window.shot = async () => { const c = quitsy.letters.canvas; return new Promise(r => c.toBlob(async b => { const u = new Uint8Array(await b.arrayBuffer()); let s = ''; for (let i = 0; i < u.length; i += 32768) s += String.fromCharCode(...u.subarray(i, i + 32768)); r(btoa(s)); }, 'image/png')); }`);
  let n = 0, story = 0, turned = 0, back = -1; const times = [];
  for (let i = 0; i < 1000; i++) {
    // Two steps for a picture: at 33 a second the page would think the Mac is slow, and draw less sharply.
    const now = JSON.parse(await ask(`go(15).then(() => go(15)).then(() => JSON.stringify({ n: quitsy.letters.cords.filter(c => c.cut === null).length, all: quitsy.letters.cords.length, state: quitsy.letters.spider.state, name: quitsy.name }))`));
    if (i < 60) continue;
    if (!story) { story = i; await ask(`quitsy.press('Q')`); }
    if (!turned && now.name === 'Bitsy') turned = i;
    if (turned && i === turned + 100) await ask(`quitsy.press('B')`);
    if (turned && i > turned + 101 && now.name === 'Quitsy' && now.n === 6 && now.all === 6 && now.state === 'still' && back < 0) back = i;
    times.push(30); writeFileSync(join(folder, String(n++).padStart(4, '0') + '.png'), Buffer.from(await ask('shot()'), 'base64'));
    if (back >= 0 && i > back + 27) break;
  }
  writeFileSync(join(folder, 'times.txt'), times.join('\n')); console.log(n, 'pictures');
}
await quit();
