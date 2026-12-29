// One wall with things hanging from it, drawn with WebGL 2. The same picture
// as Sources/Stage.swift.
import { sphere, rings, sectors, norm, cross, sub, add, mul, len, Growth, smooth, sat } from './body.js';
import { Cord, Resident, Spring } from './life.js';
import { programs } from './shaders.js';

const { sin, cos, min, max, abs, exp, hypot, floor, ceil, sqrt, round } = Math;
const cam = norm([0, 0.096, 1]), up = cross(cam, [1, 0, 0]);
const lights = [[[-0.62, 0.97, 0.78], [0.30, 0.73, -0.77]], [[-0.72, 0.80, 0.62], [0.45, 0.41, -0.74]], [[-0.86, 0.78, 0.51], [0.76, 0.51, -0.71]]].map(l => l.map(norm));
const pencils = [[0.15, 0.19, 0.15, 0.74], [0.20, 0.12, 0.07, 0.70], [0.96, 0.89, 0.79, 0.52]];
const sheet = [512, 400];

/** The graphics chip, shared by every wall on the page. */
export class Painter {
  constructor(detail) {
    this.canvas = document.createElement('canvas'); this.canvas.width = this.canvas.height = 64; this.detail = detail;
    const gl = this.gl = this.canvas.getContext('webgl2', { antialias: true, alpha: false, depth: true, powerPreference: 'high-performance' });
    if (!gl) throw new Error('no WebGL 2');
    this.programs = {};
    for (const [name, code] of Object.entries(programs)) {
      const p = gl.createProgram();
      [gl.VERTEX_SHADER, gl.FRAGMENT_SHADER].forEach((kind, i) => { const s = gl.createShader(kind); gl.shaderSource(s, code[i]); gl.compileShader(s); gl.attachShader(p, s); });
      gl.linkProgram(p); this.programs[name] = { p, at: {} };
    }
    for (const [name, it] of Object.entries(this.programs)) {
      if (!gl.getProgramParameter(it.p, gl.LINK_STATUS)) throw new Error(name + ': ' + gl.getAttachedShaders(it.p).map(s => gl.getShaderInfoLog(s)).join('') + gl.getProgramInfoLog(it.p));
      ['Bones', 'Frame', 'Room'].forEach((b, i) => { const n = gl.getUniformBlockIndex(it.p, b); if (n !== gl.INVALID_INDEX) gl.uniformBlockBinding(it.p, n, i); });
    }
    this.blocks = [36 * 24, 32, 20].map((n, i) => { const b = gl.createBuffer(); gl.bindBuffer(gl.UNIFORM_BUFFER, b); gl.bufferData(gl.UNIFORM_BUFFER, n * 4, gl.DYNAMIC_DRAW); gl.bindBufferBase(gl.UNIFORM_BUFFER, i, b); return b; });
    this.lists = gl.createBuffer(); this.listed = gl.createVertexArray(); this.empty = gl.createVertexArray();
    // Every bone is the same ball, pulled into shape by the shader.
    const ball = new Float32Array(36 * sphere.length * 4), faces = []; let n = 0;
    for (let b = 0; b < 36; b++) for (const u of sphere) { ball.set([...u, b], n); n += 4; }
    for (let b = 0; b < 36; b++) for (let j = 0; j < rings; j++) for (let i = 0; i < sectors; i++) { const a = b * sphere.length + j * (sectors + 1) + i, c = a + sectors + 1; faces.push(a, c, a + 1, a + 1, c, c + 1); }
    this.ball = this.buffer(gl.ARRAY_BUFFER, ball); this.faces = this.buffer(gl.ELEMENT_ARRAY_BUFFER, new Uint16Array(faces)); this.faceCount = faces.length;
    this.lit = this.texture(gl.RGBA8, ...sheet); this.litting = gl.createFramebuffer();
    gl.bindFramebuffer(gl.FRAMEBUFFER, this.litting); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, this.lit, 0); gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    this.blank = this.texture(gl.RGBA8, 1, 1); gl.texSubImage2D(gl.TEXTURE_2D, 0, 0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array([0, 0, 0, 255]));
    this.coats = new Map(); this.wanted = new Map();
    this.worker = new Worker(new URL('./grow.js', import.meta.url), { type: 'module' });
    this.worker.onmessage = ({ data }) => { this.coats.set(data.key, this.dress(data)); this.wanted.get(data.key)?.(); this.wanted.delete(data.key); for (const [k, c] of this.coats) if (this.coats.size > 8 && k !== data.key) { this.drop(c); this.coats.delete(k); } };
  }
  buffer(kind, data) { const { gl } = this, b = gl.createBuffer(); gl.bindVertexArray(null); gl.bindBuffer(kind, b); gl.bufferData(kind, data, gl.STATIC_DRAW); return b; }
  texture(format, w, h, levels = 1) {
    const { gl } = this, t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t); gl.texStorage2D(gl.TEXTURE_2D, levels, format, w, h);
    for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, levels > 1 ? gl.LINEAR_MIPMAP_LINEAR : gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
    return t;
  }
  picture(image) {
    const { gl } = this, w = image.naturalWidth || image.width, h = image.naturalHeight || image.height, t = this.texture(gl.RGBA8, w, h, 3);
    gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, false); gl.texSubImage2D(gl.TEXTURE_2D, 0, 0, 0, w, h, gl.RGBA, gl.UNSIGNED_BYTE, image); gl.generateMipmap(gl.TEXTURE_2D); return t;
  }

  // MARK: Fur
  static key(growth, coat) { return `${coat}:${round(growth.stage * 20)}`; }
  /** Resolves once this coat is grown. It takes a moment, away from the page. */
  wear(growth, coat) {
    const key = Painter.key(growth, coat);
    if (this.coats.has(key)) { const c = this.coats.get(key); this.coats.delete(key); this.coats.set(key, c); return Promise.resolve(); }
    return new Promise(done => { const before = this.wanted.get(key); this.wanted.set(key, () => { before?.(); done(); }); if (!before) this.worker.postMessage([key, round(growth.stage * 20) / 20, coat, this.detail]); });
  }
  dress({ hair, skin, under, over }) {
    const { gl } = this, strands = this.buffer(gl.ARRAY_BUFFER, hair), paint = this.buffer(gl.ARRAY_BUFFER, skin);
    const lay = (first, each) => { const v = gl.createVertexArray(); gl.bindVertexArray(v); gl.bindBuffer(gl.ARRAY_BUFFER, strands); for (let i = 0; i < 6; i++) { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i, 4, gl.SHORT, false, 48, first * 48 + i * 8); gl.vertexAttribDivisor(i, each); } return v; };
    const body = gl.createVertexArray(); gl.bindVertexArray(body);
    gl.bindBuffer(gl.ARRAY_BUFFER, this.ball); gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 4, gl.FLOAT, false, 0, 0);
    gl.bindBuffer(gl.ARRAY_BUFFER, paint); gl.enableVertexAttribArray(1); gl.vertexAttribPointer(1, 4, gl.UNSIGNED_BYTE, true, 0, 0); gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, this.faces);
    const c = { under, over, all: lay(0, 0), short: lay(0, 1), long: lay(under, 1), body, buffers: [strands, paint] };
    gl.bindVertexArray(null); return c;
  }
  drop(c) { const { gl } = this; for (const v of [c.all, c.short, c.long, c.body]) gl.deleteVertexArray(v); c.buffers.forEach(b => gl.deleteBuffer(b)); }

  // MARK: Drawing
  use(name) { const it = this.programs[name], { gl } = this; gl.useProgram(it.p); return new Proxy({}, { get: (_, k) => it.at[k] ??= gl.getUniformLocation(it.p, k) }); }
  bind(unit, t, kind) { const { gl } = this; gl.activeTexture(gl.TEXTURE0 + unit); gl.bindTexture(kind ?? gl.TEXTURE_2D, t); }
  block(i, data) { const { gl } = this; gl.bindBuffer(gl.UNIFORM_BUFFER, this.blocks[i]); gl.bufferSubData(gl.UNIFORM_BUFFER, 0, data); }
  depth(test, write) { const { gl } = this; gl.depthFunc(test); gl.depthMask(write); }
  list(name, data, width) {
    if (!data.length) return;
    const { gl } = this, per = width / 4, at = this.use(name);
    if (name === 'icon' || name === 'cast') gl.uniform1i(at.art, 3);
    gl.bindVertexArray(this.listed); gl.bindBuffer(gl.ARRAY_BUFFER, this.lists); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(data), gl.STREAM_DRAW);
    for (let i = 0; i < 4; i++) { if (i < per) { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i, 4, gl.FLOAT, false, width * 4, i * 16); gl.vertexAttribDivisor(i, 1); } else gl.disableVertexAttribArray(i); }
    gl.drawArraysInstanced(gl.TRIANGLE_STRIP, 0, 4, data.length / width);
  }
}

