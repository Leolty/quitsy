// What moves: silk, and the spider who lives there. The same sums as
// Sources/Cord.swift and Resident.swift.
import { add, sub, mul, dot, cross, norm, len, sat, smooth, lerp, basis, turnBy, both, inside, yaw, solids, pose, paw } from './body.js';
const { sin, cos, abs, min, max, exp, atan2, PI, pow, hypot } = Math;

/** Something that moves towards a place and may overshoot a little. */
export class Spring {
  constructor(x) { this.x = x; this.v = 0; }
  go(to, speed, damping, dt) {
    for (let left = dt; left > 0;) { const h = min(left, 1 / 240); left -= h; this.v += ((to - this.x) * speed * speed - 2 * damping * speed * this.v) * h; this.x += this.v * h; }
  }
}

const gravity = 1900, N = 13, last = N - 1;

/** One line of silk with something on the end of it. A chain of points with almost no weight, and one point with all of it. */
export class Cord {
  constructor(world, id, x, length, size, dropping) {
    Object.assign(this, { world, id, place: x, reach: length, wide: size, x: new Spring(x), length: new Spring(dropping ? 6 : length), size: new Spring(size), pop: new Spring(0) });
    Object.assign(this, { angle: 0, spin: 0, twist: 0, whirl: 0, steady: false, pluck: -1, dust: 0, delay: 0, cut: null, since: 0, loose: 0, held: false, calm: 0, lively: 1, brisk: 0, quiet: 0, faced: 0, resting: false, heat: 0 });
    this.winding = null; this.wound = 0; this.slack = 0; this.waited = 0;
    this.phase = ((id * 61) % 97) / 9.7; this.gap = 8; this.tilt = 0;
    this.base = x; this.rest = [0, 0]; this.fall = [0, 0]; this.drop = [0, 0];
    const l = dropping ? 6 : length;
    this.q = Array.from({ length: N }, (_, i) => [0, l * i / last]); this.old = this.q.map(p => [...p]);
    if (dropping) { this.twist = 0.6 * sin(this.phase * 3); this.whirl = 1.2 * cos(this.phase * 5); }
  }
  point(i) { return [this.q[i][0] + this.base, this.q[i][1] + this.world.top]; }
  get end() { return this.cut === null ? this.point(last) : this.fall; }
  get wideNow() { return max(1, this.size.x); }
  get lean() { return this.angle + this.tilt; }
  get center() { const d = this.wideNow / 2 + this.gap, e = this.end, a = this.lean; return [e[0] - sin(a) * d, e[1] + cos(a) * d]; }
  get gone() { return this.cut !== null && this.since > 1.2 && this.loose > 1.2; }
  get fallen() { return this.cut !== null && this.center[1] - this.wideNow > this.world.floor + 30; }
  stir() { this.quiet = 0; this.resting = false; }
  push(x) { if (this.cut !== null) return; this.stir(); this.old[last][0] -= x / 240; this.whirl += x * 0.011; }
  /** Chosen: a short tug, as if to ask "this one?" */
  tug() { if (this.cut !== null) return; this.stir(); this.pluck = 0; this.pop.v += 2.7; this.length.v += 130; this.whirl += this.phase > 5 ? 5.5 : -5.5; }
  /** Asked to quit, silk winds around the icon ('on'). The rest goes on quickly once it has gone ('done'), and if it stays the silk comes off ('off'). */
  wind(how, atOnce) {
    if (how === this.winding) return;
    if (how === 'on') { if (this.winding && this.winding !== 'loose') this.wound = 0; this.waited = this.slack = 0; if (atOnce) this.wound = 1; }
    else if (how === 'done') { if (!this.winding) return; if (atOnce) this.wound = 1; }
    else if (how === 'loose') { this.slack = 0; if (atOnce) this.wound = 0.55; }
    else { if (this.winding !== 'on' && this.winding !== 'loose') return; if (atOnce) { this.wound = 0; how = null; } }
    this.winding = how;
  }
  /** Says whether there is something new to draw. */
  turn(dt) {
    if (!this.winding) return false;
    if (this.winding === 'loose') { if (Math.abs(this.wound - 0.55) < 0.004) return false; this.wound += (0.55 - this.wound) * min(1, dt * 3.2); return true; }
    if (this.winding !== 'off' && this.wound >= 1) return false;
    if (this.winding === 'on') { this.waited += dt; this.wound = max(this.wound, 1 - pow(1 - min(1, this.waited / 5), 1.5)); this.stir(); this.whirl += 4.2 * cos(this.waited * 4.8 + this.phase) * min(1, (5 - this.waited) * 2) * dt; }
    else if (this.winding === 'done') this.wound = min(1, this.wound + dt / 0.45);
    else { this.slack += dt / 0.7; if (this.slack >= 1) { this.winding = null; this.wound = this.slack = 0; } }
    return true;
  }
  shiver(amount) { for (let i = 2; i < last; i++) this.old[i][0] -= amount * sin(i * 2.4 + this.phase) / 240; this.push(amount * 0.30); }
  /** Bitten through. What is below goes down, what is above has lost its weight and springs back. */
  snap(at) {
    if (this.cut !== null) return;
    const k = max(1, min(N - 2, at)), end = this.end, { q, old } = this;
    this.stir(); this.cut = k; this.since = 0; this.fall = end; this.drop = [(q[last][0] - old[last][0]) * 240, (q[last][1] - old[last][1]) * 240];
    this.spin += this.drop[0] * 0.004 + (this.phase > 5 ? 0.9 : -0.9);
    for (let j = 0; j < N; j++) old[j] = [...q[j]];
    if (!this.held) for (let j = 1; j <= k; j++) old[j] = [q[j][0] + sin(j * 1.7 + this.phase) * 0.5, q[j][1] + 1.9 * j / k];
  }
  step(dt) {
    if (this.delay > 0) { this.delay -= dt; return; }
    if (this.pluck >= 0) { this.pluck += dt; if (this.pluck > 0.5) this.pluck = -1; }
    if (this.pluck >= 0 || abs(this.pop.x) > 0.002 || abs(this.pop.v) > 0.02) this.stir(); else this.pop = new Spring(0);
    if (this.held || abs(this.place - this.x.x) > 0.05 || abs(this.reach - this.length.x) > 0.05 || abs(this.wide - this.size.x) > 0.05 || this.cut !== null) this.stir();
    if (this.resting) return;
    const { q, old, held } = this, whole = this.cut === null;
    if (this.base !== this.place) { const d = this.base - this.place; this.base = this.place; for (let i = 0; i < N; i++) { q[i][0] += d; old[i][0] += d; } }
    const before = this.x.x;
    this.x.go(this.place, 7.5, 0.95, dt); this.size.go(this.wide, 9, 0.9, dt); this.pop.go(0, 17, 0.42, dt);
    if (whole) {
      const move = (this.x.x - before) * 0.93;
      for (let i = 1; i < N; i++) { q[i][0] += move; old[i][0] += move; }
      this.calm = max(0, min(1, abs(this.x.v) / 90) + this.calm * 0.2) > 0.3 ? 1 : max(0, this.calm - dt * 0.8);
      this.length.go(this.reach, 8.5, 0.84, dt);
    }
    const seg = max(0.5, this.length.x) / last, was = this.center;
    for (let left = dt; left > 0;) {
      const h = min(left, 1 / 240); left -= h;
      const air = pow(this.steady ? 0.004 : lerp(0.20, 0.02, max(this.calm, 0.75 * max(0, 1 - this.lively * 2.5))), h), light = pow(whole || held ? 0.12 : 0.02, h);
      const free = whole ? last : this.cut, weight = gravity * h * h * (whole || held ? 1 : 0.05);
      const goal = whole ? seg : held ? seg * (1 - 0.05 * exp(-this.since * 5) * sin(this.since * 17) - 0.03 * min(1, this.since * 3)) : seg * max(0.5, 1 - this.loose * 1.9);
      for (let i = 1; i <= free; i++) { const a = i === last ? air : light, p = q[i], o = old[i], vx = (p[0] - o[0]) * a, vy = (p[1] - o[1]) * a; o[0] = p[0]; o[1] = p[1]; p[0] += vx; p[1] += vy + weight; }
      q[0][0] = this.x.x - this.place; q[0][1] = 0;
      for (let n = 0; n < 8; n++) for (let i = 0; i < free; i++) {
        const a = q[i], b = q[i + 1], dx = b[0] - a[0], dy = b[1] - a[1], l = hypot(dx, dy);
        if (l <= goal || l <= 1e-4) continue;
        const u = i === 0 ? 0 : 1, w = i + 1 === last ? 0.03 : 1, k = (l - goal) / l / (u + w);
        a[0] += dx * k * u; a[1] += dy * k * u; b[0] -= dx * k * w; b[1] -= dy * k * w;
      }
      if (whole || held) for (let i = 1; i <= free; i++) {
        const dx = q[i][0] - q[0][0], dy = q[i][1], l = hypot(dx, dy), most = seg * i;
        if (l > most) { q[i][0] = q[0][0] + dx * most / l; q[i][1] = dy * most / l; }
      }
      if (whole) {
        const ux = q[last][0] - q[last - 2][0], uy = q[last][1] - q[last - 2][1];
        this.spin += ((atan2(-ux, max(0.001, uy)) - this.angle) * 190 - this.spin * 17) * h; this.angle += this.spin * h;
      } else {
        this.drop[1] += gravity * 0.9 * h; this.fall = [this.fall[0] + this.drop[0] * h, this.fall[1] + this.drop[1] * h]; this.angle += this.spin * h;
      }
      this.whirl += (-this.twist * 20 - this.whirl * (this.steady ? 7 : 3)) * h; this.twist += this.whirl * h;
      if (abs(this.twist) > 0.9) { this.twist = 0.9 * Math.sign(this.twist); this.whirl *= -0.3; }
    }
    if (!whole) { this.since += dt; this.loose = held ? 0 : this.loose + dt; }
    const c = this.center, seen = hypot(c[0] - was[0], c[1] - was[1]) / max(dt, 0.001);
    this.brisk = max(seen * 0.02, abs(this.whirl) * 0.5, abs(this.length.v) * 0.02, abs(this.x.v) * 0.03, whole ? 0 : 1);
    this.lively = max(this.brisk, this.lively * exp(-dt * 1.4));
    if (!whole || hypot(c[0] - this.rest[0], c[1] - this.rest[1]) > 0.15 || abs(this.twist - this.faced) > 0.012) { this.quiet = 0; this.rest = c; this.faced = this.twist; } else this.quiet += dt;
    if (this.quiet > 0.7) { this.resting = true; this.brisk = 0; }
  }
  /** A point on the thread, counted down from the beam. */
  at(depth) {
    const f = max(0, min(last, depth / max(0.5, this.length.x) * last)), i = min(N - 2, Math.floor(f)), a = this.point(i), b = this.point(i + 1), t = f - i;
    return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t];
  }
  index(depth) { return max(2, min(N - 2, Math.round(depth / max(0.5, this.length.x) * last))); }
}

