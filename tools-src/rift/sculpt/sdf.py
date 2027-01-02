"""距離場雕刻（第三輪 T1）：把基本形（膠囊、球、箱、環、重複窗洞）融合或挖掉，取出表面，再依材質刻細節，輸出給虛擬幾何用的 GLB。
頂點色：r＝材質編號/16、g＝自發光、b＝亂數明暗；a＝遮蔽（直接從距離場量出來）。需要 numpy、numba、scikit-image。"""
import sys, os, numpy as np, numba as nb
from skimage.measure import marching_cubes
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
_a = sys.argv; sys.argv = ['x', '/dev/null'][:1] + ['/tmp']
def _noise_mod():
    src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'rocks_hi.py')).read().split("for n, a in [(f'rock{i}'")[0]; g = {}; exec(compile(src, 'rocks_hi', 'exec'), g); return g
_g = _noise_mod(); sys.argv = _a; noise, fbm, glb_ = _g['noise'], _g['fbm'], _g['glb']
ROCK, STONE, METAL, GOLD, GLOW, BONE, FLESH, SAC, BARK, RUST, CRYS = range(11)
CAP, SPH, BOX, TOR, GRID, CYL = range(6)
class Scene:
    def __init__(s): s.P = []
    def add(s, ty, c, R, prm, mat, k=.0, sub=0, bound=1e9, g=0.):
        q = np.zeros(28); q[0], q[1], q[2], q[3] = ty, sub, max(k, 1e-4), mat; q[4:7] = c; q[7:16] = np.asarray(R, float).ravel(); q[16:16 + len(prm)] = prm; q[26] = bound; q[27] = g; s.P.append(q); return s
    def cap(s, a, b, ra, rb, mat, k=.3, sub=0, g=0.): a, b = np.array(a, float), np.array(b, float); d = b - a; return s.add(CAP, (a + b) / 2, np.eye(3), [*a, *b, ra, rb], mat, k, sub, np.linalg.norm(d) / 2 + max(ra, rb), g)
    def path(s, P, r, mat, k=.3, sub=0, g=0.): P = np.array(P, float); r = np.broadcast_to(r, len(P)); [s.cap(P[i], P[i + 1], r[i], r[i + 1], mat, k, sub, g) for i in range(len(P) - 1)]; return s
    def sph(s, c, r, mat, k=.3, sub=0, g=0., R=np.eye(3)): r = np.broadcast_to(np.array(r, float), 3); return s.add(SPH, c, R, [*r], mat, k, sub, r.max(), g)
    def box(s, c, h, mat, R=np.eye(3), rnd=.05, k=.0, sub=0, g=0.): return s.add(BOX, c, R, [*h, rnd], mat, k, sub, np.linalg.norm(h) + rnd, g)
    def tor(s, c, R, r, mat, Rm=np.eye(3), k=.0, sub=0, g=0.): return s.add(TOR, c, Rm, [R, r], mat, k, sub, R + r, g)   # 環面在區域 XY 平面
    def grid(s, c, h, per, cell, mat, R=np.eye(3), sub=1): return s.add(GRID, c, R, [*h, *per, *cell], mat, 0, sub, np.linalg.norm(h), 0)   # 範圍 h 內每隔 per 一個半尺寸 cell 的箱子
    def cyl(s, c, r, h, mat, R=np.eye(3), rnd=.05, k=.0, sub=0, g=0.): return s.add(CYL, c, R, [r, h, rnd], mat, k, sub, np.hypot(r, h) + rnd, g)   # 軸＝區域 Y
    def arr(s): return np.array(s.P)
@nb.njit(fastmath=True, cache=True)
def _box(x, y, z, a, b, c, r):
    x = abs(x) - a + r; y = abs(y) - b + r; z = abs(z) - c + r; return np.sqrt(max(x, 0.) ** 2 + max(y, 0.) ** 2 + max(z, 0.) ** 2) + min(max(x, max(y, z)), 0.) - r
