// 導覽、互動、聲音、任務
import * as THREE from 'three';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js';
import { buildWorld, shared } from './world.js';
import { buildExhibits, resonances, PLATES } from './exhibits.js';
const { Tune, CATS, FMIN, FMAX, TN, real, cap, safety } = window.CYM;
const $ = id => document.getElementById(id), el = (t, x, c) => { const e = document.createElement(t); if (x != null) e.textContent = x; if (c) e.className = c; return e; };
const fmt = f => f >= 1000 ? f.toFixed(1) : f.toFixed(2), touch = matchMedia('(pointer:coarse)').matches, calm = matchMedia('(prefers-reduced-motion: reduce)').matches;

// ===== 存檔 =====
const KEY = 'cymatics-gallery-1', save = { col: [], done: [], cats: [], temps: [] };
try { Object.assign(save, JSON.parse(localStorage.getItem(KEY) || '{}')); } catch { /* 無痕模式等情況：不存檔照玩 */ }
const store = () => { try { localStorage.setItem(KEY, JSON.stringify(save)); } catch { /* 同上 */ } };

// ===== 場景 =====
const renderer = new THREE.WebGLRenderer({ canvas: $('gl'), powerPreference: 'high-performance' });
renderer.toneMapping = THREE.ACESFilmicToneMapping; renderer.toneMappingExposure = .92; renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFSoftShadowMap; renderer.shadowMap.autoUpdate = false;
const scene = new THREE.Scene(), cam = new THREE.PerspectiveCamera(60, 1, .05, 2000), W = buildWorld(scene, renderer), X = buildExhibits(scene, W, touch ? 20000 : 42000);
const comp = new EffectComposer(renderer, new THREE.WebGLRenderTarget(4, 4, { type: THREE.HalfFloatType, samples: 4 })), bloom = new UnrealBloomPass(new THREE.Vector2(4, 4), .2, .5, 1.15);
comp.addPass(new RenderPass(scene, cam)); comp.addPass(bloom); comp.addPass(new OutputPass());
let Q = touch ? 1 : 2;
function resize() {
  const w = innerWidth, h = innerHeight, pr = Math.min(devicePixelRatio, [.8, 1.25, 2][Q]); renderer.setPixelRatio(pr); renderer.setSize(w, h, false); comp.setPixelRatio(pr); comp.setSize(w, h);
  cam.aspect = w / h; cam.fov = w < h ? 78 : 58; cam.setViewOffset(w, h, w > 820 ? w * .06 : 0, h * (w > 820 ? .09 : .13), w, h); const k = [.25, .4, .6][Q]; W.mirror.getRenderTarget().setSize(w * pr * k | 0, h * pr * k | 0); W.mirror.visible = Q > 0; bloom.enabled = Q > 0;
  for (const p of [X.square, X.circle]) p.su.uPx.value = h * pr / (2 * Math.tan(cam.fov * Math.PI / 360));
}
addEventListener('resize', resize);

// ===== 狀態 =====
const S = { f: 432, at: 'hall', note: null, preset: null, temp: 'et', a4: 440, tonic: 0, oct: 4 };
const VIEWS = { // 眼睛位置、注視點
  hall: ['大廳', [0, 1.78, 5.6], [0, 1.35, -6]], square: ['方形振動板', [-5.5, 3.35, 1.35], [-5.5, .95, -1.0]], circle: ['圓形振動板', [5.5, 3.35, 1.35], [5.5, .95, -1.0]], dish: ['水盤', [0, 3.15, -2.55], [0, .55, -4.75]],
  fold: ['光之圓', [-7.0, 2.1, -5], [-11, 2.5, -5]], chimes: ['音律銅管', [6.3, 1.9, -4.9], [11, 2.45, -4.9]], pitch: ['頻率畫廊', [-5.2, 1.7, 9.3], [-5.2, 1.7, 13]], trophy: ['收藏牆', [-7.3, 1.95, 10], [-11, 2.1, 10]], sea: ['露台', [3.4, 1.7, -11.6], [-6, 1.2, -30]] };