// MARK: Turning in space, as x, y, z, w

const spin = (a, v) => { const s = sin(a / 2); return [v[0] * s, v[1] * s, v[2] * s, cos(a / 2)]; };
const after = (a, b) => [a[3] * b[0] + a[0] * b[3] + a[1] * b[2] - a[2] * b[1], a[3] * b[1] - a[0] * b[2] + a[1] * b[3] + a[2] * b[0], a[3] * b[2] + a[0] * b[1] - a[1] * b[0] + a[2] * b[3], a[3] * b[3] - a[0] * b[0] - a[1] * b[1] - a[2] * b[2]];
const act = (q, v) => { const t = mul(cross(q, v), 2); return add(add(v, mul(t, q[3])), cross(q, t)); };
function slerp(a, b, t) {
  let d = a[0] * b[0] + a[1] * b[1] + a[2] * b[2] + a[3] * b[3], s = 1;
  if (d < 0) { d = -d; s = -1; }
  let u = 1 - t, w = t;
  if (d < 0.9995) { const o = Math.acos(d), k = sin(o); u = sin((1 - t) * o) / k; w = sin(t * o) / k; }
  const q = [0, 1, 2, 3].map(i => a[i] * u + b[i] * w * s), l = hypot(...q);
  return q.map(x => x / l);
}
/** The turn that brings forward to `z` and up to about `up`. */
function facing(z, up) {
  const x = norm(cross(up, z)), y = cross(z, x), t = x[0] + y[1] + z[2];
  if (t > 0) { const s = Math.sqrt(t + 1) * 2; return [(y[2] - z[1]) / s, (z[0] - x[2]) / s, (x[1] - y[0]) / s, s / 4]; }
  if (x[0] > y[1] && x[0] > z[2]) { const s = Math.sqrt(1 + x[0] - y[1] - z[2]) * 2; return [s / 4, (y[0] + x[1]) / s, (z[0] + x[2]) / s, (y[2] - z[1]) / s]; }
  if (y[1] > z[2]) { const s = Math.sqrt(1 + y[1] - x[0] - z[2]) * 2; return [(y[0] + x[1]) / s, s / 4, (z[1] + y[2]) / s, (z[0] - x[2]) / s]; }
  const s = Math.sqrt(1 + z[2] - x[0] - y[1]) * 2; return [(z[0] + x[2]) / s, (z[1] + y[2]) / s, s / 4, (x[1] - y[0]) / s];
}
const frameOf = q => basis(act(q, [1, 0, 0]), act(q, [0, 1, 0]), act(q, [0, 0, 1]));
const upright = [0, 0, 0, 1], ease3 = t => { const u = sat(t); return u * u * (3 - 2 * u); }, clip = (x, a, b) => max(a, min(b, x));
const legs = f => [0, 1].map(i => [0, 1, 2, 3].map(j => f(i, j)));
const idle = ['still', 'land', 'sleep'], aloft = ['fly', 'cling', 'bite', 'watch', 'descend', 'out'];

