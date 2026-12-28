// Little pictures to hang up: the letters of the name, and apps that don't
// exist but that everybody has open.
function tile(side, [from, to], draw) {
  const c = document.createElement('canvas'), g = c.getContext('2d'); c.width = c.height = side; g.scale(side / 100, side / 100);
  const paint = g.createLinearGradient(0, 0, 0, 100); paint.addColorStop(0, from); paint.addColorStop(1, to);
  g.fillStyle = paint; g.beginPath(); g.roundRect(0.8, 0.8, 98.4, 98.4, 23); g.fill(); g.save(); g.clip();
  g.shadowColor = 'rgb(0 0 0 / .22)'; g.shadowBlur = side / 32; g.shadowOffsetY = side / 60; g.fillStyle = g.strokeStyle = '#fff'; g.lineCap = g.lineJoin = 'round'; draw(g); g.restore();
  return c;
}

// MARK: The name
// Face, and the same colour in shadow.
const faces = { Q: ['#5cc27c', '#2f8a50'], u: ['#5fa9ea', '#2f6fb4'], i: ['#fbbd4b', '#d48418'], t: ['#f4775a', '#bd4027'], s: ['#9a86e6', '#5f4cb4'], y: ['#4fc0b4', '#23857b'], B: ['#b9835a', '#7a4d30'] };
const ties = { t: 0.46, y: 0.2, u: 0.24 }, rim = 0.085, deep = 0.075, above = 0.1;
/**
 * A letter cut out like a sticker: coloured face, cream rim, a little thickness.
 * It hangs from the middle of the top of its square. Lengths are in letter sizes.
 */
export function letter(l, side) {
  const c = document.createElement('canvas'), g = c.getContext('2d'); c.width = c.height = side;
  g.font = '200px Cherry, Nunito, sans-serif'; const m = g.measureText(l), left = m.actualBoundingBoxLeft / 200, wide = left + m.actualBoundingBoxRight / 200, up = m.actualBoundingBoxAscent / 200, tall = up + m.actualBoundingBoxDescent / 200;
  const tie = wide * (ties[l] ?? 0.5), square = Math.max(2 * (Math.max(tie, wide - tie) + 0.12), tall + above + rim + deep + 0.03), z = side / square, x = side / 2 + (left - tie) * z, y = (above + up) * z, [face, shade] = faces[l];
  g.font = `${z}px Cherry, Nunito, sans-serif`; g.lineJoin = 'round';
  const cut = (dx, dy, colour, width) => { g.fillStyle = g.strokeStyle = colour; g.lineWidth = width * z; if (width) g.strokeText(l, x + dx * z, y + dy * z); g.fillText(l, x + dx * z, y + dy * z); };
  for (let k = deep; k > 0; k -= 1.2 / z) cut(k * 0.35, k, '#d9c4a2', rim * 2);
  cut(0, 0, '#fff6e4', rim * 2);
  for (let k = 0.045; k > 0; k -= 1.2 / z) cut(k * 0.2, k * 0.8, shade, 0);
  cut(0, 0, face, 0);
  // Light along the upper left edges.
  const t = document.createElement('canvas'), h = t.getContext('2d'); t.width = t.height = side; h.font = g.font; h.fillStyle = 'rgb(255 255 255 / .34)'; h.fillText(l, x, y); h.globalCompositeOperation = 'destination-out'; h.fillStyle = '#000'; h.fillText(l, x + 0.028 * z, y + 0.036 * z); g.drawImage(t, 0, 0);
  return { art: c, tie, wide, up, tall, square, above };
}

const flat = g => { g.shadowColor = 'transparent'; };
const box = (g, x, y, w, h, r, c = '#fff') => { g.fillStyle = c; g.beginPath(); g.roundRect(x, y, w, h, r); g.fill(); };
const line = (g, w, c, ...pts) => { g.strokeStyle = c; g.lineWidth = w; g.beginPath(); pts.forEach(([x, y], i) => i ? g.lineTo(x, y) : g.moveTo(x, y)); g.stroke(); };
const shape = (g, d, c = '#fff') => { g.fillStyle = c; g.fill(new Path2D(d)); };

