/* sw-plumes.js — v3 build 10：大艦引擎噴焰（單一實例化網格）；build 18 加黑塔空間站艦首導引光束 */
'use strict';
const PLUMES = (() => {
  const CAP = 1800, COL = { frig: [1.3, 0.8, 0.3], cruis: [0.3, 0.9, 1.7], hss: [1.6, 1.1, 0.35], xzd: [0.55, 1.1, 1.6], ipc: [1.7, 0.6, 0.18], whale: [0.9, 0.3, 1.7], awacs: [1.6, 0.5, 0.18], fgt: [0.3, 0.9, 1.7], ifgt: [1.7, 0.6, 0.18], fly: [0.9, 0.3, 1.7] };
  const SIZE = { frig: 3.4, cruis: 5.5, hss: 15, xzd: 16, ipc: 5.5, whale: 8, awacs: 5.5, fgt: 1.5, ifgt: 1.5, fly: 1.3 };
  const mk = (n) => new THREE.InstancedBufferAttribute(new Float32Array(CAP * n), n).setUsage(THREE.DynamicDrawUsage);
  const A = { aA: mk(3), aD: mk(3), aColor: mk(3), aP: mk(2) };
  const geo = window.SW2.nodes.quadGeometry(CAP, A), mat = window.SW2.nodes.plumeMaterial();
  const mesh = new THREE.Mesh(geo, mat); mesh.frustumCulled = false; mesh.renderOrder = 4; scene.add(mesh); geo.instanceCount = 0;
  const names = {}, v = new THREE.Vector3(), f = new THREE.Vector3();
  function update() {
    if (!fleet) return;
    let n = 0; const c = camera.position, R2 = (G.role === 'commander' ? 40000 : 22000) ** 2;
    for (const list of [allies, enemies]) for (const s of list) {
      const base = SIZE[s.kind]; if (!base || s.dead || s.hidden) continue;
      const dx = s.x - c.x, dy = s.y - c.y, dz = s.z - c.z; if (dx * dx + dy * dy + dz * dz > (base < 2 ? 1.7e6 : R2)) continue;
      const K = fleet.kinds[s.kind]; if (!K) continue;
      const en = names[s.kind] || (names[s.kind] = Object.keys(K.anchors).filter((k) => k.indexOf('HP_ENGINE') === 0));
      if (s.q) f.set(0, 0, 1).applyQuaternion(s.q); else { const cp = Math.cos(s.p); f.set(Math.sin(s.h) * cp, Math.sin(s.p), Math.cos(s.h) * cp); }
      const sc = s.scale || 1, w = base * sc, thr = s.thr != null ? 0.35 + 0.9 * s.thr : 0.55 + 0.45 * Math.min(1, Math.hypot(s.vx || 0, s.vy || 0, s.vz || 0) / ((s.d && s.d.spd) || 60)), col = COL[s.kind];
      for (let e = 0; e < en.length && n < CAP; e++) {
        fleet.anchorWorld(s, en[e], v);
        const L = Math.min(260, w * 6) * thr * (0.92 + 0.08 * Math.sin(G.t * 23 + s.x * 0.01 + e * 2.1));
        A.aA.array.set([v.x, v.y, v.z], n * 3); A.aD.array.set([-f.x * L, -f.y * L, -f.z * L], n * 3); A.aColor.array.set(col, n * 3); A.aP.array.set([Math.min(22, w * 0.45), (s.x + e * 7) % 10], n * 2); n++;
      }
    }
    geo.instanceCount = n; mat.uniforms.uTime.value = G.t; for (const k in A) { A[k].clearUpdateRanges(); A[k].addUpdateRange(0, Math.max(1, n) * A[k].itemSize); A[k].needsUpdate = true; }
  }
  return { update };
})();
/* 導引光束：網格以模型單位建立（原點＝HP_GUIDE_1，+Z 朝艦首），每幀套上空間站的位置與朝向（數值同 Godot 版 guide_beams.gd） */
const GUIDES = (() => {
  const LANES = [[-1.1, 0], [-0.45, 0], [0.45, 0], [1.1, 0], [-0.75, -0.75], [0.75, -0.75]], LEN = 18, WID = 0.13;
  const pos = [], uv_ = [], idx = [];
  for (const [x, y] of LANES) for (const [sx, sy] of [[WID, 0], [0, WID]]) {
    const b = pos.length / 3;
    pos.push(x - sx, y - sy, 0, x + sx, y + sy, 0, x + sx, y + sy, LEN, x - sx, y - sy, LEN); uv_.push(0, 0, 1, 0, 1, 1, 0, 1); idx.push(b, b + 1, b + 2, b, b + 2, b + 3);
  }
  const geo = new THREE.BufferGeometry(); geo.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); geo.setAttribute('uv', new THREE.Float32BufferAttribute(uv_, 2)); geo.setIndex(idx);
  const mat = window.SW2.nodes.guideMaterial(), pool = [], mx = new THREE.Matrix4(), cx = new THREE.Vector3(), cy_ = new THREE.Vector3(), cz = new THREE.Vector3(), at = new THREE.Vector3();
  function update() {
    if (!fleet) return; const K = fleet.kinds.hss; if (!K || !K.anchors.HP_GUIDE_1) return;
    let n = 0;
    for (const s of allies) {
      if (s.kind !== 'hss' || s.dead || (s.hidden && !LAUNCH.on)) continue;
      let m = pool[n]; if (!m) { m = pool[n] = new THREE.Mesh(geo, mat); m.frustumCulled = false; m.renderOrder = 4; scene.add(m); }
      const c = Math.cos(s.h), sn = Math.sin(s.h), cp = Math.cos(s.p), sp = Math.sin(s.p), roll = s.roll || 0, cr = Math.cos(roll), sr = Math.sin(roll);
      cx.set(c, 0, -sn); cy_.set(-sn * sp, cp, -c * sp); cz.set(sn * cp, sp, c * cp);
      if (roll) { at.copy(cx); cx.multiplyScalar(cr).addScaledVector(cy_, sr); cy_.multiplyScalar(cr).addScaledVector(at, -sr); }
      const unit = K.length * (s.scale || 1) / 77;   // 模型單位 → 世界（原模型長 77）
      fleet.anchorWorld(s, 'HP_GUIDE_1', at); mx.makeBasis(cx, cy_, cz); m.quaternion.setFromRotationMatrix(mx); m.position.copy(at); m.scale.setScalar(unit); m.visible = true; n++;
    }
    for (let i = n; i < pool.length; i++) pool[i].visible = false;
    mat.uniforms.uTime.value = G.t;
  }
  return { update };
})();
function updatePlumes() { PLUMES.update(); GUIDES.update(); }