/** The spider. Its body is a set of springs, and its feet stand where they were put until they have to step. A jump is a throw. */
export class Resident {
  constructor(world, home, growth, big = 1) {
    Object.assign(this, { world, home, big, state: 'still', time: 0, clock: 0, eager: true, night: false, pointer: null, lastSeen: 0, target: null, next: [], outward: true, permitted: false, called: false });
    Object.assign(this, { body: upright, turn: new Spring(0.2), swivel: new Spring(-0.1), tilt: new Spring(0.05), lift: new Spring(0.08), height: new Spring(0.06), tail: new Spring(0), lid: new Spring(0), gx: new Spring(0), gy: new Spring(0), wag: [new Spring(0), new Spring(0)], nibble: new Spring(0) });
    Object.assign(this, { nextBlink: 2.4, blink: -1, nextGlance: 3, glance: [0, 0], glanceUntil: 0, nextWag: 1.2, wagUntil: 0, nextTilt: 5, lean: 0, nextShuffle: 9, face: 0.2, wave: null, coming: 0, safetyFade: 0, noticed: null, noticedUntil: 0 });
    this.stepping = legs(() => 1); this.from = legs(() => [0, 0, 0]); this.foot = legs(() => [0, 0, 0]);
    this.growth = growth; this.fit(); this.center = this.rest;
    this.plant(); this.pose = pose(growth);
  }
  fit() { this.size = this.growth.pick(64, 68, 68, 69) * this.big; this.scale = this.size; }
  grow(g) { this.growth = g; if (this.grounded) { this.fit(); this.center = this.rest; this.plant(); } else this.size = g.pick(64, 68, 68, 69) * this.big; }
  move(home, big) { this.home = home; this.big = big; this.target = null; this.next = []; this.state = 'still'; this.body = upright; this.fit(); this.center = this.rest; this.plant(); }
  get rest() { return [this.home[0], this.home[1] - 0.75 * this.size, 60]; }
  get grounded() { return !aloft.includes(this.state); }
  get busy() { return this.state !== 'still' && this.state !== 'sleep'; }
  get restless() { return this.busy || this.clock < this.wagUntil || this.clock < this.glanceUntil || this.blink >= 0 || !!this.wave || !!this.pointer; }
  get away() { return min(1, len(sub(this.center, this.rest)) / 70); }
  get altitude() { return max(0, this.rest[1] - this.center[1]); }
  set(s) { this.state = s; this.time = 0; }
  /** Somebody plucked a thread. It looks up, bobs and waves its palps. */
  feel(p) {
    this.lastSeen = this.clock; this.noticed = p; this.noticedUntil = this.clock + 1.3;
    if (this.state === 'sleep') this.set('still');
    if (!idle.includes(this.state)) return;
    this.wagUntil = this.clock + 0.6; this.height.v += 1.25; this.tail.v += 0.9; this.tilt.v += Math.random() < 0.5 ? 0.9 : -0.9;
  }

