/* sw-damage.js — v3 build 80：艦體損傷紀錄（對應 godot/scripts/hull_damage.gd，兩邊規則要一起改）
 * 每艘受損的大艦佔貼圖一列：最多 8 個彈孔，位置吸附到模型表面；炸開後碎塊接手同一列並加上斷口。著色在 engine/hull-damage.js
 *   SWDamage.hit(ship, dmg, x, y, z)   受到傷害：每累積約 7% 生命多一個彈孔
 *   SWDamage.add(ship, x, y, z, r)     直接留下彈孔（r＝焦黑範圍，公尺；破口約為它的三分之一）
 *   SWDamage.pack(ship) / toWreck(ship, grp, frag) / flush() */
(function (global) {
  'use strict';
  const H = global.SW2.HDMG, D = H.data, W = H.W, N = H.H, NW = 8, owner = new Array(N).fill(null), samples = {}, rnd = (a, b) => a + Math.random() * (b - a); let cuts = {}, dirty = false, next = 1, last = 0;
  fetch('../assets/space-war/models/pack/frag/cuts.json').then((r) => r.json()).then((j) => { cuts = j; }).catch(() => {});
  const _q = new THREE.Quaternion(), _v = new THREE.Vector3(), _e = new THREE.Matrix4(), _x = new THREE.Vector3(), _y = new THREE.Vector3(), _z = new THREE.Vector3();
  function basis(s) {   // 與 sw-fleet 的 writeMat／writeQuat 一致
    if (s.q) return _q.set(s.q.x, s.q.y, s.q.z, s.q.w); const cy = Math.cos(s.h), sn = Math.sin(s.h), cp = Math.cos(s.p), sp = Math.sin(s.p);
    _x.set(cy, 0, -sn); _y.set(-sn * sp, cp, -cy * sp); _z.set(sn * cp, sp, cy * cp); if (s.roll) { const cr = Math.cos(s.roll), sr = Math.sin(s.roll), ax = _x.clone(); _x.multiplyScalar(cr).addScaledVector(_y, sr); _y.multiplyScalar(cr).addScaledVector(ax, -sr); }
    return _q.setFromRotationMatrix(_e.makeBasis(_x, _y, _z));
  }
  function surf(kind) {   // 模型表面取樣點（彈孔要貼在船殼上，不能浮在命中橢球上）
    if (samples[kind] !== undefined) return samples[kind]; const K = fleet && fleet.kinds[kind]; if (!K) return null; const P = []; let tot = 0; K.meshes.forEach((m) => { tot += m.geometry.attributes.position.count; });
    K.meshes.forEach((m) => { const p = m.geometry.attributes.position, n = m.geometry.attributes.normal; for (let i = 0, c = Math.ceil(900 * p.count / tot); i < c; i++) { const k = (Math.random() * p.count) | 0, l = Math.hypot(n.getX(k), n.getY(k), n.getZ(k)) || 1; P.push([p.getX(k), p.getY(k), p.getZ(k), n.getX(k) / l, n.getY(k) / l, n.getZ(k) / l]); } });
    return (samples[kind] = P);
  }
  function slot(o) { for (let i = 0; i < N - 1; i++) { const k = 1 + (next - 1 + i) % (N - 1), w = owner[k]; if (!w || w.dead) { next = k % (N - 1) + 1; owner[k] = o; D.fill(0, k * W * 4, (k + 1) * W * 4); dirty = true; return k; } } return 0; }
  function put(sl, i, a) { D.set(a, (sl * W + i * 2) * 4); dirty = true; }
  const write = (s, w) => put(s.wslot, w.i, [w.p[0], w.p[1], w.p[2], w.r, w.t, w.s, w.h, 0]);
  const sizeOf = (s) => { const K = fleet.kinds[s.kind]; return Math.max(7, Math.min(110, (K ? K.size.z * (s.scale || 1) * .46 : s.rad * .5) * rnd(.16, .27))); };
  /* 結構破壞（sw-struct.js）用的介面：列號、第 24／25 欄、座標換算 */
  const row = (s) => s.wslot || (s.wslot = slot(s)), meta = (sl, a, b) => { D.set(a, (sl * W + 24) * 4); D.set(b, (sl * W + 25) * 4); dirty = true; }, quat = (s) => basis(s);
  function copyRow(s, o) { const k = slot(o); if (k) { D.copyWithin(k * W * 4, s.wslot * W * 4, (s.wslot + 1) * W * 4); dirty = true; } return k; }
  const local = (s, x, y, z, out) => out.set(x - s.x, y - s.y, z - s.z).applyQuaternion(basis(s).conjugate()).multiplyScalar(1 / (s.scale || 1)), toWorld = (s, x, y, z) => { const q = basis(s); _x.set(x, y, z).multiplyScalar(s.scale || 1).applyQuaternion(q); return [s.x + _x.x, s.y + _x.y, s.z + _x.z]; };
  const ok = (s) => s.d && !s.isDebris && s.d.hp > 1000 && s.kind !== 'moon';
  function add(s, x, y, z, r) {
    const P = ok(s) && surf(s.kind); if (!P || !P.length) return; const u = s.scale || 1; _v.set(x - s.x, y - s.y, z - s.z).applyQuaternion(basis(s).conjugate()).multiplyScalar(1 / u); const l = _v.length() || 1; let b = null, bd = 1e30;
    for (const p of P) { const d = ((p[0] - _v.x) ** 2 + (p[1] - _v.y) ** 2 + (p[2] - _v.z) ** 2) * ((p[3] * _v.x + p[4] * _v.y + p[5] * _v.z) / l > .1 ? 1 : 3); if (d < bd) { bd = d; b = p; } }
    r /= u; const L = s.wounds || (s.wounds = []), full = L.length >= NW; let near = null, nd = 1e30; for (const w of L) { const d = Math.hypot(w.p[0] - b[0], w.p[1] - b[1], w.p[2] - b[2]); if (d < nd) { nd = d; near = w; } }
    if (near && (full || nd < (near.r + r) * .45)) { near.r = Math.min(near.r * 1.12, near.r0 * 1.7); near.h = G.t; write(s, near); return; }   // 打在舊傷上：傷口擴大、重新燒紅
    if (full && s.st) { const o = L.reduce((a, b) => b.h < a.h ? b : a); Object.assign(o, { p: b, r, r0: r, t: G.t, h: G.t }); write(s, o); return; }   // 結構破壞的艦：洞留在遮罩裡，傷口紀錄只保留最近的
    if (!s.wslot && !(s.wslot = slot(s))) return; const w = { i: L.length, p: b, r, r0: r, t: G.t, h: G.t, s: Math.random() }; L.push(w); write(s, w);
  }
  /* v3 build 94（使用者 2026-12-30 指定）：黑塔空間站、仙舟無畏級超硬——飛彈只在表面剝出淺坑（坑裡是假艙室），同一處再打只會重新燒紅，不會更深、不會打穿。最多 12 個，44 欄起 */
  const SKIN = { hss: 1, xzd: 1 }, skins = new Set();
  function skin(s, x, y, z) {
    const P = surf(s.kind); if (!P || !P.length || !row(s)) return; const u = s.scale || 1; _v.set(x - s.x, y - s.y, z - s.z).applyQuaternion(basis(s).conjugate()).multiplyScalar(1 / u); const l = _v.length() || 1; let b = P[0], bd = 1e30;
    for (const p of P) { const d = ((p[0] - _v.x) ** 2 + (p[1] - _v.y) ** 2 + (p[2] - _v.z) ** 2) * ((p[3] * _v.x + p[4] * _v.y + p[5] * _v.z) / l > .1 ? 1 : 3); if (d < bd) { bd = d; b = p; } }
    const S = s.skinW || (s.skinW = []), r = rnd(46, 82) / u; let w = S.find((q) => Math.hypot(q.p[0] - b[0], q.p[1] - b[1], q.p[2] - b[2]) < (q.r + r) * .28);
    if (w) { w.h = G.t; w.r = Math.min(w.r * 1.06, w.r0 * 1.25); } else { w = S.length < H.NX ? { i: S.length } : S.reduce((p, q) => (q.h < p.h ? q : p)); if (w.p === undefined) S.push(w); Object.assign(w, { p: b, r, r0: r, t: G.t, h: G.t, s: Math.random() }); }
    D.set([w.p[0], w.p[1], w.p[2], w.r, w.t, w.s, w.h, 0], (s.wslot * W + 44 + w.i * 2) * 4); D[(s.wslot * W + 24) * 4] = -1; dirty = true; skins.add(s);
  }
  function hit(s, dmg, x, y, z, m) {   // m＝打中的飛彈
    if (!ok(s)) return; if (m && SKIN[s.kind]) { skin(s, x, y, z); return; } const X = global.SWStruct; if (X && X.has(s)) { if (m) { const r = X.radius(s, dmg), w = X.blast(s, x, y, z, m.vx, m.vy, m.vz, r); if (w) { add(s, w[0], w[1], w[2], r * 1.7); return; } } else if (X.graze(s, dmg, x, y, z)) return; } s.wacc = (s.wacc || 0) + dmg / s.hpMax; if (s.wacc >= .07) { s.wacc %= .07; add(s, x, y, z, sizeOf(s)); } }
  function world(s, w) { const q = basis(s), u = s.scale || 1, a = _x.set(w.p[0] * u, w.p[1] * u, w.p[2] * u).applyQuaternion(q), n = _y.set(w.p[3], w.p[4], w.p[5]).applyQuaternion(q); return [s.x + a.x, s.y + a.y, s.z + a.z, n.x, n.y, n.z]; }
  const code = (s) => 4 * (s.wslot + (s.side === 'e' ? 256 : 0));
  /* v3 build 94：光束的熔痕。track＝在船殼上挑一段拖行路徑（兩個表面點，模型座標）；burn＝寫進貼圖（26 欄起，每筆 3 格）：起點, 半寬｜終點, 亂數｜開始時刻, 結束時刻, 強度, 0 */
  const NB = H.NB;
  function track(s, x, y, z, len) {
    const P = ok(s) && surf(s.kind); if (!P || !P.length) return null; const u = s.scale || 1; _v.set(x - s.x, y - s.y, z - s.z).applyQuaternion(basis(s).conjugate()).multiplyScalar(1 / u); const l = _v.length() || 1; let a = null, bd = 1e30;
    for (const p of P) { const d = ((p[0] - _v.x) ** 2 + (p[1] - _v.y) ** 2 + (p[2] - _v.z) ** 2) * ((p[3] * _v.x + p[4] * _v.y + p[5] * _v.z) / l > .1 ? 1 : 3); if (d < bd) { bd = d; a = p; } }
    let b = null, n = 0, alt = null, ad = 0; const L = len / u; for (const p of P) { const dx = p[0] - a[0], dy = p[1] - a[1], dz = p[2] - a[2], d = Math.hypot(dx, dy, dz); if (d < L * .25 || d > L * 4 || p[3] * a[3] + p[4] * a[4] + p[5] * a[5] < .6 || Math.abs(dx * a[3] + dy * a[4] + dz * a[5]) > d * .12) continue; if (d >= L * .55 && d <= L * 1.25) { if (Math.random() * ++n < 1) b = p; } else if (d > ad) { ad = d; const k = Math.min(1, L / d); alt = [a[0] + dx * k, a[1] + dy * k, a[2] + dz * k]; } }   /* 同一面、幾乎共平面的點裡隨機挑一個；平板上取樣點稀，找不到剛好的就用最遠的那個方向 */
    b = b || alt;
    return { a, b: b || a };
  }
  const at3 = (T, k) => [T.a[0] + (T.b[0] - T.a[0]) * k, T.a[1] + (T.b[1] - T.a[1]) * k, T.a[2] + (T.b[2] - T.a[2]) * k];
  function burn(s, T, k0, dur, w) {   // 從路徑的 k0 處開始燒到終點
    if (!s.wslot && !(s.wslot = slot(s))) return null; const B = s.burns || (s.burns = []); let e = B.length < NB ? null : B.reduce((p, q) => (q.t1 < p.t1 ? q : p)); if (!e) { e = { i: B.length }; B.push(e); } else if (e.t1 > G.t) return null;   // 六道都還在燒：這一道只留淺坑
    const p = at3(T, k0); e.t1 = G.t + dur; e.p = p; e.T = T; e.t0 = G.t; const o = (s.wslot * W + 26 + e.i * 3) * 4; D.set([p[0], p[1], p[2], w / (s.scale || 1), T.b[0], T.b[1], T.b[2], Math.random(), G.t, e.t1, 1, 0], o); dirty = true; return e;
  }
  function burnEnd(s, e) { if (!e || e.t1 <= G.t || !s.wslot || owner[s.wslot] !== s) return; const k = (G.t - e.t0) / Math.max(.01, e.t1 - e.t0), o = (s.wslot * W + 26 + e.i * 3) * 4; for (let i = 0; i < 3; i++) D[o + 4 + i] = e.p[i] + (e.T.b[i] - e.p[i]) * k; D[o + 9] = e.t1 = G.t; dirty = true; }   // 光束提早斷掉：熔痕停在目前的位置
  const trackAt = (s, T, k) => { const p = at3(T, k), q = toWorld(s, p[0], p[1], p[2]), n = _z.set(T.a[3], T.a[4], T.a[5]).applyQuaternion(basis(s)); return [q[0], q[1], q[2], n.x, n.y, n.z]; };
  /* 給著色器的損傷值：損傷 ＋ 4×列號（軍團 +256） */
  function pack(s) { if (s.isDebris) return code(s) + 2 + Math.min(.99, s.dis || 0); if (!ok(s) || !s.hpMax || (!s.wslot && !s.doomed)) return 0; s.wslot = s.wslot || 0; return Math.min(1.999, s.doomed ? 1 + Math.min(1, (G.t - s.doomT) / s.doomL) : Math.min(1, Math.max(0, 1 - s.hp / s.hpMax))) + code(s); }
  /* 炸開：碎塊接手這一列，並記下斷口（k＝斷片檔的縮放） */
  function toWreck(s, g, frag, k) { if (global.SWStruct) SWStruct.toWreck(s, g); if (!s.wslot) s.wslot = slot(g); owner[s.wslot] = g; (cuts[frag] || []).forEach((c, i) => put(s.wslot, NW + i, [c[0] * k, c[1] * k, c[2] * k, -c[6] * k, G.t, c[3], c[4], c[5]])); return code(s) + 2; }
  function flush() { if (G.t < last - .5) { owner.fill(null); skins.clear(); } last = G.t; H.now.value = G.t; if (dirty) { dirty = false; H.tex.needsUpdate = true; } }
  global.SWDamage = { skins, track, trackAt, burn, burnEnd, row, meta, quat, copyRow, local, toWorld, cutsOf: (f) => cuts[f] || [], hit, add, pack, world, toWreck, flush, sizeOf, owner };
})(window);