const isPlate = k => k === 'square' || k === 'circle';

// ===== 移動 =====
const P = new THREE.Vector3(...VIEWS.hall[1]); let yaw = 0, pitch = -.05, fly = null, walk = null; const keys = {};
const angles = (from, to) => { const d = new THREE.Vector3().subVectors(to, from); return [Math.atan2(-d.x, -d.z), Math.atan2(d.y, Math.hypot(d.x, d.z))]; };
function flyTo(pos, look, fast) {
  const to = new THREE.Vector3(...pos), [y, p] = angles(to, new THREE.Vector3(...look)), pts = [P.clone()], side = z => z > 7 ? 1 : z < -9 ? -1 : 0, a = side(P.z), b = side(to.z), door = () => { const s = (P.x + to.x) / 2 >= 0 ? 1 : -1; const v = [new THREE.Vector3(s * 8.7, 1.75, 5.6), new THREE.Vector3(s * 8.7, 1.75, 8.6)]; return v; };
  if ((a > 0) !== (b > 0)) { const d = door(); pts.push(...(a > 0 ? d.reverse() : d)); }
  if ((a < 0) !== (b < 0)) { const g = [new THREE.Vector3(2.3, 1.75, -7.6), new THREE.Vector3(.6, 1.75, -9), new THREE.Vector3(1, 1.75, -10.2)]; if (a < 0) pts.splice(1, 0, ...g.reverse()); else pts.push(...g); }
  pts.push(to); const curve = pts.length > 2 ? new THREE.CatmullRomCurve3(pts, false, 'centripetal') : null, len = curve ? curve.getLength() : P.distanceTo(to);
  let dy = y - yaw; dy = Math.atan2(Math.sin(dy), Math.cos(dy)); walk = null; fly = { from: P.clone(), to, curve, y0: yaw, dy, p0: pitch, p1: p, t: 0, dur: calm || fast ? .01 : Math.min(5, .9 + len * .22) };
}
function blocked(x, z) { const r = .32; if (Math.abs(x) > 10.6 || z > 12.6 || z < -12.7) return true; return W.blocks.some(b => x > b[0] - r && x < b[1] + r && z > b[2] - r && z < b[3] + r); }
function step(dx, dz) { let m = false; if (!blocked(P.x + dx, P.z)) { P.x += dx; m = true; } if (!blocked(P.x, P.z + dz)) { P.z += dz; m = true; } return m; }
function move(dt) {
  if (fly) { fly.t = Math.min(1, fly.t + dt / fly.dur); const e = fly.t * fly.t * (3 - 2 * fly.t); fly.curve ? fly.curve.getPointAt(e, P) : P.lerpVectors(fly.from, fly.to, e); yaw = fly.y0 + fly.dy * e; pitch = fly.p0 + (fly.p1 - fly.p0) * e; if (fly.t >= 1) fly = null; return; }
  let f = (keys.KeyW || keys.ArrowUp ? 1 : 0) - (keys.KeyS || keys.ArrowDown ? 1 : 0), s = (keys.KeyD || keys.ArrowRight ? 1 : 0) - (keys.KeyA || keys.ArrowLeft ? 1 : 0);
  if (f || s) { walk = null; const n = 3.1 * dt / Math.hypot(f, s), c = Math.cos(yaw), i = Math.sin(yaw); step((-i * f + c * s) * n, (-c * f - i * s) * n); }
  else if (walk) { const dx = walk.x - P.x, dz = walk.z - P.z, d = Math.hypot(dx, dz), n = Math.min(d, 3.1 * dt); if (d < .08) walk = null; else { const ox = P.x, oz = P.z; step(dx / d * n, dz / d * n); if (Math.hypot(P.x - ox, P.z - oz) < n * .15) walk = null; } }
  if (f || s || walk) { P.y += (1.7 - P.y) * Math.min(1, dt * 4); place(); }
}
function place() { // 走到哪，資訊卡就換成附近的展品
  let best = 'hall', bd = 3.4; if (P.z < -9.3) best = 'sea'; else if (P.z > 7.3) best = P.x < -6.5 ? 'trophy' : 'pitch'; else for (const [k, x, z] of [['square', -5.5, -1], ['circle', 5.5, -1], ['dish', 0, -4.9], ['fold', -10.6, -5], ['chimes', 10, -4.9]]) { const d = Math.hypot(P.x - x, P.z - z); if (d < bd) { bd = d; best = k; } }
  if (best !== S.at) { S.at = best; card(); }
}
function go(k) { S.at = k; S.preset = null; const [, eye, look] = VIEWS[k], z = innerWidth < innerHeight ? { square: 1.25, circle: 1.25, dish: 1.2, fold: 1.3, chimes: 1.75, trophy: 1.4 }[k] || 1 : 1; flyTo(eye.map((v, i) => look[i] + (v - look[i]) * z), look); card(); if (k === 'sea') quest('sea'); }