  // MARK: Errands
  fetch(c) { if (this.target === c) this.called = false; if (this.target === c || this.next.includes(c)) return; this.next.push(c); if (idle.includes(this.state)) this.begin(); }
  /** Whether it is on its way to this one, or about to set out. */
  minds(c) { return this.target === c || (this.next[0] === c && (!this.target || this.state === 'watch')); }
  allow() { this.permitted = true; }
  callOff(c) { this.next = this.next.filter(o => o !== c); if (this.target === c) this.called = true; }
  begin() {
    this.called = this.permitted = false;
    this.target = null;
    while (this.next.length && !this.target) { const c = this.next.shift(); if (c.cut === null) this.target = c; }
    if (this.target) this.set('look');
  }
  /** After a restart a new one comes down from the beam. */
  arrive() { this.set('descend'); this.fit(); this.center = [this.home[0], -60, 60]; this.height = new Spring(0); this.target = null; this.next = []; this.plant(); }
  leave() { this.set('out'); this.center = [this.home[0], -900, 60]; }

  // MARK: The feet
  plant() { const t = yaw(this.turn.x); this.planted = legs((i, j) => turnBy(t, paw(i, j, this.growth))); this.stepping = legs(() => 1); }
  walk(dt) {
    const t = yaw(this.turn.x), want = legs((i, j) => turnBy(t, paw(i, j, this.growth))), { stepping, planted, from } = this;
    for (let i = 0; i < 2; i++) for (let j = 0; j < 4; j++) {
      if (stepping[i][j] < 1) {
        const u = stepping[i][j] = min(1, stepping[i][j] + dt / 0.13), k = u * u * (3 - 2 * u);
        planted[i][j] = [0, 1, 2].map(n => lerp(from[i][j][n], want[i][j][n], k)); planted[i][j][1] = want[i][j][1] + 0.20 * sin(PI * u);
      } else if (len(sub(want[i][j], planted[i][j])) > 0.16) {
        let wait = false;
        for (let n = 0; n < 8; n++) if (((n >> 1) + (n % 2)) % 2 !== (i + j) % 2 && stepping[n % 2][n >> 1] < 0.7) wait = true;
        if (!wait) { stepping[i][j] = 0; from[i][j] = planted[i][j]; }
      }
    }
    const back = yaw(-this.turn.x);
    this.foot = legs((i, j) => sub(turnBy(back, planted[i][j]), paw(i, j, this.growth)));
  }

