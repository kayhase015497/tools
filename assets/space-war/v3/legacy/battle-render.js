/* battle-render.js（v3 build 9：天空、艦艇輪廓光、衝擊波扭曲、光軌） — 場景、相機（飛行員／指揮官／過場）、後處理、鐵墓與末日視覺
 * 依賴：battle-core.js 的全域；three.js r128、SWEnv、SWFx、SWFleet、FPVPost。
 */
'use strict';
const cv = $('#b-canvas'), hudCv = $('#b-hud'), hx = hudCv.getContext('2d');
const coarse = matchMedia('(pointer: coarse)').matches;
let QUALITY = window.SW2.QUALITY;          // 由 boot.js 決定（與 v1 相同的規則）
const renderer = window.SW2.renderer;      // WebGPURenderer（不支援時自動退回 WebGL2），已在 boot.js 初始化完成
renderer.setPixelRatio(Math.min(devicePixelRatio || 1, QUALITY === 'high' ? 1.5 : 1.25));
renderer.setClearColor(0x000000, 0);      // 駕駛艙疊層以 alpha 0 當背景
const scene = new THREE.Scene(); scene.background = new THREE.Color(0x03050c);
const camera = new THREE.PerspectiveCamera(FOV, 1, 1, 60000);
const sky = SWEnv.makeSky(30000, { linear: true }); scene.add(sky);
SWEnv.makeEnvironment(renderer, scene);
const lights = SWEnv.addLights(scene, { hemi: 0.22, key: 2.0, rim: 0.7 });
lights.key.color.set(0xffe6c8); lights.rim.color.set(0x5a8cff);   // v2：主光 3.0 → 1.5，艦艇不再被照到發白   // 低環境光＋強主光：明暗反差大
let W = 1, H = 1, post = null, hurtK = 0, fovCur = FOV, speedFx = 0;

// 駕駛艙疊加層：獨立的場景＋相機（近平面極近），畫在主場景之後
const cockScene = new THREE.Scene(), cockCam = new THREE.PerspectiveCamera(FOV, 1, 0.05, 20);
cockCam.rotation.y = Math.PI;
const cockRoot = new THREE.Group(); cockScene.add(cockRoot);
cockScene.add(new THREE.HemisphereLight(0xaeb6c8, 0x1c1820, 0.75));
const cockKey = new THREE.DirectionalLight(0xd8e8ff, 2.2); cockKey.position.set(0.4, 1, -0.6); cockScene.add(cockKey);
// v3 build 9：儀表的青色底光＋爆炸閃光照進座艙
const cockFill = new THREE.PointLight(0x35c8ff, 0.45, 4); cockFill.position.set(0, -0.35, 0.75); cockScene.add(cockFill);
const cockFlash = new THREE.DirectionalLight(0xffaa66, 0); cockScene.add(cockFlash);
const _fl = new THREE.Vector3();
function updateCockFlash() {
  let best = 0, src = null;
  for (const p of BL) { const d = p.l.position.distanceTo(camera.position), w = p.k * p.size / (1 + (d / 350) ** 2); if (w > best) { best = w; src = p; } }
  cockFlash.intensity = Math.min(5, best * 2.2); if (!src) return;
  cockFlash.color.copy(src.l.color); cockFlash.position.copy(_fl.copy(src.l.position).sub(camera.position).normalize().applyQuaternion(_cq.copy(player.q).invert()));
}
const _cq = new THREE.Quaternion();

/* ── 恆星、鐵墓背光、星空、太空塵 ── */
function glowTex() {   // 高斯式平滑衰減：線性管線下，邊緣必須平順歸零
  const c = document.createElement('canvas'); c.width = c.height = 256; const g = c.getContext('2d'), gr = g.createRadialGradient(128, 128, 0, 128, 128, 128);
  const e0 = Math.exp(-6.5);
  for (let i = 0; i <= 16; i++) { const r = i / 16, a = Math.max(0, (Math.exp(-6.5 * r * r) - e0) / (1 - e0)); gr.addColorStop(r, 'rgba(255,255,255,' + a.toFixed(4) + ')'); }
  g.fillStyle = gr; g.fillRect(0, 0, 256, 256); return new THREE.CanvasTexture(c);
}
const GT = glowTex();
function glowSprite(color, size, op, gain) { const c = new THREE.Color(color); if (gain) c.multiplyScalar(gain); const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: GT, color: c, transparent: true, opacity: op, blending: THREE.AdditiveBlending, depthWrite: false, fog: false })); s.scale.set(size, size, 1); return s; }
const sun = glowSprite(0xfff1d6, 5200, 0.95, 2.6); sun.position.set(26000 * 0.55, 26000 * 0.7, 26000 * 0.4).normalize().multiplyScalar(26000); scene.add(sun);
const sunCore = glowSprite(0xffffff, 1500, 1, 9); sunCore.position.copy(sun.position); scene.add(sunCore);
lights.key.position.copy(sun.position).normalize().multiplyScalar(500);
const SUN_DIR = sun.position.clone().normalize();
const tombGlow = glowSprite(0xff2040, 9500, 0.42, 1.5); tombGlow.position.copy(TOMB_POS).add(new THREE.Vector3(0, 300, 0)); scene.add(tombGlow);
const tombGlow2 = glowSprite(0xff5a30, 4200, 0.38, 2.0); tombGlow2.position.copy(TOMB_POS); scene.add(tombGlow2);
// 紅光從鐵墓體內向外照：艦隊被染成血紅，而鐵墓自己的表面背向光源，反而是陰暗的剪影
const tombLight = new THREE.PointLight(0xff2a45, 168000, 26000); tombLight.decay = 1.4;   // 注意：boot.js 包裝的 PointLight 建構子會忽略 decay 參數（舊版等於無衰減，整支艦隊都被染成桃紅）→ 建構後再設。1500 單位處與舊版等亮，艦隊環（約 7000）約 1/8
tombLight.position.copy(TOMB_POS); scene.add(tombLight);

const DUST = 900;
const dp = new Float32Array(DUST * 3); for (let i = 0; i < dp.length; i++) dp[i] = Math.random();
const dustGeo = window.SW2.nodes.quadGeometry(DUST, { aPos: new THREE.InstancedBufferAttribute(dp, 3) });
const dustMat = window.SW2.nodes.dustMaterial();
const dust = new THREE.Mesh(dustGeo, dustMat); dust.frustumCulled = false; scene.add(dust);

const STARS = 7000, stP = new Float32Array(STARS * 3), stC = new Float32Array(STARS * 3), stS = new Float32Array(STARS);
const STAR_TINT = [[1, 0.82, 0.66], [0.78, 0.86, 1], [1, 1, 1], [1, 0.66, 0.5], [0.7, 0.8, 1]];
for (let i = 0; i < STARS; i++) {
  const u = Math.random() * 2 - 1, a = Math.random() * TAU, r = Math.sqrt(1 - u * u), b = Math.pow(Math.random(), 7) * 6 + 0.18, c = pick(STAR_TINT);
  stP[i * 3] = Math.cos(a) * r * 24000; stP[i * 3 + 1] = u * 24000; stP[i * 3 + 2] = Math.sin(a) * r * 24000;
  stC[i * 3] = c[0] * b; stC[i * 3 + 1] = c[1] * b; stC[i * 3 + 2] = c[2] * b; stS[i] = 1 + Math.min(4, b) * 0.9;
}
const starGeo = window.SW2.nodes.quadGeometry(STARS, { aPos: new THREE.InstancedBufferAttribute(stP, 3), aCol: new THREE.InstancedBufferAttribute(stC, 3), aSize: new THREE.InstancedBufferAttribute(stS, 1) });
const starMat = window.SW2.nodes.starMaterial();   // 深度測試開啟＋深度壓到遠平面：星星只會畫在「沒有任何東西」的地方，不會透過艦體顯示
const stars = new THREE.Mesh(starGeo, starMat); stars.frustumCulled = false; stars.renderOrder = -9; scene.add(stars);

