// The project page: the wall, the silk and the spider of the app, alive.
import { Painter, Stage, rack } from './stage.js';
import { Growth, BITSY, names, paint } from './body.js';
import { apps } from './tiles.js';
import { letters as drawn } from './letters.js';

const $ = id => document.getElementById(id), root = document.documentElement;
const make = (tag, props = {}, ...children) => { const e = Object.assign(document.createElement(tag), props); e.append(...children); return e; };
const calm = matchMedia('(prefers-reduced-motion: reduce)').matches, touch = !matchMedia('(hover: hover) and (pointer: fine)').matches;
const wait = ms => new Promise(r => setTimeout(r, ms)), clamp = (x, a, b) => Math.min(b, Math.max(a, x)), opened = performance.now();
const load = src => new Promise((yes, no) => { const i = new Image(); i.onload = () => yes(i); i.onerror = no; i.src = new URL(src, import.meta.url); });
/** One of several, chosen by click or with the arrow keys. */
function choice(box, items, chosen, pick) {
  const all = [...box.querySelectorAll('button')], set = n => all.forEach((b, i) => { b.setAttribute('aria-checked', i === n); b.tabIndex = i === n || (n < 0 && !i) ? 0 : -1; });
  const buttons = all.length ? all : items.map(i => make('button', { type: 'button', role: 'radio', textContent: i })); if (!all.length) { box.append(...buttons); all.push(...buttons); }
  buttons.forEach((b, i) => { b.setAttribute('role', 'radio'); b.onclick = () => { set(i); pick(i); }; b.onkeydown = e => { const d = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 }[e.key]; if (d) { e.preventDefault(); const n = (i + d + buttons.length) % buttons.length; buttons[n].focus(); buttons[n].click(); } }; });
  set(chosen); return set;
}

let hour = +root.dataset.hour, painter;
try { painter = new Painter(touch ? 0.5 : 1); } catch (e) { root.classList.remove('live'); console.warn(e); }
if (painter) start().catch(e => { root.classList.remove('live'); console.error(e); });

