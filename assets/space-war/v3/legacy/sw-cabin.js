/* sw-cabin.js — v3 build 33：近身場景（座艙、雙手、機庫都畫在這裡）
 *
 * 座標＝機身座標（公尺；+X 左、+Y 上、+Z 前），獨立的相機與深度範圍（5 公分～600 公尺），疊在主場景上，
 * 因此不受公里級世界座標的精度影響。透明處看得到真正的戰場。
 * CABIN.load(檔名) 會保留 GLB 的階層與節點名稱（sw-assets 的載入器會攤平），所以零件可以個別轉動、滑動。 */
'use strict';
const CABIN = { eye: new THREE.Vector3(), nodes: {}, rest: {}, ready: false, parts: [] };
cockCam.near = 0.05; cockCam.far = 600; cockCam.updateProjectionMatrix();
const CABIN_BASE = '../assets/space-war/models/pack/';
CABIN.load = function (file, parent, o) {
  o = o || {};
  return new Promise((res, rej) => new THREE.GLTFLoader().load(CABIN_BASE + file + '?b=' + SW2.BUILD, (g) => {
    const nodes = {}; g.scene.traverse((n) => {
      if (n.name) nodes[n.name] = n;
      if (n.isMesh) { n.frustumCulled = !!o.cull; n.material = o.mat ? o.mat(n.material) : cabinMaterial(n.material, o); if (o.shadow) { const t = /_(c_decal|c_glass|c_screen|c_neon|c_warn|c_scr_.)$/.test(n.material.name || ''); n.castShadow = !t && n.material.isMeshStandardNodeMaterial; n.receiveShadow = true; } }
    });
    if (parent) parent.add(g.scene); res({ scene: g.scene, nodes, animations: g.animations });
  }, undefined, rej));
};
/* 材質依名稱對應（v3/engine/cabin-mat.js）；不認得的名稱維持模型自帶的 */
function cabinMaterial(m, o) { return /^[cgh]_/.test(m.name || '') ? SW2.cabinMat.cabinMat(m.name, o) : prepMaterial(m, 0); }
CABIN.init = function () {
  return CABIN.load('cockpit_v3.glb', cockRoot, { shadow: true }).then((r) => {
    CABIN.nodes = r.nodes; for (const k in r.nodes) CABIN.rest[k] = r.nodes[k].position.clone(); CABIN.ready = true; mfdInit();
    renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFShadowMap; const c = cockKey.shadow.camera; c.left = c.bottom = -1.35; c.right = c.top = 1.35; c.near = 0.5; c.far = 12; cockKey.shadow.mapSize.set(2048, 2048); cockKey.shadow.bias = -0.0006; cockKey.shadow.normalBias = 0.006; cockKey.castShadow = TIER > 0 && Q.get('sh') !== '0'; cockScene.add(cockKey.target); cockKey.target.position.set(0, -0.3, 0.35);
  });
};
/* v3 build 64：影子替身。座艙有四十多個零件，每個都要在陰影圖裡再畫一次；同一組會一起動的零件合併成一塊只投影、看不見的幾何體，陰影不變、繪製次數剩個位數 */
const _pxMat = new THREE.MeshBasicMaterial({ colorWrite: false, depthWrite: false });
function shadowProxy(group, stop) {   // stop：會自己動的子節點（另外成組）
  const L_ = []; const walk = (o) => { for (const c of o.children) { if (stop.includes(c)) continue; if (c.isMesh && c.castShadow && !c.isSkinnedMesh) L_.push(c); walk(c); } }; if (group.isMesh && group.castShadow) L_.push(group); walk(group); if (L_.length < 2) return;
  group.updateWorldMatrix(true, true); const inv = new THREE.Matrix4().copy(group.matrixWorld).invert(), m4 = new THREE.Matrix4(), v = new THREE.Vector3(); let nv = 0, ni = 0; for (const m of L_) { const g = m.geometry; nv += g.attributes.position.count; ni += g.index ? g.index.count : g.attributes.position.count; }
  const P = new Float32Array(nv * 3), I = new Uint32Array(ni); let a = 0, b = 0; for (const m of L_) { const p = m.geometry.attributes.position, ix = m.geometry.index; m4.multiplyMatrices(inv, m.matrixWorld); for (let i = 0; i < p.count; i++) { v.fromBufferAttribute(p, i).applyMatrix4(m4); P.set([v.x, v.y, v.z], (a + i) * 3); } const n = ix ? ix.count : p.count; for (let i = 0; i < n; i++) I[b + i] = a + (ix ? ix.getX(i) : i); a += p.count; b += n; m.castShadow = false; }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(P, 3)); g.setIndex(new THREE.BufferAttribute(I, 1)); const px = new THREE.Mesh(g, _pxMat); px.name = 'shadow_proxy'; px.castShadow = true; px.frustumCulled = false; px.renderOrder = -10; group.add(px);
}
function armShadow() {   // build 69：手臂九個零件共用一副骨架，影子併成一塊
  const L_ = []; HANDS.root.traverse((m) => { if (m.isSkinnedMesh && m.castShadow) L_.push(m); }); if (L_.length < 2) return; const N = ['position', 'skinIndex', 'skinWeight'], g = new THREE.BufferGeometry(); let nv = 0, ni = 0;
  for (const m of L_) { const a = m.geometry.attributes; if (N.some((n) => !a[n] || a[n].isInterleavedBufferAttribute) || m.skeleton !== L_[0].skeleton) return; nv += a.position.count; ni += (m.geometry.index || a.position).count; }
  for (const n of N) { const a0 = L_[0].geometry.attributes[n], A = new (n === 'skinIndex' ? Uint16Array : Float32Array)(nv * a0.itemSize); let o = 0; for (const m of L_) { const a = m.geometry.attributes[n]; for (let i = 0; i < a.count; i++) for (let c = 0; c < a0.itemSize; c++) A[o++] = a.getComponent(i, c); } g.setAttribute(n, new THREE.BufferAttribute(A, a0.itemSize)); }
  const I = new Uint32Array(ni); let v = 0, w = 0; for (const m of L_) { const ix = m.geometry.index, c = (ix || m.geometry.attributes.position).count; for (let i = 0; i < c; i++) I[w + i] = v + (ix ? ix.getX(i) : i); w += c; v += m.geometry.attributes.position.count; m.castShadow = false; } g.setIndex(new THREE.BufferAttribute(I, 1));
  const p = new THREE.SkinnedMesh(g, new THREE.MeshBasicMaterial({ colorWrite: false, depthWrite: false })), r = L_[0]; p.bind(r.skeleton, r.bindMatrix); p.bindMode = r.bindMode; p.bindMatrixInverse.copy(r.bindMatrixInverse); p.name = 'shadow_proxy'; p.castShadow = true; p.frustumCulled = false; p.renderOrder = -10; r.parent.add(p);
}
function cabinShadows() {
  const N = CABIN.nodes, mv = ['Stick', 'Trigger', 'Throttle', 'Pedal_L', 'Pedal_R'].map((k) => N[k]).filter(Boolean); if (N.Root) shadowProxy(N.Root, mv); for (const m of mv) shadowProxy(m, mv); if (HANDS.body) shadowProxy(HANDS.body, []); armShadow();
}
/* 太陽照進座艙：把世界的陽光方向換到機身座標，機身轉向時光影會掃過儀表板 */
const _sl = new THREE.Vector3(), _iq = new THREE.Quaternion();
function cabinLight(q) {
  if (DYING.on && DYING.free) { cockKey.position.set(3, 4, -2).add(cockKey.target.position); cockKey.intensity = 1.8 * Math.PI; return; }
  _iq.copy(q).invert(); _sl.copy(SUN_DIR).applyQuaternion(_iq); cockKey.position.copy(_sl).multiplyScalar(6).add(cockKey.target.position);
  // 座艙頂與地板會擋光：陽光從機腹方向來時漸暗
  cockKey.intensity = 2.1 * Math.PI * clamp(0.55 + _sl.y * 1.1 + Math.max(0, _sl.z) * 0.35, 0, 1);
}

