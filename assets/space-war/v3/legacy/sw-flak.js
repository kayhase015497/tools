/* sw-flak.js — v3 build 57：艦艇防空彈幕
 *
 * 舊版每艘艦每 0.35 秒打一發、每一發隨機換目標，看不出在追誰。現在每艘艦有 2～10 座砲塔，各自咬住一架敵機連發掃射：
 * 起頭偏很多，彈道一路掃到目標身上（準頭收斂），命中率也跟著提高；末端空中炸開。目標死亡或飛出射程才換人。
 * 曳光彈只活在顯示卡上（fx.beam 的移動光束），不佔碰撞計算；打 NPC 依命中率結算，打玩家則用真正的砲彈，躲得掉。 */
'use strict';
const FLAK = { N: { frig: 4, cruis: 9, ipc: 9, hss: 18, xzd: 20, moon: 18, awacs: 5, whale: 7 }, R: { frig: 1900, cruis: 2400, ipc: 2400, hss: 2800, xzd: 3000, moon: 5600, awacs: 2000, whale: 2000 }, dmg: { a: 26, e: 17 }, p: { a: .005, e: .024 }, gap: .055, tok: 0, tT: -1, shown: 0, kills: 0 };
const flakK = () => [.40, .65, 1, 1.35][TIER] * (GOV.lodK || 1);
const _fg = new THREE.Vector3(), _fa = new THREE.Vector3(), _fe = new THREE.Vector3(), _fs = { x: 0, y: 0, z: 0 };
function flakInit(s) {
  const n = FLAK.N[s.kind] || 2, L_ = []; for (let i = 0; i < n; i++) { const top = i % 2 ? -1 : 1, side = (i >> 1) % 2 ? -1 : 1; L_.push({ a: side * rnd(.35, .8), b: top * rnd(.55, .9), c: n < 3 ? rnd(-.5, .5) : lerp(-.75, .75, i / (n - 1)), tg: null, n: 0, m: 0, cd: rnd(0, 1.5), e: 0, ax: 0, ay: 0 }); } return L_;
}
/* 最近的敵機清單（每 0.4 秒更新一次）；敵艦也會盯上玩家 */
function flakScan(s, foes, R) {
  const L_ = s.flC || (s.flC = []); L_.length = 0; for (let i = 0; i < foes.length; i++) { const e = foes[i]; if (e.dead || e.hidden && !e.isPlayer || e.d.cls !== 'fgt' || (e.isPlayer && (player.dead || LAUNCH.on || DYING.on))) continue; const dx = e.x - s.x, dy = e.y - s.y, dz = e.z - s.z, d = dx * dx + dy * dy + dz * dz; if (d > R * R) continue; let j = L_.length; if (j >= 7) { if (d >= L_[6][0]) continue; L_.pop(); j--; } while (j > 0 && L_[j - 1][0] > d) j--; L_.splice(j, 0, [d, e]); }
}
function flakStep(s, foes, dt) {
  const F = s.flak || (s.flak = flakInit(s)), R = (FLAK.R[s.kind] || 1800) + (s.kind === 'moon' ? 0 : s.rad * .5) + (foes.length < 5 ? 3000 : 0), side = s.side, mop = foes.length < 5 ? 9 : 1;   // 只剩幾架時加大射程與命中，不拖戲
  if ((s.flT = (s.flT == null ? rnd(0, .4) : s.flT) - dt) <= 0) { s.flT = rnd(.34, .5); flakScan(s, foes, R); }
  if (FLAK.tT !== G.t) { FLAK.tok = Math.min(200, FLAK.tok + (G.t - FLAK.tT > 0 && G.t - FLAK.tT < .2 ? (G.t - FLAK.tT) * 6000 * flakK() : 0)); FLAK.tT = G.t; }
  const C = s.flC; let hull = 0; const fl = s.d.flak;
  for (let i = 0; i < F.length; i++) {
    const T_ = F[i]; T_.cd -= dt; if (T_.cd > 0) continue; let e = T_.tg;
    if (T_.n <= 0) {   // 新的一輪：繼續咬住原目標，丟失才換；兩座砲塔盯同一架，形成交叉火網
      if (e && (e.dead || (e.x - s.x) ** 2 + (e.y - s.y) ** 2 + (e.z - s.z) ** 2 > R * R * 1.15)) e = null; if (!e) { if (!C || !C.length) { T_.cd = rnd(.2, .5); T_.tg = null; continue; } e = C[(i / 3 | 0) % C.length][1]; T_.e = 1; } T_.tg = e; T_.n = T_.m = 12 + (Math.random() * 14 | 0); T_.e = Math.max(.42, T_.e); const q = rnd(0, TAU); T_.ax = Math.cos(q); T_.ay = Math.sin(q); FPVAudio.fire(side === 'a' ? 'ally' : 'enemy', s.kind === 'moon' ? e : s);
    }
    if (!e || e.dead) { T_.n = 0; T_.tg = null; T_.cd = rnd(.15, .5); continue; }
    if (!hull) hull = hullSetup(s) ? 1 : 2;
    if (s.kind === 'moon') { _fg.set(e.x - s.x, e.y - s.y, e.z - s.z).normalize(); _fg.x += T_.a * .22; _fg.y += T_.b * .22; _fg.z += T_.c * .22; _fg.normalize().multiplyScalar(s.rad * 1.01); _fg.x += s.x; _fg.y += s.y; _fg.z += s.z; }
    else if (hull === 1) { const B = _hb, a = T_.a * B.rx, b = T_.b * B.ry, c = T_.c * B.rz; _fg.set(s.x + B.ex.x * a + B.ey.x * b + B.ez.x * c, s.y + B.ex.y * a + B.ey.y * b + B.ez.y * c, s.z + B.ex.z * a + B.ey.z * b + B.ez.z * c); } else fleet.gunWorld(s, _fg);
    if (e.vx == null) e.vx = e.vy = e.vz = 0; const real = e.isPlayer && T_.n % 6 === 0, bs = real ? fl.bs : fl.bs * 1.9; leadPoint(gun2(_fg), e, bs, _fa); const dist = _fa.distanceTo(_fg); _fe.subVectors(_fa, _fg).divideScalar(dist || 1);
    // 準頭收斂：誤差沿一個方向從大到小，看起來就是火線「掃」到目標身上
    const err = T_.e * dist * .075 + 4, w = T_.n * .55; _fs.x = -_fe.z; _fs.z = _fe.x; const sl = Math.hypot(_fs.x, _fs.z) || 1, ux = _fs.x / sl, uz = _fs.z / sl, ex = err * (T_.ax + .35 * Math.sin(w)), ey = err * (T_.ay + .35 * Math.cos(w)); _fa.x += ux * ex; _fa.y += ey; _fa.z += uz * ex; T_.e *= .86;
    if (real) { V2.subVectors(_fa, _fg).normalize(); fire(s, _fg.x, _fg.y, _fg.z, V2.x, V2.y, V2.z, fl.bs, fl.dmg, fl.w, fl.len, fl.col, 2.2); }
    else {
      const near = Math.min((_fa.x - cam.x) ** 2 + (_fa.y - cam.y) ** 2 + (_fa.z - cam.z) ** 2, (_fg.x - cam.x) ** 2 + (_fg.y - cam.y) ** 2 + (_fg.z - cam.z) ** 2), fly = dist / bs, last = T_.n === 1;
      if (FLAK.tok >= 1 && near < 1.4e8 && (near < 1.6e7 || Math.random() < .45)) {
        FLAK.tok--; FLAK.shown++; const o = last || e.isPlayer ? 1 : 1.12, c = fl.col, hot = T_.n % 3 === 0; fx.beam(_fg.x, _fg.y, _fg.z, _fg.x + (_fa.x - _fg.x) * o, _fg.y + (_fa.y - _fg.y) * o, _fg.z + (_fa.z - _fg.z) * o, { color: hot ? [1.9, 1.25, .5] : [c[0] * 1.5 + .15, c[1] * 1.5 + .15, c[2] * 1.5 + .15], width: Math.max(.7, fl.w * .5), len: 40 + fl.len * .6, dur: fly * o + .04 });
        if (T_.n === T_.m) fx.emit(_fg.x, _fg.y, _fg.z, 0, 0, 0, c[0] + .4, c[1] + .4, c[2] + .4, fl.w * 9, .10, 0, 1);
        if ((last || T_.n % 4 === 0) && near < 5e7) flakBurst(_fa.x, _fa.y, _fa.z, fly, c, near < 6e6);
      }
      if (!e.isPlayer && Math.random() < FLAK.p[side] * mop * (1.15 - T_.e) * clamp(1.35 - dist / R, .25, 1)) { const tg = e; fx.later(fly, () => { if (tg.dead) return; const was = tg.hp; damage(tg, FLAK.dmg[side], tg.x, tg.y, tg.z, s); if (was > 0 && tg.dead) FLAK.kills++; if (Math.random() < .5) impact(tg.x, tg.y, tg.z, 2.2, fl.col); }); }
    }
    T_.n--; T_.cd = T_.n > 0 ? FLAK.gap * (s.kind === 'frig' ? 1.25 : 1) : rnd(.22, .70);
  }
}
/* 空炸：一閃、幾顆火星、近處再加一小團煙 */
function flakBurst(x, y, z, delay, c, close) {
  x += rnd(-9, 9); y += rnd(-9, 9); z += rnd(-9, 9); fx.later(delay, () => { fx.emit(x, y, z, 0, 0, 0, 1.8, 1.3, .7, rnd(26, 44), .16, 0, 1); fx.emit(x, y, z, 0, 0, 0, 1.5, .62, .18, rnd(12, 20), rnd(.35, .6), 0, 0, 1.4); const n = close ? 7 : 3; for (let i = 0; i < n; i++) fx.emit(x, y, z, rnd(-1, 1) * 46, rnd(-1, 1) * 46, rnd(-1, 1) * 46, 1.9, rnd(.8, 1.3), .35, rnd(.7, 1.3), rnd(.3, .7), 1.6); if (close && !G.lite && fx.smoke && Math.random() < .5) fx.smoke(x, y, z, 0, 0, 0, 7, 24, 1.6, [.20, .19, .20], .5, .5); });
}
