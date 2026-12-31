/* battle-sim.js — 模擬層：艦艇資料、AI、命令、預警機資料鏈、彈道與傷害、玩家飛行、角色切換、劇本導演
 *
 * 模擬層只保存純資料，畫面由 SWFleet／SWFx 負責；介面（HUD、輸入、字幕、無線電）在 battle-ui.js。
 * 與介面的接口：say(en, zh, warn)、radioSay(unit, category)、flash(a, blue)、setCenter(msg, on)、uiFlash(...)。
 */
'use strict';
const player = { ship: null, orig: null, q: new THREE.Quaternion(), pos: new THREE.Vector3(0, 80, 3400), vel: new THREE.Vector3(), w: new THREE.Vector3(),
  thr: 0.45, boost: false, energy: 100, heat: 100, shield: 300, shieldMax: 300, hull: 400, hullMax: 400, missiles: 8, mslT: 0, lastHit: -99, assist: true, invert: false,
  target: null, suggest: null, fireCd: 0, mslCd: 0, supCd: 0, dead: false, respawn: 0, kills: 0 };
const input = { keys: {}, mx: 0, my: 0, lmb: false, rmb: false };
let nameN = 0, ironDmg = 0, nextWave = 8, nextReinf = 25, nextLaunch = 6, reinfN = 0, lastAlloc = 0, allocN = 0;
const IRON_K = 1.4e6;
G.waveR = 0; G.impacted = false; G.flashed = false; G.fpEnd = false; G.awacsPending = 0; G.enemyHp = 1; G.enemyDmg = 1;
const TOMB_T = { x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0, rad: 700, hp: 1e9, hpMax: 1e9, dead: false, isTomb: true, d: { hp: 1e9, name: 'Irontomb', cls: 'cap' }, kind: 'tomb' };
const FWD = (s, out) => { const cp = Math.cos(s.p); return out.set(Math.sin(s.h) * cp, Math.sin(s.p), Math.cos(s.h) * cp); };

/* ═════════ 艦艇與生成 ═════════ */
function mkShip(kind, x, y, z, h, o) {
  const d = DEF[kind], s = Object.assign({ kind, d, side: d.side, hp: d.hp + (d.shield || 0), hpMax: d.hp + (d.shield || 0), x, y, z, h: h || 0, p: 0, roll: 0, sx: 1, ph: rnd(0, 100), thr: 0.6,
    scale: d.sc * (o && o.k ? o.k : 1), rad: d.rad * (o && o.k ? o.k : 1), vx: 0, vy: 0, vz: 0, cd: rnd(0, d.cd || 1), hx: x, hy: y, hz: z, tgt: null, mode: 0, mt: 0, id: ++nameN, cs: makeCallsign(kind), order: null, awTgt: null, sh: 0, shMax: 0, shT: -99,   /* 艦艇不再有能量護盾（原護盾值併入艦體血量） */ shDown: 0, shBreakT: -99, hits: [], dmgFx: rnd(0, 1) }, o || {});
  (d.side === 'a' ? allies : enemies).push(s); return s;
}
/* 聯軍集中在鐵墓的同一側對陣（球冠形立體分布：方位角 ±SIDE_AZ、俯仰各層錯開，不擺在同一平面）；敵軍自鐵墓外圍湧出 */
const SIDE_AZ = 1.0;
function ringPos(r, az, pitch) { return [TOMB_POS.x + r * Math.cos(pitch) * Math.sin(az), TOMB_POS.y + r * Math.sin(pitch), TOMB_POS.z + r * Math.cos(pitch) * Math.cos(az)]; }
/* v3 build 19：螺絲星——整個戰場只有一顆的星球級母艦（直徑約 7 公里）。原本三顆小月球合併成一顆，戰力一併併入 */
/* v3 build 89：軍團航母加裝反艦飛彈（使用者 2026-12-29 指定）。只打聯軍大艦、不打玩家與戰機；傷害從光束撥過來，總火力不變：
 * 原本 700／3.2 秒＝219／秒；現在 500／3.2 秒＋2×422／13.5 秒＝156＋63＝219／秒 */
DEF.whale.beam = Object.assign({}, DEF.whale.beam, { dmg: 500 }); DEF.whale.msl = { n: 2, dmg: 422, cd: 13.5, k: 1.25 };
Object.assign(DEF.moon, { sc: 206, rad: 3500, hp: 780000, shield: 150000, spd: 4, turn: 0.012, range: 9500, cd: 2.0, boom: 40, flakR: 5600,
  flak: { cd: 0.14, dmg: 100, w: 3.0, len: 90, bs: 1100, col: [0.35, 0.75, 1.0] }, beam: { cd: 2.4, n: 6, dmg: 1600, w: 30, col: [0.25, 0.6, 1.0] } });
const MOON_AT = [14000, -0.95, 0.08];   // 聯軍左後方（半徑、方位、仰角；以戰場中心計）
let moonShip = null;
/* 球體太大，一般的互相排斥不夠：戰機、玩家、大艦一律推到球殼外 */
function moonPush(o, pad) {
  const m = moonShip; if (!m || m.dead || o === m) return false;
  const dx = o.x - m.x, dy = o.y - m.y, dz = o.z - m.z, min = m.rad * 1.05 + pad, d2 = dx * dx + dy * dy + dz * dz; if (d2 >= min * min) return false;
  const d = Math.sqrt(d2) || 1, k = min / d; o.x = m.x + dx * k; o.y = m.y + dy * k; o.z = m.z + dz * k; return true;
}
function faceTomb(s) { const dx = TOMB_POS.x - s.x, dy = TOMB_POS.y - s.y, dz = TOMB_POS.z - s.z; s.h = Math.atan2(dx, dz); s.p = Math.atan2(dy, hyp(dx, dz)); }
function mkFighter(kind, x, y, z, h) { const s = mkShip(kind, x, y, z, h); s.spd = DEF[kind].spd * rnd(0.85, 1.1); s.vx = Math.sin(h) * s.spd; s.vz = Math.cos(h) * s.spd; if (kind === 'fly') { s.hp = s.hpMax = s.d.hp * G.enemyHp; } return s; }
function mkRing(kind, r, az, pitch, o) { const q = ringPos(r, az, pitch), s = isFgtKind(kind) ? mkFighter(kind, q[0], q[1], q[2], 0) : mkShip(kind, q[0], q[1], q[2], 0, o); faceTomb(s); if (kind === 'fgt') { FWD(s, V); s.vx = V.x * s.spd; s.vy = V.y * s.spd; s.vz = V.z * s.spd; } s.hx = s.x; s.hy = s.y; s.hz = s.z; return s; }
const FSC = () => G.fleetScale || 1;   // v2：艦隊規模倍率（F9 切換 ×1~×5；初始艦隊需重新開始才會套用，增援與敵軍波次即時生效）
const HSS_K = () => (G.mode === 'clash' ? 1 + Math.max(0, FSC() - 2) * .8 : 1);   // v3 build 66：會戰 3x 以上，敵軍照倍率全額出動（與 v2 相同），改由空間站的耐久跟著倍率提高；原本是減少敵軍，結果 3x 看起來跟 2x 一樣空
function spawnFleet() {
  const S = FSC();
  mkRing('hss', 8200, 0, 0.05, { cd: 1.5 });
  mkRing('xzd', 8900, 0.4, -0.06, { cd: 2 });   // 仙舟聯盟的無畏艦：比黑塔空間站更大，停在空間站側翼
  moonShip = SWARM.on ? null : mkRing('moon', MOON_AT[0], MOON_AT[1], MOON_AT[2]);   // 蟲群關卡不放螺絲星（使用者指定）
  for (let i = 0; i < 14 * S; i++) mkRing(i % 2 ? 'ipc' : 'cruis', rnd(5800, 8400), -SIDE_AZ + (i + 0.5) * (2 * SIDE_AZ / (14 * S)) + rnd(-0.1, 0.1), rnd(-0.7, 0.7));
  for (let i = 0; i < 24 * S; i++) mkRing('frig', rnd(5200, 9000), rnd(-SIDE_AZ, SIDE_AZ), rnd(-0.8, 0.8));
  // 戰機編隊跟著同陣營的巡洋艦：IPC 戰機跟 IPC 巡洋艦、仙舟星槎跟仙舟巡洋艦
  const hosts = allies.filter((s) => s.kind === 'cruis' || s.kind === 'ipc');
  for (let i = 0; i < 30 * S; i++) { const c = hosts[i % hosts.length], f = mkFighter(c.kind === 'ipc' ? 'ifgt' : 'fgt', c.x + rnd(-700, 700), c.y + rnd(-500, 500), c.z + rnd(-700, 700), 0); faceTomb(f); FWD(f, V); f.vx = V.x * f.spd; f.vy = V.y * f.spd; f.vz = V.z * f.spd; f.hx = f.x; f.hy = f.y; f.hz = f.z; }
  mkRing('awacs', 10800, 0.1, 0.15);
  // 玩家的初始戰機（指揮官模式下由 AI 駕駛）：HSS 旁
  const o = mkRing(Math.random() < 0.5 ? 'fgt' : 'ifgt', 7400, 0.25, 0.05); o.thr = 0.5; player.orig = player.ship = o; o.isOrig = true;
}
function halton(i, b) { let f = 1, r = 0; i = i + 1; while (i > 0) { f /= b; r += f * (i % b); i = Math.floor(i / b); } return r; }
/* 反物質軍團的「黑洞閃現」：虛空中先撕開一個黑色漩渦（深黑煙團＋紫色吸積環＋向內捲入的紫色火星與光束），約 0.6~0.9 秒後艦艇從中擠出，紫白閃光與衝擊環爆開 */
function voidIn(make, x, y, z, big) {
  const R = big ? 1500 : 360, T1 = big ? 0.95 : 0.6, nIn = big ? 46 : 9;
  for (let k = 0; k < (big ? 5 : 1); k++) fx.smoke(x + rnd(-0.08, 0.08) * R, y + rnd(-0.08, 0.08) * R, z + rnd(-0.08, 0.08) * R, 0, 0, 0, R * 0.12, R * rnd(0.55, 0.85), T1 + 0.55, [0.01, 0.0, 0.025], 0, 3.0);   // 黑洞本體
  fx.emit(x, y, z, 0, 0, 0, 0.7, 0.25, 1.0, R * (big ? 1.5 : 2.2), T1 + 0.1, 0, 2, 1.1);                                  // 紫色吸積環（外擴的環）
  if (big) fx.emit(x, y, z, 0, 0, 0, 0.5, 0.12, 0.9, R * 0.9, T1, 0, 0, 0.3);                               // 淡淡的紫色光暈（只有大型艦）
  for (let i = 0; i < nIn; i++) {                                                                           // 向內捲入的粒子：從球面朝中心加速收斂
    const a = rnd(0, TAU), u = rnd(-1, 1), c = Math.sqrt(1 - u * u), rr = R * rnd(1.1, 2.0), px = Math.cos(a) * c, py = u, pz = Math.sin(a) * c, life = T1 * rnd(0.65, 0.95), tw = 0.9;
    fx.emit(x + px * rr, y + py * rr, z + pz * rr, -px * rr / life + -pz * rr * tw / life, -py * rr / life, -pz * rr / life + px * rr * tw / life, 0.7, 0.3, 1.0, Math.max(2.5, R * 0.018), life, 0);
  }
  if (big) for (let i = 0; i < 10; i++) { const a = rnd(0, TAU), u = rnd(-1, 1), c = Math.sqrt(1 - u * u), L = R * rnd(2.2, 3.6); fx.beam(x + Math.cos(a) * c * L, y + u * L, z + Math.sin(a) * c * L, x, y, z, { color: [0.65, 0.25, 1], width: R * 0.012, dur: T1 * 0.9, len: L * 0.4 }); }   // 光束匯聚
  G.voidN = (G.voidN || 0) + 1;
  fx.later(T1, () => {
    G.voidN--; const s = make(); if (!s) return;
    fx.emit(x, y, z, 0, 0, 0, 0.9, 0.7, 1, R * 1.6, 0.45, 0, 0, 1.3);                                      // 紫白閃光
    fx.emit(x, y, z, 0, 0, 0, 0.75, 0.3, 1, R * 2.2, 0.7, 0, 2, 5.5);                                       // 衝擊環
    if (fx.fire) fx.fire(x, y, z, 0, 0, 0, R * 0.2, R * 0.9, 0.5, [0.7, 0.25, 1.0], 0, 0.9);
    if (big) { boomLight(x, y, z, 5, [0.7, 0.35, 1]); } else if (Math.random() < 0.2) boomLight(x, y, z, 1.2, [0.7, 0.35, 1]);
    for (let i = 0; i < (big ? 18 : 3); i++) { const a = rnd(0, TAU), u = rnd(-1, 1), c = Math.sqrt(1 - u * u), sp = R * rnd(0.6, 1.8); fx.emit(x, y, z, Math.cos(a) * c * sp, u * sp, Math.sin(a) * c * sp, 0.75, 0.4, 1, Math.max(2, R * 0.015), rnd(0.4, 0.9), 1.5); }
  });
}
function spawnWave() {
  if (SWARM.on) return;
  G.wave++;
  const w = G.wave, S = FSC(), nW = Math.round((Math.min(2 + Math.floor(w / 2), 8) + (G.mode === 'free' ? Math.min(4, Math.floor(w / 3)) : 0)) * (1 + (S - 1) * 0.8)), nF = Math.round((Math.min(14 + w * 4, 70) + (G.mode === 'free' ? Math.min(30, w * 2) : 0)) * S);
  const cm = G.mode === 'clash' ? CLASH_BAL.count : 1;
  const live = enemies.filter((e) => e.kind === 'whale').length, liveF = enemies.length - live;
  // v2：敵軍增援均勻分布在「鐵墓與聯軍陣線之間」的整個正面空間，Halton 序列（低差異點）保證不會擠成一團，高度（Y 軸）從 -0.85 到 +0.85 弧度都用上
  const off = (Math.random() * 1000) | 0, hss0 = allies.find((a) => a.kind === 'hss' && !a.dead), fx0 = hss0 ? hss0.x : 0, fy0 = hss0 ? hss0.y : TOMB_POS.y, fz0 = hss0 ? hss0.z : TOMB_POS.z + 8200;
  const spot = (i, r0, r1) => {
    const az = -1.2 + 2.4 * halton(off + i, 2), pit = -0.85 + 1.7 * halton(off + i, 3), r = r0 + (r1 - r0) * halton(off + i, 5), q = ringPos(r, az, pit);
    return { x: q[0], y: q[1], z: q[2], h: Math.atan2(fx0 - q[0], fz0 - q[2]) };
  };
  const nWmax = (G.mode === 'free' ? 22 : 16) * (1 + (S - 1) * 0.8) * cm, nFmax = (G.mode === 'free' ? 140 : 110) * S * cm;
  for (let i = 0; i < Math.round(nW * cm) && live + i < nWmax; i++) { const q = spot(i, 3400, 7600); voidIn(() => { const s = mkShip('whale', q.x, q.y, q.z, q.h, { k: rnd(0.8, 1.5) }); s.hp = s.hpMax = s.d.hp * (s.scale / s.d.sc) * G.enemyHp; return s; }, q.x, q.y, q.z, true); }
  for (let i = 0; i < Math.round(nF * cm) && liveF + i < nFmax; i++) { const q = spot(i + 500, 3200, 7800); voidIn(() => { const s = mkFighter('fly', q.x, q.y, q.z, q.h); s.mode = 0; return s; }, q.x, q.y, q.z, false); }
  if (w > 2) themeRally(3);
  say('Antimatter Legion wave ' + w + ' tearing through the void', '反物質軍團第 ' + w + ' 波撕裂虛空而來', true);
}
function cnt(k) { let n = 0; for (let i = 0; i < allies.length; i++) if (allies[i].kind === k && !allies[i].dead) n++; return n; }
/* 折躍進場：一道白線自後方高速劃過，到達處閃光爆開，艦艇才現身（類似星戰的超光速躍出） */
function warpIn(make, x, y, z, big) {
  V.set(x - TOMB_POS.x, y - TOMB_POS.y, z - TOMB_POS.z).normalize();   // 從背離鐵墓的後方來
  const dx = V.x, dy = V.y, dz = V.z;
  const L = big ? 9000 : 6000, sx = x + dx * L, sy = y + dy * L + rnd(-300, 300), sz = z + dz * L, dur = big ? 0.55 : 0.4;
  fx.beam(sx, sy, sz, x, y, z, { color: [0.75, 0.88, 1], width: big ? 26 : 9, dur, len: L * 0.7 });
  fx.beam(sx, sy, sz, x, y, z, { color: [1, 1, 1], width: big ? 9 : 3, dur, len: L * 0.5 });
  fx.later(dur * 0.85, () => {
    const s = make(); if (!s) return;
    const R = big ? 2600 : 700;
    fx.emit(x, y, z, 0, 0, 0, 1, 1, 1, R * 2.4, 0.6, 0, 0, 1.4);                          // 躍出的白閃
    fx.emit(x, y, z, 0, 0, 0, 0.6, 0.8, 1, R * 1.1, 0.5, 0, 1);
    fx.emit(x, y, z, 0, 0, 0, 0.7, 0.85, 1, R * 0.6, 0.7, 0, 2, 7);                         // 擴散的衝擊環
    boomLight(x, y, z, big ? 6 : 2, [0.7, 0.85, 1]);
    if (big) FPVAudio.respawn();
    s.vx = -dx * s.d.spd * 2.5; s.vy = -dy * s.d.spd * 2.5; s.vz = -dz * s.d.spd * 2.5;   // 帶著衝勢滑入，再減速
    s.boostUntil = G.t + 15;
  });
}
/* 增援的集結點：就近挑一艘螺絲咕姆行星艦或黑塔空間站，在它周圍待命；折躍落點在它的後方（背離鐵墓） */
function rallyPoint(kind) {
  if (G.mode === 'clash') {   // v3 build 97（使用者 2026-12-31 指定）：會戰的增援直接折躍到黑塔空間站或仙舟無畏級身邊，抵達就能參戰
    const A = allies.filter((a) => !a.dead && (a.kind === 'hss' || a.kind === 'xzd'));
    if (A.length) { const t = A[(Math.random() * A.length) | 0], r = t.rad * 1.35 + (isFgtKind(kind) ? rnd(300, 900) : rnd(500, 1300)), u = rnd(-0.45, 0.45), a = rnd(0, TAU), c = Math.sqrt(1 - u * u), q = [t.x + Math.cos(a) * c * r, t.y + u * r, t.z + Math.sin(a) * c * r]; return { home: q, arrive: q }; }
  }
  const anchors = allies.filter((a) => !a.dead && (a.kind === 'moon' || a.kind === 'hss'));
  if (!anchors.length) { const q = ringPos(rnd(6000, 8000), rnd(-SIDE_AZ, SIDE_AZ), rnd(-0.5, 0.5)); return { home: q, arrive: ringPos(12000, rnd(-SIDE_AZ, SIDE_AZ), rnd(-0.4, 0.4)) }; }
  const t = anchors[(Math.random() * anchors.length) | 0], rr = t.rad * 1.3 + (isFgtKind(kind) ? rnd(300, 900) : rnd(500, 1500));
  const u = rnd(-0.5, 0.5), a = rnd(0, TAU), c = Math.sqrt(1 - u * u);
  const home = [t.x + Math.cos(a) * c * rr, t.y + u * rr, t.z + Math.sin(a) * c * rr];
  V.set(t.x - TOMB_POS.x, t.y - TOMB_POS.y, t.z - TOMB_POS.z).normalize();
  const back = t.rad + rnd(2800, 4200);
  return { home, arrive: [t.x + V.x * back + rnd(-600, 600), t.y + V.y * back + rnd(-600, 600), t.z + V.z * back + rnd(-600, 600)] };
}
function reinforce() {
  reinfN++; const S = FSC();
  const edge = (kind, big) => {
    const rp = rallyPoint(kind), q = rp.arrive, h = rp.home;
    warpIn(() => { const s = mkShip(kind, q[0], q[1], q[2], 0); faceTomb(s); s.hx = h[0]; s.hy = h[1]; s.hz = h[2]; s.rally = G.t + 30; return s; }, q[0], q[1], q[2], big);
  };
  if (reinfN % 2 === 0 && cnt('cruis') + cnt('ipc') < 30 * S) { for (let k = 0; k < S; k++) { edge('cruis', true); edge('ipc', true); } G.mode === 'clash' ? say('Cruiser squadron warping in beside the flagships', '巡洋艦中隊折躍至旗艦身旁', false) : say('Cruiser squadron warping in, rallying to the Screwllum fleet and the station', '巡洋艦中隊折躍進場，向螺絲咕姆與空間站靠攏', false); }
  if (cnt('frig') < 46 * S) { for (let k = 0; k < 3 * S; k++) edge('frig', false); say('Alliance reinforcements warping in', '聯軍增援折躍抵達', false); }
  if (reinfN % 2 === 1 && allies.filter((u) => isFgtKind(u.kind) && !u.dead && !u.isPlayer).length < 56 * S) {   // 戰機中隊：星槎飛向仙舟巡洋艦、IPC 戰機飛向 IPC 巡洋艦
    for (const fk of ['fgt', 'ifgt']) {
      const rp = (G.mode !== 'clash' && escortPoint(fk === 'ifgt' ? 'ipc' : 'cruis')) || rallyPoint('fgt');
      for (let k = 0; k < 3 * S; k++) { const q = [rp.arrive[0] + rnd(-500, 500), rp.arrive[1] + rnd(-400, 400), rp.arrive[2] + rnd(-500, 500)]; warpIn(() => { const f = mkFighter(fk, q[0], q[1], q[2], 0); faceTomb(f); FWD(f, V3); f.vx = V3.x * f.spd * 2.5; f.vy = V3.y * f.spd * 2.5; f.vz = V3.z * f.spd * 2.5; f.thr = 0.8; f.hx = rp.home[0]; f.hy = rp.home[1]; f.hz = rp.home[2]; return f; }, q[0], q[1], q[2], false); }
    }
    say('Fighter wing warping in', '戰機中隊折躍進場', false);
  }
}
/* 艦載機的集結點：挑一艘存活的指定種類巡洋艦，折躍落點在它的後方（背離鐵墓），待命點在它周圍 */
function escortPoint(hostKind) {
  const hs = allies.filter((a) => !a.dead && a.kind === hostKind); if (!hs.length) return null;
  const t = hs[(Math.random() * hs.length) | 0], rr = t.rad * 2.2 + rnd(200, 600), u = rnd(-0.5, 0.5), a = rnd(0, TAU), c = Math.sqrt(1 - u * u);
  const home = [t.x + Math.cos(a) * c * rr, t.y + u * rr, t.z + Math.sin(a) * c * rr];
  V.set(t.x - TOMB_POS.x, t.y - TOMB_POS.y, t.z - TOMB_POS.z).normalize(); const back = t.rad + rnd(2200, 3200);
  return { home, arrive: [t.x + V.x * back + rnd(-500, 500), t.y + V.y * back + rnd(-500, 500), t.z + V.z * back + rnd(-500, 500)] };
}
function launchFighters() {   // 從 HSS 機庫起飛的戰機：聯軍的空中戰力持續補充
  const live = allies.filter((s) => isFgtKind(s.kind) && !s.dead && !s.isPlayer).length, hss = allies.find((s) => s.kind === 'hss' && !s.dead);
  if (!hss || live >= 36 * FSC()) return;
  // v3 build 39：從艦首的三條航道彈射出擊（數量不變，間隔 0.35 秒）
  [-29, 0, 29].forEach((x, k) => fx.later(k * 0.35, () => { if (hss.dead || (x === 0 && LAUNCH.on)) x = 12; if (!hss.dead) railFighter(hss, x, 5, Math.random() < 0.5 ? 'fgt' : 'ifgt'); }));
}

