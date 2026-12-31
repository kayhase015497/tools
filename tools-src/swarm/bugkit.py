"""蟲群建模工具（Build 100）：不用貼圖，顏色（色票編號）、明暗、發光、部位、擺動量都存在頂點。
座標：+Z 頭、+Y 上，體長約 1。輸出 bugs.bin 給 Godot（scripts/swarm.gd）與網頁（legacy/sw-swarm.js）共用。"""
import numpy as np, json, struct, sys
# 部位：0 身體 1 膜翅（高速振動） 2 甲翅（緩慢開合） 3 足 4 顎／鐮臂 5 水晶
Q = 1.0   # 細節倍率：1 近、0.4 中
def V(*a): return np.array(a, float)
def unit(v): v = np.asarray(v, float); return v / max(np.linalg.norm(v), 1e-9)
def spline(P, n):   # Catmull-Rom 取樣
    P = np.asarray(P, float); m = len(P)
    if m == 2: t = np.linspace(0, 1, n)[:, None]; return P[0] * (1 - t) + P[1] * t
    E = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); o = []
    for s in np.linspace(0, m - 1, n):
        i = min(int(s), m - 2); t = s - i; a, b, c, d = E[i], E[i + 1], E[i + 2], E[i + 3]
        o.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(o)
def prof(p, n): p = np.asarray(p, float); return np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(p)), p)
def count(n, lo=2): return max(lo, int(round(n * Q)))
class Mesh:
    def __init__(s): s.v = []; s.f = []; s.a = []   # a＝每頂點 [色票, 明暗, 發光, 部位, 擺動]
    def add(s, V_, F, pal, shade=1., glow=0., part=0, w=0.):
        b = sum(len(x) for x in s.v); V_ = np.asarray(V_, float); n = len(V_); A = np.zeros((n, 5)); A[:, 0] = pal; A[:, 1] = shade; A[:, 2] = glow; A[:, 3] = part; A[:, 4] = w
        s.v.append(V_); s.a.append(A); s.f.append(np.asarray(F, int) + b)
    def mirror(s, other):   # 把 other 左右各放一份
        for sg in (1, -1):
            b = sum(len(x) for x in s.v); v = np.vstack(other.v) * V(sg, 1, 1); f = np.vstack(other.f); f = f if sg > 0 else f[:, ::-1]; s.v.append(v); s.a.append(np.vstack(other.a)); s.f.append(f + b)
    def join(s, o): b = sum(len(x) for x in s.v); s.v.append(np.vstack(o.v)); s.a.append(np.vstack(o.a)); s.f.append(np.vstack(o.f) + b)
    # 刃狀體：沿曲線掃出的扁平體（甲殼、角、足、翅都用它）。wl/wr＝兩側寬度、th＝厚度、nrm＝板面朝向、cam＝拱起
    def blade(s, P, wl, wr=None, th=.01, nrm=(0, 1, 0), cam=0., n=12, k=4, pal=0, shade=1., glow=0., part=0, w=(0, 0), tip=None, tipat=.7, twist=0., flat=.55, cp=2.):
        n = count(n, 3); k = max(2, int(round(k * (Q if Q > .6 else .5)))) ; C = spline(P, n); wr = wl if wr is None else wr; WL, WR, TH, CA, WW = prof(wl, n), prof(wr, n), prof(np.atleast_1d(th) if np.ndim(th) else [th, th], n), prof(np.atleast_1d(cam) if np.ndim(cam) else [cam, cam], n), prof(w, n); TW = prof(np.atleast_1d(twist) if np.ndim(twist) else [0, twist], n)
        T = np.gradient(C, axis=0); T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9; U = np.linspace(-1, 1, k * 2 + 1); vs, at = [], []
        for i in range(n):
            N = np.asarray(nrm, float); N = N if abs(unit(N) @ T[i]) < .9995 else V(0, 0, 1); N = unit(N - T[i] * N.dot(T[i])); S = np.cross(N, T[i]); c, d = np.cos(TW[i]), np.sin(TW[i]); N, S = N * c + S * d, S * c - N * d
            r = [C[i] + S * (u * (WR[i] if u > 0 else WL[i])) + N * (CA[i] * (1 - abs(u) ** cp) + TH[i] * (1 - abs(u) ** 2.4) ** flat) for u in U] + [C[i] + S * (u * (WR[i] if u > 0 else WL[i])) + N * (CA[i] * (1 - abs(u) ** cp) - TH[i] * (1 - abs(u) ** 2.4) ** flat) for u in U[-2:0:-1]]; vs.append(r)
        m = len(vs[0]); Vv = np.array(vs).reshape(-1, 3); F = []
        for i in range(n - 1):
            for j in range(m): a, b = i * m + j, i * m + (j + 1) % m; F += [(a, b, b + m), (a, b + m, a + m)]
        c0, c1 = len(Vv), len(Vv) + 1; Vv = np.vstack([Vv, C[0], C[-1]]); F += [(c0, (j + 1) % m, j) for j in range(m)] + [(c1, (n - 1) * m + j, (n - 1) * m + (j + 1) % m) for j in range(m)]
        tt = np.concatenate([np.repeat(np.linspace(0, 1, n), m), [0, 1]]); W = np.concatenate([np.repeat(WW, m), [WW[0], WW[-1]]]); F = [t[::-1] for t in F]; s.add(Vv, F, pal, shade, glow, part, W); A = s.a[-1]   # 面要朝外（鏡射、挖空、內襯都靠正反面判斷）
        if tip is not None: A[tt > tipat, 0] = tip[0]; A[tt > tipat, 2] = tip[1] if len(tip) > 1 else glow
        return tt
    def ball(s, c, r, rot=None, n=9, k=14, pal=0, shade=1., glow=0., part=0, w=0., cut=None, facet=0.):   # 橢球；facet＝切面感（水晶）
        n, k = count(n, 4), count(k, 6); th = np.linspace(0, np.pi, n); ph = np.linspace(0, 2 * np.pi, k, endpoint=False); vs = [V(0, 0, 1)] + [V(np.sin(t) * np.cos(p), np.sin(t) * np.sin(p), np.cos(t)) for t in th[1:-1] for p in ph] + [V(0, 0, -1)]; vs = np.array(vs)
        if facet: vs *= 1 + facet * np.sin(np.arange(len(vs)) * 12.9898)[:, None]
        F = [(0, 1 + j, 1 + (j + 1) % k) for j in range(k)]; F += [q for i in range(n - 3) for j in range(k) for q in ((1 + i * k + j, 1 + (i + 1) * k + j, 1 + (i + 1) * k + (j + 1) % k), (1 + i * k + j, 1 + (i + 1) * k + (j + 1) % k, 1 + i * k + (j + 1) % k))]; e = len(vs) - 1; b = 1 + (n - 3) * k; F += [(e, b + (j + 1) % k, b + j) for j in range(k)]
        vs = vs * np.asarray(r, float); vs = vs @ np.asarray(rot).T if rot is not None else vs; s.add(vs + np.asarray(c, float), F, pal, shade, glow, part, w)
    def eye(s, c, d, r, pal=6, glow=1., rim=1, part=0, w=0., depth=.4):   # 發光圓孔：外圈凸緣＋內部發光面
        d = unit(d); x = unit(np.cross(d, V(0, 1, .13))); y = np.cross(d, x); k = count(14, 6); a = np.linspace(0, 2 * np.pi, k, endpoint=False); ring = lambda q, h: [np.asarray(c, float) + (x * np.cos(t) + y * np.sin(t)) * r * q + d * r * h for t in a]
        L = ring(1.45, -.1) + ring(1.25, .42) + ring(1.0, .32) + ring(.92, .32 - depth); F = [q for i in range(3) for j in range(k) for q in ((i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k), (i * k + j, (i + 1) * k + (j + 1) % k, (i + 1) * k + j))]; s.add(L, F, rim, .8, 0, part, w); g = ring(.92, .33 - depth); s.add(g + [np.asarray(c, float) + d * r * (.5 - depth)], [(j, (j + 1) % k, k) for j in range(k)], pal, 1, glow, part, w)