@nb.njit(fastmath=True, cache=True)
def ev(P, x, y, z):
    d = 1e9; m = 0; gl = 0.
    for i in range(P.shape[0]):
        q = P[i]; dx = x - q[4]; dy = y - q[5]; dz = z - q[6]; far = np.sqrt(dx * dx + dy * dy + dz * dz) - q[26]
        if q[1] == 0 and far > d + q[2] * 2: continue
        if q[1] == 1 and far > -d + q[2] * 2 and far > 0: continue
        t = q[0]
        if t == 0:
            ax, ay, az = x - q[16], y - q[17], z - q[18]; bx, by, bz = q[19] - q[16], q[20] - q[17], q[21] - q[18]; h = (ax * bx + ay * by + az * bz) / (bx * bx + by * by + bz * bz + 1e-12); h = min(1., max(0., h)); e = np.sqrt((ax - bx * h) ** 2 + (ay - by * h) ** 2 + (az - bz * h) ** 2) - (q[22] + (q[23] - q[22]) * h)
        else:
            lx = q[7] * dx + q[10] * dy + q[13] * dz; ly = q[8] * dx + q[11] * dy + q[14] * dz; lz = q[9] * dx + q[12] * dy + q[15] * dz
            if t == 1: u = np.sqrt((lx / q[16]) ** 2 + (ly / q[17]) ** 2 + (lz / q[18]) ** 2); w = np.sqrt((lx / q[16] ** 2) ** 2 + (ly / q[17] ** 2) ** 2 + (lz / q[18] ** 2) ** 2); e = u * (u - 1) / (w + 1e-9)
            elif t == 2: e = _box(lx, ly, lz, q[16], q[17], q[18], q[19])
            elif t == 3: u = np.sqrt(lx * lx + ly * ly) - q[16]; e = np.sqrt(u * u + lz * lz) - q[17]
            elif t == 4:
                o = _box(lx, ly, lz, q[16], q[17], q[18], 0.); a = lx - q[19] * np.round(lx / q[19]) if q[19] > 0 else lx; b = ly - q[20] * np.round(ly / q[20]) if q[20] > 0 else ly; c = lz - q[21] * np.round(lz / q[21]) if q[21] > 0 else lz; e = max(o, _box(a, b, c, q[22], q[23], q[24], 0.))
            else: a = np.sqrt(lx * lx + lz * lz) - q[16] + q[18]; b = abs(ly) - q[17] + q[18]; e = min(max(a, b), 0.) + np.sqrt(max(a, 0.) ** 2 + max(b, 0.) ** 2) - q[18]
        k = q[2]
        if q[1] == 0:
            h = max(k - abs(d - e), 0.) / k
            if e < d: m = int(q[3]); gl = q[27]
            d = min(d, e) - h * h * k * .25
        else:
            h = max(k - abs(d + e), 0.) / k
            if -e > d and q[3] >= 0: m = int(q[3]); gl = q[27]
            d = max(d, -e) + h * h * k * .25
    return d, m, gl
@nb.njit(parallel=True, fastmath=True, cache=True)
def coarse(P, lo, h, n):
    o = np.empty(n, np.float32)
    for i in nb.prange(n[0]):
        for j in range(n[1]):
            for k in range(n[2]): o[i, j, k] = ev(P, lo[0] + i * h, lo[1] + j * h, lo[2] + k * h)[0]
    return o
