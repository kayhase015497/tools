/* sw-flak.js — v3 build 57：艦艇防空彈幕
 *
 * 舊版每艘艦每 0.35 秒打一發、每一發隨機換目標，看不出在追誰。現在每艘艦有 2～10 座砲塔，各自咬住一架敵機連發掃射：
 * 目標死亡或飛出射程才換人。
 * 曳光彈只活在顯示卡上（fx.beam 的移動光束），不佔碰撞計算；打 NPC 依命中率結算，打玩家則用真正的砲彈，躲得掉。 */
'use strict';
const FLAK = { N: { frig: 2, cruis: 5, ipc: 5, hss: 9, xzd: 10, moon: 9, awacs: 2, whale: 3 }, R: { frig: 1900, cruis: 2400, ipc: 2400, hss: 2800, xzd: 3000, moon: 5600, awacs: 2000, whale: 2000 }, dmg: { a: 26, e: 17 }, p: { a: .036, e: .056 }, MAX: 66, vis: [], gap: .024, tok: 0, tT: -1, shown: 0, kills: 0 };
const flakK = () => [.40, .65, 1, 1.35][TIER] * (GOV.lodK || 1);
const _fg = new THREE.Vector3(), _fa = new THREE.Vector3(), _fe = new THREE.Vector3(), _fs = { x: 0, y: 0, z: 0 };
function flakInit(s) {
  const n = FLAK.N[s.kind] || 2, L_ = []; for (let i = 0; i < n; i++) { const top = i % 2 ? -1 : 1, side = (i >> 1) % 2 ? -1 : 1; L_.push({ a: side * rnd(.35, .8), b: top * rnd(.55, .9), c: n < 3 ? rnd(-.5, .5) : lerp(-.75, .75, i / (n - 1)), tg: null, n: 0, k: 0, sk: 1, cd: rnd(0, 1.5), ph: rnd(0, 60), dx: 0, dy: 0, dz: 0, ox: 0, oy: 0, kt: 0, wx: 0, wy: 0, wz: 0, gx: 0, gy: 1, gz: 0 }); } return L_;
}
/* 最近的敵機清單（每 0.4 秒更新一次）；敵艦也會盯上玩家 */
function flakScan(s, foes, R) {
  const L_ = s.flC || (s.flC = []); L_.length = 0; for (let i = 0; i < foes.length; i++) { const e = foes[i]; if (e.dead || e.hidden && !e.isPlayer || e.d.cls !== 'fgt' || (e.isPlayer && (player.dead || LAUNCH.on || DYING.on))) continue; const dx = e.x - s.x, dy = e.y - s.y, dz = e.z - s.z, d = dx * dx + dy * dy + dz * dz; if (d > R * R) continue; let j = L_.length; if (j >= 7) { if (d >= L_[6][0]) continue; L_.pop(); j--; } while (j > 0 && L_[j - 1][0] > d) j--; L_.splice(j, 0, [d, e]); }
}
/* v3 build 60：砲塔像真的方陣快砲。砲口方向是有慣性的（帶阻尼的彈簧追著預判點，會甩過頭再拉回），每發沿「當下的砲口方向」直飛，
 * 高射速下先後射出的彈排起來就是一條甩動的弧線。沒打中的繼續飛出去、到遠處才淡掉；目標死了不停火，直接甩向下一架。 */
