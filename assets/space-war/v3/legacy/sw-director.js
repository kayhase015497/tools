/* sw-director.js — v3 build 47：電影鏡頭系統、重點演出、拍照模式
 *
 * DIR.play([鏡頭…], 選項)。鏡頭種類：orbit 環繞、flyby 掠過、dolly 推軌、chase 跟拍、crane 升降。
 * 共同規則：不穿進艦體、有手持微晃、上下黑邊、淺景深、Space 可跳過；飛行員與砲手戰鬥中不搶鏡頭（改用短暫慢動作）。 */
'use strict';
const DIR = { on: false, q: [], s: null, t: 0, opt: {}, last: -99, pref: true, p: new THREE.Vector3(), l: new THREE.Vector3(), fov: 50, slow: 1, slowT: 0, dof: 0 };
try { DIR.pref = localStorage.getItem('sw-cine') !== 'off'; } catch (e) {}
const barsEl = (() => { const d = document.createElement('div'); d.id = 'b-bars'; d.style.cssText = 'position:absolute;inset:0;pointer-events:none;z-index:19'; d.innerHTML = '<i></i><i></i><b></b><s></s>'; const [a, b, c, s] = d.children; for (const x of [a, b]) x.style.cssText = 'position:absolute;left:0;right:0;height:11vh;background:#000;transition:transform .7s cubic-bezier(.3,.7,.2,1)'; a.style.top = 0; b.style.bottom = 0; a.style.transform = 'translateY(-101%)'; b.style.transform = 'translateY(101%)';
  c.style.cssText = 'position:absolute;left:5vw;bottom:14vh;font:700 clamp(15px,2vw,26px) "Space Mono","Noto Sans TC",monospace;letter-spacing:.18em;color:#fff;text-shadow:0 0 18px #000,0 0 5px #000;opacity:0;transition:opacity .5s;border-left:3px solid #ffd98a;padding-left:14px'; s.style.cssText = 'position:absolute;right:3vw;bottom:3.5vh;font:11px "Space Mono","Noto Sans TC",monospace;color:rgba(220,235,250,.55);text-decoration:none;opacity:0;transition:opacity .5s'; $('#b-root').appendChild(d); return { a, b, c, s }; })();