/* ═════════ 彈道、傷害、爆炸 ═════════ */
function fire(src, ox, oy, oz, dx, dy, dz, spd, dmg, w, len, col, life) {
  DBG.fired[src.kind] = (DBG.fired[src.kind] || 0) + 1;
  shots.push({ x: ox, y: oy, z: oz, vx: dx * spd, vy: dy * spd, vz: dz * spd, life: life || 3, dmg: src.side === 'e' ? dmg * G.enemyDmg : dmg, side: src.side, w, len, col, src, spd });
}
function impact(x, y, z, big, col) {
  if (!fx) return; const c = col || [1, 0.8, 0.5]; const dc = hyp(x - camera.position.x, y - camera.position.y, z - camera.position.z);
  if (dc < 1400) for (let i = 0; i < 5; i++) { const sp = rnd(18, 60) * (1 + big * .1); fx.emit(x, y, z, rnd(-1, 1) * sp, rnd(-1, 1) * sp, rnd(-1, 1) * sp, 1.6, rnd(.8, 1.2), rnd(.3, .6), rnd(.5, 1.1), rnd(.3, .9), 1.1); }   // 近處看得到的裝甲碎屑
  fx.emit(x, y, z, 0, 0, 0, 1, 0.95, 0.85, big * 5, 0.09, 0, 0, 1.3);                      // 命中瞬間的亮閃
  fx.emit(x, y, z, 0, 0, 0, c[0], c[1], c[2], big * 14, 0.18, 0, 1);
  const n = 6 + Math.min(10, Math.floor(big));
  for (let i = 0; i < n; i++) { const sp = rnd(0.5, 1) * big * 9; fx.emit(x, y, z, rnd(-1, 1) * sp, rnd(-1, 1) * sp, rnd(-1, 1) * sp, i % 3 ? c[0] : 1, i % 3 ? c[1] : 0.7, i % 3 ? c[2] : 0.3, big * rnd(0.5, 1.1), rnd(0.25, 0.8), 1.4); }
  if (fx.fire && big >= 2) fx.fire(x, y, z, rnd(-1, 1) * big, rnd(-1, 1) * big, rnd(-1, 1) * big, big * 0.8, big * 2.2, 0.35, [1, 0.55, 0.15], 2, 0.8);
}
/* 飛彈爆炸的濃煙：深色、緩慢翻騰擴散的煙團，從火球中心往外冒 */
function smokeCloud(x, y, z, R, n) {
  if (!fx || !fx.smoke) return;
  for (let i = 0; i < n; i++) {
    const a = rnd(0, TAU), u = rnd(-0.6, 1), c = Math.sqrt(1 - u * u), sp = R * rnd(0.12, 0.45), off = R * rnd(0, 0.5), dl = rnd(0.05, 0.6), black = i % 3 !== 0;   // 三分之二是濃黑煙，其餘帶火光的橘褐煙
    fx.later(dl, () => fx.smoke(x + Math.cos(a) * c * off, y + u * off, z + Math.sin(a) * c * off, Math.cos(a) * c * sp, u * sp + R * 0.06, Math.sin(a) * c * sp, R * rnd(0.6, 1.0), R * rnd(2.2, 3.8), rnd(4.5, 8.0), black ? [0.03, 0.02, 0.02] : [1.0, 0.5, 0.2], 0.5, black ? 1.6 : 1.25));
  }
}
/* 能量護盾：傷害先由護盾吸收；被擊中時記下命中點供護盾泡泡顯示漣漪，護盾歸零後 7 秒內無法恢復，之後閒置 5 秒開始回充 */
function shieldAbsorb(s, dmg, x, y, z) {
  const take = Math.min(s.sh, dmg); s.sh -= take; s.shT = G.t;
  s.hits.push({ x: x - s.x, y: y - s.y, z: z - s.z, t: G.t }); if (s.hits.length > 3) s.hits.shift();
  if (G.t - (s.shSnd || -9) > 0.32) { s.shSnd = G.t; FPVAudio.play('shield_hit', { pos: { x, y, z }, vol: 0.75, wet: 0.2 }); }
  if (s.sh <= 0.5) { s.sh = 0; s.shDown = G.t + 7; s.shBreakT = G.t; fx.emit(s.x, s.y, s.z, 0, 0, 0, 0.7, 0.85, 1, s.rad * 5, 0.5, 0, 0, 1.4); if (s.side === 'a' && G.doom === 0 && s.d.hp >= 8000) say(s.d.name + ' shields down', s.d.name + ' 護盾失效', true); }
  return dmg - take;
}
function stepShields(dt) {
  const f = (list) => { for (let i = 0; i < list.length; i++) { const s = list[i]; if (s.dead || !s.shMax || s.sh >= s.shMax) continue; if (G.t > s.shT + 5 && G.t > s.shDown) s.sh = Math.min(s.shMax, s.sh + s.shMax * 0.05 * dt); } };
  f(allies); f(enemies);
}
/* 艦體損傷：受損的主力艦冒煙、噴火花、起火，重傷時偶爾發生小型二次爆炸（艦體的焦黑與裂縫發光在 sw-fleet 的材質裡） */
/* v3 build 44：固定傷口（每艦 3 處），沿航跡拖出煙與火；只處理鏡頭附近最多 7 艘 */
let dmgFxT = 0;
function stepDamageFx(dt) {
  dmgFxT -= dt; if (dmgFxT > 0) return; const D = 0.11; dmgFxT = D; let n = 0; const c = camera.position;
  for (const list of [allies, enemies]) for (const s of list) {
    if (s.dead || s.hidden || s.d.hp < 2500 || s.kind === 'moon') continue; const dm = s.doomed ? 1 : 1 - s.hp / s.hpMax; if (dm < .32) continue; const dc = hyp(s.x - c.x, s.y - c.y, s.z - c.z); if (dc > 8000) continue; if (s.st && s.st.sites.length) continue; if (++n > 7) return;   // build 92：有結構缺口的船由 sw-struct.js 噴火冒煙，這裡不再重複噴一份
    if (!s.wounds || !s.wounds.length) { SWDamage.add(s, s.x + rnd(-1, 1) * s.rad, s.y + rnd(-.6, .8) * s.rad, s.z + rnd(-1, 1) * s.rad, SWDamage.sizeOf(s)); if (!s.wounds || !s.wounds.length) continue; }   // 腳本直接扣血、沒有命中點的情況
    if (!hullSetup(s)) continue; const B = _hb, k = clamp((dm - .32) / .6, 0, 1), nw = 1 + Math.floor(k * 2.4), e = s.side === 'e';
    for (let i = 0; i < nw && i < s.wounds.length; i++) { const w = SWDamage.world(s, s.wounds[i]), x = w[0], y = w[1], z = w[2], r = Math.min(60, s.rad * .16) * (.6 + k * .7);
      const ox = w[3] * .7, oy = w[4] * .7, oz = w[5] * .7, f = dc > 4500 ? .4 : 1;
      if (Math.random() < .42 * f) fx.smoke(x, y, z, s.vx * .25 + ox * r * .5, s.vy * .25 + oy * r * .5, s.vz * .25 + oz * r * .5, r * .3, r * rnd(1.4, 2.4), rnd(2.4, 4.2), e ? [.32, .12, .5] : [.5, .2, .06], .5, .85);
      if (k > .22 && Math.random() < .55 * f) fx.boom(x, y, z, s.vx * .7 + ox * r * .6, s.vy * .7 + oy * r * .6, s.vz * .7 + oz * r * .6, r * rnd(.7, 1.15), rnd(.7, 1.1), e ? 1 : 0, 0, .9);
      if (Math.random() < .5 * f) for (let j = 0; j < 3; j++) fx.emit(x, y, z, ox * rnd(20, 70) + rnd(-20, 20), oy * rnd(20, 70) + rnd(-20, 20), oz * rnd(20, 70) + rnd(-20, 20), e ? .9 : 1.3, e ? .4 : .7, e ? 1.4 : .25, rnd(1.2, 2.6), rnd(.5, 1.3), 1.2);
      if (i === 0 && dm < .6 && Math.random() < .3 * f) fx.emit(x, y, z, ox * 60, oy * 60, oz * 60, .16, .18, .2, r * .9, .7, 1.4, 0, 1.8);   // 漏氣
    }
  }
}
/* 大艦瀕死：先是內部接連殉爆、燈光閃滅，最後才斷裂 */
function doomShip(s, src) {
  const L = clamp(s.rad / 260, .9, 3.2); s.doomed = true; s.hp = 1; s.doomT = G.t; s.doomL = L; const n = Math.round(3 + L * 2.4), e = s.side === 'e', U = clamp(s.scale * .3, 2, 10);
  for (let i = 0; i < n; i++) fx.later(L * Math.pow(i / n, .75), () => { if (s.dead || !hullSetup(s)) return; const B = _hb, a = rnd(-.6, .6) * B.rx, b = rnd(-.5, .7) * B.ry, c = rnd(-.85, .85) * B.rz, x = s.x + B.ex.x * a + B.ey.x * b + B.ez.x * c, y = s.y + B.ex.y * a + B.ey.y * b + B.ez.y * c, z = s.z + B.ex.z * a + B.ey.z * b + B.ez.z * c; SWDamage.add(s, x, y, z, SWDamage.sizeOf(s) * 1.25); if (SWStruct.has(s)) SWStruct.blast(s, x, y, z, s.x - x, s.y - y, s.z - z, rnd(14, 26)); fx.explode(x, y, z, 1.6 + L * .5, e, U * .55, hullOut(s, x, y, z)); boomLight(x, y, z, 1.6, e ? [.7, .4, 1] : [1, .6, .3]); FPVAudio.explode(4, { x, y, z }); });
  fx.later(L, () => { if (!s.dead) killShip(s, src); });
}
function damage(s, dmg, x, y, z, src, msl) {
  if (s.dead || s.doomed) return;
  if (s.bug) { SWARM.hit(s, dmg > 100 ? 5 : 1, !!src && (src === G.gunShip || src === player.ship)); return; }
  if (s.isPlayer) { hurtPlayer(dmg, x, y, z); return; }
  if (s.kind === 'hss') dmg /= HSS_K();
  if (src && (src === G.gunShip || (src === player.ship && !player.dead))) markHit(false);
  if (src) { const k = src.kind + '>' + s.kind; DBG.hits[k] = (DBG.hits[k] || 0) + 1; DBG.dmg[k] = (DBG.dmg[k] || 0) + dmg; }
  if (s.d.hp > 1000 && src && isFgtKind(src.kind)) dmg *= dmg > 100 ? 10 : 6;   // 戰機武器針對艦艇的反艦倍率
  if (s.sh > 0) { dmg = shieldAbsorb(s, dmg, x, y, z); if (dmg <= 0) return; }
  s.hp -= dmg; s.hitT = G.t; SWDamage.hit(s, dmg, x, y, z, msl);
  if (s.side === 'a' && s.hp > 0 && s.hp < s.hpMax * 0.5 && !s.hitCalled) { s.hitCalled = true; radioSay(s, 'hit'); }
  if (s.hp <= 0) { if (s.d.boom >= 6 && G.doom === 0) doomShip(s, src); else killShip(s, src); }
}
/* v3 build 10：玩家命中／擊墜回饋（HUD 標記由 battle-ui 畫） */
const HITMARK = { t: -9, kill: -9, snd: -9 };
function markHit(kill) {
  if (kill) { HITMARK.kill = HITMARK.t = G.t; return; }
  HITMARK.t = G.t; if (G.t - HITMARK.snd > 0.09) { HITMARK.snd = G.t; FPVAudio.play('hit_tick', { vol: 0.55, wet: 0, max: 3 }); }
}
/* 大艦殉爆：橫向鏡頭光條＋兩道衝擊環 */
function capitalFlash(s) {
  const R = Math.max(60, s.rad || 60), col = s.side === 'e' ? [1.0, 0.55, 1.0] : [1.0, 0.8, 0.55];
  const rx = V.set(1, 0, 0).applyQuaternion(camera.quaternion);
  const L = R * 9, rX = rx.x, rY = rx.y, rZ = rx.z;
  fx.beam(s.x - rX * L, s.y - rY * L, s.z - rZ * L, s.x + rX * L, s.y + rY * L, s.z + rZ * L, { color: [col[0] * 0.8, col[1] * 0.8, col[2] * 1.3], width: R * 0.07, dur: 0.55, len: 0 });
  fx.emit(s.x, s.y, s.z, 0, 0, 0, col[0], col[1], col[2], R * 9, 1.1, 0, 2, 4);
  fx.later(0.5, () => fx.emit(s.x, s.y, s.z, 0, 0, 0, 0.6, 0.75, 1, R * 7, 1.4, 0, 2, 5));
}
function killShip(s, src) {
  if (s.dead) return; s.dead = true; s.hidden = false;
  const d = s.d, big = d.boom >= 3;
  if (src && (src === player.ship || src === G.gunShip) && s.side === 'e') markHit(true);
  if (big) { capitalFlash(s); dirKill(s, !!src && (src === player.ship || src === G.gunShip)); }
  if (s.side === 'e' && src && src.side === 'a') { G.kills++; if (src === player.ship || src === G.gunShip) player.kills++; else if (isFgtKind(src.kind) && Math.random() < 0.4) radioSay(src, 'kill'); }
  const U = big ? clamp(s.scale * 0.55, 3, 22) : 0.8;
  /* v3：爆炸大小≈船長×0.35（25~300 m）；橘＝聯軍、紫＝軍團；有斷片的艦種同時斷裂成數塊（sw-breakup.js） */
  const lenM = ((fleet.kinds[s.kind] && fleet.kinds[s.kind].length) || 14) * (s.scale || 1), boomSize = clamp(lenM * 0.35, 25, 300), style = s.side === 'e' ? 1 : 0;
  if (big) fx.explode(s.x, s.y, s.z, d.boom, s.side === 'e', U);   // 艦艇爆炸：v2 原版（戰機不用 v2，改用下面的 v3 爆焰）
  fx.explode3(s.x, s.y, s.z, big ? boomSize : Math.max(boomSize * 1.5, 38), style, -1, { noChain: true, flameOnly: true, out: big ? null : unit3(s.vx, s.vy, s.vz) });   // ＋v3 的 8 種爆焰火團／火花（隨機；橘＝聯軍、紫＝軍團）
  boomLight(s.x, s.y, s.z, d.boom, s.side === 'e' ? [1, 0.55, 0.3] : [0.55, 0.8, 1]);
  if (big && window.SWBreakup) SWBreakup.spawn(s, style);
  if (big) {
    const n = Math.min(14, 3 + Math.floor(d.boom / 2));
    for (let i = 0; i < n; i++) { const dx = rnd(-1, 1) * s.rad, dy = rnd(-0.5, 0.5) * s.rad, dz = rnd(-1, 1) * s.rad; fx.later(0.2 + i * rnd(0.15, 0.4), () => fx.explode(s.x + dx, s.y + dy, s.z + dz, d.boom * rnd(0.3, 0.8), s.side === 'e', U * 0.7)); }
    if (G.doom === 0) say(d.name + ' destroyed' + (s.side === 'a' ? ' · ' + s.cs : ''), d.name + ' 被擊毀' + (s.side === 'a' ? ' · ' + s.cs : ''), s.side === 'a');
  }
  FPVAudio.explode(d.boom, s, s.side === 'e' && !!src && (src === player.ship || src === G.gunShip));
  if (s.side === 'a' && !s.isPlayer && G.doom === 0) radioSay(s, 'final');
  if (s.kind === 'awacs' && G.doom === 0) { say('IPC SID lost — datalink degraded, units on local control', '戰略投資部專用艦失去聯繫——資料鏈降級，各單位改為自主作戰', true); G.awacsPending = G.t + rnd(55, 80); for (const u of allies) u.awTgt = null; player.suggest = null; }
  if (s === player.ship) { if (s.isPlayer) return; }
  if (player.target === s) player.target = null;
  if (s.isOrig) player.orig = null;
}
/* 空間格網：每個模擬步驟把兩邊的艦艇依位置放進 1200 m 的格子（半徑 ≥ 600 的巨艦另外放在小清單裡），
   子彈碰撞只檢查線段附近的格子——艦艇數量 ×4 時，碰撞檢查不再是 O(子彈 × 艦艇) */