// ===== 點選 =====
const ray = new THREE.Raycaster(), cvs = $('gl'), targets = [...W.solids, X.square.mesh, X.circle.mesh, X.dish.mesh, X.fold.mesh, ...X.chimes.tubes.map(t => t.hit), ...X.gallery.items.flatMap(i => [i.F.a, i.F.b]), ...X.trophy.slots.map(s => s.b)];
const pick = e => { ray.setFromCamera(new THREE.Vector2(e.clientX / innerWidth * 2 - 1, 1 - e.clientY / innerHeight * 2), cam); return ray.intersectObjects(targets, false)[0]; };
let drag = null;
cvs.onpointerdown = e => { drag = { x: e.clientX, y: e.clientY, m: 0, id: e.pointerId }; cvs.setPointerCapture(e.pointerId); cvs.focus({ preventScroll: true }); };
cvs.onpointermove = e => {
  if (drag && e.pointerId === drag.id) { const dx = e.clientX - drag.x, dy = e.clientY - drag.y; drag.m += Math.abs(dx) + Math.abs(dy); drag.x = e.clientX; drag.y = e.clientY; if (drag.m > 6) { fly = null; const k = (touch ? .0052 : .0032); yaw += dx * k; pitch = Math.max(-1.35, Math.min(1.2, pitch + dy * k)); cvs.classList.add('drag'); } }
  else if (!drag && !touch) { const h = pick(e), u = h?.object.userData; cvs.classList.toggle('act', !!u && (u.go || u.preset || u.chime != null)); }
};
cvs.onpointercancel = () => { drag = null; cvs.classList.remove('drag'); };
cvs.onpointerup = e => { const c = drag && drag.m <= 6; drag = null; cvs.classList.remove('drag'); if (!c) return; const h = pick(e); if (!h) return; const u = h.object.userData; if (u.chime != null) strike(u.chime); else if (u.preset) preset(u.preset, true); else if (u.go) go(u.go); else if (u.walk) { fly = null; walk = { x: h.point.x, z: h.point.z }; } };
const typing = e => e.target instanceof Element && e.target.closest('input,select,dialog');
addEventListener('keydown', e => { if (typing(e) || e.ctrlKey || e.metaKey || document.body.classList.contains('intro')) return; if (/^(Key[WASD]|Arrow)/.test(e.code)) { keys[e.code] = true; fly = null; e.preventDefault(); } });
addEventListener('keyup', e => { keys[e.code] = false; }); addEventListener('blur', () => { for (const k in keys) keys[k] = false; });

