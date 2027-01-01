"""工事預先碎裂（R32）：把 rift.bin 的牆、路障、哨塔、工字樑、殘骸切成互相咬合的碎塊。
混凝土用 Voronoi 切，斷面與裂縫線用同一個扭曲場推成參差（相鄰兩塊用同一個函數，所以完全吻合），內部穿鋼筋；鋼構沿桿件切段。
座標沿用 rift.bin 的正規化單位（遊戲裡乘 rift_scale），貼圖才接得上。
用法：python fracture.py <godot-rift/data/rift>　→ frag.bin（JSON 標頭＋zlib 壓縮的 float32／int32）"""
import sys, json, struct, zlib, numpy as np
from scipy.spatial import ConvexHull, cKDTree
D = sys.argv[1]; raw = open(D + '/rift.bin', 'rb').read(); hl, vl, il = struct.unpack('<III', raw[4:16]); J = json.loads(raw[16:16 + hl]); VB, IB = raw[16 + hl:16 + hl + vl], raw[16 + hl + vl:]; SC = json.load(open(D + '/rift_scale.json')); rng = np.random.default_rng(32)
def load(n):   # → 公尺座標、屬性、三角形（外向逆時針）
    q = next(m for m in J['models'] if m['name'] == n)['lods'][0]; r = np.frombuffer(VB, dtype=[('p', '<i2', 3), ('n', 'i1', 3), ('z', 'u1'), ('a', 'u1', 6)], count=q['v'], offset=q['v0'] * 16); I = np.frombuffer(IB, '<u2', q['i'], q['i0'] * 2).reshape(-1, 3)
    return r['p'] * (J['scale'] / 32767) * SC[n], r['a'][:, :3].astype(float), I
def comps(P, I):   # 依共用頂點分成一個個構件
    _, w = np.unique(np.round(P, 3), axis=0, return_inverse=True); w = w.ravel(); par = np.arange(w.max() + 1)
    def f(a):
        while par[a] != a: par[a] = par[par[a]]; a = par[a]
        return a
    for t in w[I]: a, b, c = map(f, t); par[b] = a; par[f(c)] = a
    r = np.array([f(x) for x in w[I[:, 0]]]); return [I[r == k] for k in np.unique(r)]
def hull(P): h = ConvexHull(P, qhull_options='QJ'); c = P[h.vertices].mean(0); o = []; [o.append((t if np.cross(t[1] - t[0], t[2] - t[0]) @ (t.mean(0) - c) > 0 else t[::-1], 0)) for t in (P[s] for s in h.simplices)]; return o
def clip(part, n, d):   # 保留 n·x ≤ d；切口補成斷面（標記 1）
    out, cap = [], []
    for F, tag in part:
        s = F @ n - d
        if (s <= 1e-7).all(): out.append((F, tag)); continue
        if (s > -1e-7).all(): continue
        q = []
        for i in range(len(F)):
            j = (i + 1) % len(F)
            if s[i] <= 0: q.append(F[i])
            if s[i] * s[j] < 0: x = F[i] + (F[j] - F[i]) * s[i] / (s[i] - s[j]); q.append(x); cap.append(x)
        if len(q) > 2: out.append((np.array(q), tag))
    if len(cap) > 2 and out:
        C = np.array(cap); c = C.mean(0); u = np.cross(n, [0, 0, 1.] if abs(n[2]) < .9 else [1., 0, 0]); u /= np.linalg.norm(u); v = np.cross(n, u); C = C[np.argsort(np.arctan2((C - c) @ v, (C - c) @ u))]; C = C[np.linalg.norm(C - np.roll(C, 1, 0), axis=1) > 1e-4]
        if len(C) > 2: out.append((C, 1))
    return out
def grid3(P, seed):
    G = np.random.default_rng(seed).uniform(-1, 1, (24, 24, 24, 3)); i = np.floor(P).astype(int); f = P - i; f = f * f * (3 - 2 * f); o = 0
    for x in (0, 1):
        for y in (0, 1):
            for z in (0, 1): o = o + G[(i[:, 0] + x) % 24, (i[:, 1] + y) % 24, (i[:, 2] + z) % 24] * (np.where(x, f[:, 0], 1 - f[:, 0]) * np.where(y, f[:, 1], 1 - f[:, 1]) * np.where(z, f[:, 2], 1 - f[:, 2]))[:, None]
    return o
def warp(P, pl, k):   # 扭曲場；靠近構件外表面時去掉法線方向的分量，外牆保持平整，只有裂縫線變參差
    w = (grid3(P * 3.1 + 5, 1) * .075 + grid3(P * 8.3, 2) * .034 + grid3(P * 19., 3) * .012) * k
    for _ in range(6):
        for n, d in pl: t = np.clip((d - P @ n) / .07, 0, 1); w -= np.outer((w @ n) * (1 - t), n)
    P = P + w
    for _ in range(4):
        for n, d in pl: P = P - np.outer(np.maximum(P @ n - d, 0), n)   # 不可凸出原本的外表面
    return P
