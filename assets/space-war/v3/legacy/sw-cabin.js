/* sw-cabin.js — v3 build 33：近身場景（座艙、雙手、機庫都畫在這裡）
 *
 * 座標＝機身座標（公尺；+X 左、+Y 上、+Z 前），獨立的相機與深度範圍（5 公分～600 公尺），疊在主場景上，
 * 因此不受公里級世界座標的精度影響。透明處看得到真正的戰場。
 * CABIN.load(檔名) 會保留 GLB 的階層與節點名稱（sw-assets 的載入器會攤平），所以零件可以個別轉動、滑動。 */
'use strict';
const CABIN = { eye: new THREE.Vector3(), nodes: {}, rest: {}, ready: false, parts: [] };
cockCam.near = 0.05; cockCam.far = 600; cockCam.updateProjectionMatrix();
const CABIN_BASE = '../assets/space-war/models/';
CABIN.load = function (file, parent, o) {
  o = o || {};
  return new Promise((res, rej) => new THREE.GLTFLoader().load(CABIN_BASE + file + '?b=' + SW2.BUILD, (g) => {
    const nodes = {}; g.scene.traverse((n) => {
      if (n.name) nodes[n.name] = n;
      if (n.isMesh) { n.frustumCulled = !!o.cull; n.material = cabinMaterial(n.material, o.panel || 0); }
    });
    if (parent) parent.add(g.scene); res({ scene: g.scene, nodes, animations: g.animations });
  }, undefined, rej));
};
const CABIN_MATS = new Map();
function cabinMaterial(m, panelK) {
  if (CABIN_MATS.has(m)) return CABIN_MATS.get(m);
  if (m.color) m.color.convertSRGBToLinear(); if (m.emissive) m.emissive.convertSRGBToLinear();
  const em = m.emissive && m.emissive.r + m.emissive.g + m.emissive.b > 0.01, nm = window.SW2.nodes.toNode(renderer, m);
  if (panelK && !em) window.SW2.nodes.panelize(nm, panelK);
  if (window.SW2.envTex) { nm.envMap = window.SW2.envTex; nm.envMapIntensity = 0.5; }
  CABIN_MATS.set(m, nm); return nm;
}
/* 太陽照進座艙：把世界的陽光方向換到機身座標，機身轉向時光影會掃過儀表板 */
const _sl = new THREE.Vector3(), _iq = new THREE.Quaternion();
function cabinLight(q) {
  _iq.copy(q).invert(); _sl.copy(SUN_DIR).applyQuaternion(_iq); cockKey.position.copy(_sl).multiplyScalar(8);
  // 座艙頂與地板會擋光：陽光從機腹方向來時漸暗
  cockKey.intensity = 2.1 * Math.PI * clamp(0.55 + _sl.y * 1.1 + Math.max(0, _sl.z) * 0.35, 0, 1);
}
