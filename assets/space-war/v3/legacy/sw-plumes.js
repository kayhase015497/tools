/* sw-plumes.js — v3 build 10：大艦引擎噴焰（單一實例化網格） */
'use strict';
const PLUMES = (() => {
  const CAP = 1800, COL = { frig: [1.3, 0.8, 0.3], cruis: [0.3, 0.9, 1.7], hss: [1.6, 1.1, 0.35], xzd: [0.55, 1.1, 1.6], ipc: [1.7, 0.6, 0.18], whale: [0.9, 0.3, 1.7], awacs: [1.6, 0.5, 0.18] };
  const SIZE = { frig: 3.4, cruis: 5.5, hss: 15, xzd: 16, ipc: 5.5, whale: 8, awacs: 5.5 };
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
      const dx = s.x - c.x, dy = s.y - c.y, dz = s.z - c.z; if (dx * dx + dy * dy + dz * dz > R2) continue;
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
    geo.instanceCount = n; mat.uniforms.uTime.value = G.t; for (const k in A) A[k].needsUpdate = true;
  }
  return { update };
})();
function updatePlumes() { PLUMES.update(); }