// ===== 聲音 =====
let ac = null, bus, verb, au = null, stopT = 0; const vol = () => (+$('vol').value / 100) ** 2 * .5;
function audio() {
  if (ac) { if (ac.state !== 'running') ac.resume(); return ac; } const AC = window.AudioContext || window.webkitAudioContext; if (!AC) return null; ac = new AC(); bus = ac.createGain(); bus.connect(ac.destination);
  const n = ac.sampleRate * 2.6 | 0, b = ac.createBuffer(2, n, ac.sampleRate); for (let c = 0; c < 2; c++) { const d = b.getChannelData(c); for (let i = 0; i < n; i++) d[i] = (Math.random() * 2 - 1) * Math.exp(-i / n * 6.5); } // 混凝土空間的殘響，只用在銅管
  verb = ac.createConvolver(); verb.buffer = b; const w = ac.createGain(); w.gain.value = .3; verb.connect(w).connect(bus); return ac;
}
function levels() { if (!au) return; const t = ac.currentTime, p = S.f < 20; au.o.frequency.setTargetAtTime(S.f, t, .015); au.raw.gain.setTargetAtTime(p ? 0 : vol() * cap(S.f), t, .03); au.am.gain.setTargetAtTime(p ? vol() : 0, t, .03); }
function play() {
  if (au) return stop(); if (!audio()) return toast('無法播放', '此瀏覽器不支援音訊。'); const g = v => { const x = ac.createGain(); x.gain.value = v; return x; }, o = ac.createOscillator(), k = ac.createOscillator(), raw = g(0), am = g(0), env = g(.5), dep = g(.5), m = g(0);
  o.frequency.value = S.f; k.frequency.value = 220; o.connect(raw).connect(m); o.connect(dep).connect(env.gain); k.connect(env).connect(am).connect(m); m.connect(bus); o.start(); k.start(); m.gain.setTargetAtTime(1, ac.currentTime, .08); au = { o, k, raw, am, m }; levels(); $('play').textContent = '停止'; $('play').setAttribute('aria-pressed', true); stopT = setTimeout(stop, 6e5); checkFreq();
}
function stop() { if (!au) return; clearTimeout(stopT); const a = au; au = null; a.m.gain.setTargetAtTime(0, ac.currentTime, .04); a.o.stop(ac.currentTime + .4); a.k.stop(ac.currentTime + .4); $('play').textContent = '播放'; $('play').setAttribute('aria-pressed', false); }
function ping(f) { if (f < 20 || !audio()) return; const t = ac.currentTime, o = ac.createOscillator(), g = ac.createGain(); o.frequency.value = f; g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(vol() * cap(f), t + .008); g.gain.setTargetAtTime(0, t + .01, .75); o.connect(g); g.connect(bus); g.connect(verb); o.start(t); o.stop(t + 5); }

