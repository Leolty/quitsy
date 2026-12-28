// The spider's body, colours and fur: the same sums as Sources/Anatomy.swift,
// Markings.swift and Fur.swift. Nothing here draws, so a worker can use it.
export const sat = x => Math.min(1, Math.max(0, x)), sq = x => x * x;
export const smooth = (a, b, x) => { const t = sat((x - a) / (b - a)); return t * t * (3 - 2 * t); };
export const lerp = (a, b, t) => a + (b - a) * t;
export const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]], sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
export const mul = (a, s) => [a[0] * s, a[1] * s, a[2] * s], each = (a, b) => [a[0] * b[0], a[1] * b[1], a[2] * b[2]];
export const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
export const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
export const len = a => Math.hypot(a[0], a[1], a[2]), norm = a => { const l = len(a); return [a[0] / l, a[1] / l, a[2] / l]; };
export const mix = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
export const hex = c => [(c >> 16) / 255, ((c >> 8) & 255) / 255, (c & 255) / 255];

// A frame. Three columns: right, up and forward.
export const basis = (x = [1, 0, 0], y = [0, 1, 0], z = [0, 0, 1]) => ({ x, y, z });
export const turnBy = (b, p) => [b.x[0] * p[0] + b.y[0] * p[1] + b.z[0] * p[2], b.x[1] * p[0] + b.y[1] * p[1] + b.z[1] * p[2], b.x[2] * p[0] + b.y[2] * p[1] + b.z[2] * p[2]];
export const inside = (b, p) => [dot(p, b.x), dot(p, b.y), dot(p, b.z)];
export const both = (a, b) => basis(turnBy(a, b.x), turnBy(a, b.y), turnBy(a, b.z));
export const yaw = a => { const s = Math.sin(a), c = Math.cos(a); return basis([c, 0, -s], [0, 1, 0], [s, 0, c]); };
export const pitch = a => { const s = Math.sin(a), c = Math.cos(a); return basis([1, 0, 0], [0, c, s], [0, -s, c]); };
export const roll = a => { const s = Math.sin(a), c = Math.cos(a); return basis([c, s, 0], [-s, c, 0], [0, 0, 1]); };
const along = d => { const y = norm(d), x = norm(cross(y, Math.abs(y[2]) < 0.98 ? [0, 0, 1] : [0, 1, 0])); return basis(x, y, cross(x, y)); };

export const HEAD = 0, SOCKET = 1, RUMP = 2, PALP = 3, LEG = 4, TOE = 5, EYE = 6, SIDE = 7, COUNT = 36;

/** Everything about the body that changes as it grows: 0 newborn, 1 young, 2 grown, 3 greying, 4 old. */
export class Growth {
  constructor(g) {
    const s = Math.max(0, Math.min(4, g));
    this.stage = s; this.baby = sat(1 - s); this.old = sat(s - 3);
    this.age = s < 2 ? 0 : s < 3 ? 0.57 * (s - 2) : 0.57 + 0.43 * (s - 3);
  }
  static days(d) {
    const table = [[0, 0], [3, 0.1], [14, 0.75], [30, 1.25], [60, 2], [120, 3], [200, 4]];
    for (let i = 1; i < table.length; i++) if (d < table[i][0]) return new Growth(lerp(table[i - 1][1], table[i][1], (d - table[i - 1][0]) / (table[i][0] - table[i - 1][0])));
    return new Growth(4);
  }
  pick(b, y, m, o) { const s = this.stage; return s < 1 ? lerp(b, y, s) : s < 2 ? lerp(y, m, s - 1) : s < 3 ? m : lerp(m, o, s - 3); }
  pick3(b, y, m, o) { return [0, 1, 2].map(i => this.pick(b[i], y[i], m[i], o[i])); }
}

const none = () => [0, 1].map(() => [0, 1, 2, 3].map(() => [0, 0, 0]));
export const pose = g => ({
  body: basis(), turn: 0, swivel: 0, tilt: 0, lift: g.pick(0.153, 0.092, 0.062, 0.096),
  height: g.pick(0.075, 0.08, 0.06, -0.011), lean: 0.092 * g.age, flat: 0.045 * g.age, tail: 0, palps: [0, 0], feet: none(), lid: 0, gaze: [0, 0],
});