// name, days open, days since it was used, megabytes, CPU, colours, picture
export const apps = [
  ['Untitled 7', 104, 97, 240, 0, ['#fdfdfb', '#e3e1da'], g => { flat(g); for (let i = 0; i < 4; i++) line(g, 4.5, '#b9b6ad', [24, 34 + i * 13], [i === 3 ? 46 : 76, 34 + i * 13]); line(g, 4.5, '#e2694d', [54, 66], [54, 80]); }],
  ['Flights to Lisbon', 71, 70, 610, 0, ['#8fd0f2', '#3d86c6'], g => shape(g, 'M82 18c5 5 2 11-3 16L67 46l7 33-7 7-15-26-12 12 1 11-6 6-7-14-14-7 6-6 11 1 12-12-26-15 7-7 33 7 12-12c5-5 11-8 16-5z')],
  ['Sourdough', 58, 55, 180, 0, ['#f7dcae', '#dc9f54'], g => { shape(g, 'M17 62c0-20 14-33 33-33s33 13 33 33c0 9-6 12-13 12H30c-7 0-13-3-13-12z', '#9a5a2a'); flat(g); for (const x of [36, 51, 66]) line(g, 5, '#f3d3a2', [x - 5, 58], [x + 4, 42]); }],
  ['Half a Novel', 45, 31, 320, 0, ['#8c6fb8', '#54407f'], g => { shape(g, 'M50 33c-9-7-21-8-33-6v43c12-2 24-1 33 6z'); shape(g, 'M50 33c9-7 21-8 33-6v43c-12-2-24-1-33 6z', 'rgb(255 255 255 / .5)'); flat(g); for (const y of [40, 50, 60]) line(g, 3, '#b7a3d6', [25, y - 1], [42, y + 2]); }],
  ['Mail', 41, 0.012, 650, 2.1, ['#5cb3f4', '#2b6fd6'], g => { box(g, 18, 28, 64, 45, 9); flat(g); line(g, 4.5, '#5a9be8', [23, 35], [50, 56], [77, 35]); }],
  ['Music', 38, 0.05, 480, 3.4, ['#fb7a8b', '#e23b5b'], g => { shape(g, 'M41 27l33-8v43a10.5 9 0 1 1-7-8.500V35l-19 4.600V69a10.500 9 0 1 1-7-8.500z'); }],
  ['Gym Plan', 30, 29, 150, 0, ['#5c6672', '#333b45'], g => { box(g, 30, 45.5, 40, 9, 2); for (const x of [20, 69]) box(g, x, 30, 11, 40, 5); for (const x of [12, 80]) box(g, x, 38, 8, 24, 4, '#ffcf6b'); }],
  ['Chat', 27, 0.003, 900, 6, ['#7fe08c', '#2fae55'], g => shape(g, 'M50 23c19 0 34 12 34 27S69 77 50 77c-4 0-8-.5-11-1.500-4 4-10 6-16 6 3-3 5-7 5-11-7-5-12-12-12-20.500C16 35 31 23 50 23z')],
  ['Taxes', 24, 23, 210, 0, ['#c9d3cb', '#8ea395'], g => { shape(g, 'M27 18h46v64l-7.700-5-7.600 5-7.700-5-7.700 5-7.600-5-7.700 5z'); flat(g); g.fillStyle = '#5f7a68'; g.font = '900 36px Nunito, sans-serif'; g.textAlign = 'center'; g.fillText('%', 50, 61); }],
  ['Calendar', 17, 0.2, 260, 0.4, ['#fdfdfb', '#e6e4de'], g => { flat(g); box(g, 0, 0, 100, 29, 0, '#e2573f'); g.fillStyle = '#35302c'; g.font = '800 54px Nunito, sans-serif'; g.textAlign = 'center'; g.fillText(new Date().getDate(), 50, 83); }],
  ['Learn Piano', 12, 11, 330, 0, ['#3b3a44', '#191820'], g => { for (let i = 0; i < 4; i++) box(g, 15 + i * 18, 27, 16, 50, 4); flat(g); for (const x of [27, 45, 63]) box(g, x, 25, 10, 29, 3, '#23222a'); }],
  ['Photos', 8, 2, 1400, 0.3, ['#ffd98a', '#f39b5c'], g => { g.beginPath(); g.arc(68, 33, 10, 0, 7); g.fill(); shape(g, 'M0 86l33-41 22 26 13-14 34 32v13H0z', '#3f7d74'); shape(g, 'M0 86l33-41 14 16.500L22 100H0z', '#5ba295'); }],
  ['Browser', 3, 0, 5200, 18, ['#fdfdfb', '#dfe5ea'], g => { flat(g); g.fillStyle = '#3f90dd'; g.beginPath(); g.arc(50, 50, 35, 0, 7); g.fill(); shape(g, 'M73 27L56 56l-12-12z', '#f0553f'); shape(g, 'M27 73l17-29 12 12z', '#fff'); }],
  ['This Page', 0, 0, 90, 4, ['#7a5f4c', '#4a3527'], g => { line(g, 2.600, 'rgb(255 255 255 / .9)', [50, 0], [50, 40]); box(g, 33, 40, 34, 34, 9, '#fff6e8'); flat(g); line(g, 4.500, '#4a3527', [50, 50], [50, 58], [56, 62]); }],
].map(([name, open, idle, ram, cpu, tint, draw], id) => ({ id, name, open: open * 86400, idle: idle * 86400, ram, cpu, art: side => tile(side, tint, draw) }));