// ===== 頻率 =====
let dirty = {}, sweeping = false;
function setF(f, from) {
  if (!isFinite(f)) f = S.f; S.f = f = Math.min(FMAX, Math.max(FMIN, f)); if (from !== 'note') S.note = null; if (from !== 'preset') S.preset = null;
  if (from !== 'typing') $('freq').value = +f.toFixed(3); $('slider').value = Math.log(f / FMIN) / Math.log(FMAX / FMIN); dirty = { square: 1, circle: 1, dish: 1, fold: 1 };
  const [c, t] = safety(f, f < 20); $('warn').className = 'cg-warn ' + c; $('warn').textContent = t; nearNote(); levels(); checkFreq(); lit();
}
function nearNote() { let b = 0, bd = 1e9; for (let s = -6; s < 125; s++) { const d = 1200 * Math.log2(S.f / Tune.freq(S.temp, s, S.a4, S.tonic)); if (Math.abs(d) < Math.abs(bd)) { bd = d; b = s; } } $('near').textContent = `${Tune.NAMES[(b + 12) % 12]}${Math.floor(b / 12)} ${Math.abs(bd) < .5 ? '準確' : (bd > 0 ? '+' : '') + bd.toFixed(0) + '¢'}`; }
function lit() { for (const i of X.gallery.items) i.mat.uniforms.uK.value = i.id === S.preset ? 1.45 : .85; }
const chimeF = i => Tune.freq(S.temp, S.oct * 12 + i, S.a4, S.tonic);
function retune() { X.chimes.tune(Tune.NAMES.map((_, i) => chimeF(i))); if (S.note != null) setF(chimeF(S.note), 'note'); else nearNote(); if (S.at === 'chimes') card(); }
function strike(i) { setSweep(false); S.note = i; const f = chimeF(i); X.chimes.strike(i); ping(f); setF(f, 'note'); if (!save.temps.includes(S.temp)) { save.temps.push(S.temp); store(); } if (save.temps.length >= 3) quest('temps'); if (Math.abs(f - 256) < .01) quest('c256'); if (S.at === 'chimes') card(); }
function preset(id, near) { setSweep(false); const i = X.gallery.items.find(x => x.id === id); S.preset = id; S.at = 'pitch'; setF(i.f, 'preset'); if (near) flyTo([i.x, 1.72, i.z + i.dir * 1.75], [i.x, 1.6, i.z]); if (!save.cats.includes(i.c)) { save.cats.push(i.c); store(); } if (save.cats.length >= 6) quest('cats'); card(); }
function setSweep(v) { sweeping = v; $('sweep').setAttribute('aria-pressed', v); $('sweep').textContent = v ? '停止' : '掃頻'; }
const plateNow = () => isPlate(S.at) ? X[S.at] : X.square;
function jump(d) { setSweep(false); const p = plateNow(), R = resonances(p.kind, p.drive), r = d > 0 ? R.find(x => x > S.f * 1.0002) : R.filter(x => x < S.f * .9998).pop(); if (r) setF(r); }

// ===== 任務 =====
const QS = { first: ['初次顯形', '在任一振動板上找到一個共振'], sq5: ['方圓之間', '方形板收藏 5 種圖案'], ci3: ['圓滿', '圓形板收藏 3 種圖案'], cats: ['巡天', '六類頻率畫作各選一幅'], schu: ['大氣的脈搏', '播放 7.83 Hz 的舒曼共振'], temps: ['三種音律', '三種音律各敲一次銅管'], c256: ['科學音高', '用銅管敲出恰好 256 Hz。提示：畢達哥拉斯律、A4 = 432'], sea: ['聽海', '走到露台'] };
let tT = 0; function toast(a, b) { $('toast').replaceChildren(el('b', a), el('span', b)); $('toast').classList.add('on'); clearTimeout(tT); tT = setTimeout(() => $('toast').classList.remove('on'), 3600); }
function quest(k) { if (save.done.includes(k)) return; save.done.push(k); store(); toast('任務完成：' + QS[k][0], `${save.done.length} / ${Object.keys(QS).length}`); questUI(); }
function questUI() { $('questB').textContent = `館藏任務 ${save.done.length}/${Object.keys(QS).length}`; $('qlist').replaceChildren(...Object.entries(QS).map(([k, [a, b]]) => { const l = el('li', null, save.done.includes(k) ? 'done' : ''), d = el('div'); d.append(el('b', a), el('div', b)); l.append(d); return l; })); $('colText').textContent = save.col.length ? `已收藏 ${save.col.length} 種圖案，最近 12 種掛在收藏牆上。` : '靠近振動板，停在共振頻率上約 1 秒，圖案就會收進收藏牆。'; }
const checkFreq = () => { if (au && Math.abs(S.f - 7.83) < .01) quest('schu'); };
let hold = 0;
function collect(dt) {
  if (sweeping || !isPlate(S.at) || fly) { hold = 0; return; } const p = X[S.at]; if (dirty[S.at] || Math.abs(p.off) > .003 || Math.abs(p.f - S.f) > .01) { hold = 0; return; } hold += dt; if (hold < 1.1) return; hold = -1e9;
  if (save.col.some(c => c.k === p.kind && c.d === p.drive && Math.abs(c.f / p.near - 1) < .001)) return; save.col.push({ k: p.kind, d: p.drive, f: p.near }); store(); toast('收藏新圖案', `${VIEWS[p.kind][0]}・${fmt(p.near)} Hz`); X.trophy.show(save.col);
  quest('first'); if (save.col.filter(c => c.k === 'square').length >= 5) quest('sq5'); if (save.col.filter(c => c.k === 'circle').length >= 3) quest('ci3'); questUI();
}

