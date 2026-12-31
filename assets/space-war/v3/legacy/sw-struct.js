/* sw-struct.js — v3 build 89：艦體結構破壞（對應 godot/scripts/hull_struct.gd，兩邊規則要一起改）
 * 軍團航母、公司巡洋艦、仙舟巡洋艦各有一份 56×32×20 的結構格（tools-src/blender/space-war/build_struct.py）。
 *   飛彈：沿來襲方向找到還在的結構，炸掉一個球形範圍；打在舊洞上就從洞底繼續往裡炸。
 *   雷射、快砲：只磨外殼表層（淺坑、焦黑），永遠不會打穿。
 *   承重：每格把自己的重量往艦體核心傳。設計值＝完整時的載重 × 安全係數；缺口讓載重改道，超過設計值的格子接著垮掉。與核心斷開的部分整塊脫落漂走。
 * 每艘受損艦佔遮罩貼圖（engine/hull-damage.js 的 HCARVE）一層：R＝缺口場（0.5 是邊界，±1.5 格線性）、G＝淺坑、B＝焦黑 */
(function (global) {
  'use strict';
  const C = global.SW2.HCARVE, M = C.data, NZ = 56, NX = 32, NY = 20, NC = NZ * NX * NY, LS = C.W * C.H * 4, NL = C.L, owner = new Array(NL).fill(null), dirty = new Set(), upT = new Float64Array(NL), KEY = { whale: 'whale', cruis: 'cruiser', ipc: 'ipc', king: 'king' }, D = {}, debris = [], live = new Set();
  const TOUGH = { cruis: { safe: 7, chunk: .1 }, ipc: { safe: 8, chunk: .08 }, king: { safe: 7, chunk: .12 } };   // 公司巡洋艦（build 94）：比照加硬，不可血還很多就快折斷；黑塔空間站與仙舟無畏級不走格子，見 sw-damage.js 的 skin   // 仙舟巡洋艦（競鋒級）船身纖瘦：承重餘裕加大、一次最多掉一成，免得兩三發就斷頭斷尾（使用者 2026-12-29 指定）
  const SAFE = 3.4, MAX_LOST = .42, MAX_CHUNK = .3, MAX_DEBRIS = 10, rnd = (a, b) => a + Math.random() * (b - a), id = (x, y, z) => (y * NX + x) * NZ + z; let next = 0, last = 0, enabled = true;
  const at = new Uint32Array(NC); for (let y = 0; y < NY; y++) for (let x = 0; x < NX; x++) for (let z = 0; z < NZ; z++) at[id(x, y, z)] = (((y >> 2) * NX + x) * C.W + (y & 3) * NZ + z) * 4;
  const has = (s) => enabled && !!D[KEY[s.kind]] && !!s.d;
  function prep(j, k, tough) {   // 一種船的結構資料（k＝模型在遊戲裡的縮放）
    const occ = new Float32Array(NC); for (let i = 0; i < NC; i++) occ[i] = parseInt(j.occ[i], 16) / 15;
    const cells = [], ix = new Int32Array(NC).fill(-1); for (let i = 0; i < NC; i++) if (occ[i] > .3) { ix[i] = cells.length; cells.push(i); }
    const n = cells.length, nb = new Int32Array(n * 6).fill(-1), xyz = (i) => [((i / NZ) | 0) % NX, (i / (NZ * NX)) | 0, i % NZ], P = new Int16Array(n * 3);
    cells.forEach((c, i) => { const [x, y, z] = xyz(c); P.set([x, y, z], i * 3); [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]].forEach((d, q) => { const X = x + d[0], Y = y + d[1], Z = z + d[2]; if (X >= 0 && Y >= 0 && Z >= 0 && X < NX && Y < NY && Z < NZ) nb[i * 6 + q] = ix[id(X, Y, Z)]; }); });
    /* 深度（離外殼幾格）→ 核心：最深、又靠近艦體中段的那一團 */
    const dep = new Int16Array(n).fill(99); let q = []; for (let i = 0; i < n; i++) { let e = false; for (let d = 0; d < 6; d++) if (nb[i * 6 + d] < 0) e = true; if (e) { dep[i] = 0; q.push(i); } } for (let h = 0; h < q.length; h++) for (let d = 0; d < 6; d++) { const o = nb[q[h] * 6 + d]; if (o >= 0 && dep[o] > dep[q[h]] + 1) { dep[o] = dep[q[h]] + 1; q.push(o); } }
    const comp0 = label(n, nb, () => true), big = comp0.size.indexOf(Math.max(...comp0.size)); let root = 0, bs = -1e9; for (let i = 0; i < n; i++) if (comp0.id[i] === big) { const v = dep[i] * 4 - Math.abs(P[i * 3 + 2] - NZ / 2) * .35 - Math.abs(P[i * 3] - NX / 2) * .3; if (v > bs) { bs = v; root = i; } }
    const roots = []; for (let i = 0; i < n; i++) if (Math.abs(P[i * 3] - P[root * 3]) <= 1 && Math.abs(P[i * 3 + 1] - P[root * 3 + 1]) <= 1 && Math.abs(P[i * 3 + 2] - P[root * 3 + 2]) <= 3) roots.push(i);
    const w = new Float32Array(n); let mass = 0; for (let i = 0; i < n; i++) { w[i] = occ[cells[i]]; mass += w[i]; }
    /* 不在結構格裡的薄殼、天線：跟著最近的結構格一起掉 */
    const own = new Int32Array(NC).fill(-1), qq = []; for (let i = 0; i < n; i++) { own[cells[i]] = i; qq.push(cells[i]); } for (let h = 0; h < qq.length; h++) { const [x, y, z] = xyz(qq[h]); for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) for (let c = -1; c <= 1; c++) { const X = x + a, Y = y + b, Z = z + c; if (X < 0 || Y < 0 || Z < 0 || X >= NX || Y >= NY || Z >= NZ) continue; const o = id(X, Y, Z); if (own[o] < 0) { own[o] = own[qq[h]]; qq.push(o); } } }
    const kids = Array.from({ length: n }, () => []); for (let i = 0; i < NC; i++) if (own[i] >= 0) kids[own[i]].push(i);
    const K = { org: j.org.map((v) => v * k), cell: j.cell * k, n, cells, ix, nb, P, roots, w, mass, kids, occ, loose: comp0.id, main0: big }; K.mid = mid(K, cells.map((c, i) => i)); K.cap = loads(K, () => true, null).load.map((l) => l * (tough ? tough.safe : SAFE) + 5); K.chunk = tough && tough.chunk; return K;
  }
  function label(n, nb, ok) { const L = new Int32Array(n).fill(-1), size = []; for (let i = 0; i < n; i++) { if (L[i] >= 0 || !ok(i)) continue; const q = [i], c = size.length; L[i] = c; for (let h = 0; h < q.length; h++) for (let d = 0; d < 6; d++) { const o = nb[q[h] * 6 + d]; if (o >= 0 && L[o] < 0 && ok(o)) { L[o] = c; q.push(o); } } size.push(q.length); } return { id: L, size }; }
  /* 載重：由核心往外量距離，再由外往內把重量平均分給更靠近核心的鄰格 */
  function loads(K, ok) {
    const { n, nb, w, roots } = K, dist = new Int32Array(n).fill(-1), q = []; for (const r of roots) if (ok(r)) { dist[r] = 0; q.push(r); }
    for (let h = 0; h < q.length; h++) for (let d = 0; d < 6; d++) { const o = nb[q[h] * 6 + d]; if (o >= 0 && dist[o] < 0 && ok(o)) { dist[o] = dist[q[h]] + 1; q.push(o); } }
    const load = new Float32Array(n); for (let h = q.length - 1; h >= 0; h--) { const i = q[h]; load[i] += w[i]; if (!dist[i]) continue; let c = 0; for (let d = 0; d < 6; d++) { const o = nb[i * 6 + d]; if (o >= 0 && dist[o] === dist[i] - 1) c++; } const v = load[i] / c; for (let d = 0; d < 6; d++) { const o = nb[i * 6 + d]; if (o >= 0 && dist[o] === dist[i] - 1) load[o] += v; } } return { load, dist, seen: q.length };
  }
  const freeLayer = (o) => { for (let i = 0; i < NL; i++) { const l = (next + i) % NL, w = owner[l]; if (!w || w.dead) { next = l + 1; owner[l] = o; return l; } } return -1; };
  /* 缺損不能跑在生命值前面：掉了三成血的艦，最多缺一成多的結構 */
  const BULK = { whale: 1.2, ipc: 1.05, cruis: .58, king: 1 }, budget = (s) => (s.doomed ? .46 : Math.min(MAX_LOST, .05 + .42 * (1 - s.hp / s.hpMax))) * (TOUGH[s.kind] ? .6 : 1);
  const mark = (l) => dirty.add(l), keyOf = (s) => D[KEY[s.kind]];
  function info(row, l, K, deb) { global.SWDamage.meta(row, [l + 1, Math.random(), global.G.t, deb ? 1 : 0], [K.org[0], K.org[1], K.org[2], 1 / K.cell]); }
  function ensure(s) {
    if (s.st) return s.st; if (!has(s) || s.dead) return null; const row = global.SWDamage.row(s); if (!row) return null; const l = freeLayer(s); if (l < 0) return null; const K = keyOf(s); M.fill(0, l * LS, (l + 1) * LS);
    const st = s.st = { l, K, lost: 0, gone: new Uint8Array(K.n), sites: [], hot: global.G.t, solve: -1, pass: 0, arcT: 0, fireT: 0, eng: 0 }; info(row, l, K); mark(l); live.add(s); return st;
  }
  /* 世界 → 格座標 */
  const _p = new THREE.Vector3(); function toCell(s, x, y, z) { const K = keyOf(s), v = global.SWDamage.local(s, x, y, z, _p); return [(v.x - K.org[0]) / K.cell, (v.y - K.org[1]) / K.cell, (v.z - K.org[2]) / K.cell]; }
  function toWorld(s, c) { const K = keyOf(s); return global.SWDamage.toWorld(s, K.org[0] + c[0] * K.cell, K.org[1] + c[1] * K.cell, K.org[2] + c[2] * K.cell); }
  const unit = (s) => keyOf(s).cell * (s.scale || 1), solidAt = (st, K, x, y, z) => { const X = x | 0, Y = y | 0, Z = z | 0; if (x < 0 || y < 0 || z < 0 || X >= NX || Y >= NY || Z >= NZ) return false; const i = K.ix[id(X, Y, Z)]; return i >= 0 && !(st && st.gone[i]); };
  /* 沿 dir 從 p 往前找第一格還在的結構；找不到就取離彈道最近的一格 */
  function probe(s, p, dir) {
    const K = keyOf(s), st = s.st; if (dir) for (let t = -3; t < 40; t += .4) { const x = p[0] + dir[0] * t, y = p[1] + dir[1] * t, z = p[2] + dir[2] * t; if (solidAt(st, K, x, y, z)) return [x, y, z]; }
    let b = -1, bd = 1e9; for (let i = 0; i < K.n; i++) { if (st && st.gone[i]) continue; const x = K.P[i * 3] + .5 - p[0], y = K.P[i * 3 + 1] + .5 - p[1], z = K.P[i * 3 + 2] + .5 - p[2]; let d = x * x + y * y + z * z; if (dir) { const a = x * dir[0] + y * dir[1] + z * dir[2]; d = d - a * a + Math.max(0, a) * .1; } if (d < bd) { bd = d; b = i; } } return b < 0 ? null : [K.P[b * 3] + .5, K.P[b * 3 + 1] + .5, K.P[b * 3 + 2] + .5];
  }
  function stamp(st, c, r, ch, k) {   // ch 0＝缺口（場取大）、1＝淺坑（累加，上限 0.8）；兩者都加焦黑
    const o0 = st.l * LS, R = r + (ch ? 1 : 6.5), x0 = Math.max(0, Math.floor(c[0] - R)), x1 = Math.min(NX - 1, Math.ceil(c[0] + R)), y0 = Math.max(0, Math.floor(c[1] - R)), y1 = Math.min(NY - 1, Math.ceil(c[1] + R)), z0 = Math.max(0, Math.floor(c[2] - R)), z1 = Math.min(NZ - 1, Math.ceil(c[2] + R));
    for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) for (let z = z0; z <= z1; z++) { const d = Math.sqrt((x + .5 - c[0]) ** 2 + (y + .5 - c[1]) ** 2 + (z + .5 - c[2]) ** 2), o = o0 + at[id(x, y, z)]; if (d > R) continue; if (!ch) { M[o + 3] = 255; const f = Math.max(0, Math.min(1, .5 + (r - d) / 3)) * 255; if (f > M[o]) M[o] = f; } else { const f = Math.max(0, 1 - d / r) * k * 255; if (f > 0) M[o + 1] = Math.min(204, M[o + 1] + f); } const b = Math.max(0, 1 - Math.max(0, d - r) / (ch ? .8 : 2.6)) * (ch ? k * .3 : 1) * 255; if (b > 0) M[o + 2] = ch ? Math.min(56, M[o + 2] + b) : Math.max(M[o + 2], b); }
    mark(st.l);
  }
  function sync(st) { const K = st.K, o0 = st.l * LS; let lost = 0; for (let i = 0; i < K.n; i++) { if (!st.gone[i] && M[o0 + at[K.cells[i]]] > 127) st.gone[i] = 1; if (st.gone[i]) lost += K.w[i]; } st.lost = lost / K.mass; }
  /* 飛彈（或艦內殉爆）：r＝炸掉的半徑（公尺）。回傳實際炸開的世界座標 */
  function blast(s, x, y, z, dx, dy, dz, r) {
    const st = ensure(s); if (!st) return null; let dir = null; if (dx != null) { const a = toCell(s, x, y, z), b = toCell(s, x + dx, y + dy, z + dz), l = Math.hypot(b[0] - a[0], b[1] - a[1], b[2] - a[2]) || 1; dir = [(b[0] - a[0]) / l, (b[1] - a[1]) / l, (b[2] - a[2]) / l]; }
    const p = toCell(s, x, y, z), c = probe(s, p, dir); if (!c) return null; let R = r / unit(s); if (st.lost > budget(s)) R = Math.min(R, .6); if (dir) for (let i = 0; i < 3; i++) c[i] += dir[i] * R * .35;
    stamp(st, c, R, 0, 1); sync(st); st.hot = global.G.t; st.solve = global.G.t + .12; st.pass = 0; info(s.wslot, st.l, st.K);
    const w = toWorld(s, c), n = dir ? dir.map((v) => -v) : [0, 1, 0]; st.sites.push({ c, r: R, n, t: global.G.t }); if (st.sites.length > 10) st.sites.shift(); return w;
  }
  function preview(s, x, y, z, dx, dy, dz) { const a = toCell(s, x, y, z), b = toCell(s, x + dx, y + dy, z + dz), l = Math.hypot(b[0] - a[0], b[1] - a[1], b[2] - a[2]) || 1, c = probe(s, a, [(b[0] - a[0]) / l, (b[1] - a[1]) / l, (b[2] - a[2]) / l]); return c && toWorld(s, c); }
  /* 雷射、快砲：很淺的坑，鄰近的自動累加在同一格 */
  function graze(s, dmg, x, y, z) { const st = ensure(s); if (!st) return false; const K = st.K, a = toCell(s, x, y, z), cx = K.mid[0] - a[0], cy = K.mid[1] - a[1], l = Math.hypot(cx, cy) || 1, c = probe(s, a, [cx / l, cy / l, 0]); if (c) { /* 往艦體中軸找外殼 */ c[0] += rnd(-.4, .4); c[1] += rnd(-.4, .4); c[2] += rnd(-.4, .4); stamp(st, c, 1.5, 1, Math.min(.5, .10 + 9 * dmg / s.hpMax)); } return true; }
  /* 把一群結構格挖空；keep＝另一層（脫落塊）要保留的內容 */
  function remove(st, list, l2) {
    const K = st.K, o0 = st.l * LS, o2 = l2 * LS; if (l2 >= 0) for (let i = 0; i < NC; i++) { M[o2 + at[i]] = 255; M[o2 + at[i] + 1] = 0; M[o2 + at[i] + 2] = 255; M[o2 + at[i] + 3] = 0; }
    for (const i of list) { st.gone[i] = 1; for (const c of K.kids[i]) { const o = at[c]; if (l2 >= 0) { M[o2 + o] = M[o0 + o]; M[o2 + o + 1] = M[o0 + o + 1]; M[o2 + o + 2] = Math.max(150, M[o0 + o + 2]); M[o2 + o + 3] = 255; } M[o0 + o] = 255; M[o0 + o + 2] = 255; M[o0 + o + 3] = 255; } } mark(st.l); if (l2 >= 0) mark(l2);
  }
  const mid = (K, list) => { const c = [0, 0, 0]; for (const i of list) for (let a = 0; a < 3; a++) c[a] += K.P[i * 3 + a] + .5; return c.map((v) => v / list.length); };
  function puff(s, c, k) { const w = toWorld(s, c), u = unit(s), e = s.side === 'e'; if (camera.position.distanceTo(_p.set(w[0], w[1], w[2])) > 9000) return; fx.debris(w[0], w[1], w[2], Math.min(8, 2 + k), 26 + u * 2, u * .22); fx.boom(w[0], w[1], w[2], s.vx || 0, s.vy || 0, s.vz || 0, u * (1.1 + k * .12), 1, e ? 1 : 0, 0, .9); }
  function detach(s, st, list) {
    const K = st.K, c = mid(K, list), row = debris.length < MAX_DEBRIS && !s.doomed ? 1 : 0, o = { dead: false, kind: s.kind, side: s.side, scale: s.scale || 1, d: s.d, isDebris: true, st: null }, l = row ? freeLayer(o) : -1, r2 = l >= 0 ? global.SWDamage.copyRow(s, o) : 0;
    if (l >= 0 && !r2) owner[l] = null; remove(st, list, r2 ? l : -1); puff(s, c, Math.min(6, list.length / 4)); if (!r2) return;
    o.wslot = r2; info(r2, l, K, true); o.st = { l, K, lost: 0 }; o.q = global.SWDamage.quat(s).clone(); o.com = [K.org[0] + c[0] * K.cell, K.org[1] + c[1] * K.cell, K.org[2] + c[2] * K.cell]; const w = toWorld(s, c), out = new THREE.Vector3(w[0] - s.x, w[1] - s.y, w[2] - s.z), u = unit(s); if (out.lengthSq() < 1) out.set(0, 1, 0); out.normalize();
    o.cx = w[0]; o.cy = w[1]; o.cz = w[2]; const v = u * rnd(.5, 1.1); o.vx = (s.vx || 0) + out.x * v + rnd(-1, 1); o.vy = (s.vy || 0) + out.y * v + rnd(-1, 1); o.vz = (s.vz || 0) + out.z * v + rnd(-1, 1); o.ax = new THREE.Vector3(rnd(-1, 1), rnd(-1, 1), rnd(-1, 1)).normalize(); o.w = rnd(.08, .3) / (1 + list.length * .01); o.t0 = global.G.t; o.life = rnd(14, 20); o.size = Math.cbrt(list.length) * u; o.fireT = 0; place(o); debris.push(o);
  }
  const _q = new THREE.Quaternion(); function place(o) { _p.set(o.com[0], o.com[1], o.com[2]).multiplyScalar(o.scale).applyQuaternion(o.q); o.x = o.cx - _p.x; o.y = o.cy - _p.y; o.z = o.cz - _p.z; }
  /* 結構求解一次：斷開的脫落、超載的垮掉。還有變化就回 true */
  function solve(s) {
    const st = s.st, K = st.K, ok = (i) => !st.gone[i]; let any = false; const L = label(K.n, K.nb, ok); if (!L.size.length) return false; const cnt = new Map(); for (const r of K.roots) if (ok(r)) cnt.set(L.id[r], (cnt.get(L.id[r]) || 0) + 1);
    let main = -1, best = 0; for (const [c, v] of cnt) if (v > best) { best = v; main = c; } if (main < 0 || L.size[main] < K.n * .2) main = L.size.indexOf(Math.max(...L.size));
    const parts = new Map(); for (let i = 0; i < K.n; i++) { const c = L.id[i]; if (c < 0 || c === main || K.loose[i] !== K.main0) continue; if (!parts.has(c)) parts.set(c, []); parts.get(c).push(i); }
    for (const p of [...parts.values()].sort((a, b) => b.length - a.length)) { if (p.length > K.n * (K.chunk || MAX_CHUNK) || st.lost + p.length / K.n > budget(s) + .1) continue; if (p.length >= 4) detach(s, st, p); else { remove(st, p, -1); puff(s, mid(K, p), 1); } any = true; }
    if (st.lost < budget(s)) { const R = loads(K, (i) => ok(i) && L.id[i] === main), over = []; for (let i = 0; i < K.n; i++) if (R.dist[i] > 0 && R.load[i] > K.cap[i]) over.push(i); if (over.length) { over.sort((a, b) => R.load[b] / K.cap[b] - R.load[a] / K.cap[a]); const cut = over.slice(0, 6); remove(st, cut, -1); puff(s, mid(K, cut), cut.length); any = true; } }
    sync(st); return any;
  }
  /* 火、煙、電弧：從缺口邊緣冒出來 */
  function arc(s, a, b, e, w) { const n = 5, u = unit(s), P = [toWorld(s, a)], B = toWorld(s, b); for (let i = 1; i < n; i++) { const k = i / n; P.push([P[0][0] + (B[0] - P[0][0]) * k + rnd(-.32, .32) * u, P[0][1] + (B[1] - P[0][1]) * k + rnd(-.32, .32) * u, P[0][2] + (B[2] - P[0][2]) * k + rnd(-.32, .32) * u]); } P.push(B); const col = e ? [1.1, .55, 2.2] : [.6, 1.1, 2.2], dl = rnd(0, .03); for (let i = 0; i < n; i++) fx.beam(P[i][0], P[i][1], P[i][2], P[i + 1][0], P[i + 1][1], P[i + 1][2], { color: col, width: w, dur: rnd(.05, .11), len: 0, delay: dl }); fx.emit(P[0][0], P[0][1], P[0][2], 0, 0, 0, col[0], col[1], col[2], w * 14, .07, 0, 0); fx.emit(B[0], B[1], B[2], 0, 0, 0, col[0], col[1], col[2], w * 9, .06, 0, 0); }
  const rim = (q) => { const a = rnd(0, 6.283), c = rnd(-1, .5), s = Math.sqrt(1 - c * c), d = [Math.cos(a) * s, Math.sin(a) * s, c], n = q.n, dn = d[0] * n[0] + d[1] * n[1] + d[2] * n[2], k = dn > .5 ? -1 : 1; return [q.c[0] + d[0] * k * q.r * .95, q.c[1] + d[1] * k * q.r * .95, q.c[2] + d[2] * k * q.r * .95]; };
  function effects(dt) {
    const c = camera.position, near = []; for (const s of live) { if (s.dead || s.hidden) continue; const d = Math.hypot(s.x - c.x, s.y - c.y, s.z - c.z); if (d < 6500 && s.st.sites.length) near.push([d, s]); } near.sort((a, b) => a[0] - b[0]); const lite = global.G.lite; near.length = Math.min(near.length, lite ? 5 : 8);
    for (const s of global.SWDamage.skins) {   // build 94：兩艘超硬大船的淺坑：剛打開的十幾秒冒火、噴火花、偶爾放電
      if (s.dead) { global.SWDamage.skins.delete(s); continue; } if (s.hidden || Math.hypot(s.x - c.x, s.y - c.y, s.z - c.z) > 9000) continue; s.skT = (s.skT || 0) - dt; if (s.skT > 0) continue; s.skT = .1;
      for (const w of s.skinW) { const h = Math.exp((w.h - global.G.t) / 9); if (h < .12 || Math.random() > h * .75) continue; const p = global.SWDamage.world(s, w), z = w.r * (s.scale || 1) * .3, a = rnd(-.6, .6) * z, b = rnd(-.6, .6) * z, x = p[0] + p[4] * a + p[5] * b, y = p[1] - p[3] * a, q = p[2] - p[3] * b;
        fx.fire(x, y, q, p[3] * z * .3, p[4] * z * .3, p[5] * z * .3, z * .12, z * rnd(.35, .7), rnd(.8, 1.5), [1, .45, .1], 1.2, .8, { purple: 0 }); if (Math.random() < .3) fx.smoke(x, y, q, p[3] * z * .35, p[4] * z * .35, p[5] * z * .35, z * .2, z * rnd(.8, 1.4), rnd(2, 3.6), [.5, .2, .06], .5, .6);
        for (let i = 0; i < 2; i++) fx.emit(x, y, q, p[3] * rnd(15, 60) + rnd(-16, 16), p[4] * rnd(15, 60) + rnd(-16, 16), p[5] * rnd(15, 60) + rnd(-16, 16), 1.5, .75, .22, rnd(1.2, 2.4), rnd(.6, 1.5), 1); }
    }
    let rank = -1; for (const [d, s] of near) { rank++;
      const st = s.st, u = unit(s), e = s.side === 'e', S = st.sites, f = d > 3500 ? .45 : 1; st.fireT -= dt; st.arcT -= dt;
      if (st.fireT <= 0) { st.fireT = (rank < 2 ? .12 : .2) / f;   /* 最近的兩艘全量，其餘減半 */ for (let i = 0, n = Math.min(3, S.length); i < n; i++) { const q = S[(Math.random() * S.length) | 0], age = global.G.t - q.t, h = .4 + .6 * Math.exp(-age / 14), p = toWorld(s, rim(q)), o = toWorld(s, [q.c[0] + q.n[0], q.c[1] + q.n[1], q.c[2] + q.n[2]]), a = toWorld(s, q.c), nx = (o[0] - a[0]) / u, ny = (o[1] - a[1]) / u, nz = (o[2] - a[2]) / u, v = rnd(4, 14), z = Math.max(4, q.r * u);
        if (Math.random() < h) fx.fire(p[0], p[1], p[2], s.vx + nx * v, s.vy + ny * v, s.vz + nz * v, z * .18, z * rnd(.45, .8), rnd(.7, 1.3), e ? [.72, .3, 1] : [1, .45, .1], 1.2, .85, { purple: e ? 1 : 0 });
        if (Math.random() < .3 * h) fx.smoke(p[0], p[1], p[2], s.vx * .4 + nx * v, s.vy * .4 + ny * v, s.vz * .4 + nz * v, z * .25, z * rnd(1, 1.7), rnd(2.2, 3.8), e ? [.32, .12, .5] : [.5, .2, .06], .5, .7);
        if (Math.random() < .5) fx.emit(p[0], p[1], p[2], s.vx + nx * rnd(10, 45) + rnd(-12, 12), s.vy + ny * rnd(10, 45) + rnd(-12, 12), s.vz + nz * rnd(10, 45) + rnd(-12, 12), e ? .9 : 1.3, e ? .4 : .7, e ? 1.4 : .25, rnd(.9, 1.8), rnd(.5, 1.2), 1.2); } }
      if (st.arcT <= 0) { st.arcT = rnd(.04, .3) / f / Math.min(1.6, .7 + S.length * .15); const q = S[(Math.random() * S.length) | 0], n = Math.random() < .3 ? 2 : 1; for (let i = 0; i < n; i++) arc(s, rim(q), rim(q), e, Math.max(.35, u * .05)); }
    }
  }
  function step(dt) {
    const t = global.G.t; if (t < last - .5) reset(); last = t;
    let budgetN = 2; for (const s of live) { const st = s.st; if (!st || s.dead) { live.delete(s); continue; } if (st.solve >= 0 && t >= st.solve && budgetN-- > 0) { if (solve(s) && ++st.pass < 14) st.solve = t + .22; else st.solve = -1; } }
    for (let i = debris.length - 1; i >= 0; i--) { const o = debris[i], age = t - o.t0; if (age > o.life) { o.dead = true; debris.splice(i, 1); continue; } o.cx += o.vx * dt; o.cy += o.vy * dt; o.cz += o.vz * dt; o.q.premultiply(_q.setFromAxisAngle(o.ax, o.w * dt)); place(o); o.dis = Math.max(0, (age - o.life + 5) / 5); o.fireT -= dt;
      if (o.fireT <= 0 && age < 9 && camera.position.distanceTo(_p.set(o.cx, o.cy, o.cz)) < 5000) { o.fireT = .22; const e = o.side === 'e', z = o.size * .3; fx.fire(o.cx + rnd(-1, 1) * z, o.cy + rnd(-1, 1) * z, o.cz + rnd(-1, 1) * z, o.vx, o.vy, o.vz, z * .2, z * rnd(.5, .9), rnd(.7, 1.2), e ? [.72, .3, 1] : [1, .45, .1], 1.2, .7, { purple: e ? 1 : 0 }); } }
    effects(dt);
  }
  function reset() { owner.fill(null); live.clear(); debris.length = 0; dirty.clear(); }
  function flush() { let n = 0; const now = performance.now(); for (const l of dirty) { if (now - upT[l] < 90) continue; upT[l] = now; dirty.delete(l); C.tex.addLayerUpdate(l); C.tex.needsUpdate = true; if (++n >= 6) break; } }
  /* 炸開：碎塊接手這一層 */
  function toWreck(s, g) { if (!s.st) return; owner[s.st.l] = g; g.st = s.st; live.delete(s); }
  const goneAt = (s, a) => { const st = s.st, K = st && st.K; if (!K || !st.gone) return false; const x = Math.floor((a.x - K.org[0]) / K.cell), y = Math.floor((a.y - K.org[1]) / K.cell), z = Math.floor((a.z - K.org[2]) / K.cell); return x >= 0 && y >= 0 && z >= 0 && x < NX && y < NY && z < NZ && M[st.l * LS + at[id(x, y, z)]] > 127; };
  /* 飛彈的爆破半徑（公尺）：依傷害的立方根 */
  const radius = (s, dmg) => Math.max(5, Math.min(32, 12.5 * Math.cbrt(dmg / 700) * BULK[s.kind]));
  function setup(fleet, json) { for (const k in KEY) { const F = fleet.kinds[k], j = json && json[KEY[k]]; if (F && j) D[KEY[k]] = prep(j, F.size.z / j.len, TOUGH[k]); } }
  global.SWStruct = { setup, has, ensure, preview, blast, graze, step, flush, toWreck, goneAt, radius, debris, live, owner, reset, _D: D, _solve: solve, _toCell: toCell, _toWorld: toWorld, set on(v) { enabled = v; }, get on() { return enabled; } };
})(window);