/* ── 爆炸閃光燈（固定 3 盞）、材質處理 ── */
const BL = []; for (let i = 0; i < 3; i++) { const l = new THREE.PointLight(0xffaa66, 0, 1500, 1.4); scene.add(l); BL.push({ l, k: 0, size: 1 }); }
let bli = 0;
function boomLight(x, y, z, size, col) { if (size >= 1.3) addShock(x, y, z, size); const p = BL[bli++ % 3]; p.l.position.set(x, y, z); p.l.color.setRGB(col[0], col[1], col[2]); p.k = 1; p.size = size; p.l.distance = 300 + size * 240; }
const SHOCKS = [];
function addShock(x, y, z, size) { if (SHOCKS.length >= 4) SHOCKS.shift(); SHOCKS.push({ x, y, z, size: Math.min(size, 14), t: 0 }); }
const _sv = new THREE.Vector3();
function updateShocks(dt) {
  if (!post || !post.shocks) return; post.uAsp.value = camera.aspect;
  for (let i = SHOCKS.length - 1; i >= 0; i--) { SHOCKS[i].t += dt; if (SHOCKS[i].t > 0.55 + SHOCKS[i].size * 0.05) SHOCKS.splice(i, 1); }
  for (let i = 0; i < 4; i++) {
    const o = post.shocks[i].value, s = SHOCKS[i]; o.set(0, 0, 0, 0); if (!s) continue;
    _sv.set(s.x, s.y, s.z); const dist = _sv.distanceTo(camera.position); _sv.project(camera); if (_sv.z > 1 || Math.abs(_sv.x) > 1.4 || Math.abs(_sv.y) > 1.4) continue;
    const life = 0.55 + s.size * 0.05, k = s.t / life, world = s.size * 55 * (0.2 + 1.8 * (1 - (1 - k) * (1 - k)));
    const scr = world / Math.max(dist, 60) / (2 * Math.tan(THREE.MathUtils.degToRad(camera.fov) / 2));
    o.set(_sv.x * 0.5 + 0.5, 0.5 - _sv.y * 0.5, Math.min(scr, 0.9), Math.min(0.03, scr * 0.16) * (1 - k));
  }
}
function updateBoomLights(dt) { for (const p of BL) { p.k *= Math.exp(-dt * 4.2); p.l.intensity = p.k * (4 + p.size * 7); } }

const LINEARIZED = new Map();
const NEAR_K = { moon: .5, xzd: .6 }, NEAR_M = { frigate: 9, cruiser: 22, hss: 30, xzd: 34, ipc: 22, ipcsid: 22, moon: 206, whale: 14, king: 14, butterfly: 1.5 };   // 同 godot/scripts/vgeo.gd
function prepMaterial(m, panelK) {   // sRGB 顯示色 → 線性；轉成節點材質；硬表面加程序化面板接縫
  if (LINEARIZED.has(m)) return LINEARIZED.get(m);
  if (m.name === 'v3_glass') { const g = window.SW2.nodes.glassMaterial(); g.name = m.name; LINEARIZED.set(m, g); return g; }
  if (AX.is(m)) { const nm = window.SW2.nodes.toNode(renderer, AX.apply(m)); if (panelK && panelK < 3) window.SW2.nodes.rimize(nm); if (/^king_shell/.test(m.name)) window.SW2.nodes.kingLit(nm); LINEARIZED.set(m, nm); return nm; }   // v3 build 82：聯軍重建模型（共用貼圖＋頂點色）
  if (m.color) { m.color.convertSRGBToLinear(); if (!(m.emissive && (m.emissive.r + m.emissive.g + m.emissive.b) > 0.01)) m.color.multiplyScalar(0.78); }   // v2：非發光面（裝甲）反照率 ×0.78
  const emissive = m.emissive && (m.emissive.r + m.emissive.g + m.emissive.b) > 0.01;
  if (m.emissive) m.emissive.convertSRGBToLinear();
  const nm = window.SW2.nodes.toNode(renderer, m);
  if (panelK && !emissive) window.SW2.nodes.panelize(nm, panelK);
  if (panelK && panelK < 3) window.SW2.nodes.rimize(nm);
  LINEARIZED.set(m, nm); return nm;
}
function prepAsset(a, panelK, kind) { a.parts.forEach((p) => { p.material = prepMaterial(p.material, panelK); if (kind && window.SW2.TIER_NAME !== 'low' && p.material.isMeshStandardNodeMaterial && p.material.name !== 'v3_glass' && (kind === 'king' || !AX.is(p.material))) window.SW2.nodes.nearize(p.material, kind === 'whale' || kind === 'butterfly' || kind === 'king' ? 1 : kind === 'hss' ? 2 : 0, NEAR_K[kind] || 1, NEAR_M[kind] || 1); }); }

let fx = null, fleet = null, assets = null, tombMeshes = null, tombArms = null;

/* ── 指揮官地面格線與鐵墓禁區圈 ── */
const gridMesh = new THREE.GridHelper(36000, 72, 0x2a4a8a, 0x15264a); gridMesh.material.transparent = true; gridMesh.material.opacity = 0.45; gridMesh.material.depthWrite = false; gridMesh.position.set(TOMB_POS.x, TOMB_POS.y, TOMB_POS.z); gridMesh.visible = false; scene.add(gridMesh);
const auraLine = (function () { const pts = []; for (let i = 0; i <= 128; i++) { const a = i / 128 * TAU; pts.push(new THREE.Vector3(Math.cos(a) * TOMB_AURA, 0, Math.sin(a) * TOMB_AURA)); }
  const l = new THREE.Line(new THREE.BufferGeometry().setFromPoints(pts), new THREE.LineBasicMaterial({ color: 0xff3b5c, transparent: true, opacity: 0.7, depthWrite: false })); l.position.set(TOMB_POS.x, TOMB_POS.y, TOMB_POS.z); l.visible = false; scene.add(l); return l; })();

/* ── 翁法羅斯的莫比烏斯環：一圈高亮的扭轉光帶，環心在鐵墓大腿中段，半徑約等於鐵墓的手臂展幅 ── */
const MOBIUS_A = 6200, MOBIUS_CY = TOMB_POS.y - 55 * TOMB_SCALE;   // ∞ 的半寬；環心高度在鐵墓大腿中段
const MOBIUS_OFF = 1800;   // 紐帶中心往聯軍（HSS／玩家）方向挪出的距離：鐵墓不是插在環心，而是站在紐帶之後、離聯軍較遠
const mobius = (function () {
  const grp = new THREE.Group(), U = 480, V = 2;
  // 中心線是一條橫躺的 ∞（伯努利雙紐線），所在平面的法線朝向 HSS（+Z），所以從聯軍陣線看過去就是完整的 ∞；
  // 光帶沿中心線扭轉 3 個半圈（奇數 → 仍是真正的莫比烏斯帶），扭到側面時光帶收成一條細線，扭轉一目了然
  const mkGeo = (w) => {
    const pos = [], uv = [], idx = [], A = MOBIUS_A, C = (t) => { const d = 1 + Math.sin(t) ** 2; return [A * Math.cos(t) / d, A * Math.sin(t) * Math.cos(t) / d]; };
    for (let i = 0; i <= U; i++) {
      const t = i / U * TAU, p = C(t), q = C(t + 1e-3), tx = q[0] - p[0], ty = q[1] - p[1], l = Math.hypot(tx, ty) || 1, nx = -ty / l, ny = tx / l, th = 1.5 * t, cs = Math.cos(th), sn = Math.sin(th);
      for (let j = 0; j <= V; j++) { const v = j / V * 2 - 1, h = v * w / 2; pos.push(p[0] + nx * cs * h, p[1] + ny * cs * h, sn * h); uv.push(i / U, v); }
    }
    for (let i = 0; i < U; i++) for (let j = 0; j < V; j++) { const a = i * (V + 1) + j, b = a + V + 1; idx.push(a, b, a + 1, b, b + 1, a + 1); }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2)); g.setIndex(idx); return g;
  };
  const mat = (halo) => window.SW2.nodes.mobiusMaterial(halo);
  const strip = new THREE.Mesh(mkGeo(1300), mat(false)), halo = new THREE.Mesh(mkGeo(2900), mat(true));
  strip.frustumCulled = halo.frustumCulled = false; strip.renderOrder = 3; halo.renderOrder = 2; grp.add(halo, strip);
  grp.position.set(TOMB_POS.x, MOBIUS_CY, TOMB_POS.z + MOBIUS_OFF); grp.rotation.set(0, 0, 0); scene.add(grp); grp.userData.mats = [strip.material, halo.material]; return grp;
})();
// 紐帶中心（∞ 的交叉點）：超亮的藍白光核
const ringCore = glowSprite(0x8fc8ff, 6200, 0.85, 3.2), ringCore2 = glowSprite(0xffffff, 1500, 1, 10);
ringCore.position.copy(mobius.position); ringCore2.position.copy(mobius.position); scene.add(ringCore, ringCore2);