const GRID_CS = 1200, GRID_BIG_R = 600;
const gridA = { cells: new Map(), big: [] }, gridE = { cells: new Map(), big: [] };
function gridKey(ix, iy, iz) { return ((ix + 512) * 1024 + (iy + 512)) * 1024 + (iz + 512); }
function buildGrid(g, list) {
  g.cells.clear(); g.big.length = 0;
  for (let i = 0; i < list.length; i++) {
    const s = list[i]; if (s.dead) continue;
    if (s.rad >= GRID_BIG_R) { g.big.push(s); continue; }
    const k = gridKey(Math.floor(s.x / GRID_CS), Math.floor(s.y / GRID_CS), Math.floor(s.z / GRID_CS)); let c = g.cells.get(k); if (!c) { c = []; g.cells.set(k, c); } c.push(s);
  }
}
/* 艦體橢球：以模型外框（sw-fleet 的 K.size）做成貼著艦身的橢球，射擊、飛彈與光束都打在這個「艦體」上，而不是半徑 rad 的大球。
 * 只用於大於 1000 血的艦艇（戰機仍用球）。基底與護盾泡泡相同（h/p，忽略 roll）。 */
const _hb = { ex: new THREE.Vector3(), ey: new THREE.Vector3(), ez: new THREE.Vector3(), rx: 1, ry: 1, rz: 1, nx: 0, ny: 0, nz: 0 };
function hullSetup(s) {
  const K = fleet && fleet.kinds[s.kind], sz = K && K.size; if (!sz || s.d.hp <= 1000 || s.q) return false;
  const sc = s.scale || 1, cy = Math.cos(s.h), sn = Math.sin(s.h), cp = Math.cos(s.p), sp = Math.sin(s.p);
  _hb.rx = Math.max(sz.x * sc * 0.45, s.rad * 0.2); _hb.ry = Math.max(sz.y * sc * 0.45, s.rad * 0.15); _hb.rz = Math.max(sz.z * sc * 0.47, s.rad * 0.3);
  _hb.ex.set(cy, 0, -sn); _hb.ey.set(-sn * sp, cp, -cy * sp); _hb.ez.set(sn * cp, sp, cy * cp); return true;
}
/* 爆炸往哪邊噴：大艦＝命中點的外殼法線（橢球），小艇＝飛行方向 */
function unit3(x, y, z) { const l = hyp(x, y, z); return l > 1e-3 ? [x / l, y / l, z / l] : null; }
function hullOut(s, x, y, z) {
  if (!(s.d && s.d.hp > 1000)) return unit3(s.vx, s.vy, s.vz); const rx = x - s.x, ry = y - s.y, rz = z - s.z; if (!hullSetup(s)) return unit3(rx, ry, rz);
  const B = _hb, a = (rx * B.ex.x + ry * B.ex.y + rz * B.ex.z) / (B.rx * B.rx), b = (rx * B.ey.x + ry * B.ey.y + rz * B.ey.z) / (B.ry * B.ry), c = (rx * B.ez.x + ry * B.ez.y + rz * B.ez.z) / (B.rz * B.rz);
  return unit3(a * B.ex.x + b * B.ey.x + c * B.ez.x, a * B.ex.y + b * B.ey.y + c * B.ez.y, a * B.ex.z + b * B.ey.z + c * B.ez.z);
}
function hullRay(s, ox, oy, oz, dx, dy, dz) {   // 線 o + t·d 與艦體橢球的進入點參數 t（起點在內部回 0，沒碰到回 -1）；同時把命中點外法線寫進 _hb.n*
  const rx = ox - s.x, ry = oy - s.y, rz = oz - s.z, B = _hb;
  const px = (rx * B.ex.x + ry * B.ex.y + rz * B.ex.z) / B.rx, py = (rx * B.ey.x + ry * B.ey.y + rz * B.ey.z) / B.ry, pz = (rx * B.ez.x + ry * B.ez.y + rz * B.ez.z) / B.rz;
  const qx = (dx * B.ex.x + dy * B.ex.y + dz * B.ex.z) / B.rx, qy = (dx * B.ey.x + dy * B.ey.y + dz * B.ey.z) / B.ry, qz = (dx * B.ez.x + dy * B.ez.y + dz * B.ez.z) / B.rz;
  const a = qx * qx + qy * qy + qz * qz || 1e-9, b = px * qx + py * qy + pz * qz, c = px * px + py * py + pz * pz - 1, disc = b * b - a * c;
  if (disc < 0) return -1;
  const sq = Math.sqrt(disc), t1 = (-b - sq) / a, t2 = (-b + sq) / a; if (t2 < 0) return -1;
  const t = t1 < 0 ? 0 : t1, hx = px + qx * t, hy = py + qy * t, hz = pz + qz * t;
  const gx = hx / B.rx, gy = hy / B.ry, gz = hz / B.rz;   // 橢球法線 ∝ p / r²（局部）→ 世界
  let nx = B.ex.x * gx + B.ey.x * gy + B.ez.x * gz, ny = B.ex.y * gx + B.ey.y * gy + B.ez.y * gz, nz = B.ex.z * gx + B.ey.z * gy + B.ez.z * gz; const nl = hyp(nx, ny, nz) || 1;
  B.nx = nx / nl; B.ny = ny / nl; B.nz = nz / nl; return t;
}
function inHull(s, x, y, z, pad) {   // 點是否在艦體橢球（外擴 pad）內；大艦才有橢球，其餘回 null 讓呼叫端用球
  if (!hullSetup(s)) return null;
  const rx = x - s.x, ry = y - s.y, rz = z - s.z, B = _hb;
  const px = (rx * B.ex.x + ry * B.ex.y + rz * B.ex.z) / (B.rx + pad), py = (rx * B.ey.x + ry * B.ey.y + rz * B.ey.z) / (B.ry + pad), pz = (rx * B.ez.x + ry * B.ez.y + rz * B.ez.z) / (B.rz + pad);
  return px * px + py * py + pz * pz < 1;
}
function hitOne(s, sx, sy, sz, dx, dy, dz, L2, st) {
  if (s.d.hp > 1000) {   // 大艦：打艦體橢球，命中點在艦身表面
    const ox_ = s.x - sx, oy_ = s.y - sy, oz_ = s.z - sz, bb = s.rad * 1.2; let t0 = (ox_ * dx + oy_ * dy + oz_ * dz) / L2; t0 = t0 < 0 ? 0 : t0 > 1 ? 1 : t0;
    const cx_ = dx * t0 - ox_, cy_ = dy * t0 - oy_, cz_ = dz * t0 - oz_; if (cx_ * cx_ + cy_ * cy_ + cz_ * cz_ > bb * bb) return;   // 粗篩
    if (hullSetup(s)) { const t = hullRay(s, sx, sy, sz, dx, dy, dz); if (t >= 0 && t <= 1 && t < st.bt) { st.bt = t; st.best = s; } return; }
  }
  const rr = s.rad * (s.d.hp > 1000 ? 0.9 : 1), ox = s.x - sx, oy = s.y - sy, oz = s.z - sz;
  let tt = (ox * dx + oy * dy + oz * dz) / L2; tt = tt < 0 ? 0 : tt > 1 ? 1 : tt;
  const px = sx + dx * tt - s.x, py = sy + dy * tt - s.y, pz = sz + dz * tt - s.z;
  if (px * px + py * py + pz * pz < rr * rr && tt < st.bt) { st.bt = tt; st.best = s; }
}
const _hs = { bt: 2, best: null };
function hitTest(sx, sy, sz, ex, ey, ez, side) {   // 線段與敵對艦艇球體相交（回傳最近者與命中點）
  const g = side === 'a' ? gridE : gridA, dx = ex - sx, dy = ey - sy, dz = ez - sz, L2 = dx * dx + dy * dy + dz * dz || 1, st = _hs; st.bt = 2; st.best = null;
  for (let i = 0; i < g.big.length; i++) { const s = g.big[i]; if (!s.dead) hitOne(s, sx, sy, sz, dx, dy, dz, L2, st); }
  const R = 360, x0 = Math.floor((Math.min(sx, ex) - R) / GRID_CS), x1 = Math.floor((Math.max(sx, ex) + R) / GRID_CS), y0 = Math.floor((Math.min(sy, ey) - R) / GRID_CS), y1 = Math.floor((Math.max(sy, ey) + R) / GRID_CS), z0 = Math.floor((Math.min(sz, ez) - R) / GRID_CS), z1 = Math.floor((Math.max(sz, ez) + R) / GRID_CS);
  if ((x1 - x0 + 1) * (y1 - y0 + 1) * (z1 - z0 + 1) > 64) { const list = side === 'a' ? enemies : allies; for (let i = 0; i < list.length; i++) { const s = list[i]; if (!s.dead && s.rad < GRID_BIG_R) hitOne(s, sx, sy, sz, dx, dy, dz, L2, st); } }
  else for (let ix = x0; ix <= x1; ix++) for (let iy = y0; iy <= y1; iy++) for (let iz = z0; iz <= z1; iz++) { const c = g.cells.get(gridKey(ix, iy, iz)); if (!c) continue; for (let i = 0; i < c.length; i++) { const s = c[i]; if (!s.dead) hitOne(s, sx, sy, sz, dx, dy, dz, L2, st); } }
  return st.best ? { s: st.best, t: st.bt } : null;
}
function tombPartPos(i, out) { const P = TOMB_PARTS[i]; return out.set(TOMB_POS.x + P[0] * TOMB_SCALE, TOMB_POS.y + P[1] * TOMB_SCALE, TOMB_POS.z + P[2] * TOMB_SCALE); }
function tombHit(sx, sy, sz, ex, ey, ez) {
  if (!G.tomb) return false;
  for (let i = 0; i < TOMB_PARTS.length; i++) {
    const P = TOMB_PARTS[i], cx = TOMB_POS.x + P[0] * TOMB_SCALE, cy = TOMB_POS.y + P[1] * TOMB_SCALE, cz = TOMB_POS.z + P[2] * TOMB_SCALE, r = P[3] * TOMB_SCALE;
    const dx = ex - sx, dy = ey - sy, dz = ez - sz, L2 = dx * dx + dy * dy + dz * dz || 1;
    const tt = clamp(((cx - sx) * dx + (cy - sy) * dy + (cz - sz) * dz) / L2, 0, 1);
    const px = sx + dx * tt - cx, py = sy + dy * tt - cy, pz = sz + dz * tt - cz;
    if (px * px + py * py + pz * pz < r * r) return true;
  }
  return false;
}
function tombTarget(from) {   // 最靠近 from 的鐵墓部位，包成「像艦艇一樣的目標」：AI 可以接近、瞄準、開火
  let bi = 0, bd = 1e18;
  for (let i = 0; i < TOMB_PARTS.length; i++) { tombPartPos(i, V3); const d2 = (V3.x - from.x) ** 2 + (V3.y - from.y) ** 2 + (V3.z - from.z) ** 2; if (d2 < bd) { bd = d2; bi = i; } }
  tombPartPos(bi, V3); TOMB_T.x = V3.x; TOMB_T.y = V3.y; TOMB_T.z = V3.z; TOMB_T.rad = TOMB_PARTS[bi][3] * TOMB_SCALE; return TOMB_T;
}
const IRON_FREE_DMG = 6e5, IRON_LOCK = 0.6;   // 自由模式：累積 60 萬點傷害後降到 60%，之後鎖血（不會再低於 60%）
function ironFrac() {
  if (G.mode !== 'script') return Math.max(IRON_LOCK, 1 - (1 - IRON_LOCK) * ironDmg / IRON_FREE_DMG);
  const drip = Math.max(0, G.t - T.REVEAL) * 9000;
  return 0.8 + 0.2 * Math.exp(-(ironDmg + drip) / IRON_K);
}
function stepShots(dt) {
  buildGrid(gridA, allies); buildGrid(gridE, enemies);
  for (let i = shots.length - 1; i >= 0; i--) {
    const b = shots[i];
    if (b.homing) { if (!stepMissile(b, dt)) shots.splice(i, 1); continue; }
    const px = b.x, py = b.y, pz = b.z;
    b.x += b.vx * dt; b.y += b.vy * dt; b.z += b.vz * dt; b.life -= dt;
    let dead = b.life <= 0;
    const h = hitTest(px, py, pz, b.x, b.y, b.z, b.side);
    if (SWARM.on && b.side === 'a') { const q = SWARM.seg(px, py, pz, b.x, b.y, b.z); if (q.b && (!h || q.t < h.t)) { SWARM.hit(q.b, 1, b.src === player.ship || b.src === G.gunShip); shots.splice(i, 1); continue; } }
    if (h) {
      const hx_ = px + (b.x - px) * h.t, hy_ = py + (b.y - py) * h.t, hz_ = pz + (b.z - pz) * h.t;
      b.x = hx_; b.y = hy_; b.z = hz_; impact(hx_, hy_, hz_, clamp(b.w * 1.4, 1, 14), b.col);
      damage(h.s, b.dmg, hx_, hy_, hz_, b.src); dead = true;
    } else if (b.side === 'a' && tombHit(px, py, pz, b.x, b.y, b.z)) {
      impact(b.x, b.y, b.z, 22, [1, 0.3, 0.4]); ironDmg += b.dmg; dead = true;
    }
    if (dead) { shots.splice(i, 1); continue; }
    const L = b.len, inv = 1 / (b.spd || 1);
    fx.beam(b.x - b.vx * inv * L, b.y - b.vy * inv * L, b.z - b.vz * inv * L, b.x, b.y, b.z, { color: b.col, width: b.w, dur: Math.max(dt * 1.6, 0.03), len: 0 });
  }
}
function missileLost(m, dt) {   // 目標已被摧毀（或沒有目標）：延遲 3~5 秒（每顆不同）自毀，不留遊蕩飛彈；這段時間繼續直飛，戰場上保持熱鬧
  if (m.sd == null) m.sd = rnd(3, 5); m.sd -= dt; if (m.sd > 0) return false;
  const out = unit3(m.vx, m.vy, m.vz); fx.explode(m.x, m.y, m.z, 0.8, m.side === 'e', 1, out); fx.emit(m.x, m.y, m.z, 0, 0, 0, 1, 0.8, 0.5, 40, 0.18, 0, 1);   // v2 原版火光／煙
  fx.explode3(m.x, m.y, m.z, m.big ? 70 : 42, m.side === 'e' ? 1 : 0, -1, { noChain: true, flameOnly: true, out }); return true;   // ＋v3 的 8 種爆焰（隨機）
}
function missileHit(m, tg, dist) {   // 飛彈是否已碰到目標（大艦用艦體橢球，其餘用球）；碰到就引爆並結算傷害
  const inH = tg.d && tg.d.hp > 1000 ? inHull(tg, m.x, m.y, m.z, 14) : null;
  if (!(inH === null ? dist < tg.rad + 14 : inH)) return false;
  let cap = null; if (tg.sh <= 0 && window.SWStruct && SWStruct.has(tg)) cap = SWStruct.preview(tg, m.x, m.y, m.z, m.vx, m.vy, m.vz); if (cap) { m.x = cap[0]; m.y = cap[1]; m.z = cap[2]; }   // v3 build 89：爆在真正還在的結構上（打進舊洞就在洞底爆）
  const out = hullOut(tg, m.x, m.y, m.z); impact(m.x, m.y, m.z, 8, [1, 0.8, 0.4]); fx.explode(m.x, m.y, m.z, 1.4, m.side === 'e', 1, out); if (!fx.sim) smokeCloud(m.x, m.y, m.z, 48, 22); boomLight(m.x, m.y, m.z, 1.4, [1, 0.7, 0.4]);   // v2 原版：火光＋濃煙＋體積雲
  fx.explode3(m.x, m.y, m.z, m.big ? 85 : 55, tg.side === 'e' ? 2 : 0, -1, { noChain: true, flameOnly: true, out });   // ＋v3 的 8 種爆焰火團／火花（隨機；命中軍團艦為先橘後紫）
  if (tg.bug) { const me = m.src === player.ship || m.src === G.gunShip, n = SWARM.blast(m.x, m.y, m.z, m.big && !me ? SWT.blast : 75, me); if (me && n > 2) hudNote('SPLASH ×' + n, '#ffd98a'); FPVAudio.explode(1.4, m); return true; }
  FPVAudio.explode(1.4, m); damage(tg, m.dmg, m.x, m.y, m.z, m.src, m); return true;
}
/* 艦載飛彈（垂直發射、兩段點火）：
 *  第一段「冷發射」：彈體被燃氣沿艦背「向上」彈出（約 0.6~0.85 秒，減速、白色燃氣團、沒有火焰）；
 *  第二段「點火」：到達高度後主發動機點火（閃光＋星芒＋火花），急加速並轉向目標。
 *  導引有「慣性」：彈頭朝向（nose）受角加速度與最大角速度限制，速度向量再延遲追上彈頭方向（會滑移），
 *  但角速度上限很高、角加速度很大（非常敏捷），並依剩餘角度預先減速，不會繞著目標打轉。 */
