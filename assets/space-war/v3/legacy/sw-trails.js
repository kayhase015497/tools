/* sw-trails.js — v3 build 9：戰機與飛彈的光軌（單一網格、加法混色的面向鏡頭緞帶） */
'use strict';
const TRAIL = (() => {
  const SHIPS = 260, SEG = 16, VERTS = SHIPS * SEG * 2;
  const pos = new Float32Array(VERTS * 3), col = new Float32Array(VERTS * 3), idx = [];
  for (let s = 0; s < SHIPS; s++) for (let i = 0; i < SEG - 1; i++) { const a = (s * SEG + i) * 2; idx.push(a, a + 1, a + 2, a + 1, a + 3, a + 2); }
  const g = new THREE.BufferGeometry(), pa = new THREE.BufferAttribute(pos, 3).setUsage(THREE.DynamicDrawUsage), ca = new THREE.BufferAttribute(col, 3).setUsage(THREE.DynamicDrawUsage);
  g.setAttribute('position', pa); g.setAttribute('color', ca); g.setIndex(idx);
  const mesh = new THREE.Mesh(g, new THREE.MeshBasicMaterial({ vertexColors: true, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide }));
  mesh.frustumCulled = false; mesh.renderOrder = 4; scene.add(mesh);
  const hist = new Map();   // 物件 → { p: [x,y,z,...], seen }
  const COL = { fgt: [0.25, 0.7, 1.9], ifgt: [1.9, 0.6, 0.18], fly: [0.95, 0.25, 1.7], msl: [1.8, 1.3, 0.8] };
  let acc = 0, frameNo = 0;
  const cands = [], FADE = Array.from({ length: SEG }, (_, i) => Math.pow(i / (SEG - 1), 1.8));   // 尾端淡出曲線先算好
  function update(dt) {
    frameNo++; acc += dt;
    const sample = acc >= 0.04; if (sample) acc = 0;
    cands.length = 0;
    const R2 = (G.role === 'commander' ? 14000 : 6500) ** 2, c = camera.position;
    const add = (o, kind, w) => { const dx = o.x - c.x, dy = o.y - c.y, dz = o.z - c.z, d2 = dx * dx + dy * dy + dz * dz; if (d2 < R2) cands.push({ o, kind, w, d2 }); };
    for (const list of [allies, enemies]) for (const s of list) if (!s.dead && !s.hidden && (s.kind === 'fgt' || s.kind === 'ifgt' || s.kind === 'fly')) add(s, s.kind, 1.1);
    for (const m of shots) if (m.vls) add(m, 'msl', 2.2);
    cands.sort((a, b) => a.d2 - b.d2); if (cands.length > SHIPS) cands.length = SHIPS;
    let n = 0;
    for (const e of cands) {
      const o = e.o; let h = hist.get(o);
      if (!h) { h = { p: [], seen: 0 }; hist.set(o, h); }
      h.seen = frameNo;
      const p = h.p, L = p.length;
      if (L && hyp(o.x - p[L - 3], o.y - p[L - 2], o.z - p[L - 1]) > 500) p.length = 0;   // 瞬移（重生、躍遷）不拉線
      if (sample || !p.length) { p.push(o.x, o.y, o.z); if (p.length > (SEG - 1) * 3) p.splice(0, 3); }
      const np = p.length / 3, base = n * SEG * 2, cl = COL[e.kind], dist = Math.sqrt(e.d2), wid = Math.max(e.w, dist * 0.0011);
      for (let i = 0; i < SEG; i++) {
        const k = SEG - 1 - i;   // i=0 是尾端，最後一格是目前位置
        let x = o.x, y = o.y, z = o.z, ax = 0, ay = 0, az = 0, f = 0;
        if (k > 0) { const j = Math.max(0, np - k); x = p[j * 3]; y = p[j * 3 + 1]; z = p[j * 3 + 2]; }
        const k2 = Math.max(0, np - Math.max(k, 1));
        ax = o.x - p[k2 * 3]; ay = o.y - p[k2 * 3 + 1]; az = o.z - p[k2 * 3 + 2];
        const tx = c.x - x, ty = c.y - y, tz = c.z - z;
        let sx = ay * tz - az * ty, sy = az * tx - ax * tz, sz = ax * ty - ay * tx; const sl = hyp(sx, sy, sz) || 1;
        f = FADE[i] * Math.min(1, dist / 90);   // 尾端淡出；貼臉時不刺眼
        const hw = wid * (0.25 + 0.75 * i / (SEG - 1)); sx *= hw / sl; sy *= hw / sl; sz *= hw / sl;
        const v = (base + i * 2) * 3;
        pos[v] = x - sx; pos[v + 1] = y - sy; pos[v + 2] = z - sz; pos[v + 3] = x + sx; pos[v + 4] = y + sy; pos[v + 5] = z + sz;
        for (let q = 0; q < 6; q += 3) { col[v + q] = cl[0] * f; col[v + q + 1] = cl[1] * f; col[v + q + 2] = cl[2] * f; }
      }
      n++;
    }
    if (frameNo % 60 === 0) for (const [o, h] of hist) if (frameNo - h.seen > 30) hist.delete(o);
    g.setDrawRange(0, n * (SEG - 1) * 6);
    if (n) for (const at of [pa, ca]) { at.clearUpdateRanges(); at.addUpdateRange(0, n * SEG * 6); at.needsUpdate = true; }
  }
  return { update };
})();
function updateTrails(dt) { TRAIL.update(dt); }