/* v3 build 11：會戰模式沒有鐵墓——鐵墓、紅光、莫比烏斯環整組關掉（光源只歸零強度，避免重新編譯材質） */
G.tomb = true;
function setTomb(on) {
  G.tomb = on;
  [tombMeshes, tombGlow, tombGlow2, mobius, ringCore, ringCore2].forEach((o) => { if (o) o.visible = on; });
  tombLight.intensity = on ? 168000 : 0; lights.hemi.intensity = on ? 0.22 : 0.45;
  const bt = document.getElementById('b-c-tomb'); if (bt) bt.style.display = on ? '' : 'none';
}

/* ── 能量護盾泡泡：被擊中的艦艇罩上一層六角格能量球，命中點擴散漣漪，護盾破裂時整顆閃白 ── */
const SHIELD_K = 12, shieldGeo = new THREE.IcosahedronGeometry(1, 4);
const shieldViz = [];
for (let i = 0; i < SHIELD_K; i++) {
  const m = window.SW2.nodes.shieldMaterial();
  const me = new THREE.Mesh(shieldGeo, m); me.frustumCulled = false; me.visible = false; me.matrixAutoUpdate = false; me.renderOrder = 3; scene.add(me); shieldViz.push(me);
}
const _sc0 = new THREE.Vector3(), _sc1 = new THREE.Vector3(), _sc2 = new THREE.Vector3();
function insideShield(s) {
  const K = fleet && fleet.kinds[s.kind], sz = K ? K.size : null, sc = s.scale || 1, rx = Math.max(sz ? sz.x * sc * 0.62 : 0, s.rad * 0.95), ry = Math.max(sz ? sz.y * sc * 0.8 : 0, s.rad * 0.85), rz = Math.max(sz ? sz.z * sc * 0.58 : 0, s.rad * 1.05);
  const cy = Math.cos(s.h), sn = Math.sin(s.h), cp = Math.cos(s.p), sp = Math.sin(s.p), dx = camera.position.x - s.x, dy = camera.position.y - s.y, dz = camera.position.z - s.z;
  const lx = (dx * cy - dz * sn) / rx, ly = (dx * -sn * sp + dy * cp + dz * -cy * sp) / ry, lz = (dx * sn * cp + dy * sp + dz * cy * cp) / rz;
  return lx * lx + ly * ly + lz * lz < 1.02;
}
function shieldColor(s) { return s.side === 'e' ? [0.62, 0.28, 1.0] : s.kind === 'ipc' ? [1.0, 0.28, 0.25] : [0.3, 0.65, 1.0]; }
function updateShieldViz() {
  if (G.lite) { for (let i = 0; i < SHIELD_K; i++) shieldViz[i].visible = false; return; }
  const cand = []; const f = (list) => { for (let i = 0; i < list.length; i++) { const s = list[i]; if (!s.dead && s.shMax && !s.hidden && G.t - s.shT < 1.35) cand.push(s); } }; f(allies); f(enemies);
  cand.sort((a, b) => b.shT - a.shT);
  for (let i = 0; i < SHIELD_K; i++) {
    const me = shieldViz[i], s = cand[i]; if (!s) { me.visible = false; continue; }
    if (insideShield(s)) { me.visible = false; continue; }   // 鏡頭在護盾球裡面時不畫，免得整個畫面都是六角格
    const K = fleet && fleet.kinds[s.kind], sz = K ? K.size : null, sc = s.scale || 1;
    const rx = Math.max(sz ? sz.x * sc * 0.62 : 0, s.rad * 0.95), ry = Math.max(sz ? sz.y * sc * 0.8 : 0, s.rad * 0.85), rz = Math.max(sz ? sz.z * sc * 0.58 : 0, s.rad * 1.05);
    const cy = Math.cos(s.h), sn = Math.sin(s.h), cp = Math.cos(s.p), sp = Math.sin(s.p);
    _sc0.set(cy, 0, -sn); _sc1.set(-sn * sp, cp, -cy * sp); _sc2.set(sn * cp, sp, cy * cp);
    me.matrix.makeBasis(_sc0.clone().multiplyScalar(rx), _sc1.clone().multiplyScalar(ry), _sc2.clone().multiplyScalar(rz)); me.matrix.setPosition(s.x, s.y, s.z); me.matrixWorldNeedsUpdate = true; me.visible = true;
    const u = me.material.uniforms, col = shieldColor(s); u.uCol.value.set(col[0], col[1], col[2]); u.uTime.value = G.t;
    const age = G.t - s.shT; u.uFade.value = (0.45 + 0.55 * (s.sh / s.shMax)) * Math.min(1, (1.35 - age) / 0.5) * 1.5;
    u.uBreak.value = Math.max(0, 1 - (G.t - s.shBreakT) / 0.7);
    [u.uH0, u.uH1, u.uH2].forEach((uh, k) => { const h = s.hits[s.hits.length - 1 - k]; if (!h) { uh.value.set(0, 0, 1, -1); return; }
      const wx = h.x, wy = h.y, wz = h.z, lx = (wx * _sc0.x + wy * _sc0.y + wz * _sc0.z) / rx, ly = (wx * _sc1.x + wy * _sc1.y + wz * _sc1.z) / ry, lz = (wx * _sc2.x + wy * _sc2.y + wz * _sc2.z) / rz, l = Math.hypot(lx, ly, lz) || 1;
      uh.value.set(lx / l, ly / l, lz / l, h.t); });
  }
}