/** Where things hang: longest first, from the left. */
export const rack = (shares, left, width, longest = 210) => {
  let z = shares.map(s => 23 + 27 * s ** 0.85);
  const gap = 5, all = z.reduce((a, b) => a + b, 0), k = min(1, (width - gap * (z.length - 1)) / all); z = z.map(x => x * k);
  const g = min(24, (width - z.reduce((a, b) => a + b, 0)) / max(1, z.length - 1)); let x = left;
  return shares.map((s, i) => { const spot = { x: x + z[i] / 2, length: 16 + longest * s, size: z[i] }; x += z[i] + g; return spot; });
};

export class Stage {
  /** `world`: across, down, and where the beam ends and the board begins, in points. */
  constructor(painter, canvas, world, { wall, hour = 0, home, big = 1, growth, coat, side = 128, most = 24 }) {
    Object.assign(this, { painter, canvas, world, wall, hour, cords: [], slots: new Map(), free: Array.from({ length: most }, (_, i) => most - 1 - i), expected: new Set(), ready: new Set(), fading: new Set(), chosen: null, hot: null, seen: null, shot: [0, 0, 1, 1], calm: false, coat, still: 0, trail: [], markMix: 1, side, fresh: true });
    this.sheet = canvas.getContext('2d', { alpha: false });
    this.spider = new Resident(world, home, growth, big); this.spider.night = hour === 2; this.worn = { growth, coat };
    this.spider.bitten = c => this.trembled(c);
    this.spider.landed = how => { for (const o of this.cords) { const d = abs(o.x.x - this.spider.center[0]); if (o.cut === null && d < 150) o.shiver((how < 1 ? 15 : 7) * (1 - d / 150) * (o.x.x < this.spider.center[0] ? -1 : 1)); } };
    const { gl } = painter; this.art = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D_ARRAY, this.art);
    gl.texStorage3D(gl.TEXTURE_2D_ARRAY, floor(Math.log2(side)) + 1, gl.RGBA8, side, side, most);
    for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D_ARRAY, k, v);
  }
  // MARK: What hangs here
  /**
   * `list`: `{id, art, x, length, size, dust}`, where `art` is a canvas.
   * With a `cut`, the art has a shape of its own: `{gap, tilt, left, right, tall}`.
   */
  hang(list, opening) {
    const { painter: { gl } } = this; let painted = false;
    list.forEach((h, i) => {
      let c = this.cords.find(c => c.id === h.id && c.cut === null);
      if (!c) {
        if (!this.free.length) return;
        const n = this.free.pop(); this.slots.set(h.id, n); painted = true;
        gl.activeTexture(gl.TEXTURE3); gl.bindTexture(gl.TEXTURE_2D_ARRAY, this.art); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true);
        gl.texSubImage3D(gl.TEXTURE_2D_ARRAY, 0, 0, 0, n, this.side, this.side, 1, gl.RGBA, gl.UNSIGNED_BYTE, h.art);
        c = new Cord(this.world, h.id, h.x, h.length, h.size, !this.calm); c.slot = n; if (opening) c.delay = 0.05 + 0.03 * i;
        this.cords.push(c);
      }
      c.place = h.x; c.reach = h.length; c.wide = h.size; c.dust = h.dust ?? 0; if (h.cut) { c.cutout = h.cut; c.gap = h.cut.gap; c.tilt = h.cut.tilt; }
      if (this.calm) { c.x = new Spring(h.x); c.length = new Spring(h.length); c.size = new Spring(h.size); }
    });
    if (painted) gl.generateMipmap(gl.TEXTURE_2D_ARRAY);
    for (const c of this.cords) if (c.cut === null && !list.some(h => h.id === c.id) && !this.expected.has(c.id)) { c.snap(3); this.trembled(c); }
    this.wake();
  }
  cord(id) { return this.cords.find(c => c.id === id && c.cut === null); }
  send(id) { const c = this.cord(id); if (!c) return; if (!c.cutout) { c.wind('on', this.calm); this.wake(); } if (this.calm) return; this.expected.add(id); this.spider.fetch(c); this.wake(); }
  /** It has quit. The spider bites if it is on its way. If it is busy elsewhere the thread goes on its own, unless it is `patient`. */
  release(id, patient) {
    const c = this.cord(id); if (!c) return; c.wind('done', this.calm);
    if (this.spider.target === c) this.spider.allow(); else if (!this.calm && (patient || this.spider.minds(c))) this.ready.add(id); else { this.spider.callOff(c); c.snap(3); this.trembled(c); }
    this.wake();
  }
  waiting(id) {
    this.expected.delete(id); this.ready.delete(id);
    const c = this.cord(id);
    if (c) { this.spider.callOff(c); c.wind('loose', this.calm); }
    this.wake();
  }
  spare(id) { this.expected.delete(id); this.ready.delete(id); const c = this.cord(id); if (c) { this.spider.callOff(c); c.wind('off', this.calm); } this.wake(); }
  trembled(c) {
    this.expected.delete(c.id); this.ready.delete(c.id); this.dropped?.(c.id);
    for (const o of this.cords) { const d = abs(o.x.x - c.x.x); if (o !== c && o.cut === null && d < 190) o.shiver(26 * (1 - d / 190) * (o.x.x > c.x.x ? 1 : -1)); }
  }
  pick(id) { this.chosen = id; const c = this.cord(id); if (c && !this.calm) { c.tug(); this.spider.feel(c.center); } this.wake(); }
  pointer(p) {
    if (!p) { this.seen = null; this.hot = null; this.cords.forEach(c => c.steady = false); this.spider.pointer = null; this.wake(); return null; }
    const id = this.at(p), c = id === null ? null : this.cord(id), now = performance.now() / 1000;
    this.spider.pointer = c ? c.center : p;
    // Touched once on the way in. After that it holds still.
    if (c && !this.calm && this.hot !== id) c.push(this.seen && now - this.seen.at < 0.12 ? max(-70, min(70, (p[0] - this.seen.p[0]) / max(0.004, now - this.seen.at) * 0.07)) : 26);
    for (const o of this.cords) o.steady = o.id === id;
    this.hot = id; this.seen = { p, at: now }; this.wake(); return id;
  }
  at([x, y]) {
    const here = this.cords.filter(c => c.cut === null), { top } = this.world; let best = null;
    if (y < top) return null;
    const cut = here.find(({ cutout: s, x: { x: m }, reach }) => s && x > m - s.left && x < m + s.right && y > top + reach - 6 && y < top + reach + s.tall + 6);
    if (cut) return cut.id;
    for (const c of here) { if (c.cutout) { if (abs(x - c.place) < 9 && y < top + c.reach) best ??= c; continue; } const d = abs(x - c.place), icon = top + c.reach + 4; if (y < icon + c.wide + 14 && d < (y > icon ? c.wide / 2 + 4 : min(9, c.wide / 2)) && (!best || d < abs(x - best.place))) best = c; }
    best ??= here.find(c => { if (c.cutout) return false; const m = c.center, r = c.wideNow / 2; return abs(x - m[0]) < r && abs(y - m[1]) < r; });
    return best ? best.id : null;
  }
  /** Pencil on plaster, like the marks beside a door that show how a child has grown. */
  mark(list) {
    const { gl } = this.painter, k = 2, c = document.createElement('canvas'); c.width = this.world.across * k; c.height = this.world.down * k;
    const g = c.getContext('2d'); g.fillStyle = '#000'; g.fillRect(0, 0, c.width, c.height); g.scale(k, k); g.font = '15px "Bradley Hand", "Segoe Print", "Comic Sans MS", cursive'; g.lineWidth = 0.9;
    for (const m of list) {
      const y = this.world.top + 24 + 210 * m.share, wide = g.measureText(m.label).width; let x = this.world.across > 600 ? 520 : 236;
      for (const s of m.beside ?? []) { const l = s.x - s.size / 2 - 4, r = s.x + s.size / 2 + 5, t = this.world.top + s.length - 2; if (y + 9 > t && y - 9 < t + s.size + 16 && r > x + 4 && l < x + 8 + wide) x = r; }
      if (x + wide > this.world.across - 15) continue;
      g.strokeStyle = 'rgb(255 255 255 / .44)'; g.beginPath(); g.moveTo(20, y); for (let u = 20; u < x; u += 20) g.lineTo(min(x, u + 20), y + 0.45 * sin((u + 20) * 0.031 + y)); g.stroke();
      g.fillStyle = '#fff'; g.fillText(m.label, x + 6, y + 4);
    }
    if (this.before) gl.deleteTexture(this.before);
    this.before = this.marks; this.marks = this.painter.picture(c); this.markMix = this.before && !this.calm ? 0 : 1; this.wake();
  }
  /** Somebody else, or the same one at another age. The old fur stays on until the new is grown. */
  async change(growth, coat) {
    const token = this.token = {}; await this.painter.wear(growth, coat);
    if (this.token !== token) return false;
    this.worn = { growth, coat }; this.fresh = true; this.spider.grow(growth); this.wake(); return true;
  }

  // MARK: The clock
  wake() { this.still = 0; }
  get lively() { return this.still < 0.4 || this.spider.busy; }
  advance(dt) {
    for (const c of this.cords) c.step(dt);
    const t = this.spider.target; if (t && this.ready.has(t.id)) { this.ready.delete(t.id); this.spider.allow(); }
    this.spider.eager = !this.calm; this.spider.step(dt);
    for (const c of this.cords) if (c.gone) this.free.push(c.slot);
    this.cords = this.cords.filter(c => !c.gone); this.markMix = min(1, this.markMix + dt / 0.35);
    let moving = this.markMix < 1;
    for (const c of this.cords) {
      const want = this.fading.has(c.id) || (c.cut !== null && c.heat < 0) ? -0.4 - 0.6 * c.wound : this.hot === c.id ? 1 : this.chosen === c.id ? 0.55 : 0;
      if (c.turn(dt)) moving = true;
      if (abs(want - c.heat) > 0.004) { c.heat += (want - c.heat) * min(1, dt * 12); moving = true; }
      if (!c.resting && (c.brisk > 0.06 || c.delay > 0)) moving = true;
    }
    this.still = moving ? 0 : this.still + dt;
  }
  bones(now, dt) {
    const data = new Float32Array(36 * 24), { spider } = this, off = [(now.origin[0] - spider.home[0]) / now.scale, (spider.home[1] - now.origin[1]) / now.scale, (now.origin[2] - 60) / now.scale];
    now.solids.forEach((a, i) => {
      const here = add(a.center, off), t = this.trail[i] ??= { last: here, lag: [0, 0, 0], v: [0, 0, 0] };
      if (this.fresh) { t.last = here; t.lag = [0, 0, 0]; t.v = [0, 0, 0]; } else if (dt > 0) {
        t.lag = add(t.lag, mul(sub(here, t.last), 0.42)); t.last = here;
        for (let left = dt; left > 0;) { const h = min(left, 0.006); left -= h; for (let k = 0; k < 3; k++) { t.v[k] += (t.lag[k] * -520 - t.v[k] * 20) * h; t.lag[k] += t.v[k] * h; } }
        const l = len(t.lag); if (l > 0.5) t.lag = mul(t.lag, 0.5 / l);
      }
      data.set([...a.center, a.coat, ...a.r, a.part, ...a.axes.x, 0, ...a.axes.y, 0, ...a.axes.z, 0, ...t.lag, now.lid], i * 24);
    });
    this.fresh = false; return data;
  }

  // MARK: Drawing
  render(dt) {
    const { painter, world, spider, hour, sheet: paper2d } = this, { gl } = painter, w = this.canvas.width, h = this.canvas.height, W = world.across, H = world.down, ratio = w / W;
    const coat = painter.coats.get(Painter.key(this.worn.growth, this.worn.coat));
    if (!w || !h) return;
    if (painter.canvas.width < w || painter.canvas.height < h) { painter.canvas.width = max(painter.canvas.width, w); painter.canvas.height = max(painter.canvas.height, h); }
    const now = spider.present(), out = spider.state === 'out', frame = new Float32Array(32), room = new Float32Array(20), [key, rim] = lights[hour];
    frame.set([...key, 0, ...rim, 0, ...cam, hour, ...up, this.worn.growth.old, now.origin[0], now.origin[1], now.scale, now.origin[2], W, H, ratio, 0, ...now.gaze, spider.clock, spider.grounded ? 1 : 0, 1, 1, 1, [1.02, 1.12, 1.08][hour] + 0.12 * spider.away]);
    room.set([W, H, ratio, spider.clock, hour, world.top, world.floor + 2, 0, this.markMix, 1 - this.markMix, 0, 0, ...pencils[hour], ...this.shot]);
    const bones = this.bones(now, dt);
    painter.block(0, bones); painter.block(1, frame); painter.block(2, room);
    gl.disable(gl.CULL_FACE);
    if (coat && !out) {
      // Light first: one sum for every hair.
      const at = painter.use('groom'); gl.bindFramebuffer(gl.FRAMEBUFFER, painter.litting); gl.viewport(0, 0, ...sheet); gl.disable(gl.BLEND); gl.disable(gl.DEPTH_TEST);
      gl.uniform2f(at.sheetSize, ...sheet); gl.bindVertexArray(coat.all); gl.drawArrays(gl.POINTS, 0, coat.under + coat.over); gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    }
    gl.viewport(0, 0, w, h); gl.enable(gl.SCISSOR_TEST); gl.scissor(0, 0, w, h); gl.enable(gl.DEPTH_TEST); gl.depthMask(true); gl.clear(gl.DEPTH_BUFFER_BIT);
    let at = painter.use('wall'); painter.depth(gl.ALWAYS, false); gl.disable(gl.BLEND);
    painter.bind(0, this.wall); painter.bind(1, this.marks ?? painter.blank); painter.bind(2, this.before ?? this.marks ?? painter.blank); gl.uniform1i(at.wall, 0); gl.uniform1i(at.now, 1); gl.uniform1i(at.old, 2);
    gl.bindVertexArray(painter.empty); gl.drawArrays(gl.TRIANGLES, 0, 3);
    gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    const { shade, behind, front, cards, casts, cuts } = this.threads();
    painter.bind(3, this.art, gl.TEXTURE_2D_ARRAY);
    painter.list('shade', casts, 12); painter.list('cast', cuts, 12); painter.list('silk', shade, 16);
    if (!out) {
      const high = spider.altitude / now.scale, k = spider.size;
      const dim = (box, rise, ground) => { const at = painter.use('under'); gl.uniform4f(at.box, ...box); gl.uniform4f(at.rise, ...rise); gl.uniform1f(at.ground, ground); gl.bindVertexArray(painter.empty); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4); };
      if (high < 1.6) dim([now.origin[0] - 3.4 * k, world.floor - 10, min(W, now.origin[0] + 3.4 * k), spider.home[1] + 0.55 * k], [high * 0.8, max(0, 1 - high / 1.6), 0, 0], spider.home[1]);
      if (!spider.grounded) {
        const far = max(0, (now.origin[2] - 4) / 56), r = now.scale * 2.4 + 40, o = [12 + 34 * far, 13 + 30 * far], [x, y] = spider.center;
        dim([max(0, x - r + o[0]), max(world.top, y - r + o[1]), min(W, x + r + o[0]), min(world.floor + 2, y + r + o[1])], [6 + 14 * far, (hour === 0 ? 0.34 : 0.44) * (1 - 0.55 * far), ...o], -1);
      }
      if (coat) {
        painter.depth(gl.LESS, true); gl.disable(gl.BLEND); painter.use('skin'); gl.bindVertexArray(coat.body); gl.drawElements(gl.TRIANGLES, painter.faceCount, gl.UNSIGNED_SHORT, 0);
        at = painter.use('hair'); painter.bind(4, painter.lit); gl.uniform1i(at.lights, 4); gl.enable(gl.SAMPLE_ALPHA_TO_COVERAGE);
        gl.uniform1i(at.first, 0); gl.uniform1i(at.segments, 2); gl.bindVertexArray(coat.short); gl.drawArraysInstanced(gl.TRIANGLE_STRIP, 0, 5, coat.under);
        gl.uniform1i(at.first, coat.under); gl.uniform1i(at.segments, 4); gl.bindVertexArray(coat.long); gl.drawArraysInstanced(gl.TRIANGLE_STRIP, 0, 9, coat.over);
        gl.disable(gl.SAMPLE_ALPHA_TO_COVERAGE); gl.enable(gl.BLEND);
      }
    }
    painter.depth(gl.LEQUAL, false); painter.list('silk', behind, 16); painter.list('icon', cards, 12); painter.list('silk', front, 16);
    gl.disable(gl.SCISSOR_TEST);
    paper2d.drawImage(painter.canvas, 0, painter.canvas.height - h, w, h, 0, 0, w, h);
  }
  threads() {
    const { spider, world } = this, shade = [], behind = [], front = [], cards = [], casts = [], cuts = [];
    const silk = (to, pts, z, width, alpha, phase, { from = 0, kind = 0, taper = 1 } = {}) => {
      const n = pts.length, way = i => { const a = pts[max(0, i - 1)], b = pts[min(n - 1, i + 1)], x = b[0] - a[0], y = b[1] - a[1], l = hypot(x, y); return l < 1e-4 ? [0, 1] : [x / l, y / l]; };
      for (let i = 0, s = from; i < n - 1; i++) {
        const a = pts[i], b = pts[i + 1], l = hypot(b[0] - a[0], b[1] - a[1]); if (l < 0.01) continue;
        to.push(a[0], a[1], z, width, b[0], b[1], z, alpha * (1 + (taper - 1) * i / max(1, n - 1)), s, s + l, phase, kind, ...way(i), ...way(i + 1)); s += l;
      }
    };
    const curve = (a, m, b, n) => Array.from({ length: n + 1 }, (_, i) => { const t = i / n, u = 1 - t; return [a[0] * u * u + m[0] * 2 * t * u + b[0] * t * t, a[1] * u * u + m[1] * 2 * t * u + b[1] * t * t]; });
    this.cords.forEach((c, order) => {
      const old = c.dust, w = c.wideNow, z = order % 2 ? 5 : 0, k = c.cutout ? 1.25 : max(1, w / 60), thick = (3 + old * 2.4 + 0.9 * c.heat) * k ** 0.5, alpha = 0.92 + 0.08 * c.heat, whole = c.cut === null, fade = whole ? 1 : max(0, 1 - c.loose / 1.1);
      const line = Array.from({ length: (c.cut ?? 12) + 1 }, (_, i) => c.point(i));
      if (line.at(-1)[1] - world.top > 1) {
        silk(shade, line.map(p => [p[0] + 6.5, p[1] + 4.5]), -20, 1.9 + old, 0.20 * fade, 0, { kind: 1 }); silk(behind, line, z, thick, alpha * fade, c.phase);
        const knot = c.at(min(13, c.length.x * 0.5));
        [-4.6, -1.9, 3.4].forEach((dx, i) => silk(behind, curve([c.x.x + dx * (1 + old * 0.5), world.top - 0.5], [c.x.x + dx * 0.2, world.top + 6], knot, 4), z, 1.1, 0.42 * fade, c.phase + i));
      }
      if (c.fallen) return;
      if (!whole) silk(behind, [0, 1, 2, 3, 4].map(n => [c.end[0] + sin(n * 0.9 + c.since * 9 + c.phase) * n * 1.6, c.end[1] - n * max(3, c.length.x * 0.018) * min(6, 12 - c.cut)]), z, 3, 0.7, c.phase, { taper: 0.2 });
      const turned = cos(c.twist), ca = cos(c.lean), sa = sin(c.lean), mid = c.center, on = (x, y) => { const u = x * w * turned, v = y * w; return [mid[0] + u * ca - v * sa, mid[1] + u * sa + v * ca]; };
      const size = w * (1 + 0.07 * c.heat + c.pop.x), clip = whole ? 0 : world.floor + 2;
      (c.cutout ? cuts : casts).push(...mid, 0, size, c.lean, c.twist, old, 1, 0, 0, c.slot, clip);
      for (let s = c.cutout ? 0 : 4; s >= 0; s--) cards.push(...mid, z, size, c.lean, c.twist, old, 1, c.cutout ? -0.001 : s, c.heat, c.slot, clip);
      if (c.pluck >= 0 && whole) {
        // The gleam that runs up from it when it is chosen.
        const u = c.pluck / 0.46, l = c.length.x, m = l * (1 - u), half = min(34, 8 + l * 0.3), a = max(0, m - half), b = min(l, m + half);
        if (b - a > 2 && u < 1) silk(front, Array.from({ length: 11 }, (_, i) => c.at(a + (b - a) * i / 10)), z + 1, 9, sat(u * 8) * sat((1 - u) * 3), half, { from: a - m, kind: 2 });
      }
      if (!c.cutout && (whole || mid[1] < world.floor - w)) {
        const e = c.end;
        [-0.40, -0.33, 0.31, 0.41].forEach((dx, i) => { const strong = i % 3 === 0, edge = on(dx, -0.488); silk(front, [...curve(e, [(e[0] + edge[0]) / 2 + dx * 2, (e[1] + edge[1]) / 2 - 0.4], edge, 5), on(dx * 1.09, -0.42)], z + 3.5, (strong ? 2.1 : 1.2) * k ** 0.5, strong ? 0.86 : 0.5, c.phase + i * 1.3, { taper: 0.75 }); });
        // Bands of silk from the bottom up, each one over the front and then on behind the icon, close along its rounded corners.
        for (let i = 0, fade = 1 - c.slack * c.slack, size = max(0.8, w / 42); i < 12; i++) {
          const u = sat((c.wound * 12 - i) * 1.5); if (u <= 0) break;
          const seed = sin(i * 7.3 + c.phase * 3), from = 0.43 - 0.76 * i / 12 + 0.035 * seed, sag = 0.035 + c.slack * (0.26 + 0.12 * seed), edge = y => 0.27 + sqrt(0.235 * 0.235 - min(0.2, max(0, abs(y) - 0.26)) ** 2);
          const y0 = max(-0.44, min(0.45, from)), y1 = max(-0.44, min(0.45, from - 0.05 - 0.13 * sin(i * 2.1 + c.phase))), x0 = -edge(y0), x1 = edge(y1);
          const band = Array.from({ length: max(1, ceil(8 * u)) + 1 }, (_, j) => { const t = min(u, j / 8), y = y0 + (y1 - y0) * t + sag * 4 * t * (1 - t); return on(x0 + (x1 - x0) * t, c.slack > 0 ? y : min(0.485, y)); });
          silk(front, band.map(p => [p[0] + 0.5, p[1] + 1.3]), z + 4, 1.9 * size, 0.30 * fade, 0, { kind: 1 });
          silk(front, band, z + 4.2, (2.5 + 0.5 * seed) * size, 0.92 * fade, c.phase + i * 2.1);
        }
      }
    });
    // A jumping spider always leaves a line behind it.
    if (spider.safetyFade > 0.02) { const a = spider.anchor, b = spider.spinneret, d = hypot(b[0] - a[0], b[1] - a[1]); silk(behind, curve(a, [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2 + 8 + d * 0.10], b, 16), 20, 2.2, 0.75 * spider.safetyFade, 1.3); }
    if (spider.coming > 0.01) {
      const k = spider.coming, b = spider.spinneret, top = [spider.home[0], world.top], end = spider.state === 'descend' ? [spider.center[0], b[1] - 10] : [spider.home[0] + 6 * (1 - k), world.top + (b[1] - world.top) * k];
      if (end[1] > world.top) silk(behind, curve(top, [(top[0] + end[0]) / 2 + 3 * (1 - k), (top[1] + end[1]) / 2], end, 14), 20, 2.6, min(1, k * 1.4), 4.1);
    }
    return { shade, behind, front, cards, casts, cuts };
  }
}
export { Growth };
