"""艦體結構破壞的資料（build 89）。python build_struct.py <輸出夾> 名稱=模型.glb …

每種船輸出：
  struct.json  每種船的結構格：原點 org、格長 cell（模型座標，機身 +X 左 +Y 上 +Z 前）、occ＝56×32×20 格的實心比例（0～15，一格一個十六進位字，順序 y→x→z）
  <名稱>_guts.glb  內部骨架：水平甲板、橫向隔艙、縱向艙壁、立柱與縱樑，全部在船殼內側。頂點色 R＝耐炸程度（板 0、樑 1）、G＝每塊亂數、B＝離船殼多深（0 貼殼～1 核心）
內部判定：把船殼三角形畫進細格，從外面灌水灌不到的，或逐個零件灌水灌不到的，就是內部（重建艦是很多互相穿插的零件，不能用射線奇偶判定）。"""
import sys, os, json, math, random
import numpy as np, bpy
from mathutils import Vector
from scipy import ndimage as nd
NZ, NX, NY, SUB = 56, 32, 20, 5; R = random.Random(5)
def tris(path):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=path); T = []
    for o in bpy.data.objects:
        if o.type != 'MESH': continue
        me = o.data; me.calc_loop_triangles(); V = np.array([(lambda p: (p.x, p.z, -p.y))(o.matrix_world @ v.co) for v in me.vertices]); I = np.array([t.vertices[:] for t in me.loop_triangles]); T.append(V[I])
    return np.concatenate(T)