/* ── 鐵墓的兩隻主臂（最上面那一對）：獨立零件，只在末日時動作 ── */
/* v3 build 72：手臂從手肘切成上臂與前臂（模型本來是一整根直的）。平常完全打直，和原模型一樣；末日時才屈肘 */
function clipArm(geo, ox, oy, sg, cut, upper) {   // 以 |x|＝cut 的平面切三角形；座標改成以關節為原點
  const src = geo.index ? geo.toNonIndexed() : geo, names = Object.keys(src.attributes), A = names.map((n) => src.attributes[n]), out = names.map(() => []), P = src.attributes.position, d = (i) => (P.getX(i) + ox) * sg - cut, ix = names.indexOf('position');
  const vert = (i, k, t) => A.forEach((a, n) => { for (let c = 0; c < a.itemSize; c++) { let v = a.getComponent(i, c); if (t != null) v += (a.getComponent(k, c) - v) * t; if (n === ix) v += c === 0 ? ox - (upper ? 0 : sg * cut) : c === 1 ? oy : 0; out[n].push(v); } });
  for (let t = 0; t < P.count; t += 3) { const poly = []; for (let e = 0; e < 3; e++) { const a = t + e, q = t + (e + 1) % 3, da = d(a), dq = d(q), ia = upper ? da <= 0 : da >= 0, iq = upper ? dq <= 0 : dq >= 0; if (ia) poly.push([a]); if (ia !== iq) poly.push([a, q, da / (da - dq)]); } for (let e = 1; e + 1 < poly.length; e++) for (const v of [poly[0], poly[e], poly[e + 1]]) vert(...v); }
  const g = new THREE.BufferGeometry(); names.forEach((n, k) => g.setAttribute(n, new THREE.Float32BufferAttribute(out[k], A[k].itemSize))); return out[0].length ? g : null;
}
const TARM_U = 41, TARM_F = 34;   // 上臂、前臂（到手腕）的長度，單位同模型
/* 手拆成手掌、四指兩節、拇指（模型本來就是分開的小塊），握劍時才捲起來。座標以肘為原點、手指朝 sg·X */
function buildHand(geo, mat, sg, sc) {
  const P = geo.attributes.position, names = Object.keys(geo.attributes), bin = { palm: [], th: [] }, fing = []; let tz = 0, ty = 0;
  for (let t = 0; t < P.count; t += 3) {
    const X = [0, 1, 2].map((e) => P.getX(t + e) * sg / sc), Y = [0, 1, 2].map((e) => P.getY(t + e) / sc), Z = [0, 1, 2].map((e) => P.getZ(t + e) / sc), mn = Math.min(...X), mx = Math.max(...X), ay = Math.min(...Y.map(Math.abs));
    const k = mn < 35 || (mx < 42 && Math.max(...Z.map(Math.abs)) > .55 && ay < 4.35 && mx - mn < .1) ? 'palm' : mn < 40.5 || ay > 7 ? 'th' : (mx < 50.6 ? 'a' : 'b') + clamp(Math.round(((Y[0] + Y[1] + Y[2]) / 3 + 3.7) / 2.45), 0, 3);
    (bin[k] = bin[k] || []).push(t); if (mn > 57) tz += Z[0]; if (k === 'th') ty += Y[0];
  }
  const cz = Math.sign(tz) || 1, flip = ty < 0, side = 1, piv = { palm: [34, 0], th: [37.7, side * 4.4] }, H = { root: new THREE.Group(), sg, cz, side, fing };
  for (let f = 0; f < 4; f++) { const y = f * 2.45 - 3.7; piv['a' + f] = [41.3, y]; piv['b' + f] = [50.2, y]; }
  for (const k in bin) {
    const g = new THREE.BufferGeometry(), [ox, oy] = piv[k]; for (const n of names) { const a = geo.attributes[n], o = []; const fl = flip && k === 'th';   // 原模型的左手裝成了右手（拇指朝下）：拇指上下鏡像，三角形順序跟著反轉
      for (const t of bin[k]) for (const e of fl ? [0, 2, 1] : [0, 1, 2]) for (let c = 0; c < a.itemSize; c++) o.push(a.getComponent(t + e, c) * (fl && c === 1 && n !== 'uv' ? -1 : 1) - (n !== 'position' ? 0 : c === 0 ? ox * sg * sc : c === 1 ? oy * sc : 0)); g.setAttribute(n, new THREE.Float32BufferAttribute(o, a.itemSize)); }
    const m = new THREE.Mesh(g, mat); m.frustumCulled = false; H[k] = m;
  }
  const at = (m, a, q) => m.position.set((a[0] - q[0]) * sg * sc, (a[1] - q[1]) * sc, 0); at(H.th, piv.th, piv.palm); H.root.add(H.palm, H.th); H.root.position.x = sg * 34 * sc;
  for (let f = 0; f < 4; f++) { const A = H['a' + f], B = H['b' + f]; at(A, piv['a' + f], piv.palm); at(B, piv['b' + f], piv['a' + f]); A.add(B); H.root.add(A); fing[side > 0 ? 3 - f : f] = [A, B]; }   // 由食指（拇指側）排到小指
  H.grip = new THREE.Object3D(); H.grip.position.set(sg * 2.4 * sc, 0, cz * 3 * sc); H.root.add(H.grip);   // 握拳後掌中空隙的中心＝劍柄
  H.thq = new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(sg * .9, side * .43, 0).normalize(), new THREE.Vector3(-sg * .15, -side * .15, cz).normalize());
  /* 靜止時的手：手指放鬆微彎的固定姿勢，合成一個網格 */
  curlHand(H, 0); H.root.updateMatrixWorld(true); const inv = H.root.matrixWorld.clone().invert(), parts = []; H.root.traverse((m) => { if (m.isMesh) parts.push(m.geometry.clone().applyMatrix4(inv.clone().multiply(m.matrixWorld))); });
  const rg = new THREE.BufferGeometry(); for (const n of names) { const L = parts.map((g) => g.attributes[n].array), o = new Float32Array(L.reduce((a, v) => a + v.length, 0)); let q = 0; for (const v of L) { o.set(v, q); q += v.length; } rg.setAttribute(n, new THREE.BufferAttribute(o, geo.attributes[n].itemSize)); }
  H.rest = new THREE.Mesh(rg, mat); H.rest.frustumCulled = false; H.rest.position.copy(H.root.position); H.root.visible = false;
  H.rq = new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0, 0, 1), -7 * sg * Math.PI / 180).multiply(new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(1, 0, 0), 42 * cz * Math.PI / 180)); H.rest.quaternion.copy(H.rq); return H;   // 靜止時手腕略內轉、下垂，正面才看得到手指的弧度
}
/* 放鬆的手指角度（度，食指→小指）：第一節、第二節。握拳為 125、100 */
const REST_A = [14, 17, 20, 23], REST_B = [24, 27, 30, 33];
/* 副手（下面那一對）只需要放鬆的固定姿勢：直接彎頂點。關節點量自模型（+X 側；−X 側左右對稱），依序為指根、指節、指尖 */
const HAND2 = [[[54.49, 26.67, 14.21], [59.21, 25.22, 16.58], [63.07, 25.75, 18.52]], [[54.98, 28.78, 14.21], [59.75, 27.55, 16.58], [63.66, 28.25, 18.52]], [[55.48, 30.90, 14.21], [60.30, 29.88, 16.58], [64.25, 30.75, 18.52]], [[55.98, 33.02, 14.21], [60.85, 32.21, 16.58], [64.83, 33.25, 18.52]]];
function relaxHands2(geo) {
  const P = geo.attributes.position, N = geo.attributes.normal, pa = new Float32Array(P.count * 3), na = new Float32Array(P.count * 3), v = new THREE.Vector3(), n = new THREE.Vector3(), c = new THREE.Vector3(), q = new THREE.Quaternion(), J = [];
  for (const sg of [1, -1]) for (let f = 0; f < 4; f++) {
    const [B, K, E] = HAND2[f].map((a) => new THREE.Vector3(a[0] * sg, a[1], a[2])), i = 3 - f, D = E.clone().sub(B).normalize(), ax = D.clone().cross(new THREE.Vector3(-.44 * sg, .1, .88)).normalize(), rot = (d) => new THREE.Quaternion().setFromAxisAngle(ax, d * Math.PI / 180);   // 往身前內側彎
    const K2 = K.clone().sub(B).applyQuaternion(rot(REST_A[i])).add(B), E2 = E.clone().sub(K).applyQuaternion(rot(REST_A[i] + REST_B[i])).add(K2); J.push([K, .5, K2, rot(REST_A[i] + REST_B[i] / 2)], [E, .3, E2, rot(REST_A[i] + REST_B[i])]);
  }
  { const a = new THREE.Vector3(52.38, 29.83, 12.87), e = new THREE.Vector3(55.57, 27.48, 14.81), a2 = new THREE.Vector3(52.69, 31.12, 12.87), e2 = new THREE.Vector3(57.35, 35.04, 14.81), qt = new THREE.Quaternion().setFromUnitVectors(e.clone().sub(a).normalize(), e2.clone().sub(a2).normalize()); J.push([a, .65, a2, qt], [e, .3, e2, qt]); }   // 左副手的拇指原本朝下（裝成右手）：移到和右手對稱的位置
  for (let i = 0; i < P.count; i++) { v.fromBufferAttribute(P, i); n.fromBufferAttribute(N, i); for (const [o, rad, to, qr] of J) if (c.subVectors(v, o).length() < rad) { v.copy(c.applyQuaternion(qr)).add(to); n.applyQuaternion(qr); break; } v.toArray(pa, i * 3); n.toArray(na, i * 3); }
  geo.setAttribute('position', new THREE.BufferAttribute(pa, 3)); geo.setAttribute('normal', new THREE.BufferAttribute(na, 3)); geo.computeBoundingSphere(); geo.computeBoundingBox();
}
function curlHand(H, k) { const d = -H.sg * H.cz * Math.PI / 180; H.fing.forEach(([A, B], i) => { A.rotation.y = d * lerp(REST_A[i], 125, k); B.rotation.y = d * lerp(REST_B[i], 100, k); }); H.th.quaternion.identity().slerp(H.thq, lerp(.15, 1, k)); }
function buildTombArms(parts) {
  const root = new THREE.Group(), out = { pitch: root, arm: {}, fore: {}, joint: {}, grip: {}, hand: {}, S: {} };
  for (const k of ['L', 'R']) {
    const ms = parts[k]; if (!ms.length) return null;
    const sg = k === 'L' ? 1 : -1, bb = new THREE.Box3(); ms.forEach((m) => { m.geometry.computeBoundingBox(); bb.union(m.geometry.boundingBox); });
    const px = sg > 0 ? bb.min.x : bb.max.x, th = ms.find((m) => /thorn/.test(m.material.name || '')) || ms[0], py = (th.geometry.boundingBox.min.y + th.geometry.boundingBox.max.y) / 2, sc = Math.abs(px) / 16.09;   // 肩關節＝最靠近身體的一端；高度取荊棘環中心
    const up = new THREE.Group(), fo = new THREE.Group(); up.position.set(px, py, 0); fo.position.set(px + sg * TARM_U * sc, py, 0);
    ms.forEach((m) => { for (const u of [true, false]) { const g = clipArm(m.geometry, -px, -py, sg, TARM_U * sc, u); if (g && !u && /hand/.test(m.material.name || '')) { const H = buildHand(g, m.material, sg, sc); fo.add(H.root, H.rest); out.hand[k] = H; out.grip[k] = H.grip; } else if (g) { const q = new THREE.Mesh(g, m.material); q.frustumCulled = false; (u ? up : fo).add(q); } } });
    const jm = ms.find((m) => /armor/.test(m.material.name || '')) || ms[0], j = new THREE.Mesh(new THREE.IcosahedronGeometry(4.1 * sc, 1), jm.material); j.visible = false; j.frustumCulled = false; fo.add(j);   // 肘關節（打直時不顯示）
    if (!out.hand[k]) return null; root.add(up, fo); Object.assign(out, { sc }); out.arm[k] = up; out.fore[k] = fo; out.joint[k] = j; out.S[k] = new THREE.Vector3(px, py, 0);
  }
  return out;
}
/* 末日動作（使用者指定：屈肘抓著劍往下捅，手肘 80～90 度）。p＝DOOM→IMPACT 的進度 0～1，與 godot/scripts/battle.gd 的 _doom_pose 相同
 *   0.04～0.28 舉起合握 → 0.12～0.36 劍身長出 → 停住蓄力 → 0.70～0.86 再抬高 → 0.86～1 猛力下捅，落地＝IMPACT
 * raise 舉起；pitch 雙手繞肩的角度（度；0＝正上方，135＝腰前）；tilt 劍身前傾；stab 下捅進度；grow 劍身長度 */
