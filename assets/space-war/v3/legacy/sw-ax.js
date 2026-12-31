/* sw-ax.js — v3 build 82：聯軍艦艇重建版（tools-src/blender/allied/）的共用貼圖與碎裂
 * GLB 只帶材質名稱（ax_hull 塗裝鋼板、ax_mech 裸金屬、ax_trim 細節圖集、ax_white 白陶瓷）與頂點色；貼圖全艦隊共用一份（assets/space-war/v3/tex/ax_*.webp）。
 * AX.split：碎塊不另外下載——模型檔已沿鋼板縫切成 6 段，炸開時依方案分組。斷面讀 pack/frag/<艦>_caps_<方案>.glb */
(function (global) {
  'use strict';
  const T = {}, BASE = '../assets/space-war/', P = { ax_hull: { metalness: .12, roughness: 1.05 }, ax_mech: { metalness: .85, roughness: .8 }, ax_trim: { metalness: 1, roughness: 1 }, ax_white: { metalness: 0, roughness: .62 } }; let planes = null, loader = null;
  const is = (m) => !!m && /^(ax|king)_/.test(m.name || ''), has = (a) => !!a && a.parts.some((p) => is(p.material));
  function tex(name, srgb) { return new Promise((ok) => { new THREE.TextureLoader().load(BASE + 'v3/tex/' + name + '.webp', (t) => { t.wrapS = t.wrapT = THREE.RepeatWrapping; t.flipY = false; t.anisotropy = 8; t.colorSpace = srgb ? 'srgb' : ''; T[name] = t; ok(); }, undefined, () => { console.warn('貼圖載入失敗', name); ok(); }); }); }
  function load() { return Promise.all([...['base', 'nrm', 'orm'].flatMap((k) => [tex('ax_hull_' + k), tex('ax_ceram_' + k), tex('ax_trim_' + k)]), tex('ax_trim_emi', true), fetch(BASE + 'models/pack/frag/planes.json').then((r) => r.json()).then((j) => { planes = j; }).catch(() => {})]); }
  function fixUV(a) { const done = new Set(); for (const k in a) for (const p of a[k].parts || []) if (is(p.material) && p.geometry.attributes.uv && !done.has(p.geometry.attributes.uv)) { const u = p.geometry.attributes.uv; done.add(u); for (let i = 0; i < u.array.length; i++) u.array[i] *= 32; } }   // 打包時縮了 32 倍
  function apply(m) {
    if (/^king_/.test(m.name)) { const g = !/shell/.test(m.name); m.vertexColors = true; m.color.setRGB(.12, .12, .12); m.metalness = .05; m.roughness = g ? .3 : .4; m.emissive.setRGB(g ? .03 : 0, g ? .5 : 0, g ? 1 : 0); m.emissiveIntensity = g ? 5 : 0; return m; }   // 碎星王蟲：只有頂點色
    const n = m.name.replace(/\.\d+$/, ''), t = n === 'ax_trim' ? 'ax_trim_' : n === 'ax_white' ? 'ax_ceram_' : 'ax_hull_', p = P[n] || P.ax_hull; m.vertexColors = true; m.color.setRGB(.72, .72, .72); m.map = T[t + 'base'] || null; m.normalMap = T[t + 'nrm'] || null; m.normalScale && m.normalScale.set(1, 1); m.roughnessMap = m.metalnessMap = m.aoMap = null; const o = T[t + 'orm'] || null; m.roughnessMap = o; m.aoMap = o; if (n === 'ax_trim') { m.metalnessMap = o; m.emissiveMap = T.ax_trim_emi || null; m.emissive.setRGB(1, 1, 1); m.emissiveIntensity = 2.2; } m.roughness = p.roughness; m.metalness = p.metalness; return m;
  }
  function split(a, prefix, plan, key) {   // 模型檔裡已經切成 6 段（名稱結尾 _0…_5），依方案把段落分組
    const J = planes && planes[prefix]; if (!J) return Promise.reject(new Error('沒有切面資料')); const s = a.length / J.len, cut = J.plans[plan], n = cut.length + 1; loader = loader || new THREE.GLTFLoader();
    return new Promise((ok, no) => loader.load(BASE + 'models/pack/frag/' + key.replace('_frag_', '_caps_') + '.glb', ok, undefined, no)).then((g) => {
      const C = Array.from({ length: n }, () => ({ meshes: [], box: new THREE.Box3() }));
      for (const p of a.parts) {
        const m = /_(\d)(?:_\d+)?$/.exec(p.name); if (!is(p.material) || !m) continue; const k = cut.filter((c) => +m[1] > c).length, G = p.geometry, q = new THREE.BufferGeometry(); for (const nm in G.attributes) if (nm !== 'aDmg') q.setAttribute(nm, G.attributes[nm]); q.setIndex(G.index); if (!G.boundingBox) G.computeBoundingBox(); C[k].box.union(G.boundingBox); C[k].meshes.push({ geo: q, objName: p.name, matName: p.material.name, isBreak: false });
      }
      g.scene.updateMatrixWorld(true); g.scene.traverse((o) => { if (!o.isMesh) return; let q = o, m = null; while (q && !(m = /^FRAG(\d+)/.exec(q.name))) q = q.parent; if (!m || !C[+m[1]]) return; const e = o.geometry.clone(); e.applyMatrix4(o.matrixWorld); e.scale(s, s, s); if (!e.attributes.uv) e.setAttribute('uv', new THREE.BufferAttribute(new Float32Array(e.attributes.position.count * 2), 2)); C[+m[1]].meshes.push({ geo: e, objName: 'cap', matName: 'break_face', isBreak: true }); });
      const chunks = C.filter((c) => c.meshes.length && !c.box.isEmpty()).map((c) => ({ center: c.box.getCenter(new THREE.Vector3()), size: c.box.getSize(new THREE.Vector3()), meshes: c.meshes })); return { chunks, s, key, len: a.length };
    });
  }
  global.AX = { is, has, load, fixUV, apply, split, tex: T };
})(window);
