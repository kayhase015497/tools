/* sw-traffic.js — v3 build 45：空間站周邊（交通艇、維修無人機、艦身燈火），讓黑塔空間站看起來真的有兩公里長
 * 全部用空間站的本地座標，跟著它移動、轉向；鏡頭離開 9 km 就不處理。純裝飾，不改空間站模型。 */
'use strict';
const TRAFFIC = (() => {
  const NT = 13, ND = 7, NL = 230, S = { ready: false, t: 0 }, M_ = new THREE.Matrix4(), q = new THREE.Quaternion(), p = new THREE.Vector3(), d = new THREE.Vector3(), up = new THREE.Vector3(0, 1, 0), one = new THREE.Vector3(1, 1, 1), root = new THREE.Group(); root.visible = false; scene.add(root);
  let tugs = [], drones = null, lamps = null, weld = [], blink = 0;
  // 航線：繞站的橢圓、沿艦首航道進出
  const R = (() => { let s = 91; return (a, b) => { s = (s * 16807) % 2147483647; return a + (b - a) * (s / 2147483647); }; })(), routes = []; for (let i = 0; i < NT; i++) routes.push(i < 9 ? { rx: R(330, 760), rz: R(700, 1500), y: R(-260, 330), ph: R(0, TAU), w: R(.012, .026) * (i % 2 ? 1 : -1), tilt: R(-.3, .3) } : { lane: true, x: (i % 2 ? 1 : -1) * R(95, 170), y: R(-60, 90), ph: R(0, 1), w: R(.010, .016) });
  const at = (r, t, o) => { if (r.lane) { const u = (r.ph + t * r.w) % 1; return o.set(r.x * (1 + u * .5), r.y, 900 + u * 2600); } const a = r.ph + t * r.w; return o.set(Math.cos(a) * r.rx, r.y + Math.sin(a) * r.rz * r.tilt * .4, Math.sin(a) * r.rz); };
  function build() {
    const h = LAUNCH.home(); if (!h || !S.tug) return; S.ready = true;
    S.tug.traverse((n) => { if (n.isMesh) { const im = new THREE.InstancedMesh(n.geometry, SW2.cabinMat.tugMat(n.material.name), NT); im.frustumCulled = false; root.add(im); tugs.push(im); } });
    // 艦身燈與維修點：直接取模型表面的頂點
    const K = fleet.kinds.hss, sc = h.scale || 1, pts = []; for (const me of K.meshes) { const g = me.geometry.attributes, n = g.position.count; for (let i = 0; i < 340 / K.meshes.length; i++) { const k = (R(0, n - 1)) | 0; pts.push([g.position.getX(k) * sc, g.position.getY(k) * sc, g.position.getZ(k) * sc, g.normal.getX(k), g.normal.getY(k), g.normal.getZ(k)]); } }
    const pos = new Float32Array(NL * 3), size = new Float32Array(NL), col = new Float32Array(NL * 3), T3 = [[1.3, .95, .55], [.5, .9, 1.4], [1.5, .12, .08], [1.1, 1.05, 1]]; for (let i = 0; i < NL; i++) { const a = pts[i % pts.length], c = T3[i % 9 === 0 ? 2 : i % 3 === 0 ? 1 : i % 2 ? 0 : 3]; pos.set([a[0] + a[3] * 3, a[1] + a[4] * 3, a[2] + a[5] * 3], i * 3); size[i] = R(3, 8); const k = R(.35, 1); col.set([c[0] * k, c[1] * k, c[2] * k], i * 3); }
    const g = SW2.nodes.quadGeometry(NL, { aPos: new THREE.InstancedBufferAttribute(pos, 3), aSize: new THREE.InstancedBufferAttribute(size, 1), aColor: new THREE.InstancedBufferAttribute(col, 3) }); lamps = new THREE.Mesh(g, SW2.nodes.glowPointMaterial()); lamps.frustumCulled = false; lamps.renderOrder = 4; root.add(lamps);
    for (let i = 0; i < ND; i++) weld.push(pts[(i * 37 + 5) % pts.length].concat([R(0, 9)]));
  }
  function update(dt) {
    const h = LAUNCH.home(); if (!h || !fleet || h.hidden) { root.visible = false; return; } const c = camera.position, D = Math.hypot(h.x - c.x, h.y - c.y, h.z - c.z); if (D > 9000 || TIER === 0) { root.visible = false; return; } if (!S.ready) build(); if (!S.ready) return;
    root.visible = true; S.t += dt; railFrame(h); root.position.set(h.x, h.y, h.z); root.quaternion.copy(LAUNCH.Q); root.updateMatrixWorld(); lamps.material.uniforms.scale.value = H * renderer.getPixelRatio() * GOV.scale / (2 * Math.tan(THREE.MathUtils.degToRad(camera.fov) / 2)); lamps.visible = D < 6000;
    blink -= dt; const bl = blink < 0; if (bl) blink = 1.1;
    for (let i = 0; i < NT; i++) { const r = routes[i]; at(r, S.t, p); at(r, S.t + .6, d).sub(p).normalize(); q.setFromRotationMatrix(M_.lookAt(d, p.clone().set(0, 0, 0), up)); M_.compose(p, q, one); for (const im of tugs) im.setMatrixAt(i, M_); if (D < 5000) { d.multiplyScalar(-15).add(p).applyMatrix4(root.matrixWorld); if (Math.random() < dt * 24) fx.emit(d.x, d.y, d.z, 0, 0, 0, .35, .75, 1.1, 7, .09, 0, 0); if (bl) { V.copy(p); V.y += 5; V.applyMatrix4(root.matrixWorld); fx.emit(V.x, V.y, V.z, 0, 0, 0, i % 2 ? 1.6 : .2, i % 2 ? .15 : 1.5, .2, 9, .22, 0, 0); } } }
    for (const im of tugs) im.instanceMatrix.needsUpdate = true;
    if (D < 3500) for (const w of weld) { w[6] -= dt; if (w[6] < 0) { if (w[6] < -1.4) w[6] = rnd(1.5, 7); if (Math.random() < dt * 26) { V.set(w[0] + w[3] * 2, w[1] + w[4] * 2, w[2] + w[5] * 2).applyMatrix4(root.matrixWorld); d.set(w[3], w[4], w[5]).applyQuaternion(root.quaternion); fx.emit(V.x, V.y, V.z, 0, 0, 0, .7, .9, 1.4, rnd(5, 12), .06, 0, 1); for (let k = 0; k < 4; k++) fx.emit(V.x, V.y, V.z, (d.x + rnd(-.7, .7)) * 16, (d.y + rnd(-.7, .7)) * 16, (d.z + rnd(-.7, .7)) * 16, 1.4, .9, .4, rnd(.5, 1.1), rnd(.5, 1.2), .8); } } }
  }
  return { update, load: () => CABIN.load('tug_v3.glb', null, { mat: (m) => m }).then((r) => { S.tug = r.scene; }) };
})();