function doomPose(p) {
  const e = (a, b) => smooth(clamp((p - a) / (b - a), 0, 1)), stab = Math.pow(clamp((p - .86) / .14, 0, 1), 2.4), wind = e(.70, .86);
  return { raise: e(.04, .28), pitch: lerp(lerp(26, 15, wind), 135, stab), tilt: lerp(lerp(9, 15, wind), 4.7, stab), stab, wind, grow: e(.12, .36) };
}
const _ah = new THREE.Vector3(), _an = new THREE.Vector3(), _ap = new THREE.Vector3(), _ae = new THREE.Vector3(), _ax = new THREE.Vector3(), _aw = new THREE.Vector3(), _ay = new THREE.Vector3(), _aX = new THREE.Vector3(), _aZ = new THREE.Vector3(), _am = new THREE.Matrix4(), _aq = new THREE.Quaternion(), _aq2 = new THREE.Quaternion(), TARM_REACH = 50.4;   // 肩到劍柄的距離（手肘約 85 度）
/* 以 X＝sg·dir、Y 盡量靠近 up 的姿態 */
function armBasis(q, dir, up, sg) { _aX.copy(dir).multiplyScalar(sg); _ay.copy(up).addScaledVector(_aX, -up.dot(_aX)).normalize(); _aZ.crossVectors(_aX, _ay); return q.setFromRotationMatrix(_am.makeBasis(_aX, _ay, _aZ)); }
function poseTombArms(raise, pitchDeg, stab, tiltDeg) {
  const A = tombArms; if (!A) return; const a = THREE.MathUtils.degToRad(pitchDeg), tl = THREE.MathUtils.degToRad(tiltDeg), sc = A.sc, t = raise, wr = smooth(clamp((t - .35) / .65, 0, 1)), Lu = TARM_U * sc, Lf = TARM_F * sc;
  for (const k of ['L', 'R']) {
    const sg = k === 'L' ? 1 : -1, S = A.S[k], U = A.arm[k], F = A.fore[k], H = A.hand[k]; A.joint[k].visible = t > .02; H.root.visible = t > 0; H.rest.visible = t <= 0; curlHand(H, smooth(clamp((t - .6) / .4, 0, 1)));
    if (t <= 0) { U.quaternion.identity(); F.quaternion.identity(); H.root.quaternion.copy(H.rq); F.position.set(S.x + sg * Lu, S.y, 0); continue; }
    const r = Math.sqrt((TARM_REACH * sc) ** 2 - S.x * S.x), off = sg * 4.7 * sc, up = _aw.set(0, Math.cos(tl), -Math.sin(tl));   // 劍身方向；雙手沿劍柄一上一下
    const gx = 0, gy = S.y + Math.cos(a) * r + up.y * off, gz = Math.sin(a) * r + up.z * off; up.multiplyScalar(H.side);   // 拇指朝劍柄末端
    _ax.set(-sg, 0, .35).normalize();
    for (let it = 0; it < 3; it++) {   // 手腕的位置取決於前臂方向，疊代幾次就收斂
      armBasis(_aq, _an.copy(up).multiplyScalar(-_ax.dot(up)).add(_ax).normalize(), up, sg); _ah.copy(H.grip.position).applyQuaternion(_aq);
      const x1 = gx - _ah.x, y1 = gy - _ah.y, z1 = gz - _ah.z, x0 = S.x + sg * (Lu + Lf), u = 1 - t;
      _ah.set(u * u * x0 + 2 * u * t * sg * 56 * sc + t * t * x1, u * u * S.y + 2 * u * t * (S.y + 42 * sc) + t * t * y1, 2 * u * t * 24 * sc + t * t * z1);   // 由打直的姿勢沿弧線移到握劍位置（二次貝茲）
      _an.subVectors(_ah, S); const d = Math.min(_an.length(), (Lu + Lf) * .9999); _an.normalize(); _ap.set(sg, -.15 + .4 * stab, .30 - .65 * stab); _ap.addScaledVector(_an, -_ap.dot(_an)).normalize();   // 手肘朝兩側張開
      const c = clamp((Lu * Lu + d * d - Lf * Lf) / (2 * Lu * d), -1, 1); _ae.copy(S).addScaledVector(_an, Lu * c).addScaledVector(_ap, Lu * Math.sqrt(1 - c * c)); _ax.subVectors(_ah, _ae).normalize();
    }
    const X = _an.set(sg, 0, 0); U.quaternion.setFromUnitVectors(X, _ap.subVectors(_ae, S).normalize()); F.position.copy(_ae);
    F.quaternion.setFromUnitVectors(X, _ax).slerp(armBasis(_aq2, _ax, up, sg), wr);   // 前臂跟著手轉
    _aq2.copy(F.quaternion).invert().multiply(_aq); H.root.quaternion.copy(H.rq).slerp(_aq2, wr);
  }
}

