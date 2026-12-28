// Clicks about on the web page faster than anybody would, and checks that it
// always comes back in order. Needs Google Chrome and Node 22.
//
//   node Tools/clicks.mjs [seed] [rounds] [calm]
import { send, ask, wait, quit, home, clock } from './chrome.mjs';

const [, , seed = '1', rounds = '30', calm] = process.argv;
if (calm) await send('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-reduced-motion', value: 'reduce' }] });
await send('Page.addScriptToEvaluateOnNewDocument', { source: clock(0) });
await send('Emulation.setDeviceMetricsOverride', { width: 1280, height: 900, deviceScaleFactor: 0.25, mobile: false });
await send('Page.navigate', { url: home });
for (let i = 0; !(await ask(`document.documentElement.classList.contains('ready')`)); i++) { if (i > 100) throw new Error('The page never got ready'); await wait(150); }
await ask(`hold()`);
const wrong = await ask(`(async () => {
  let dice = ${Number(seed)} * 7919 + 13; const roll = n => (dice = dice * 48271 % 2147483647) % n, wrong = [];
  addEventListener('error', e => wrong.push('error: ' + e.message)); addEventListener('unhandledrejection', e => wrong.push('error: ' + e.reason));
  const { letters, demo } = quitsy, box = document.getElementById('window'), hero = document.getElementById('hero');
  // Drawing isn't tested here, and takes nearly all the time.
  for (const s of [letters, demo]) { s.render = () => {}; Object.defineProperty(s, 'visible', { get: () => true, set() {} }); }
  const run = async s => { for (let t = 0; t < s; t += 0.03) await go(30); };
  const click = (on, stage, c) => { const r = stage.canvas.getBoundingClientRect(), [x, y] = c.center; on.dispatchEvent(new MouseEvent('click', { bubbles: true, clientX: r.left + x * stage.k, clientY: r.top + y * stage.k })); };
  const whole = s => s.cords.filter(c => c.cut === null), any = l => l[roll(l.length)];
  const at = () => letters.spider.state + '/' + letters.cords.length + ' ' + demo.spider.state + '/' + demo.cords.length;
  await run(3);
  // Clicking on and on quits one app and nobody else.
  const button = document.getElementById('quit'), before = whole(demo).length; button.click(); let down = 0;
  for (let t = 0.1; t < 5; t += 0.1) { await run(0.1); button.click(); if (!down && whole(demo).length < before) down = t; }
  if (whole(demo).length !== before - 1 || !down || down > 3) wrong.push('clicking on: ' + (before - whole(demo).length) + ' apps quit, the first after ' + down.toFixed(1) + ' s');
  await run(3);
  for (let n = 0; n < ${Number(rounds)}; n++) {
    const did = [];
    for (let k = 2 + roll(9); k > 0; k--) {
      const what = roll(10);
      if (what < 4) { const c = any(whole(letters)); if (c) { click(hero, letters, c); did.push('letter ' + c.id); } }
      else if (what < 8) { const c = any(whole(demo)); if (c) { click(box, demo, c); did.push('quit ' + c.id); if (roll(4)) document.getElementById('quit').click(); } }
      else if (what < 9) { any([...document.querySelectorAll('#orders button')]).click(); did.push('sort'); }
      else { document.querySelector('#uptime button')?.click(); did.push('again'); }
      await run(any([0.03, 0.1, 0.3, 0.8, 2]));
    }
    await run(70);
    const spelt = whole(letters).sort((a, b) => a.place - b.place).length, there = [...document.querySelectorAll('#names button')].length, hung = whole(demo).length;
    const bad = [];
    if (letters.spider.busy || demo.spider.busy) bad.push('a spider is still away: ' + at());
    if (letters.expected.size || demo.expected.size || letters.ready.size || demo.ready.size || demo.spider.next.length || letters.spider.next.length) bad.push('something is still expected');
    if (!['Quitsy', 'Bitsy'].includes(quitsy.name) || spelt !== quitsy.name.length) bad.push('it says ' + quitsy.name + ', with ' + spelt + ' letters');
    if (there !== hung) bad.push(there + ' apps, ' + hung + ' on the wall');
    if (whole(demo).some(c => c.held) || whole(letters).some(c => c.held)) bad.push('a thread is still held');
    if (document.getElementById('quit').classList.contains('rest') || document.getElementById('quit').hidden) bad.push('Quit is still off');
    if (bad.length) { wrong.push('round ' + n + ': ' + bad.join(', ') + '\\n    after ' + did.join(', ')); if (wrong.length > 5) break; }
  }
  return wrong;
})()`);
console.log(wrong.length ? wrong.join('\n') : `ok ${rounds} rounds of quick clicks, seed ${seed}${calm ? ', with less motion' : ''}`);
await quit(wrong.length ? 1 : 0);