def raster(T, org, h, dims):   # 三角形取樣：間距小於半格，保證不漏
    G = np.zeros(dims, bool); L = np.maximum(np.linalg.norm(T[:, 1] - T[:, 0], axis=1), np.maximum(np.linalg.norm(T[:, 2] - T[:, 0], axis=1), np.linalg.norm(T[:, 2] - T[:, 1], axis=1))); n = np.maximum(1, np.ceil(L / (h * .45))).astype(int)
    for k in np.unique(n):
        t = T[n == k]; a, b = np.meshgrid(np.arange(k + 1), np.arange(k + 1)); q = a + b <= k; u, v = a[q] / k, b[q] / k
        for s in range(0, len(t), max(1, 4000000 // len(u))):
            c = t[s:s + max(1, 4000000 // len(u))]; P = c[:, None, 0] + (c[:, None, 1] - c[:, None, 0]) * u[None, :, None] + (c[:, None, 2] - c[:, None, 0]) * v[None, :, None]; i = np.floor((P.reshape(-1, 3) - org) / h).astype(int); G[i[:, 0], i[:, 1], i[:, 2]] = True
    return G
def blocked(S, need=25):   # 每格往 26 個方向看，數有幾個方向會撞到船殼
    n = np.zeros(S.shape, np.int8); X, Y, Z = S.shape
    for d in [(a, b, c) for a in (-1, 0, 1) for b in (-1, 0, 1) for c in (-1, 0, 1) if (a, b, c) != (0, 0, 0)]:
        H = S.copy()
        for k in range(8):   # 倍增位移：128 格內全部掃到
            t = 1 << k; Q = np.zeros_like(H); v = [q * t for q in d]
            if any(abs(q) >= m for q, m in zip(v, S.shape)): break
            sl = lambda q, m: (slice(max(0, -q), m - max(0, q)), slice(max(0, q), m - max(0, -q)))
            (ax, bx), (ay, by), (az, bz) = sl(v[0], X), sl(v[1], Y), sl(v[2], Z); Q[ax, ay, az] = H[bx, by, bz]; H |= Q
        n += H
    return n >= need
def parts_of(T, size):   # 依共用頂點分成獨立零件，只留夠大的
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    _, v = np.unique(np.round(T.reshape(-1, 3), 4), axis=0, return_inverse=True); v = v.reshape(-1, 3); n = v.max() + 1; e = np.concatenate([v[:, [0, 1]], v[:, [1, 2]]]); lab = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(n, n)), directed=False)[1][v[:, 0]]; o = np.argsort(lab, kind='stable'); out = []
    for g in np.split(o, np.where(np.diff(lab[o]))[0] + 1):
        t = T[g]; w = np.sort(t.reshape(-1, 3).max(0) - t.reshape(-1, 3).min(0))
        if w[2] > size and w[1] > size * .3: out.append(t)
    return out
def rects(M):   # 貪婪合併：True 格合成矩形
    M = M.copy(); out = []
    for a in range(M.shape[0]):
        b = 0
        while b < M.shape[1]:
            if not M[a, b]: b += 1; continue
            e = b
            while e < M.shape[1] and M[a, e]: e += 1
            f = a
            while f < M.shape[0] and M[f, b:e].all(): M[f, b:e] = False; f += 1
            out.append((a, b, f, e)); b = e
    return out
def build(name, path, out):
    T = tris(path); lo, hi = T.reshape(-1, 3).min(0), T.reshape(-1, 3).max(0); c = max((hi[2] - lo[2]) / (NZ - 4), (hi[0] - lo[0]) / (NX - 4), (hi[1] - lo[1]) / (NY - 4)); N = np.array([NX, NY, NZ]); org = (lo + hi) / 2 - N * c / 2; h = c / SUB; D = N * SUB
    shell = raster(T, org, h, tuple(D)); shut = nd.binary_closing(shell, iterations=1) | shell; lab = nd.label(~shut)[0]; solid = lab != lab[0, 0, 0]
    six = np.zeros_like(solid)   # 逐個零件灌水：零件之間的空隙不會被當成船艙
    for t in parts_of(T, h * 9):
        a = np.maximum(np.floor((t.reshape(-1, 3).min(0) - org) / h).astype(int) - 2, 0); b = np.minimum(np.floor((t.reshape(-1, 3).max(0) - org) / h).astype(int) + 3, D); q = raster(t, org + a * h, h, tuple(b - a)); q = nd.binary_closing(np.pad(q, 2), iterations=1)[2:-2, 2:-2, 2:-2] | q; z = np.pad(q, 1); g = nd.label(~z)[0]; full = (g != g[0, 0, 0])[1:-1, 1:-1, 1:-1]
        if full.sum() < q.sum() * 1.25: full = full | nd.binary_opening(blocked(q, 25) & ~q, iterations=2)   # 有開口的零件：看是不是幾乎被自己包住
        six[a[0]:b[0], a[1]:b[1], a[2]:b[2]] |= full
    solid = shell | six
    inside = solid & ~shell; dep = nd.distance_transform_edt(solid)
    occ = solid.reshape(NX, SUB, NY, SUB, NZ, SUB).mean((1, 3, 5)); V, F, C = [], [], []
    def quad(p, col, dp):
        b = len(V); V.extend(p); F.append((b, b + 1, b + 2, b + 3)); C.extend([(*col, min(1., d)) for d in dp])
    P = lambda x, y, z: (org[0] + x * h, org[1] + y * h, org[2] + z * h); core = dep > (2.4 if solid.sum() > 250000 else 1.6); mx = dep.max()   # 只看離外面多遠，不管內部有沒有別的零件
    dd = lambda x, y, z: float(dep[min(x, D[0] - 1), min(y, D[1] - 1), min(z, D[2] - 1)] / mx)
    Dk, Bh, Wl = (8, 10, 11) if solid.sum() > 250000 else (4, 9, 8)   # build 93：艙室細節改由著色器的假艙室提供，真的甲板抽掉一半
    def cut(M, step):   # 分段：板子不要整條船一片，炸開時才會一塊一塊缺
        out = []
        for a, b, e, f in rects(M):
            for i in range(a, e, step[0]):
                for j in range(b, f, step[1]):
                    q = (i, j, min(e, i + step[0]), min(f, j + step[1]))
                    if (q[2] - q[0]) * (q[3] - q[1]) >= 6 and min(q[2] - q[0], q[3] - q[1]) >= 2: out.append(q)   # 太碎的小片不要
        return out
    for y in range(1, D[1], Dk):   # 甲板
        for x0, z0, x1, z1 in cut(core[:, y, :], (15, 20)): quad([P(x0, y, z0), P(x0, y, z1), P(x1, y, z1), P(x1, y, z0)], (0., R.random()), [dd(x0, y, z0), dd(x0, y, z1), dd(x1, y, z1), dd(x1, y, z0)])
    for z in range(2, D[2], Bh):   # 橫向隔艙
        for x0, y0, x1, y1 in cut(core[:, :, z], (13, 12)):
            if R.random() < .86: quad([P(x0, y0, z), P(x1, y0, z), P(x1, y1, z), P(x0, y1, z)], (.15, R.random()), [dd(x0, y0, z), dd(x1, y0, z), dd(x1, y1, z), dd(x0, y1, z)])
    for x in range(D[0] // 2 % Wl, D[0], Wl):   # 縱向艙壁
        for y0, z0, y1, z1 in cut(core[x, :, :], (8, 18)):
            if R.random() < .55: quad([P(x, y0, z0), P(x, y1, z0), P(x, y1, z1), P(x, y0, z1)], (.1, R.random()), [dd(x, y0, z0), dd(x, y1, z0), dd(x, y1, z1), dd(x, y0, z1)])
    def beam(p, q, w):   # 四面細樑
        p, q = np.array(p), np.array(q); d = q - p; d = d / np.linalg.norm(d); a = np.cross(d, [0, 1, 0] if abs(d[1]) < .9 else [1, 0, 0]); a /= np.linalg.norm(a); e = np.cross(d, a); K = [a * w + e * w, -a * w + e * w, -a * w - e * w, a * w - e * w]; r = R.random(); i = np.clip(((p + q) / 2 - org) / h, 0, D - 1).astype(int); g = float(dep[tuple(i)] / mx)
        for j in range(4): quad([tuple(p + K[j]), tuple(q + K[j]), tuple(q + K[(j + 1) % 4]), tuple(p + K[(j + 1) % 4])], (.75 + .25 * r, r), [g] * 4)
    bw = h * .14
    for x in range(D[0] // 2 % Wl, D[0], Wl):   # 立柱與縱樑
        for z in range(2, D[2], Bh * 2):
            for a, b in runs(core[x, :, z]): beam(P(x, a, z), P(x, b, z), bw)
        for y in range(1, D[1], Dk * 2):
            for a, b in runs(core[x, y, :]):
                for s in range(a, b, 24): beam(P(x, y, s), P(x, y, min(b, s + 24)), bw * 1.2)
    edge = core & ~nd.binary_erosion(core)   # 船肋：貼著船殼內側的橫向肋骨
    for z in range(2 + Bh // 2, D[2], Bh):
        E = edge[:, :, z]
        for x in range(D[0]):
            for a, b in runs(E[x]):
                if b - a >= 4: beam(P(x, a, z), P(x, b, z), bw * .9)
        for y in range(D[1]):
            for a, b in runs(E[:, y]):
                if b - a >= 4: beam(P(a, y, z), P(b, y, z), bw * .9)
    bpy.ops.wm.read_factory_settings(use_empty=True); me = bpy.data.meshes.new('guts'); me.from_pydata([(p[0], -p[2], p[1]) for p in V], [], F); col = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT'); col.data.foreach_set('color', np.array([(a, b, d, 1) for a, b, d in C]).reshape(-1)); m = bpy.data.materials.new('guts'); m.use_nodes = True; me.materials.append(m); o = bpy.data.objects.new('Guts', me); bpy.context.scene.collection.objects.link(o)
    bpy.ops.export_scene.gltf(filepath=f'{out}/{name}_guts.glb', export_format='GLB', export_yup=True, export_vertex_color='ACTIVE', export_animations=False, export_normals=True)
    s = ''.join('%x' % int(round(v * 15)) for v in occ.transpose(1, 0, 2).reshape(-1)); print(name, '格長', round(c, 4), '實心格', int((occ > .4).sum()), '內部佔比', round(float(inside.sum() / solid.sum()), 2), '骨架三角形', len(F) * 2, '細格', int(solid.sum()))
    return dict(org=[round(float(v), 4) for v in org], cell=round(float(c), 5), len=round(float(hi[2] - lo[2]), 4), occ=s)
def runs(v):
    d = np.diff(np.concatenate([[0], v.astype(int), [0]])); return list(zip(np.where(d == 1)[0], np.where(d == -1)[0]))
out = sys.argv[1]; J = {}
for a in sys.argv[2:]: n, p = a.split('='); J[n] = build(n, p, out)
json.dump(J, open(out + '/struct.json', 'w'), separators=(',', ':'))