export function paw(i, j, g) {
  const s = i === 1 ? 1 : -1, z = 0.695 - 0.434 * j, first = j === 0;
  const px = first ? 1.311 : 1.486 - 0.035 * j, pz = z + (first ? 0.48 : 0.256 - 0.133 * j), bx = first ? 1.02 : 1.157 - 0.057 * j;
  const v = g.pick3([bx, first && i === 1 ? 0.17 : 0.127, z * 0.78 + (first ? 0.534 : 0.165)], [px * 1.037, 0.136, pz], [px, 0.136, pz], [px * 1.025, 0.136, pz]);
  return [v[0] * s, v[1], v[2]];
}

/** The 36 soft shapes of the body, each `{part, center, r, axes, coat, id}`. */
export function solids(p, g) {
  const out = [], put = (part, c, r, a, coat) => out.push({ part, center: turnBy(p.body, c), r, axes: both(p.body, a), coat, id: out.length });
  const root = yaw(p.turn), head = both(both(both(root, yaw(p.swivel)), roll(p.tilt)), pitch(-p.lift));
  const neck = turnBy(root, [0, g.pick(1.048, 1.007, 0.838, 0.79), p.lean]);
  neck[1] += p.height;
  const size = g.pick3([1.153, 1.017, 0.974], [1.20, 0.908, 0.935], [1.291, 0.791, 0.929], [1.337, 0.776, 0.938]);
  size[1] *= 1 - p.flat;
  put(HEAD, neck, size, head, g.pick(0.161, 0.112, 0.084, 0.132));
  const back = both(root, pitch(p.tail)), rump = turnBy(back, [0, g.pick(0.55, 0.794, 0.794, 0.794) - 0.6, g.pick(-0.78, -0.946, -0.946, -0.946)]);
  rump[1] += 0.6 + p.height * 0.55;
  put(RUMP, rump, g.pick3([0.561, 0.49, 0.569], [1.046, 0.726, 1.059], [1.046, 0.726, 1.059], [1.046, 0.726, 1.059]), back, 0.108);
  for (let i = 0; i < 2; i++) {
    const s = i === 1 ? 1 : -1, face = v => add(neck, turnBy(head, [v[0] * s, v[1], v[2]])), aside = v => turnBy(head, v);
    const e = g.pick(0.503, 0.447, 0.403, 0.404);
    const eye = face([e + g.pick(0.021, 0.033, 0.052, 0.052), g.pick(-0.04, 0.018, 0.018, -0.005) + 0.057 * p.flat, g.pick(0.703, 0.718, 0.737, 0.826)]);
    put(SOCKET, sub(eye, mul(aside([s * 0.265, 0.046, 0.965]), 0.149)), [e + 0.087, e + 0.087, e + 0.012], both(head, yaw(s * 0.268)), g.pick(0.037, 0.043, 0.043, 0.043));
    put(EYE, eye, [e, e * (1 - 0.02 * g.old), e], head, 0.105);
    const temple = face([g.pick(1.066, 1.035, 1.101, 1.101), 0.09, g.pick(0.364, 0.41, 0.41, 0.41)]);
    put(SOCKET, sub(temple, aside([s * 0.11, 0, 0.06])), [0.13, 0.13, 0.12], head, 0.05);
    put(SIDE, sub(temple, aside([s * 0.3, 0, 0])), [0.05, 0.05, 0.05], head, 0);
    const wag = p.palps[i];
    const base = face([g.pick(0.315, 0.347, 0.347, 0.347), g.pick(-0.598, -0.537, -0.439, -0.418) + wag * 0.5, g.pick(0.946, 0.985, 0.985, 0.985) + Math.abs(wag) * 0.18]);
    put(PALP, base, g.pick3([0.133, 0.113, 0.199], [0.156, 0.128, 0.224], [0.156, 0.128, 0.224], [0.156, 0.128, 0.224]), both(both(head, roll(-s * 0.37)), pitch(0.23 + wag * 0.9)), g.pick(0.138, 0.159, 0.159, 0.185));
    for (let j = 0; j < 4; j++) {
      const z = 0.695 - 0.434 * j, first = j === 0, grown = (b, y, m, o) => { const v = g.pick3(b, y, m, o); v[0] *= s; return v; };
      const hip = grown([0.721, 0.317, z - 0.24], [0.721, 0.385, z - 0.24], [0.721, 0.385, z - 0.24], [0.721, 0.385, z - 0.24]);
      const kx = 1.13 + 0.05 * j, ky = 0.524 - 0.035 * j;
      let knee = grown([0.891 + 0.034 * j, 0.324, z * 0.81], [kx * 1.003, ky + 0.184, z], [kx, ky, z], [kx, ky - 0.061, z]);
      const step = p.feet[i][j], foot = add(paw(i, j, g), step), fold = Math.max(0, -p.height - 0.05);
      knee = add(knee, mul(step, 0.46));
      hip[1] += p.height * 0.62; knee[1] += p.height * 0.46 + fold * 0.35; knee[0] += s * fold * 0.22;
      const limb = (part, a, b, w, pad, fur) => put(part, turnBy(root, mul(add(a, b), 0.5)), [w, len(sub(b, a)) * 0.5 + pad, w * 0.97], both(root, along(sub(b, a))), fur);
      limb(LEG, hip, knee, g.pick(0.14, 0.17, 0.226, 0.226), 0.101, 0.104);
      limb(LEG, knee, mix(knee, foot, 0.695), g.pick(0.153, 0.146, first ? 0.209 : 0.184, first ? 0.209 : 0.184), 0.127, g.pick(0.091, 0.086, first ? 0.134 : 0.124, 0.161));
      limb(TOE, mix(knee, foot, 0.611), foot, g.pick(0.144, 0.128, 0.163, 0.163), g.pick(0.111, 0.126, 0.126, 0.126), g.pick(0.077, 0.069, 0.069, 0.069));
    }
  }
  return out;
}

