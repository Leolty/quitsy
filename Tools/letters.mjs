// Makes docs/page/letter-*.webp and their measurements, docs/page/letters.js.
// Needs Google Chrome, Node 22 and cwebp.
import { execFileSync } from 'node:child_process';
import { rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { send, ask, wait, quit, home } from './chrome.mjs';

await send('Page.navigate', { url: home }); await wait(1500);
await ask(`(async () => { const f = new FontFace('Cherry', 'url(/Tools/cherry.woff2)'); await f.load(); document.fonts.add(f); window.letter = (await import('/Tools/letters.js')).letter; })()`);
const all = {}, png = join(tmpdir(), 'quitsy-letter.png');
for (const l of 'QuitsyB') {
  const { art, ...measured } = JSON.parse(await ask(`JSON.stringify(letter('${l}', 1024))`));
  writeFileSync(png, Buffer.from(art.split(',')[1], 'base64'));
  execFileSync('cwebp', ['-quiet', '-q', '92', '-m', '6', '-sharp_yuv', png, '-o', new URL(`../docs/page/letter-${l.toLowerCase()}.webp`, import.meta.url).pathname]);
  for (const k in measured) measured[k] = +measured[k].toFixed(4); all[l] = measured;
}
rmSync(png); const lines = Object.entries(all).map(([l, m]) => `  ${l}: { ${Object.entries(m).map(([k, v]) => `${k}: ${v}`).join(', ')} },`);
writeFileSync(new URL('../docs/page/letters.js', import.meta.url), `// Made by Tools/letters.mjs. Lengths are in letter sizes. Each picture is a
// square that hangs from the middle of its top, with \`above\` over the letter.
export const letters = {
${lines.join('\n')}
};
`);
await quit();