  // MARK: One moment
  step(dt) {
    this.clock += dt; this.time += dt;
    const g = this.growth, { clock, time, scale } = this, tall = g.pick(0.075, 0.08, 0.06, -0.011), asleep = this.state === 'sleep';
    const want = { turn: this.face, swivel: -0.10, tilt: this.lean, lift: 0.08 + 0.03 * g.age, height: tall, tail: 0, lid: 0 };
    let speed = 11, stiff = 13;
    const breath = this.eager ? sin(clock * (asleep ? 1.15 : 1.9)) * (asleep ? 0.022 : 0.011) : 0, head = [this.center[0], this.center[1] - 0.25 * scale];
    const look = (p, body) => {
      const dx = p[0] - head[0], dy = p[1] - head[1], side = atan2(dx, max(150, 280 - abs(dx) * 0.3)), up = atan2(-dy, max(170, abs(dx)));
      if (body && abs(side - this.face) > 0.50) this.face = clip(side * 0.62, -0.50, 0.62);
      want.turn = body ? this.face : want.turn; want.swivel = clip((side - this.turn.x) * 0.8, -0.46, 0.46); want.lift = clip(up * 0.55, -0.22, 0.42);
    };
    const c = this.target;
    switch (this.state) {
      case 'still': {
        const p = this.pointer ?? (clock < this.noticedUntil ? this.noticed : null);
        if (p) { look(p, true); this.lastSeen = clock; } else if (this.eager) this.dawdle(want);
        if (this.eager && !this.pointer && clock - this.lastSeen > (this.night ? 38 : 150)) this.set('sleep');
        if (this.next.length) this.begin();
        break;
      }
      case 'sleep':
        Object.assign(want, { lid: 1, height: -0.13, lift: -0.06, tilt: 0.13, swivel: 0.12 }); speed = 2.2; stiff = 2.4;
        if (this.pointer || this.next.length) { this.lastSeen = clock; this.set('still'); }
        break;
      case 'look': {
        if (!c) { this.set('still'); break; }
        speed = 13;
        const p = c.center; this.face = clip(atan2(p[0] - head[0], 260) * 1.05, -1.15, 0.9); look(p, false); want.turn = this.face;
        if (time > 0.22) this.set('crouch');
        break;
      }
      case 'crouch': {
        if (!c) { this.set('still'); break; }
        look(c.center, false); want.turn = this.face;
        const u = sat(time / 0.18);
        want.height = -0.23 * u; want.tail = -0.10 + 0.16 * sin(time * 30) * sat(time / 0.1) * sat((0.32 - time) / 0.1); want.lift += 0.12; stiff = 20;
        if (c.cut !== null) { this.target = null; this.set('still'); break; }
        if (time > 0.36) this.leap(c);
        break;
      }
      case 'fly': {
        const t = min(1, time / this.flight), { a } = this;
        if (c && this.outward) { const h = this.hold(c), k = min(1, dt * 14); this.b = this.b.map((x, i) => x + (h[i] - x) * k); }
        const { b } = this;
        this.center = a.map((x, i) => x + (b[i] - x) * t); this.center[1] -= this.apex * 4 * t * (1 - t);
        this.scale = lerp(this.fromScale, this.toScale, t);
        const vy = -((b[1] - a[1]) - this.apex * 4 * (1 - 2 * t)), aim = facing(norm([(b[0] - a[0]) * 0.9, vy, 210]), [0, 1, 0]);
        this.body = slerp(slerp(this.fromBody, aim, ease3(t / 0.30)), this.toBody, ease3((t - 0.45) / 0.50));
        this.stretch(sat(t / 0.18) * sat((1 - t) / 0.10), sat((t - 0.55) / 0.35), dt);
        want.swivel = 0; want.lift = this.outward ? 0.12 : -0.05; stiff = 18; want.height = 0.08;
        if (t >= 1) this.outward ? this.grab() : this.touchdown();
        break;
      }
      case 'cling': case 'bite': case 'watch': {
        if (!c) { this.goHome(); break; }
        this.follow(c, dt); stiff = 12; speed = 12; want.height = 0.02;
        const r = this.side(c);
        if (this.state === 'cling') {
          this.nibble.go(0, 9, 0.7, dt);
          want.swivel = time < 0.45 ? 0.30 * r : -0.12 * r; want.lift = 0.06; want.tilt = 0.08 * r;
          if (c.cut !== null) { c.held = false; this.set('watch'); } else if (this.called) { this.called = false; this.goHome(); } else if (time > 0.32 && this.permitted) this.set('bite');
        } else if (this.state === 'bite') {
          this.nibble.go(1, 13, 0.7, dt);
          want.swivel = -0.62 * r; want.lift = -0.05 + 0.10 * sin(time * 36); want.tilt = 0.16 * r;
          this.wag[0].v += sin(time * 46) * 26 * dt; this.wag[1].v += cos(time * 41) * 26 * dt;
          if (time > 0.44) { this.permitted = false; c.snap(this.gripIndex + 1); this.height.v = -1.5; this.bitten?.(c); this.set('watch'); }
        } else {
          this.nibble.go(-0.1, 10, 0.6, dt); want.lift = -0.34; want.tilt = -0.10 * r; want.swivel = -0.22 * r;
          if (time > 0.70) this.goHome();
        }
        break;
      }
      case 'land':
        want.turn = this.face; stiff = 15;
        if (time > 0.12 && this.next.length) this.begin(); else if (time > 0.55) { this.set('still'); this.wagUntil = clock + 0.8; this.nextGlance = clock + 1.5; }
        break;
      case 'out': this.coming = 0; break;
      case 'descend': {
        this.center = [this.home[0] + 5 * sin(time * 2.6) * sat((2.3 - time) / 1.2), lerp(-50, this.rest[1], ease3(sat((time - 0.25) / 2.1))), 60];
        this.body = after(spin(0.10 * sin(time * 2.2) * sat((2.3 - time) / 0.8), [0, 0, 1]), spin(0.5 * sin(time * 1.1) * sat((2.2 - time) / 1), [0, 1, 0]));
        this.dangle(sat((2.28 - time) / 0.3), dt);
        want.lift = time < 1.4 ? 0.22 : -0.12; want.swivel = 0.2 * sin(time * 1.7); this.coming = 1;
        if (time > 2.36) this.touchdown();
      }
    }
    if (this.state !== 'descend' && this.coming > 0) this.coming = max(0, this.coming - dt * 1.4);
    this.turn.go(want.turn, speed * 0.8, 0.9, dt); this.swivel.go(want.swivel, speed, 0.72, dt); this.lift.go(want.lift, speed, 0.75, dt); this.tilt.go(want.tilt, speed * 0.8, 0.6, dt);
    this.height.go(want.height, stiff, 0.52, dt); this.tail.go(want.tail, 16, 0.45, dt);
    if (this.grounded) this.walk(dt);
    this.blinks(want.lid, dt);
    if (clock < this.wagUntil) { this.wag[0].v += sin(clock * 31) * 15 * dt; this.wag[1].v += sin(clock * 31 + 2.4) * 15 * dt; }
    for (const w of this.wag) w.go(0, 24, 0.35, dt);
    this.gx.go(clip(want.swivel * 0.32, -0.2, 0.2), 16, 0.8, dt); this.gy.go(clip(-want.lift * 0.2, -0.12, 0.14), 16, 0.8, dt);
    if (this.state !== 'fly' && this.state !== 'descend') this.safetyFade = max(0, this.safetyFade - dt * (this.outward ? 0 : 1.8));
    const p = pose(g);
    Object.assign(p, { body: frameOf(this.body), turn: this.turn.x, swivel: this.swivel.x, tilt: this.tilt.x, lift: this.lift.x, height: this.height.x + breath, tail: this.tail.x + breath * 2.4, palps: this.wag.map(w => w.x), lid: sat(this.lid.x), gaze: [this.gx.x, this.gy.x], feet: this.foot.map(s => s.map(f => [...f])) });
    if (this.wave) {
      // One front paw up, a small wave.
      const t = Math.max(0, clock - this.wave.start) / 1.25, i = this.wave.leg;
      if (t >= 1) this.wave = null; else { const u = sat(t / 0.22) * sat((1 - t) / 0.2), f = p.feet[i][0]; f[0] += (i === 1 ? 1 : -1) * (0.10 + 0.13 * sin(t * 22)) * u; f[1] += 0.78 * u; f[2] += 0.12 * u; }
    }
    this.pose = p;
  }
  dawdle(want) {
    const { clock } = this, dice = Math.random;
    if (clock > this.nextGlance) { this.glance = [dice() * 1.1 - 0.68, dice() * 0.42 - 0.12]; this.glanceUntil = clock + 0.8 + dice() * 2.2; this.nextGlance = this.glanceUntil + 1.2 + dice() * 4; if (dice() < 0.4) this.wagUntil = clock + 0.5; }
    if (clock < this.glanceUntil) [want.swivel, want.lift] = this.glance;
    if (clock > this.nextWag) { this.wagUntil = clock + 0.4 + dice() * 0.7; this.nextWag = clock + 2.5 + dice() * 5; }
    if (clock > this.nextTilt) { this.lean = dice() < 0.45 ? 0 : (dice() - 0.5) * 0.34; this.nextTilt = clock + 1.6 + dice() * 4; }
    if (clock > this.nextShuffle) { this.nextShuffle = clock + 8 + dice() * 9; if (dice() < 0.38) this.wave = { leg: dice() < 0.5 ? 0 : 1, start: clock }; else this.face = 0.22 + (dice() - 0.62) * 0.8; }
  }
  blinks(want, dt) {
    if (want > 0) { this.lid.go(want, 4, 1, dt); return; }
    if (this.blink < 0 && this.clock > this.nextBlink && this.eager) { this.blink = 0; this.nextBlink = this.clock + (Math.random() < 0.2 ? 0.34 : 2.4 + Math.random() * 4.2); }
    if (this.blink < 0) { this.lid.go(0, 14, 1, dt); return; }
    const t = this.blink += dt;
    this.lid.x = t < 0.075 ? ease3(t / 0.075) : 1 - ease3((t - 0.095) / 0.13); this.lid.v = 0;
    if (t > 0.23) { this.blink = -1; this.lid.x = 0; }
  }