// MARK: Coats. Nine natural ones, and Bitsy.

export const BITSY = 9, names = ['Rust', 'Honey', 'Cream', 'Cocoa', 'Silver', 'Ink', 'Snow', 'Oat', 'Straw', 'Bitsy'];
export const paint = [
  [0xa45736, 0x582d26, 0xffe0b1], [0xce8848, 0x653923, 0xffedc4], [0xefd7af, 0x795039, 0xfff6e1], [0x56362d, 0x271920, 0xf7c48e], [0x89929b, 0x444757, 0xf4f1e9],
  [0x262732, 0x151622, 0xffecd0], [0xece6dc, 0x9c958f, 0xffffff], [0xa38a72, 0x4f3c30, 0xf5e8d3], [0xdcae69, 0x94602f, 0xfff4dc], [0x815946, 0x624033, 0xf5d8b3]];
const downOf = coat => coat === BITSY ? 0 : coat === 4 ? 2 : coat % 3, downs = [0xeacc9d, 0xc49671, 0x999699], pale = [0xffedcc, 0xf5dbad, 0xece0d2];
const patch = (u, x, y, rx, ry) => smooth(1.25, 0.67, sq((u[0] - x) / rx) + sq((u[1] - y) / ry));

function newborn(a, u, down) {
  const brown = hex(downs[down]), cream = hex(pale[down]), y = u[1];
  switch (a.part) {
    case HEAD: return mix(mix(brown, cream, 0.43 * smooth(0.68, 0.2, y) * smooth(0, 0.65, u[2])), cream, 0.85 * smooth(-0.22, -0.72, y));
    case SOCKET: return mix(brown, cream, 0.085 + 0.09 * y);
    case RUMP: return mix(brown, cream, smooth(0.15, 0.03, Math.abs(u[2] - 0.37)) * 0.37);
    case PALP: return mix(brown, cream, 0.14 + 0.12 * u[2]);
    case TOE: return mix(brown, cream, 0.34);
    default: return mix(brown, cream, 0.1 + 0.58 * smooth(0.5, 1, Math.abs(y)));
  }
}
function mascot(a, u, g) {
  const brown = hex(0x815946), cream = mix(hex(0xf5d8b3), hex(0xfff9ed), g.old), x = Math.abs(u[0]), y = u[1];
  switch (a.part) {
    case HEAD: {
      let c = mix(brown, hex(0x624033), 0.86 * smooth(0.68, 0.2, y) * smooth(0, 0.65, u[2]));
      const blaze = smooth(0.151, 0.058, Math.abs(x - 0.153 * sq(y + 0.21))) * smooth(0.344, 0.824, y), sides = smooth(0.146, 0.03, Math.abs(x - 0.73)) * smooth(0.22, 0.66, y);
      c = mix(c, cream, sat(blaze * 0.81 + sides * 0.66));
      return mix(c, cream, 0.85 * smooth(-0.22, -0.72, y));
    }
    case SOCKET: return mix(mix(brown, hex(0x28191b), 0.24 + 0.62 * smooth(0.21, 0.65, u[2])), mix(hex(0x827572), cream, smooth(-0.05, 0.72, y)), g.old);
    case RUMP: return mix(brown, cream, smooth(0.15, 0.03, Math.abs(u[2] - 0.37)) * 0.37);
    case PALP: return mix(brown, cream, lerp(0.14 + 0.12 * u[2], 0.84, g.old));
    case TOE: return mix(brown, cream, 0.34);
    default: return mix(brown, cream, 0.1 + 0.58 * smooth(0.5, 1, Math.abs(y)));
  }
}
function natural(a, u, coat) {
  const [ground, deep, milk] = paint[coat].map(hex), x = Math.abs(u[0]), y = u[1], z = u[2], left = a.center[0] < 0, { sin, abs, max } = Math;
  const edge = 0.014 * sin(u[1] * 24 + u[0] * 19) + 0.013 * sin(u[2] * 17 - u[1] * 26), face = smooth(-0.03, 0.45, z);
  switch (a.part) {
    case HEAD: {
      const chin = smooth(-0.25, -0.69, y), v = [x, y, z];
      let c = mix(ground, deep, 0.31 * smooth(0.84, 0.26, y) * face), spot = 0, shade = 0;
      switch (coat) {
        case 0: {
          const width = 0.178 - 0.133 * smooth(0.29, 0.75, y);
          spot = max(smooth(width + 0.04, width - 0.01, x + edge) * smooth(0.055, 0.39, y) * smooth(0.91, 0.81, y), 0.84 * patch(v, 0.852, 0.274, 0.143, 0.089)); break;
        }
        case 1: {
          const side = x - (0.32 + 0.184 * (y - 0.63));
          const stripe = smooth(0.068, 0.009, x + edge - 0.093 * (y - 0.41)) * smooth(0.20, 0.79, y) + smooth(0.112, 0.045, abs(side) + edge) * smooth(0.51, 0.88, y);
          shade = 0.997 * stripe + 0.69 * patch(v, 0.766, 0.52, 0.145, 0.071); spot = 0.82 * smooth(0.35, 0.08, y + 0.33 * x); break;
        }
        case 2:
          shade = smooth(0.203, 0.329, -u[0] - 0.105 * y + edge) * smooth(0.81, 0.635, y + 0.04 * u[0]) * smooth(-0.63, -0.244, y);
          shade = max(shade, patch(u, 0.877, 0.404, 0.136, 0.226)); spot = 0.74 * patch(u, 0.159, 0.39, 0.254, 0.66); break;
        case 3:
          spot = max(patch(v, 0.511, 0.658 + edge, 0.101, 0.112), 0.57 * patch(v, 0.773, -0.106, 0.227, 0.145), smooth(0.311, 0.215, x) * smooth(0.06, -0.25, y)); break;
        case 4: {
          const vee = 0.126 + 0.51 * sq(0.71 - y);
          spot = smooth(vee + 0.03, vee - 0.043, x + edge) * smooth(0.735, 0.448, y);
          shade = smooth(0.168, 0.041, abs(x - 0.58 + 0.404 * y) + edge) * smooth(0.48, 0.86, y) * 0.83; break;
        }
        case 5: {
          const cap = 0.51 + 0.224 * smooth(0.02, 0.41, x) - 0.866 * smooth(0.412, 0.96, x);
          spot = smooth(cap + 0.059, cap - 0.041, y + edge); break;
        }
        case 6: shade = max(0.80 * smooth(0.42, 0.74, y + edge - 0.35 * x), 0.7 * patch(u, -0.80, 0.05, 0.20, 0.24)); break;
        case 7:
          shade = 0.93 * smooth(0.36, 0.24, abs(y - 0.07 - 0.16 * x) + edge) * smooth(0.10, 0.24, x);
          spot = 0.8 * smooth(0.13, 0.05, x + edge) * smooth(0.86, 0.6, y) * smooth(-0.5, -0.2, y); break;
        default: spot = smooth(0.03, -0.05, y - 0.40 + 1.05 * x + edge); shade = 0.45 * smooth(0.6, 0.95, y);
      }
      c = mix(c, deep, sat(shade));
      return mix(c, milk, sat(max(spot * face, chin)));
    }
    case SOCKET: return mix(coat === 5 ? milk : coat === 2 && left ? deep : ground, deep, (coat === 5 ? 0.22 : 0.32) + 0.34 * smooth(0.3, 0.89, z));
    case PALP: return mix(ground, milk, coat === 5 || coat === 4 ? 0.85 : 0.51 + 0.18 * z);
    case TOE: case LEG: {
      let leg = coat === 2 && left && a.center[2] > 0.55 ? deep : ground;
      if (coat === 1) leg = mix(leg, deep, 0.59 * smooth(0.4, 0.53, a.center[1] + turnBy(a.axes, u)[1] * 0.25));
      if (coat === 4) leg = mix(leg, deep, 0.45);
      const sock = coat === 2 ? (left ? 0.10 : 0.8) : coat === 0 ? (left ? 0.96 : 0.07) : coat === 3 ? 0.7 : 1;
      return mix(leg, milk, sock * smooth(0.29, 0.171, a.center[1] + turnBy(a.axes, each(a.r, u))[1] + edge));
    }
    case RUMP: {
      const w = edge * 1.6;
      if (coat === 1 || coat === 7) return mix(ground, deep, 0.72 * smooth(-0.05, 0.45, sin(8.6 * (u[2] - 0.25 * u[0] * u[0]) + 0.6) + w * 4) * smooth(-0.45, 0.1, y));
      if (coat === 0 || coat === 4) return mix(ground, milk, 0.7 * smooth(0.30, 0.20, x + w) * smooth(-0.35, 0.1, y));
      return ground;
    }
    default: return ground;
  }
}
function color(a, u, coat, g) {
  const grown = coat === BITSY ? mascot(a, u, g) : natural(a, u, coat);
  if (g.stage >= 2) return grown;
  const early = mix(hex(0xe8ccae), grown, 0.665);
  return g.stage <= 1 ? mix(newborn(a, u, downOf(coat)), early, smooth(0.05, 1, g.stage)) : mix(early, grown, g.stage - 1);
}
function lid(u, coat, g) {
  const tone = coat === BITSY ? hex(0x97664e) : mix(hex(paint[coat][0]), hex(paint[coat][2]), 0.24);
  return mix(mix(tone, hex(downs[downOf(coat)]), g.baby), hex(0xffefd7), 0.14 + 0.08 * u[1]);
}