const MSL_WMAX = 4.6, MSL_AC = 20, MSL_SPD = 470, MSL_ACC = 640;
function stepVLS(m, dt) {
  m.age += dt; m.life -= dt; const tg = m.tgt, mk = 6;
  if (m.stage === 0) {
    if ((!tg || tg.dead) && missileLost(m, dt)) return false;
    const k = clamp(m.age / m.t1, 0, 1), sp = m.cold * (1 - 0.5 * k);
    m.vx = m.ux * sp + m.dvx; m.vy = m.uy * sp + m.dvy; m.vz = m.uz * sp + m.dvz;
    m.x += m.vx * dt; m.y += m.vy * dt; m.z += m.vz * dt;
    if (fx.smoke && !G.lite && Math.random() < dt * 30) fx.smoke(m.x, m.y, m.z, rnd(-7, 7), rnd(-7, 7), rnd(-7, 7), 6, 20, 1.7, [0.78, 0.78, 0.8], 0.55, 0.6);   // 冷發射的白色燃氣
    if (m.age >= m.t1) {   // 第二段點火
      m.stage = 1; m.spd = Math.max(sp, 60);
      fx.emit(m.x, m.y, m.z, 0, 0, 0, 1, 0.85, 0.55, 60, 0.22, 0, 1); fx.emit(m.x, m.y, m.z, 0, 0, 0, 1, 1, 1, 28, 0.1, 0, 0, 1.2);
      for (let j = 0; j < 10; j++) fx.emit(m.x, m.y, m.z, rnd(-1, 1) * 120, rnd(-1, 1) * 120, rnd(-1, 1) * 120, 1, rnd(0.6, 0.9), rnd(0.3, 0.5), rnd(3, 6), rnd(0.2, 0.5), 2.2);
      boomLight(m.x, m.y, m.z, 0.5, [1, 0.8, 0.5]); if (fx.smoke && !G.lite) fx.smoke(m.x, m.y, m.z, 0, 0, 0, 10, 38, 1.6, [0.9, 0.85, 0.8], 0.6, 0.6);
    }
    return m.life > 0;
  }
  if (tg && !tg.dead) {
    const D = leadPoint(m, tg, Math.max(m.spd, 100), V); V.set(D.x - m.x, D.y - m.y, D.z - m.z); const dist = V.length(); V.divideScalar(dist || 1);
    let nx = m.fx, ny = m.fy, nz = m.fz;
    const cx = ny * V.z - nz * V.y, cy = nz * V.x - nx * V.z, cz = nx * V.y - ny * V.x, sn = hyp(cx, cy, cz), cs = nx * V.x + ny * V.y + nz * V.z, ang = Math.atan2(sn, cs);
    const wT = Math.min(MSL_WMAX, Math.sqrt(2 * MSL_AC * ang * 0.8));
    m.w += clamp(wT - m.w, -MSL_AC * dt, MSL_AC * dt);
    const step = Math.min(m.w * dt, ang);
    if (sn > 1e-5 && step > 0) {   // 繞軸（nose × 目標方向）轉 step 弧度（軸垂直於 nose）
      const ax = cx / sn, ay = cy / sn, az = cz / sn, c = Math.cos(step), s_ = Math.sin(step), kx = ay * nz - az * ny, ky = az * nx - ax * nz, kz = ax * ny - ay * nx;
      nx = nx * c + kx * s_; ny = ny * c + ky * s_; nz = nz * c + kz * s_; const nl = hyp(nx, ny, nz) || 1; m.fx = nx / nl; m.fy = ny / nl; m.fz = nz / nl;
    }
    m.spd = Math.min(m.spd + MSL_ACC * dt, MSL_SPD);
    const sl = Math.min(1, 4.2 * dt);   // 速度向量延遲追上彈頭方向（慣性滑移）
    m.vx += (m.fx * m.spd - m.vx) * sl; m.vy += (m.fy * m.spd - m.vy) * sl; m.vz += (m.fz * m.spd - m.vz) * sl;
    if (missileHit(m, tg, dist)) return false;
  } else { if (missileLost(m, dt)) return false; m.spd = Math.min(m.spd + MSL_ACC * dt, MSL_SPD); m.vx = m.fx * m.spd; m.vy = m.fy * m.spd; m.vz = m.fz * m.spd; }
  m.x += m.vx * dt; m.y += m.vy * dt; m.z += m.vz * dt;
  // 噴焰：彈尾一束短而尖的錐形火焰（橘紅外焰＋白熱內核，隨機閃爍長度），加一顆噴口亮點；細長淺灰的煙跡（像星際公民的飛彈）
  const fl = m.age - m.t1 < 0.35 ? 1.5 : 1, fk = rnd(0.8, 1.25), bx = m.x - m.fx * 9, by = m.y - m.fy * 9, bz = m.z - m.fz * 9, Lf = 36 * fl * fk;
  fx.beam(bx, by, bz, bx - m.fx * Lf, by - m.fy * Lf, bz - m.fz * Lf, { color: m.spear ? [0.12, 0.7, 1.5] : [1, 0.5, 0.16], width: m.spear ? 7 : 4.4 * fl, dur: Math.max(dt * 1.8, 0.04), len: 0 });
  fx.beam(bx, by, bz, bx - m.fx * Lf * 0.45, by - m.fy * Lf * 0.45, bz - m.fz * Lf * 0.45, { color: m.spear ? [0.7, 1.4, 1.8] : [1, 0.93, 0.8], width: 1.5 * fl, dur: Math.max(dt * 1.8, 0.04), len: 0 });
  fx.emit(bx, by, bz, 0, 0, 0, 1, 0.8, 0.5, 9 * fl, 0.05, 0, 0); mslSmoke(m, dt, 1.7);
  // 尾焰軌跡：沿飛行路徑連續放小顆發光粒子（壽命短、亮度隨壽命平方衰減、尺寸漸縮）→ 越遠離彈尾越暗，拉出漸隱的尾焰；另有很淡的細煙
  const nT = Math.max(1, Math.round(dt * 90));
  for (let j = 0; j < nT; j++) { const f = j / nT, tx = m.x - m.vx * dt * f - m.fx * 10, ty = m.y - m.vy * dt * f - m.fy * 10, tz = m.z - m.vz * dt * f - m.fz * 10;
    fx.emit(tx, ty, tz, rnd(-2, 2), rnd(-2, 2), rnd(-2, 2), m.spear ? 0.2 : 1, m.spear ? 0.75 : 0.52, m.spear ? 1 : 0.2, 4.2 * fl, 0.75, 0); }
  if (fx.smoke && !G.lite && Math.random() < dt * 22) fx.smoke(m.x - m.fx * 12, m.y - m.fy * 12, m.z - m.fz * 12, rnd(-3, 3), rnd(-3, 3), rnd(-3, 3), 2.2, 8, 1.5, [0.55, 0.55, 0.58], 0.4, 0.3);
  return m.life > 0;
}
/* 近處的飛彈留下會彎曲擴散的煙跡（螺旋微擾，8 秒內散去） */
const nearK = (m) => clamp(hyp(m.x - camera.position.x, m.y - camera.position.y, m.z - camera.position.z) / 260, .12, 1);   // 剛離機的飛彈尾焰不要糊滿畫面
function mslSmoke(m, dt, k) { m.sm = (m.sm || 0) - dt; if (m.sm > 0) return; const d = hyp(m.x - camera.position.x, m.y - camera.position.y, m.z - camera.position.z); if (d > 3200 || d < 70) { m.sm = .05; return; } m.sm = d < 1200 ? .035 : .075; const a = (m.life || 0) * 9; fx.smoke(m.x, m.y, m.z, Math.cos(a) * 3.5 + rnd(-1, 1), Math.sin(a) * 3.5 + rnd(-1, 1), rnd(-2, 2), 1.4 * k, rnd(6, 10) * k, rnd(2.2, 3.4), [.55, .42, .32], .6, .42); }
function stepMissile(m, dt) {
  if (SWARM.on && m.tgt && m.tgt.bug && m.tgt.dead) m.tgt = SWARM.near(m, 700) || m.tgt;   // 蟲死了：就近換一隻
  if (m.vls) return stepVLS(m, dt);
  const tg = m.tgt;
  if (tg && !tg.dead) {
    V.set(tg.x - m.x, tg.y - m.y, tg.z - m.z); const dist = V.length(); V.divideScalar(dist || 1);
    V2.set(m.vx, m.vy, m.vz); const sp = Math.min(m.spd + 330 * dt, 340); V2.normalize();
    V2.lerp(V, Math.min(1, 2.6 * dt)).normalize(); m.spd = sp; m.vx = V2.x * sp; m.vy = V2.y * sp; m.vz = V2.z * sp;
    if (missileHit(m, tg, dist)) return false;
  } else { if (missileLost(m, dt)) return false; m.spd = Math.min(m.spd + 330 * dt, 340); m.vx = m.fx * m.spd; m.vy = m.fy * m.spd; m.vz = m.fz * m.spd; }
  m.x += m.vx * dt; m.y += m.vy * dt; m.z += m.vz * dt; m.life -= dt;
  const mk = m.big ? 6 : 1;   // 艦載飛彈體型大，拖尾與彈頭光點跟著放大才看得見
  fx.emit(m.x, m.y, m.z, rnd(-2, 2), rnd(-2, 2), rnd(-2, 2), 1, 0.7, 0.35, 5 * mk * nearK(m), 0.7 + (mk > 1 ? 0.8 : 0), 1.5); mslSmoke(m, dt, 1);
  fx.emit(m.x, m.y, m.z, 0, 0, 0, 1, 1, 0.9, 4 * mk * nearK(m), 0.05, 0, 0);
  return m.life > 0;
}