function dirBars(on) { barsEl.a.style.transform = on ? 'none' : 'translateY(-101%)'; barsEl.b.style.transform = on ? 'none' : 'translateY(101%)'; barsEl.s.style.opacity = on ? 1 : 0; if (!on) barsEl.c.style.opacity = 0; }
DIR.play = function (shots_, o) { if (!shots_.length) return false; DIR.opt = o || {}; DIR.q = shots_.slice(); DIR.on = true; DIR.hud = !document.body.classList.contains('hud-off'); hudShow(false); if (DIR.opt.bars !== false) { barsEl.s.textContent = DIR_STR[G.lang][3]; dirBars(true); } dirNext(); return true; };
function dirNext() { DIR.s = DIR.q.shift() || null; DIR.t = 0; if (!DIR.s) { DIR.end(); return; } DIR.first = true; const n = DIR.s.name; barsEl.c.style.opacity = 0; if (n) setTimeout(() => { if (DIR.on) { barsEl.c.textContent = n; barsEl.c.style.opacity = 1; } }, 350); }
DIR.end = function () { if (!DIR.on) return; DIR.on = false; DIR.s = null; DIR.q = []; DIR.last = G.t; dirBars(false); if (LAUNCH.on && LAUNCH.st0) { LAUNCH.st0.hidden = true; setVeil('#000', 1, 0); setTimeout(() => setVeil('#000', 0, 1.1), 60); } if (DIR.opt.hud !== false && DIR.hud) hudShow(true); chaseInit = false; fovCur = FOV; const f = DIR.opt.done; DIR.opt = {}; if (f) f(); };
/* 目標：艦艇物件或固定點 */
const dirPos = (T_, o) => o.set(T_.x, T_.y, T_.z), _dz = new THREE.Vector3(), _dx = new THREE.Vector3(), _dy = new THREE.Vector3(), _dp = new THREE.Vector3(), _dl = new THREE.Vector3(), _dc = new THREE.Vector3();
function dirBasis(T_) { if (T_.h != null) { FWD(T_, _dz); } else _dz.set(0, 0, 1); _dy.set(0, 1, 0); _dx.crossVectors(_dy, _dz).normalize(); _dy.crossVectors(_dz, _dx); }
const dirLocal = (T_, v, o) => o.set(T_.x, T_.y, T_.z).addScaledVector(_dx, v[0]).addScaledVector(_dy, v[1]).addScaledVector(_dz, v[2]);
function directorCamera(dt) {
  if (PHOTO.on) { photoCamera(dt); return true; } if (!DIR.on || !DIR.s) return false; const s = DIR.s; DIR.t += dt; if (LAUNCH.on && LAUNCH.st0) LAUNCH.st0.hidden = false;   // 機庫開場前空間站原本是藏起來的
  const u = clamp(DIR.t / s.dur, 0, 1), e = s.ease === false ? u : u * u * (3 - 2 * u) * .55 + u * .45, T_ = s.at; dirBasis(T_);
  if (s.type === 'orbit') { const az = (s.az || 0) + (s.sweep || .4) * e, d = lerp(s.d0, s.d1 == null ? s.d0 : s.d1, e), el = lerp(s.el0 == null ? .25 : s.el0, s.el1 == null ? (s.el0 == null ? .25 : s.el0) : s.el1, e); dirPos(T_, _dc); _dp.set(_dc.x + Math.sin(az) * Math.cos(el) * d, _dc.y + Math.sin(el) * d, _dc.z + Math.cos(az) * Math.cos(el) * d); _dl.copy(_dc); if (s.look) { dirLocal(T_, s.look, _dl); } }
  else { const a = s.from, b = s.to || a; dirLocal(T_, [lerp(a[0], b[0], e), lerp(a[1], b[1], e), lerp(a[2], b[2], e)], _dp); const la = s.look || [0, 0, 0], lb = s.look1 || la; if (s.lookAt) dirPos(s.lookAt, _dl); else dirLocal(T_, [lerp(la[0], lb[0], e), lerp(la[1], lb[1], e), lerp(la[2], lb[2], e)], _dl); }
  // 安全：離開任何大艦的艦體
  for (const list of [allies, enemies]) for (const o of list) { if (o.dead || o.hidden || o.d.hp <= 1000) continue; const dx = _dp.x - o.x, dy = _dp.y - o.y, dz = _dp.z - o.z, dd = dx * dx + dy * dy + dz * dz; if (dd > o.rad * o.rad * 1.7) continue; if (o === moonShip) { const m = o.rad * 1.04, q = Math.sqrt(dd) || 1; if (q < m) _dp.set(o.x + dx / q * m, o.y + dy / q * m, o.z + dz / q * m); } else for (let i = 0; i < 6 && inHull(o, _dp.x, _dp.y, _dp.z, 22); i++) _dp.y += o.rad * .12 + 12; }
  const k = DIR.first ? 1 : 1 - Math.exp(-dt * (s.stiff || 9)); DIR.first = false; DIR.p.lerp(_dp, k); DIR.l.lerp(_dl, k); if (k === 1) { DIR.p.copy(_dp); DIR.l.copy(_dl); }
  const hh = (s.hand == null ? .6 : s.hand) * POV.shakeK, D = DIR.p.distanceTo(DIR.l), t = POV.t += dt, sh = Math.min(1.5, cam.shake) * POV.shakeK; camera.position.copy(DIR.p); camera.up.set(Math.sin(s.roll || 0), Math.cos(s.roll || 0), 0); camera.lookAt(DIR.l.x + povNoise(t * 1.1, 1) * D * .0045 * hh + povNoise(t * 19, 2) * D * .012 * sh, DIR.l.y + povNoise(t * 1.4, 4) * D * .0045 * hh + povNoise(t * 21, 5) * D * .012 * sh, DIR.l.z);
  DIR.fov = Array.isArray(s.fov) ? lerp(s.fov[0], s.fov[1], e) : s.fov || 46; if (s.cut && fovCur !== DIR.fov) fovCur = DIR.fov; DIR.dof = s.dof == null ? .5 : s.dof; DIR.focus = D; if (u >= 1) dirNext(); return true;
}
/* ── 重點演出 ── */
const DIR_STR = { en: ['CINEMATICS', 'On', 'Off', '[Space] skip'], zh: ['電影演出', '開', '關', '[Space] 跳過'], ja: ['シネマ演出', 'オン', 'オフ', '[Space] スキップ'], ko: ['시네마틱', '켜기', '끄기', '[Space] 건너뛰기'] };
for (const l in DIR_STR) DIR_STR[l].forEach((t, i) => { STR[l]['cine' + i] = t; });
function clashOpening(done) {   // 會戰開場：艦身掠過 → 巡洋艦陣線 → 螺絲星 → 推向艦首
  const h = LAUNCH.home(), x = allies.find((s) => s.kind === 'xzd' && !s.dead), m = moonShip, c = allies.filter((s) => s.kind === 'cruis' || s.kind === 'ipc').sort((a, b) => Math.hypot(a.x - h.x, a.z - h.z) - Math.hypot(b.x - h.x, b.z - h.z))[2]; if (!h) { if (done) done(); return; }
  const list = [{ type: 'flyby', at: h, dur: 3.6, from: [-430, 230, -900], to: [-250, 120, 260], look: [60, 20, 500], look1: [30, -10, 1500], fov: [38, 46], roll: .05, name: 'HERTA SPACE STATION', dof: .3 }];
  if (c) list.push({ type: 'dolly', at: c, dur: 2.9, from: [150, 46, -330], to: [118, 34, -150], look: [0, 6, 900], fov: 40, roll: -.04, name: c.kind === 'ipc' ? 'IPC BATTLE LINE' : 'XIANZHOU BATTLE LINE', dof: .8 });
  if (m) list.push({ type: 'orbit', at: m, dur: 2.8, d0: m.rad * 2.5, d1: m.rad * 2.25, az: 2.2, sweep: .16, el0: .10, fov: 42, name: 'SCREWLLUM STAR', dof: 0 });
  list.push({ type: 'dolly', at: h, dur: 2.3, from: [-60, 120, 2300], to: [0, 30, 1180], look: [0, 0, 600], fov: [36, 30], dof: .2, stiff: 14 }); void x; DIR.play(list, { done });
}
function clashEnding(r, done) {
  const h = allies.find((a) => a.kind === 'hss' && !a.dead), at = h || CLASH.hssAt || { x: 0, y: TOMB_POS.y, z: 0 };
  if (r === 'win' && h) { const wing = allies.filter((s) => (s.kind === 'cruis' || s.kind === 'ipc') && !s.dead).slice(0, 1)[0], L = [{ type: 'orbit', at: h, dur: 4.6, d0: 2500, d1: 2900, az: 2.4, sweep: .55, el0: .12, el1: .30, fov: [44, 50], name: 'HERTA SPACE STATION' }]; if (wing) L.push({ type: 'flyby', at: wing, dur: 3.2, from: [120, 40, 420], to: [170, 60, -160], look: [0, 0, 60], look1: [0, 10, -20], fov: 42, dof: .8 }); L.push({ type: 'crane', at: h, dur: 4.4, from: [900, 260, 2100], to: [1500, 1200, 3600], look: [0, 0, 300], fov: [46, 54], dof: 0 }); return DIR.play(L, { done, hud: false }); }
  return DIR.play([{ type: 'orbit', at, dur: 4.2, d0: 1700, d1: 2300, az: .8, sweep: .35, el0: .16, fov: 46, hand: 1.6 }, { type: 'orbit', at, dur: 5.0, d0: 2700, d1: 5200, az: 2.6, sweep: .30, el0: .30, el1: .52, fov: [48, 56], hand: 1 }], { done, hud: false });
}
/* 大艦擊沉：指揮官給 3 秒特寫（冷卻 45 秒、可關）；飛行員與砲手親手擊沉時改為短暫慢動作，不動鏡頭 */
function dirKill(s, byPlayer) {
  if (!DIR.pref || G.doom > 0 || (G.mode === 'clash' && CLASH.result) || DIR.on || PHOTO.on || typeof BENCH !== 'undefined' && BENCH.on) return; if (byPlayer && G.role !== 'commander') { DIR.slow = .32; DIR.slowT = 1.15; return; }
  if (G.role !== 'commander' || G.t - DIR.last < 45 || G.t < 25 || s.rad < 160 || drag.on || (Math.hypot(s.x - cc.tx, s.z - cc.tz) > 9000 && s.d.cls !== 'cap')) return; const at = { x: s.x, y: s.y, z: s.z, h: s.h, p: s.p, rad: s.rad }, a = Math.random() * TAU; DIR.play([{ type: 'orbit', at, dur: 3.1, d0: s.rad * 4.2 + 160, d1: s.rad * 5.4 + 200, az: a, sweep: .5, el0: .12, el1: .24, fov: [36, 42], hand: 1.4, dof: .6 }], { bars: true });
}
function dirTime(dt, real) { if (DIR.slowT > 0) { DIR.slowT -= real; const k = DIR.slowT < .35 ? lerp(1, DIR.slow, clamp(DIR.slowT / .35, 0, 1)) : DIR.slow; return dt * k; } return dt; }
/* ── 拍照模式（F2）：時間停住，自由移動鏡頭 ── */
const PHOTO = { on: false, y: 0, p: 0, r: 0, fov: 50, pos: new THREE.Vector3(), v: new THREE.Vector3(), shipHid: null };
const PHOTO_STR = { en: 'PHOTO · WASD move · R/F up/down · Shift fast · Q/E roll · Wheel zoom · [Enter] save PNG · [H] hide help · [F2] exit', zh: '拍照模式・WASD 移動・R/F 升降・Shift 加速・Q/E 傾斜・滾輪變焦・[Enter] 存 PNG・[H] 隱藏說明・[F2] 離開', ja: '撮影モード · WASD 移動 · R/F 上下 · Shift 高速 · Q/E 傾き · ホイール ズーム · [Enter] PNG保存 · [H] 説明を隠す · [F2] 終了', ko: '촬영 모드 · WASD 이동 · R/F 상하 · Shift 빠르게 · Q/E 기울기 · 휠 줌 · [Enter] PNG 저장 · [H] 도움말 숨기기 · [F2] 종료' };
const photoEl = document.createElement('div'); photoEl.style.cssText = 'position:absolute;left:0;right:0;bottom:14px;text-align:center;font:12px "Space Mono","Noto Sans TC",monospace;color:rgba(230,240,250,.8);text-shadow:0 0 6px #000;z-index:21;pointer-events:none;display:none'; $('#b-root').appendChild(photoEl);
function photoToggle() {
  if (!G.started || G.paused || DYING.on) return; if (DIR.on) DIR.end(); PHOTO.on = !PHOTO.on; photoEl.style.display = PHOTO.on ? '' : 'none'; if (PHOTO.on) { photoEl.textContent = PHOTO_STR[G.lang]; PHOTO.pos.copy(camera.position); const e = new THREE.Euler().setFromQuaternion(camera.quaternion, 'YXZ'); PHOTO.y = e.y; PHOTO.p = e.x; PHOTO.r = 0; PHOTO.fov = camera.fov; PHOTO.hud = !document.body.classList.contains('hud-off'); hudShow(false); if (player.ship) { PHOTO.shipHid = player.ship.hidden; if (!LAUNCH.on) player.ship.hidden = false; } FPVAudio.suspend(true); cv.requestPointerLock && cv.requestPointerLock(); } else { if (PHOTO.hud) hudShow(true); if (player.ship && PHOTO.shipHid != null) player.ship.hidden = PHOTO.shipHid; FPVAudio.suspend(false); chaseInit = false; if (G.role === 'commander' && document.exitPointerLock) document.exitPointerLock(); }
}
function photoCamera(dt) {
  const k = input.keys, P_ = PHOTO; if (k.KeyQ) P_.r += dt * .5; if (k.KeyE) P_.r -= dt * .5; camera.quaternion.setFromEuler(new THREE.Euler(P_.p, P_.y, P_.r, 'YXZ')); V.set((k.KeyD ? 1 : 0) - (k.KeyA ? 1 : 0), (k.KeyR ? 1 : 0) - (k.KeyF ? 1 : 0), (k.KeyS ? 1 : 0) - (k.KeyW ? 1 : 0)).multiplyScalar(k.ShiftLeft ? 1400 : 130).applyQuaternion(camera.quaternion); P_.v.lerp(V, Math.min(1, dt * 6)); P_.pos.addScaledVector(P_.v, dt); camera.position.copy(P_.pos);
}
function photoSave() { __frameOnce(); cv.toBlob((b) => { if (!b) return; const a = document.createElement('a'); a.href = URL.createObjectURL(b); a.download = 'space-war-' + new Date().toISOString().replace(/[:.]/g, '-').slice(0, 19) + '.png'; a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 4000); FPVAudio.lock(true); }, 'image/png'); }
addEventListener('keydown', (e) => { if (e.code === 'F2') { e.preventDefault(); photoToggle(); return; } if (PHOTO.on) { if (e.code === 'Enter') photoSave(); if (e.code === 'KeyH') photoEl.style.display = photoEl.style.display ? '' : 'none'; if (e.code === 'Escape') photoToggle(); } if (DIR.on && (e.code === 'Space' || e.code === 'Enter')) { e.preventDefault(); DIR.q = []; DIR.end(); } }, true);
addEventListener('mousemove', (e) => { if (PHOTO.on && document.pointerLockElement === cv) { const k = .0022 * PHOTO.fov / 60; PHOTO.y -= e.movementX * k; PHOTO.p = clamp(PHOTO.p - e.movementY * k, -1.55, 1.55); input.mx = input.my = 0; } });
cv.addEventListener('wheel', (e) => { if (PHOTO.on) { e.preventDefault(); e.stopImmediatePropagation(); PHOTO.fov = clamp(PHOTO.fov * Math.exp(e.deltaY * .001), 8, 100); } }, { passive: false, capture: true });
for (const [l, t] of [['en', '<b>F2</b> photo mode'], ['zh', '<b>F2</b> 拍照模式'], ['ja', '<b>F2</b> 撮影モード'], ['ko', '<b>F2</b> 촬영 모드']]) { STR[l].keysPilot.push(t); STR[l].keysCmd.push(t); if (STR[l].keysGunner) STR[l].keysGunner.push(t); }