// MARK: Fur, one hair at a time

export const rings = 20, sectors = 32, unit = 16000;
export const sphere = [];
for (let j = 0; j <= rings; j++) for (let i = 0; i <= sectors; i++) { const a = Math.PI * j / rings, b = 2 * Math.PI * i / sectors; sphere.push([Math.sin(a) * Math.sin(b), Math.cos(a), Math.sin(a) * Math.cos(b)]); }

/** Grows a whole coat. `hair` holds 24 numbers a strand: root, four points along it, and its colour. The short ones come first. */
export function grow(stage, coat, detail = 1) {
  const g = new Growth(stage), rig = solids(pose(g), g), skin = new Uint8Array(rig.length * sphere.length * 4);
  let n = 0;
  for (const a of rig) for (const u of sphere) { const c = a.part === EYE ? lid(u, coat, g) : color(a, u, coat, g); for (let k = 0; k < 3; k++) skin[n++] = 255 * sat(c[k]); skin[n++] = 255; }
  const hairy = rig.filter(a => a.coat > 0), lists = [[], []];
  for (const a of hairy) strands(a, 0, rig, g, coat, detail, lists[0]);
  for (const a of hairy) for (const layer of [1, 2]) strands(a, layer, rig, g, coat, detail, lists[1]);
  const hair = new Int16Array(lists[0].length + lists[1].length);
  hair.set(lists[0]); hair.set(lists[1], lists[0].length);
  return { hair, skin, under: lists[0].length / 24, over: lists[1].length / 24 };
}

