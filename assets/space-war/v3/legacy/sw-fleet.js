/* sw-fleet.js（v3 build 21：遠距簡化模型 LOD） — 艦隊渲染層（InstancedMesh）
 *
 * 模擬層（game.js）的艦艇只是一包資料：{ kind, x, y, z, h(航向), p(俯仰), roll, sx, dead, hidden, sel }。
 * 這一層負責把它們畫出來：每一種艦艇、每一個材質各一個 InstancedMesh，全部共用同一份 instanceMatrix。
 * 數百艘艦艇只需約二十次繪製。
 *
 * 錨點（hardpoint）來自 GLB 內的 HP_* 節點，這裡提供查詢：
 *   fleet.anchorWorld(ship, 'HP_COCKPIT', out)   取得艦上某個錨點的世界座標
 *   fleet.gunWorld(ship, out)                    輪流取得砲口位置（光束起點）
 *   fleet.hasAnchor(kind, name)
 * 第一人稱駕駛艙攝影機（sw-camera.js）就是用 HP_COCKPIT 來定位。
 */
(function (global) {
  'use strict';

  const KIND_MODEL = { frig: 'frigate', cruis: 'cruiser', hss: 'hss', xzd: 'xzd', ipc: 'ipc', moon: 'moon', whale: 'whale', king: 'king', fly: 'butterfly', fgt: 'fighter', ifgt: 'ipcfighter', awacs: 'ipcsid' };
  const CAPACITY = { frig: 2500, cruis: 600, hss: 2, xzd: 3, ipc: 600, moon: 4, king: 2, whale: 500, fly: 6000, fgt: 2500, ifgt: 2500, awacs: 8 };
  // 引擎光暈：[大小, [r,g,b]]
  const ENGINE = {
    frig: [3.4, [1.0, 0.85, 0.5]], cruis: [5.5, [0.55, 0.85, 1.0]], hss: [15, [1.0, 0.85, 0.4]], xzd: [16, [0.7, 0.9, 1.0]], ipc: [5.5, [1.0, 0.55, 0.25]],
    whale: [8, [0.7, 0.4, 1.0]], fgt: [2.6, [0.55, 0.85, 1.0]], ifgt: [2.6, [1.0, 0.5, 0.25]], awacs: [5.5, [1.0, 0.45, 0.2]], fly: [2.6, [0.4, 0.7, 1.0]], moon: [0, [1, 1, 1]]
  };

  /* 超過這個距離（公尺，以 55° 視角計）改畫簡化模型；放大瞄準時門檻等比拉遠 */
  const KEYS = { whale: 'whale', cruis: 'cruiser', ipc: 'ipc', king: 'king' };   // 有結構破壞的艦種（sw-struct.js）
  const LOD_FAR = { frig: 1000, cruis: 2000, ipc: 2000, whale: 2600 };

  const GLOW_VS = 'attribute float size; attribute vec3 aColor; uniform float scale; varying vec3 vC; void main(){ vC = aColor; vec4 mv = modelViewMatrix * vec4(position, 1.0); gl_PointSize = clamp(size * scale / max(1.0, -mv.z), 1.0, 160.0); gl_Position = projectionMatrix * mv; }';
  const GLOW_FS = 'varying vec3 vC; void main(){ float d = length(gl_PointCoord - 0.5); float a = smoothstep(0.5, 0.0, d); a = a * a * 1.3 + exp(-d * d * 120.0) * 0.8; gl_FragColor = vec4(vC * a, 1.0); }';

  function writeMat(arr, o, x, y, z, h, p, roll, sx, sy, sz) {
    const cy = Math.cos(h), sn = Math.sin(h), cp = Math.cos(p), sp = Math.sin(p);
    let c0x = cy, c0y = 0, c0z = -sn, c1x = -sn * sp, c1y = cp, c1z = -cy * sp;
    if (roll) {
      const cr = Math.cos(roll), sr = Math.sin(roll);
      const ax = c0x * cr + c1x * sr, ay = c0y * cr + c1y * sr, az = c0z * cr + c1z * sr;
      c1x = -c0x * sr + c1x * cr; c1y = -c0y * sr + c1y * cr; c1z = -c0z * sr + c1z * cr;
      c0x = ax; c0y = ay; c0z = az;
    }
    arr[o] = c0x * sx; arr[o + 1] = c0y * sx; arr[o + 2] = c0z * sx; arr[o + 3] = 0;
    arr[o + 4] = c1x * sy; arr[o + 5] = c1y * sy; arr[o + 6] = c1z * sy; arr[o + 7] = 0;
    arr[o + 8] = sn * cp * sz; arr[o + 9] = sp * sz; arr[o + 10] = cy * cp * sz; arr[o + 11] = 0;
    arr[o + 12] = x; arr[o + 13] = y; arr[o + 14] = z; arr[o + 15] = 1;
  }

  /** 以四元數 (qx,qy,qz,qw) 寫入矩陣（FPV 的 6 自由度戰機用，不受歐拉角萬向鎖影響） */
  function writeQuat(arr, o, x, y, z, qx, qy, qz, qw, sc) {
    const x2 = qx + qx, y2 = qy + qy, z2 = qz + qz, xx = qx * x2, xy = qx * y2, xz = qx * z2, yy = qy * y2, yz = qy * z2, zz = qz * z2, wx = qw * x2, wy = qw * y2, wz = qw * z2;
    arr[o] = (1 - (yy + zz)) * sc; arr[o + 1] = (xy + wz) * sc; arr[o + 2] = (xz - wy) * sc; arr[o + 3] = 0;
    arr[o + 4] = (xy - wz) * sc; arr[o + 5] = (1 - (xx + zz)) * sc; arr[o + 6] = (yz + wx) * sc; arr[o + 7] = 0;
    arr[o + 8] = (xz + wy) * sc; arr[o + 9] = (yz - wx) * sc; arr[o + 10] = (1 - (xx + yy)) * sc; arr[o + 11] = 0;
    arr[o + 12] = x; arr[o + 13] = y; arr[o + 14] = z; arr[o + 15] = 1;
  }
  const _v = typeof THREE !== 'undefined' ? new THREE.Vector3() : null;
  /** 把艦上局部座標點轉成世界座標（支援 s.q 四元數或 h/p/roll 歐拉） */
  function localToWorld(s, a, out) {
    const sc = s.scale || 1, ax = a.x * sc, ay = a.y * sc, az = a.z * sc;
    if (s.q) { _v.set(ax, ay, az).applyQuaternion(s.q); return out.set(s.x + _v.x, s.y + _v.y, s.z + _v.z); }
    const cy = Math.cos(s.h), sn = Math.sin(s.h), cp = Math.cos(s.p), sp = Math.sin(s.p);
    return out.set(s.x + cy * ax - sn * sp * ay + sn * cp * az, s.y + cp * ay + sp * az, s.z - sn * ax - cy * sp * ay + cy * cp * az);
  }

  /** 模型載入失敗時的備援：用簡單幾何代替，讓遊戲仍可進行 */
  function fallbackAssets() {
    const out = {}, mats = {};
    Object.keys(global.SWAssets.MANIFEST).forEach((k) => {
      if (k === 'irontomb') return;
      const L = global.SWAssets.MANIFEST[k].length;
      const g = new THREE.ConeGeometry(L * 0.18, L, 6).rotateX(Math.PI / 2);
      const m = mats[k] = new THREE.MeshStandardMaterial({ color: k === 'whale' || k === 'butterfly' ? 0x5b4cc0 : k === 'moon' || k === 'hss' ? 0xd9b132 : 0x8fa8d8, metalness: 0.4, roughness: 0.5 });
      out[k] = { parts: [{ geometry: g, material: m }], anchors: { HP_ENGINE_1: new THREE.Vector3(0, 0, -L * 0.5) }, size: new THREE.Vector3(L * 0.36, L * 0.36, L), length: L };
    });
    return out;
  }

  /* v3 build 69：同一艘艦裡材質相同的零件併成一塊，一次畫完（仙舟的骨架原本拆成 9 塊） */
  function mergeParts(parts, matOf) {
    const G = new Map(); for (const p of parts) { const m = matOf(p), a = p.geometry.attributes, k = m.uuid + Object.keys(a).sort().map((n) => n + a[n].itemSize + a[n].array.constructor.name + a[n].normalized + !!a[n].isInterleavedBufferAttribute).join(); if (!G.has(k)) G.set(k, { m, L: [] }); G.get(k).L.push(p); }
    return [...G.values()].map(({ m, L }) => {
      const names = Object.keys(L[0].geometry.attributes).filter((n) => n !== 'aDmg'); if (L.length < 2 || names.some((n) => L[0].geometry.attributes[n].isInterleavedBufferAttribute)) return L.map((p) => ({ geometry: p.geometry, material: m }));
      const g = new THREE.BufferGeometry(); let nv = 0, ni = 0; for (const p of L) { nv += p.geometry.attributes.position.count; ni += (p.geometry.index || p.geometry.attributes.position).count; }
      for (const n of names) { const a0 = L[0].geometry.attributes[n], arr = new a0.array.constructor(nv * a0.itemSize); let o = 0; for (const p of L) { const a = p.geometry.attributes[n]; arr.set(a.array.subarray(0, a.count * a.itemSize), o); o += a.count * a.itemSize; } g.setAttribute(n, new THREE.BufferAttribute(arr, a0.itemSize, a0.normalized)); }
      const I = new Uint32Array(ni); let v = 0, w = 0; for (const p of L) { const ix = p.geometry.index, c = (ix || p.geometry.attributes.position).count; for (let i = 0; i < c; i++) I[w + i] = v + (ix ? ix.getX(i) : i); w += c; v += p.geometry.attributes.position.count; }
      g.setIndex(new THREE.BufferAttribute(I, 1)); return [{ geometry: g, material: m }];
    }).flat();
  }
  /* 骨架每一片的中心（同一片的頂點共用），頂點著色器用它決定整片要不要畫 */
  function quadCenters(g) {
    const P = g.attributes.position, I = g.index, n = P.count, r = new Int32Array(n).map((_, i) => i), f = (i) => { while (r[i] !== i) { r[i] = r[r[i]]; i = r[i]; } return i; }; for (let i = 0; i < I.count; i += 3) { const a = f(I.getX(i)); r[f(I.getX(i + 1))] = a; r[f(I.getX(i + 2))] = a; }
    const c = new Float32Array(n * 4), o = new Float32Array(n * 3); for (let i = 0; i < n; i++) { const k = f(i) * 4; c[k] += P.getX(i); c[k + 1] += P.getY(i); c[k + 2] += P.getZ(i); c[k + 3]++; } for (let i = 0; i < n; i++) { const k = f(i) * 4; for (let j = 0; j < 3; j++) o[i * 3 + j] = c[k + j] / c[k + 3]; } g.setAttribute('aC', new THREE.BufferAttribute(o, 3));
  }
  const _fr = new THREE.Frustum(), _pm = new THREE.Matrix4(), _sp = new THREE.Sphere();
  function create(opts) {
    const scene = opts.scene, assets = opts.assets;
    const fleet = { kinds: {}, cull: true, culled: 0 }, _o = new THREE.Vector3();
    const dmgFx = !!opts.damageFx;
    /* 艦體損傷（僅統一版）：每個實例一個 aDmg＝損傷＋彈孔紀錄的列號（sw-damage.js），著色在 engine/hull-damage.js */
    function damageMaterial(m) { if (m.isNodeMaterial) window.SW2.nodes.damageize(m); }

    Object.keys(KIND_MODEL).forEach((kind) => {
      const a = assets[KIND_MODEL[kind]]; if (!a) return;
      const cap = CAPACITY[kind];
      const attr = new THREE.InstancedBufferAttribute(new Float32Array(cap * 16), 16).setUsage(THREE.DynamicDrawUsage);
      const dmgAttr = dmgFx ? new THREE.InstancedBufferAttribute(new Float32Array(cap), 1).setUsage(THREE.DynamicDrawUsage) : null;
      if (dmgFx) a.parts.forEach((p) => p.geometry.setAttribute('aDmg', dmgAttr));   // 斷片（sw-breakup.js）靠這個屬性判斷要不要燒焦
      /* v3 build 89：受損版（挖空＋雙面＋內部骨架）另外一組實例，完好的艦完全不受影響 */
      const cutOn = dmgFx && opts.struct && opts.struct.json && opts.struct.json[KEYS[kind]] && a.parts.some((p) => p.material.isNodeMaterial), CC = 72; if (cutOn) a.parts.forEach((p) => { const m = p.material; if (!m.__cut) { m.__cut = m.clone(); m.__cut.name = m.name; window.SW2.nodes.damageize(m.__cut, { front: kind === 'whale', bio: kind === 'king' }); m.__cutFar = m.clone(); m.__cutFar.name = m.name; window.SW2.nodes.damageize(m.__cutFar, { front: true, far: true, bio: kind === 'king' }); } });
      const cutSet = (list) => { const A = new THREE.InstancedBufferAttribute(new Float32Array(CC * 16), 16).setUsage(THREE.DynamicDrawUsage), B = new THREE.InstancedBufferAttribute(new Float32Array(CC), 1).setUsage(THREE.DynamicDrawUsage); return { attr: A, dmg: B, n: 0, cap: CC, meshes: list.map(([g, m]) => { const q = new THREE.BufferGeometry(); for (const n in g.attributes) if (n !== 'aDmg') q.setAttribute(n, g.attributes[n]); q.setIndex(g.index); q.setAttribute('aDmg', B); const im = new THREE.InstancedMesh(q, m, CC); im.instanceMatrix = A; im.matrixAutoUpdate = false; im.frustumCulled = false; im.count = 0; im.visible = false; scene.add(im); return im; }) }; };
      const meshes = mergeParts(a.parts, (p) => p.material).map((p) => {
        const m = p.material; if (dmgFx) { p.geometry.setAttribute('aDmg', dmgAttr); damageMaterial(m); }
        if (m.emissive) m.emissiveIntensity = 1.7;
        m.envMapIntensity = 0.9;
        const im = new THREE.InstancedMesh(p.geometry, m, cap);
        im.instanceMatrix = attr; im.matrixAutoUpdate = false; im.frustumCulled = false; im.count = 0; scene.add(im);
        return im;
      });
      const engines = [], guns = [];
      Object.keys(a.anchors).sort().forEach((n) => { if (n.indexOf('HP_ENGINE') === 0) engines.push(a.anchors[n]); else if (n.indexOf('HP_GUN') === 0) guns.push(a.anchors[n]); });
      let lod = null;
      const low = LOD_FAR[kind] && assets[KIND_MODEL[kind] + '_lod'];
      if (low) {
        const la = new THREE.InstancedBufferAttribute(new Float32Array(cap * 16), 16).setUsage(THREE.DynamicDrawUsage);
        const ld = dmgFx ? new THREE.InstancedBufferAttribute(new Float32Array(cap), 1).setUsage(THREE.DynamicDrawUsage) : null;
        const lm = mergeParts(low.parts, (p) => (a.parts.find((q) => AX.is(p.material) ? q.material.name === p.material.name : q.name === p.name) || a.parts[0]).material).map((p) => {
          if (dmgFx) p.geometry.setAttribute('aDmg', ld);
          const im = new THREE.InstancedMesh(p.geometry, p.material, cap);
          im.instanceMatrix = la; im.matrixAutoUpdate = false; im.frustumCulled = false; im.count = 0; scene.add(im);
          return im;
        });
        lod = { attr: la, dmg: ld, meshes: lm, n: 0, far2: LOD_FAR[kind] * LOD_FAR[kind] };
      }
      let cut = null; if (cutOn) { const cm = (L, k) => L.map((im) => [im.geometry, im.material[k] || im.material]), gm = opts.struct.guts[KEYS[kind]], len = opts.struct.json[KEYS[kind]].len; cut = { hi: cutSet(cm(meshes, '__cut')), lo: lod && cutSet(cm(lod.meshes, '__cutFar')), guts: null, warm: 40 }; if (gm) { const g = gm.geometry.clone(), k = a.size.z / len; g.applyMatrix4(gm.matrixWorld); g.scale(k, k, k); quadCenters(g); cut.gutGeo = g; cut.guts = cutSet([[g, opts.struct.mat]]); } }
      fleet.kinds[kind] = { cut, lod, cap, attr, dmg: dmgAttr, meshes, n: 0, anchors: a.anchors, engines, guns, length: a.length, size: a.size };
    });

    /* 引擎光暈（全艦隊合併成一個 Points） */
    const EN = 14000;
    const ePos = new Float32Array(EN * 3), eSize = new Float32Array(EN), eCol = new Float32Array(EN * 3);
    const ePosA = new THREE.InstancedBufferAttribute(ePos, 3).setUsage(THREE.DynamicDrawUsage), eSizeA = new THREE.InstancedBufferAttribute(eSize, 1).setUsage(THREE.DynamicDrawUsage), eColA = new THREE.InstancedBufferAttribute(eCol, 3).setUsage(THREE.DynamicDrawUsage);
    const eGeo = window.SW2.nodes.quadGeometry(EN, { aPos: ePosA, aSize: eSizeA, aColor: eColA });
    const eMat = window.SW2.nodes.glowPointMaterial();
    const ePoints = new THREE.Mesh(eGeo, eMat); ePoints.frustumCulled = false; ePoints.renderOrder = 4; scene.add(ePoints);
    eGeo.instanceCount = 0;
    fleet.setPixelScale = (v) => { eMat.uniforms.scale.value = v; };

    /* 選取環 */
    const RC = 420;
    const ringAttr = new THREE.InstancedBufferAttribute(new Float32Array(RC * 16), 16).setUsage(THREE.DynamicDrawUsage);
    const ringMesh = new THREE.InstancedMesh(new THREE.RingBufferGeometry(0.94, 1, 48).rotateX(-Math.PI / 2),
      new THREE.MeshBasicMaterial({ color: 0x66ffcc, transparent: true, opacity: 0.55, blending: THREE.AdditiveBlending, depthWrite: false, side: THREE.DoubleSide }), RC);
    ringMesh.instanceMatrix = ringAttr; ringMesh.frustumCulled = false; ringMesh.count = 0; scene.add(ringMesh);

    const up = (at, n) => { at.clearUpdateRanges(); at.addUpdateRange(0, n * at.itemSize); at.needsUpdate = true; };   // 只上傳實際用到的那一段
    /* 每幀：把模擬層的艦艇寫進實例矩陣 */
    fleet.update = function (listA, listB) {
      window.SWDamage.flush(); if (window.SWStruct) SWStruct.flush();
      const ks = fleet.kinds, cm0 = window.__lodCam; let ne = 0, nr = 0;
      for (const k in ks) { ks[k].n = 0; if (ks[k].lod) ks[k].lod.n = 0; const c = ks[k].cut; if (c) { c.hi.n = 0; if (c.lo) c.lo.n = 0; if (c.guts) c.guts.n = 0; if (c.warm > 0 && cm0) { c.warm--; for (const q of [c.hi, c.lo, c.guts]) if (q) { const e = cm0.matrixWorld.elements; writeQuat(q.attr.array, 0, e[12] - e[8] * 50, e[13] - e[9] * 50, e[14] - e[10] * 50, 0, 0, 0, 1, 1e-5); q.dmg.array[0] = 0; q.n = 1; } } } }   // 開場先各畫一次（縮到看不見），著色器先編好
      const cm = window.__lodCam, zoom = cm ? Math.pow(1 / (window.__lodK || 1), 2) * Math.pow(Math.tan(cm.fov * Math.PI / 360) / Math.tan(55 * Math.PI / 360), 2) : 1;
      /* build 92：視野剔除。InstancedMesh 一整批共用一個外框，引擎不會替個別的船剔除，背後的船也會整艘送進顯示卡；這裡自己逐艘判斷。開陰影時，會把影子投進畫面的近處船隻保留 */
      if (cm) { cm.updateMatrixWorld(); _fr.setFromProjectionMatrix(_pm.multiplyMatrices(cm.projectionMatrix, cm.matrixWorldInverse), cm.coordinateSystem, cm.reversedDepth); } const shK = cm && typeof knobs !== 'undefined' && knobs.shadow, cull = fleet.cull; fleet.culled = 0;
      const proc = (ships) => {
        for (let i = 0; i < ships.length; i++) {
          const s = ships[i]; if (s.dead || s.hidden) continue;
          let K = ks[s.kind]; if (!K) continue; let seen = true;
          if (cm && cull) { _sp.center.set(s.x, s.y, s.z); _sp.radius = K.length * .75 * (s.scale || 1) + 5; seen = _fr.intersectsSphere(_sp) || (shK && Math.abs(s.x - cm.position.x) + Math.abs(s.y - cm.position.y) + Math.abs(s.z - cm.position.z) < 5200); if (!seen) fleet.culled++; }
          if (K.lod && cm && !s.q) { const dx = s.x - cm.position.x, dy = s.y - cm.position.y, dz = s.z - cm.position.z; if ((dx * dx + dy * dy + dz * dz) * zoom > K.lod.far2) K = K.lod; }
          const full = ks[s.kind]; let C = s.st && full.cut, gd = 1e30; if (C && !s.isDebris && s.st.lost === 0 && cm && ((s.x - cm.position.x) ** 2 + (s.y - cm.position.y) ** 2 + (s.z - cm.position.z) ** 2) * zoom > 2.6e6) C = null; /* 只被磨到表面的船，1.6 公里外看不出差別，用一般材質 */ if (C && C.hi.n < C.hi.cap) { if (cm) gd = ((s.x - cm.position.x) ** 2 + (s.y - cm.position.y) ** 2 + (s.z - cm.position.z) ** 2) * zoom; K = C.lo && gd > full.lod.far2 && C.lo.n < C.lo.cap ? C.lo : C.hi; }
          if (K.n >= (K.cap || full.cap)) continue;
          const sc = s.scale || 1;
          if (s.q) writeQuat(K.attr.array, K.n * 16, s.x, s.y, s.z, s.q.x, s.q.y, s.q.z, s.q.w, sc); else writeMat(K.attr.array, K.n * 16, s.x, s.y, s.z, s.h, s.p, s.roll || 0, (s.sx || 1) * sc, sc, sc);
          if (K.dmg) K.dmg.array[K.n] = window.SWDamage.pack(s);
          if (seen && C && C.guts && (s.isDebris || s.st.sites.length) && gd < 1.6e7 && C.guts.n < C.guts.cap) { const U = C.guts; U.attr.array.set(K.attr.array.subarray(K.n * 16, K.n * 16 + 16), U.n * 16); U.dmg.array[U.n++] = K.dmg.array[K.n]; }
          if (seen) K.n++; if (s.isDebris) continue;
          const en = ENGINE[s.kind];
          if (en && en[0] > 0 && full.engines.length) {
            for (let e = 0; e < full.engines.length && ne < EN; e++) {
              if (s.st && SWStruct.goneAt(s, full.engines[e])) continue;   // 引擎被炸掉就不再發光
              localToWorld(s, full.engines[e], _o);
              ePos[ne * 3] = _o.x; ePos[ne * 3 + 1] = _o.y; ePos[ne * 3 + 2] = _o.z;
              eSize[ne] = en[0] * sc * (s.thr != null ? 0.35 + 0.9 * s.thr : 1) * (0.85 + 0.3 * Math.sin((s.ph || 0) * 3 + s.x * 0.05));
              eCol[ne * 3] = en[1][0]; eCol[ne * 3 + 1] = en[1][1]; eCol[ne * 3 + 2] = en[1][2];
              ne++;
            }
          }
          if (s.sel && s.ring && nr < RC) { writeMat(ringAttr.array, nr * 16, s.x, s.y, s.z, 0, 0, 0, s.d.rad * 1.25, 1, s.d.rad * 1.25); nr++; }
        }
      };
      proc(listA); if (listB) proc(listB); if (window.SWStruct) proc(SWStruct.debris);
      for (const k in ks) for (const K of [ks[k], ks[k].lod, ...(ks[k].cut ? [ks[k].cut.hi, ks[k].cut.lo, ks[k].cut.guts] : [])]) { if (!K) continue; if (K.n) { up(K.attr, K.n); if (K.dmg) up(K.dmg, K.n); } K.meshes.forEach((m) => { m.count = K.n; m.visible = K.n > 0; }); }
      eGeo.instanceCount = ne;
      if (ne) { up(ePosA, ne); up(eSizeA, ne); up(eColA, ne); }
      ringMesh.count = nr; ringMesh.visible = nr > 0; if (nr) up(ringAttr, nr);
    };

    fleet.allMeshes = (k) => { const K = fleet.kinds[k]; return K.cut ? [...K.meshes, ...K.cut.hi.meshes] : K.meshes; };
    /* 錨點查詢 */
    fleet.hasAnchor = (kind, name) => !!(fleet.kinds[kind] && fleet.kinds[kind].anchors[name]);
    fleet.anchorWorld = function (s, name, out) {
      const K = fleet.kinds[s.kind], a = K && K.anchors[name]; out = out || new THREE.Vector3();
      if (!a) return out.set(s.x, s.y, s.z);
      return localToWorld(s, a, out);
    };
    fleet.gunWorld = function (s, out) {
      const K = fleet.kinds[s.kind]; out = out || new THREE.Vector3();
      if (!K || !K.guns.length) return out.set(s.x, s.y, s.z);
      s.gi = ((s.gi || 0) + 1) % K.guns.length;
      return localToWorld(s, K.guns[s.gi], out);
    };
    return fleet;
  }

  global.SWFleet = { create, fallbackAssets, KIND_MODEL };
})(window);
