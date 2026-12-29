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
  function hit(s, dmg, x, y, z, m) {   // m＝打中的飛彈
    if (!ok(s)) return; const X = global.SWStruct; if (X && X.has(s)) { if (m) { const r = X.radius(s, dmg), w = X.blast(s, x, y, z, m.vx, m.vy, m.vz, r); if (w) { add(s, w[0], w[1], w[2], r * 1.7); return; } } else if (X.graze(s, dmg, x, y, z)) return; } s.wacc = (s.wacc || 0) + dmg / s.hpMax; if (s.wacc >= .07) { s.wacc %= .07; add(s, x, y, z, sizeOf(s)); } }
  function world(s, w) { const q = basis(s), u = s.scale || 1, a = _x.set(w.p[0] * u, w.p[1] * u, w.p[2] * u).applyQuaternion(q), n = _y.set(w.p[3], w.p[4], w.p[5]).applyQuaternion(q); return [s.x + a.x, s.y + a.y, s.z + a.z, n.x, n.y, n.z]; }
  const code = (s) => 4 * (s.wslot + (s.side === 'e' ? 256 : 0));
  /* 給著色器的損傷值：損傷 ＋ 4×列號（軍團 +256） */
  function pack(s) { if (s.isDebris) return code(s) + 2 + Math.min(.99, s.dis || 0); if (!ok(s) || !s.hpMax || (!s.wslot && !s.doomed)) return 0; s.wslot = s.wslot || 0; return Math.min(1.999, s.doomed ? 1 + Math.min(1, (G.t - s.doomT) / s.doomL) : Math.min(1, Math.max(0, 1 - s.hp / s.hpMax))) + code(s); }
  /* 炸開：碎塊接手這一列，並記下斷口（k＝斷片檔的縮放） */
  function toWreck(s, g, frag, k) { if (global.SWStruct) SWStruct.toWreck(s, g); if (!s.wslot) s.wslot = slot(g); owner[s.wslot] = g; (cuts[frag] || []).forEach((c, i) => put(s.wslot, NW + i, [c[0] * k, c[1] * k, c[2] * k, -c[6] * k, G.t, c[3], c[4], c[5]])); return code(s) + 2; }
  function flush() { if (G.t < last - .5) owner.fill(null); last = G.t; H.now.value = G.t; if (dirty) { dirty = false; H.tex.needsUpdate = true; } }
  global.SWDamage = { row, meta, quat, copyRow, local, toWorld, cutsOf: (f) => cuts[f] || [], hit, add, pack, world, toWreck, flush, sizeOf, owner };
})(window);