async function start() {
  await document.fonts.load('900 80px Nunito').catch(() => {});
  const walls = {}, rooms = {};
  const wallOf = async (h, kind) => { const all = kind === 'wall' ? walls : rooms; return all[h] ??= load(`${kind}-${h}.webp`).then(i => painter.picture(i)); };
  const [wide, room] = await Promise.all([wallOf(hour, 'wall'), wallOf(hour, 'room')]);
  const grown = Growth.days(45);

  // MARK: The stretches of wall across the page
  /** Fits a wall to its section. One point is `k` pixels, and the picture starts at `from`. */
  function fit(section, stage, lay) {
    const w = section.clientWidth, narrow = w <= 760, h = Math.max(narrow ? Math.min(innerHeight, 800) : section.id === 'hero' ? innerHeight : section.clientHeight, 480), words = section.querySelector('.board, .about').offsetHeight;
    let k = Math.min(h / 562.5, w / 330);
    if (narrow && section === bitsy) k = Math.max(k, (words - 27.5 * (section.k ?? 1.2)) / 197); // the words fit between the beam and the spider
    if (!narrow && section === hero) k = Math.min(k, (h - words - 26) / 405); // and here between the wall and the fold
    k = section.k = Math.max(w / 1500, k); if (section === hero) hero.style.minHeight = narrow ? '' : 405 * k + words + 26 + 'px';
    const across = w / k, from = clamp(962 - 0.53 * across, 0, 1500 - across);
    section.style.setProperty('--k', k); section.style.setProperty('--from', from);
    if (section.id === 'hero') document.querySelector('.top').style.setProperty('--k', k);
    lay({ k, across, narrow, from });
  }
  const depth = 482, spanning = (stage, { k, across, from }, top = 0) => {
    Object.assign(stage.world, { across, down: depth }); stage.shot = [from / 1500, 0, across / 1500, depth / 562.5]; stage.k = k; stage.canvas.style.height = depth * k + 'px'; stage.canvas.style.top = top + 'px'; stage.wake();
  };

  // The name. Q and U go, a B comes down, and it says who lives here.
  const world = { across: 900, down: depth, top: 27.5, floor: 375 }, hint = $('hint'), hero = $('hero'), bitsy = $('bitsy');
  const first = (touch ? 'Tap' : 'Click') + ' a letter, and Bitsy bites it down.'; hint.textContent = first;
  const side = touch ? 512 : 896, letters = new Stage(painter, $('letters'), world, { wall: wide, hour, home: [700, 408], growth: grown, coat: BITSY, side, most: 14 });
  letters.calm = calm;
  await Promise.all(Object.entries(drawn).map(async ([l, d]) => {
    const i = await load(`letter-${l.toLowerCase()}.webp`), c = d.art = document.createElement('canvas'), g = c.getContext('2d'); c.width = c.height = side; g.imageSmoothingQuality = 'high'; g.drawImage(i, 0, 0, side, side);
  }));
  // It is somebody's name either way. Nothing is spelt until a letter is clicked, and any click may come at any time.
  let shown = [...'Quitsy'].map((l, i) => ({ l, spot: i, id: i })), ids = 20, touched = false, word = 'Quitsy', spots = [];
  const spell = opening => letters.hang(shown.map(({ l, spot, id }) => ({ id, art: drawn[l].art, ...(l === 'B' ? spots.B : spots[spot]) })), opening);
  const say = text => { hint.classList.add('off'); clearTimeout(say.later); say.later = setTimeout(() => { hint.textContent = text; hint.classList.remove('off'); }, 450); };
  const wanted = () => word === 'Bitsy' ? [['B', 1], ['i', 2], ['t', 3], ['s', 4], ['y', 5]] : [...'Quitsy'].map((l, i) => [l, i]);
  const extra = s => word === 'Bitsy' ? 'Qu'.includes(s.l) : s.l === 'B';
  const put = (l, spot) => { if (wanted().some(w => w[0] === l) && !shown.some(s => s.spot === spot || extra(s))) { shown.push({ l, spot, id: ids++ }); spell(); if (l === 'B') say(`Quitsy is the app, Bitsy is the spider.\n${touch ? 'Tap' : 'Click'} the B to change it back.`); } };
  function bite(...which) { for (const s of which) { s.going = true; letters.pick(s.id); setTimeout(() => { letters.send(s.id); letters.release(s.id, true); }, 260); } }
  letters.dropped = async id => {
    const s = shown.find(s => s.id === id); if (!s) return;
    shown = shown.filter(o => o !== s); await wait('QuB'.includes(s.l) ? 800 : 1200);
    if (shown.some(extra)) return;
    for (const [l, spot] of wanted()) if (!shown.some(o => o.spot === spot)) { put(l, spot); await wait(160); }
  };
  const press = id => {
    const s = shown.find(o => o.id === id); if (!s || s.going) return;
    if (s.l === 'B') { word = 'Quitsy'; say(first); } else if ('Qu'.includes(s.l)) word = 'Bitsy';
    bite(...shown.filter(o => !o.going && (o === s || extra(o))));
  };
  const layLetters = m => {
    // The longest thread first, like on the wall, and no two letters alike.
    const { across, narrow } = m, scale = [1, 0.82, 0.85, 0.865, 0.825, 0.855], lean = [-5, 4, -4, 5, -5, 5], word = [...'Quitsy'], apart = -0.005;
    const total = word.reduce((a, l, i) => a + (drawn[l].wide + (i < 5 ? apart : 0)) * scale[i], 0), big = Math.min(215, (narrow ? across - 34 : across * 0.64) / total), low = narrow ? 262 : 337 - (195 - big) * 0.45, step = narrow ? 13 : 21.5 * Math.max(0.6, big / 195);
    const hung = (l, left, size, base, tilt) => { const d = drawn[l], gap = -0.115 * size; return { left, x: left + d.tie * size, length: base - (d.up + d.above) * size - gap - world.top, size: d.square * size, cut: { gap, tilt: tilt * Math.PI / 180, left: d.tie * size, right: (d.wide - d.tie) * size, tall: (d.tall + d.above) * size } }; };
    let x = narrow ? (across - total * big) / 2 : Math.max(24, across * 0.051);
    spots = word.map((l, i) => { const s = hung(l, x, scale[i] * big, low - step * i, lean[i]); x += (drawn[l].wide + apart) * scale[i] * big; return s; });
    spots.B = hung('B', spots[2].left - (apart * 0.9 + drawn.B.wide) * big, big, low - step * 0.8, -4);
    letters.spider.home = [narrow ? across * 0.66 : Math.min(across - 104, across * 0.835), 408]; letters.spider.big = narrow ? 0.66 : Math.min(1, across / 460); if (letters.spider.grounded) { letters.spider.fit(); letters.spider.center = letters.spider.rest; letters.spider.plant(); }
    spanning(letters, m); spell(letters.cords.length === 0);
  };

  // MARK: The app's window
  const demo = new Stage(painter, $('apps'), { across: 760, down: 560, top: 28, floor: 408 }, { wall: room, hour, home: [610, 443], growth: Growth.days(104), coat: BITSY });
  demo.calm = calm;
  const now = () => (performance.now() - opened) / 1000, page = apps.at(-1), small = innerWidth <= 600, mine = small ? apps.filter(a => !['Sourdough', 'Gym Plan', 'Taxes', 'Learn Piano', 'Calendar'].includes(a.name)) : apps, orders = [['Time open', a => a.open], ['Last used', a => a.idle], ['Memory', a => a.ram], ['CPU', a => a.cpu]];
  const span = [30 * 86400, 14 * 86400, 1000, 5], steps = [[7, 14, 30, 60, 90, 180], [7, 14, 30, 60, 90, 180], [0.25, 0.5, 1, 2, 4, 8], [1, 2, 5, 10, 20]];
  const many = (n, w) => `${n} ${w}${n === 1 ? '' : 's'}`, interval = s => { for (const [n, w] of [[86400, 'day'], [3600, 'hour'], [60, 'minute']]) if (s >= n) return many(Math.floor(s / n), w); return many(Math.max(1, Math.floor(s)), 'second'); };
  const big = (a, o) => o === 0 ? interval(a.open) : o === 1 ? (a.idle < 60 ? 'In use' : interval(a.idle)) : o === 2 ? (a.ram < 1000 ? `${a.ram} MB` : `${(a.ram / 1000).toFixed(1)} GB`) : a.cpu < 0.05 ? '0%' : a.cpu < 10 ? `${a.cpu.toFixed(1)}%` : `${a.cpu}%`;
  const answer = $('answer'), tag = $('tag'), list = $('names'), uptime = $('uptime'), frame = $('window');
  const lock = $('protect'), show = $('show'), activity = $('activity');
  const leaving = new Set(), slow = new Set(), recent = [], knots = new Map(), locks = new Set();
  try { for (const name of JSON.parse(localStorage.getItem('quitsy-demo-locks') || '[]')) locks.add(name); } catch {}
  let quit = $('quit'), order = 0, here = [...mine], selected = null, focus = null, notice = null;
  /** What has just left keeps its words until something is chosen. */
  let gone = null;
  let epoch = 0, retry = false, serial = Math.max(...apps.map(a => a.id));
  for (const a of here.filter(a => locks.has(a.name))) {
    const badge = make('span', {className:'knot'});
    badge.setAttribute('aria-hidden','true'); frame.append(badge); knots.set(a.id,badge);
  }
  const sorted = () => [...here].sort((a, b) => orders[order][1](b) - orders[order][1](a) || b.idle - a.idle);
  function hangApps(opening) {
    const rows = sorted(), score = orders[order][1], most = Math.max(span[order], score(rows[0] ?? page)), shares = rows.map(a => score(a) / most), places = rack(shares, 22, demo.world.across - 44);
    demo.hang(rows.map((a, i) => ({ id: a.id, art: a.tile ??= a.art(128), ...places[i], dust: a.idle >= 14 * 86400 ? Math.min(1, 0.25 + (a.idle / 86400 - 14) / 60) : 0 })), opening);
    const unit = [86400, 86400, 1000, 1][order], top = most / unit, step = steps[order].find(s => top / s < 3.7) ?? steps[order].at(-1), marks = [];
    for (let v = step; v <= top && marks.length < 3; v += step) marks.push({ share: v / top, beside: places, label: order < 2 ? (v % 30 ? many(v / 7, 'week') : many(v / 30, 'month')) : order === 2 ? (v < 1 ? `${v * 1000} MB` : `${v} GB`) : `${v}%` });
    const key = JSON.stringify([order, rows.length, marks.map(m => m.share)]); if (key !== hangApps.key) { hangApps.key = key; demo.mark(marks); }
    list.replaceChildren(...rows.map(a => { const b = make('button', { type: 'button', textContent: `${a.name}, open for ${interval(a.open)}, last used ${interval(a.idle)} ago`, onclick: () => select(a.id) }); b.onfocus = () => demo.wake(); return make('li', {}, b); }));
    demo.chosen = selected?.id ?? null;
    write();
  }
  // Reading the leader never grants permission to quit it. Replacing a
  // control ends any gesture on it, including a key held during a resort.
  function subject() { return selected ?? focus ?? gone ?? sorted()[0]; }
  function write(turned) {
    const a = subject(), [name, large, fact] = [answer.querySelector('b'), answer.querySelector('.big'), answer.querySelector('.fact')];
    const pending = leaving.has(a?.id), locked = locks.has(a?.name);
    const ready = selected && !locked && (!pending || retry);
    demo.fading = leaving;
    if (!a) return;
    const first = sorted()[0] === a, lead = ['Open the longest.', 'Unused the longest.', 'Using the most memory.', 'Using the most CPU.'][order];
    const text = notice ?? (gone === a ? a.name + ' has quit.' : pending ? (slow.has(a.id) ? 'Still open. Only you can close this tab.' : 'Asked it to quit. Waiting for it to finish…') : (first ? lead + ' ' : '') + (a === page ? 'You opened it.' : order === 0 ? (a.idle < 60 ? 'In use now.' : `Last used ${interval(a.idle)} ago.`) : `Open for ${interval(a.open)}.`));
    if (name.textContent !== a.name) {
      const g = answer.querySelector('canvas').getContext('2d');
      g.clearRect(0, 0, 66, 66); g.drawImage(a.tile ??= a.art(128), 0, 0, 66, 66);
      name.textContent = a.name;
    }
    const value = big(a, order);
    if (large.textContent !== value) large.textContent = value;
    if (fact.textContent !== text) fact.textContent = text;
    const state = [epoch, a.id, !!ready, pending, slow.has(a.id), locked, retry, smallScreen()].join('/');
    if (state !== write.state) {
      write.state = state;
      const action = make('button', {type:'button', className:'quit', id:'quit'});
      quit.replaceWith(action); quit = action;
      const full = 'Quit ' + a.name;
      action.disabled = !ready;
      action.classList.toggle('plain', !ready && !pending);
      action.textContent = ready ? (retry ? 'Try again' : full.length > (smallScreen() ? 14 : 15) ? 'Quit' : full)
        : pending ? (slow.has(a.id) ? 'Still open' : 'Quitting…') : selected && locked ? 'Protected' : 'Choose an app to quit';
      action.setAttribute('aria-label', ready ? (retry ? 'Try quitting ' + a.name + ' again' : full) : action.textContent);
      action.onkeydown = e => { if (e.repeat) e.preventDefault(); };
      action.onclick = () => { if (action === quit && selected === a && ready && !locks.has(a.name)) request(a); };
      lock.hidden = !selected || pending;
      lock.setAttribute('aria-pressed', String(locked));
      lock.title = locked ? 'Remove protection from ' + a.name : 'Protect ' + a.name + ' from Quit';
      lock.setAttribute('aria-label', lock.title);
      show.hidden = !selected && !pending;
      show.setAttribute('aria-label', 'Show ' + a.name);
    }
    if (turned && !calm) { answer.classList.remove('turn'); void answer.offsetWidth; answer.classList.add('turn'); }
  }
  function smallScreen() { return innerWidth <= 600; }
  function tell(text) { notice = text; write(); clearTimeout(tell.later); tell.later = setTimeout(() => { notice = null; write(); }, 3400); }
  function clearChoice() { epoch++; selected = focus = gone = null; retry = false; notice = null; demo.pick(null); }
  function select(id) {
    const a = here.find(o => o.id === id);
    if (!a) return;
    const other = a !== subject();
    clearChoice();
    if (leaving.has(id) && !slow.has(id)) focus = a;
    else { selected = a; retry = slow.has(id); demo.pick(id); }
    write(other);
  }
  function reveal(a) {
    if (!a || !here.includes(a)) return;
    if (a !== subject()) select(a.id);
    demo.pick(a.id);
    tell(a === page ? 'This is the page you’re looking at.' : a.name + ' is a demo app.');
  }
  answer.querySelector('.name').onclick = () => select(subject().id);
  show.onclick = () => reveal(subject());
  lock.onclick = () => {
    const a = selected;
    if (!a || leaving.has(a.id)) return;
    if (locks.has(a.name)) { locks.delete(a.name); knots.get(a.id)?.remove(); knots.delete(a.id); }
    else {
      locks.add(a.name);
      const badge = make('span', {className:'knot'});
      badge.setAttribute('aria-hidden', 'true'); frame.append(badge); knots.set(a.id, badge);
    }
    try { localStorage.setItem('quitsy-demo-locks', JSON.stringify([...locks])); } catch {}
    epoch++; demo.wake(); write();
  };
  function foot() {
    const pending = here.filter(a => leaving.has(a.id));
    const actions = [...pending.map(a => ['Show ' + a.name, () => reveal(a)]),
      ...recent.map(a => ['Open ' + a.name + ' again', () => reopen(a)])];
    activity.hidden = true;
    if (!actions.length) { uptime.textContent = 'Demo · Mac on for 104 days'; return; }
    const caption = pending.length ? pending.length + ' waiting' + (recent.length ? ' · Recent' : '') : recent.length === 1 ? actions[0][0] : 'Recent activity';
    const button = make('button', {type:'button', textContent:caption});
    uptime.replaceChildren(button);
    button.onclick = () => {
      if (!pending.length && recent.length === 1) { actions[0][1](); return; }
      activity.hidden = !activity.hidden;
      if (!activity.hidden) activity.querySelector('button')?.focus();
    };
    activity.replaceChildren(...actions.map(([textContent, fn]) => make('button', {type:'button', textContent, onclick:() => { activity.hidden = true; fn(); }})));
  }
  function reopen(a) {
    if (!recent.includes(a)) return;
    recent.splice(recent.indexOf(a),1); if (gone === a) gone = null;
    here.push({...a, id:++serial, open:0, idle:0, born:now()});
    hangApps(); foot();
  }
  async function request(a) {
    clearChoice(); focus = a; leaving.add(a.id); slow.delete(a.id);
    demo.send(a.id); write(); foot();
    if (a === page) {
      await wait(5000);
      if (!leaving.has(a.id)) return;
      slow.add(a.id); demo.waiting(a.id); write(); foot();
      return;
    }
    await wait(calm ? 0 : 300);
    // The demo confirms the exit here. Frame rate and tab visibility must
    // never determine when selection is consumed or recovery becomes available.
    if (!leaving.delete(a.id)) return;
    const mine = focus === a;
    if (mine) { clearChoice(); gone = a; }
    here = here.filter(o => o !== a);
    recent.unshift(a); recent.splice(4);
    demo.release(a.id);
    hangApps(); foot();
  }
  choice($('orders'), orders.map(o => o[0]), 0, i => { order = i; clearChoice(); hangApps(); write(true); });
  document.addEventListener('pointerdown', e => { if (!activity.contains(e.target) && !uptime.contains(e.target)) activity.hidden = true; });
  frame.addEventListener('keydown', e => {
    if (e.key === 'Escape' && !activity.hidden) { activity.hidden = true; uptime.querySelector('button')?.focus(); }
  });
  demo.follow = () => {
    for (const [id, badge] of knots) {
      const c = demo.cord(id); badge.hidden = !c;
      if (c) badge.style.transform = `translate(${(c.end[0]-6)*demo.k}px, ${(c.end[1]-6)*demo.k}px)`;
    }
    const c = demo.hot === null ? null : demo.cord(demo.hot), a = c && here.find(a => a.id === c.id); tag.classList.toggle('on', !!a); if (!a) return;
    const [m, y] = c.center, value = slow.has(a.id) ? 'Still open' : leaving.has(a.id) ? 'Quitting…' : order === 1 && a.idle >= 60 ? interval(a.idle) + ' ago' : big(a, order), [b, s] = tag.children; if (b.textContent !== a.name) b.textContent = a.name; if (s.textContent !== value) s.textContent = value;
    const w = tag.offsetWidth / demo.k; tag.style.transform = `translate(${clamp(m - w / 2, 8, demo.world.across - 8 - w) * demo.k}px, ${(y + c.wideNow / 2 + 9) * demo.k}px)`;
  };
  setInterval(() => { page.open = now(); for (const a of here) if (a.born !== undefined) a.open = now()-a.born; if (demo.seen || subject() === page || subject()?.born !== undefined) write(); }, 1000);

  /** On a phone the window is a narrower piece of the same wall, so that the icons stay big enough to tap. */
  function layDemo() {
    const phone = innerWidth <= 600, across = phone ? 420 : 760, was = demo.world.across; demo.k = frame.clientWidth / across; demo.world.across = across;
    demo.shot = phone ? [250 / 760, 0, across / 760, 1] : [0, 0, 1, 1]; frame.classList.toggle('phone', phone);
    if (was !== across) { demo.spider.move([phone ? 300 : 610, 443], phone ? 0.9 : 1); hangApps.key = null; hangApps(true); }
  }

  // MARK: Bitsy
  const dark = $('dark'), days = [0, 14, 45, 210], alone = new Stage(painter, $('spider'), { across: 900, down: depth, top: 27.5, floor: 375 }, { wall: wide, hour, home: [600, 408], big: 1.9, growth: grown, coat: BITSY, side: 4, most: 1 });
  alone.calm = calm;
  const layBitsy = m => {
    const { across, narrow, k } = m; alone.spider.home = [narrow ? across * 0.5 : across * 0.735, 414]; alone.spider.big = narrow ? Math.min(1.15, across / 285) : Math.min(1.9, across / 470); if (alone.spider.grounded) { alone.spider.fit(); alone.spider.center = alone.spider.rest; alone.spider.plant(); }
    spanning(alone, m); bitsy.style.setProperty('--gap', narrow ? depth * k - document.querySelector('.about').offsetHeight + 14 : 0);
  };
  let age = 2, coat = BITSY;
  const dress = () => alone.change(Growth.days(days[age]), coat);
  /** Whoever has just been chosen looks at you and lifts a paw. */
  const greet = () => { const s = alone.spider; alone.pointer(null); s.noticedUntil = 0; if (!calm) s.wave = { leg: 0, start: s.clock + 0.25 }; alone.wake(); };
  const setAge = choice($('ages'), ['Just restarted', 'Two weeks', 'Six weeks', 'Seven months'], age, i => { age = i; dress().then(ok => ok && greet()); });
  const all = [BITSY, 0, 1, 2, 3, 4, 5, 6, 7, 8], coats = $('coats');
  const setCoat = choice(coats, all.map(c => names[c]), 0, i => { coat = all[i]; dress().then(ok => ok && greet()); });
  [...coats.children].forEach((b, i) => { const [main, deep, light] = paint[all[i]].map(c => '#' + c.toString(16).padStart(6, '0')); b.title = names[all[i]]; b.style.setProperty('--a', main); b.style.setProperty('--b', all[i] === 6 ? deep : light); });
  $('restart').onclick = async e => {
    const button = e.currentTarget; if (button.disabled) return; button.disabled = true;
    let next = coat; while (next === coat) next = all[Math.floor(Math.random() * all.length)];
    age = 0; coat = next;
    dark.classList.add('on'); await wait(calm ? 0 : 520);
    if (!calm) alone.spider.leave();
    await dress(); setAge(0); setCoat(all.indexOf(coat)); await wait(calm ? 0 : 380); dark.classList.remove('on'); if (!calm) { await wait(420); alone.spider.arrive(); }
    await wait(calm ? 0 : 2600); button.disabled = false;
  };

  // MARK: Pointing
  const near = (stage, e) => { const r = stage.canvas.getBoundingClientRect(); return [(e.clientX - r.left) / stage.k, (e.clientY - r.top) / stage.k]; };
  hero.addEventListener('pointermove', e => { if (e.pointerType === 'mouse') { const id = letters.pointer(near(letters, e)); hero.style.cursor = id === null || e.target.closest('a') ? '' : 'pointer'; } });
  hero.addEventListener('pointerleave', () => letters.pointer(null));
  hero.addEventListener('click', e => { if (e.target.closest('a')) return; const id = letters.at(near(letters, e)); if (id === null) return; touched = true; press(id); });
  frame.addEventListener('pointermove', e => { if (e.pointerType === 'mouse') { const id = e.target.closest('button') ? null : demo.pointer(near(demo, e)); frame.style.cursor = id === null ? '' : 'pointer'; } });
  frame.addEventListener('pointerleave', () => demo.pointer(null));
  frame.addEventListener('click', e => { if (e.target !== demo.canvas) return; const id = demo.at(near(demo, e)); if (id !== null) select(id); });
  bitsy.addEventListener('pointermove', e => alone.pointer(e.target.closest('.controls') ? null : near(alone, e)));
  bitsy.addEventListener('pointerleave', () => alone.pointer(null));
  bitsy.addEventListener('click', e => { if (!e.target.closest('button')) alone.spider.feel(near(alone, e)); });

  // MARK: The light
  async function light(h) {
    hour = h; root.dataset.hour = h;
    const [a, b] = await Promise.all([wallOf(h, 'wall'), wallOf(h, 'room')]); if (hour !== h) return;
    for (const s of stages) { s.hour = h; s.wall = s === demo ? b : a; s.spider.night = h === 2; s.wake(); }
  }
  choice($('hours'), [], hour, light);

  // MARK: The clock
  const stages = [letters, demo, alone], best = Math.min(devicePixelRatio || 1, 2); let quality = 1;
  function size() { for (const s of stages) { const r = s.canvas.getBoundingClientRect(), k = Math.min(best * quality, Math.sqrt(1.1e7 / Math.max(1, r.width * r.height))), w = Math.round(r.width * k), h = Math.round(r.height * k); if (s.canvas.width !== w || s.canvas.height !== h) { s.canvas.width = w; s.canvas.height = h; s.dirty = true; } } }
  function lay() {
    fit(hero, letters, layLetters); layDemo(); frame.style.setProperty('--u', demo.k + 'px'); fit(bitsy, alone, layBitsy); size(); write();
  }
  let wideWas = 0, tallWas = 0; const relay = () => { const narrow = innerWidth <= 760; if (innerWidth !== wideWas || (!narrow && innerHeight !== tallWas)) { wideWas = innerWidth; tallWas = innerHeight; lay(); for (const s of stages) if (s.visible) { s.render(0); } } };
  foot(); hangApps(true); relay(); addEventListener('resize', relay);
  const watch = new IntersectionObserver(es => es.forEach(e => { const s = stages.find(s => s.canvas === e.target); s.visible = e.isIntersecting; s.last = 0; }), { rootMargin: '40px' }); stages.forEach(s => watch.observe(s.canvas));
  await Promise.all([painter.wear(grown, BITSY), painter.wear(Growth.days(104), BITSY)]);
  for (const s of stages) { s.advance(1 / 60); s.render(1 / 60); }
  root.classList.add('ready');

  let late = 0, frames = 0, last = 0, tries = 0; const since = performance.now();
  function tick(time) {
    requestAnimationFrame(tick);
    const passed = (time - last) / 1000; last = time;
    // A slow graphics chip gets fewer pixels to fill, and more again when it has time.
    if (passed < 0.2 && time - since > 2500) {
      late += (passed - late) * 0.04; frames++;
      if (frames > 100 && late > 0.027 && quality > 0.45) { quality *= 0.78; frames = 0; size(); }
      else if (frames > 300 && late < 0.0185 && quality < 1 && tries < 2) { quality = Math.min(1, quality / 0.78); tries++; frames = 0; size(); }
    }
    for (const s of stages) {
      if (!s.visible) continue;
      // Quick movement gets every frame. Breathing needs far fewer.
      const dt = s.last ? (time - s.last) / 1000 : 1 / 60, need = s.lively || s.seen ? 0 : s.spider.state === 'sleep' ? 0.09 : 0.03;
      if (!s.dirty && dt < need) continue;
      if (calm && s.still > 0.6 && !s.dirty) continue;
      s.last = time; s.dirty = false; const step = Math.min(dt, 0.05); s.advance(step / 2); s.advance(step / 2); s.render(step); s.follow?.();
    }
  }
  requestAnimationFrame(tick);

  // A tug at a thread now and then says that these can be clicked.
  if (!calm) (async () => { for (let i = 0; i < 4; i++) { await wait(i ? 6500 : 2600); if (touched) return; const c = letters.cord([0, 3, 5, 1][i]); if (c && letters.visible && !letters.hot) { c.tug(); letters.spider.feel(c.center); letters.wake(); } } })();
  window.quitsy = { letters, demo, alone, painter, stages, lay, press: l => press(shown.find(s => s.l === l && !s.going)?.id), get name() { return [...shown].sort((a, b) => a.spot - b.spot).map(s => s.l).join(''); }, get quality() { return quality; } };
}

// MARK: After the click on Download
for (const a of document.querySelectorAll('[data-download]')) a.addEventListener('click', () => {
  $('started').textContent = 'Your download has started. Here’s what comes next.';
  if (!a.closest('#get')) setTimeout(() => $('get').scrollIntoView({ behavior: calm ? 'auto' : 'smooth' }), 500);
});