/* ═════════ AI 與命令 ═════════ */
function nearest(s, list, maxD, filter) {
  let best = null, bd = maxD * maxD;
  if (SWARM.on && list === enemies) { const b = SWARM.near(s, maxD); if (b && (!filter || filter(b))) return b; }   // 小艦打蟲，比王蟲優先
  for (let i = 0; i < list.length; i++) { const e = list[i]; if (s.side === 'e' && e.kind === 'moon') continue; if (e.dead || (filter && !filter(e))) continue; const dx = e.x - s.x, dy = e.y - s.y, dz = e.z - s.z, d = dx * dx + dy * dy + dz * dz; if (d < bd) { bd = d; best = e; } }
  return best;
}
function randomTarget(s, foes, range, filter) {   // 射程內的敵艦隨機挑一個：火力分散到整個戰線
  let pick_ = null, n = 0;
  if (SWARM.on && foes === enemies && (!KING.s || Math.random() < SWT.bug)) { const b = SWARM.dense(s, range); if (b) return b; }
  for (let i = 0; i < foes.length; i++) { const e = foes[i]; if (s.side === 'e' && e.kind === 'moon') continue; if (e.dead || e.isPlayer || (filter && !filter(e))) continue; const dx = e.x - s.x, dy = e.y - s.y, dz = e.z - s.z; if (dx * dx + dy * dy + dz * dz < range * range && Math.random() * ++n < 1) pick_ = e; }
  return pick_;
}
function leadPoint(src, tgt, spd, out) {
  const dx = tgt.x - src.x, dy = tgt.y - src.y, dz = tgt.z - src.z, vx = tgt.vx || 0, vy = tgt.vy || 0, vz = tgt.vz || 0;
  const a = vx * vx + vy * vy + vz * vz - spd * spd, b = 2 * (dx * vx + dy * vy + dz * vz), c = dx * dx + dy * dy + dz * dz;
  let tt = 0; if (Math.abs(a) < 1e-4) tt = -c / (b || 1); else { const disc = b * b - 4 * a * c; if (disc >= 0) { const r1 = (-b - Math.sqrt(disc)) / (2 * a), r2 = (-b + Math.sqrt(disc)) / (2 * a); tt = Math.min(r1 > 0 ? r1 : 1e9, r2 > 0 ? r2 : 1e9); if (tt > 1e8) tt = Math.sqrt(c) / spd; } else tt = Math.sqrt(c) / spd; }
  tt = clamp(tt, 0, 6); return out.set(tgt.x + vx * tt, tgt.y + vy * tt, tgt.z + vz * tt);
}
function turnToward(s, tx, ty, tz, dt, rate) {
  const dx = tx - s.x, dy = ty - s.y, dz = tz - s.z, hd = Math.atan2(dx, dz), pd = Math.atan2(dy, hyp(dx, dz));
  let dh = hd - s.h; dh = Math.atan2(Math.sin(dh), Math.cos(dh)); const dp_ = pd - s.p;
  let mh, mp;
  const I = INERTIA[s.kind];
  if (I && s.d.cls !== 'fgt') {
    // 轉動慣量：角速度不能瞬間改變。目標角速度＝「最大轉速」與「還能在剩餘角度內煞停的速度」取小，角加速度有上限（rate / I），
    // 所以啟動慢、煞停也慢，轉到定位時會有沉重的咬合感，而不是原地急停
    const al = rate / I, alp = al * 0.8;
    s.wh = s.wh || 0; s.wp = s.wp || 0;
    const wdes = Math.sign(dh) * Math.min(rate, Math.sqrt(2 * al * Math.abs(dh))), wpd = Math.sign(dp_) * Math.min(rate * 0.8, Math.sqrt(2 * alp * Math.abs(dp_)));
    s.wh += clamp(wdes - s.wh, -al * dt, al * dt); s.wp += clamp(wpd - s.wp, -alp * dt, alp * dt);
    mh = s.wh * dt; mp = s.wp * dt;
  } else { mh = clamp(dh, -rate * dt, rate * dt); mp = clamp(dp_, -rate * 0.8 * dt, rate * 0.8 * dt); }
  s.h += mh; s.p = clamp(s.p + mp, -1.25, 1.25); s.roll += (clamp(-mh / dt * 0.45, -1.1, 1.1) - s.roll) * Math.min(1, dt * 4);
  return Math.abs(dh) + Math.abs(dp_);
}
function moveFwd(s, spd, dt) { FWD(s, V); s.vx = V.x * spd; s.vy = V.y * spd; s.vz = V.z * spd; s.x += s.vx * dt; s.y += s.vy * dt; s.z += s.vz * dt; }
function activeOrder(s) {
  const o = s.order; if (!o) return null;
  if (o.until && G.t > o.until) { s.order = null; return null; }
  if ((o.type === 'focus') && (!o.tgt || o.tgt.dead)) { s.order = null; return null; }
  return o;
}
function issueOrder(units, order) { for (const u of units) { if (u.dead || u.isPlayer) continue; u.order = Object.assign({}, order); u.mt = 0; } }
const _g2 = { x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0 }; function gun2(g) { _g2.x = g.x; _g2.y = g.y; _g2.z = g.z; return _g2; }
function awacsUnit() { for (let i = 0; i < allies.length; i++) if (allies[i].kind === 'awacs' && !allies[i].dead) return allies[i]; return null; }
function exclude(s, lim) { if (!G.tomb) return; const tx = s.x - TOMB_POS.x, ty = s.y - TOMB_POS.y, tz = s.z - TOMB_POS.z, td = hyp(tx, ty, tz); if (td < lim) { const f = lim / td; s.x = TOMB_POS.x + tx * f; s.y = TOMB_POS.y + ty * f; s.z = TOMB_POS.z + tz * f; } }

function fighterFire(s, tg, dt) {
  s.cd -= dt;
  if (s.cd <= 0) {
    s.cd = s.side === 'a' ? 0.18 : 0.32; FWD(s, V2);
    const gun = fleet.gunWorld(s, V); const dmg = s.side === 'a' ? 10 : (tg.isPlayer ? 7 : 9);
    fire(s, gun.x, gun.y, gun.z, V2.x + rnd(-0.012, 0.012), V2.y + rnd(-0.012, 0.012), V2.z + rnd(-0.012, 0.012), 1300, dmg, 0.35, 28, s.side === 'a' ? (s.kind === 'ifgt' ? [1.0, 0.22, 0.2] : [0.3, 0.72, 1]) : [0.62, 0.22, 1], 1.6);
    FPVAudio.fire(s.side === 'a' ? 'ally' : 'enemy', gun);
  }
}
function aiFighter(s, dt) {
  const foes = s.side === 'a' ? enemies : allies, d = s.d, o = s.side === 'a' ? activeOrder(s) : null;
  s.mt -= dt;
  let tg = s.tgt, spd = (s.spd || d.spd) * (s.boostUntil && G.t < s.boostUntil ? 3 : 1);   // 折躍進場後 15 秒內移動速度 ×3
  if (o && o.type === 'move' || o && o.type === 'hold') {          // 移動／固守：前往集結點，在附近巡邏並攔截 2.5 km 內的敵機
    const wx = o.type === 'hold' ? s.hx : o.x, wy = o.type === 'hold' ? s.hy : o.y, wz = o.type === 'hold' ? s.hz : o.z;
    if (o.type === 'hold' && !o.set) { o.set = 1; s.hx = s.x; s.hy = s.y; s.hz = s.z; }
    const near = nearest({ x: wx, y: wy, z: wz }, foes, 2500);
    if (near) { tg = s.tgt = near; } else if (tg && (tg.dead || hyp(tg.x - wx, tg.y - wy, tg.z - wz) > 3200)) tg = s.tgt = null;
    if (!tg) { const dist = hyp(wx - s.x, wy - s.y, wz - s.z); if (dist > 700) { turnToward(s, wx, wy, wz, dt, d.turn); moveFwd(s, spd, dt); } else { s.h += 0.45 * dt; s.roll += (-0.5 - s.roll) * dt * 2; moveFwd(s, spd * 0.7, dt); } return; }
  } else if (o && (o.type === 'focus' || o.type === 'tomb')) { tg = s.tgt = o.type === 'tomb' ? tombTarget(s) : o.tgt;
  } else if (o && o.type === 'charge') { if (!tg || tg.dead || s.mt <= 0) { tg = s.tgt = nearest(s, foes, 14000, (e) => e.d.hp > 1000) || nearest(s, foes, 14000); s.mt = rnd(3, 6); }
  } else if (!tg || tg.dead || (s.mt <= 0 && s.mode === 0 && Math.random() < 0.02)) {
    const old = tg;
    if (s.side === 'a') tg = s.tgt = (s.awTgt && !s.awTgt.dead ? s.awTgt : null) || nearest(s, foes, 6000, (e) => e.kind === 'fly') || nearest(s, foes, 9000);
    else { const pf = player.ship && !player.ship.dead && player.ship.isPlayer && Math.random() < 0.18 ? player.ship : null, aw = Math.random() < 0.12 ? awacsUnit() : null;
      tg = s.tgt = pf || aw || (Math.random() < 0.45 ? nearest(s, allies, 4000, (e) => isFgtKind(e.kind)) : null) || nearest(s, allies, 9000, (e) => e.d.hp > 1000) || nearest(s, allies, 12000); }
    s.mt = rnd(4, 9);
    if (s.side === 'a' && tg && tg !== old && !s.isPlayer) radioSay(s, 'lock');
  }
  if (!tg) { turnToward(s, s.x + Math.sin(s.h) * 500, s.y, s.z + Math.cos(s.h) * 500, dt, 0.5); moveFwd(s, spd * 0.7, dt); return; }
  const dx = tg.x - s.x, dy = tg.y - s.y, dz = tg.z - s.z, dist = hyp(dx, dy, dz), big = (tg.d && tg.d.hp > 1000) || tg.isTomb;
  if (s.mode === 1) {                                  // 突破後脫離：朝隨機方向拉開再回頭
    turnToward(s, s.bx, s.by, s.bz, dt, d.turn); moveFwd(s, spd * 1.1, dt); s.mt -= dt;
    if (hyp(s.bx - s.x, s.by - s.y, s.bz - s.z) < 300 || s.mt < -5) { s.mode = 0; s.mt = 0; }
    if (s.side === 'a') exclude(s, TOMB_AURA - 300);
    return;
  }
  const aimP = leadPoint(s, tg, big ? 760 : 1300, V3);
  const err = turnToward(s, aimP.x, aimP.y, aimP.z, dt, d.turn);
  moveFwd(s, dist < 260 ? spd * 0.9 : spd, dt);
  if (s.side === 'a') exclude(s, TOMB_AURA - 300);
  if (err < 0.1 && dist < (big ? 1100 : 900)) { fighterFire(s, tg, dt); if (!s.pursued || G.t - s.pursued > 14) { s.pursued = G.t; if (s.side === 'a' && !s.isPlayer) radioSay(s, 'pursue'); } } else s.cd -= dt;
  if (dist < (big ? tg.rad * 0.7 + 90 : 120)) { s.mode = 1; s.bx = s.x + rnd(-1, 1) * 900 + V2.x * 500; s.by = s.y + rnd(-1, 1) * 500; s.bz = s.z + rnd(-1, 1) * 900; s.mt = 0; }
}
function allyCapitalTarget(s) {
  if (s.awTgt && !s.awTgt.dead && hyp(s.awTgt.x - s.x, s.awTgt.y - s.y, s.awTgt.z - s.z) < 12000) return s.awTgt;
  return nearest(s, enemies, 12000, (e) => e.d.hp > 1000) || nearest(s, enemies, 12000) || null;
}
function aiCapital(s, dt) {
  const d = s.d, foes = s.side === 'a' ? enemies : allies, o = s.side === 'a' ? activeOrder(s) : null;
  s.mt -= dt;
  let fireTarget = null;
  if (s.side === 'a') {
    let wx = 0, wy = 0, wz = 0, sp = d.spd * (s.boostUntil && G.t < s.boostUntil ? 3 : 1), face = null;   // 折躍進場後 15 秒內移動速度 ×3
    if (s.mt <= 0) { s.tgt = allyCapitalTarget(s); s.mt = rnd(2.5, 4.5); }
    const auto = s.tgt && !s.tgt.dead ? s.tgt : null;
    if (s.rally && !o && G.t < s.rally && hyp(s.hx - s.x, s.hy - s.y, s.hz - s.z) > 450) {   // 增援剛抵達：先靠攏到螺絲咕姆／空間站身邊
      wx = s.hx - s.x; wy = s.hy - s.y; wz = s.hz - s.z; const l = hyp(wx, wy, wz) || 1; wx /= l; wy /= l; wz /= l; sp = Math.min(sp * 1.3, l * 0.4 + 2);
      face = auto || { x: s.hx, y: s.hy, z: s.hz };
    } else if (o && o.type === 'move') {
      wx = o.x - s.x; wy = o.y - s.y; wz = o.z - s.z; const l = hyp(wx, wy, wz) || 1;
      if (l > 140) { wx /= l; wy /= l; wz /= l; sp = Math.min(sp, l * 0.3 + 1); face = auto && hyp(auto.x - s.x, auto.y - s.y, auto.z - s.z) < d.range * 1.1 ? auto : { x: o.x, y: o.y, z: o.z }; } else { wx = wy = wz = 0; sp = 0; face = auto; }
    } else if (o && o.type === 'hold') { wx = wy = wz = 0; sp = 0; face = auto;
    } else if (o && (o.type === 'focus' || o.type === 'tomb' || o.type === 'charge')) {
      const tg = o.type === 'tomb' ? tombTarget(s) : o.type === 'focus' ? o.tgt : auto;
      if (tg) {
        const dx = tg.x - s.x, dy = tg.y - s.y, dz = tg.z - s.z, dist = hyp(dx, dy, dz) || 1, engage = d.range * (o.type === 'charge' ? 0.4 : 0.6) + tg.rad * 0.5, lat = ((s.id % 7) - 3) * 160;
        if (o.type === 'tomb') { V.set(s.x - TOMB_POS.x, s.y - TOMB_POS.y, s.z - TOMB_POS.z); if (V.length() < TOMB_AURA + s.rad * 0.5 + 60) { wx = wy = wz = 0; sp = 0; } else if (dist > engage) { wx = dx / dist; wy = dy / dist; wz = dz / dist; } else { wx = wy = wz = 0; sp = 0; } }
        else if (dist > engage) { wx = dx / dist + (-dz / dist) * lat / dist; wy = dy / dist; wz = dz / dist + (dx / dist) * lat / dist; if (o.type === 'charge') sp *= 1.25; }
        else { const side = s.id % 2 ? 1 : -1; wx = -dz / dist * side; wy = (engage - dist) / engage * 0.5; wz = dx / dist * side; sp *= 0.35; }
        face = tg; fireTarget = tg;
      }
    } else if (auto) {     // 預設：主動前壓，到有效射程後繞著目標側移
      const dx = auto.x - s.x, dy = auto.y - s.y, dz = auto.z - s.z, dist = hyp(dx, dy, dz) || 1, engage = d.range * 0.55 + auto.rad * 0.6, lat = ((s.id % 7) - 3) * 160;
      if (dist > engage) { wx = dx / dist + (-dz / dist) * lat / dist; wy = dy / dist; wz = dz / dist + (dx / dist) * lat / dist; }
      else { const side = s.id % 2 ? 1 : -1; wx = -dz / dist * side; wy = (engage - dist) / engage * 0.5; wz = dx / dist * side; sp *= 0.35; }
      face = auto;
    } else {
      wx = s.hx - s.x; wy = s.hy - s.y; wz = s.hz - s.z; const l = hyp(wx, wy, wz) || 1; wx /= l; wy /= l; wz /= l; sp = Math.min(sp, l * 0.3);
      { const tt = nearest(s, enemies, 1e9); face = tt || TOMB_POS; }
    }
    if (LAND.req && s.kind === 'hss') { s.wh = (s.wh || 0) * Math.exp(-dt * 1.5); s.wp = (s.wp || 0) * Math.exp(-dt * 1.5); s.h += s.wh * dt; }   // 有戰機要降落：空間站穩住姿態，航道不會掃動
    else if (face) turnToward(s, face.x, face.y, face.z, dt, d.turn || 0.06);
    const k = 1 - Math.exp(-dt * 0.5);
    s.vx += (wx * sp - s.vx) * k; s.vy += (wy * sp - s.vy) * k; s.vz += (wz * sp - s.vz) * k;
    s.x += s.vx * dt; s.y += s.vy * dt; s.z += s.vz * dt; s.p *= 0.99;
    exclude(s, TOMB_AURA + s.rad * 0.5);
  } else {                // 反物質軍團：朝最近的聯軍大艦推進，接近後減速
    if (s.mt <= 0) { s.tgt = (G.mode === 'clash' && (s.striker || s.id % 2) ? allies.find((a) => a.kind === 'hss' && !a.dead) : null) || nearest(s, allies, 14000, (e) => e.d.hp > 1000) || null; s.mt = 6; }   // 會戰：半數母艦直撲空間站
    const tg = s.tgt && !s.tgt.dead ? s.tgt : null;
    if (tg) { const dist = hyp(tg.x - s.x, tg.y - s.y, tg.z - s.z); turnToward(s, tg.x, tg.y, tg.z, dt, d.turn || 0.06); moveFwd(s, dist > 1500 ? d.spd : d.spd * 0.3, dt); } else moveFwd(s, d.spd * 0.5, dt);
  }
  if (d.noGun || s.doomed) return;
  const manned = s === G.gunShip;   // 砲手操作中的艦：主砲與飛彈交給玩家，防空火網照舊自動
  const isFgt = (e) => e.d.cls === 'fgt', isBig = (e) => e.d.cls !== 'fgt';
  // 主力光束砲（藍：聯軍／紅：反物質軍團）：瞬發的粗光束，優先打大型目標；月球艦改發範圍轟炸的光束泡
  s.bcd = (s.bcd == null ? rnd(0, 2) : s.bcd) - dt;
  if (d.bubble && !manned && s.bcd <= 0) { s.bcd = d.cd * rnd(0.8, 1.2); const tg = fireTarget && fireTarget.isTomb ? fireTarget : bubbleTarget(s, d.range * 1.15); if (tg) launchBubble(s, tg); }   // 螺絲咕姆的範圍轟炸
  s.bmcd = (s.bmcd == null ? rnd(0, 2) : s.bmcd) - dt;
  if (d.beam && !manned && s.bmcd <= 0) {
    s.bmcd = d.beam.cd * rnd(0.8, 1.25);
    const range = d.range * 1.25;
    for (let v = 0; v < d.beam.n; v++) {
      let tg = fireTarget && isBig(fireTarget) && hyp(fireTarget.x - s.x, fireTarget.y - s.y, fireTarget.z - s.z) < range ? fireTarget : null;
      if (!tg && !(o && (o.type === 'focus' || o.type === 'tomb'))) {
        tg = (s.awTgt && !s.awTgt.dead && isBig(s.awTgt) && Math.random() < 0.6 && hyp(s.awTgt.x - s.x, s.awTgt.y - s.y, s.awTgt.z - s.z) < range) ? s.awTgt : randomTarget(s, foes, range, isBig);
        if (!tg && G.tomb && s.side === 'a') { const tt = tombTarget(s); if (hyp(tt.x - s.x, tt.y - s.y, tt.z - s.z) < range) tg = tt; }   // 射程內只剩鐵墓時，自主開火
      }
      if (tg) fireBeamCannon(s, tg, d.beam);
    }
  }
  // 飛彈齊射（仙舟無畏艦）：成串的追蹤飛彈，從舷側發射陣列射出
  if (d.msl && !manned) {
    s.mcd = (s.mcd == null ? rnd(0, 3) : s.mcd) - dt;
    if (s.mcd <= 0) {
      s.mcd = d.msl.cd * rnd(0.8, 1.2); const range = d.range * (d.msl.k || 1.4);
      let tg = fireTarget && isBig(fireTarget) && !fireTarget.isTomb && hyp(fireTarget.x - s.x, fireTarget.y - s.y, fireTarget.z - s.z) < range ? fireTarget : null;
      if (!tg) tg = (s.awTgt && !s.awTgt.dead && isBig(s.awTgt) && hyp(s.awTgt.x - s.x, s.awTgt.y - s.y, s.awTgt.z - s.z) < range) ? s.awTgt : randomTarget(s, foes, range, isBig);
      if (tg) fireShipMissiles(s, tg, d.msl);
    }
  }
  if (d.flak) flakStep(s, foes, dt);   // 防空彈幕：sw-flak.js
}
/** 艦載飛彈：一串追蹤飛彈自發射陣列依序射出（帶散布），沿用玩家飛彈的追蹤與爆炸 */
function fireShipMissiles(s, tg, spec) {   // 垂直發射：從艦背沿艦艇「上方」冷發射，再二段點火轉向目標
  for (let i = 0; i < spec.n; i++) {
    fx.later(i * 0.12, () => {
      if (s.dead || tg.dead) return;
      let ux, uy, uz, sx, sy, sz;
      if (hullSetup(s)) { const B = _hb, a = rnd(-0.6, 0.6) * B.rx, c = rnd(-0.55, 0.55) * B.rz, up = B.ry * 0.95; ux = B.ey.x; uy = B.ey.y; uz = B.ey.z; sx = s.x + B.ex.x * a + B.ez.x * c + ux * up; sy = s.y + B.ex.y * a + B.ez.y * c + uy * up; sz = s.z + B.ex.z * a + B.ez.z * c + uz * up; }
      else { ux = 0; uy = 1; uz = 0; sx = s.x + rnd(-1, 1) * s.rad * 0.4; sy = s.y + s.rad * 0.35; sz = s.z + rnd(-1, 1) * s.rad * 0.4; }
      const tx = rnd(-0.1, 0.1), tz = rnd(-0.1, 0.1), tl = hyp(ux + tx, uy, uz + tz); ux = (ux + tx) / tl; uy /= tl; uz = (uz + tz) / tl;   // 微小散布，齊射時呈扇形
      shots.push({ homing: true, vls: true, stage: 0, age: 0, t1: rnd(0.6, 0.85), cold: rnd(110, 150), ux, uy, uz, dvx: s.vx || 0, dvy: s.vy || 0, dvz: s.vz || 0, w: 0,
        x: sx, y: sy, z: sz, vx: ux * 130, vy: uy * 130, vz: uz * 130, fx: ux, fy: uy, fz: uz, spd: 130, life: 18, big: true, dmg: s.side === 'e' ? spec.dmg * G.enemyDmg : spec.dmg, side: s.side, src: s, tgt: tg });
      fx.emit(sx, sy, sz, 0, 0, 0, 0.9, 0.9, 1, 70, 0.22, 0, 0, 1); if (fx.smoke && !G.lite) fx.smoke(sx, sy, sz, ux * 20, uy * 20, uz * 20, 8, 30, 1.8, [0.85, 0.85, 0.88], 0.6, 0.6);   // 發射口閃光與噴煙
    });
  }
  FPVAudio.missile({ x: s.x, y: s.y, z: s.z });
}
/** 光束砲：持續照射目標約 2 秒、每 0.2 秒結算一次傷害；命中點持續噴出同色粒子與橘色熔融火光 */
const beams = [], BEAM_DUR = 2.0, BEAM_TICK = 0.2;
function fireBeamCannon(s, tg, spec) {
  V2.set(s.x - tg.x, s.y - tg.y, s.z - tg.z).normalize();
  const rr = (tg.rad || 10) * 0.75;
  // 命中點記成相對目標中心的偏移，目標移動時光束會跟著
  beams.push({ s, tg, spec, left: tg.bug ? (s.d.cls === 'cap' ? SWT.beam : 3) : 0, age: 0, tick: 0, lx: rnd(-0.5, 0.5), ly: rnd(-0.4, 0.4), lz: rnd(-0.55, 0.55), ox: V2.x * rr + rnd(-1, 1) * rr * 0.45, oy: V2.y * rr + rnd(-1, 1) * rr * 0.4, oz: V2.z * rr + rnd(-1, 1) * rr * 0.45 });
  const gun = fleet.gunWorld(s, V); fx.emit(gun.x, gun.y, gun.z, 0, 0, 0, spec.col[0], spec.col[1], spec.col[2], spec.w * 2.2, 0.35, 0, 1);
  FPVAudio.cannon({ x: gun.x, y: gun.y, z: gun.z });
  // v3 build 10：主砲開火的砲口閃光環＋蓄能爆發聲
  fx.emit(gun.x, gun.y, gun.z, 0, 0, 0, spec.col[0], spec.col[1], spec.col[2], spec.w * 7, 0.45, 0, 2, 3);
  fx.emit(gun.x, gun.y, gun.z, 0, 0, 0, 1, 1, 1, spec.w * 3.5, 0.2, 0, 1);
  boomLight(gun.x, gun.y, gun.z, 1.1, spec.col);
  // 能量海嘯只給砲手操作的艦與旗艦級，避免幾十艘同時開火糊成一片
  if (s === G.gunShip) FPVAudio.play('beam_fire', { vol: 1.0, wet: 0.15, max: 1 });
  else if (s.d.cls === 'cap' && G.t - (G.tsuT || -9) > 1.6) { G.tsuT = G.t; FPVAudio.play('beam_fire', { pos: { x: gun.x, y: gun.y, z: gun.z }, vol: 1.3, ref: 1500, wet: 0.3, max: 1 }); }
}
/* 光束命中的「電焊噴濺」（參考 Squadron 42）：命中點只有一顆小而亮的白熱點；周圍是大量「細碎的火花片」往外噴灑（速度差很大、拖著飛遠），
 * 顏色對應光束（紅／藍／紫；混少量白熱與暖黃），再加一團很淡的、帶光束色的薄霧。刻意偏美術：火花多而小、不用大光球。 */
