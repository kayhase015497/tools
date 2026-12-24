/* sw-hangar.js — v3 build 38：黑塔空間站的發射甲板（畫在近身場景；模型 hangar_v3.glb，由 build_hangar.py 產生）
 *
 * 軌道座標（公尺）：原點＝艦首出口中心，+Z 朝艦外，+Y 上；軌道從 z=-300 到 0，甲板 y=-4.5。
 * 整備區在下層（地板 y=-33.5），升降台把戰機送上軌道起點。左舷是大觀景窗，看得到真正的戰場。 */
'use strict';
const RAIL = { len: 300, z0: -318, bayY: -29, y: 6, floor: -4.5, bayFloor: -33.5 };
const HANGAR = { root: new THREE.Group(), N: {}, ready: false, arms: [], carts: [], t: 0, bay: null, rail: null };
HANGAR.root.visible = false; cockScene.add(HANGAR.root);
const hangarLight = [0, 1].map(() => { const l = new THREE.PointLight(0xbfe8ff, 0, 60); cockScene.add(l); return l; });
const hangarFill = new THREE.HemisphereLight(0xbcd2ff, 0x3a3226, 0); cockScene.add(hangarFill);
const HU = () => SW2.cabinMat.HGU;
function hangarInit() {
  return CABIN.load('hangar_v3.glb', null, { mat: (m) => SW2.cabinMat.hangarMat(m.name) }).then((r) => {
    const R = HANGAR.root, N = r.nodes; HANGAR.N = N; HANGAR.rail = new THREE.Group(); HANGAR.bay = new THREE.Group(); R.add(HANGAR.rail, HANGAR.bay);
    // 發射道模組 ×14（-280..0）
    N.Mod.updateMatrixWorld(true); N.Mod.children.slice().forEach((me) => { const im = new THREE.InstancedMesh(me.geometry, me.material, 14); im.frustumCulled = false; for (let i = 0; i < 14; i++) im.setMatrixAt(i, new THREE.Matrix4().makeTranslation(0, 0, -280 + i * 20)); HANGAR.rail.add(im); });
    [N.Mouth, N.Start, N.Door_L, N.Door_R, N.Carriage].forEach((n) => HANGAR.rail.add(n)); [N.Bay, N.Table].forEach((n) => HANGAR.bay.add(n)); R.add(N.Lift); HANGAR.doorX = N.Door_L.position.x;
    hangarProps(N); HANGAR.ready = true;
  });
}
/* 停放的友軍戰機、機械臂、搬運車、光束霧 */
function hangarProps(N) {
  // 機械臂：吊在頂樑下，共 4 支
  for (const [x, z, ph] of [[-23, -325, 0], [23, -325, 2.1], [-12.5, -345, 4.0], [12.5, -345, 5.2]]) { const g = N.Arm0.clone(), a1 = N.Arm1.clone(), a2 = N.Arm2.clone(), a3 = N.Arm3.clone(); g.position.set(x, -9.6, z); a1.position.set(0, -1.0, 0); a2.position.set(0, 0, 4.4); a3.position.set(0, 0, 3.5); g.add(a1); a1.add(a2); a2.add(a3); HANGAR.bay.add(g); HANGAR.arms.push({ g, a1, a2, a3, ph, x, z }); }
  for (let i = 0; i < 3; i++) { const c = N.Cart.clone(); HANGAR.bay.add(c); HANGAR.carts.push({ c, ph: i / 3 }); }
  const mat = SW2.cabinMat.shaftMat(), cone = (x, y, z, r0, r1, h) => { const g = new THREE.CylinderGeometry(r0, r1, h, 18, 1, true); g.translate(0, -h / 2, 0); const uv_ = g.attributes.uv; for (let i = 0; i < uv_.count; i++) uv_.setY(i, 1 - uv_.getY(i)); const m = new THREE.Mesh(g, mat); m.position.set(x, y, z); m.renderOrder = 12; m.frustumCulled = false; return m; };
  for (const x of [-19, 19]) for (const z of [-350, -334, -318, -302]) HANGAR.bay.add(cone(x, -9.7, z, 1.2, 5.5, 22)); for (const z of [-332, -304]) HANGAR.rail.add(cone(0, 14.2, z, 3.4, 8, 18));
}
/* 停機位：等艦隊材質準備好才建立（共用艦隊的模型與材質） */
function hangarParked() {
  if (HANGAR.parked || !assets) return; HANGAR.parked = []; const slots = [[-23, -338, 0.0, 'fgt'], [-23, -312, 0.0, 'ifgt'], [23, -338, 0, 'ifgt'], [23, -312, 0, 'fgt']];
  for (const kind of ['fgt', 'ifgt']) { const K = fleet.kinds[kind], list = slots.filter((s) => s[3] === kind); for (const src of K.meshes) HANGAR.bay.add(shipClone(src, list.map((s) => new THREE.Matrix4().makeTranslation(s[0], RAIL.bayFloor + 4.35, s[1])))); }
}
/* 用艦隊的零件做近身場景的實體（InstancedMesh，損傷屬性歸零） */
const SHIP_MATS = new Map();
function shipCloneMat(s) {   // 機庫近看用：保留貼圖，但不要戰場上的彩色輪廓光與受損效果
  if (SHIP_MATS.has(s)) return SHIP_MATS.get(s); const m = new THREE.MeshStandardNodeMaterial(); for (const k of ['map', 'normalMap', 'roughnessMap', 'metalnessMap', 'emissiveMap', 'aoMap', 'side', 'transparent', 'opacity', 'depthWrite', 'vertexColors']) if (s[k] != null) m[k] = s[k];
  if (s.color) m.color.copy(s.color); if (s.emissive) m.emissive.copy(s.emissive); m.emissiveIntensity = Math.min(1.2, s.emissiveIntensity || 1); m.roughness = s.roughness == null ? .5 : s.roughness; m.metalness = Math.min(.6, s.metalness || 0); if (SW2.envTex) { m.envMap = SW2.envTex; m.envMapIntensity = .35; } if (s.name === 'v3_glass') { m.color.set(0x0a1420); m.roughness = .1; m.transparent = false; } SHIP_MATS.set(s, m); return m;
}
function shipClone(src, mats) { const g = src.geometry; const im = new THREE.InstancedMesh(g, shipCloneMat(src.material), mats.length); mats.forEach((m, i) => im.setMatrixAt(i, m)); im.frustumCulled = false; return im; }
function hangarSet(lit, wave, door, liftY) {
  const U = HU(), N = HANGAR.N; U.uLit.value = lit; U.uWave.value = wave; N.Door_L.position.x = HANGAR.doorX + door * 9.6; N.Door_R.position.x = -HANGAR.doorX - door * 9.6; N.Lift.position.y = RAIL.bayFloor + (liftY - RAIL.bayY);
}
function hangarAnimate(dt) {
  HANGAR.t += dt; const t = HANGAR.t;
  for (const a of HANGAR.arms) { const s = t * 0.32 + a.ph, k = (n, f) => Math.sin(s * f + n) + 0.35 * Math.sin(s * f * 2.7 + n * 3); a.g.rotation.y = 0.9 * k(0, .7); a.a1.rotation.x = 0.95 + 0.28 * k(1, 1); a.a2.rotation.x = 0.55 + 0.42 * k(2, 1.13); a.a3.rotation.x = 0.3 * k(3, 1.4); a.a3.rotation.z = 0.8 * k(4, .8); }
  for (const c of HANGAR.carts) { const P_ = [[-12.8, -357], [-12.8, -293], [12.8, -293], [12.8, -357]], per = (t * 0.018 + c.ph) % 1 * 4, i = per | 0, f = smooth(clamp((per - i) * 1.12, 0, 1)), a = P_[i], b = P_[(i + 1) % 4]; c.c.position.set(lerp(a[0], b[0], f), RAIL.bayFloor, lerp(a[1], b[1], f)); const h = Math.atan2(b[0] - a[0], b[1] - a[1]); let dh = h - c.c.rotation.y; dh = Math.atan2(Math.sin(dh), Math.cos(dh)); c.c.rotation.y += dh * Math.min(1, dt * 3); }
}