/* v3 build 92：座艙遮板。座艙是另外畫好再疊上去的，它後面的星空、船、煙火原本照畫不誤，等於畫了兩次。
 * 這裡把座艙本體（同一份網格）先在戰場裡畫成黑色，顯示卡就會自動跳過被擋住的像素。整組以鏡頭為中心放大 12 倍：透視下輪廓完全一樣，只是移到近平面之後 */
const COCKMASK = { g: null, on: true, s: 12 };
function cockMaskBuild() {
  let root = null; cockScene.traverse((o) => { if (!root && o.name === 'Root' && o.children.some((c) => /^Root_c_paint/.test(c.name))) root = o; }); if (!root) return; const P = [[], []], v = new THREE.Vector3(), M = new THREE.Matrix4(), inv = root.matrixWorld.clone().invert();
  for (const m of root.children) { if (!m.isMesh || !/^Root_/.test(m.name) || m.material.transparent) continue; const g = m.geometry, a = g.attributes.position, I = g.index, n = I ? I.count : a.count, O = P[m.material.side === THREE.DoubleSide ? 1 : 0]; M.multiplyMatrices(inv, m.matrixWorld); for (let i = 0; i < n; i++) { v.fromBufferAttribute(a, I ? I.getX(i) : i).applyMatrix4(M); O.push(v.x, v.y, v.z); } }
  const G_ = COCKMASK.g = new THREE.Group(); G_.name = 'cockmask'; G_.matrixAutoUpdate = false; COCKMASK.root = root; P.forEach((o, i) => { if (!o.length) return; const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(new Float32Array(o), 3)); const mt = new THREE.MeshBasicMaterial({ color: 0, fog: false, side: i ? THREE.DoubleSide : THREE.FrontSide }), me = new THREE.Mesh(g, mt); me.name = 'cockmask'; me.frustumCulled = false; me.renderOrder = -100; me.matrixAutoUpdate = false; G_.add(me); }); scene.add(G_);
}
const _cmS = new THREE.Matrix4();
function cockMaskUpdate(vis) {   // render() 之前呼叫：鏡頭已經定位
  const on = vis && COCKMASK.on && !LAUNCH.on && !WALK.on && !DYING.on; if (!on) { if (COCKMASK.g) COCKMASK.g.visible = false; return; }
  if (!COCKMASK.g) { cockScene.updateMatrixWorld(); cockMaskBuild(); if (!COCKMASK.g) { COCKMASK.on = false; return; } }
  const g = COCKMASK.g; g.visible = COCKMASK.root.visible; camera.updateMatrixWorld(); cockCam.updateMatrixWorld(); COCKMASK.root.updateWorldMatrix(true, false); const k = COCKMASK.s; g.matrix.copy(camera.matrixWorld).multiply(_cmS.makeScale(k, k, k)).multiply(cockCam.matrixWorldInverse).multiply(COCKMASK.root.matrixWorld); g.matrixWorldNeedsUpdate = true;
}