def subdiv(T, tag, e):   # 長邊對切到夠細
    out = []; q = [(t, g) for t, g in zip(T, tag)]
    while q:
        t, g = q.pop(); l = [np.linalg.norm(t[(i + 1) % 3] - t[i]) for i in range(3)]; i = int(np.argmax(l))
        if l[i] < e: out.append((t, g)); continue
        m = (t[i] + t[(i + 1) % 3]) / 2; a, b, c = t[i], t[(i + 1) % 3], t[(i + 2) % 3]; q += [(np.array([a, m, c]), g), (np.array([m, b, c]), g)]
    return out
def tube(P, r=.011, k=5):
    P = np.array(P); T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]; a = np.linspace(0, 2 * np.pi, k, endpoint=False); R = []
    for p, t in zip(P, T): u = np.cross(t, [.3, .2, .93]); u /= np.linalg.norm(u); v = np.cross(t, u); R.append(p + r * (np.outer(np.cos(a), u) + np.outer(np.sin(a), v)))
    F = []
    for i in range(len(P) - 1):
        for j in range(k): x, y = R[i][j], R[i][(j + 1) % k]; z, w = R[i + 1][(j + 1) % k], R[i + 1][j]; F += [[x, y, z], [x, z, w]]
    for q, s in ((R[0], 1), (R[-1], -1)): F += [[q.mean(0), q[(j + (1 if s < 0 else 0)) % k], q[(j + (0 if s < 0 else 1)) % k]] for j in range(k)]
    return F, [P[min(i // (2 * k), len(P) - 1)] for i in range(len(F))]
def flat(tri, tg, pl):   # 外表面一律用原本平面的法線，微小的不平整才不會看起來像皺紙
    fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]); fn /= np.linalg.norm(fn, axis=1)[:, None] + 1e-12
    if pl:
        N = np.array([n for n, _ in pl]); D_ = np.array([d for _, d in pl]); c = tri.mean(1); cost = np.abs(c @ N.T - D_) + .05 * (1 - fn @ N.T); b = cost.argmin(1); o = tg == 0; fn[o] = N[b[o]]
    return fn
def build(name, steel, seeds_of, edge, k, bars=None):
    P, A, I = load(name); pieces = {}; S = SC[name]
    for ci, c in enumerate(comps(P, I)):
        V = P[np.unique(c)]; at = A[c[0, 0]]; cells, curved = seeds_of(ci, V)
        if name == 'wall' and len(np.unique(np.round(V, 3), axis=0)) > 30:   # 原本就外露的鋼筋：整根跟著最近的那塊，不切
            e = pieces.setdefault(f"{cells[0]}_{np.linalg.norm(cells[1] - V[V[:, 1].argmin()], axis=1).argmin()}", dict(tri=[], tag=[], at=[], h=[], fn=[])); e['fn'].append(flat(P[c], np.zeros(len(c)), [])); e['tri'].append(P[c]); e['tag'].append(np.zeros(len(c))); e['at'] += [at] * len(c); continue
        if curved:   # 彎曲桿件：沿高度切段、各段取外殼
            lo, hi = V[:, 1].min(), V[:, 1].max(); parts = []
            for a, b in zip(np.linspace(lo, hi, cells + 1)[:-1], np.linspace(lo, hi, cells + 1)[1:]):
                pts = [x for t in P[c] for x in np.concatenate([F for F, g in clip(clip([(t, 0)], np.array([0, 1., 0]), b), np.array([0, -1., 0]), -a)] or [np.zeros((0, 3))])]
                h = hull(np.array(pts)); parts.append((f'c{ci}_{a:.2f}', [(F, 1 if min(abs(F[:, 1] - a).max(), abs(F[:, 1] - b).max()) < 1e-3 and lo + 1e-3 < F[:, 1].mean() < hi - 1e-3 else 0) for F, _ in h]))
            pl = []
        else:
            h = hull(V); pl = []
            tn = np.cross(P[c[:, 1]] - P[c[:, 0]], P[c[:, 2]] - P[c[:, 0]]); ar = np.linalg.norm(tn, axis=1); cc = V.mean(0)   # 平面取自原模型的面（外殼運算會有抖動的假平面）
            for i in np.argsort(-ar):
                if ar[i] < 1e-5: continue
                n = tn[i] / ar[i]; m0 = P[c[i]].mean(0); n = n if n @ (m0 - cc) > 0 else -n; any(n @ m > .97 and abs(m0 @ m - d) < .02 for m, d in pl) or pl.append((n, n @ m0))
            key, C = cells; parts = []
            for i, s in enumerate(C):
                q = h
                for j, t in enumerate(C):
                    if i != j and q: n = t - s; l = np.linalg.norm(n); n = n / l; q = clip(q, n, n @ (s + t) / 2)
                if q: parts.append((f'{key}_{i}', q))
        for key, q in parts:
            T, g = [], []
            for F, tag in q: T += [np.array([F[0], F[i], F[i + 1]]) for i in range(1, len(F) - 1)]; g += [tag] * (len(F) - 2)
            T = [(t, x) for t, x in zip(T, g) if np.linalg.norm(np.cross(t[1] - t[0], t[2] - t[0])) > 1e-7]
            if not T: continue
            Q = subdiv([t for t, _ in T], [x for _, x in T], edge); tri = warp(np.array([t for t, _ in Q]).reshape(-1, 3), pl, k).reshape(-1, 3, 3); tg = np.array([x for _, x in Q]); e = pieces.setdefault(key, dict(tri=[], tag=[], at=[], h=[], fn=[])); e['fn'].append(flat(tri, tg, pl)); e['tri'].append(tri); e['tag'].append(tg); e['at'] += [at] * len(tri); e['h'].append(np.concatenate([F for F, _ in q]))
    L = []
    for key, e in pieces.items():
        if not e['h']: continue
        tri = np.concatenate(e['tri']); tg = np.concatenate(e['tag']); at = np.array(e['at']); H = np.concatenate(e['h'])
        if np.ptp(H, 0).max() < .05: continue
        L.append([tri, tg, at, H, e['h'], np.concatenate(e['fn'])])
    if bars is not None:   # 鋼筋：穿過整面牆的格子；屬於某塊的那段往鄰塊裡多伸一截，斷開後就露出來
        cen = [q[3].mean(0) for q in L]; hs = []
        for q in L: hs.append([ConvexHull(h, qhull_options='QJ').equations for h in q[4]])
        ins = lambda i, x: any((h @ np.append(x, 1) < -.012).all() for h in hs[i])
        for a, b in bars:
            n = int(np.linalg.norm(b - a) / .05); X = [a + (b - a) * t for t in np.linspace(0, 1, n + 1)]; own = [next((i for i in range(len(L)) if ins(i, x)), -1) for x in X]; s = 0
            while s < len(X):
                if own[s] < 0: s += 1; continue
                e = s
                while e + 1 < len(X) and own[e + 1] == own[s]: e += 1
                i = own[s]; A_, B_ = s, e; u = (b - a) / np.linalg.norm(b - a); pts = X[s:e + 1]; r = rng.normal(size=3); r -= u * (r @ u); r /= np.linalg.norm(r)
                if s > 0 and own[s - 1] >= 0: m = int(rng.integers(2, 6)); pts = [X[max(0, s - j)] + r * .004 * j * j for j in range(m, 0, -1)] + pts
                if e + 1 < len(X) and own[e + 1] >= 0: m = int(rng.integers(2, 6)); pts = pts + [X[min(len(X) - 1, e + j)] + r * .004 * j * j for j in range(1, m + 1)]
                if len(pts) > 2: F, _ = tube(pts[:3] + pts[3:-3:4] + pts[-3:] if len(pts) > 8 else pts, k=4); L[i][0] = np.concatenate([L[i][0], np.array(F)]); L[i][1] = np.concatenate([L[i][1], np.full(len(F), 2)]); L[i][2] = np.concatenate([L[i][2], np.zeros((len(F), 3))])
                s = e + 1
    O = []
    for tri, tg, at, H, _, f0 in L:
        fn = flat(tri, tg, []); fn[:len(f0)] = f0; V, N, C, Ix = [], [], [], []; rd = {}
        for i, (t, g) in enumerate(zip(tri, tg)):   # 外表面平面著色；斷面與鋼筋平滑著色
            for p in t[[0, 2, 1]]:   # Godot 正面是順時針
                kx = (*np.round(p, 4), int(g), *(np.round(fn[i], 1) if g == 0 else ())); j = rd.get(kx)
                if j is None: j = rd[kx] = len(V); V.append(p); N.append(np.zeros(3)); a = at[i]; C.append([a[0], a[1] / 255, a[2] / 255, 0] if g == 0 else ([1, .55, 0, 0] if steel else [8, 1, 0, 0]) if g == 1 else [9, 1, 0, 0])
                N[j] = N[j] + fn[i]; Ix.append(j)
        V = np.array(V); N = np.array(N); N /= np.linalg.norm(N, axis=1)[:, None] + 1e-12; hv = H[np.unique(ConvexHull(H, qhull_options='QJ').vertices)]; vol = ConvexHull(H, qhull_options='QJ').volume
        if len(hv) > 28: hv = hv[np.unique(np.linspace(0, len(hv) - 1, 28).astype(int))]
        O.append(dict(V=V, N=N, C=np.array(C), I=np.array(Ix), H=hv, c=H.mean(0), vol=vol, lo=H.min(0), hi=H.max(0), solid=np.array([t for t, _ in subdiv(list(tri[tg < 2]), [0] * int((tg < 2).sum()), .09)]).mean(1)))
    tol = .16 if name == 'pylon' else .08; B = []; T = [cKDTree(o['solid']) for o in O]
    for i in range(len(O)):
        for j in range(i + 1, len(O)):
            if (O[i]['lo'] - .17 > O[j]['hi']).any() or (O[j]['lo'] - .17 > O[i]['hi']).any(): continue
            n = (T[j].query(O[i]['solid'], distance_upper_bound=tol)[0] < tol).sum()
            if n > 3: B.append([i, j, int(n)])
    print(name, '塊', len(O), '三角', sum(len(o['I']) // 3 for o in O), '接點', len(B), '著地', sum(o['lo'][1] < .3 for o in O)); return O, B
def jgrid(lo, hi, s, j=.36):   # 抖動格點
    n = [max(1, round((b - a) / s)) for a, b in zip(lo, hi)]; o = []
    for x in range(n[0]):
        for y in range(n[1]):
            for z in range(n[2]): o.append([lo[q] + (v + .5 + rng.uniform(-j, j) + (.25 if q == 0 and y % 2 else 0)) * (hi[q] - lo[q]) / n[q] for q, v in enumerate((x, y, z))])
    return np.array(o)
ws = jgrid((-3, 0, -.28), (3, 2.45, .28), .56)
wb = [(np.array([x, .02, z]), np.array([x, 2.3, z])) for x in np.arange(-2.85, 3, .38) for z in (-.17, .17)] + [(np.array([-2.95, y, -.15]), np.array([2.95, y, -.15])) for y in (.35, .8, 1.25, 1.7, 2.1)]
def s_ruin(ci, V): e = np.ptp(V, 0); return ((f'r{ci}', jgrid(V.min(0), V.max(0), .5) if e.max() > .65 else V.mean(0)[None]), False)
def s_pylon(ci, V):
    e = np.ptp(V, 0)
    if e[1] > 3 or len(V) > 40: return 5 if e[1] > 4 else 2, True
    return (f'p{ci}', jgrid(V.min(0), V.max(0), 1.15 if V[:, 1].mean() < 6.9 and e.min() > .15 else .75 if e.min() > .5 else 9)), False
M = {'wall': build('wall', False, lambda c, V: (('w', ws), False), .23, 1., wb), 'ruin': build('ruin', False, s_ruin, .22, .8), 'barrier': build('barrier', True, lambda c, V: (('b', np.array([[-1.15, .3, 0], [-.85, .95, 0], [-.3, .6, .1], [.35, .6, .1], [.9, .95, 0], [1.1, .25, 0]])), False), .2, .5), 'girder': build('girder', True, lambda c, V: (('g', np.array([[.05, .3, -2.1], [-.05, .35, -.9], [.04, .2, .35], [-.04, .4, 1.75]])), False), .26, .5), 'pylon': build('pylon', True, s_pylon, .36, .35)}
head, F4, I4 = {}, [], []; nf = ni = 0
for n, (O, B) in M.items():
    s = SC[n]; L = []
    for o in O:
        rec = np.concatenate([(o['V'] / s).ravel(), o['N'].ravel(), o['C'].ravel(), (o['H'] / s).ravel()]).astype('<f4'); L.append(dict(f=nf, v=len(o['V']), h=len(o['H']), i=ni, n=len(o['I']), c=[round(float(x), 4) for x in o['c'] / s], vol=round(float(o['vol']), 4), lo=round(float(o['lo'][1]), 3), hi=round(float(o['hi'][1]), 3), r=round(float(np.linalg.norm(o['hi'] - o['lo']) / 2), 3))); F4.append(rec); I4.append(o['I'].astype('<i4')); nf += len(rec); ni += len(o['I'])
    head[n] = dict(p=L, b=B)
z = lambda b: zlib.compress(b, 9)
fa, ia = np.concatenate(F4).tobytes(), np.concatenate(I4).tobytes(); a, b = z(fa), z(ia); h = json.dumps(dict(k=head, f=[len(a), len(fa)], i=[len(b), len(ia)])).encode(); open(D + '/frag.bin', 'wb').write(struct.pack('<I', len(h)) + h + a + b); print('大小 %.1f MB' % ((len(h) + len(a) + len(b)) / 1e6))
