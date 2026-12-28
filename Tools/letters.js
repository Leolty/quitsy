// Models the letters of the name: each is blown up a little inside its outline
// and lit from the upper left, like everything on the wall. Runs in a browser.
const colours = { Q: '#5cc27c', u: '#5fa9ea', i: '#fbbd4b', t: '#f4775a', s: '#9a86e6', y: '#4fc0b4', B: '#cf9468' };
const ties = { t: 0.46, y: 0.2, u: 0.24 };
/** A running average, both ways. */
function soften(f, n, r) {
  const line = new Float32Array(n);
  for (const [a, b] of [[1, n], [n, 1]]) for (let i = 0; i < n; i++) {
    let sum = 0; for (let q = 0; q < r; q++) sum += f[i * b + q * a];
    for (let q = 0; q < n; q++) { if (q + r < n) sum += f[i * b + (q + r) * a]; if (q > r) sum -= f[i * b + (q - r - 1) * a]; line[q] = sum / (2 * r + 1); }
    for (let q = 0; q < n; q++) f[i * b + q * a] = line[q];
  }
}
const dark = { Q: '#1f7a45', u: '#2360a8', i: '#c56f10', t: '#a92f1c', s: '#4d3da6', y: '#17706a', B: '#74432a' };
const hex = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16)), sat = x => Math.min(1, Math.max(0, x));
/** Blown up like a balloon inside its outline: wide parts rise higher than narrow ones. */
function inflate(mask, n) {
  let size = n / 8 | 0, h = new Float32Array(size * size);
  for (; ; size *= 2) {
    const k = n / size, inside = new Float32Array(size * size), pull = (k / n) ** 2 * 4;
    for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) inside[y * size + x] = mask[((y + 0.5) * k | 0) * n + ((x + 0.5) * k | 0)];
    for (let r = 0, turns = size < 200 ? 500 : size < 400 ? 160 : 60; r < turns * 2; r++) for (let y = 1; y < size - 1; y++) for (let x = 1 + ((y + r) & 1); x < size - 1; x += 2) {
      const i = y * size + x; if (inside[i] < 0.02) { h[i] = 0; continue; }
      const v = ((h[i - 1] + h[i + 1] + h[i - size] + h[i + size] + pull) / 4) * Math.min(1, inside[i] * 1.0); h[i] += (v - h[i]) * (inside[i] > 0.98 ? 1.6 : 1);
    }
    if (size === n) return h;
    const next = new Float32Array(size * size * 4); for (let y = 0; y < size * 2; y++) for (let x = 0; x < size * 2; x++) next[y * size * 2 + x] = h[(y >> 1) * size + (x >> 1)]; h = next;
  }
}
export function letter(l, side) {
  const make = () => { const c = document.createElement('canvas'); c.width = c.height = side; return [c, c.getContext('2d', { willReadFrequently: true })]; }, n = side, [c, g] = make(), font = z => `${z}px Cherry`;
  g.font = font(200); const m = g.measureText(l), left = m.actualBoundingBoxLeft / 200, wide = left + m.actualBoundingBoxRight / 200, up = m.actualBoundingBoxAscent / 200, tall = up + m.actualBoundingBoxDescent / 200, above = 0.1;
  const tie = wide * (ties[l] ?? 0.5), square = Math.max(2 * (Math.max(tie, wide - tie) + above), tall + above * 2), z = side / square, x0 = side / 2 + (left - tie) * z, y0 = (above + up) * z, base = hex(colours[l]), deep = hex(dark[l]);
  const glyph = (g, extra) => { g.font = font(z); g.lineJoin = 'round'; g.lineWidth = extra * 2 * z; g.strokeText(l, x0, y0); g.fillText(l, x0, y0); };
  const [f, fg] = make(); fg.fillStyle = fg.strokeStyle = colours[l]; glyph(fg, 0.006);
  const picture = fg.getImageData(0, 0, n, n), px = picture.data, mask = new Float32Array(n * n); for (let i = 0; i < n * n; i++) mask[i] = px[i * 4 + 3] / 255;
  const u = inflate(mask, n), high = new Float32Array(n * n); for (let i = 0; i < n * n; i++) high[i] = Math.sqrt(Math.max(0, u[i])) * n * 0.9 * 0.5;
  soften(high, n, 3); soften(high, n, 2); const wideAverage = high.slice(); for (let i = 0; i < 2; i++) soften(wideAverage, n, Math.round(0.05 * z));
  for (let y = 1; y < n - 1; y++) for (let x = 1; x < n - 1; x++) {
    const i = y * n + x; if (!px[i * 4 + 3]) continue;
    const dx = (high[i - 1] - high[i + 1]) / 2, dy = (high[i - n] - high[i + n]) / 2, k = 1 / Math.hypot(dx, dy, 1), a = dx * k, b = dy * k, up = k;
    const key = a * -0.42 + b * -0.62 + up * 0.66, lit = sat((key + 0.25) / 1.2), sink = sat((wideAverage[i] - high[i]) / (0.09 * z)) * 0.4, edge = (1 - up) ** 2.2;
    const broad = Math.max(0, a * -0.32 + b * -0.52 + up * 0.79) ** 14;
    const shade = sat(1.06 - lit * 1.22 + sink), below = sat(b * 0.9 - 0.25) * edge * 0.55;
    for (let j = 0; j < 3; j++) { let v = base[j] * (1 + 0.10 * lit) + (deep[j] - base[j]) * shade; v += [255, 196, 140][j] * below * 0.42; v += (255 - v) * (broad * 0.14); px[i * 4 + j] = Math.min(255, v); }
  }
  fg.putImageData(picture, 0, 0);
  // Its shadow falls on the letter beside it, which keeps the two apart.
  g.shadowColor = 'rgb(20 14 10 / .45)'; g.shadowBlur = 0.06 * z; g.shadowOffsetX = 0.014 * z; g.shadowOffsetY = 0.026 * z;
  g.drawImage(f, 0, 0); return { art: c.toDataURL('image/png'), tie, wide, up, tall, square, above };
}