/* ── 末日視覺：巨劍與衝擊波 ── */
const SWORD_LEN = 6000;   // 握柄到劍尖（公尺）
const doomObj = { sword: null, light: null, waveS: null, waveR: null };
function buildDoomVisuals() {
  const sw = new THREE.Group();
  const hot = new THREE.Color(5, 1.3, 1.8), core = new THREE.Color(9, 8, 8);
  const mk = (geo, col, op) => new THREE.Mesh(geo, new THREE.MeshBasicMaterial({ color: col, transparent: true, opacity: op, blending: THREE.AdditiveBlending, depthWrite: false }));
  /* 原點＝雙手握柄處，劍尖朝下（−Y）；劍身另成一組，長出來時只拉長劍身 */
  const LB = SWORD_LEN - 330, body = new THREE.Group(), cone = (r, col, op) => { const g = new THREE.ConeGeometry(r, LB, 4, 1); g.rotateX(Math.PI); g.rotateY(Math.PI / 4); g.translate(0, -LB / 2, 0); const m = mk(g, col, op); m.scale.z = .34; return m; };
  const blade = cone(235, hot, .26), bladeCore = cone(48, core, .42); body.add(blade, bladeCore); body.position.y = -330;
  const guard = mk(new THREE.BoxGeometry(1500, 110, 170), hot, .6); guard.position.y = -330;
  const grip = mk(new THREE.CylinderGeometry(78, 78, 1000, 10), hot, .55); grip.position.y = 130; const pom = mk(new THREE.SphereGeometry(130, 12, 8), hot, .6); pom.position.y = 680;
  const halo = glowSprite(0xff3a55, 4200, 0, 1.6); halo.position.y = -SWORD_LEN; sw.rotation.order = 'YXZ'; doomObj.body = body; doomObj.halo = halo; doomObj.mats = [[blade.material, .26], [bladeCore.material, .42]];
  sw.add(body, guard, grip, pom, halo); sw.visible = false; scene.add(sw);
  const L = new THREE.PointLight(0xff4060, 0, 16000, 1.1); scene.add(L);
  const waveMat = window.SW2.nodes.fresnelShellMaterial('wave');
  const ws = new THREE.Mesh(new THREE.SphereGeometry(1, 64, 40), waveMat); ws.visible = false; ws.frustumCulled = false; scene.add(ws);
  const wr = new THREE.Mesh(new THREE.RingGeometry(0.97, 1, 160), new THREE.MeshBasicMaterial({ color: new THREE.Color(6, 1.4, 2), transparent: true, opacity: 0.9, side: THREE.DoubleSide, blending: THREE.AdditiveBlending, depthWrite: false }));
  wr.rotation.x = -Math.PI / 2; wr.visible = false; wr.frustumCulled = false; scene.add(wr);
  doomObj.sword = sw; doomObj.light = L; doomObj.waveS = ws; doomObj.waveR = wr;
}
const SWORD_END = MOBIUS_CY, WAVE_Z = TOMB_POS.z + MOBIUS_OFF;   // 衝擊中心＝紐帶中心（巨劍刺穿 ∞ 交叉點的位置）
const _hv = new THREE.Vector3(), _hv2 = new THREE.Vector3();
/* ── 艦載飛彈的彈體（InstancedMesh）：圓柱彈身＋尖頭＋尾部噴口＋四片尾翼，朝彈頭方向；火焰與煙跡由 sw-sim 的粒子／光束負責 ── */
const MSL_CAP = 160, mslMesh = (() => {
  const P = [], Nn = [], I = []; const add = (g, tr) => { g = g.clone(); if (tr) tr(g); const ni = P.length / 3, pos = g.attributes.position, nor = g.attributes.normal, idx = g.index; for (let i = 0; i < pos.count; i++) { P.push(pos.getX(i), pos.getY(i), pos.getZ(i)); Nn.push(nor.getX(i), nor.getY(i), nor.getZ(i)); } for (let i = 0; i < idx.count; i++) I.push(idx.getX(i) + ni); };
  add(new THREE.CylinderGeometry(1.5, 1.5, 12, 10), (g) => g.rotateX(Math.PI / 2));                                   // 彈身（沿 +Z）
  add(new THREE.ConeGeometry(1.5, 6, 10), (g) => g.rotateX(Math.PI / 2).translate(0, 0, 9));                         // 尖頭
  add(new THREE.CylinderGeometry(1.1, 1.7, 2, 10), (g) => g.rotateX(Math.PI / 2).translate(0, 0, -7));                // 噴口
  for (let k = 0; k < 4; k++) add(new THREE.BoxGeometry(0.25, 3.4, 4.2), (g) => g.translate(0, 2.9, -3.4).rotateZ(k * Math.PI / 2));   // 尾翼
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(Nn, 3)); g.setIndex(I);
  const m = new THREE.InstancedMesh(g, new THREE.MeshStandardMaterial({ color: 0xc9ced8, metalness: 0.55, roughness: 0.42, emissive: 0x15181f }), MSL_CAP); m.frustumCulled = false; m.count = 0; scene.add(m); return m;
})();
const _mm = new THREE.Matrix4(), _mq = new THREE.Quaternion(), _mv = new THREE.Vector3(), _mu = new THREE.Vector3(0, 0, 1), _ms = new THREE.Vector3(1, 1, 1);
const _mp = new THREE.Vector3();
function updateMissileViz() {
  let n = 0;
  for (let i = 0; i < shots.length && n < MSL_CAP; i++) {
    const m = shots[i]; if (!m.vls) continue;
    if (m.stage === 0) _mv.set(m.ux, m.uy, m.uz); else _mv.set(m.fx, m.fy, m.fz);
    if (_mv.lengthSq() < 1e-6) continue;
    _mq.setFromUnitVectors(_mu, _mv.normalize()); _mp.set(m.x, m.y, m.z); _mm.compose(_mp, _mq, _ms); mslMesh.setMatrixAt(n++, _mm);
  }
  mslMesh.count = n; mslMesh.visible = n > 0; if (n) { const a = mslMesh.instanceMatrix; a.clearUpdateRanges(); a.addUpdateRange(0, n * 16); a.needsUpdate = true; }
}
function updateDoomVisuals(dt) {
  const D = doomObj; if (!D.sword) return;
  if (G.mode === 'script' && G.t >= T.DOOM) {
    const p = clamp((G.t - T.DOOM) / (T.IMPACT - T.DOOM), 0, 1), q = doomPose(p), th = q.stab;
    poseTombArms(q.raise, q.pitch, th, q.tilt); D.sword.visible = p > .11;   // 刺下後劍留在原位，一路演到結尾
    if (tombArms) { tombMeshes.updateMatrixWorld(true); tombArms.grip.L.getWorldPosition(_hv); tombArms.grip.R.getWorldPosition(_hv2); _hv.add(_hv2).multiplyScalar(.5); } else _hv.set(TOMB_POS.x, TOMB_POS.y + 5400 - 4400 * th, TOMB_POS.z + 1800 * th);
    D.sword.position.copy(_hv); D.sword.rotation.x = -THREE.MathUtils.degToRad(q.tilt); D.body.scale.y = Math.max(.02, q.grow);   // 劍柄始終握在雙手之間
    const hit = G.t >= T.IMPACT ? 1 : 0, ch = .75 + .25 * Math.sin(G.t * 9) * q.wind * (1 - th); D.mats.forEach(([m, o]) => { m.opacity = Math.min(1, o * (ch + q.wind * .35 + th * .5 + hit * .5)); }); D.halo.material.opacity = Math.max(q.wind * .22, th * .8);
    D.light.position.set(_hv.x, _hv.y - 2500, _hv.z + 900); D.light.intensity = 2 + q.raise * 2 + q.wind * 3 + th * 9;
    sky.material.uniforms.uDoom.value = Math.min(1, sky.material.uniforms.uDoom.value + dt * 0.12);
    tombGlow.material.opacity = .3 + .6 * th;
    if (G.t >= T.IMPACT) {
      const r = G.waveR; D.waveS.visible = D.waveR.visible = true; D.waveS.position.set(TOMB_POS.x, SWORD_END, WAVE_Z); D.waveR.position.copy(D.waveS.position);
      D.waveS.scale.setScalar(Math.max(1, r)); D.waveR.scale.setScalar(Math.max(1, r)); D.waveS.material.uniforms.uA.value = clamp(1 - (G.t - T.IMPACT) / 20, 0, 1) * 0.9 + 0.1;
    }
  }
}

/* ── 解析度與像素縮放 ── */
function resize() {
  W = innerWidth; H = innerHeight;
  renderer.setSize(W, H, false); camera.aspect = cockCam.aspect = W / H; camera.updateProjectionMatrix(); cockCam.updateProjectionMatrix();
  const pr = renderer.getPixelRatio(); hudCv.width = W * pr; hudCv.height = H * pr; hx.setTransform(pr, 0, 0, pr, 0, 0);
  const ps = (H * pr) / (2 * Math.tan(THREE.MathUtils.degToRad(FOV) / 2)); dustMat.uniforms.uScale.value = ps;
  if (fx) fx.setPixelScale(ps); if (fleet) fleet.setPixelScale(ps);
  if (post) post.setSize(W, H); starMat.uniforms.uPR.value = renderer.getPixelRatio() * GOV.scale;
}
addEventListener('resize', resize);
const proj = new THREE.Vector3();
function toScreen(x, y, z) { proj.set(x, y, z).project(camera); return { x: (proj.x * 0.5 + 0.5) * W, y: (-proj.y * 0.5 + 0.5) * H, z: proj.z, ok: proj.z < 1 && proj.z > -1 }; }
function pixelsPerRad() { return H / (2 * Math.tan(THREE.MathUtils.degToRad(camera.fov / 2))); }