function weldSparks(x, y, z, N, w, col, dt) {
  const fr = dt * 60, hotC = [col[0] * 0.25 + 0.75, col[1] * 0.25 + 0.75, col[2] * 0.25 + 0.75], vivid = [Math.min(1, col[0] * 1.15 + 0.12), Math.min(1, col[1] * 1.15 + 0.12), Math.min(1, col[2] * 1.15 + 0.12)];
  fx.emit(x, y, z, 0, 0, 0, hotC[0], hotC[1], hotC[2], Math.max(2.75, w * rnd(0.69, 1.19)), 0.05, 0, 0);                    // 命中亮點（小）
  if (Math.random() < 0.35 * fr) fx.emit(x, y, z, 0, 0, 0, vivid[0], vivid[1], vivid[2], Math.max(4.4, w * rnd(1.25, 2.0)), 0.06, 0, 0);   // 偶爾一次稍大的閃爍
  if (fx.smoke && !G.lite && Math.random() < 0.22 * fr) fx.smoke(x + N.x * w * 0.6, y + N.y * w * 0.6, z + N.z * w * 0.6, N.x * w * 2.5 + rnd(-1, 1) * w, N.y * w * 2.5 + rnd(-1, 1) * w, N.z * w * 2.5 + rnd(-1, 1) * w, Math.max(2, w * 0.7), Math.max(7, w * 2.6), rnd(0.5, 0.9), [col[0] * 0.65 + 0.12, col[1] * 0.65 + 0.12, col[2] * 0.65 + 0.12], 0.5, 0.45);   // 淡薄霧
  const dc = hyp(x - camera.position.x, y - camera.position.y, z - camera.position.z), far = clamp(1600 / (dc + 1), 0.12, 1), grow = 1 / Math.sqrt(far);   // v3 build 42：遠處的命中點減量、放大，看起來一樣密
  let n = 15 * fr * far; n = Math.floor(n) + (Math.random() < n % 1 ? 1 : 0);
  for (let j = 0; j < n; j++) {
    let dx = N.x * rnd(0.2, 1.1) + rnd(-1, 1), dy = N.y * rnd(0.2, 1.1) + rnd(-1, 1), dz = N.z * rnd(0.2, 1.1) + rnd(-1, 1); const dl = hyp(dx, dy, dz) || 1;
    if (dx * N.x + dy * N.y + dz * N.z < 0) { dx = -dx; dy = -dy; dz = -dz; }   // 只往表面外飛
    dx /= dl; dy /= dl; dz /= dl;
    const r = Math.random(), c = r < 0.6 ? vivid : r < 0.85 ? hotC : [1.0, 0.78, 0.35], sp = w * (r < 0.2 ? rnd(14, 34) : rnd(3, 20)) * rnd(0.6, 1.25);
    fx.emit(x, y, z, dx * sp, dy * sp, dz * sp, c[0], c[1], c[2], Math.max(1.0, w * rnd(0.07, 0.14)) * grow, rnd(0.35, 1.1), 1.6);   // 火花碎片（小點，拖著飛遠）
    if (j % 4 === 0) fx.beam(x, y, z, x + dx * sp * 0.07, y + dy * sp * 0.07, z + dz * sp * 0.07, { color: c, width: Math.max(0.4, w * 0.05), dur: rnd(0.04, 0.09), len: 0 });   // 少量短曳光
  }
}
function stepBeams(dt) {
  for (let i = beams.length - 1; i >= 0; i--) {
    const b = beams[i], s = b.s, tg = b.tg, sp = b.spec;
    if (s.dead || (tg.dead && !tg.isTomb && !tg.bug)) { if (b.burn) SWDamage.burnEnd(tg, b.burn); beams.splice(i, 1); continue; }
    b.age += dt; if (b.age > BEAM_DUR) { beams.splice(i, 1); continue; }
    if (tg.isTomb) { tombTarget(s); }
    const gun = fleet.gunWorld(s, V), gx = gun.x, gy = gun.y, gz = gun.z, col = sp.col, w = sp.w;
    if (tg.bug) { SWARM.beam(b, gx, gy, gz, dt); continue; }
    let tx = tg.x + b.ox, ty = tg.y + b.oy, tz = tg.z + b.oz, hullN = false;
    if (!tg.isTomb && tg.d && tg.d.hp > 1000 && hullSetup(tg)) {   // 光束打在艦體表面：瞄準艦身內的一點，取射線進入艦體橢球的位置
      const B = _hb, ax = tg.x + B.ex.x * b.lx * B.rx + B.ey.x * b.ly * B.ry + B.ez.x * b.lz * B.rz, ay = tg.y + B.ex.y * b.lx * B.rx + B.ey.y * b.ly * B.ry + B.ez.y * b.lz * B.rz, az = tg.z + B.ex.z * b.lx * B.rx + B.ey.z * b.ly * B.ry + B.ez.z * b.lz * B.rz;
      const dx_ = ax - gx, dy_ = ay - gy, dz_ = az - gz, t = hullRay(tg, gx, gy, gz, dx_, dy_, dz_);
      if (t >= 0) { tx = gx + dx_ * t; ty = gy + dy_ * t; tz = gz + dz_ * t; hullN = true; }
    }
    if (!tg.isTomb && tg.d && tg.d.hp > 1000) {   // v3 build 94：命中點沿著船殼慢慢拖行，留下熔痕
      if (b.trk === undefined) b.trk = hyp(tx - camera.position.x, ty - camera.position.y, tz - camera.position.z) > 5500 + tg.rad ? null : /* 五公里外看不到拖行，省下來 */ SWDamage.track(tg, tx, ty, tz, clamp((fleet.kinds[tg.kind] ? fleet.kinds[tg.kind].size.z * (tg.scale || 1) : 200) * .11, 18, 120));
      if (b.trk) { const u = Math.min(1, b.age / BEAM_DUR), h = SWDamage.trackAt(tg, b.trk, u); tx = h[0]; ty = h[1]; tz = h[2]; _hb.nx = h[3]; _hb.ny = h[4]; _hb.nz = h[5]; hullN = true; if (!b.burn && b.burn !== null && tg.sh <= 0 && u < .9) b.burn = SWDamage.burn(tg, b.trk, u, BEAM_DUR - b.age, Math.max(1.2, w * .22)); }
    }
    const k = b.age < 0.15 ? b.age / 0.15 : b.age > BEAM_DUR - 0.25 ? Math.max(0.05, (BEAM_DUR - b.age) / 0.25) : 1;   // 開火漸強、收束漸弱
    const fl = 1 + Math.sin(G.t * 40 + s.id) * 0.12;
    fx.beam(gx, gy, gz, tx, ty, tz, { color: col, width: w * k * fl, dur: Math.max(dt * 1.8, 0.04), len: 0 });
    fx.beam(gx, gy, gz, tx, ty, tz, { color: [col[0] * 0.5 + 0.5, col[1] * 0.5 + 0.5, col[2] * 0.5 + 0.5], width: w * 0.16 * k, dur: Math.max(dt * 1.8, 0.04), len: 0 });
    // 命中點：同色粒子噴濺 + 橘色火光（燒熔感）
    // v2：不再在命中點放大塊柔光（那就是畫面上一團團大光芒的來源）；只噴與光束同色的熔渣與火花
    // v2：命中點改成「火花噴濺」——從受擊表面朝射手方向噴出的一束細小火花（高速、有阻力、很快熄滅），加少量慢速熔渣；不再冒大團火球
    if (hullN) V3.set(_hb.nx, _hb.ny, _hb.nz); else V3.set(s.x - tx, s.y - ty, s.z - tz).normalize();   // 表面外法線（艦體橢球法線；無橢球時近似為朝向射手）
    fx.emit(gx, gy, gz, 0, 0, 0, col[0], col[1], col[2], w * 3.2 * k * fl, 0.05, 0, 0);   // 砲口持續輝光
    b.hx = tx; b.hy = ty; b.hz = tz; weldSparks(tx, ty, tz, V3, w, col, dt);
    if (b.burn && Math.random() < dt * 14 && hyp(tx - camera.position.x, ty - camera.position.y, tz - camera.position.z) < 4500) { const e = tg.side === 'e'; fx.emit(tx, ty, tz, (tg.vx || 0) + V3.x * rnd(4, 16) + rnd(-7, 7), (tg.vy || 0) + V3.y * rnd(4, 16) + rnd(-7, 7), (tg.vz || 0) + V3.z * rnd(4, 16) + rnd(-7, 7), e ? 1.1 : 1.9, e ? .5 : .75, e ? 1.9 : .16, w * rnd(.10, .2), rnd(1.1, 2.4), .5); }   // 甩出來的熔滴：慢、亮、飄得久
    b.tick += dt;
    if (b.tick >= BEAM_TICK) {
      b.tick -= BEAM_TICK; const dmg = sp.dmg * BEAM_TICK / BEAM_DUR;
      if (tg.isTomb) ironDmg += dmg; else damage(tg, dmg, tx, ty, tz, s);
    }
  }
}
/* 螺絲咕姆的範圍轟炸：緩慢飛行的巨型光束泡，抵達後引爆成大範圍衝擊球（經典版的招牌武器） */
const bubbles = [], blasts = [];
function bubbleTarget(s, range) {   // 挑「周圍敵艦最密集」的大型敵艦，轟炸才划算
  let best = null, bs = -1;
  for (let k = 0; k < 14; k++) {
    const e = enemies[(Math.random() * enemies.length) | 0]; if (!e || e.dead) continue;
    const dd = hyp(e.x - s.x, e.y - s.y, e.z - s.z); if (dd > range) continue;
    let n = 0; for (let i = 0; i < enemies.length; i++) { const q = enemies[i]; if (!q.dead && hyp(q.x - e.x, q.y - e.y, q.z - e.z) < 900) n += q.d.cls === 'fgt' ? 1 : 4; }
    if (n > bs) { bs = n; best = e; }
  }
  return best;
}
function launchBubble(s, tg) {
  const lp = leadPoint(s, tg, 300, V3), b = { x: s.x, y: s.y, z: s.z, tx: lp.x, ty: lp.y, tz: lp.z, tomb: !!tg.isTomb, spd: 300, age: 0, src: s, r: 950, dmg: 15000 };
  bubbles.push(b); fx.emit(s.x, s.y, s.z, 0, 0, 0, 1, 0.85, 0.35, 600, 0.5, 0, 0, 1); FPVAudio.cannon({ x: s.x, y: s.y, z: s.z });
}
function detonateBubble(b) {
  const x = b.x, y = b.y, z = b.z;
  fx.explode(x, y, z, 7, true, 16); boomLight(x, y, z, 8, [1, 0.8, 0.4]); FPVAudio.explode(11, { x, y, z }); blasts.push({ x, y, z, age: 0, r: b.r });
  for (let i = 0; i < 60; i++) { const a = rnd(0, TAU), sp = rnd(120, 420), u = rnd(-0.7, 0.7); fx.emit(x, y, z, Math.cos(a) * sp, u * sp, Math.sin(a) * sp, 1, rnd(0.8, 1), rnd(0.3, 0.7), rnd(10, 22), rnd(0.6, 1.4), 1.6); }
  if (b.tomb) { ironDmg += 9000; return; }
  for (let i = 0; i < enemies.length; i++) { const e = enemies[i]; if (e.dead) continue; const dd = hyp(e.x - x, e.y - y, e.z - z); if (dd < b.r + e.rad) damage(e, b.dmg * (1 - dd / (b.r + e.rad)) + 900, e.x, e.y, e.z, b.src); }
}
function stepBubbles(dt) {
  for (let i = bubbles.length - 1; i >= 0; i--) {
    const b = bubbles[i]; b.age += dt;
    const dx = b.tx - b.x, dy = b.ty - b.y, dz = b.tz - b.z, d = hyp(dx, dy, dz) || 1;
    if (d <= b.spd * dt + 20) { detonateBubble(b); bubbles.splice(i, 1); continue; }
    b.x += dx / d * b.spd * dt; b.y += dy / d * b.spd * dt; b.z += dz / d * b.spd * dt;
    fx.emit(b.x, b.y, b.z, rnd(-30, 30), rnd(-30, 30), rnd(-30, 30), 1, rnd(0.75, 0.95), 0.3, rnd(70, 130), 0.5, 2);
    if (b.age > 40) bubbles.splice(i, 1);
  }
  for (let i = blasts.length - 1; i >= 0; i--) { blasts[i].age += dt; if (blasts[i].age > 1.6) blasts.splice(i, 1); }
}
function aiAwacs(s, dt) {   // 預警機：待在環形陣的外側盤旋，敵人逼近就往外後撤
  const hss = allies.find((a) => a.kind === 'hss' && !a.dead), base = hss || { x: TOMB_POS.x, y: TOMB_POS.y, z: TOMB_POS.z + 8200 };
  V3.set(base.x - TOMB_POS.x, base.y - TOMB_POS.y, base.z - TOMB_POS.z).normalize();
  let tx = base.x + V3.x * 2600 + Math.sin(G.t * 0.03 + s.id) * 900, ty = base.y + V3.y * 2600 + 300, tz = base.z + V3.z * 2600 + Math.cos(G.t * 0.03 + s.id) * 900;
  const near = nearest(s, enemies, 3000);
  if (near) { V.set(s.x - near.x, s.y - near.y, s.z - near.z).normalize(); tx = s.x + V.x * 2000; ty = s.y + V.y * 2000; tz = s.z + V.z * 2000; }
  turnToward(s, tx, ty, tz, dt, s.d.turn); moveFwd(s, s.d.spd * (near ? 1.2 : 0.6), dt);
}
function separateCaps() {   // 大艦互相排斥，避免前壓時疊在一起
  const L = [];
  for (let i = 0; i < allies.length; i++) { const s = allies[i]; if (!s.dead && s.d.hp > 1000) L.push(s); }
  for (let i = 0; i < enemies.length; i++) { const s = enemies[i]; if (!s.dead && s.d.hp > 1000) L.push(s); }
  for (let i = 0; i < L.length; i++) for (let j = i + 1; j < L.length; j++) {
    const a = L[i], b = L[j]; if (a === moonShip || b === moonShip) continue; const dx = b.x - a.x, dy = b.y - a.y, dz = b.z - a.z, min = (a.rad + b.rad) * 0.85, d2 = dx * dx + dy * dy + dz * dz;
    if (d2 < min * min && d2 > 1) { const dd = Math.sqrt(d2), push = (min - dd) * 0.12 / dd; a.x -= dx * push; a.y -= dy * push; a.z -= dz * push; b.x += dx * push; b.y += dy * push; b.z += dz * push; }
  }
  for (const u of allies) moonPush(u, u.rad || 0);
  for (const u of enemies) moonPush(u, u.rad || 0);
}
/* ═════════ 預警機資料鏈：目標分配、感測分享、飛行員建議目標 ═════════ */
function allocateTargets() {
  const A = awacsUnit(); allocN++;
  if (!A) { for (const u of allies) u.awTgt = null; player.suggest = null; return; }
  const hvt = allies.filter((a) => !a.dead && (a.kind === 'hss' || a.kind === 'moon' || a.kind === 'awacs'));
  for (const e of enemies) {
    if (e.dead) continue; e.load = 0;
    let near = 1e9; for (const h of hvt) near = Math.min(near, hyp(e.x - h.x, e.y - h.y, e.z - h.z));
    e.threat = (e.kind === 'whale' ? 45 : 12) + 40 * clamp(1 - near / 5000, 0, 1) + (e.tgt && e.tgt.d && e.tgt.d.hp > 10000 ? 10 : 0);
  }
  const units = allies.filter((u) => !u.dead && !u.isPlayer && u.kind !== 'awacs' && !activeOrder(u));
  for (let i = units.length - 1; i > 0; i--) { const j = (Math.random() * (i + 1)) | 0; const tmp = units[i]; units[i] = units[j]; units[j] = tmp; }
  for (const u of units) {
    const rng = isFgtKind(u.kind) ? 2600 : u.d.range * 1.3; let best = null, bs = -1e9;
    for (const e of enemies) {
      if (e.dead) continue; const dist = hyp(e.x - u.x, e.y - u.y, e.z - u.z); if (dist > rng) continue;
      const capacity = Math.max(1, Math.ceil(e.hp / (isFgtKind(u.kind) ? 400 : 4000))), score = e.threat * 0.6 - dist / rng * 20 - (e.load / capacity) * 25 - (u.kind === 'fgt' && e.d.hp > 1000 ? 15 : 0);
      if (score > bs) { bs = score; best = e; }
    }
    u.awTgt = best; if (best) best.load++;
  }
  // 給飛行員的建議目標：玩家附近威脅最高者
  const P = player; let best = null, bs = -1e9;
  for (const e of enemies) { if (e.dead) continue; const dist = hyp(e.x - P.pos.x, e.y - P.pos.y, e.z - P.pos.z); if (dist > 5200) continue; const sc = e.threat - dist / 80; if (sc > bs) { bs = sc; best = e; } }
  P.suggest = best;
}
function datalinkRange() { return awacsUnit() ? 20000 : 6000; }
function awacsLifecycle() {
  if (!awacsUnit() && G.awacsPending && G.t >= G.awacsPending && G.doom === 0) {
    G.awacsPending = 0; const s = mkShip('awacs', rnd(-800, 800), 700, 3600, Math.PI);
    say(s.cs + ' online — datalink restored, taking over target allocation', s.cs + ' 上線——資料鏈恢復，接管目標分配', false);
  }
}