// ===== 資訊卡 =====
const opt = (list, val, fn, label) => { const r = el('div', null, 'cg-row'), l = el('label', label), s = el('select'); for (const [v, t] of list) s.add(new Option(t, v)); s.value = val; s.onchange = () => fn(s.value); l.append(' ', s); r.append(l); return r; };
const btn = (t, fn, on) => { const b = el('button', t, 'cg-b'); if (on != null) b.setAttribute('aria-pressed', on); b.onclick = fn; return b; };
const row = (...a) => { const r = el('div', null, 'cg-row'); r.append(...a); return r; };
let live = null;
function card() {
  const c = $('card'), k = S.at, title = el('h2', VIEWS[k]?.[0]); live = null; const out = [title], st = el('p');
  if (isPlate(k)) { const p = X[k], g = el('div', null, 'cg-gauge'), i = el('i'); g.append(i); out.push(el('p', k === 'square' ? '24 cm 鋼板，厚 1 mm' : '24 cm 黃銅板，厚 1 mm'), g, st, opt(k === 'square' ? [['c', '中心'], ['k', '角落'], ['e', '邊緣中點']] : [['e', '邊緣'], ['c', '中心（只有同心圓）']], p.drive, v => { p.setDrive(v); dirty[k] = 1; }, '激振點'), row(btn('重新撒沙', () => p.scatter())));
    live = () => { i.style.transform = `scaleX(${p.power})`; st.textContent = p.f < p.first * .5 ? `低於第一個共振 ${fmt(p.first)} Hz，板子幾乎整片一起動，排不出圖案。` : Math.abs(p.off) < .003 ? `共振中：${fmt(p.near)} Hz` : `最近的共振：${fmt(p.near)} Hz（目前偏 ${(p.off * 100).toFixed(1)}%）`; };
  } else if (k === 'dish') { out.push(st, opt([['', '自動'], ...Array.from({ length: 25 }, (_, i) => [i, i ? i : '0（同心圓）'])], X.dish.sym ?? '', v => { X.dish.sym = v === '' ? null : +v; dirty.dish = 1; }, '放射對稱數'));
    live = () => { const i = X.dish.info; if (i) st.textContent = `水面以 ${fmt(S.f / 2)} Hz 起伏，波長 ${i.lam < 10 ? i.lam.toFixed(2) : i.lam.toFixed(0)} mm，水盤直徑 ${i.d} cm。` + (i.m ? `目前對稱數 ${i.m.m}。` + (Math.abs(i.m.x / i.X - 1) > .04 ? '此模態與這個頻率不合，實際上不太會出現。' : '') : '波長太長，水面是平的。'); };
  } else if (k === 'fold') { out.push(st, opt([[1, '條紋'], [2, '正方'], [3, '六重'], [4, '八重（準晶）'], [5, '十重（準晶）'], [6, '十二重（準晶）']], X.fold.n, v => { X.fold.n = +v; dirty.fold = 1; }, '對稱')); live = () => { const i = X.fold.info; if (i) st.textContent = `多組水波交會的干涉圖案，波長 ${i.lam < 10 ? i.lam.toFixed(2) : i.lam.toFixed(0)} mm，畫面寬 ${i.d} cm。`; };
  } else if (k === 'chimes') { const f = S.note != null ? chimeF(S.note) : null; out.push(el('p', TN[S.temp]), row(...[['et', '平均律'], ['py', '畢達哥拉斯律'], ['ji', '自然律（純律）']].map(([v, t]) => btn(t, () => { S.temp = v; retune(); }, S.temp === v))));
    if (f) { const c = 1200 * Math.log2(f / Tune.freq('et', S.oct * 12 + S.note, S.a4, 0)), r = Tune.ratio(S.temp, S.oct * 12 + S.note, S.tonic); out.splice(1, 0, el('p', `${Tune.NAMES[S.note]}${S.oct}　${fmt(f)} Hz`, 'cg-num cg-big'), el('p', S.temp === 'et' ? '與主音無簡單整數比' : `與主音的比例 ${r}，和平均律差 ${c > 0 ? '+' : ''}${c.toFixed(1)}¢`)); } else out.splice(1, 0, el('p', '點一支銅管敲響它。管越短，音越高。'));
    out.push(opt([[415, '415 巴洛克'], [430, '430 古典時期'], [432, '432'], [435, '435 十九世紀法國'], [440, '440 ISO 標準'], [442, '442 現代樂團'], [444, '444'], ...([415, 430, 432, 435, 440, 442, 444].includes(S.a4) ? [] : [[S.a4, S.a4]])].sort((a, b) => a[0] - b[0]), S.a4, v => { S.a4 = +v; retune(); }, 'A4'));
    const sl = el('input'); Object.assign(sl, { type: 'range', min: 415, max: 444, value: S.a4 }); sl.setAttribute('aria-label', '標準音高 A4，415 到 444 Hz'); sl.onchange = () => { S.a4 = +sl.value; retune(); }; out.push(sl, opt([2, 3, 4, 5, 6, 7].map(i => [i, i]), S.oct, v => { S.oct = +v; retune(); }, '八度')); if (S.temp !== 'et') out.push(opt(Tune.NAMES.map((n, i) => [i, n]), S.tonic, v => { S.tonic = +v; retune(); }, '主音'));
  } else if (k === 'pitch') { const i = X.gallery.items.find(x => x.id === S.preset); if (i) { title.textContent = i.name; out.push(el('p', `${i.o ? i.f.toFixed(2) : i.f} Hz`, 'cg-num cg-big')); if (i.o) out.push(el('p', `真實頻率 ${real(i.real)}，移${i.o > 0 ? '高' : '低'} ${Math.abs(i.o)} 個八度`)); out.push(el('p', i.desc), el('p', CATS[i.c][1]), row(btn('在方板上看', () => go('square')), btn('在水盤上看', () => go('dish')))); } else out.push(el('p', '每幅畫是一個代表性頻率，點畫作就會套用。'));
    out.push(opt([['', '選擇頻率…'], ...X.gallery.items.map(x => [x.id, `${CATS[x.c][0]}｜${x.name}`])], S.preset || '', v => v && preset(v, true), '目錄'));
  } else if (k === 'trophy') out.push(el('p', save.col.length ? `已收藏 ${save.col.length} 種圖案。` : '還是空的。停在振動板的共振頻率上，圖案就會掛上來。'), row(btn('去方板找共振', () => go('square'))));
  else if (k === 'sea') out.push(el('p', '海浪互撞也會發出聲音：約 0.2 Hz 的微氣壓波，低到聽不見。'), row(btn('聽移調後的微氣壓波', () => { const i = X.gallery.items.find(x => x.id === 'air5'); setF(i.f); if (!au) play(); })));
  else out.push(el('p', '點展品靠近，或點地板走動。改變下方頻率，整棟房子的展品會一起回應。'));
  c.replaceChildren(...out); live?.(); for (const b of $('nav').children) { const on = b.dataset.k === k; b.setAttribute('aria-current', on); if (on) $('nav').scrollTo({ left: b.offsetLeft - 60, behavior: 'smooth' }); }
}