/* ── 相機：飛行員（座艙／追尾）、指揮官（軌道）、過場（末日） ── */
const cam = { x: 0, y: 0, z: 0, mode: 'cockpit', shake: 0 };
const cc = { az: 0.45, pol: 1.0, dist: 24000, tx: 0, ty: TOMB_POS.y, tz: TOMB_POS.z };       // 指揮官相機（目前）：預設看整個環形陣
const ccT = { az: 0.45, pol: 1.0, dist: 24000, tx: 0, ty: TOMB_POS.y, tz: TOMB_POS.z };      // 指揮官相機（目標，輸入改這裡）
const _eye = new THREE.Vector3(); let chasePos = new THREE.Vector3(), chaseInit = false;
function placeCamera(dt) {
  let fovT = FOV;
  if (!G.started) { menuCam(dt); return; }
  if (G.doom === 0 && directorCamera(dt)) { fovT = PHOTO.on ? PHOTO.fov : DIR.fov; speedFx = 0; if (DIR.first || DIR.t < dt * 1.5) fovCur = fovT; }
  else if (G.doom > 0) {            // 過場：從艦隊後上方望向鐵墓；巨劍降下時鏡頭跟著下移，衝擊後拉開看衝擊波掃來
    const pd = clamp((G.t - T.DOOM) / (T.IMPACT - T.DOOM), 0, 1), pa = clamp((G.t - T.IMPACT) / (T.WHITE - T.IMPACT), 0, 1);
    const q = doomPose(pd), k = q.stab, o = smooth(clamp(pd / .3, 0, 1));   // 斜側面看舉劍、蓄力時緩緩推近；下捅時跟著往下，衝擊後拉開
    camera.position.set(lerp(lerp(3400, 4300, o) - q.wind * 400, 2600, k) - pa * 500, lerp(lerp(3400, 2500, o), 2600, k) + pa * 500, TOMB_POS.z + lerp(lerp(10800, 7400, o) - q.wind * 600, 10800, k) + pa * 600); camera.up.set(0, 1, 0);
    camera.lookAt(0, lerp(lerp(4600, 4500, o), 2700, k) + pa * 300, TOMB_POS.z + 800); fovT = 64;
  } else if (G.role === 'gunner' && gunnerCamera()) {
    fovT = GUN.fov; speedFx = 0;
  } else if (G.role === 'commander') {
    const k = 1 - Math.exp(-dt * 9);
    for (const key of ['az', 'pol', 'dist', 'tx', 'ty', 'tz']) cc[key] += (ccT[key] - cc[key]) * k;
    const sp = Math.sin(cc.pol), cp = Math.cos(cc.pol), D = cc.dist * (camera.aspect < 1.3 ? Math.min(1.8, 1.15 / camera.aspect) : 1);
    camera.position.set(cc.tx + D * sp * Math.sin(cc.az), cc.ty + D * cp, cc.tz + D * sp * Math.cos(cc.az)); camera.up.set(0, 1, 0); camera.lookAt(cc.tx, cc.ty, cc.tz); fovT = 50;
  } else {
    const P = player, s = P.ship; if (!s) return;
    const sp01 = clamp(P.vel.length() / 300, 0, 1); fovT = FOV + ((P.boost ? 9 : 0) + sp01 * 3) * POV.fovK;
    speedFx += ((P.boost ? 1 : sp01 * 0.22) - speedFx) * Math.min(1, dt * 3);
    if (cam.mode === 'cockpit' && !P.dead) {
      fleet.anchorWorld(s, 'HP_COCKPIT', V); camera.position.copy(V);
      _eye.copy(V); POV.rumble += ((P.boost ? 1 : sp01 * 0.15) - POV.rumble) * Math.min(1, dt * 4); povLook(dt); povUpdate(dt, P.q, P.vel, P.w, s); fovT -= POV.lean / 0.15 * 24; povApply(P.q, _eye); cabinLight(P.q); if (WALK.on) walkCamera(dt); else if (LAUNCH.on && LAUNCH.ext) launchExtCam(dt); if (LAUNCH.on && LAUNCH.st === 'shoot') fovT += 15 * clamp(LAUNCH.t / 2.2, 0, 1) * POV.fovK;
    } else {
      V2.set(0, 0, 1).applyQuaternion(P.q); V3.set(0, 1, 0).applyQuaternion(P.q);
      V.copy(P.pos).addScaledVector(V2, -42).addScaledVector(V3, 11);
      if (!chaseInit) { chasePos.copy(V); chaseInit = true; } else chasePos.lerp(V, Math.min(1, dt * 5));
      camera.position.copy(chasePos); camera.up.copy(V3); camera.lookAt(P.pos.x + V2.x * 80, P.pos.y + V2.y * 80, P.pos.z + V2.z * 80);
    }
  }
  fovCur += (fovT - fovCur) * Math.min(1, dt * 4);
  if (Math.abs(camera.fov - fovCur) > 0.05) { camera.fov = fovCur; camera.updateProjectionMatrix(); }
  if (Math.abs(cockCam.fov - camera.fov) > 0.05) { cockCam.fov = camera.fov; cockCam.updateProjectionMatrix(); }
  if (cam.shake > 0.01 && !(G.role === 'pilot' && cam.mode === 'cockpit' && !player.dead)) camera.position.add(V.set(rnd(-1, 1), rnd(-1, 1), rnd(-1, 1)).multiplyScalar(cam.shake * (G.role === 'commander' ? 4 : 0.4)));
  cam.x = camera.position.x; cam.y = camera.position.y; cam.z = camera.position.z;
}
function cockpitVisible() { return !DIR.on && !PHOTO.on && G.role === 'pilot' && cam.mode === 'cockpit' && !player.dead && G.started && G.doom === 0 && !G.fpEnd; }
function render() {
  const cockOn = cockpitVisible(); cockMaskUpdate(cockOn && !!post);
  if (post) {
    if (post.cinema) {   // 體積光的光源：鐵墓胸口的核心；轉成螢幕座標，位於鏡頭後方時關閉
      const lp = toScreen(TOMB_POS.x, TOMB_POS.y + 2890, TOMB_POS.z), lu = lp.x / W, lv = 1 - lp.y / H, off = Math.max(Math.abs(lu - 0.5), Math.abs(lv - 0.5)), cu = post.cinema.u;
      cu.uLight.value.set(lu, lv); cu.uInt.value = lp.ok && G.tomb ? clamp(1.6 - off * 1.6, 0, 1) * 0.45 * (G.doom > 1 ? 0.4 : 1) : 0;
    }
    { // 劇情分段調色：出征偏冷青 → 交戰漸暖 → 末日血紅（自由模式不調色）
      const g = post.u; let k = 0, r = 1, gg = 1, bb = 1;
      if (G.mode === 'script') {
        if (G.t > T.REVEAL && G.t < T.FLASH) { const p = clamp((G.t - T.REVEAL) / (T.FLASH - T.REVEAL), 0, 1); k = 0.28; r = lerp(0.9, 1.12, p); gg = 1.0; bb = lerp(1.12, 0.92, p); }
        if (G.t >= T.FLASH - 20 && G.t < T.FLASH) { const p = (G.t - (T.FLASH - 20)) / 20; k = lerp(0.28, 0.55, p); r = lerp(1.12, 1.3, p); gg = lerp(1, 0.82, p); bb = lerp(0.92, 0.78, p); }
        if (G.doom > 0) { k = 0.75; r = 1.45; gg = 0.7; bb = 0.68; }
      }
      g.uGradeK.value += (k - g.uGradeK.value) * 0.05; g.uGradeTint.value.x += (r - g.uGradeTint.value.x) * 0.05; g.uGradeTint.value.y += (gg - g.uGradeTint.value.y) * 0.05; g.uGradeTint.value.z += (bb - g.uGradeTint.value.z) * 0.05;
    }
    post.cockpit.enabled = cockOn; const u = post.u; u.uTime.value = performance.now() / 1000; u.uSpeed.value = 0; u.uHurt.value = DIR.on || PHOTO.on ? 0 : hurtK; u.uDof.value += ((DIR.on ? DIR.dof : 0) - u.uDof.value) * .12; u.uFocus.value = DIR.focus || 1000; u.uVig.value = 0.5 + (cockOn ? clamp((POV.g - 3) / 7, 0, 1) * 0.5 * POV.k : 0);   // 已移除：加速時的徑向速度模糊
    post.composer.render();
  } else {
    renderer.render(scene, camera);
    if (cockOn) { renderer.autoClear = false; renderer.clearDepth(); renderer.render(cockScene, cockCam); renderer.autoClear = true; }
  }
}
function frameUpdate(dt) {
  sky.position.copy(camera.position); stars.position.copy(camera.position); sky.material.uniforms.uTime.value = G.t; hurtK *= Math.exp(-dt * 2.6); updateBoomLights(dt);
  dustMat.uniforms.uCam.value.copy(camera.position); dust.visible = G.role !== 'commander';
  gridMesh.visible = G.role === 'commander' && G.doom === 0 && !DIR.on && !PHOTO.on; auraLine.visible = gridMesh.visible && G.tomb;
  WRECK.step(running3() ? dt : 0); TRAFFIC.update(dt); dockVisual(dt); cockRoot.visible = cockpitVisible(); if (cockRoot.visible) { updateCockFlash(); cabinRig(dt); if (!WALK.on) handsUpdate(running3() ? dt : 0); cockFxUpdate(dt); } if (WALK.on) walkHands(dt); launchView(dt); walkVisual();
  if (tombMeshes) tombMeshes.rotation.y = Math.sin(G.t * 0.05) * 0.03;
  mobius.userData.mats.forEach((m) => { m.uniforms.uTime.value = G.t; }); { const pu = 1 + 0.06 * Math.sin(G.t * 1.7); ringCore.scale.setScalar(6200 * pu); ringCore2.scale.setScalar(1500 * pu); } mobius.rotation.x = Math.sin(G.t * 0.07) * 0.06; mobius.rotation.y = Math.sin(G.t * 0.05) * 0.08;   // 只輕微晃動，始終正對聯軍陣線
  updateDoomVisuals(dt); updateShocks(dt); updateTrails(dt); updatePlumes(); updateMissileViz(); updateBubbleViz(); updateShieldViz(); updateShadows();
}