/* ═════════ 玩家：飛行、武器、支援呼叫、重生 ═════════ */
function spawnPlayer(where) {   // 'front'：環形陣上的 HSS 旁｜'hss'：從 HSS 機庫起飛
  const P = player, hss = allies.find((s) => s.kind === 'hss' && !s.dead);
  if (where === 'hss' && launchAllowed() && launchBegin(LAUNCH.pref === 'auto' && LAUNCH.count === 0 && G.mode !== 'script')) return;   // v3 build 34：彈射出擊
  if (where === 'hss' && hss) { V.set(hss.x - TOMB_POS.x, hss.y - TOMB_POS.y, hss.z - TOMB_POS.z).normalize(); P.pos.set(hss.x + V.x * 760 + rnd(-200, 200), hss.y + V.y * 760 + rnd(-100, 100), hss.z + V.z * 760 + rnd(-200, 200)); }
  else { const q = ringPos(7400, 0.25, 0.05); P.pos.set(q[0], q[1], q[2]); }
  V.set(TOMB_POS.x - P.pos.x, TOMB_POS.y - P.pos.y, TOMB_POS.z - P.pos.z).normalize(); P.q.setFromUnitVectors(AXZ, V); P.vel.copy(V).multiplyScalar(60); P.w.set(0, 0, 0);
  P.thr = 0.45; P.shield = P.shieldMax; P.hull = P.hullMax; P.energy = 100; P.heat = 100; P.missiles = 8; P.needSupply = false; P.resT = 0; P.resting = false; P.dead = false; P.target = null;
  if (G.deaths > 0 || where === 'hss') FPVAudio.respawn();
  const s = mkShip(Math.random() < 0.5 ? 'fgt' : 'ifgt', P.pos.x, P.pos.y, P.pos.z, 0); s.isPlayer = true; s.q = P.q; s.hidden = cam.mode === 'cockpit'; P.ship = s; if (!P.orig || P.orig.dead) { P.orig = s; s.isOrig = true; }
}
function hurtPlayer(dmg, x, y, z) {
  if (player.dead || DYING.on || LAUNCH.on || !player.ship) return; if (x != null) { V.set(player.pos.x - x, player.pos.y - y, player.pos.z - z).normalize().applyQuaternion(QT.copy(player.q).invert()); const k = Math.min(1.4, 0.25 + dmg * 0.03); povKick(V.x * k * 0.6, V.y * k * 0.5, V.z * k * 0.6, -V.y * k * 0.8, V.x * k * 0.9, -V.x * k * 1.3); } player.lastHit = G.t; HANDS.hit = Math.min(1.6, HANDS.hit + 0.35 + dmg * 0.02); if (dmg > 25) HANDS.act('brace'); cam.shake = Math.min(1.6, cam.shake + dmg * 0.02 + 0.2);
  if (player.shield > 0) { const a = Math.min(player.shield, dmg); player.shield -= a; dmg -= a; FPVAudio.shield(); flash(0.35, true); hurtK = Math.min(1, hurtK + 0.06); }
  if (dmg > 0) { player.hull -= dmg; hurtK = Math.min(1, hurtK + 0.3 + dmg * 0.01); FPVAudio.hit(); flash(0.9); if (player.hull <= 0) { if (G.role === 'pilot' && cam.mode === 'cockpit' && G.doom === 0) dyingStart(); else playerDie(); } }
}
function playerDie(silent) {   // silent：演出中戰機已經炸過了（太空漂流）
  const P = player, s = P.ship; if (cam.mode === 'chase' && DIR.pref && G.role === 'pilot' && !DIR.on) DIR.play([{ type: 'orbit', at: { x: s.x, y: s.y, z: s.z }, dur: 3.4, d0: 60, d1: 150, az: Math.random() * 6, sweep: .7, el0: .2, fov: [40, 50], hand: 1.5, dof: .4 }], { bars: false }); P.dead = true; P.respawn = 5; s.dead = true; s.hidden = true; G.deaths++;
  if (!silent) { fx.explode(s.x, s.y, s.z, 1.6, false, 1.3); FPVAudio.explode(3); if (cam.mode !== 'cockpit') { WRECK.onBoom = null; WRECK.spawn(s, P.vel, P.w, null, Math.random() < .5 ? 1 : -1); } } say('Pilot lost. Re-deploying from the HSS hangar…', '飛行員陣亡，正從 HSS 機庫重新部署…', true);
  const i = allies.indexOf(s); if (i >= 0) allies.splice(i, 1);
  if (s.isOrig) P.orig = null;
}
function stepPlayer(dt) {
  const k = input.keys, P = player;
  if (G.role !== 'pilot') return;
  if (LAUNCH.on) { if (DIR.on) { railFrame(LAUNCH.st0); launchPose(); return; } launchStep(dt); return; }
  if (DYING.on) { dyingStep(dt); return; }
  if (!P.dead && LAND.req && landStep(dt)) return;
  if (P.dead) { if (G.impacted || G.fpEnd || G.doom > 0) return; P.respawn -= dt; if (P.respawn <= 0) spawnPlayer('hss'); return; }
  if (WALK.on) walkStep(dt);
  const live = G.control && !WALK.on;
  const sens = 0.0016, inv = P.invert ? -1 : 1;
  let tx = live ? clamp(input.my * sens / dt * inv, -1.7, 1.7) : 0, ty = live ? clamp(-input.mx * sens / dt, -1.5, 1.5) : 0;
  if (live) { tx += ((k.ArrowUp ? 1 : 0) - (k.ArrowDown ? 1 : 0)) * -1.2 * inv; ty += ((k.ArrowLeft ? 1 : 0) - (k.ArrowRight ? 1 : 0)) * 1.1; }
  const tz = live ? ((k.KeyE ? 1 : 0) - (k.KeyQ ? 1 : 0)) * 2.0 : 0;
  input.mx = input.my = 0;
  const kk = 1 - Math.exp(-dt * 7); P.w.x += (tx - P.w.x) * kk; P.w.y += (ty - P.w.y) * kk; P.w.z += (tz - P.w.z) * kk;
  QT.setFromAxisAngle(AXX, P.w.x * dt); P.q.multiply(QT); QT.setFromAxisAngle(AXY, P.w.y * dt); P.q.multiply(QT); QT.setFromAxisAngle(AXZ, P.w.z * dt); P.q.multiply(QT); P.q.normalize();
  if (live) { if (k.KeyW) P.thr = Math.min(1, P.thr + dt * 0.5); if (k.KeyS) P.thr = Math.max(0, P.thr - dt * 0.5); if (k.KeyX) P.thr = Math.max(0, P.thr - dt * 2.5); }
  const wasBoost = P.boost; P.boost = live && !!k.ShiftLeft && P.energy > 4 && P.thr > 0.05; if (P.boost && !wasBoost) FPVAudio.boost(); P.energy = clamp(P.energy + (P.boost ? -26 : 11) * dt, 0, 100);
  const vmax = 170, vt = P.thr * vmax * (P.boost ? 2.4 : 1);
  const sx = live ? ((k.KeyA ? 1 : 0) - (k.KeyD ? 1 : 0)) * 55 : 0, sy = live ? ((k.KeyR ? 1 : 0) - (k.KeyF ? 1 : 0)) * 55 : 0;   // 本地 +X 為艦左
  V.set(sx, sy, vt).applyQuaternion(P.q);
  if (P.assist) { const a = 1 - Math.exp(-dt * (k.KeyX ? 2.4 : 1.1)); P.vel.lerp(V, a); }
  else { V.set(sx * 0.6, sy * 0.6, (P.thr * 90 * (P.boost ? 2.4 : 1))).applyQuaternion(P.q); P.vel.addScaledVector(V, dt); if (P.vel.length() > 420) P.vel.setLength(420); }
  if (DBG.aim && P.target && !P.target.dead) { V.set(P.target.x - P.pos.x, P.target.y - P.pos.y, P.target.z - P.pos.z).normalize(); QT.setFromUnitVectors(AXZ, V); P.q.copy(QT); }
  P.pos.addScaledVector(P.vel, dt);
  if (moonPush(P.pos, 25)) { V.set(P.pos.x - moonShip.x, P.pos.y - moonShip.y, P.pos.z - moonShip.z).normalize(); const vn = P.vel.dot(V); if (vn < 0) P.vel.addScaledVector(V, -vn); }   // 貼著球殼滑行
  const dc = P.pos.distanceTo(TOMB_POS); let msg = '';
  if (dc > ARENA_R) { P.vel.addScaledVector(V.copy(P.pos).sub(TOMB_POS).normalize(), -140 * dt); msg = 'leave'; }
  const dt_ = V.copy(P.pos).sub(TOMB_POS).length();
  if (G.tomb && dt_ < TOMB_AURA) { P.vel.addScaledVector(V.copy(P.pos).sub(TOMB_POS).normalize(), 220 * dt); msg = 'zone'; }
  setCenter(msg, !!msg);
  if (G.t - P.lastHit > 4) P.shield = Math.min(P.shieldMax, P.shield + 55 * dt);
  if (P.hull < P.hullMax * 0.35) FPVAudio.alarm();
  P.heat = clamp(P.heat + 24 * dt, 0, 100); P.fireCd -= dt; P.mslCd -= dt; P.supCd -= dt; P.mslT += dt; stepResupply(dt);
  const s = P.ship; s.x = P.pos.x; s.y = P.pos.y; s.z = P.pos.z; s.vx = P.vel.x; s.vy = P.vel.y; s.vz = P.vel.z; s.thr = P.thr + (P.boost ? 0.5 : 0); s.q = P.q;
  if (live && (input.lmb || k.Space) && P.fireCd <= 0 && P.heat > 8) playerFire();
  if (live && (input.rmb || k.ControlLeft) && P.mslCd <= 0) playerMissile();
  cam.shake *= Math.exp(-dt * 5);
}
let gunSide = 0;
function playerFire() {
  const P = player, s = P.ship; P.fireCd = 0.11; P.heat -= 3.2; gunSide = (gunSide + 1) % 4;
  fleet.gunWorld(s, V); s.gi = gunSide - 1; const gun = fleet.gunWorld(s, V);
  V2.set(0, 0, 1).applyQuaternion(P.q);
  let tx_ = P.pos.x + V2.x * 900, ty_ = P.pos.y + V2.y * 900, tz_ = P.pos.z + V2.z * 900;
  const T_ = P.target;
  if (T_ && !T_.dead) { const l = leadPoint({ x: gun.x, y: gun.y, z: gun.z }, T_, 1900, V3); const ang = V3.clone().sub(P.pos).normalize().dot(V2); if (ang > 0.985) { tx_ = l.x; ty_ = l.y; tz_ = l.z; } }
  V3.set(tx_ - gun.x, ty_ - gun.y, tz_ - gun.z).normalize();
  fire(s, gun.x, gun.y, gun.z, V3.x, V3.y, V3.z, 1900 + P.vel.length() * 0.3, 16, 0.42, 26, s.kind === 'ifgt' ? [1.5, 0.42, 0.22] : [0.35, 0.95, 1.6], 2.1);
  FPVAudio.fire('player', { pan: gunSide < 2 ? -0.35 : 0.35 }); muzzleFx(gun, s.kind);
}
/* 飛彈補給：剩 2 發以下開始亮 HUD 並導引到最近的補給艦（HSS／無畏艦／仙舟無畏艦），靠近停留 2 秒補滿 */
const RESUPPLY_TIME = 2.0, SUPPLY_KINDS = ['hss', 'xzd'];
function supplyShip() {
  let best = null, bd = 1e18; const P = player;
  for (const a of allies) { if (a.dead || SUPPLY_KINDS.indexOf(a.kind) < 0) continue; const d = hyp(a.x - P.pos.x, a.y - P.pos.y, a.z - P.pos.z); if (d < bd) { bd = d; best = a; } }
  return best;
}
function stepResupply(dt) {
  const P = player;
  if (P.missiles > 2 && !P.needSupply) { P.resT = 0; P.supplyTgt = null; return; }
  if (P.missiles <= 2) P.needSupply = true;
  const sh = supplyShip(); P.supplyTgt = sh; if (!sh) { P.resT = 0; return; }
  const d = hyp(sh.x - P.pos.x, sh.y - P.pos.y, sh.z - P.pos.z);
  if (d < sh.rad + 450) {
    P.resT += dt; P.resting = true;
    if (P.resT >= RESUPPLY_TIME) { P.missiles = 8; P.needSupply = false; P.resT = 0; P.resting = false; P.supplyTgt = null; FPVAudio.lock(true); say('Missiles resupplied', '飛彈補給完成', false); hudNote(L().resupplied, '#7dffb0'); }
  } else { P.resT = Math.max(0, P.resT - dt * 2); P.resting = false; }
}
function playerMissile() {
  const P = player; if (P.missiles <= 0 || !P.target || P.target.dead) return;
  P.mslCd = 0.8; P.missiles--; V2.set(0, 0, 1).applyQuaternion(P.q);
  shots.push({ homing: true, x: P.pos.x + V2.x * 12, y: P.pos.y - 3, z: P.pos.z + V2.z * 12, vx: P.vel.x, vy: P.vel.y, vz: P.vel.z, fx: V2.x, fy: V2.y, fz: V2.z, spd: Math.max(150, P.vel.length()), life: 9, dmg: 420, side: 'a', src: P.ship, tgt: P.target });
  FPVAudio.missile(); HANDS.act('missile'); muzzleFx(null, P.ship.kind);
}
function cycleTarget(mode) {
  const prev = player.target, P = player;
  if (G.role === 'pilot' && !DBG.aim) HANDS.act('flip');
  if (mode === 'awacs') { if (P.suggest && !P.suggest.dead) P.target = P.suggest; FPVAudio.lock(P.target && P.target !== prev); return; }
  const list = foes().filter((e) => !e.dead && hyp(e.x - P.pos.x, e.y - P.pos.y, e.z - P.pos.z) < 6000); if (!list.length) { P.target = null; return; }
  V2.set(0, 0, 1).applyQuaternion(P.q);
  if (mode === 'reticle') { let b = null, bs = -2; list.forEach((e) => { V.set(e.x - P.pos.x, e.y - P.pos.y, e.z - P.pos.z); const dist = V.length(); const sc = V.normalize().dot(V2) - dist * 0.00002 + (e.d.hp > 1000 ? 0.0 : 0.02); if (sc > bs) { bs = sc; b = e; } }); P.target = b; }
  else { list.sort((a, b) => hyp(a.x - P.pos.x, a.y - P.pos.y, a.z - P.pos.z) - hyp(b.x - P.pos.x, b.y - P.pos.y, b.z - P.pos.z)); const i = list.indexOf(P.target); P.target = list[(i + 1) % list.length]; }
  FPVAudio.lock(P.target && P.target !== prev);
}
/** 飛行員呼叫支援（空軍資料鏈）：只有「目標在自己射程內、且在資料鏈範圍內」的友軍才會響應。 */
function callSupport(type) {
  const P = player, tg = P.target; if (!tg || tg.dead) return { ok: false, why: 'noTarget' };
  if (P.supCd > 0) return { ok: false, why: 'cooling' };
  const R = datalinkRange(), cap = awacsUnit() ? 12 : 6, list = [];
  for (const u of allies) {
    if (u.dead || u.isPlayer || u.kind === 'awacs') continue;
    if (hyp(u.x - P.pos.x, u.y - P.pos.y, u.z - P.pos.z) > R) continue;
    const reach = isFgtKind(u.kind) ? 2600 : u.d.range * 1.15, dd = hyp(u.x - tg.x, u.y - tg.y, u.z - tg.z);
    if (dd <= reach) list.push({ u, dd });
  }
  if (!list.length) return { ok: false, why: 'noOne' };
  list.sort((a, b) => a.dd - b.dd); const chosen = list.slice(0, cap), n = { fgt: 0, ship: 0, cap: 0 };
  chosen.forEach((c) => { n[c.u.d.cls === 'fgt' ? 'fgt' : c.u.d.cls === 'cap' ? 'cap' : 'ship']++; });
  issueOrder(chosen.map((c) => c.u), { type: type === 'focus' ? 'focus' : 'charge', tgt: tg, until: G.t + 30 });
  P.supCd = awacsUnit() ? 8 : 16;
  chosen.slice(0, 2).forEach((c, i) => fx.later(0.8 + i * 0.9, () => { if (!c.u.dead) radioSay(c.u, i ? 'pursue' : 'lock', true); }));
  return { ok: true, n, total: chosen.length };
}