@nb.njit(parallel=True, fastmath=True, cache=True)
def fine(P, C, lo, h, B, n, N):   # 只在粗格距離小於一格對角線的區塊細算，其餘填正負號
    o = np.empty(N, np.float32)
    for i in nb.prange(N[0]):
        for j in range(N[1]):
            for k in range(N[2]):
                c = C[min((i + B // 2) // B, n[0] - 1), min((j + B // 2) // B, n[1] - 1), min((k + B // 2) // B, n[2] - 1)]
                o[i, j, k] = ev(P, lo[0] + i * h, lo[1] + j * h, lo[2] + k * h)[0] if abs(c) < h * B * 2.2 else c
    return o
@nb.njit(parallel=True, fastmath=True, cache=True)
def probe(P, V, N):   # 每個頂點：材質、自發光、遮蔽
    m = np.empty(len(V), np.int32); g = np.empty(len(V)); a = np.empty(len(V))
    for i in nb.prange(len(V)):
        _, m[i], g[i] = ev(P, V[i, 0], V[i, 1], V[i, 2]); s = 0.; w = 0.
        for t in (.25, .7, 1.8, 4.5): d = ev(P, V[i, 0] + N[i, 0] * t, V[i, 1] + N[i, 1] * t, V[i, 2] + N[i, 2] * t)[0]; s += min(1., max(0., d / t)); w += 1
        a[i] = s / w
    return m, g, a
def normals(V, F): n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); N = np.stack([sum(np.bincount(F[:, k], n[:, j], len(V)) for k in range(3)) for j in range(3)], 1); return N / (np.linalg.norm(N, axis=1)[:, None] + 1e-12)
def detail(V, N, M, seed):   # 依材質刻出小尺度：岩層、裂縫、崩角、骨孔、樹皮溝、甲殼節
    h = np.zeros(len(V)); rng = np.random.default_rng(seed)
    def on(*m): return np.isin(M, m)
    i = on(ROCK)
    if i.any():
        p = V[i]; w = fbm(p * .12, seed, 3); L = (p[:, 1] + .22 * p[:, 0] + .1 * p[:, 2] + w * 2.2) * .55; f = L - np.floor(L); hd = rng.uniform(-1, 1, 512)[np.floor(L).astype(int) % 512]
        c = np.abs(noise(p * .17 + w[:, None] * .5, seed + 2)); c2 = np.abs(noise(p * .55 + w[:, None], seed + 3)); side = np.clip(1.2 - np.abs(N[i][:, 1]) * 1.2, 0, 1)
        h[i] = side * (hd * .34 * np.minimum(1, np.minimum(f, 1 - f) * 7) - .22 * np.exp(-(np.minimum(f, 1 - f) * 12) ** 2)) - .55 * np.exp(-(c * 20) ** 2) - .20 * np.exp(-(c2 * 15) ** 2) + fbm(p * .6, seed + 4, 4) * .28 + fbm(p * 2.6, seed + 5, 2) * .05
    i = on(STONE)
    if i.any(): p = V[i]; c = np.abs(noise(p * .22, seed + 6)); k = np.clip(fbm(p * .33, seed + 7, 4) * 2.4 - .55, 0, 1); h[i] = -.16 * np.exp(-(c * 26) ** 2) - .26 * k + fbm(p * 2.2, seed + 8, 3) * .035
    i = on(BONE)
    if i.any(): p = V[i]; h[i] = fbm(p * .5, seed + 9, 4) * .16 - .10 * np.exp(-(np.abs(noise(p * np.array([1.3, .35, 1.3]), seed + 10)) * 14) ** 2) - .09 * np.clip(noise(p * 2.4, seed + 11) - .35, 0, 1)
    i = on(FLESH)
    if i.any(): p = V[i]; w = fbm(p * .3, seed + 12, 3); a = (p[:, 1] * .9 + w * 2.0); f = a - np.floor(a); h[i] = .22 * np.sin(f * np.pi) ** .6 - .12 + fbm(p * 1.4, seed + 13, 3) * .11
    i = on(SAC)
    if i.any(): h[i] = fbm(V[i] * 1.1, seed + 14, 2) * .06
    i = on(BARK)
    if i.any(): p = V[i]; w = fbm(p * .25, seed + 15, 3); r = np.abs(noise(np.stack([p[:, 0] * 1.05 + w, p[:, 1] * .16, p[:, 2] * 1.05 + w], 1), seed + 16)); r2 = np.abs(noise(np.stack([p[:, 0] * 2.6, p[:, 1] * .42, p[:, 2] * 2.6], 1), seed + 17)); h[i] = np.minimum(r * 1.5, .45) * .55 + np.minimum(r2, .35) * .22 - .24 + fbm(p * 1.8, seed + 18, 2) * .05
    i = on(METAL, GOLD, RUST)
    if i.any(): p = V[i]; h[i] = fbm(p * .35, seed + 19, 3) * .07 - .10 * np.clip(fbm(p * .6, seed + 20, 3) * 2 - .7, 0, 1)
    return h
def build(name, S, lo, hi, h, seed, out, tris=170000, warp=.0, amp=1., cut=None):
    import time, fast_simplification as fs; t = time.time(); P = S.arr(); lo = np.array(lo, float); hi = np.array(hi, float); B = 6; N = np.ceil((hi - lo) / h).astype(int) // B * B + B + 1; n = (N - 1) // B + 1
    C = coarse(P, lo, h * B, tuple(n)); D = fine(P, C, lo, h, B, tuple(n), tuple(N)); D[:, 0, :] = np.maximum(D[:, 0, :], .01)
    for a in (0, 2): sl = [slice(None)] * 3; sl[a] = 0; D[tuple(sl)] = np.maximum(D[tuple(sl)], .01); sl[a] = -1; D[tuple(sl)] = np.maximum(D[tuple(sl)], .01)
    V, F, _, _ = marching_cubes(D, 0, spacing=(h,) * 3); V = V + lo; F = F[:, ::-1]; nn = normals(V, F); d0 = ev(P, *(V[F[0, 0]] + nn[F[0, 0]] * h)); F = F if d0[0] > 0 else F[:, ::-1]
    V = V.astype(np.float64); W = normals(V, F); M, g, ao = probe(P, V, W); dh = detail(V, W, M, seed) * amp; V2 = V + W * dh[:, None]
    if warp: V2 += np.stack([fbm(V * .09, seed + 30 + a, 3) for a in range(3)], 1) * warp
    a2, f2 = (V2, F) if len(F) <= tris else fs.simplify(V2.astype(np.float32), F.astype(np.int32), target_count=tris, agg=5, lossless=False)
    a2 = np.asarray(a2, np.float64); f2 = np.asarray(f2); from scipy.spatial import cKDTree; _, ix = cKDTree(V2).query(a2, workers=-1); M, g, ao, dh = M[ix], g[ix], ao[ix], dh[ix]; nn = normals(a2, f2)
    cav = np.clip(1 + np.minimum(dh, 0) * 2.2, .35, 1); write(f'{out}/{name}.glb', a2, f2, nn, M, g, np.clip(ao * 1.15, .18, 1) * cav, seed); print(f'{name:10s} 格 {N} 三角 {len(F)} → {len(f2)}  範圍 {a2.min(0).round(1)} {a2.max(0).round(1)}  {time.time() - t:.0f} 秒', flush=True)
def write(path, V, F, N, M, g, ao, seed):
    b = np.clip(.5 + .5 * noise(V * .15, seed + 40), 0, 1); col = np.stack([(M + .5) / 16, np.clip(g, 0, 1), b, ao], 1); orig = np.stack
    import json, struct; C = col.astype('<f4'); uv = np.zeros((len(V), 2), '<f4'); B = [V.astype('<f4'), N.astype('<f4'), uv, C, F.astype('<u4').ravel()]; off = 0; bv, ac = [], []
    for q, (x, ty, ct) in enumerate(zip(B, ('VEC3', 'VEC3', 'VEC2', 'VEC4', 'SCALAR'), (5126,) * 4 + (5125,))): bv.append(dict(buffer=0, byteOffset=off, byteLength=x.nbytes, target=34963 if q == 4 else 34962)); a = dict(bufferView=q, componentType=ct, count=len(x), type=ty); q == 0 and a.update(min=x.min(0).tolist(), max=x.max(0).tolist()); ac.append(a); off += x.nbytes
    J = json.dumps(dict(asset=dict(version='2.0'), buffers=[dict(byteLength=off)], bufferViews=bv, accessors=ac, materials=[dict(name='land')], meshes=[dict(primitives=[dict(attributes=dict(POSITION=0, NORMAL=1, TEXCOORD_0=2, COLOR_0=3), indices=4, material=0)])], nodes=[dict(mesh=0)], scenes=[dict(nodes=[0])], scene=0)).encode(); J += b' ' * (-len(J) % 4); D = b''.join(x.tobytes() for x in B)
    open(path, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(J) + len(D)) + struct.pack('<II', len(J), 0x4E4F534A) + J + struct.pack('<II', len(D), 0x4E4942) + D)
def rot(ax, deg): a = np.radians(deg); c, s = np.cos(a), np.sin(a); return np.array({'x': [[1, 0, 0], [0, c, -s], [0, s, c]], 'y': [[c, 0, s], [0, 1, 0], [-s, 0, c]], 'z': [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[ax])
