"""虛擬幾何用的高模岩石（R26）：與 models.py 的 rock()／spire() 同一個外形（同種子，碰撞不變），再雕出岩層、裂縫、風化坑。
python rocks_hi.py <輸出夾> → rock0…3.glb、spire.glb（每顆 8.2 萬三角形）；接著 node tools-src/vgeo/build_vgeo.mjs godot-rift/data/rift/rocks.vg rock0=… """
import sys, json, struct, numpy as np
def sphere(sub):
    t = (1 + 5 ** .5) / 2; V = np.array([(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)], float); V /= np.linalg.norm(V[0])
    F = np.array([(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)])
    for _ in range(sub):
        E = np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1); U, inv = np.unique(E, axis=0, return_inverse=True); M = V[U].sum(1); M /= np.linalg.norm(M, axis=1)[:, None]; n = len(F); a, b, c = (len(V) + inv.ravel()).reshape(3, n); V = np.vstack([V, M])
        F = np.concatenate([np.stack(q, 1) for q in ((F[:, 0], a, c), (F[:, 1], b, a), (F[:, 2], c, b), (a, b, c))])
    return V, F
def noise(P, seed):   # 三維格點雜訊
    r = np.random.default_rng(seed); G = r.uniform(-1, 1, (32, 32, 32)); i = np.floor(P).astype(int); f = P - i; f = f * f * (3 - 2 * f); o = 0
    for x in (0, 1):
        for y in (0, 1):
            for z in (0, 1): o = o + G[(i[:, 0] + x) % 32, (i[:, 1] + y) % 32, (i[:, 2] + z) % 32] * np.where(x, f[:, 0], 1 - f[:, 0]) * np.where(y, f[:, 1], 1 - f[:, 1]) * np.where(z, f[:, 2], 1 - f[:, 2])
    return o
def fbm(P, s, o=4): return sum(noise(P * 2 ** k + k * 7.3, s + k) * .5 ** k for k in range(o))
def normals(V, F): n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); N = np.zeros_like(V); [np.add.at(N, F[:, k], n) for k in range(3)]; return N / (np.linalg.norm(N, axis=1)[:, None] + 1e-12)
def rock(seed, sq, cuts=13, sub=6):
    r = np.random.default_rng(seed); N = [(lambda v: v / np.linalg.norm(v))(r.normal(size=3)) for _ in range(cuts)]; D = r.uniform(.62, .95, cuts); ph = r.uniform(0, 6, 6); d, F = sphere(sub)
    K = np.stack([np.where(d @ n > .05, q / np.maximum(d @ n, 1e-3), 9.) for n, q in zip(N, D)] + [np.full(len(d), 1.05)], 1); k = np.sort(K, 1); edge = k[:, 1] - k[:, 0]; t = k[:, 0]
    V = d * (t * (1 + .035 * np.sin(d[:, 0] * 9 + ph[0]) * np.sin(d[:, 1] * 11 + ph[1]) * np.sin(d[:, 2] * 8 + ph[2])))[:, None] * np.array(sq); n = normals(V, F)
    warp = fbm(V * 2.2, seed + 50, 3); tilt = V[:, 1] + .35 * V[:, 0] + .18 * V[:, 2] + warp * .10; lay = tilt * 7.5; fr = lay - np.floor(lay); hard = np.random.default_rng(seed + 9).uniform(-1, 1, 256)[np.floor(lay).astype(int) % 256]   # 岩層：硬層突出、軟層內凹
    strata = hard * .020 * np.minimum(1, np.minimum(fr, 1 - fr) * 9) - .016 * np.exp(-(np.minimum(fr, 1 - fr) * 16) ** 2)
    c1 = np.abs(noise(V * 2.1 + warp[:, None] * .5, seed + 20)); crack = -.055 * np.exp(-(c1 * 26) ** 2); c2 = np.abs(noise(V * 5.2 + warp[:, None], seed + 21)); crack2 = -.020 * np.exp(-(c2 * 18) ** 2)
    chip = -.05 * np.exp(-(edge * 14) ** 2) * np.clip(fbm(V * 6, seed + 30, 3) + .35, 0, 1)   # 稜角崩缺
    h = strata + crack + crack2 + chip + fbm(V * 9, seed + 40, 4) * .011; V = V + n * h[:, None]; n = normals(V, F)
    ao = np.clip(1 + (strata.clip(None, 0) * 9 + crack * 9 + crack2 * 12 + chip * 3), .25, 1); return V, F, n, ao
def glb(path, V, F, N, ao):
    C = np.stack([np.full(len(V), .6)] * 3 + [ao], 1).astype('<f4'); uv = np.zeros((len(V), 2), '<f4'); B = [V.astype('<f4'), N.astype('<f4'), uv, C, F.astype('<u4').ravel()]; off = 0; bv, ac = [], []
    for q, (b, ty, ct) in enumerate(zip(B, ('VEC3', 'VEC3', 'VEC2', 'VEC4', 'SCALAR'), (5126,) * 4 + (5125,))): bv.append(dict(buffer=0, byteOffset=off, byteLength=b.nbytes, target=34963 if q == 4 else 34962)); a = dict(bufferView=q, componentType=ct, count=len(b), type=ty); q == 0 and a.update(min=b.min(0).tolist(), max=b.max(0).tolist()); ac.append(a); off += b.nbytes
    J = json.dumps(dict(asset=dict(version='2.0'), buffers=[dict(byteLength=off)], bufferViews=bv, accessors=ac, materials=[dict(name='rock')], meshes=[dict(primitives=[dict(attributes=dict(POSITION=0, NORMAL=1, TEXCOORD_0=2, COLOR_0=3), indices=4, material=0)])], nodes=[dict(mesh=0)], scenes=[dict(nodes=[0])], scene=0)).encode(); J += b' ' * (-len(J) % 4); D = b''.join(b.tobytes() for b in B)
    open(path, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(J) + len(D)) + struct.pack('<II', len(J), 0x4E4F534A) + J + struct.pack('<II', len(D), 0x4E4942) + D)
for n, a in [(f'rock{i}', (10 + i, [(1, .75, .9), (1, .55, 1.2), (.8, 1, .8), (1.2, .5, .8)][i])) for i in range(4)] + [('spire', (77, (.85, 3.4, .75), 16))]:
    q = rock(*a); glb(f'{sys.argv[1]}/{n}.glb', *q); print(n, len(q[1]), q[0].min(0).round(2), q[0].max(0).round(2))