/* v3 build 62：同時看得見的彈鏈有上限（FLAK.MAX），艦隊再大畫面也不會被曳光淹沒；超過的砲塔照常結算命中，只是不畫 */
const flakSlot = (sec) => { const V_ = FLAK.vis; for (let i = V_.length - 1; i >= 0; i--) if (V_[i] < G.t || V_[i] > G.t + 9) V_.splice(i, 1); if (V_.length >= FLAK.MAX) return false; V_.push(G.t + sec); return true; };
const flakPick = (C, i) => { for (let k = 0; k < C.length; k++) { const e = C[((i / 2 | 0) + k) % C.length][1]; if (!e.dead) return e; } return null; };
function flakStep(s, foes, dt) {
  const F = s.flak || (s.flak = flakInit(s)), few = foes.length < 5, R = (FLAK.R[s.kind] || 1800) + (s.kind === 'moon' ? 0 : s.rad * .5) + (few ? 7000 : 0), side = s.side, mop = few ? 9 : 1;   // 只剩幾架時加大射程與命中，不拖戲
  if ((s.flT = (s.flT == null ? rnd(0, .4) : s.flT) - dt) <= 0) { s.flT = rnd(.34, .5); flakScan(s, foes, R); }
  if (FLAK.tT !== G.t) { FLAK.tok = Math.min(420, FLAK.tok + (G.t - FLAK.tT > 0 && G.t - FLAK.tT < .2 ? (G.t - FLAK.tT) * 10000 * flakK() : 0)); FLAK.tT = G.t; }
  const C = s.flC || [], fl = s.d.flak, gap = FLAK.gap * (s.kind === 'frig' ? 1.2 : 1); let hull = 0;
  for (let i = 0; i < F.length; i++) {
    const T_ = F[i]; T_.cd -= dt;
    for (let rep = 0; rep < 8 && T_.cd <= 0; rep++) {
      const late = Math.min(-T_.cd, .2); let e = T_.tg, fresh = false; if (e && (e.dead || (e.x - s.x) ** 2 + (e.y - s.y) ** 2 + (e.z - s.z) ** 2 > R * R * 1.2)) e = null;
      if (T_.n <= 0) {   // 新的一輪
        e = e || flakPick(C, i); if (!e) { T_.tg = null; T_.cd = rnd(.2, .5); break; } T_.n = 60 + (Math.random() * 75 | 0); T_.k = 0; fresh = true;
      } else if (!e) { e = flakPick(C, i); if (!e && T_.n > 16) T_.n = 16; }   // 打到一半目標沒了：甩向下一架；真的沒有就順著慣性把尾巴甩完
      T_.tg = e;
      if (!hull) { hull = hullSetup(s) ? 1 : 2; if (e && e.vx == null) e.vx = e.vy = e.vz = 0; }
      if (e) { if (e.vx == null) e.vx = e.vy = e.vz = 0; _fe.set(e.x - s.x, e.y - s.y, e.z - s.z); }
      if (fresh && hull === 1 && s.kind !== 'moon') { const B = _hb; T_.a = Math.abs(T_.a) * (_fe.dot(B.ex) < 0 ? -1 : 1); T_.b = Math.abs(T_.b) * (_fe.dot(B.ey) < 0 ? -1 : 1); }   // 由面向目標那一側的砲塔開火
      if (s.kind === 'moon') { if (fresh) { _fg.copy(_fe).normalize(); _fg.x += T_.a * .22; _fg.y += T_.b * .22; _fg.z += T_.c * .22; _fg.normalize(); T_.gx = _fg.x; T_.gy = _fg.y; T_.gz = _fg.z; } const q = s.rad * 1.01; _fg.set(s.x + T_.gx * q, s.y + T_.gy * q, s.z + T_.gz * q); }
      else if (hull === 1) { const B = _hb, a = T_.a * B.rx, b = T_.b * B.ry, c = T_.c * B.rz; _fg.set(s.x + B.ex.x * a + B.ey.x * b + B.ez.x * c, s.y + B.ex.y * a + B.ey.y * b + B.ez.y * c, s.z + B.ex.z * a + B.ey.z * b + B.ez.z * c); } else fleet.gunWorld(s, _fg);
      const bs = e && e.isPlayer ? fl.bs : fl.bs * 1.15; let dist = R, ang = 9;
      if (e) {
        leadPoint(gun2(_fg), e, bs, _fa); dist = _fa.distanceTo(_fg) || 1; _fe.subVectors(_fa, _fg).divideScalar(dist); const t = G.t, sl = Math.hypot(_fe.x, _fe.z) || 1, ux = -_fe.z / sl, uz = _fe.x / sl, j1 = Math.sin(t * 5.1 + T_.ph) * .016 + Math.sin(t * 2.3 + T_.ph * 3) * .014, j2 = Math.cos(t * 4.3 + T_.ph * 2) * .016;
        // 看彈著修正：每隔一陣子往旁邊猛甩一下，再收回目標身上
        if ((T_.kt -= gap) < 0) { T_.kt = rnd(.6, 1.6); const q = rnd(0, TAU), o = rnd(.22, .62); T_.ox = Math.cos(q) * o; T_.oy = Math.sin(q) * o; } const dk = Math.exp(-2.3 * gap); T_.ox *= dk; T_.oy *= dk;
        _fe.x += ux * (j1 + T_.ox); _fe.y += j2 + T_.oy; _fe.z += uz * (j1 + T_.ox); _fe.normalize();
        if (fresh) {   // 起手偏開 20～45 度再甩過去；同一架續打則從剛才停下的方向接著追
          const d0 = T_.dx * _fe.x + T_.dy * _fe.y + T_.dz * _fe.z; if (!(d0 > .55 && d0 < .995)) { const q = rnd(0, TAU), o = rnd(.35, .8), cx = Math.cos(q) * o, cy = Math.sin(q) * o; T_.dx = _fe.x + ux * cx; T_.dy = _fe.y + cy; T_.dz = _fe.z + uz * cx; const l = Math.hypot(T_.dx, T_.dy, T_.dz); T_.dx /= l; T_.dy /= l; T_.dz /= l; T_.wx = T_.wy = T_.wz = 0; }
          FPVAudio.fire(side === 'a' ? 'ally' : 'enemy', s.kind === 'moon' ? e : s);
        } else if (T_.k % 30 === 0) FPVAudio.fire(side === 'a' ? 'ally' : 'enemy', s.kind === 'moon' ? e : s);
        // 彈簧：角加速度 ∝ 偏差、帶阻尼（略微不足 → 會甩過頭）；最高約每秒 130 度
        let cx = T_.dy * _fe.z - T_.dz * _fe.y, cy = T_.dz * _fe.x - T_.dx * _fe.z, cz = T_.dx * _fe.y - T_.dy * _fe.x; const cl = Math.hypot(cx, cy, cz) || 1e-6; ang = Math.atan2(cl, T_.dx * _fe.x + T_.dy * _fe.y + T_.dz * _fe.z); const k = ang / cl * 34 * gap; ang += Math.abs(T_.ox) + Math.abs(T_.oy); const z = Math.exp(-4.4 * gap); T_.wx = T_.wx * z + cx * k; T_.wy = T_.wy * z + cy * k; T_.wz = T_.wz * z + cz * k; const wl = Math.hypot(T_.wx, T_.wy, T_.wz); if (wl > 2.8) { const q = 2.8 / wl; T_.wx *= q; T_.wy *= q; T_.wz *= q; }
      }
      { const x = T_.dx + (T_.wy * T_.dz - T_.wz * T_.dy) * gap, y = T_.dy + (T_.wz * T_.dx - T_.wx * T_.dz) * gap, z = T_.dz + (T_.wx * T_.dy - T_.wy * T_.dx) * gap, l = Math.hypot(x, y, z) || 1; T_.dx = x / l; T_.dy = y / l; T_.dz = z / l; }
      const sp = .0022, dx = T_.dx + rnd(-sp, sp), dy = T_.dy + rnd(-sp, sp), dz = T_.dz + rnd(-sp, sp), c = fl.col;
      if (e && e.isPlayer && T_.k % 10 === 9) { V2.set(dx, dy, dz).normalize(); fire(s, _fg.x, _fg.y, _fg.z, V2.x, V2.y, V2.z, fl.bs, fl.dmg, fl.w, fl.len, fl.col, 3.2); }
      else {
        const hit = e && !e.isPlayer && ang < (few ? .5 : .16) && Math.random() < FLAK.p[side] * mop * Math.max(1.05 - ang * 6, few ? .35 : 0) * clamp(1.35 - dist / R, few ? .4 : .25, 1), px = _fg.x + dx * dist * .6 - camera.position.x, py = _fg.y + dy * dist * .6 - camera.position.y, pz = _fg.z + dz * dist * .6 - camera.position.z, near = Math.min(px * px + py * py + pz * pz, (_fg.x - camera.position.x) ** 2 + (_fg.y - camera.position.y) ** 2 + (_fg.z - camera.position.z) ** 2);
        if (T_.k % 10 === 0) { const q = near < 5e6 ? 1 : near < 2.2e7 ? 2 : near < 1e8 ? 4 : 0; if (fresh) T_.sk = q && (e.isPlayer || flakSlot(T_.n * gap)) ? q : 0; else if (T_.sk && q && q < T_.sk) T_.sk = q; }   // 疏密整輪固定、只會變密，彈鏈不會忽有忽無
        if (T_.sk && T_.k % T_.sk === 0 && FLAK.tok >= 1) {
          FLAK.tok--; FLAK.shown++; const len = Math.max(20, bs * gap * T_.sk * .88), D = hit ? dist : clamp(dist * 1.8, 1500, 4200) * rnd(.96, 1.08), hot = T_.k % 6 === 0, m = clamp(2200 / Math.sqrt(near), .25, .8);   // 遠處壓暗：線寬有最小像素，整片艦群疊起來會過曝
          fx.beam(_fg.x, _fg.y, _fg.z, _fg.x + dx * D, _fg.y + dy * D, _fg.z + dz * D, { color: hot ? [2.1 * m, 1.4 * m, .6 * m] : [(c[0] * 1.6 + .2) * m, (c[1] * 1.6 + .2) * m, (c[2] * 1.6 + .2) * m], width: Math.max(.7, fl.w * .5), len, dur: D / bs, delay: -late, fade: !hit });
          if (T_.k % 3 === 0 && near < 1.7e7) fx.emit(_fg.x, _fg.y, _fg.z, 0, 0, 0, c[0] + .4, c[1] + .4, c[2] + .4, fl.w * 7, .06, 0, 1);
        }
        if (hit) { const tg = e, fly = dist / bs; if (T_.sk && near < 5e7) flakBurst(_fg.x + dx * dist, _fg.y + dy * dist, _fg.z + dz * dist, fly, c, near < 6e6); fx.later(fly, () => { if (tg.dead) return; const was = tg.hp; damage(tg, FLAK.dmg[side], tg.x, tg.y, tg.z, s); if (was > 0 && tg.dead) FLAK.kills++; if (Math.random() < .5) impact(tg.x, tg.y, tg.z, 2.2, fl.col); }); }
      }
      T_.n--; T_.k++; T_.cd += gap; if (T_.n <= 0) T_.cd = rnd(1.6, 4);
    }
    if (T_.cd < -.25) T_.cd = 0;
  }
}
/* 空炸：一閃、幾顆火星、近處再加一小團煙 */
function flakBurst(x, y, z, delay, c, close) {
  x += rnd(-9, 9); y += rnd(-9, 9); z += rnd(-9, 9); fx.later(delay, () => { fx.emit(x, y, z, 0, 0, 0, 1.8, 1.3, .7, rnd(26, 44), .16, 0, 1); fx.emit(x, y, z, 0, 0, 0, 1.5, .62, .18, rnd(12, 20), rnd(.35, .6), 0, 0, 1.4); const n = close ? 7 : 3; for (let i = 0; i < n; i++) fx.emit(x, y, z, rnd(-1, 1) * 46, rnd(-1, 1) * 46, rnd(-1, 1) * 46, 1.9, rnd(.8, 1.3), .35, rnd(.7, 1.3), rnd(.3, .7), 1.6); if (close && !G.lite && fx.smoke && Math.random() < .5) fx.smoke(x, y, z, 0, 0, 0, 7, 24, 1.6, [.20, .19, .20], .5, .5); });
}
