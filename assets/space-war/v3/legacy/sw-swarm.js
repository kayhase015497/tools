/* sw-swarm.js — v3 build 100：蟲群任務（規則同 Godot 的 swarm.hpp／swarm.gd，兩邊一起改）
 * 骨架沿用會戰模式（G.mode 仍是 'clash'，SWARM.on 為真），只把軍團換成蟲群。蟲是輕量物件，不進 enemies；要當目標時直接拿物件本身（bug: true）。
 * 網頁為了效能，同場上限比 Godot 少（SWARM.CAP）。 */
'use strict';
const SWARM = { on: false, n: 0, cap: 2500, B: [], ready: false, load: null, kills: 0, kinds: [0, 0, 0, 0, 0], breeding: true, end: -1, t: 0, tick: 0, buzz: 0, roam: null };
const BUGK = [   // rad, spd, acc, range, dmg, cd, len, hp
  { name: 'Juvenile Sting', rad: 6, spd: 118, acc: 2.2, range: 150, dmg: 5, cd: 2.6, len: 9, hp: 1, m: 0 }, { name: 'Lesser Sting', rad: 6, spd: 135, acc: 1.9, range: 0, dmg: 260, cd: 0, len: 9, hp: 1, m: 0 }, { name: 'Gnaw Sting', rad: 7, spd: 128, acc: 2, range: 0, dmg: 14, cd: 0, len: 10, hp: 1, m: 1 },
  { name: 'True Sting', rad: 10, spd: 105, acc: 1.8, range: 260, dmg: 12, cd: 3.2, len: 16, hp: 1, m: 2 }, { name: 'True Sting (Complete)', rad: 17, spd: 100, acc: 1.6, range: 340, dmg: 34, cd: 2.6, len: 27, hp: 10, m: 2 }];