function strands(a, layer, rig, g, coat, detail, out) {
  let seed = (1847 + 431 * a.id + layer * 127) >>> 0;
  const next = () => { seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0; return (seed >>> 8) / 16777216; }, jitter = () => 2 * next() - 1, vector = () => [jitter(), jitter(), jitter()];
  const { sin, cos, sqrt, abs, exp, max, min, pow } = Math, { r, axes } = a, { baby, age } = g;
  const area = 4 * Math.PI * (r[0] * r[1] + r[1] * r[2] + r[0] * r[2]) / 3;
  const head = a.part === HEAD, palp = a.part === PALP, leg = a.part === LEG || a.part === TOE, eye = a.part === EYE;
  const density = layer === 0 ? 2700 : layer === 1 ? 900 : head ? 172 : palp ? 251 : 120, count = max(1, Math.floor(area * density * detail));
  const thick = (layer === 0 ? 0.0049 : layer === 1 ? 0.0031 : 0.0022) * pow(detail, -0.4);
  const near = rig.filter(o => o.id !== a.id && (o.part === HEAD || o.part === RUMP || (o.part === SOCKET && head))), deep = leg || palp ? 0.45 : 0.72;
  const within = (o, p) => { const q = inside(o.axes, sub(p, o.center)); return sq(q[0] / o.r[0]) + sq(q[1] / o.r[1]) + sq(q[2] / o.r[2]) < deep; };
  const put = (v, w) => { for (const x of [v[0], v[1], v[2], w]) out.push(Math.trunc(max(-32000, min(32000, x * unit)))); };
  for (let i = 0; i < count; i++) {
    const h = 2 * (i + 0.5) / count - 1, t = i * 2.3999632 + next() * 0.003, w = sqrt(max(0, 1 - h * h));
    const u = norm(add([cos(t) * w, h, sin(t) * w], mul(vector(), 0.32 / sqrt(count))));
    const n = norm(turnBy(axes, [u[0] / r[0], u[1] / r[1], u[2] / r[2]])), root = add(a.center, turnBy(axes, each(r, u)));
    let comb = [0.24 * u[0], -0.54, -0.95];
    if (head) {
      comb = [u[0] * 1.16 + 1.65 * baby * smooth(0.79, 0.98, u[1]), -0.47 + 0.71 * u[1], -1];
      if (layer > 0) comb[0] += 0.38 * sin(35 * u[0] + 9 * u[1]);
    }
    const grouping = 0.5 + 0.5 * cos(u[0] * 59 + 2.3 * sin(u[2] * 43) + u[1] * 25);
    if (palp) comb = [0.39 * u[0], -0.48 + 0.63 * u[1], 1.21];
    const brow = age > 0 && a.part === SOCKET && r[0] > 0.3 && u[1] > 0;
    if (brow) comb = [a.center[0] > 0 ? 0.78 : -0.78, -0.44, 0.87];
    if (eye) comb = [u[0] * 0.7, -0.52 + 0.84 * u[1], 0.26];
    if (leg) comb = [0.13 * u[0], 1, 0.13 * u[2]];
    let flow = turnBy(axes, comb);
    flow = norm(sub(flow, mul(n, dot(flow, n))));
    let q = (palp ? 1.17 : 1) * a.coat * (layer === 0 ? 0.85 : layer === 1 ? 1.34 : 2.53);
    if (brow) q *= 1 + 1.49 * age * smooth(0, 0.62, u[1]);
    let l = q * (0.95 + 0.36 * jitter() + (layer === 2 ? 0.33 : 0.12) * jitter());
    if (head && u[2] > 0) l *= (1 - 0.48 * smooth(0.86, 0.26, u[1])) * (1 - 0.64 * baby * smooth(0.27, 0.02, abs(u[0])) * smooth(0.7, 0.33, abs(u[1])));
    if (head && layer === 2) { l *= smooth(0.087, 0.79, u[1]) * (0.57 + 0.69 * grouping) * lerp(1, 0.731, baby); if (u[2] > 0.31) l *= 0.88; }
    if (!head && layer === 2) l *= palp ? 0.708 : 0.66;
    if (palp && layer === 1) l *= 1.125;
    if (head && age > 0) l *= 1 + age * exp(-sq((u[0] + 0.121) / 0.21) - sq((u[2] - 0.38) / 0.26)) * (0.8 + 0.91 * grouping);
    if (head && baby > 0) {
      l *= 1 + baby * (layer === 2 ? 0.13 : 0.64) * exp(-sq((u[0] + 0.226) / 0.185) - sq((u[2] - 0.18) / 0.38));
      if (layer === 2) l = min(l, lerp(1, 0.439, baby)); else l *= lerp(1, 0.86 + 0.34 * grouping, baby);
    }
    if (palp) l *= 0.94 + 0.28 * grouping;
    let radius = thick * (1 + 0.34 * jitter());
    const bright = 0.957 + 0.236 * jitter() + 0.164 * jitter(), silver = next(), bent = mul(vector(), layer === 2 ? 0.147 : 0.197);
    const wave = mul([sin(53 * u[2] + 23 * u[1]), cos(61 * u[0] + 11 * u[2]), sin(32 * u[1] - 59 * u[0])], 0.23), rough = add(bent, wave);
    let base = norm(add(add(n, mul(flow, layer === 2 ? 0.08 : palp ? 0.735 : 0.476)), rough));
    if (head && layer === 1 && baby > 0) base = norm(add(base, mul(wave, 1.52 * baby)));
    let tip = norm(add(add(mul(n, 0.41), mul(flow, layer === 2 ? 0.26 : 1.17)), add(mul(bent, 1.46), wave)));
    if (palp) {
      base = norm(add(base, mul(axes.z, 0.44)));
      tip = norm(add(turnBy(axes, [0.52 * u[0], 1.05 * u[1] - 0.591, 0.76]), add(mul(bent, 1.28), wave)));
    }
    // Long brows, whiskers and a swept crown come with the years.
    const dir = a.center[0] > 0 ? 1 : -1, inner = u[0] * dir;
    const arch = brow ? smooth(0.35, 0.77, u[1]) * smooth(0.14, 0.62, u[2]) * smooth(0.83, 0.41, abs(inner)) : 0, whisk = palp ? smooth(-0.38, 0.5, u[2]) * smooth(0.94, 0.26, abs(u[1])) : 0;
    const clump = 0.5 + 0.5 * sin(u[0] * 27 + u[1] * 6 + sin(21 * u[2]) * 2.7);
    if (head && age > 0) {
      const sweep = [Math.tanh(u[0] * 14) * 0.86, -0.92, 0.22];
      base = mix(base, norm(add(base, mul(sweep, 0.66))), age); tip = mix(tip, norm(add(sweep, rough)), age * 0.93);
      l *= 1 + age * (0.49 + 0.67 * clump) * smooth(0.26, 0.78, u[1] + 0.51 * abs(u[0]));
    }
    if (arch > 0) {
      const f = arch * pow(age, 0.96), away = [dir * (0.85 + inner * 0.27), 0.33 - inner * 0.19 + 0.32 * clump, 1.17];
      base = mix(base, norm(add(away, mul(bent, 0.72))), sqrt(f)); tip = mix(tip, norm(add([dir * 0.95, -0.41 - 0.45 * inner, 0.57], add(bent, mul(wave, 0.51)))), sqrt(f));
      l += f * (0.205 + 0.175 * clump + 0.124 * silver + 0.184 * jitter()); radius *= 1 + 0.31 * f;
    }
    if (whisk > 0 && age > 0) {
      const f = whisk * age * (layer === 0 ? 0.22 : 1), away = [dir * 1.15, -0.36 + u[1], 0.63];
      base = mix(base, norm(add(away, add(mul(wave, 0.42), mul(bent, 0.7)))), sqrt(f)); tip = mix(tip, norm(add([dir * 0.98, -0.184 + inner * 0.52 + 0.31 * clump, 0.21], add(mul(wave, 0.51), mul(bent, 0.76)))), sqrt(f));
      l += f * (0.331 + 0.11 * clump + 0.168 * silver);
    }
    if (leg) l *= 1 + 0.28 * age;
    const flick = mul(vector(), layer === 2 ? 0.015 : 0.036);
    if (l < 0.004) continue;
    // Nobody will ever see hair that grows inside the head or the body.
    if (!eye) { const mid = add(root, mul(add(base, tip), 0.35 * l)); if (near.some(o => within(o, mid) && within(o, root))) continue; }
    let tint = eye ? lid(u, coat, g) : color(a, u, coat, g);
    if (age > 0 && !eye) {
      const grey = (head ? 0.15 + 0.37 * smooth(0.65, 0.01, u[1]) : palp ? 0.77 : leg ? 0.18 + 0.71 * smooth(0.62, 0.13, root[1]) : 0.22) + (brow ? 0.66 * sqrt(arch) : 0);
      tint = mix(tint, hex(0xfff9ed), sat(age * grey * (0.68 + silver * 0.82)));
      if (palp) tint = mix(tint, hex(0xfaf6f1), 0.5 * age);
    }
    if (layer === 1) tint = mix(tint, hex(0xffeddd), 0.22 * silver);
    if (layer === 2) tint = mix(tint, hex(0xffefdb), 0.53 + 0.41 * silver);
    if (layer === 2 && head) tint = mix(tint, hex(0xffecd4), 0.26 * baby);
    if (brow) tint = mul(mix(tint, hex(0xfff5e8), arch * age * 0.20), 1 - 0.25 * arch * age * (0.35 + 0.65 * clump));
    tint = mul(tint, bright);
    const ball = brow ? rig[a.id + 1].center : null;
    const at = t => {
      const p = mul(add(mix(base, tip, t * 0.5), mul(flick, sin(t * 6))), l * t);
      if (palp && age > 0) p[1] += age * whisk * l * t * t * (0.59 * t - 0.244);
      if (brow) {
        p[1] += age * t * arch * (0.189 + 0.061 * sin(3.14 * t) - 0.139 * inner + 0.13 * pow(silver, 9) * t);
        const k = (root[0] + p[0] - ball[0]) / 0.425, curve = ball[1] + 0.432 * sqrt(max(0, 1 - k * k)) - 0.012 + 0.078 * (silver - 0.5);
        p[1] += age * 0.69 * max(0, curve - root[1] - p[1]) * smooth(0, 0.64, t) * smooth(1.15, 0.70, abs(k));
      }
      return inside(axes, p);
    };
    put(u, radius * 100); put(at(0.25), (layer === 0 ? 0.42 : layer === 1 ? 0.65 : 0.97) * (0.58 + silver * 0.58)); put(at(0.5), min(1.9, l)); put(at(0.75), layer); put(at(1), silver);
    put(tint, 0); out[out.length - 1] = a.id;
  }
}