// ===== 介面 =====
for (const [k, v] of Object.entries(VIEWS)) { const b = el('button', v[0]); b.dataset.k = k; b.onclick = () => go(k); $('nav').append(b); }
$('freq').oninput = () => { const v = parseFloat($('freq').value); if (v >= FMIN && v <= FMAX) { setSweep(false); setF(v, 'typing'); } }; $('freq').onchange = () => setF(parseFloat($('freq').value));
$('slider').oninput = () => { setSweep(false); const f = FMIN * (FMAX / FMIN) ** $('slider').value; setF(+f.toFixed(f < 100 ? 2 : f < 1000 ? 1 : 0)); };
$('prev').onclick = () => jump(-1); $('next').onclick = () => jump(1); $('sweep').onclick = () => { if (!sweeping && S.f >= 5000) setF(60); setSweep(!sweeping); }; $('play').onclick = play; $('vol').oninput = levels;
$('night').onclick = () => { const n = $('night').getAttribute('aria-pressed') !== 'true'; $('night').setAttribute('aria-pressed', n); W.setNight(n); };
let auto = true, slow = 0, frames = 0; $('qual').onchange = () => { auto = $('qual').value === 'auto'; Q = auto ? (touch ? 1 : 2) : +$('qual').value; slow = frames = 0; resize(); };
$('questB').onclick = () => { questUI(); $('quests').showModal(); }; $('helpB').onclick = () => $('help').showModal(); $('toTrophy').onclick = () => { $('quests').close(); go('trophy'); };
document.querySelectorAll('[data-close]').forEach(b => { b.onclick = () => b.closest('dialog').close(); });
$('enter').onclick = () => { $('intro').classList.add('off'); setTimeout(() => { $('intro').hidden = true; }, 1000); document.body.classList.remove('intro'); audio(); slow = frames = 0; cvs.focus({ preventScroll: true }); };