  // MARK: In the air. It hangs beside the thread like somebody on a pole.
  side(c) { return c.x.x < this.home[0] - 40 ? 1 : -1; }
  seat(c) { const r = this.side(c); return facing(norm([-0.50 * r, 0.20, 0.84]), norm([0.16 * r, 1, 0])); }
  get clingScale() { return this.size * 0.60; }
  hold(c) { const p = c.at(this.grip), k = this.clingScale; return [p[0] + this.side(c) * (1.30 - 0.22 * this.nibble.x) * k, p[1] + 0.10 * k, 8 + 0.30 * k]; }
  leap(c) {
    this.grip = max(10, c.length.x - 10 - 0.62 * this.clingScale); this.gripIndex = c.index(this.grip + 6);
    this.outward = true; this.toBody = this.seat(c); this.fly(this.hold(c), this.clingScale, 1700, 0.40, d => 26 + d * 0.10);
    this.fromBody = this.body = after(spin(this.turn.x, [0, 1, 0]), this.body); this.turn = new Spring(0); this.face = 0; this.safetyFade = 1;
  }
  fly(to, scale, pace, least, apex) {
    this.a = this.center; this.b = to; this.fromBody = this.body; this.fromScale = this.scale; this.toScale = scale;
    const d = hypot(to[0] - this.a[0], to[1] - this.a[1]); this.flight = least + d / pace; this.apex = apex(d); this.set('fly');
  }
  grab() {
    this.set('cling');
    const c = this.target; if (!c) return;
    c.push(clip((this.b[0] - this.a[0]) / this.flight * 0.15, -105, 105)); this.height.v = -1.6; c.held = true; this.landed?.(0.5);
  }
  follow(c, dt) {
    if (this.time < dt * 1.5 && this.state === 'cling') this.center = this.b;
    const goal = this.hold(c), k = min(1, dt * 30); this.center = this.center.map((x, i) => x + (goal[i] - x) * k);
    const p = c.at(this.grip + 14), q = c.at(max(0, this.grip - 14));
    this.body = after(spin(atan2(p[0] - q[0], max(1, p[1] - q[1])), [0, 0, 1]), this.seat(c)); this.scale = this.clingScale;
    // Four feet on the silk, the others loose.
    const f = frameOf(this.body), s = this.scale, near = this.side(c) > 0 ? 0 : 1, up = turnBy(f, [0, 0.75, 0]), o = [this.center[0] - up[0] * s, this.center[1] + up[1] * s, this.center[2] - up[2] * s], along = [0.62, 0.20, -0.26, -0.66];
    this.foot = legs((i, j) => {
      const side = i === 1 ? 1 : -1; let goal;
      if (i === near) { const p = c.at(clip(this.grip - along[j] * s, 0, c.length.x)); goal = sub(inside(f, [(p[0] - o[0]) / s, -(p[1] - o[1]) / s, (10 - o[2]) / s]), paw(i, j, this.growth)); } else {
        goal = [-side * 0.20 + 0.05 * sin(this.clock * 4 + j), -0.20 - 0.05 * j + 0.05 * sin(this.clock * 5.2 + j * 1.4), 0.10];
        if (this.state === 'bite' && j === 0) goal = add(goal, [-side * 0.35, 0.42 + 0.05 * sin(this.time * 30), 0.25]);
      }
      return this.foot[i][j].map((x, n) => x + (goal[n] - x) * 0.4);
    });
  }
  stretch(u, late, dt) {
    const k = min(1, dt * 16);
    this.foot = legs((i, j) => {
      const s = i === 1 ? 1 : -1; let goal = j < 2 ? [-s * 0.42, 0.55 - 0.18 * j, 0.62] : [-s * 0.34, 0.12, -0.62 - 0.18 * (j - 2)];
      if (j < 2) { goal[0] += s * 0.30 * late; goal[2] += 0.12 * late; }
      if (!this.outward && late > 0) goal = add(mul(goal, 1 - late), mul([s * 0.10, -0.16, 0.10], late));
      return this.foot[i][j].map((x, n) => x + (goal[n] * u - x) * k);
    });
  }
  dangle(u, dt) {
    const k = min(1, dt * 10);
    this.foot = legs((i, j) => { const s = i === 1 ? 1 : -1, goal = mul([-s * 0.24, -0.26 + 0.07 * sin(this.clock * 5 + j * 1.7 + s), 0.02 * j], u); return this.foot[i][j].map((x, n) => x + (goal[n] - x) * k); });
  }
  goHome() {
    const c = this.target; if (c) c.held = false; this.target = null; this.nibble = new Spring(0);
    if (c && c.cut === null) c.push(60);
    this.outward = false; this.toBody = upright; this.fly(this.rest, this.size, 1500, 0.42, d => 20 + max(0, 60 - d * 0.1));
  }
  touchdown() {
    this.set('land'); this.body = upright; this.scale = this.size; this.center = this.rest; this.turn = new Spring(0); this.face = 0.22;
    this.plant(); this.height.v = -4.6; this.tail.v = 2.4; this.tilt.v = (Math.random() - 0.5) * 1.5; this.lastSeen = this.clock; this.landed?.(1);
  }

  // MARK: For drawing
  present() { const c = turnBy(this.pose.body, [0, 0.75, 0]), k = this.scale; return { solids: solids(this.pose, this.growth), origin: [this.center[0] - c[0] * k, this.center[1] + c[1] * k, this.center[2] - c[2] * k], scale: k, lid: this.pose.lid, gaze: this.pose.gaze }; }
  /** The end of the body the silk comes from. */
  get spinneret() { const q = sub(turnBy(this.pose.body, turnBy(yaw(this.pose.turn), [0, 0.62, -1.7])), turnBy(this.pose.body, [0, 0.75, 0])); return [this.center[0] + q[0] * this.scale, this.center[1] - q[1] * this.scale]; }
  get anchor() { return [this.home[0] - 26, this.home[1] - 8]; }
}
