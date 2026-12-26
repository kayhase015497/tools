/* sw-scenery.js — v3 build 16：會戰模式的場景（帶環行星天空、外圍小行星帶、星塵、星雲光團）
 * 只有會戰模式開啟；劇情／自由模式的戰場維持原樣。全部放在作戰範圍（ARENA_R）之外，純裝飾、沒有碰撞。 */
'use strict';
const SCENERY = { group: null, skies: {}, rocks: [] };
function sceneryBuild() {
  const g = new THREE.Group(), cx = TOMB_POS.x, cy = TOMB_POS.y, cz = TOMB_POS.z;
  let s = 7; const R = (a, b) => { s = (s * 16807) % 2147483647; return a + (b - a) * (s / 2147483647); };
  // 小行星：三種扭曲過的多面體，各一個 InstancedMesh
  const mat = new THREE.MeshStandardMaterial({ color: 0x35303c, roughness: 0.98, metalness: 0.05, flatShading: true });
  mat.color.setRGB(0.055, 0.048, 0.062);
  for (let k = 0; k < 3; k++) {
    const geo = new THREE.IcosahedronGeometry(1, 2), p = geo.attributes.position;
    for (let i = 0; i < p.count; i++) {
      const x = p.getX(i), y = p.getY(i), z = p.getZ(i);
      const n = 1 + 0.28 * Math.sin(x * 3.1 + k * 2) * Math.sin(y * 2.7 + k) + 0.18 * Math.sin(z * 5.3 + x * 4.1 + k * 5) + 0.08 * Math.sin((x + y - z) * 9);
      p.setXYZ(i, x * n, y * n * 0.78, z * n);
    }
    geo.computeVertexNormals();
    const N = 170, im = new THREE.InstancedMesh(geo, mat, N), m = new THREE.Matrix4(), q = new THREE.Quaternion(), e = new THREE.Euler();
    for (let i = 0; i < N; i++) {
      let x, y, z;
      if (i < 135) { const a = R(0, TAU), r = 15800 + Math.pow(R(0, 1), 1.6) * 8500; x = cx + Math.cos(a) * r; z = cz + Math.sin(a) * r; y = cy - 2600 + Math.sin(a * 2 + 1) * 1400 + R(-700, 700) * R(0, 1.6); }   // 主帶：略低於戰場、微微起伏
      else { const a = R(0, TAU), u = R(-0.6, 0.8), r = R(17000, 27000), c = Math.sqrt(1 - u * u); x = cx + Math.cos(a) * c * r; z = cz + Math.sin(a) * c * r; y = cy + u * r; }   // 零星漂浮
      const mp = ringPos(MOON_AT[0], MOON_AT[1], MOON_AT[2]);
      if (Math.hypot(x - mp[0], y - mp[1], z - mp[2]) < 5200) y -= 9000;   // 不和螺絲星重疊
      const sz = 35 + Math.pow(R(0, 1), 5) * 520;
      m.compose(new THREE.Vector3(x, y, z), q.setFromEuler(e.set(R(0, TAU), R(0, TAU), R(0, TAU))), new THREE.Vector3(sz, sz, sz)); im.setMatrixAt(i, m);
    }
    im.frustumCulled = false; g.add(im); SCENERY.rocks.push(im);
  }
  // 星塵：小行星帶上的細碎光點
  const ND = 5000, pos = new Float32Array(ND * 3), size = new Float32Array(ND), col = new Float32Array(ND * 3);
  const TINT = [[0.55, 0.5, 0.75], [0.8, 0.65, 0.5], [0.45, 0.65, 0.9]];
  for (let i = 0; i < ND; i++) {
    const a = R(0, TAU), r = 15000 + Math.pow(R(0, 1), 1.3) * 10000, t = TINT[(R(0, 3)) | 0];
    pos[i * 3] = cx + Math.cos(a) * r; pos[i * 3 + 2] = cz + Math.sin(a) * r; pos[i * 3 + 1] = cy - 2600 + Math.sin(a * 2 + 1) * 1400 + R(-900, 900) * R(0, 1);
    size[i] = R(14, 60); const k = R(0.12, 0.5); col[i * 3] = t[0] * k; col[i * 3 + 1] = t[1] * k; col[i * 3 + 2] = t[2] * k;
  }
  const geo = window.SW2.nodes.quadGeometry(ND, { aPos: new THREE.InstancedBufferAttribute(pos, 3), aSize: new THREE.InstancedBufferAttribute(size, 1), aColor: new THREE.InstancedBufferAttribute(col, 3) });
  const dmat = window.SW2.nodes.glowPointMaterial(); const dust_ = new THREE.Mesh(geo, dmat); dust_.frustumCulled = false; g.add(dust_); SCENERY.dustMat = dmat;
  // 星雲光團：遠方幾片很淡的彩色雲氣，增加層次
  const CLOUD = [0x6a2bd0, 0x1f5cc8, 0xb0245a, 0x2a86a8];
  const cp = new Float32Array(78), cs = new Float32Array(26), cc_ = new Float32Array(78);
  for (let i = 0; i < 26; i++) {
    const a = R(0, TAU), r = R(19000, 27000), sz = R(5000, 11000), op = R(0.05, 0.11), c = new THREE.Color(CLOUD[i % 4]);
    cp.set([cx + Math.cos(a) * r, cy + R(-7000, 3000), cz + Math.sin(a) * r], i * 3); cs[i] = sz; cc_.set([c.r * op, c.g * op, c.b * op], i * 3);
  }
  const cg = window.SW2.nodes.quadGeometry(26, { aPos: new THREE.InstancedBufferAttribute(cp, 3), aSize: new THREE.InstancedBufferAttribute(cs, 1), aColor: new THREE.InstancedBufferAttribute(cc_, 3) }), cm = new THREE.Mesh(cg, window.SW2.nodes.cloudMaterial(GT)); cm.frustumCulled = false; g.add(cm);   // build 69：併成一次繪製
  scene.add(g); SCENERY.group = g;
}
function setScenery(on) {
  const cube = sky.material.userData.cube; if (!SCENERY.skies.base) SCENERY.skies.base = cube.value;
  if (on && !SCENERY.skies.clash) SCENERY.skies.clash = window.SW2.nodes.bakeSkyCube(renderer, window.SW2.isGPU ? 1024 : 512, true);
  if (on && !SCENERY.group) sceneryBuild();
  cube.value = on ? SCENERY.skies.clash : SCENERY.skies.base;
  starMat.uniforms.uPlanet.value = on ? 1 : 0;
  if (SCENERY.group) SCENERY.group.visible = on;
  // v3 build 44：金屬反射改用這個模式真正的天空；行星一側給一點藍紫色反光
  if (on && !SCENERY.env) { try { const pm = new THREE.PMREMGenerator(renderer), rt = pm.fromCubemap(SCENERY.skies.clash); SCENERY.env = rt.texture; window.SW2.envTex = rt.texture; for (const k in fleet.kinds) for (const me of fleet.kinds[k].meshes) if (me.material.envMap) { me.material.envMap = rt.texture; me.material.envMapIntensity = 0.55; me.material.needsUpdate = true; } } catch (e) { console.warn('會戰環境反射建立失敗，沿用原本的', e); } }
  if (on) { const d = window.SW2.nodes.PLANET.dir; if (d) { const v = d.value || d; if (v && isFinite(v.x)) lights.rim.position.set(v.x, v.y, v.z).multiplyScalar(400); } lights.rim.color.set(0x6a7cff); lights.rim.intensity = 0.95 * Math.PI; }
  scene.fog = on ? new THREE.FogExp2(0x0a1026, 0.000034) : null;   // 遠處偏藍、偏灰的空氣透視，只有會戰模式（劇情與自由模式的鐵墓維持原樣）
  if (on && SCENERY.dustMat) SCENERY.dustMat.uniforms.scale.value = innerHeight * renderer.getPixelRatio() / (2 * Math.tan(THREE.MathUtils.degToRad(FOV) / 2));
}