def rot(ax, deg):
    a = np.radians(deg); c, s = np.cos(a), np.sin(a); return {'x': np.array([[1, 0, 0], [0, c, -s], [0, s, c]]), 'y': np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]), 'z': np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])}[ax]
def finish(m, crease=38):   # 合併頂點、依折角算法線；回傳 (pos, nrm, attr, idx)
    v = np.vstack(m.v); f = np.vstack(m.f); a = np.vstack(m.a); p = v[f]; fn = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]); ar = np.linalg.norm(fn, axis=1); ok = ar > 1e-10; f, fn, ar = f[ok], fn[ok], ar[ok]; un = fn / ar[:, None]
    key = np.unique(np.round(v, 5), axis=0, return_inverse=True)[1].reshape(-1); cor = key[f]; vf = [[] for _ in range(key.max() + 1)]
    for i, t in enumerate(cor):
        for q in t: vf[q].append(i)
    cs = np.cos(np.radians(crease)); out, idx, P, N, A = {}, [], [], [], []
    for i, t in enumerate(f):
        for q in range(3):
            nb = vf[cor[i, q]]; w = un[nb] @ un[i] > cs; n = (fn[nb][w]).sum(0); n = n / max(np.linalg.norm(n), 1e-12); at = a[t[q]]; k = (int(cor[i, q]), *np.round(n * 40).astype(int), *np.round(at * 60).astype(int)); j = out.get(k)
            if j is None: j = out[k] = len(P); P.append(v[t[q]]); N.append(n); A.append(at)
            idx.append(j)
    return np.array(P), np.array(N), np.array(A), np.array(idx)
def write(path, models, pals):   # models：[(名稱, [Mesh, …各級])]；每頂點 16 位元組
    vb, ib, J = b'', b'', []; vn = 0; inn = 0
    for name, lods in models:
        L = []
        for m in lods:
            P, N, A, I = finish(m) if isinstance(m, Mesh) else m; q = np.clip(np.round(P / 1.6 * 32767), -32767, 32767).astype('<i2'); n8 = np.clip(np.round(N * 127), -127, 127).astype('i1'); a8 = np.stack([A[:, 0], np.clip(A[:, 1] * 200, 0, 255), np.clip(A[:, 2] * 255, 0, 255), A[:, 3], np.clip(A[:, 4] * 255, 0, 255), A[:, 3] * 0], 1).astype('u1')
            rec = np.zeros(len(P), dtype=[('p', '<i2', 3), ('n', 'i1', 3), ('z', 'u1'), ('a', 'u1', 6)]); rec['p'] = q; rec['n'] = n8; rec['a'] = a8; vb += rec.tobytes(); ib += I.astype('<u2' if len(P) < 65536 else '<u4').tobytes(); L.append(dict(v=len(P), v0=vn, i=len(I), i0=inn)); vn += len(P); inn += len(I); assert len(P) < 65536
            print(name, '頂點', len(P), '三角', len(I) // 3)
        J.append(dict(name=name, lods=L))
    h = json.dumps(dict(models=J, pals=pals, scale=1.6, stride=16), separators=(',', ':')).encode(); h += b' ' * (-len(h) % 4); open(path, 'wb').write(b'BUGS' + struct.pack('<III', len(h), len(vb), len(ib)) + h + vb + ib); print('大小', round((len(h) + len(vb) + len(ib)) / 1024), 'KB')