/* ═════════ 角色切換：指揮官 ⇄ 飛行員 ═════════ */
function releaseToAI(s) {   // 玩家離開座艙：戰機交給 AI 當僚機
  if (!s || s.dead) return;
  V.set(0, 0, 1).applyQuaternion(player.q); s.h = Math.atan2(V.x, V.z); s.p = Math.asin(clamp(V.y, -1, 1)); s.roll = 0; s.q = null; s.isPlayer = false; s.hidden = false;
  s.spd = Math.max(95, player.vel.length()); s.vx = player.vel.x; s.vy = player.vel.y; s.vz = player.vel.z; s.mode = 0; s.mt = 0; s.order = null; s.thr = 0.6;
}
function seizeControl(s) {   // 玩家接手一架戰機
  const P = player; P.ship = s; s.isPlayer = true; s.q = P.q; s.order = null; s.tgt = null;
  P.pos.set(s.x, s.y, s.z); FWD(s, V); P.q.setFromUnitVectors(AXZ, V); const sp = Math.max(60, hyp(s.vx, s.vy, s.vz)); P.vel.copy(V).multiplyScalar(sp); P.w.set(0, 0, 0); P.thr = clamp(sp / 170, 0.2, 0.8);
  P.dead = false; P.shield = P.shieldMax; P.hull = Math.max(P.hullMax * 0.6, s.hp / s.hpMax * P.hullMax); s.hidden = cam.mode === 'cockpit'; P.target = null;
}
function setRole(role, choice) {   // choice（切到飛行員時）：'orig' 回原機｜'hss' 從 HSS 重新起飛
  if (G.role === role && !choice) return;
  const P = player; walkEnd(); launchAbort(false); dyingCancel();
  if (role !== 'gunner') G.gunShip = null;
  if (role === 'commander') {
    if (P.ship && !P.dead && P.ship.isPlayer) releaseToAI(P.ship);
    G.role = 'commander'; FPVAudio.setScale(6);
  } else if (role === 'gunner') {
    const sh = gunPick(selectedAlive()); if (!sh) return;
    if (P.ship && !P.dead && P.ship.isPlayer) releaseToAI(P.ship);
    G.role = 'gunner'; FPVAudio.setScale(3); gunMan(sh);
  } else {
    G.role = 'pilot'; FPVAudio.setScale(1);
    if (choice === 'orig' && P.orig && !P.orig.dead) seizeControl(P.orig);
    else spawnPlayer('hss');
    cam.mode = cam.mode || 'cockpit'; chaseInit = false;
  }
  uiRoleChanged();
}

function flybys() {   // 敵機貼近玩家高速掠過時的「咻」聲
  const P = player; if (G.role !== 'pilot' || P.dead) return;
  for (let i = 0; i < enemies.length; i++) {
    const e = enemies[i]; if (e.dead || e.kind !== 'fly' || (e.flyT || 0) > G.t) continue;
    const dx = e.x - P.pos.x, dy = e.y - P.pos.y, dz = e.z - P.pos.z;
    if (dx * dx + dy * dy + dz * dz < 130 * 130) { e.flyT = G.t + 4; FPVAudio.flyby(e); }
  }
}
/* ═════════ 導演：劇本事件、末日、每幀步進 ═════════ */
/* 結局過場前（畫面全黑時）收掉第一人稱：座艙、發射軌道、走動、墜毀演出。玩家的戰機留在艦隊裡，之後一起被衝擊波炸毀 */
function endFirstPerson() {
  G.fpEnd = true; walkEnd(); dyingCancel(); if (LAUNCH.on) launchRelease(true); const s = player.ship; if (s) s.hidden = false; player.boost = false; setVeil('#000', 1, 0);
}
function doomStep(dt) {
  if (G.t >= T.FLASH + 1.3 && !G.fpEnd && G.role === 'pilot') endFirstPerson();
  if (G.t >= T.FLASH && !G.flashed) { G.flashed = true; G.control = false; uiFlashStart(); }
  if (G.t >= T.DOOM && G.doom === 0) { G.doom = 1; uiDoomStart(); }
  if (G.t >= T.IMPACT && !G.impacted) { G.impacted = true; G.waveR = 0; cam.shake = 5; FPVAudio.explode(14); uiImpact(); }
  if (G.impacted) {
    G.waveR += (2300 + (G.t - T.IMPACT) * 140) * dt;
    let big = 0;
    const kill = (arr) => { for (let i = 0; i < arr.length; i++) { const s = arr[i]; if (s.dead) continue; const d = hyp(s.x - TOMB_POS.x, s.y - SWORD_END, s.z - WAVE_Z); if (d <= G.waveR) { if (s.d.boom >= 3 && big++ > 4) continue; if (s.isPlayer) player.dead = true; killShip(s, null); } } };
    kill(allies); kill(enemies);
  }
  if (G.t >= T.WHITE && !G.white) { G.white = true; uiWhite(); }
  if (G.t >= T.END && !G.ended) { G.ended = true; uiEnd(); }
}
function stepWorld(dt) {
  G.t += dt;
  if (G.mode === 'script') {
    uiScriptTick();
    if (G.t < T.REVEAL) return;
    if (G.t >= nextWave && G.t < T.FLASH - 10) { nextWave = G.t + Math.max(12, 18 - G.wave * 0.5); spawnWave(); }
    doomStep(dt);
  } else if (SWARM.on) SWARM.missionTick(dt); else if (G.mode === 'clash') clashTick(dt);
  else if (G.t >= nextWave) { nextWave = G.t + Math.max(13, 32 - G.wave * 1.8); spawnWave(); }
  shipTalk();
  if (G.mode === 'free' && !G.ironLocked && ironDmg >= IRON_FREE_DMG) { G.ironLocked = true; say('Irontomb integrity locked at 60% — it cannot be destroyed', '鐵墓完整度鎖定在 60%——無法被摧毀', true); }
  if (G.t >= nextReinf) { nextReinf = G.t + (G.mode === 'clash' ? CLASH_BAL.reinf : 11); if (SWARM.on || G.mode !== 'clash' || G.wave < CLASH_WAVES) reinforce(); }
  if (G.t >= nextLaunch) { nextLaunch = G.t + 7; launchFighters(); }
  if (G.t - lastAlloc > 2) { lastAlloc = G.t; allocateTargets(); }
  awacsLifecycle();
  for (let i = 0; i < allies.length; i++) { const s = allies[i]; if (s.dead || s.isPlayer) continue; if (isFgtKind(s.kind)) aiFighter(s, dt); else if (s.kind === 'awacs') aiAwacs(s, dt); else aiCapital(s, dt); }
  for (let i = 0; i < enemies.length; i++) { const s = enemies[i]; if (s.dead) continue; if (s.kind === 'fly') aiFighter(s, dt); else if (s.kind !== 'orb') aiCapital(s, dt); }
  gunnerTick(dt); separateCaps(); stepPlayer(dt); stepShots(dt); stepBubbles(dt); stepBeams(dt); if (SWARM.on) { SWARM.step(dt); KING.step(dt); } stepShields(dt); stepDamageFx(dt); SWStruct.step(dt); flybys();
  for (let i = allies.length - 1; i >= 0; i--) if (allies[i].dead) allies.splice(i, 1);
  for (let i = enemies.length - 1; i >= 0; i--) if (enemies[i].dead) enemies.splice(i, 1);
  if (player.target && player.target.dead) player.target = null;
}
function initWorld() {
  setTomb(G.mode !== 'clash'); setScenery(G.mode === 'clash');
  spawnFleet();
  if (G.mode === 'script') { G.enemyHp = 0.8; G.enemyDmg = 0.75; nextWave = T.REVEAL + 1; } else { nextWave = 6; }
  if (G.mode === 'clash') { G.enemyHp = CLASH_BAL.hp; G.enemyDmg = CLASH_BAL.dmg; }
  if (SWARM.on) SWARM.begin(); else for (let i = 0; i < 2; i++) { spawnWave(); nextWave = G.t + 28; }
  THV.rally = 0; THV.ship = G.t + 30; if (!SWARM.on) themeRally(9);
  if (G.mode === 'script') nextWave = T.REVEAL + 14;
  if (G.mode === 'clash' && !SWARM.on) { spawnWave(); nextWave = G.t + 40; }
  if (G.role === 'pilot') { if (LAUNCH.pref === 'off' || G.mode === 'script') seizeControl(player.orig); else { const o = player.orig; allies.splice(allies.indexOf(o), 1); player.orig = null; spawnPlayer('hss'); } }
  else if (G.role === 'gunner') { const sh = gunPick([]); if (sh) gunMan(sh); }
}
