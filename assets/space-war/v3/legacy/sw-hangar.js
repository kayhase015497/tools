/* sw-hangar.js — v3 build 34：黑塔空間站的發射甲板（畫在近身場景）
 *
 * 軌道座標（公尺）：原點＝艦首出口中心，+Z 朝艦外，+Y 上；軌道從 z=-300 到 0。
 * 整備區在軌道下方（y≈-30，z≈-325），升降台把戰機送上軌道起點。 */
'use strict';
const RAIL = { len: 300, z0: -318, bayY: -29, y: 6 };   // y：軌道線高於 HP_GUIDE_1 的高度（讓戰機在導引光束上方）
const HANGAR = { root: new THREE.Group(), lift: null, doorL: null, doorR: null, lamps: [], ready: false, door: 0 };
HANGAR.root.visible = false; cockScene.add(HANGAR.root);
const hangarLight = [0, 1].map(() => { const l = new THREE.PointLight(0xbfe8ff, 0, 60); cockScene.add(l); return l; });
const hangarFill = new THREE.HemisphereLight(0xbcd2ff, 0x3a3226, 0); cockScene.add(hangarFill);
function buildHangarBox() {   // 白模：B12 由 Blender 模型取代
  const M = (c, r) => new THREE.MeshStandardMaterial({ color: c, roughness: r || 0.6, metalness: 0.3 }), wall = M(0x8b919c), dark = M(0x23262e), gold = M(0x9a7434, 0.4);
  const box = (p, m, x, y, z, w, h, d) => { const b = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), m); b.position.set(x, y, z); b.frustumCulled = false; p.add(b); return b; };
  const R = HANGAR.root, L = RAIL.len;
  box(R, dark, 0, -5, -L / 2, 34, 1, L); box(R, wall, 0, 15, -L / 2, 34, 1, L); box(R, wall, -17, 5, -L / 2, 1, 20, L); box(R, wall, 17, 5, -L / 2, 1, 20, L);
  for (let z = -L; z < 0; z += 20) { box(R, gold, -16, 5, z, 1.6, 20, 1.6); box(R, gold, 16, 5, z, 1.6, 20, 1.6); box(R, gold, 0, 14, z, 34, 1.6, 1.6); }
  box(R, dark, 0, 5, RAIL.z0 - 14, 34, 22, 1); for (const s of [-1, 1]) { box(R, wall, s * 17, 5, -L - 16, 1, 20, 32); box(R, dark, s * 13.5, -5, -L - 16, 7, 1, 32); }
  box(R, wall, 0, 15, -L - 16, 34, 1, 32);
  box(R, dark, 0, -36, -325, 70, 1, 60); box(R, wall, -35, -20, -325, 1, 34, 60); box(R, wall, 35, -20, -325, 1, 34, 60); box(R, wall, 0, -20, -355, 70, 34, 1); box(R, wall, 0, -20, -295, 70, 34, 1);
  for (const s of [-1, 1]) box(R, wall, s * 22.5, -6, -325, 25, 1, 60);
  HANGAR.lift = box(R, gold, 0, -35, RAIL.z0, 18, 0.8, 22);
  HANGAR.doorL = box(R, dark, 8.5, 5, -286, 17, 19, 2); HANGAR.doorR = box(R, dark, -8.5, 5, -286, 17, 19, 2);
  const strip = (col, g, list) => { const geos = list.map(([x, y, z, w, h, d]) => new THREE.BoxGeometry(w, h, d).translate(x, y, z)); const P = [], I = []; for (const q of geos) { const b = P.length / 3; P.push(...q.attributes.position.array); for (const i of q.index.array) I.push(i + b); }
    const geo = new THREE.BufferGeometry(); geo.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); geo.setIndex(I); const m = new THREE.Mesh(geo, SW2.nodes.railLightMaterial(col, g)); m.frustumCulled = false; R.add(m); HANGAR.lamps.push(m.material.uniforms); };
  const A = [], B = []; for (let z = -L + 5; z < 0; z += 10) { A.push([-7, -4.4, z, 0.5, 0.2, 7], [7, -4.4, z, 0.5, 0.2, 7]); B.push([-16.2, 7, z, 0.3, 0.6, 7], [16.2, 7, z, 0.3, 0.6, 7], [0, 14.3, z, 6, 0.3, 1]); }
  strip([0.2, 0.85, 1], 4, A); strip([1, 0.86, 0.6], 2.2, B); HANGAR.ready = true;
}
function hangarSet(lit, wave, door, liftY) {
  for (const u of HANGAR.lamps) { u.uLit.value = lit; u.uWave.value = wave; }
  if (HANGAR.doorL) { HANGAR.doorL.position.x = 8.5 + door * 17; HANGAR.doorR.position.x = -8.5 - door * 17; } if (HANGAR.lift) HANGAR.lift.position.y = liftY - 6;
}