/* 鐵墓：本體壓暗、環境反射降到最低，只保留邊緣的紅色輪廓光（菲涅爾），像被體內的紅光逆光照亮的巨大剪影 */
function darkenTomb(m) {
  if (m.color) m.color.multiplyScalar(0.34);
  const emissive = m.emissive && m.emissive.r + m.emissive.g + m.emissive.b > 0.01; if (emissive) m.emissiveIntensity = 1.5;
  m.envMapIntensity = 0.22; if (window.SW2.envTex) m.envMap = window.SW2.envTex;
  window.SW2.nodes.tombize(m, 1.0);
}

/* ── 螺絲咕姆的光束泡與爆炸衝擊球 ── */
const bubViz = [], blastViz = [];
(function () {
  for (let i = 0; i < 8; i++) { const o = glowSprite(0xffd84a, 500, 0.9, 2.6), c = glowSprite(0xffffff, 220, 1, 4); o.visible = c.visible = false; scene.add(o, c); bubViz.push({ o, c }); }
  const mat = () => window.SW2.nodes.fresnelShellMaterial('blast');
  for (let i = 0; i < 6; i++) { const m = new THREE.Mesh(new THREE.SphereGeometry(1, 40, 28), mat()); m.visible = false; m.frustumCulled = false; scene.add(m); blastViz.push(m); }
})();
function updateBubbleViz() {
  for (let i = 0; i < bubViz.length; i++) {
    const v = bubViz[i], b = bubbles[i];
    if (!b) { v.o.visible = v.c.visible = false; continue; }
    v.o.visible = v.c.visible = true; v.o.position.set(b.x, b.y, b.z); v.c.position.copy(v.o.position);
    const k = 1 + 0.1 * Math.sin(b.age * 22); v.o.scale.set(520 * k, 520 * k, 1); v.c.scale.set(230 * k, 230 * k, 1);
  }
  for (let i = 0; i < blastViz.length; i++) {
    const m = blastViz[i], b = blasts[i];
    if (!b) { m.visible = false; continue; }
    const p = clamp(b.age / 1.3, 0, 1), e = 1 - Math.pow(1 - p, 3);
    m.visible = p < 1; m.position.set(b.x, b.y, b.z); m.scale.setScalar(Math.max(1, b.r * (0.12 + 0.88 * e))); m.material.uniforms.uA.value = Math.pow(1 - p, 1.6);
  }
}

/* ── 模型載入完成後建立艦隊渲染、鐵墓與駕駛艙 ── */
function setupRender(a) {
  assets = a;
  window.__lodCam = camera;
  Object.keys(a).forEach((k) => { if (k === 'debris' || k.endsWith('_lod')) return; prepAsset(a[k], k === 'moon' ? 0 : k === 'cockpit' ? 3.2 : 18 / Math.max(a[k].length, 1), k === 'irontomb' || k === 'cockpit' ? '' : k); });
  fx = SWFx.create({ scene, debrisParts: a.debris && a.debris.parts, pro: true });
  fleet = SWFleet.create({ scene, assets: a, damageFx: true, struct: a.__struct }); if (a.__struct) SWStruct.setup(fleet, a.__struct.json);
  if (a.irontomb) {
    tombMeshes = new THREE.Group();
    const armParts = { L: [], R: [] };
    a.irontomb.parts.forEach((p) => {
      const m = p.material; darkenTomb(m); const me = new THREE.Mesh(p.geometry, m); me.frustumCulled = false; const sd = /_a([LR])$/.exec(m.name || '');
      if (sd) armParts[sd[1]].push(me); else { if (me.material.name === 'hand') relaxHands2(me.geometry); tombMeshes.add(me); }
    });
    tombArms = buildTombArms(armParts); if (tombArms) tombMeshes.add(tombArms.pitch);
    tombMeshes.position.copy(TOMB_POS); tombMeshes.scale.setScalar(TOMB_SCALE); scene.add(tombMeshes);
  }
  Object.keys(fleet.kinds).forEach((k) => fleet.allMeshes(k).forEach((me) => { if (me.material.emissive && me.material.emissive.r + me.material.emissive.g + me.material.emissive.b > 0.01) me.material.emissiveIntensity = 1.2; me.material.envMapIntensity = 0.28; if (window.SW2.envTex) me.material.envMap = window.SW2.envTex; }));
  // 高畫質：FXAA（F5 可改用 4× MSAA）+ 泛光 + 電影感；低畫質：只有最終合成（調色／暈邊／顆粒），不開泛光與電影感
  knobs.cinema = false;   // v2 預設：體積光關閉（F7 可開）
  buildDoomVisuals(); applyTier(TIER);
}

/* ── 即時陰影（F10，預設關閉）：主光的陰影相機跟著「鏡頭前方約 1.5 km」移動，涵蓋約 ±3 km；大艦的艦橋、砲塔、尾翼會在自己的艦體上投影 ── */
function setupShadows(on) {
  
  const L = lights.key; L.castShadow = on;
  if (on) { const c = L.shadow.camera; c.left = c.bottom = -3000; c.right = c.top = 3000; c.near = 1; c.far = 12000; L.shadow.mapSize.set(2048, 2048); L.shadow.bias = -0.0004; L.shadow.normalBias = 2; if (!L.target.parent) scene.add(L.target); }
  if (fleet) Object.keys(fleet.kinds).forEach((k) => fleet.allMeshes(k).forEach((me) => { me.castShadow = on && me.material.name !== 'v3_glass'; me.receiveShadow = on; me.material.needsUpdate = true; }));
  if (tombMeshes) tombMeshes.traverse((me) => { if (me.isMesh) { me.receiveShadow = on; me.material.needsUpdate = true; } });
}
function updateShadows() {
  if (!knobs.shadow) return; const L = lights.key;
  camera.getWorldDirection(V3); const fx_ = camera.position.x + V3.x * 1500, fy_ = camera.position.y + V3.y * 1500, fz_ = camera.position.z + V3.z * 1500;
  const q = 40; L.target.position.set(Math.round(fx_ / q) * q, Math.round(fy_ / q) * q, Math.round(fz_ / q) * q);   // 吸附到格點，移動時陰影不閃爍
  L.position.copy(L.target.position).addScaledVector(SUN_DIR, 6000); L.target.updateMatrixWorld();
}
/* ── 效能旋鈕（F3 面板顯示；F4 解析度、F5 抗鋸齒、F6 泛光、F7 體積光、F8 護盾／損傷特效） ── */
const knobs = { res: QUALITY === 'high' ? 1.5 : 1.25, msaa: 0, bloom: false, cinema: false, shadow: false, ao: Q.get('ao') !== '0' };
try { if (localStorage.getItem('sw-ao') === 'off') knobs.ao = false; } catch (e) {}
function rebuildPost() {   // v2：拿掉拉絲光與鏡頭鬼影（座艙裡像玻璃反光，太擋畫面）；保留體積光
  if (post && post.dispose) post.dispose();
  post = FPVPost.create(renderer, scene, camera, cockScene, cockCam, { width: innerWidth, height: innerHeight, samples: knobs.msaa, fxaa: TIER > 0 && !knobs.msaa, hdrBloom: true, strength: 0.42, threshold: 1.15, radius: 0.55, bloom: knobs.bloom, cinema: knobs.cinema, ao: knobs.ao && TIER > 0, aoView: Q.get('aov') === '1' || window.__aov, streak: 0, ghost: 0 });
  post.u.uContrast.value = 1.15; post.u.uGrain.value = 0.03; post.u.uVig.value = 0.5; post.u.uSat.value = 1.15; govApply();
}
function setKnob(name, v) {
  if (name === 'res') { knobs.res = v; renderer.setPixelRatio(Math.min(devicePixelRatio || 1, v)); resize(); rebuildPost(); }
  else if (name === 'msaa') { knobs.msaa = v; rebuildPost(); }
  else if (name === 'bloom') { knobs.bloom = v; rebuildPost(); }
  else if (name === 'cinema') { knobs.cinema = v; rebuildPost(); }
  else if (name === 'ao') { knobs.ao = v; rebuildPost(); }   // v3 build 78：接觸陰影
  else if (name === 'fx') { G.lite = !v; }
  else if (name === 'shadow') { knobs.shadow = v; setupShadows(v); }
}