// ===== 主迴圈 =====
let last = 0, T = 0, cT = 0;
function tick(now) {
  const raw = (now - last) / 1000, dt = Math.min(.05, raw); last = now; T += dt; shared.uTime.value = T; const intro = document.body.classList.contains('intro');
  if (sweeping) { const f = S.f * 2 ** (dt / 7); if (f >= 5000) { setF(5000); setSweep(false); } else setF(f); }
  // 眼前的展品先算，其餘每幀補一件
  const order = [S.at, 'square', 'circle', 'dish', 'fold'].filter((k, i, a) => dirty[k] && a.indexOf(k) === i); if (order.length) { X[order[0]].setF(S.f); dirty[order[0]] = 0; if (order[0] === S.at) live?.(); }
  move(dt); if (!intro) collect(dt); cam.position.copy(P); if (intro && !calm) { cam.position.x += Math.sin(T * .12) * .5; } cam.rotation.set(pitch, yaw, 0, 'YXZ');
  const st = calm ? 0 : T; for (const k of ['square', 'circle']) X[k].update(st, dt, P.distanceTo(X[k].group.position) < 9); X.dish.update(st); X.fold.update(st); X.chimes.update(dt);
  comp.render(dt);
  if (auto && !intro && !document.hidden && raw < 1) { frames++; slow += raw; if (slow > 2.5) { if (slow / frames > .03 && Q > 0) { Q--; resize(); } slow = frames = 0; } }
  requestAnimationFrame(tick);
}
const wait = () => new Promise(r => setTimeout(r, 0));
(async () => {
  await wait(); resize(); W.bake(); X.trophy.show(save.col); retune(); setF(432); for (const k of ['square', 'circle', 'dish', 'fold']) { X[k].setF(432); dirty[k] = 0; await wait(); } questUI(); card(); requestAnimationFrame(t => { last = t; tick(t); window.CYM_READY = true; $('enter').disabled = false; $('enter').textContent = '入館'; });
})().catch(e => { console.error(e); window.dispatchEvent(new ErrorEvent('error', { message: String(e) })); });
if (location.hash === '#debug') window.CYMDBG = { S, P, X, W, go, preset, strike, setF, flyTo, VIEWS, save, cam, frame: () => comp.render(0), look: (y, p) => { yaw = y; pitch = p; }, info: () => renderer.info };
