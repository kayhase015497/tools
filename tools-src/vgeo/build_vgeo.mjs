/* 虛擬幾何建置（Godot build 51）：GLB → 叢集 DAG
 *   npm i @gltf-transform/core @gltf-transform/extensions meshoptimizer
 *   node build_vgeo.mjs <輸出.vg> [--base=舊檔.vg] 名稱=檔案.glb …（名稱=檔案.glb#節點：只取那個節點底下的網格，例：機庫的 Bay）
 * 每個材質一棵 DAG：把網格切成 ≤128 三角形的叢集 → 相鄰 8 個成一群 → 鎖住群的外緣、簡化一半 → 重新切叢集，反覆到只剩一兩個。
 * 群的外緣鎖住，所以相鄰的群可以各用不同細節而沒有裂縫；每個叢集記錄自己與父層的誤差球，執行時各自判斷要不要畫。
 *
 * 檔案：uint32 標頭長度、JSON 標頭、verts(float32×8：位置 3、法線八面體 12+12 位元、UV 2、頂點色 24 位元、AO)、corners(float32 頂點索引)、clusters(float32×20) */
import { NodeIO } from '@gltf-transform/core'; import { ALL_EXTENSIONS } from '@gltf-transform/extensions'; import { MeshoptSimplifier as S } from 'meshoptimizer/simplifier'; import { MeshoptClusterizer as C } from 'meshoptimizer/clusterizer'; import { MeshoptDecoder } from 'meshoptimizer/decoder'; import fs from 'node:fs'; import zlib from 'node:zlib';
await S.ready; await C.ready; await MeshoptDecoder.ready; const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({ 'meshopt.decoder': MeshoptDecoder }); const [out, ...args] = process.argv.slice(2), MT = 128, MV = 128, GROUP = 8;
const V = [], K = [], CL = [], models = {}; let nv = 0, nk = 0;
const mulP = (m, x, y, z) => [m[0] * x + m[4] * y + m[8] * z + m[12], m[1] * x + m[5] * y + m[9] * z + m[13], m[2] * x + m[6] * y + m[10] * z + m[14]], mulN = (m, x, y, z) => { const r = [m[0] * x + m[4] * y + m[8] * z, m[1] * x + m[5] * y + m[9] * z, m[2] * x + m[6] * y + m[10] * z], l = Math.hypot(...r) || 1; return r.map((v) => v / l); };
const oct = (n) => { const s = Math.abs(n[0]) + Math.abs(n[1]) + Math.abs(n[2]) || 1; let x = n[0] / s, y = n[1] / s; if (n[2] < 0) { const a = (1 - Math.abs(y)) * (x >= 0 ? 1 : -1), b = (1 - Math.abs(x)) * (y >= 0 ? 1 : -1); x = a; y = b; } return Math.round((x * .5 + .5) * 4095) * 4096 + Math.round((y * .5 + .5) * 4095); };
function sphere(P, idx) { let lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9]; for (const i of idx) for (let k = 0; k < 3; k++) { const v = P[i * 3 + k]; if (v < lo[k]) lo[k] = v; if (v > hi[k]) hi[k] = v; } const c = lo.map((v, k) => (v + hi[k]) / 2); let r = 0; for (const i of idx) r = Math.max(r, Math.hypot(P[i * 3] - c[0], P[i * 3 + 1] - c[1], P[i * 3 + 2] - c[2])); return [...c, r]; }
function merge(L) { const n = L.length, c = [0, 1, 2].map((k) => L.reduce((a, s) => a + s[k], 0) / n); let r = 0; for (const s of L) r = Math.max(r, Math.hypot(s[0] - c[0], s[1] - c[1], s[2] - c[2]) + s[3]); return [...c, r]; }
function split(idx, P) { const b = C.buildMeshlets(idx, P, 3, MV, MT, .35), o = []; for (let i = 0; i < b.meshletCount; i++) { const m = C.extractMeshlet(b, i), t = new Uint32Array(m.triangles.length); for (let k = 0; k < t.length; k++) t[k] = m.vertices[m.triangles[k]]; o.push(t); } return o; }
function dag(I, P, A, AN, base) {   // → 叢集清單
  const rm = S.generatePositionRemap(P, 3), done = []; let level = split(I, P).map((t) => ({ t, b: sphere(P, t), e: 0 })), depth = 0; for (const c of level) c.cb = c.b;
  while (level.length) {
    // 分群：以共用頂點數最多的鄰居貪婪合併
    const of = new Map(); level.forEach((c, i) => { c.vs = new Set(Array.from(c.t, (v) => rm[v])); for (const v of c.vs) { let l = of.get(v); if (!l) of.set(v, l = []); l.push(i); } });
    const used = new Uint8Array(level.length), groups = []; const order = level.map((c, i) => i).sort((a, b) => level[a].b[2] - level[b].b[2]);
    for (const s of order) { if (used[s]) continue; const g = [s]; used[s] = 1; const sc = new Map(); const add = (i) => { for (const v of level[i].vs) for (const j of of.get(v)) if (!used[j]) sc.set(j, (sc.get(j) || 0) + 1); }; add(s); while (g.length < GROUP) { let b = -1, bs = 0; for (const [j, n] of sc) if (!used[j] && n > bs) { bs = n; b = j; } if (b < 0) { let bd = 1e18; const q = level[s].b; for (const j of order) if (!used[j]) { const w = level[j].b, d = Math.hypot(w[0] - q[0], w[1] - q[1], w[2] - q[2]); if (d < bd) { bd = d; b = j; } } if (b < 0) break; } used[b] = 1; g.push(b); add(b); } groups.push(g); }
    const go = new Int32Array(P.length / 3).fill(-1), shared = new Uint8Array(P.length / 3); groups.forEach((g, gi) => { for (const i of g) for (const v of level[i].vs) { if (go[v] >= 0 && go[v] !== gi) shared[v] = 1; go[v] = gi; } });
    const next = [];
    for (const g of groups) {
      const m = new Uint32Array(g.reduce((a, i) => a + level[i].t.length, 0)); let o = 0; for (const i of g) { m.set(level[i].t, o); o += level[i].t.length; } const pb = merge(g.map((i) => level[i].b)), ce = Math.max(...g.map((i) => level[i].e)), last = level.length <= 1; let r = null, err = 0;
      if (!last && m.length > 3 * 24) { const lock = new Uint8Array(P.length / 3); for (const v of m) lock[v] = shared[rm[v]]; const target = Math.floor(m.length / 6) * 3; [r, err] = S.simplifyWithAttributes(m, P, 3, A, AN, [.35, .35, .35, .15, .15], lock, target, 1e9, ['Sparse', 'ErrorAbsolute', 'Prune', 'Permissive']); if (r.length > m.length * .72) { const sl = S.simplifySloppy(m, P, 3, lock, target, 1e9); const e2 = sl[1] * S.getScale(P, 3); if (sl[0].length && sl[0].length < r.length * .85) { r = sl[0]; err = e2 * 1.5; } } if (r.length > m.length * .86 || r.length === 0) r = null; }
      const pe = r ? Math.max(ce, err) : 1e9; for (const i of g) { const c = level[i]; done.push({ ...c, pb, pe, depth }); }
      if (r) for (const t of split(r, P)) next.push({ t, b: pb, e: pe, cb: sphere(P, t) });
    }
    level = next; if (++depth > 16) { for (const c of level) done.push({ ...c, pb: c.b, pe: 1e9, depth }); break; }
  }
  return done;
}
if (args[0]?.startsWith('--base=')) {   // 保留既有檔案裡的其他模型，只重建指定的幾個：--base=舊檔.vg
  const f = fs.readFileSync(args.shift().slice(7)), hl = f.readUInt32LE(0), h = JSON.parse(f.subarray(4, 4 + hl)), names = new Set(args.map((a) => a.split('=')[0])); let o = 4 + hl; const [v, k, c] = h.z.map((z) => { const b = zlib.zstdDecompressSync(f.subarray(o, o += z)); return new Float32Array(b.buffer.slice(b.byteOffset, b.byteOffset + b.length)); });
  for (const [n, m] of Object.entries(h.models)) { if (names.has(n)) continue; const mp = new Map(); for (const s of m.surfaces) { const first = CL.length / 20; for (let i = s.first; i < s.first + s.count; i++) { const q = Array.from(c.subarray(i * 20, i * 20 + 20)), st = q[18], t = q[19] * 3; q[18] = nk; for (let j = st; j < st + t; j++) { let w = mp.get(k[j]); if (w === undefined) { w = nv++; mp.set(k[j], w); for (let z = 0; z < 8; z++) V.push(v[k[j] * 8 + z]); } K.push(w); nk++; } for (const z of q) CL.push(z); } s.first = first; } models[n] = m; }
}
for (const a of args) {
  const [name, src] = a.split('='), [file, only] = src.split('#'), d = await io.read(file), byMat = new Map(); let T0 = 0;
  const top = only && d.getRoot().listNodes().find((n) => n.getName() === only), sub = top && new Set(); if (top) { top.traverse((n) => sub.add(n)); }
  for (const n of d.getRoot().listNodes()) { const me = n.getMesh(); if (!me || (sub && !sub.has(n))) continue; const M = n.getWorldMatrix(), flip = (M[0] * (M[5] * M[10] - M[6] * M[9]) - M[4] * (M[1] * M[10] - M[2] * M[9]) + M[8] * (M[1] * M[6] - M[2] * M[5])) < 0; for (const p of me.listPrimitives()) { const nm = p.getMaterial() ? p.getMaterial().getName() : 'none'; let B = byMat.get(nm); if (!B) byMat.set(nm, B = { v: [], i: [], map: new Map() }); const q = p.getAttribute('POSITION'), nn = p.getAttribute('NORMAL'), uv = p.getAttribute('TEXCOORD_0'), co = p.getAttribute('COLOR_0'), loc = [], e = []; for (let i = 0; i < q.getCount(); i++) { q.getElement(i, e); const P = mulP(M, e[0], e[1], e[2]); let N = [0, 1, 0]; if (nn) { nn.getElement(i, e); N = mulN(M, e[0], e[1], e[2]); } let U = [0, 0]; if (uv) U = uv.getElement(i, []).slice(0, 2); let Cc = [1, 1, 1, 1]; if (co) { Cc = co.getElement(i, []); if (Cc.length < 4) Cc.push(1); } const key = [...P.map((v) => Math.round(v * 1e5)), oct(N), ...U.map((v) => Math.round(v * 1e5)), ...Cc.map((v) => Math.round(v * 255))].join(); let id = B.map.get(key); if (id == null) { id = B.v.length; B.map.set(key, id); B.v.push([P, N, U, Cc]); } loc.push(id); } const ix = p.getIndices() ? Array.from(p.getIndices().getArray()) : loc.map((_, i) => i); for (let i = 0; i < ix.length; i += 3) { const t = [loc[ix[i]], loc[ix[i + 1]], loc[ix[i + 2]]]; if (t[0] === t[1] || t[1] === t[2] || t[0] === t[2]) continue; if (flip) t.reverse(); B.i.push(...t); } } }
  const surf = []; let lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9], maxd = 0;
  for (const [nm, B] of byMat) {
    const n = B.v.length, P = new Float32Array(n * 3), A = new Float32Array(n * 5); B.v.forEach(([p, q, u, c], i) => { P.set(p, i * 3); A.set([...q, u[0], u[1]], i * 5); for (let k = 0; k < 3; k++) { lo[k] = Math.min(lo[k], p[k]); hi[k] = Math.max(hi[k], p[k]); } V.push(p[0], p[1], p[2], oct(q), u[0], u[1], Math.round(c[0] * 255) * 65536 + Math.round(c[1] * 255) * 256 + Math.round(c[2] * 255), c[3]); });
    const L = dag(new Uint32Array(B.i), P, A, 5), s0 = CL.length / 20; T0 += B.i.length / 3; L.sort((x, y) => y.pe - x.pe || x.depth - y.depth);
    for (const c of L) { const b = C.computeClusterBounds(c.t, P, 3); CL.push(...c.b, ...c.pb, ...c.cb, b.coneAxisX, b.coneAxisY, b.coneAxisZ, b.coneCutoff, c.e, c.pe, nk, c.t.length / 3); for (const v of c.t) K.push(v + nv); nk += c.t.length; maxd = Math.max(maxd, c.depth); }
    surf.push({ mat: nm, first: s0, count: L.length, root: L.filter((c) => c.pe >= 1e9).length, rootTris: L.filter((c) => c.pe >= 1e9).reduce((a, c) => a + c.t.length / 3, 0), tris: B.i.length / 3 }); nv += n;
  }
  models[name] = { surfaces: surf, lo, hi }; console.log(name.padEnd(12), '三角形', T0, '叢集', surf.reduce((a, s) => a + s.count, 0), '層數', maxd + 1, '最粗', surf.reduce((a, s) => a + s.rootTris, 0), '三角形／', surf.reduce((a, s) => a + s.root, 0), '叢集');
}
const Z = (a) => zlib.zstdCompressSync(Buffer.from(new Float32Array(a).buffer), { params: { [zlib.constants.ZSTD_c_compressionLevel]: 19 } }), B = [Z(V), Z(K), Z(CL)];   // 三段各自 zstd 壓縮（Node 22.15 以上），標頭 z＝壓縮後長度
const head = Buffer.from(JSON.stringify({ models, verts: nv, corners: nk, clusters: CL.length / 20, z: B.map((b) => b.length) })), n = Buffer.alloc(4); n.writeUInt32LE(head.length); fs.writeFileSync(out, Buffer.concat([n, head, ...B])); console.log('頂點', nv, '角', nk, '叢集', CL.length / 20, (fs.statSync(out).size / 1e6).toFixed(1), 'MB');