/* 平衡參數：n 每波數量、beam 旗艦主砲打穿上限、bug 大艦選蟲不選王蟲的機率、king 王蟲血量倍率、gun 快砲擊殺率、dmg 蟲的傷害、hss 直撲空間站比例、hssd 對空間站倍率、blast 艦載飛彈半徑 */
const SWT = { n: 1, beam: 14, bug: .85, king: 6, gun: .3, dmg: .6, hss: .2, hssd: .9, blast: 65, kami: 60, breed: 10, grow: 30, wave: 36, kingWave: 5, soft: .65, twice: 45 };
DEF.king = { side: 'e', name: 'Starcrusher Swarm King: Skaracabaz', hp: 300000, shield: 60000, spd: 34, turn: .075, sc: 14, rad: 215, range: 3400, boom: 14, cls: 'cap' };
DEF.orb = { side: 'e', name: 'Crystal Core', hp: 4500, spd: 230, turn: .4, sc: 1, rad: 46, range: 0, boom: 3.5, cls: 'cap', noGun: true };
INERTIA.king = 4.5;
(function () {
  const S = SWARM, B = S.B, D_ = BUGK.map((k) => ({ name: k.name, hp: 100, cls: 'fgt', spd: k.spd, rad: k.rad, boom: .5, turn: 1.5 })), C = 60, HN = 16384, head = new Int32Array(HN).fill(-1), nxt = new Int32Array(16384), KT = [0, .46, .64, .90, 1];
  const rf = Math.random, rr = (a, b) => a + (b - a) * rf(), key = (x, y, z) => ((x * 73856093) ^ (y * 19349663) ^ (z * 83492791)) & (HN - 1), ci = (v) => Math.floor(v / C), H3 = Math.sqrt, T_ = [];
  const rd = (o) => { const u = rr(-1, 1), a = rf() * TAU, c = H3(1 - u * u); o[0] = c * Math.cos(a); o[1] = u; o[2] = c * Math.sin(a); return o; }, _r = [0, 0, 0];
  let nid = 1, ships = [], big = [], small = [], hssS = null, plS = null, chase = 0, kami = 0, hurt = new Map(), pops = 0, birthT = 0, guns = [], boomQ = 0;
  const grid = () => { head.fill(-1); for (let i = 0; i < B.length; i++) { const b = B[i], k = key(ci(b.x), ci(b.y), ci(b.z)); nxt[i] = head[k]; head[k] = i; } };
  S.add = (k, x, y, z, vx, vy, vz) => { if (B.length >= S.cap) return null; rd(_r); const q = BUGK[k]; const b = { bug: true, kind: 'fly', side: 'e', d: D_[k], k, x, y, z, vx, vy, vz, ox: _r[0], oy: _r[1], oz: _r[2], age: rf() * (k > 2 ? SWT.breed * .7 : SWT.grow * .3), ph: rf(), cd: rf() * 3, st: 0, fl: 0, s: 0, hp: q.hp, hpMax: q.hp, rad: q.rad, dead: false, pl: false, tgt: null, sh: 0, id: nid++, i: B.length }; B.push(b); S.kinds[k]++; S.n = B.length; return b; };
  S.spawn = (k, x, y, z, R, vx, vy, vz, n) => { for (let i = 0; i < n; i++) { rd(_r); const q = R * Math.cbrt(rf()), a = _r[0], b = _r[1], c = _r[2]; S.add(k, x + a * q, y + b * q, z + c * q, vx + rr(-25, 25), vy + rr(-25, 25), vz + rr(-25, 25)); } };
  S.cloud = (x, y, z, vx, vy, vz, n, el, R) => { for (const [k, f] of [[0, .46], [2, .18], [3, .26], [1, .10]]) S.spawn(k, x, y, z, R, vx, vy, vz, Math.round(n * f)); if (el) S.spawn(4, x, y, z, R * .6, vx, vy, vz, el); };
  S.clear = () => { for (const b of B) b.dead = true; B.length = 0; S.kinds.fill(0); S.n = 0; hurt.clear(); guns.length = 0; };
  const camD = (p) => hyp(p.x - camera.position.x, p.y - camera.position.y, p.z - camera.position.z);
  const COL = [[1, .3, .25], [1, .55, .15], [.85, .3, 1], [1, .18, .35], [1, .25, .25]], SZ = [5, 7, 6, 9, 18];
  function pop(b, big_) {   // 死亡：汁液、碎殼；次蟄蟲是橘色爆炸
    const d = camD(b); if (d > 8000 || ++pops > 26) return; const c = COL[b.k], s = SZ[b.k];
    if (big_) { fx.explode3(b.x, b.y, b.z, 30, 0, -1, { noChain: true, flameOnly: true }); fx.emit(b.x, b.y, b.z, 0, 0, 0, 1, .7, .3, 80, .22, 0, 1); if (d < 2500) { FPVAudio.explode(1, b); boomLight(b.x, b.y, b.z, 1.2, [1, .55, .2]); } return; }
    fx.emit(b.x, b.y, b.z, b.vx * .3, b.vy * .3, b.vz * .3, c[0], c[1], c[2], s * 3, .22, 0, 1); if (d < 4500) for (let i = d < 1200 ? 6 : 2; i--;) fx.emit(b.x, b.y, b.z, b.vx * .4 + rr(-45, 45), b.vy * .4 + rr(-45, 45), b.vz * .4 + rr(-45, 45), c[0], c[1], c[2], s * rr(.12, .28), rr(.4, 1.2), .9);
    if (d < 1100) FPVAudio.play('swarm_die', { pos: b, vol: .5, ref: 160, max: 4 });
  }
  const chain = []; S.kill = (b, mine, quiet) => { if (b.dead) return; b.dead = true; b.hp = 0; S.kinds[b.k]--; S.kills++; if (!quiet) { G.kills++; if (mine) { player.kills++; markHit(true); } } pop(b, b.k === 1); if (b.k === 1) chain.push(b); };
  S.hit = (b, dmg, mine) => { if (b.dead) return; if (mine) markHit(false); if (b.hp > dmg) { b.hp -= dmg; b.fl = 1; } else S.kill(b, mine); };
  const near2 = (x, y, z, R, fn) => { const x0 = ci(x - R), x1 = ci(x + R), y0 = ci(y - R), y1 = ci(y + R), z0 = ci(z - R), z1 = ci(z + R); if ((x1 - x0 + 1) * (y1 - y0 + 1) * (z1 - z0 + 1) > 1200) { for (const b of B) if (!b.dead && (b.x - x) ** 2 + (b.y - y) ** 2 + (b.z - z) ** 2 < R * R) fn(b); return; } for (let i = x0; i <= x1; i++) for (let j = y0; j <= y1; j++) for (let k = z0; k <= z1; k++) for (let q = head[key(i, j, k)]; q >= 0; q = nxt[q]) { const b = B[q]; if (b && !b.dead && ci(b.x) === i && ci(b.y) === j && ci(b.z) === k && (b.x - x) ** 2 + (b.y - y) ** 2 + (b.z - z) ** 2 < R * R) fn(b); } };
  const sweep = () => { while (chain.length) { const c = chain.pop(); near2(c.x, c.y, c.z, 38, (b) => S.hit(b, 4, false)); } let w = 0; for (let i = 0; i < B.length; i++) if (!B[i].dead) B[w++] = B[i]; if (w !== B.length) { B.length = w; grid(); } S.n = w; };
  S.blast = (x, y, z, R, mine) => { let n = 0; near2(x, y, z, R + 8, (b) => { S.hit(b, 5, mine); if (b.dead) n++; }); return n; };
  S.ray = (x, y, z, dx, dy, dz, L_, w, lim, mine) => { T_.length = 0; for (const b of B) { if (b.dead) continue; const qx = b.x - x, qy = b.y - y, qz = b.z - z, t = qx * dx + qy * dy + qz * dz; if (t < 0 || t > L_) continue; const r = w + b.rad; if ((qx - dx * t) ** 2 + (qy - dy * t) ** 2 + (qz - dz * t) ** 2 < r * r) T_.push([t, b]); } T_.sort((a, b) => a[0] - b[0]); let n = 0; for (const q of T_) { if (n >= lim) break; S.hit(q[1], 5, mine); if (q[1].dead) n++; } return n; };
  const _sg = { b: null, t: 2 }; S.seg = (ax, ay, az, bx, by, bz) => {   // 砲彈這一步的線段掃到哪一隻
    const dx = bx - ax, dy = by - ay, dz = bz - az, L2 = dx * dx + dy * dy + dz * dz || 1, e = 18; _sg.b = null; _sg.t = 2; const x0 = ci(Math.min(ax, bx) - e), x1 = ci(Math.max(ax, bx) + e), y0 = ci(Math.min(ay, by) - e), y1 = ci(Math.max(ay, by) + e), z0 = ci(Math.min(az, bz) - e), z1 = ci(Math.max(az, bz) + e);
    for (let i = x0; i <= x1; i++) for (let j = y0; j <= y1; j++) for (let k = z0; k <= z1; k++) for (let q = head[key(i, j, k)]; q >= 0; q = nxt[q]) { const b = B[q]; if (!b || b.dead) continue; const t = clamp(((b.x - ax) * dx + (b.y - ay) * dy + (b.z - az) * dz) / L2, 0, 1), r = b.rad * 1.25 + 1; if (t < _sg.t && (ax + dx * t - b.x) ** 2 + (ay + dy * t - b.y) ** 2 + (az + dz * t - b.z) ** 2 < r * r) { _sg.t = t; _sg.b = b; } } return _sg;
  };
  S.near = (p, R) => { let o = null, bd = R * R; for (let i = 0; i < B.length; i++) { const b = B[i]; if (b.dead) continue; const d = (b.x - p.x) ** 2 + (b.y - p.y) ** 2 + (b.z - p.z) ** 2; if (d < bd) { bd = d; o = b; } } return o; };
  S.dense = (p, R) => { let o = null, bn = -1; for (let t = 0; t < 24 && B.length; t++) { const b = B[(rf() * B.length) | 0]; if (b.dead || hyp(b.x - p.x, b.y - p.y, b.z - p.z) > R) continue; let n = 0; for (let q = head[key(ci(b.x), ci(b.y), ci(b.z))]; q >= 0; q = nxt[q]) n++; if (n > bn) { bn = n; o = b; } if (t > 9 && o) break; } return o; };
  /* HUD、鎖定、砲手看得到的蟲：鏡頭前方最近的幾十隻（每 0.2 秒更新） */
  let hl = [], hlT = -9; S.list = () => { if (G.t - hlT > .2 || G.t < hlT) { hlT = G.t; const p = camera.position, q = V.set(0, 0, -1).applyQuaternion(camera.quaternion), x = p.x + q.x * 700, y = p.y + q.y * 700, z = p.z + q.z * 700, L_ = []; for (const b of B) { const d = (b.x - x) ** 2 + (b.y - y) ** 2 + (b.z - z) ** 2; if (d < 9e6) { b._d = d; L_.push(b); } } L_.sort((a, b) => a._d - b._d); hl = L_.slice(0, 90); } return hl.filter((b) => !b.dead); };

  /* ── 每步：艦艇快照、行為、傷害 ── */
  const SP = new WeakMap(); function snap() {
    ships.length = big.length = small.length = 0; hssS = plS = null; for (const s of allies) { if (s.dead || (s.isPlayer ? player.dead || LAUNCH.on || DYING.on : s.hidden)) continue; let q = SP.get(s); if (!q) { q = { s, m: new Float64Array(9), e: [8, 8, 8] }; SP.set(s, q); } q.big = s.d.hp > 1000; if (q.big && s.kind !== 'moon' && hullSetup(s)) { const b = _hb; q.m.set([b.ex.x, b.ex.y, b.ex.z, b.ey.x, b.ey.y, b.ey.z, b.ez.x, b.ez.y, b.ez.z]); q.e[0] = Math.max(4, b.rx); q.e[1] = Math.max(4, b.ry); q.e[2] = Math.max(4, b.rz); } else { q.m.set([1, 0, 0, 0, 1, 0, 0, 0, 1]); q.e[0] = q.e[1] = q.e[2] = q.big ? s.rad : 8; } ships.push(q); if (s.kind === 'moon') continue; if (s.kind === 'hss') hssS = q; if (s.isPlayer) plS = q; else (q.big ? big : small).push(q); }
  }
  function retarget(b) {
    b.tgt = null; b.pl = false; if (!ships.length) return; const dp = plS ? hyp(plS.s.x - b.x, plS.s.y - b.y, plS.s.z - b.z) : 1e9;
    if (b.k === 1) { if (kami < 3 && dp < 3500 && rf() < .04) { b.tgt = plS; b.pl = true; kami++; return; } } else if (chase < 14 && dp < 1300 && rf() < .3) { b.tgt = plS; b.pl = true; chase++; return; }
    if (hssS && rf() < SWT.hss) { b.tgt = hssS; } else { const L_ = (b.k !== 1 && small.length && rf() < .18) || !big.length ? small : big; let bd = 1e18; for (let t = 0; t < 7 && L_.length; t++) { const q = L_[(rf() * L_.length) | 0], d = hyp(q.s.x - b.x, q.s.y - b.y, q.s.z - b.z) - q.s.rad * .8; if (d < bd) { bd = d; b.tgt = q; } } } rd(_r); b.ox = _r[0]; b.oy = _r[1]; b.oz = _r[2];
  }
  const add = (q, d, x, y, z) => { let h = hurt.get(q); if (!h) hurt.set(q, h = [0, 0, 0, 0]); h[0] += d; h[1] = x; h[2] = y; h[3] = z; };
  S.step = (dt) => {
    S.t += dt; S.tick++; pops = 0; const tk = S.tick, time = S.t, N = B.length; if (tk % 3 === 0) grid(); snap(); chase = kami = 0; for (const b of B) if (b.pl) b.k === 1 ? kami++ : chase++; const born = [];
    const cx = camera.position.x, cy = camera.position.y, cz = camera.position.z, dt0 = dt;
    for (let i = 0; i < N; i++) {
      const b = B[i]; if (b.dead) continue; const q = BUGK[b.k]; dt = dt0; b.age += dt; b.cd -= dt; b.st -= dt; if (b.fl > 0) b.fl = Math.max(0, b.fl - dt * 4);
      if (b.s !== 3 && (b.x - cx) ** 2 + (b.y - cy) ** 2 + (b.z - cz) ** 2 > 7.8e6) { if ((b.id + tk) & 1) { b.x += b.vx * dt; b.y += b.vy * dt; b.z += b.vz * dt; continue; } dt = dt0 * 2; }   // 2.8 公里外：隔一步才思考（位置照樣每步前進，看不出差別）
      if (b.s === 3) { const k = Math.min(1, dt * .6); b.vx += (b.ox * 160 - b.vx) * k; b.vy += (b.oy * 160 - b.vy) * k; b.vz += (b.oz * 160 - b.vz) * k; b.x += b.vx * dt; b.y += b.vy * dt; b.z += b.vz * dt; if (b.st <= 0) S.kill(b, false, true); continue; }
      let g = b.tgt; if (!g || g.s.dead || (b.pl && g !== plS)) { retarget(b); g = b.tgt; b.s = 0; } let wx = b.vx, wy = b.vy, wz = b.vz, sp = q.spd;
      if (g) {
        const s = g.s, M = g.m, E = g.e; let ax = s.x, ay = s.y, az = s.z; if (g.big) { const u = b.ox * E[0], v = b.oy * E[1], w = b.oz * E[2]; ax += M[0] * u + M[3] * v + M[6] * w; ay += M[1] * u + M[4] * v + M[7] * w; az += M[2] * u + M[5] * v + M[8] * w; }
        let tx = ax - b.x, ty = ay - b.y, tz = az - b.z; const d = Math.max(H3(tx * tx + ty * ty + tz * tz), .01); tx /= d; ty /= d; tz /= d; const sv = g.big ? 0 : hyp(s.vx || 0, s.vy || 0, s.vz || 0);
        if (b.s === 0) { const w = Math.min(1, d / 900), a = time * .7 + b.ph * 40, u = Math.sin(b.ph * 17), v = Math.cos(b.ph * 29), k = Math.sin(a) * .75 * w; wx = tx + (ty * .3 - tz * v) * k; wy = ty + (tz * u - tx * .3) * k + Math.cos(a * .8) * .35 * w; wz = tz + (tx * v - ty * u) * k; if (d < 2600 && d > 700) sp *= 1.35; if (d < (b.k === 1 ? 900 : 420)) { b.s = 1; b.st = 9; } if (!g.big && d < 500) sp = Math.max(sp, Math.min(sv * 1.05 + 20, 230)); }
        else if (b.s === 1) {
          wx = tx; wy = ty; wz = tz; if (b.k === 1) { sp = 290; b.fl = .6 + .4 * Math.sin(time * 30); } else if (!g.big) sp = Math.max(sp, Math.min(sv * 1.05 + 15, 230));
          if (q.range && b.cd <= 0 && d < q.range) { b.cd = q.cd * rr(.8, 1.3); add(g, q.dmg * (g.big ? 1 : .5), ax, ay, az); if (camD(b) < 3500) { const c = b.k > 2 ? [1.6, .2, .45] : [1.3, .35, .25]; fx.beam(b.x, b.y, b.z, ax, ay, az, { color: c, width: b.k > 2 ? 2.4 : 1.3, dur: .22, len: d * .6 }); fx.emit(ax, ay, az, 0, 0, 0, c[0], c[1], c[2], b.k > 2 ? 9 : 5, .2, 0, 1); } }
          const reach = q.rad + (g.big ? 10 : s.rad + 4);
          if (d < reach) { if (b.k === 1) { add(g, s.isPlayer ? 70 / SWT.dmg : (g.big ? SWT.kami / (s.kind === 'hss' ? SWT.hssd : 1) : 200) / SWT.dmg, ax, ay, az); S.kill(b, false, true); continue; } add(g, q.dmg * (s.isPlayer ? 1.2 : .8), ax, ay, az); b.s = 2; b.st = rr(1.6, 3.4); rd(_r); let x = (b.x - s.x), y = b.y - s.y, z = b.z - s.z; const l = hyp(x, y, z) || 1; b.ox = x / l * 1.2 + _r[0]; b.oy = y / l * 1.2 + _r[1]; b.oz = z / l * 1.2 + _r[2]; if (camD(b) < 2200) for (let k = 3; k--;) fx.emit(ax, ay, az, rr(-40, 40), rr(-40, 40), rr(-40, 40), 1, .6, .3, rr(.8, 1.6), rr(.3, .8), 1.2); }
          else if (b.st <= 0) { b.s = 2; b.st = rr(1.2, 2.5); rd(_r); b.ox = _r[0]; b.oy = _r[1]; b.oz = _r[2]; }
        } else if (b.s === 4) { const o = hssS ? hssS.s : s, Q = 900 + 3600 * b.ph, x = b.x - o.x, y = b.y - o.y, z = b.z - o.z, l = Math.max(hyp(x, y, z), 1), u = .45 * Math.sin(b.ph * 50), v = .45 * Math.cos(b.ph * 70), k = clamp((Q - l) / 700, -1.2, 1.2) / l; wx = (z - v * y) / l + x * k; wy = (v * x - u * z) / l + y * k + Math.sin(time * .4 + b.ph * 40) * .5; wz = (u * y - x) / l + z * k; sp *= 1.25; if (b.st <= 0) b.s = 0; }   // 盤旋：剛分裂或打完的蟲先繞著空間站飛，畫面才鋪得滿
        else { wx = b.ox; wy = b.oy; wz = b.oz; if (b.st <= 0) { b.s = 0; if (rf() < .4) retarget(b); else { rd(_r); b.ox = _r[0]; b.oy = _r[1]; b.oz = _r[2]; } } }
      } else if (S.roam) { const o = S.roam, x = b.x - o.x, y = b.y - o.y, z = b.z - o.z, l = Math.max(hyp(x, y, z), 1), R = 300 + 900 * b.ph, k = (R - l) / R / l, u = .25 * Math.sin(b.ph * 50), v = .25 * Math.cos(b.ph * 70); wx = (z - v * y) / l + x * k; wy = (v * x - u * z) / l + y * k + Math.sin(time * .5 + b.ph * 40) * .4; wz = (u * y - x) / l + z * k; }
      if ((i + tk) % 3 === 0) {   // 避讓
        let sx = 0, sy = 0, sz = 0, c = 0; for (let j = head[key(ci(b.x), ci(b.y), ci(b.z))]; j >= 0 && c < 10; j = nxt[j], c++) { const o = B[j]; if (!o || o === b || o.dead) continue; const x = b.x - o.x, y = b.y - o.y, z = b.z - o.z, d2 = x * x + y * y + z * z, m = b.rad + o.rad + 6; if (d2 < m * m * 4) { const k = m / Math.max(d2, 1); sx += x * k; sy += y * k; sz += z * k; } } const k = 260 * Math.min(dt * 3, .1); b.vx += sx * k; b.vy += sy * k; b.vz += sz * k;
      }
      const wl = H3(wx * wx + wy * wy + wz * wz); if (wl > 1e-4) { const k = Math.min(1, dt * q.acc), f = sp / wl; b.vx += (wx * f - b.vx) * k; b.vy += (wy * f - b.vy) * k; b.vz += (wz * f - b.vz) * k; } b.x += b.vx * dt0; b.y += b.vy * dt0; b.z += b.vz * dt0;
      if ((i + tk) % 3 === 0) for (let j = 0; j < big.length; j++) {   // 不鑽進大艦裡
        const o = big[j], s = o.s, x = b.x - s.x, y = b.y - s.y, z = b.z - s.z; if (x * x + y * y + z * z > s.rad * s.rad * 1.9) continue; const M = o.m, E = o.e, u = (M[0] * x + M[1] * y + M[2] * z) / E[0], v = (M[3] * x + M[4] * y + M[5] * z) / E[1], w = (M[6] * x + M[7] * y + M[8] * z) / E[2], m = H3(u * u + v * v + w * w); if (m > 1 || m < .01) continue;
        const a = u / E[0], c = v / E[1], e = w / E[2]; let gx = M[0] * a + M[3] * c + M[6] * e, gy = M[1] * a + M[4] * c + M[7] * e, gz = M[2] * a + M[5] * c + M[8] * e; const l = hyp(gx, gy, gz) || 1; gx /= l; gy /= l; gz /= l; const p = Math.min(18, (1 - m) * Math.min(E[0], E[1], E[2])); b.x += gx * p; b.y += gy * p; b.z += gz * p; const vn = b.vx * gx + b.vy * gy + b.vz * gz; if (vn < 0) { b.vx -= gx * vn * 1.4; b.vy -= gy * vn * 1.4; b.vz -= gz * vn * 1.4; }
      }
      if (S.breeding && !S.roam) { if (b.k > 2 && b.age > SWT.breed && N + born.length < S.cap * SWT.soft) { b.age = rr(0, SWT.breed * .15); for (let z = b.k === 4 ? 4 : 2; z--;) born.push(b); } else if ((b.k === 0 || b.k === 2) && b.age > SWT.grow) { S.kinds[b.k]--; b.k = 3; S.kinds[3]++; b.d = D_[3]; b.rad = BUGK[3].rad; b.age = rr(0, SWT.breed * .2); b.fl = 1; } }
    }
    for (const b of born) { const c = S.add(rf() < .3 ? 2 : 0, b.x + rr(-14, 14), b.y + rr(-14, 14), b.z + rr(-14, 14), rr(-60, 60), rr(-60, 60), rr(-60, 60)); if (c) { c.s = 4; c.st = rr(5, 20); } if (G.t > birthT && camD(b) < 2500) { birthT = G.t + 1.2; fx.emit(b.x, b.y, b.z, 0, 0, 0, .9, .25, .7, 26, .5, 0, 1); FPVAudio.play('swarm_hatch', { pos: b, vol: .5, ref: 260, max: 2 }); } }
    for (let e = Math.min(dbl.length, dblI + dblN); dblI < e; dblI++) { const b = dbl[dblI]; if (b.dead) continue; const c = S.add(b.k, b.x + rr(-16, 16), b.y + rr(-16, 16), b.z + rr(-16, 16), b.vx + rr(-45, 45), b.vy + rr(-45, 45), b.vz + rr(-45, 45)); if (!c) { dbl.length = dblI = 0; break; } if (b.k !== 1) { c.s = 4; c.st = rr(3, 16); } }
    if (tk % 6 === 0) { for (const [q, h] of hurt) { const s = q.s; if (!s.dead) damage(s, h[0] * SWT.dmg * [.65, 1, 1.5, 2.1, 2.6][FSC() - 1] * (s.isPlayer ? Math.min(1, 5 / SWT.dmg) : 1) * (G.enemyDmg || 1) * (s.kind === 'hss' ? SWT.hssd : 1), h[1], h[2], h[3], null); } hurt.clear(); }
    dt = dt0; if (!S.roam) gunStep(dt); sweep();
  };
  /* 艦艇快砲：每座砲塔追著一隻蟲掃射，一發一隻；砲口有慣性 */
  function gunStep(dt) {
    if (S.tick % 40 === 1) { guns = guns.filter((t) => !t.q.s.dead); const have = new Map(); for (const t of guns) have.set(t.q, (have.get(t.q) || 0) + 1); for (const q of big) for (let i = have.get(q) || 0, n = FLAK.N[q.s.kind] || 2; i < n; i++) { rd(_r); guns.push({ q, i, n, cd: rf() * 1.5, t: 0, bu: 0, b: null, dx: _r[0], dy: _r[1], dz: _r[2], wx: 0, wy: 0, wz: 0 }); } }
    let shown = 0; const maxS = [10, 18, 30, 40][TIER] || 24; for (let z = 0; z < guns.length; z++) {
      const t = guns[z], q = t.q, s = q.s; t.cd -= dt; if (t.cd > 0 || s.dead) continue; const R = (FLAK.R[s.kind] || 1800) + s.rad * .5, M = q.m, E = q.e, mu = ((t.i >> 1) % 2 ? -.7 : .7) * E[0], mv = (t.i % 2 ? -.8 : .8) * E[1], mw = (-.75 + 1.5 * t.i / Math.max(1, t.n - 1)) * E[2], gx = s.x + M[0] * mu + M[3] * mv + M[6] * mw, gy = s.y + M[1] * mu + M[4] * mv + M[7] * mw, gz = s.z + M[2] * mu + M[5] * mv + M[8] * mw;
      let b = t.b; if (!b || b.dead || (b.x - s.x) ** 2 + (b.y - s.y) ** 2 + (b.z - s.z) ** 2 > R * R * 1.2) { if ((t.sk = (t.sk || 0) - dt) > 0) continue; t.sk = .1; let bd = R * R; b = null; for (let k = 0; k < 22 && B.length; k++) { const o = B[(rf() * B.length) | 0]; if (o.dead) continue; const d = (o.x - gx) ** 2 + (o.y - gy) ** 2 + (o.z - gz) ** 2; if (d < bd) { bd = d; b = o; } } t.b = b; if (!b) { t.cd = .25; continue; } t.t = 0; if (t.bu <= 0) t.bu = rr(2, 4); }
      const dist = hyp(b.x - gx, b.y - gy, b.z - gz) || 1, fly = dist / 1500; let dx = b.x + b.vx * fly - gx, dy = b.y + b.vy * fly - gy, dz = b.z + b.vz * fly - gz; const l = hyp(dx, dy, dz) || 1; dx /= l; dy /= l; dz /= l; let dt0 = t.dx * dx + t.dy * dy + t.dz * dz; if (dt0 < .7) { t.dx = dx + rr(-.1, .1); t.dy = dy + rr(-.1, .1); t.dz = dz + rr(-.1, .1); dt0 = 1; }
      const cx = t.dy * dz - t.dz * dy, cy = t.dz * dx - t.dx * dz, cz = t.dx * dy - t.dy * dx, cl = hyp(cx, cy, cz) || 1e-6, an = Math.atan2(cl, dt0), k = an / cl * 52 * dt, e = Math.exp(-11.5 * dt); t.wx = t.wx * e + cx * k; t.wy = t.wy * e + cy * k; t.wz = t.wz * e + cz * k; const wl = hyp(t.wx, t.wy, t.wz); if (wl > 2.4) { const f = 2.4 / wl; t.wx *= f; t.wy *= f; t.wz *= f; }
      const nx = t.dx + (t.wy * t.dz - t.wz * t.dy) * dt, ny = t.dy + (t.wz * t.dx - t.wx * t.dz) * dt, nz = t.dz + (t.wx * t.dy - t.wy * t.dx) * dt, nl = hyp(nx, ny, nz) || 1; t.dx = nx / nl; t.dy = ny / nl; t.dz = nz / nl; t.t += dt; t.bu -= dt;
      if (shown < maxS && !fx.sim && camD(s) < 5000 + s.rad) { shown++; const c = (s.d.flak || { col: [.4, .8, 1] }).col; for (let j = Math.min(3, (dt / .024 + rf()) | 0); j--;) { const L_ = Math.min(dist * 1.35, R); fx.beam(gx, gy, gz, gx + (t.dx + rr(-.0035, .0035)) * L_, gy + (t.dy + rr(-.0035, .0035)) * L_, gz + (t.dz + rr(-.0035, .0035)) * L_, { color: [c[0] * 1.3 + .1, c[1] * 1.3 + .1, c[2] * 1.3 + .1], width: 1.4, len: 32, dur: L_ / 1500, delay: rf() * dt }); } if (rf() < dt * 1.5) FPVAudio.fire('ally', s); }
      if (an < .05 && t.t > .28 + fly * .5 && rf() < dt * SWT.gun) { S.hit(b, 1, false); t.t = 0; if (t.bu <= 0) { t.cd = rr(.5, 1.6); t.b = null; } }
    }
  }
  S.beam = (b, gx, gy, gz, dt) => {   // 艦艇光束打蟲：固定方向慢慢掃，打穿路徑上的蟲（stepBeams 呼叫）
    if (!b.dir) { const t = b.tg; b.aim = [t.x, t.y, t.z]; rd(_r); b.dr = [_r[0] * 26, _r[1] * 26, _r[2] * 26]; b.dir = 1; } for (let i = 0; i < 3; i++) b.aim[i] += b.dr[i] * dt; const sp = b.spec, L_ = b.s.d.range * 1.25; let dx = b.aim[0] - gx, dy = b.aim[1] - gy, dz = b.aim[2] - gz; const l = hyp(dx, dy, dz) || 1; dx /= l; dy /= l; dz /= l;
    const k = b.age < .15 ? b.age / .15 : b.age > BEAM_DUR - .25 ? Math.max(.05, (BEAM_DUR - b.age) / .25) : 1, c = sp.col, x = gx + dx * L_, y = gy + dy * L_, z = gz + dz * L_, D = Math.max(dt * 1.8, .04); fx.beam(gx, gy, gz, x, y, z, { color: c, width: sp.w * k, dur: D, len: 0 }); fx.beam(gx, gy, gz, x, y, z, { color: [c[0] * .5 + .5, c[1] * .5 + .5, c[2] * .5 + .5], width: sp.w * .16 * k, dur: D, len: 0 }); fx.emit(gx, gy, gz, 0, 0, 0, c[0], c[1], c[2], sp.w * 3.2 * k, .05, 0, 0);
    b.tick += dt; if (b.tick >= BEAM_TICK) { b.tick -= BEAM_TICK; if (b.left > 0) b.left -= S.ray(gx, gy, gz, dx, dy, dz, L_, sp.w * .6 + 2, b.left, b.s === G.gunShip); }
  };
  /* 王蟲繁殖：場上活著的蟲全部翻倍，分攤在約 100 步內生出來 */
  let dbl = [], dblI = 0, dblN = 1; S.twice = () => { dbl = B.filter((b) => !b.dead && b.s !== 3); dblI = 0; dblN = Math.ceil(dbl.length / 100); };
  S.scatter = () => { dbl = []; dblI = 0; S.breeding = false; for (const b of B) { rd(_r); b.s = 3; b.ox = _r[0]; b.oy = _r[1]; b.oz = _r[2]; b.st = rr(1.5, 9); } };

  /* ── 繪製：7 組實例（近 3、中 3、遠 1），C++ 版 swarm_draw 的對應 ── */
  let sets = null, pals = null, geos = null; const fr_ = new THREE.Frustum(), pm_ = new THREE.Matrix4(), CAPS = { low: [4, 4, 8, 30, 24, 50, 2500], medium: [8, 8, 14, 60, 50, 90, 6000], high: [16, 16, 24, 110, 80, 160, 8000], ultra: [30, 30, 45, 200, 150, 320, 10000] }[SW2.TIER_NAME];
  S.cap = { low: 2500, medium: 6000, high: 8000, ultra: 10000 }[SW2.TIER_NAME]; if (SW2.TIER_NAME === 'low') { SWT.gun *= .6; SWT.dmg *= 1.7; } { const k = Math.min(1, S.cap / 8000); if (k < 1) { SWT.gun *= k; SWT.beam = Math.max(1, Math.round(SWT.beam * k)); SWT.blast *= .55 + .45 * k; SWT.dmg /= Math.pow(k, .7); SWT.hssd *= Math.pow(k, .3); } }   // 低畫質數量少：每隻較耐打、較痛，難度才接近
  S.loadAll = () => S.load || (S.load = fetch('../assets/space-war/models/pack/bugs.dat?b=' + SW2.BUILD).then((r) => r.arrayBuffer()).then((ab) => {
    const dv = new DataView(ab), hln = dv.getUint32(4, true), vl = dv.getUint32(8, true), J = JSON.parse(new TextDecoder().decode(new Uint8Array(ab, 16, hln))), v0 = 16 + hln, i0 = v0 + vl, sc = J.scale / 32767; pals = J.pals; geos = {};
    for (const m of J.models) geos[m.name] = m.lods.map((q) => { const n = q.v, P = new Float32Array(n * 3), N = new Float32Array(n * 3), A = new Float32Array(n * 4), W_ = new Float32Array(n); for (let i = 0, o = v0 + q.v0 * 16; i < n; i++, o += 16) { for (let k = 0; k < 3; k++) { P[i * 3 + k] = dv.getInt16(o + k * 2, true) * sc; N[i * 3 + k] = dv.getInt8(o + 6 + k) / 127; } A[i * 4] = dv.getUint8(o + 10); A[i * 4 + 1] = dv.getUint8(o + 11) / 255; A[i * 4 + 2] = dv.getUint8(o + 12) / 255; A[i * 4 + 3] = dv.getUint8(o + 13); W_[i] = dv.getUint8(o + 14) / 255; } return { P, N, A, W: W_, I: new Uint16Array(ab.slice(i0 + q.i0 * 2, i0 + (q.i0 + q.i) * 2)) }; });
    S.ready = true;
  }).catch((e) => { S.load = null; console.warn('蟲群模型載入失敗', e); }));
  const geo = (q, inst) => { const g = inst ? new SW2.W.InstancedBufferGeometry() : new THREE.BufferGeometry(), a = (n, s) => new THREE.BufferAttribute(n, s); g.setAttribute('position', a(q.P, 3)); g.setAttribute('normal', a(q.N, 3)); g.setAttribute('aA', a(q.A, 4)); g.setAttribute('aW', a(q.W, 1)); g.setIndex(a(q.I, 1)); return g; };
  function build() {
    if (sets || !S.ready) return !!sets; const mat = SW2.nodes.bugMaterial(pals); S.mat = mat; sets = CAPS.map((cap, i) => { const g = geo(i === 6 ? geos.far[0] : geos[['juvenile', 'gnaw', 'true'][i % 3]][i / 3 | 0], true), at = ['m0', 'm1', 'm2', 'cu'].map((n) => { const a = new THREE.InstancedBufferAttribute(new Float32Array(cap * 4), 4).setUsage(THREE.DynamicDrawUsage); g.setAttribute(n, a); return a; }); g.instanceCount = 0; const me = new THREE.Mesh(g, mat); me.frustumCulled = false; me.visible = false; scene.add(me); return { at, me, g, cap, n: 0 }; }); return true;
  }
  S.draw = () => {
    if (!S.on && !S.roam) { if (sets) for (const s of sets) s.me.visible = false; return; } if (!build()) return; if (S.mat.envMap !== SW2.envTex && SW2.envTex) { S.mat.envMap = SW2.envTex; S.mat.envMapIntensity = .8; S.mat.needsUpdate = true; }
    camera.updateMatrixWorld(); fr_.setFromProjectionMatrix(pm_.multiplyMatrices(camera.projectionMatrix, pm_.copy(camera.matrixWorld).invert())); const P = fr_.planes, cp = camera.position, z = Math.tan(.611) / Math.tan(camera.fov * Math.PI / 360), n0 = [90, 140, 170, 200][TIER] * z, n1 = [320, 480, 600, 760][TIER] * z; for (const s of sets) s.n = 0;
    for (let i = 0; i < B.length; i++) {
      const b = B[i]; if (b.dead) continue; const q = BUGK[b.k], L_ = q.len; let out = false; for (let k = 0; k < 6; k++) { const p = P[k], nn = p.normal; if (nn.x * b.x + nn.y * b.y + nn.z * b.z + p.constant < -L_) { out = true; break; } } if (out) continue;
      const d = hyp(b.x - cp.x, b.y - cp.y, b.z - cp.z) * 16 / L_; let g = d < n0 ? q.m : d < n1 ? 3 + q.m : 6; if (g < 3 && sets[g].n >= sets[g].cap) g += 3; if (g < 6 && sets[g].n >= sets[g].cap) g = 6; const s = sets[g]; if (s.n >= s.cap) continue; const o = s.n++ * 4;
      const v = Math.max(hyp(b.vx, b.vy, b.vz), 1), Zx = b.vx / v, Zy = b.vy / v, Zz = b.vz / v; let Xx = Zz, Xz = -Zx; const xl = H3(Xx * Xx + Xz * Xz); if (xl > .05) { Xx /= xl; Xz /= xl; } else { Xx = 1; Xz = 0; } const Yx = Zy * Xz, Yy = Zz * Xx - Zx * Xz, Yz = -Zy * Xx, bk = Math.sin(S.t * 1.3 + b.ph * 30) * .35, cb = Math.cos(bk), sb = Math.sin(bk), gr = (b.k === 0 || b.k === 2 ? .82 + .36 * Math.min(1, b.age / SWT.grow) : 1) * L_ * (g === 6 ? clamp(d / 900, 1, 5) : 1), A = s.at[0].array, B_ = s.at[1].array, C_ = s.at[2].array, D = s.at[3].array;
      A[o] = (Xx * cb + Yx * sb) * gr; A[o + 1] = (Yx * cb - Xx * sb) * gr; A[o + 2] = Zx * gr; A[o + 3] = b.x; B_[o] = Yy * sb * gr; B_[o + 1] = Yy * cb * gr; B_[o + 2] = Zy * gr; B_[o + 3] = b.y; C_[o] = (Xz * cb + Yz * sb) * gr; C_[o + 1] = (Yz * cb - Xz * sb) * gr; C_[o + 2] = Zz * gr; C_[o + 3] = b.z; D[o] = b.ph; D[o + 1] = b.k; D[o + 2] = b.fl; D[o + 3] = b.s;
    }
    for (const s of sets) { s.me.visible = s.n > 0; s.g.instanceCount = s.n; if (s.n) for (const a of s.at) { a.clearUpdateRanges(); a.addUpdateRange(0, s.n * 4); a.needsUpdate = true; } } KING.draw();
  };

  /* ══ 碎星王蟲 ══ */
  const RIG = [['king_jaw', [0, -.085, .30]], ['king_man0', [.105, -.06, .43]], ['king_man1', [.27, -.10, .37]], ['king_wing', [0, 0, 0]]], ACTS = ['beam', 'spear', 'kami', 'beam', 'bomb', 'spear', 'kami'], CHG = { beam: 2.2, spear: 1.6, kami: 1.8, bomb: 4 }, CK = [.12, .62, 1];
  const K = window.KING = { s: null, rig: null, act: '', i: 0, t: 6, glow: 0, jaw: 0, born: 0, breed: 30, hurt: 0, hp: 0, orb: null, node: null };
  const q_ = new THREE.Quaternion(), m_ = new THREE.Matrix4(), m2 = new THREE.Matrix4(), p_ = new THREE.Vector3(), e_ = new THREE.Euler(), bm = new THREE.Matrix4(), one = new THREE.Vector3(1, 1, 1);
  const base = (s) => { const cy = Math.cos(s.h), sn = Math.sin(s.h), cp = Math.cos(s.p), sp = Math.sin(s.p); let X = [cy, 0, -sn], Y = [-sn * sp, cp, -cy * sp]; const cr = Math.cos(s.roll), sr = Math.sin(s.roll), x2 = X.map((v, i) => v * cr + Y[i] * sr), y2 = Y.map((v, i) => v * cr - X[i] * sr); return bm.set(x2[0], y2[0], sn * cp, 0, x2[1], y2[1], sp, 0, x2[2], y2[2], cy * cp, 0, 0, 0, 0, 1); };
  const unit = () => 340 / 1.35 * (K.s.scale / K.s.d.sc);   // 模型 1 單位＝幾公尺
  K.pt = (x, y, z, o) => { o = o || new THREE.Vector3(); base(K.s); return o.set(x, y, z).multiplyScalar(unit()).applyMatrix4(bm).add(p_.set(K.s.x, K.s.y, K.s.z)); };
  K.dir = (x, y, z) => { base(K.s); return new THREE.Vector3(x, y, z).applyMatrix4(bm); };
  K.begin = (s) => { K.s = s; K.born = G.t; K.hp = s.hp; K.act = ''; K.i = 0; K.t = 6; K.breed = 30; K.glow = K.jaw = 0; if (!S.ready) return; if (!K.rig) { const mat = K.mat = SW2.nodes.bugMaterial(pals, { king: true }); K.rig = []; for (const [n, p] of RIG) for (const sx of n.startsWith('king_man') ? [1, -1] : [1]) { const me = new THREE.Mesh(geo(geos[n][0]), mat); me.matrixAutoUpdate = false; me.frustumCulled = false; scene.add(me); K.rig.push({ me, n, p, sx }); } } for (const r of K.rig) r.me.visible = true; };
  K.off = () => { if (K.rig) for (const r of K.rig) r.me.visible = false; K.s = null; };
  const shards = (x, y, z, n) => { for (let i = 0; i < n; i++) { rd(_r); const v = rr(60, 320), k = rr(.8, 1.6); fx.emit(x, y, z, _r[0] * v, _r[1] * v, _r[2] * v, CK[0] * k, CK[1] * k, CK[2] * k, rr(4, 14), rr(.7, 2), .7); } };
  K.step = (dt) => {
    orbStep(dt); const s = K.s; if (!s) return; if (s.dead) { if (K.rig) for (const r of K.rig) { const e = r.me.matrix.elements; if (r.me.visible) shards(e[12], e[13], e[14], 14); } FPVAudio.play('king_roar', { vol: 1.1, max: 1 }); K.off(); K.dead = true; return; }
    K.t -= dt; K.breed -= dt; if (s.hp < K.hp - s.hpMax * .05) { K.hp = s.hp; if (G.t > K.hurt) { K.hurt = G.t + 7; FPVAudio.play('king_hurt', { pos: s, vol: 1.2, ref: 3000, max: 1 }); K.jaw = 1; } }
    if (K.breed <= 0) { K.breed = SWT.twice; S.twice(); FPVAudio.play('swarm_hatch', { pos: s, vol: 1, ref: 2500, max: 1 }); say('The Swarm King is breeding — the entire Swarm doubles!', '碎星王蟲繁殖——全場蟲群數量翻倍！', true); }
    if (!K.act && K.t <= 0) { K.act = ACTS[K.i++ % ACTS.length]; if (K.act === 'bomb' && K.orb) K.act = 'beam'; K.t = CHG[K.act]; FPVAudio.play('king_charge', { pos: s, vol: 1, ref: 3000, max: 1 }); if (K.act === 'bomb') { say('Crystal core forming above the King — shoot it down!', '王蟲頭頂凝聚水晶球——擊落它！', true); orbMake(); } }
    else if (K.act) { const k = 1 - clamp(K.t / CHG[K.act], 0, 1); K.glow = k * k; K.jaw = Math.max(K.jaw, k); if (rf() < dt * 45) { const m = K.act === 'bomb' ? K.pt(0, .62, .08) : K.pt(0, -.05, .55); rd(_r); const R = rr(90, 220); fx.emit(m.x + _r[0] * R, m.y + _r[1] * R, m.z + _r[2] * R, s.vx - _r[0] * R * 1.4, s.vy - _r[1] * R * 1.4, s.vz - _r[2] * R * 1.4, .3, .8, 1, rr(5, 11), .7, 0); } if (K.t <= 0) { fire_(K.act); K.act = ''; K.t = rr(3.2, 5.2) * (s.hp < s.hpMax * .4 ? .72 : 1); } }
    else K.glow = Math.max(0, K.glow - dt * 1.4); K.jaw = Math.max(K.glow, K.jaw - dt * .8);
  };
  const bigT = (p, R) => randomTarget({ side: 'e', x: p.x, y: p.y, z: p.z }, allies, R, (e) => e.d.hp > 1000);
  function fire_(a) {
    const s = K.s, m = K.pt(0, -.06, .55); fx.emit(m.x, m.y, m.z, 0, 0, 0, .3, .8, 1, 420, .35, 0, 0, 1);
    if (a === 'beam') for (let i = 0; i < 3; i++) { const t = bigT(s, 5200); if (t) fireBeamCannon(s, t, { dmg: 1500 * (G.enemyDmg || 1), w: 26, col: [.1, .6, 1] }); }
    else if (a === 'spear') { const X = K.dir(1, 0, 0), Y = K.dir(0, 1, 0), Z = K.dir(0, 0, 1); for (let i = 0; i < 12; i++) { const t = bigT(s, 5600); if (!t) continue; const an = TAU * i / 12, d = X.clone().multiplyScalar(Math.cos(an)).addScaledVector(Y, Math.sin(an)), x = s.x + d.x * 260 + Z.x * 60, y = s.y + d.y * 260 + Z.y * 60, z = s.z + d.z * 260 + Z.z * 60, f = Z.clone().addScaledVector(d, .5).normalize(); shots.push({ homing: true, vls: true, spear: true, stage: 0, age: 0, t1: .5 + i * .05, cold: 40, ux: d.x, uy: d.y, uz: d.z, dvx: s.vx, dvy: s.vy, dvz: s.vz, w: 0, x, y, z, vx: 0, vy: 0, vz: 0, fx: f.x, fy: f.y, fz: f.z, spd: 60, life: 18, big: true, dmg: 420 * (G.enemyDmg || 1), side: 'e', src: s, tgt: t }); fx.emit(x, y, z, 0, 0, 0, .3, .8, 1, 40, .6, 0, 1); } FPVAudio.missile({ x: s.x, y: s.y, z: s.z }); }
    else if (a === 'kami') { for (const sx of [-1, 1]) { const p = K.pt(.5 * sx, .1, -.3), v = K.dir(90 * sx, 30, 40); S.spawn(1, p.x, p.y, p.z, 70, v.x, v.y, v.z, S.cap < 3000 ? 16 : 28); } FPVAudio.play('swarm_hatch', { pos: s, vol: 1, ref: 2500, max: 1 }); say('Lesser Stings released — they\'re suicide drones!', '王蟲放出大批次蟄蟲——會自爆，快擊落！', true); }
    else if (K.orb) { const o = K.orb; o.mode = 1; let t = bigT(o, 9000); if (rf() < .34) t = allies.find((e) => e.kind === 'hss' && !e.dead) || t; o.tgt = t; FPVAudio.play('beam_fire', { pos: o, vol: 1.2, ref: 2500, max: 1 }); }
  }
  function orbMake() { const p = K.pt(0, .62, .08), o = K.orb = mkShip('orb', p.x, p.y, p.z, 0); o.t = 0; o.mode = 0; if (!K.node) { K.node = new THREE.Mesh(new THREE.SphereGeometry(46, 9, 5).toNonIndexed(), SW2.nodes.orbMaterial()); scene.add(K.node); } K.node.visible = true; }
  const orbEnd = () => { if (K.node) K.node.visible = false; K.orb = null; };
  function orbStep(dt) {
    const o = K.orb; if (!o) return; if (o.dead) { S.blast(o.x, o.y, o.z, 420, false); shards(o.x, o.y, o.z, 26); say('Crystal core destroyed', '水晶球已擊落', false); orbEnd(); return; }
    o.t += dt; K.node.scale.setScalar(clamp(o.t / 4, .02, 1)); K.node.rotation.set(o.t * .5, o.t * .8, 0);
    if (!o.mode) { if (!K.s) { o.dead = true; return; } const p = K.pt(0, .62, .08); o.x = p.x; o.y = p.y; o.z = p.z; o.vx = K.s.vx; o.vy = K.s.vy; o.vz = K.s.vz; }
    else { const t = o.tgt; if (t && !t.dead) { o.tx = t.x; o.ty = t.y; o.tz = t.z; } if (o.tx == null) { const d = K.s ? K.dir(0, 0, 4000) : { x: 0, y: 0, z: 4000 }; o.tx = o.x + d.x; o.ty = o.y + d.y; o.tz = o.z + d.z; } const dx = o.tx - o.x, dy = o.ty - o.y, dz = o.tz - o.z, l = hyp(dx, dy, dz) || 1; if (l < 60 + (t ? t.rad * .55 : 0) || o.t > 45) { orbBoom(o); return; } o.vx = dx / l * 230; o.vy = dy / l * 230; o.vz = dz / l * 230; o.x += o.vx * dt; o.y += o.vy * dt; o.z += o.vz * dt; if (rf() < dt * 40) fx.emit(o.x + rr(-35, 35), o.y + rr(-35, 35), o.z + rr(-35, 35), rr(-8, 8), rr(-8, 8), rr(-8, 8), .25, .8, 1, rr(5, 12), 1.4, .5); }
    K.node.position.set(o.x, o.y, o.z);
  }
  function orbBoom(o) { const { x, y, z } = o; fx.emit(x, y, z, 0, 0, 0, .3, .8, 1, 1700, .8, 0, 0, 1); fx.emit(x, y, z, 0, 0, 0, .3, .75, 1, 900, 1.2, 0, 2, 5); fx.explode3(x, y, z, 240, 1, -1, { noChain: true, flameOnly: true }); boomLight(x, y, z, 9, [.3, .7, 1]); shards(x, y, z, 40); FPVAudio.explode(12, { x, y, z }); for (const a of allies.slice()) { const dd = hyp(a.x - x, a.y - y, a.z - z), R = 780 + a.rad; if (a.dead || dd > R) continue; const k = 1 - dd / R; damage(a, (a.isPlayer ? 60 * k + 10 : a.rad < 20 ? 200 : 7000 * k + 600) * (G.enemyDmg || 1), a.x, a.y, a.z, K.s); } S.blast(x, y, z, 500, false); o.dead = true; orbEnd(); }
  K.draw = () => {
    const s = K.s; if (!s || s.dead || !K.rig) return; base(s); const u = unit(), t = S.t, br = 1 - s.hp / s.hpMax;
    for (const r of K.rig) { const sx = r.sx; e_.set(0, 0, 0); if (r.n === 'king_jaw') e_.x = .06 + K.jaw * .55 + Math.sin(t * 1.3) * .03; else if (r.n === 'king_man0') e_.set(-K.jaw * .2, 0, sx * (.05 + K.jaw * .34 + Math.sin(t * 1.7) * .05)); else if (r.n === 'king_man1') e_.set(-K.jaw * .12, 0, sx * (.03 + K.jaw * .24 + Math.sin(t * 1.4 + 1) * .06));
      const gone = r.n === 'king_man1' ? br > (sx > 0 ? .5 : .75) : r.n === 'king_man0' && sx < 0 && br > .88; if (gone && r.me.visible) { const e = r.me.matrix.elements; shards(e[12], e[13], e[14], 30); FPVAudio.explode(3, { x: e[12], y: e[13], z: e[14] }); } r.me.visible = !gone;
      m_.compose(p_.set((r.p[0] * sx) * u, r.p[1] * u, r.p[2] * u), q_.setFromEuler(e_), one); m2.makeScale(sx * u, u, u); m_.multiply(m2); r.me.matrix.multiplyMatrices(bm, m_); r.me.matrix.elements[12] += s.x; r.me.matrix.elements[13] += s.y; r.me.matrix.elements[14] += s.z; r.me.matrixWorldNeedsUpdate = true; }
    const wk = clamp((G.t - K.born - .8) / 3, 0, 1), w = MENU.sc === 'swarm' ? 1 : wk; K.mat.userData.charge.value = K.glow - (1 - w) * .38; const F = fleet.kinds.king; if (F) for (const me of fleet.allMeshes('king')) { const n = me.material.name; if (n.startsWith('king_glow')) me.material.emissiveIntensity = (1.5 + K.glow * 3.5) * (.04 + .96 * w); else if (n.startsWith('king_cheek')) me.material.emissiveIntensity = (.35 + K.glow * 7) * (.04 + .96 * w); }
  };

  /* ══ 任務流程 ══ */
  const HELLO = ['Long-range sensors are saturated. It is the Swarm — thousands of them. Hold the station.', '遠程感測器全數飽和。是蟲群——成千上萬。守住空間站。'];
  const TX = {
    en: { swarm: 'The Swarm · Defense', hintSwarm: 'Thousands of Stings pour out of the void. Hold the Herta Space Station until the Swarm King shows itself — then kill it.', objSwarm: 'Hold off the Swarm · protect the HSS', objSwarmKing: 'Kill the Starcrusher Swarm King · protect the HSS', winSwarm: 'VICTORY — the Swarm King is dead', swN: 'SWARM', swW: 'NEXT WAVE', swB: 'BREEDING', swK: 'STARCRUSHER SWARM KING · SKARACABAZ', swA: { beam: 'BEAM CHARGING', spear: 'LIGHT SPEARS', kami: 'SUICIDE SWARM', bomb: 'CRYSTAL CORE' } },
    zh: { swarm: '蟲群・防衛戰', hintSwarm: '成千上萬的蟄蟲自虛空湧出。守住黑塔空間站，撐到碎星王蟲現身，擊殺牠。', objSwarm: '抵擋蟲群・保護黑塔空間站', objSwarmKing: '擊殺碎星王蟲・保護黑塔空間站', winSwarm: '勝利——碎星王蟲已死', swN: '蟲群', swW: '下一波', swB: '繁殖', swK: '碎星王蟲・斯喀拉卡巴茲', swA: { beam: '粒子砲蓄力', spear: '光矛齊射', kami: '自爆蟲群', bomb: '水晶球凝聚' } },
    ja: { swarm: 'スウォーム・防衛戦', hintSwarm: '無数の蟄虫が虚空から押し寄せる。砕星王虫が姿を現すまで宇宙ステーションを守り抜き、撃破せよ。', objSwarm: 'スウォームを食い止め、ステーションを守れ', objSwarmKing: '砕星王虫を撃破し、ステーションを守れ', winSwarm: '勝利——砕星王虫を撃破', swN: 'スウォーム', swW: '次のウェーブ', swB: '繁殖', swK: '砕星王虫・スキャラカバズ', swA: { beam: 'ビーム充填中', spear: '光の槍', kami: '自爆の群れ', bomb: '水晶コア凝縮' } },
    ko: { swarm: '곤충 떼 · 방어전', hintSwarm: '수천 마리의 칩충이 허공에서 쏟아진다. 별을 부수는 왕벌레가 나타날 때까지 우주 정거장을 지키고 처치하라.', objSwarm: '곤충 떼를 막고 정거장을 지켜라', objSwarmKing: '왕벌레를 처치하고 정거장을 지켜라', winSwarm: '승리——왕벌레 격파', swN: '곤충 떼', swW: '다음 웨이브', swB: '번식', swK: '별을 부수는 왕벌레 · 스카라카바즈', swA: { beam: '빔 충전 중', spear: '빛의 창', kami: '자폭 곤충 떼', bomb: '수정 핵 응축' } } };
  for (const l in TX) Object.assign(STR[l], TX[l]);
  /* 蟲群任務的配樂是 CC-BY 4.0，必須標示作者 */
  for (const l in STR) if (STR[l].legal) STR[l].legal += { en: ' Swarm music: "Eyes In The Void" by Scott Buckley, CC-BY 4.0 (loudness adjusted), www.scottbuckley.com.au', zh: ' 蟲群配樂：《Eyes In The Void》Scott Buckley，CC-BY 4.0（音量經調整），www.scottbuckley.com.au', ja: ' スウォーム BGM：「Eyes In The Void」Scott Buckley、CC-BY 4.0（音量調整済み）、www.scottbuckley.com.au', ko: ' 곤충 떼 음악: 「Eyes In The Void」 Scott Buckley, CC-BY 4.0(음량 조정), www.scottbuckley.com.au' }[l] || '';
  Object.assign(STATIC_TR, { [HELLO[0]]: ['長距離センサーが飽和。スウォームだ——数千匹。ステーションを死守せよ。', '장거리 센서 포화. 곤충 떼다——수천 마리. 정거장을 사수하라.'], 'Massive signature breaching — it\'s the Swarm King!': ['巨大反応が虚空を突破——砕星王虫だ！', '거대 반응 돌파——왕벌레다!'], 'The Swarm King is breeding — the entire Swarm doubles!': ['王虫が繁殖——群れ全体が倍増！', '왕벌레 번식——벌레 떼 전체가 두 배로!'], 'Crystal core forming above the King — shoot it down!': ['王虫の頭上に水晶コア——撃ち落とせ！', '왕벌레 머리 위 수정 핵——격추하라!'], 'Lesser Stings released — they\'re suicide drones!': ['次蟄虫を放出——自爆するぞ、撃ち落とせ！', '차칩충 방출——자폭한다, 격추하라!'], 'Crystal core destroyed': ['水晶コアを破壊', '수정 핵 파괴'], 'The Swarm King is down! The Swarm is losing cohesion!': ['王虫撃破！スウォームが統率を失っていく！', '왕벌레 격파! 곤충 떼가 통제를 잃는다!'] });
  S.kingAlive = () => !!(K.s && !K.s.dead); S.hello = HELLO; S.obj = () => (K.s && !K.s.dead ? L().objSwarmKing : L().objSwarm);
  const hssP = () => allies.find((a) => a.kind === 'hss' && !a.dead) || CLASH.hssAt || { x: 0, y: TOMB_POS.y, z: TOMB_POS.z + 8200 };
  function wave() {
    G.wave++; const w = G.wave, n = Math.round(SWT.n * S.cap * (.30 + .055 * Math.min(w, 6)) * [.45, 1, 1.2, 1.35, 1.5][FSC() - 1]), h = hssP(), parts = 3 + Math.min(w, 4);
    for (let i = 0; i < parts; i++) { const a = rr(-1.3, 1.3), p = rr(-.6, .6), R = rr(4200, 6400), x = h.x + Math.sin(a) * Math.cos(p) * R, y = h.y + Math.sin(p) * R, z = h.z - Math.cos(a) * Math.cos(p) * R, l = hyp(h.x - x, h.y - y, h.z - z), f = 120 / l; voidIn(() => { if (S.on) S.cloud(x, y, z, (h.x - x) * f, (h.y - y) * f, (h.z - z) * f, n / parts, i ? 0 : (w - 1) >> 1, rr(260, 620)); return null; }, x, y, z, i % 2 === 0); }
    themeRally(w > 1 ? 3 : 9); if (w > 1) say('Swarm wave ' + w + ' inbound', '蟲群第 ' + w + ' 波接近', true);
  }
  S.begin = () => { S.clear(); S.roam = null; S.on = true; S.breeding = true; S.end = -1; S.kills = 0; K.off(); K.dead = false; K.called = false; orbEnd(); G.enemyHp = 1; G.enemyDmg = 1; S.loadAll(); wave(); nextWave = G.t + SWT.wave; };
  function kingCome() {
    K.called = true; const h = hssP(), x = h.x + rr(-900, 900), y = h.y + 500, z = h.z - 5600; say('Massive signature breaching — it\'s the Swarm King!', '偵測到巨大反應突破虛空——是碎星王蟲！', true); for (let i = 0; i < 3; i++) voidIn(() => null, x + rr(-300, 300), y + rr(-200, 200), z, true); fx.emit(x, y, z, 0, 0, 0, .15, .3, 1, 3000, 2.6, 0, 0, .6); FPVAudio.play('king_charge', { vol: 1, max: 1 });
    fx.later(2.4, () => { if (!S.on || CLASH.result) return; const s = mkShip('king', x, y, z, 0); s.hp = s.hpMax = s.d.hp * SWT.king; K.begin(s); for (let i = 0; i < 4; i++) S.cloud(x + rr(-1500, 1500), y + rr(-700, 700), z - rr(300, 1200), 0, 0, 110, S.cap * .045, 1, 700); FPVAudio.play('king_roar', { vol: 1.3, max: 1 }); setObjective(false); setObjective(true); if (DIR.pref && !BENCH.on && !DYING.on && !LAUNCH.on) DIR.play([{ type: 'dolly', at: s, dur: 3.4, from: [-160, -90, 1050], to: [40, -40, 620], look: [0, 40, 0], fov: [40, 34], hand: 2, name: 'SKARACABAZ', dof: .2 }, { type: 'orbit', at: s, dur: 2.6, d0: 900, d1: 1250, az: .5, sweep: .35, el0: -.08, el1: .12, fov: [44, 50], hand: 1.4, dof: 0 }], {}); });
  }
  let gloom = 1; S.gloom = (dt) => {   // 天空沉下來：開場偏暗，王蟲登場再壓一層，死了才亮回來（同 swarm.gd 的 _gloom_step）
    const to = !S.on ? 1 : S.end > 0 || K.dead ? 1 : K.called ? .52 : .72; gloom += clamp(to - gloom, -dt * .14, dt * .14); if (!S.on) gloom = 1; sky.material.uniforms.uGloom.value = gloom; if (S.on) lights.hemi.intensity = .45 * (.4 + .6 * gloom);
  };
  S.missionTick = (dt) => {   // 取代 clashTick
    S.gloom(dt);
    const h = allies.find((a) => a.kind === 'hss' && !a.dead); if (h) CLASH.hssAt = { x: h.x, y: h.y, z: h.z }; if (CLASH.result) return; CLASH.t += dt;
    if (G.t >= nextWave) { nextWave = G.t + SWT.wave * (K.called ? 1.6 : 1); if (B.length < S.cap * .8) wave(); else G.wave++; if (G.wave >= SWT.kingWave && !K.called) kingCome(); }
    if (S.end < 0 && CLASH.t > 3 && !h) { endClash('lose'); return; }
    if (K.dead && S.end < 0) { S.end = G.t + 6; nextWave = 1e9; S.scatter(); say('The Swarm King is down! The Swarm is losing cohesion!', '碎星王蟲倒下！蟲群失去指揮、開始潰散！', false); }
    if (S.end > 0 && G.t > S.end) endClash('win');
  };
  S.buzzStep = () => { let k = 0; if (S.on && !CLASH.result && !G.paused) { if (S.tick % 8 === 0) { let n = 0; const p = camera.position; for (const b of B) if ((b.x - p.x) ** 2 + (b.y - p.y) ** 2 + (b.z - p.z) ** 2 < 810000 && ++n > 90) break; S.buzz = n / 90; } k = S.buzz; } FPVAudio.loop('swarm_loop', k < .02 ? 0 : .06 + .34 * H3(k)); };
  /* HUD：剩餘數量、下一波、王蟲血條與預告 */
  S.hud = () => {
    if (!S.on || CLASH.result) return; const T = L(), u = clamp(H / 900, .75, 1.3), w = Math.min(230 * u, W * .3), x = W - w - 16 * u, y = 188 * u, f = clamp(S.n / S.cap, 0, 1), c = f > .6 ? '255,82,92' : '242,128,190', tx = (s, a, b, z, col, al, bold) => { hx.font = (bold ? '700 ' : '') + z + "px 'Space Mono','Noto Sans TC',monospace"; hx.textAlign = al; hx.fillStyle = col; hx.fillText(s, a, b); }; hx.save(); hx.shadowColor = 'rgba(0,0,0,.8)'; hx.shadowBlur = 4;
    tx(T.swN + '  ' + S.n, x, y, 13 * u, `rgb(${c})`, 'left', 1); if (nextWave < 1e8) tx(T.swW + ' ' + String(Math.max(0, Math.ceil(nextWave - G.t))).padStart(2, '0'), x + w, y, 11 * u, 'rgba(200,220,245,.85)', 'right'); hx.fillStyle = 'rgba(0,0,0,.5)'; hx.fillRect(x, y + 6 * u, w, 5 * u); hx.fillStyle = `rgb(${c})`; hx.fillRect(x, y + 6 * u, w * f, 5 * u);
    const s = K.s; if (s && !s.dead) { const bw = Math.min(W * .36, 560 * u), bx = (W - bw) / 2, by = 100 * u; tx(T.swK, bx, by, 12.5 * u, 'rgb(90,185,255)', 'left', 1); tx(T.swB + ' ' + Math.max(0, Math.ceil(K.breed)), bx + bw, by, 10.5 * u, 'rgba(90,185,255,.8)', 'right'); hx.fillStyle = 'rgba(0,0,0,.55)'; hx.fillRect(bx, by + 6 * u, bw, 9 * u); hx.fillStyle = 'rgb(64,178,255)'; hx.fillRect(bx, by + 6 * u, bw * clamp(s.hp / s.hpMax, 0, 1), 9 * u); if (K.act) tx('⚠ ' + T.swA[K.act], W / 2, by + 34 * u, 14 * u, `rgba(255,192,80,${.6 + .4 * Math.sin(G.t * 12)})`, 'center', 1); } hx.restore();
  };
  /* 選單按鈕（版面由 sw-menu.js 排） */
  const row = document.getElementById('b-mode'); if (row) { const b = document.createElement('button'); b.className = 'b-btn'; b.type = 'button'; b.dataset.v = 'swarm'; b.dataset.i = 'swarm'; row.appendChild(b); b.addEventListener('click', () => { selMode = 'swarm'; setSel('#b-mode', selMode); $('#b-hint-t').textContent = L().hintSwarm; }); applyLang(G.lang); setSel('#b-mode', selMode); }
})();
const foes = () => (SWARM.on ? enemies.concat(SWARM.list()) : enemies);   // 玩家、砲手、抬頭顯示器能看到的敵人
