"""聯軍艦艇硬表面工具組。座標＝遊戲座標（x 左右、y 上、z 前），長度＝模型單位；M＝1 公尺等於幾個模型單位。
所有稜線都有倒角，倒角面的法線從一面過渡到另一面（等同 weighted normals）；裝甲板逐塊鋪、塗裝邊界用幾何切割。
材質：ax_hull（塗裝鋼板，UV＝公尺/16）、ax_mech（同貼圖、裸金屬）、ax_trim（細節圖集）。顏色在頂點色（線性）"""
import numpy as np, json, os, math
V3 = lambda *a: np.array(a if len(a) == 3 else a[0], float)
def unit(v): v = np.asarray(v, float); return v / (np.linalg.norm(v) + 1e-12)
def newell(P): P = np.asarray(P); Q = np.roll(P, -1, 0); return unit(np.array([((P[:, 1] - Q[:, 1]) * (P[:, 2] + Q[:, 2])).sum(), ((P[:, 2] - Q[:, 2]) * (P[:, 0] + Q[:, 0])).sum(), ((P[:, 0] - Q[:, 0]) * (P[:, 1] + Q[:, 1])).sum()]))
def inset(P, n, c):   # 平面多邊形每邊往內縮 c（可給每邊不同值）；尖角限制最大位移
    P = np.asarray(P, float); m = len(P); c = np.broadcast_to(c, m); E = [unit(P[(i + 1) % m] - P[i]) for i in range(m)]; I = [np.cross(n, e) for e in E]; O = []
    for i in range(m):
        a, b = I[i - 1], I[i]; ca, cb = c[i - 1], c[i]; k = float(a @ b)
        if k > .9999: O.append(P[i] + a * ca); continue
        d = 1 - k * k
        if d < 1e-4: O.append(P[i] + a * ca); continue
        x, y = (ca - cb * k) / d, (cb - ca * k) / d; o = a * x + b * y; L = np.linalg.norm(o); lim = 3 * max(ca, cb, 1e-9); O.append(P[i] + (o if L < lim else o * lim / L))
    return np.array(O)
def area(P): P = np.asarray(P); return .5 * np.linalg.norm(sum(np.cross(P[i] - P[0], P[i + 1] - P[0]) for i in range(1, len(P) - 1))) if len(P) > 2 else 0.
def clip(P, o, n, keep=1):   # 以平面 (o,n) 切多邊形，留 keep 側
    R = []; m = len(P)
    for i in range(m):
        a, b = P[i], P[(i + 1) % m]; da, db = keep * ((a - o) @ n), keep * ((b - o) @ n)
        if da >= -1e-9: R.append(a)
        if (da > 1e-9 and db < -1e-9) or (da < -1e-9 and db > 1e-9): R.append(a + (b - a) * da / (da - db))
    return np.array(R) if len(R) > 2 else np.zeros((0, 3))

class Kit:
    def __init__(s, M, seed=1, atlas=None, lite=False):
        s.lite = lite   # 遠景簡化版：同一份程式，但不鋪護板、不倒角、省略小件
        s.M, s.R = M, np.random.default_rng(seed); s.T = 16 * M   # 鋼板貼圖一格＝16 公尺（超大型艦可放大）
        s.F = []; s.A = json.load(open(atlas)) if atlas else {}; s.paint = []; s.col = V3(.1, .11, .13); s.mat = 0; s.fwd = V3(0, 0, 1); s.glow = []
    # ── 最底層：面＝(頂點, 每角法線, UV, 材質, 顏色)
    def face(s, P, N=None, uv=None, mat=None, col=None, noao=False):
        P = np.asarray(P, float); n = newell(P); N = np.broadcast_to(n, P.shape) if N is None else np.asarray(N, float); s.F.append((P, N, uv if uv is not None else s.plan(P, n), s.mat if mat is None else mat, np.asarray(s.col if col is None else col, float), noao))
    def plan(s, P, n, off=(0, 0), rot=0):   # 平面投影 UV：U 盡量沿艦身長軸
        u = s.fwd - n * (s.fwd @ n)
        if np.linalg.norm(u) < .35: u = V3(1, 0, 0) - n * n[0]
        u = unit(u); v = np.cross(n, u); k = 1 / s.T; a, b = P @ u * k, P @ v * k
        if rot: a, b = b, -a
        return np.stack([a + off[0], b + off[1]], -1)
    # ── 閉合多面體 → 全部稜線倒角
    def solid(s, V, F, c=.03, col=None, mat=None, skip=()):
        if s.lite: c = 0
        V = np.asarray(V, float); cen = V.mean(0); F = [list(f) for f in F]; Nf = [newell(V[f]) for f in F]; cmin = min((np.linalg.norm(V[f[i]] - V[f[i - 1]]) for f in F for i in range(len(f))), default=1) * .3; c = min(c, cmin) if c else 0
        In = [inset(V[f], n, c) for f, n in zip(F, Nf)] if c else [V[f] for f in F]; E = {}; at = {}
        for i, f in enumerate(F):
            if i not in skip: s.face(In[i], None, None, mat, col)
            for k in range(len(f)): E[(f[k], f[(k + 1) % len(f)])] = (i, k); at[(i, f[k])] = In[i][k]
        if c:
            for (a, b), (i, k) in E.items():
                if a < b and (b, a) in E:
                    j, _ = E[(b, a)]
                    if i in skip and j in skip: continue
                    s.face([at[(i, b)], at[(i, a)], at[(j, a)], at[(j, b)]], [Nf[i], Nf[i], Nf[j], Nf[j]], None, mat, col)
            nxt = {(i, f[k]): f[k - 1] for i, f in enumerate(F) for k in range(len(f))}
            for v in range(len(V)):
                st = next((i for i, f in enumerate(F) if v in f), None)
                if st is None: continue
                ring = [st]; i = st
                while True:
                    e = E.get((v, nxt[(i, v)]))
                    if e is None or e[0] == st or len(ring) > 12: break
                    i = e[0]; ring.append(i)
                if len(ring) > 2:
                    P = [at[(i, v)] for i in ring]; N = [Nf[i] for i in ring]; n = newell(P)
                    if n @ sum(N) < 0: P, N = P[::-1], N[::-1]
                    s.face(P, N, None, mat, col)
        return In, Nf
    def box(s, x0, x1, y0, y1, z0, z1, c=.03, **k): V = [(x, y, z) for z in (z0, z1) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))]; return s.solid(V, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (3, 0, 4, 7)], c, **k)
    def loft(s, secs, c=.03, **k):   # secs=[(z,[(x,y)…逆時針（從前方看）])…]，z 遞增；面序：0 尾蓋、1 頭蓋、2+ 側面 [段][邊]
        n = len(secs[0][1]); V = [(x, y, z) for z, P in secs for x, y in P]; F = [tuple(range(n))[::-1], tuple(range((len(secs) - 1) * n, len(secs) * n))]
        for i in range(len(secs) - 1):
            for j in range(n): a, b = i * n + j, i * n + (j + 1) % n; F.append((a, b, b + n, a + n))
        In, Nf = s.solid(V, F, c, **k); return In, Nf, (lambda i, j: 2 + i * n + j)
    def ext(s, prof, axis, a0, a1, c=.03, taper=None, **k):   # 任意平面輪廓沿軸擠出；axis 'x'：輪廓為 (z,y)；'y'：(z,x)；'z'：(x,y)
        A = np.asarray(prof, float); ar = sum(A[i - 1][0] * A[i][1] - A[i][0] * A[i - 1][1] for i in range(len(A)))
        mk = {'x': lambda p, t: (t, p[1], p[0]), 'y': lambda p, t: (p[1], t, p[0]), 'z': lambda p, t: (p[0], p[1], t)}[axis]; n = len(A); B = A if taper is None else taper(A)
        V = [mk(p, a0) for p in A] + [mk(p, a1) for p in B]; F = [tuple(range(n))[::-1], tuple(range(n, 2 * n))] + [(j, (j + 1) % n, (j + 1) % n + n, j + n) for j in range(n)]
        if newell(np.array([V[i] for i in F[1]])) @ (np.array(mk((0, 0), 1)) - np.array(mk((0, 0), 0))) * (1 if a1 > a0 else -1) < 0: F = [f[::-1] for f in F]
        return s.solid(V, F, c, **k)
    # ── 裝甲板
    def tint(s, P, n, col):   # 依塗裝區域切開；回傳 [(多邊形, 顏色)]
        out = [(np.asarray(P), col)]
        for test, planes, c in s.paint:
            nw = []
            for Q, k in out:
                if not test(Q.mean(0), n): nw.append((Q, k)); continue
                rest = Q
                for o, m in planes:
                    r = clip(rest, o, m, -1)
                    if len(r) and area(r) > 1e-7: nw.append((r, k))
                    rest = clip(rest, o, m, 1)
                    if not len(rest): break
                if len(rest) and area(rest) > 1e-7: nw.append((rest, c))
            out = nw
        return out
    def plate(s, P, n, h, c, col=None, mat=None, lift=0.):   # 凸多邊形護板：側壁＋倒角＋頂面（可被塗裝切割）
        P = np.asarray(P); col = s.col if col is None else col; m = len(P); off = s.R.random(2); T = inset(P, n, c) + n * (h + lift); W = P + n * (h - c + lift); B = P + n * lift; uv = lambda Q: s.plan(Q, n, off)
        for i in range(m):
            j = (i + 1) % m; sn = unit(np.cross(P[j] - P[i], n)); w = [B[i], B[j], W[j], W[i]]; s.face(w, [sn] * 4, uv(np.array(w)), mat, col * .55); q = [W[i], W[j], T[j], T[i]]; s.face(q, [unit(sn + n * .15)] * 2 + [n] * 2, uv(np.array(q)), mat, s.tint(np.array(q), n, col)[0][1] if s.paint else col)
        for Q, k in s.tint(T, n, col): s.face(Q, None, uv(Q), mat, k)
    def armor(s, P, n=None, rows=2., lens=(8, 14), gap=.12, h=(.18, .34), c=.10, col=None, mat=None, jit=.035, miss=0., lift=0., along=None, edge=0., bricks=True):
        """在平面多邊形 P 上鋪交錯的裝甲板。rows＝列高（公尺，可給清單），lens＝板長範圍（公尺），gap＝縫，h＝厚度範圍，c＝倒角；miss＝留空比例（露出底下機件）"""
        if mat == 3: rows, lens, gap, h = tuple(r * 3.6 for r in np.atleast_1d(rows)), (lens[0] * 5, lens[1] * 6), gap * .55, (h[0] * .4, h[1] * .3)   # 白陶瓷：整片大板、極少接縫（磚牆感來自小板交錯）
        P = np.asarray(P, float); n = newell(P) if n is None else n; M = s.M; col = s.col if col is None else np.asarray(col, float); P = inset(P, n, edge * M) if edge else P
        if s.lite:
            for Q, c_ in s.tint(P + n * (h[1] + lift) * M, n, col * .93): s.face(Q, None, None, mat, c_)
            return []
        u = (s.fwd if along is None else np.asarray(along, float)); u = u - n * (u @ n)
        if np.linalg.norm(u) < .3: u = V3(1, 0, 0) - n * n[0]
        u = unit(u); v = np.cross(n, u); a, b = P @ u, P @ v; b0, H = b.min(), b.max() - b.min(); rl = list(np.atleast_1d(rows)); hs = []; t = 0
        if H < 1e-9: return []
        while sum(hs) < H / M - .3 * rl[0]: hs.append(rl[t % len(rl)]); t += 1
        hs = np.array(hs) * (H / sum(hs)); y = b0; org = P[0] - u * a[0] - v * b[0]; done = []
        for ri, rh in enumerate(hs):
            x = a.min() - (s.R.uniform(0, lens[0]) * M if bricks else 0)
            while x < a.max():
                L = s.R.uniform(*lens) * M
                if a.max() - x - L < lens[0] * .5 * M: L = a.max() - x + 1e-6
                Q = P
                for o, m_ in ((x, u), (y, v)): Q = clip(Q, org + m_ * o, m_, 1) if len(Q) else Q
                for o, m_ in ((x + L, u), (y + rh, v)): Q = clip(Q, org + m_ * o, m_, -1) if len(Q) else Q
                x += L
                if len(Q) < 3 or area(Q) < (1.2 * M) ** 2 * .5: continue
                keep = [i for i in range(len(Q)) if np.linalg.norm(Q[i] - Q[i - 1]) > .15 * M]; Q = Q[keep]
                if len(Q) < 3 or s.R.random() < miss: continue
                G = inset(Q, n, gap * M / 2)
                if (newell(G) @ n) < .9: continue
                k = np.clip(col * (1 + s.R.normal(0, jit)), 0, 1); s.plate(G, n, s.R.choice(np.linspace(h[0], h[1], 3)) * M, c * M, k, mat, lift); done.append(G)
            y += rh
        return done
    # ── 圖集貼面
    def cuv(s, cell, a0, a1, b0=0., b1=1.): c = s.A[cell]; u0, u1 = c.get('u0', 0), c.get('u1', 1); return u0 + (u1 - u0) * a0, u0 + (u1 - u0) * a1, c['v0'] + (c['v1'] - c['v0']) * b0, c['v0'] + (c['v1'] - c['v0']) * b1
    def strip(s, p0, p1, up, cell, scale=1., n=None, lift=.03, col=(1, 1, 1), phase=None, noao=True):   # 橫條：從 p0 到 p1，往 up 方向；高度＝格子實際高×scale
        p0, p1 = V3(p0), V3(p1); up = unit(up); h = s.A[cell]['h'] * scale * s.M; L = np.linalg.norm(p1 - p0) / s.M / scale / 32; ph = s.R.random() if phase is None else phase; c = s.A[cell]; e = .002; nn = unit(np.cross(p1 - p0, up)); q = p0 + nn * lift * s.M; r = p1 + nn * lift * s.M
        s.face([q, r, r + up * h, q + up * h], None, np.array([[ph, c['v0'] + e], [ph + L, c['v0'] + e], [ph + L, c['v1'] - e], [ph, c['v1'] - e]]), 2, col, noao)
    def panel(s, cen, n, up, cell, w, h=None, col=(1, 1, 1), lift=.03, noao=True, fit=True):   # 單張小件
        n, up = unit(n), unit(up); r = np.cross(up, n); c = s.A[cell]; h = h or w * c['h'] / c.get('w', 32); w, h = w * s.M / 2, h * s.M / 2; o = V3(cen) + n * lift * s.M; e = .0008; u0, u1, v0, v1 = c.get('u0', 0) + e, c.get('u1', 1) - e, c['v0'] + e, c['v1'] - e; s.face([o - r * w - up * h, o + r * w - up * h, o + r * w + up * h, o - r * w + up * h], None, np.array([[u0, v0], [u1, v0], [u1, v1], [u0, v1]]), 2, col, noao)
    def fill(s, P, cell='greeb', scale=1., col=(1, 1, 1), n=None, lift=0., along=None):   # 用橫條圖樣填滿平面（高度方向分段重複）
        P = np.asarray(P, float); n = newell(P) if n is None else n; u = s.fwd if along is None else V3(along); u = u - n * (u @ n)
        if np.linalg.norm(u) < .3: u = V3(1, 0, 0) - n * n[0]
        u = unit(u); v = np.cross(n, u); c = s.A[cell]; H = c['h'] * scale * s.M; b = P @ v; y = b.min(); org = P[0] - v * (P[0] @ v)
        while y < b.max() - 1e-9:
            Q = clip(P, org + v * y, v, 1); Q = clip(Q, org + v * (y + H), v, -1) if len(Q) else Q
            if len(Q): t = (Q @ v - y) / H; ph = s.R.random(); s.face(Q + n * lift * s.M, None, np.stack([Q @ u / s.M / scale / 32 + ph, c['v0'] + .002 + (c['v1'] - c['v0'] - .004) * t], -1), 2, col)
            y += H
    # ── 圓件
    def frame(s, d): d = unit(d); a = V3(0, 1, 0) if abs(d[1]) < .9 else V3(1, 0, 0); r = unit(np.cross(a, d)); return r, np.cross(d, r), d
    def lathe(s, o, d, prof, seg=16, col=None, mat=None, caps=(True, True), sharp=.6, ph=0., sq=None):   # prof=[(沿軸, 半徑)…]；折角大於 sharp 的地方法線斷開
        if s.lite: seg = max(6, seg // 3)
        o = V3(o); r, w, d = s.frame(d); T = np.linspace(0, 2 * np.pi, seg + 1) + ph; D = np.outer(np.cos(T), r) + np.outer(np.sin(T), w); prof = [tuple(p) for p in prof]
        sl = []
        for (a, ra), (b, rb) in zip(prof, prof[1:]): t = np.array([b - a, rb - ra]); t = t / (np.linalg.norm(t) + 1e-12); sl.append((-t[1], t[0]))   # (軸向, 徑向) 法線
        k = 1 / s.T
        for i, ((a, ra), (b, rb)) in enumerate(zip(prof, prof[1:])):
            na = nb = np.array(sl[i])
            if i > 0 and np.array(sl[i - 1]) @ na > sharp: na = na + np.array(sl[i - 1])
            if i < len(sl) - 1 and np.array(sl[i + 1]) @ nb > sharp: nb = nb + np.array(sl[i + 1])
            R_ = max(ra, rb); n_u = max(1, round(2 * np.pi * R_ * k * 1)) if 2 * np.pi * R_ * k > .5 else 2 * np.pi * R_ * k
            for j in range(seg):
                P = []; N = []; U = []
                for (x, rr, nn, jj) in ((a, ra, na, j), (a, ra, na, j + 1), (b, rb, nb, j + 1), (b, rb, nb, j)): P.append(o + d * x + D[jj] * rr); N.append(unit(d * nn[0] + D[jj] * nn[1])); U.append((x * k, n_u * jj / seg))
                if ra < 1e-9: P, N, U = P[1:], N[1:], U[1:]
                elif rb < 1e-9: P, N, U = P[:3], N[:3], U[:3]
                s.face(P, N, np.array(U), mat, col)
        for c, (x, rr), sg in ((caps[0], prof[0], -1), (caps[1], prof[-1], 1)):
            if c and rr > 1e-9: P = np.array([o + d * x + D[j] * rr for j in range(seg)]); s.face(P if sg > 0 else P[::-1], None, None, mat, col)
    def cyl(s, a, b, r, seg=16, c=.15, r2=None, **k): a, b = V3(a), V3(b); L = np.linalg.norm(b - a); r2 = r if r2 is None else r2; e = min(c * min(r, r2), L * .2); s.lathe(a, b - a, [(0, r - e), (e, r), (L - e, r2), (L, r2 - e)], seg, **k)
    def tube(s, pts, r, seg=10, col=None, mat=1, caps=True, sm=0):   # 沿路徑的等粗管；r 可為清單
        P = np.asarray(pts, float)
        if s.lite: seg, sm = min(seg, 5), min(sm, 3)
        if sm: P = spline(P, sm)
        n = len(P); r = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(np.atleast_1d(r))), np.atleast_1d(r)); T = [unit(P[min(i + 1, n - 1)] - P[max(i - 1, 0)]) for i in range(n)]; x, y, _ = s.frame(T[0]); D = []; k = 1 / s.T; L = 0
        for i in range(n): x = unit(x - T[i] * (x @ T[i])); y = np.cross(T[i], x); t = np.linspace(0, 2 * np.pi, seg + 1); D.append(np.outer(np.cos(t), x) + np.outer(np.sin(t), y))
        for i in range(n - 1):
            dl = np.linalg.norm(P[i + 1] - P[i])
            for j in range(seg): s.face([P[i] + D[i][j] * r[i], P[i] + D[i][j + 1] * r[i], P[i + 1] + D[i + 1][j + 1] * r[i + 1], P[i + 1] + D[i + 1][j] * r[i + 1]], [D[i][j], D[i][j + 1], D[i + 1][j + 1], D[i + 1][j]], np.array([[L * k, j / seg * .1], [L * k, (j + 1) / seg * .1], [(L + dl) * k, (j + 1) / seg * .1], [(L + dl) * k, j / seg * .1]]), mat, col)
            L += dl
        if caps:
            for i, sg in ((0, -1), (n - 1, 1)):
                if r[i] > 1e-9: Q = np.array([P[i] + D[i][j] * r[i] for j in range(seg)]); s.face(Q if sg > 0 else Q[::-1], None, None, mat, col)
    # ── 常用艦件
    def turret(s, p, up, fwd, S=1., guns=2, col=None, L=9.):   # S＝座圈半徑（公尺倍率 1＝3 m）
        if s.lite: m = s.M * S; p, up = V3(p), unit(up); f = unit(fwd); q = p + up * 1.6 * m; s.tube([q - f * 2.4 * m, q + f * 2.4 * m], 2. * m, 4, V3(s.col if col is None else col), 0); return
        m = s.M * S; p, up = V3(p), unit(up); f = unit(V3(fwd) - up * (V3(fwd) @ up)); r = np.cross(up, f); col = s.col if col is None else V3(col); W = lambda a, b, c: p + r * a * m + up * b * m + f * c * m
        s.lathe(p, up, [(0, 3.4 * m), (.35 * m, 3.4 * m), (.5 * m, 3.2 * m), (.5 * m, 2.7 * m), (.9 * m, 2.7 * m)], 20, col * .5, 1)
        A = [(-2.6, .9, -2.6), (2.6, .9, -2.6), (2.9, .9, 1.2), (1.7, .9, 3.2), (-1.7, .9, 3.2), (-2.9, .9, 1.2)]; B = [(-2.2, 2.9, -2.3), (2.2, 2.9, -2.3), (2.3, 2.9, .4), (1.4, 2.5, 1.9), (-1.4, 2.5, 1.9), (-2.3, 2.9, .4)]
        V = [W(*a) for a in A] + [W(*b) for b in B]; F = [(0, 1, 2, 3, 4, 5)] + [(j, j + 6, (j + 1) % 6 + 6, (j + 1) % 6) for j in range(6)] + [(6, 11, 8, 7), (11, 10, 9, 8)]
        Vm = np.array(V); F = [f if newell(Vm[list(f)]) @ (Vm[list(f)].mean(0) - Vm.mean(0)) > 0 else f[::-1] for f in F]; s.solid(V, F, .16 * m, col=col)
        for x in np.linspace(-.85, .85, guns) if guns > 1 else [0.]:
            s.cyl(W(x, 1.8, 2.0), W(x, 1.85, 4.2), .42 * m, 12, col=col * .6, mat=1); s.lathe(W(x, 1.85, 4.2), f, [(0, .26 * m), (L * .55 * m, .24 * m), (L * .55 * m, .33 * m), (L * .78 * m, .33 * m), (L * .78 * m, .22 * m), (L * m, .22 * m), (L * m, .15 * m), ((L - .5) * m, .14 * m)], 12, col * .45, 1, (True, True))
        s.cyl(W(-1.5, 2.9, -1.2), W(-1.5, 3.5, -1.2), .35 * m, 10, col=col * .7, mat=1); q = W(0, 1.9, -2.55); s.panel(q, -f, up, 'vent', 3.2 * S, 1.2 * S, lift=.05)
    def ciws(s, p, up, fwd, S=1., col=None):   # 近防炮：基座＋圓頂＋多管
        if s.lite: return
        m = s.M * S; p, up = V3(p), unit(up); f = unit(V3(fwd) - up * (V3(fwd) @ up)); col = s.col if col is None else V3(col); s.lathe(p, up, [(0, 1.2 * m), (.8 * m, 1.1 * m), (.9 * m, .9 * m), (1.3 * m, .9 * m)], 14, col * .55, 1); s.lathe(p + up * 1.3 * m, up, [(0, .95 * m), (1.1 * m, .95 * m), (1.7 * m, .7 * m), (1.95 * m, .25 * m), (1.95 * m, 0)], 14, col, 0, (True, False)); o = p + up * 2. * m; s.cyl(o, o + f * 3. * m, .16 * m, 10, col=col * .4, mat=1); s.cyl(o + f * 1.1 * m, o + f * 1.5 * m, .3 * m, 10, col=col * .4, mat=1)
    def mast(s, p, up, L, r=.18, yards=(.45, .7), side=(1, 0, 0), col=(.05, .055, .065), tip='lamp_red', node=.0):   # 天線：座圈、三段等粗桿、橫桁、平頭端帽
        if s.lite: return
        m = s.M; p, up = V3(p), unit(up); side = unit(V3(side) - up * (V3(side) @ up)); col = V3(col); r *= m; L *= m
        s.lathe(p, up, [(0, r * 4.2), (r * 1.2, r * 4.2), (r * 1.8, r * 3.4), (r * 1.8, r * 2), (r * 5, r * 1.7)], 12, col, 1, (False, True)); a = 0.
        for t0, t1, k in ((0, .42, 1.), (.42, .74, .72), (.74, 1., .5)): s.cyl(p + up * L * t0, p + up * L * t1, r * k, 10, col=col, mat=1); s.cyl(p + up * (L * t1 - r), p + up * (L * t1 + r), r * k * 1.7, 10, col=col * 1.6, mat=1) if t1 < 1 else None
        for y in yards: q = p + up * L * y; w = L * .11 * (1.3 - y); s.cyl(q - side * w, q + side * w, r * .45, 8, col=col, mat=1); [s.cyl(q + side * w * e - up * r * 2, q + side * w * e + up * r * 4, r * .4, 8, col=col, mat=1) for e in (-1, 1)]
        if tip: q = p + up * L; s.lamp(q + up * r, r * 1.3, tip)
    def lamp(s, p, r, cell='lamp_red'):
        c = s.A[cell]; v = (c['v0'] + c['v1']) / 2; k = len(s.F); s.lathe(p, (0, 1, 0), [(-r, 0), (-r * .5, r * .87), (r * .5, r * .87), (r, 0)], 8, (1, 1, 1), 2, (False, False)); s.F[k:] = [(P, N, np.array([[.5 + i * .001, v] for i in range(len(P))]), m, col, True) for P, N, U, m, col, _ in s.F[k:]]
    def rail(s, pts, up, h=1.1, r=.035, col=(.12, .125, .14)):   # 欄杆：給尺度感
        if s.lite: return
        m = s.M; P = np.asarray(pts, float); up = unit(up); [s.tube(P + up * h * k * m, r * m, 5, col=V3(col)) for k in (1., .55)]
        for a, b in zip(P, P[1:]):
            for t in np.linspace(0, 1, max(2, int(np.linalg.norm(b - a) / m / 2.4) + 1)): q = a + (b - a) * t; s.tube([q, q + up * h * m], r * m, 5, col=V3(col), caps=False)
    def nozzle(s, p, d, r, L, cell='noz_blue', col=(.06, .065, .075), seg=28):   # 引擎噴口：外殼、加強環、內壁、發光面
        p, d = V3(p), unit(d); col = V3(col); s.lathe(p, d, [(0, r * .82), (L * .25, r * .9), (L * .25, r * 1.0), (L * .36, r * 1.0), (L * .36, r * .92), (L * .86, r * 1.02), (L * .86, r * 1.1), (L * .97, r * 1.1), (L, r * 1.07), (L, r * .97), (L * .5, r * .80)], seg, col, 1, (False, False)); q = p + d * L * .5; x, y, _ = s.frame(d); t = np.linspace(0, 2 * np.pi, seg, endpoint=False); u0, u1, v0, v1 = s.cuv(cell, 0, 1); C = np.stack([np.cos(t), np.sin(t)], -1); s.face([q + (x * a + y * b) * r * .805 for a, b in C], None, np.stack([(u0 + u1) / 2 + C[:, 0] * (u1 - u0) * .47, (v0 + v1) / 2 + C[:, 1] * (v1 - v0) * .47], -1), 2, (1, 1, 1), True)
    def pipe(s, pts, r=.25, col=(.09, .095, .11), clamp=6., seg=8, sm=0):
        if s.lite: return
        m = s.M; P = np.asarray(pts, float); s.tube(P, r * m, seg, V3(col), sm=sm)
        for a, b in zip(P, P[1:]):
            L = np.linalg.norm(b - a); d = unit(b - a)
            for t in np.arange(clamp * .5 * m, L, clamp * m): s.cyl(a + d * (t - .18 * m), a + d * (t + .18 * m), r * 1.35 * m, seg, col=V3(col) * .6, mat=1)
    def bay(s, cen, n, up, w, h, cell='greeb', depth=.8, col=None, scale=1.6, tint=(.5, .5, .58), lamp=None):   # 內凹艙位：四邊厚框＋凹面機件（w、h 公尺）
        m = s.M; n, up = unit(n), unit(up); r = np.cross(up, n); o = V3(cen); col = s.col if col is None else V3(col); w2, h2, t, d = w * m / 2, h * m / 2, .55 * m, depth * m
        Q = lambda a, b, c=0.: o + r * a + up * b + n * c
        out = [(-w2 - t, -h2 - t), (w2 + t, -h2 - t), (w2 + t, h2 + t), (-w2 - t, h2 + t)]; inn = [(-w2, -h2), (w2, -h2), (w2, h2), (-w2, h2)]
        for i in range(4):
            j = (i + 1) % 4; a, b, c, e = out[i], out[j], inn[j], inn[i]; V = [Q(*a, 0), Q(*b, 0), Q(*c, 0), Q(*e, 0), Q(*a, d), Q(*b, d), Q(*c, d), Q(*e, d)]; s.solid(V, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], .12 * m, col=col)
        P = np.array([Q(*q, .06 * m) for q in inn])
        if 'u0' in s.A[cell]: s.panel(o, n, up, cell, w, h, tint, .06, False)
        else: s.fill(P, cell, scale, tint, n, along=r)
        if lamp: s.strip(Q(-w2, h2 - .55 * m, d * .5), Q(w2, h2 - .55 * m, d * .5), up, lamp, .8)
    def belt(s, P, H=1., col=None, slope=1.2, **kw):   # 加厚裝甲腰帶：整塊凸起，四周斜面，表面再鋪裝甲板
        P = np.asarray(P, float); n = newell(P); T = inset(P, n, slope * s.M) + n * H * s.M; m = len(P); col = s.col if col is None else V3(col)
        for i in range(m): j = (i + 1) % m; s.armor(np.array([P[i], P[j], T[j], T[i]]), col=col * 1.1, rows=20, lens=(10, 18), h=(.12, .12), c=.08, gap=.16, along=P[j] - P[i]); s.face([P[i], P[j], T[j], T[i]], None, None, None, col * .5)
        s.face(T, None, None, None, col * .45); s.armor(T, col=col, **kw)
    # ════ 曲面：以縱向稜線（rail）放樣，像真船的龍骨線
    def skin(s, A, B, rows=2, lens=(9, 16), h=(.16, .34), c=.10, gap=.14, col=None, mat=None, bulge=0., out=None, seg=2.6, base=True, jit=.035, u=(0., 1.), under=.5, bricks=True):
        """A、B：兩條 Rail；在兩線之間鋪弧面裝甲。rows＝橫列數；bulge＝中段鼓出（模型單位，可為函式 u→值）；out＝外側參考方向"""
        if mat == 3: lens, gap, h = (lens[0] * 3, lens[1] * 3), gap * .55, (h[0] * .5, h[1] * .35)
        m = s.M; col = s.col if col is None else V3(col); L = max(A.L, B.L) * (u[1] - u[0]); bf = bulge if callable(bulge) else (lambda t: bulge); du, dv = 1e-3, 1e-2
        def raw(t, v):
            a, b = A(t), B(t); q = a * (1 - v) + b * v; bb = bf(t)
            if bb: n = np.cross(A(min(t + .01, 1)) - A(max(t - .01, 0)), b - a); n = n / (np.linalg.norm(n) + 1e-12); n = n if (n @ od(q) > 0) else -n; q = q + n * bb * 4 * v * (1 - v)
            return q
        def od(q): return V3(out) if out is not None else V3(q[0], 0, 0)
        def nrm(t, v): d1 = raw(min(t + du, 1), v) - raw(max(t - du, 0), v); d2 = raw(t, min(v + dv, 1)) - raw(t, max(v - dv, 0)); n = np.cross(d1, d2); l = np.linalg.norm(n); n = n / l if l > 1e-14 else unit(od(raw(t, v))); return n if n @ od(raw(t, v)) >= 0 else -n
        fl = nrm((u[0] + u[1]) / 2, .5); fw = np.cross(raw(.51, .5) - raw(.5, .5), raw(.5, .6) - raw(.5, .5)) @ fl > 0
        def quad(P, N, uv, c_, mt): s.face(P if fw else P[::-1], N if fw else N[::-1], np.array(uv if fw else uv[::-1]), mt, c_)
        k = 1 / s.T; wd = [np.linalg.norm(B(t) - A(t)) for t in np.linspace(u[0], u[1], 9)]; W = max(wd)
        if base or s.lite:
            n = max(6, int(L / m / (14 if s.lite else 6))); T = np.linspace(u[0], u[1], n + 1); vs = np.linspace(0, 1, (3 if bulge else 2))
            lift = h[1] * m if s.lite else 0
            for i in range(n):
                for j in range(len(vs) - 1): Q = [(T[i], vs[j]), (T[i + 1], vs[j]), (T[i + 1], vs[j + 1]), (T[i], vs[j + 1])]; N = [nrm(*q) for q in Q]; quad([raw(*q) + n_ * lift for q, n_ in zip(Q, N)], N, [(q[0] * L * k, q[1] * W * k) for q in Q], col * (.95 if s.lite else under), mat)
        if s.lite: return
        rows = np.atleast_1d(rows); V = np.linspace(0, 1, int(rows[0]) + 1) if len(rows) == 1 else np.concatenate([[0], np.cumsum(rows) / np.sum(rows)])
        for r in range(len(V) - 1):
            t = u[0] - (s.R.uniform(0, lens[0]) * m / L * (u[1] - u[0]) if bricks and r else 0)
            while t < u[1] - 1e-6:
                l = s.R.uniform(*lens) * m / L * (u[1] - u[0]); t1 = t + l
                if u[1] - t1 < lens[0] * .5 * m / L * (u[1] - u[0]): t1 = u[1]
                a, b = max(t, u[0]), min(t1, u[1]); t = t1; tm = (a + b) / 2; w = np.linalg.norm(B(tm) - A(tm)) * (V[r + 1] - V[r])
                if (b - a) * L / m < 1.5 or w < .7 * m: continue
                gu, gv = gap * m / 2 / L * (u[1] - u[0]), gap * m / 2 / np.linalg.norm(B(tm) - A(tm)); a += gu; b -= gu; v0, v1 = V[r] + gv, V[r + 1] - gv; H = s.R.choice(np.linspace(h[0], h[1], 3)) * m; cc = c * m; cu, cv = cc / L * (u[1] - u[0]), cc / np.linalg.norm(B(tm) - A(tm)); off = s.R.random(2); kc = np.clip(col * (1 + s.R.normal(0, jit)), 0, 1)
                nu = max(1, int(np.ceil((b - a) * L / m / seg))); nv = 1 if not bulge else 2; U = np.linspace(a + cu, b - cu, nu + 1); Vv = np.linspace(v0 + cv, v1 - cv, nv + 1); G = [[(raw(x, y), nrm(x, y)) for y in Vv] for x in U]; UV = lambda x, y: (x * L * k + off[0], y * W * k + off[1])
                for i in range(nu):
                    for j in range(nv): Q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]; quad([G[x][y][0] + G[x][y][1] * H for x, y in Q], [G[x][y][1] for x, y in Q], [UV(U[x], Vv[y]) for x, y in Q], kc, mat)
                ring = [(i, 0) for i in range(nu + 1)] + [(nu, j) for j in range(1, nv + 1)] + [(i, nv) for i in range(nu - 1, -1, -1)] + [(0, j) for j in range(nv - 1, 0, -1)]; R_ = len(ring); O = []
                for (i, j) in ring: x = a if i == 0 else b if i == nu else U[i]; y = v0 if j == 0 else v1 if j == nv else Vv[j]; q = raw(x, y); n = G[i][j][1]; O.append((q, n, x, y))
                cen = G[nu // 2][nv // 2][0]
                for q in range(R_):
                    p_ = (q + 1) % R_; (i, j), (i2, j2) = ring[q], ring[p_]; o0, o1 = O[q], O[p_]; sn = unit(np.cross(o1[0] - o0[0], o0[1])); sn = sn if sn @ ((o0[0] + o1[0]) / 2 - cen) > 0 else -sn; t0, t1_ = G[i][j][0] + G[i][j][1] * H, G[i2][j2][0] + G[i2][j2][1] * H; m0, m1 = o0[0] + o0[1] * (H - cc), o1[0] + o1[1] * (H - cc); uvq = [UV(o0[2], o0[3])] * 2 + [UV(o1[2], o1[3])] * 2
                    quad([m0, m1, t1_, t0], [unit(sn + o0[1] * .15), unit(sn + o1[1] * .15), G[i2][j2][1], G[i][j][1]], [UV(o0[2], o0[3]), UV(o1[2], o1[3]), UV(U[i2], Vv[j2]), UV(U[i], Vv[j])], kc, mat); quad([o0[0], o1[0], m1, m0], [sn] * 4, [uvq[0], uvq[2], uvq[2], uvq[0]], kc * .5, mat)
    def ribbon(s, pts, w, n=None, lift=.45, cell='lamp_cyan', sm=6, frame=True, col=(.10, .115, .14), taper=1.):   # 沿曲線的光紋：發光面＋兩側細框；n＝外側方向（固定或函式）
        P = spline(pts, sm if not s.lite else 3) if sm else np.asarray(pts, float); m = s.M; c = s.A[cell]; N = len(P); L = 0; nf = n if callable(n) else (lambda q: V3(n) if n is not None else V3(q[0], 0, 0)); T = [unit(P[min(i + 1, N - 1)] - P[max(i - 1, 0)]) for i in range(N)]; E = []
        for i in range(N): nn = nf(P[i]); nn = unit(nn - T[i] * (nn @ T[i])); E.append((np.cross(nn, T[i]), nn))
        ww = lambda i: w * m / 2 * (taper + (1 - taper) * min(1, 4 * min(i, N - 1 - i) / N)); vc, hh = (c['v0'] + c['v1']) / 2, (c['v1'] - c['v0']) * .18
        for i in range(N - 1):
            d = np.linalg.norm(P[i + 1] - P[i]); q = lambda j, e, l: P[j] + E[j][0] * ww(j) * e + E[j][1] * l * m; t0, t1 = L / m / 32, (L + d) / m / 32; L += d; f = [q(i, -1, lift), q(i + 1, -1, lift), q(i + 1, 1, lift), q(i, 1, lift)]; uv = np.array([[t0, vc - hh], [t1, vc - hh], [t1, vc + hh], [t0, vc + hh]]); up = newell(f) @ E[i][1] > 0; s.face(f if up else f[::-1], None, uv if up else uv[::-1], 2, (1, 1, 1), True)
            if frame and not s.lite:
                for e in (-1, 1):
                    k0 = 1 + .22 / max(w, .3); f = [q(i, e, lift + .10), q(i + 1, e, lift + .10), q(i + 1, e * k0, lift + .02), q(i, e * k0, lift + .02)]; up = newell(f) @ E[i][1] > 0; s.face(f if up else f[::-1], None, None, 1, V3(col)); f = [q(i, e, lift + .10), q(i + 1, e, lift + .10), q(i + 1, e, lift - .05), q(i, e, lift - .05)]; up = newell(f) @ (E[i][0] * -e) > 0; s.face(f if up else f[::-1], None, None, 1, V3(col) * .6); f = [q(i, e * k0, lift + .02), q(i + 1, e * k0, lift + .02), q(i + 1, e * k0, -.1), q(i, e * k0, -.1)]; up = newell(f) @ (E[i][0] * e) > 0; s.face(f if up else f[::-1], None, None, 1, V3(col))
    def blade(s, A, B, th, n, rows=2, col=None, edge=None, lens=(8, 15), h=(.12, .26), rim=.6, tip=True, u=(0, 1)):   # 刀翼：A 前緣、B 後緣兩條 Rail；th＝半厚（可為函式）；n＝翼面方向
        m = s.M; n = unit(n); col = s.col if col is None else V3(col); edge = col * .55 if edge is None else V3(edge); tf = th if callable(th) else (lambda t: th); K = 40 if not s.lite else 14; T = np.linspace(0, 1, K + 1)
        def off(R_, O, sg, g): return Rail([R_(t) + unit(O(t) - R_(t)) * min(g * m, np.linalg.norm(O(t) - R_(t)) * .3) + n * sg * tf(t) for t in T], raw=True)
        for sg in (1, -1): s.skin(off(A, B, sg, rim), off(B, A, sg, rim), rows, lens, h, .09, .13, col, out=n * sg, u=u)
        def loopstrip(P, Q, cc, out):   # 兩條折線之間的帶
            for i in range(K):
                f = np.array([P[i], P[i + 1], Q[i + 1], Q[i]])
                if area(f) < 1e-10: continue
                nn = newell(f); s.face(f if nn @ out(i) > 0 else f[::-1], None, None, 1, cc)
        for R_, O in ((A, B), (B, A)):
            od = lambda i: unit(R_(T[i]) - O(T[i])); up, dn = off(R_, O, 1, rim), off(R_, O, -1, rim); U_, D_ = [up(t) for t in T], [dn(t) for t in T]; e1 = [R_(t) + n * tf(t) * .42 for t in T]; e2 = [R_(t) - n * tf(t) * .42 for t in T]; loopstrip(U_, e1, edge * 1.5, lambda i: od(i) + n); loopstrip(e1, e2, edge, od); loopstrip(e2, D_, edge * 1.5, lambda i: od(i) - n)
        for t in (0., 1.):   # 兩端封平（不收成針尖）
            a, b = A(t), B(t)
            if np.linalg.norm(a - b) < .05 * m: continue
            f = np.array([a + n * tf(t) * .42, off(A, B, 1, rim)(t), off(B, A, 1, rim)(t), b + n * tf(t) * .42, b - n * tf(t) * .42, off(B, A, -1, rim)(t), off(A, B, -1, rim)(t), a - n * tf(t) * .42]); d = A(t) - A(.5); s.face(f if newell(f) @ d > 0 else f[::-1], None, None, 1, edge)
    # ════ 中式構件
    def roof(s, c, ax, W, D, H, ridge=.5, up=.5, col=(.045, .055, .075), trim=(.36, .05, .03), ribs=1.1, over=0., gold=(.5, .3, .09)):
        """歇山式曲面屋頂。c＝簷口中心；ax＝屋脊方向；W＝垂直屋脊的半寬、D＝沿屋脊半長、H＝高（模型單位）；ridge＝屋脊長比例；up＝翼角起翹（模型單位）"""
        m = s.M; c = V3(c); ax = unit(ax); Y = V3(0, 1, 0); r = np.cross(Y, ax); col, trim, gold = V3(col), V3(trim), V3(gold); rl = D * ridge
        def P(side, a, v):   # side 0/1：長坡；2/3：短坡；a∈[-1,1] 沿簷口；v 0 屋脊→1 簷口
            y = H * (1 - v) ** 1.75; e = abs(a) ** 4 * v ** 3 * up
            if side < 2: sg = 1 if side == 0 else -1; q = c + r * sg * W * v + ax * a * (rl + (D - rl) * v) + Y * (y + e)
            else: sg = 1 if side == 2 else -1; q = c + ax * sg * (rl + (D - rl) * v) + r * a * W * v + Y * (y + e)
            return q + (r * np.sign(a) * 0)
        nv = 5 if not s.lite else 3
        for side in range(4):
            na = 10 if side < 2 else 6; na = na if not s.lite else 4; Va = np.linspace(0, 1, nv + 1); Aa = np.linspace(-1, 1, na + 1); o = [r, -r, ax, -ax][side] + Y
            def nn(a, v): d1 = P(side, min(a + .02, 1), v) - P(side, max(a - .02, -1), v); d2 = P(side, a, min(v + .02, 1)) - P(side, a, max(v - .02, 0)); n = np.cross(d1, d2); n = unit(n) if np.linalg.norm(n) > 1e-12 else unit(o); return n if n @ o > 0 else -n
            for i in range(na):
                for j in range(nv):
                    Q = [(Aa[i], Va[j]), (Aa[i + 1], Va[j]), (Aa[i + 1], Va[j + 1]), (Aa[i], Va[j + 1])]; X = [P(side, *q) for q in Q]; N = [nn(*q) for q in Q]
                    if side > 1 and j == 0: X, N = X[1:], N[1:]
                    f = newell(X) @ o > 0; s.face(X if f else X[::-1], N if f else N[::-1], None, None, col)
                a0, a1 = Aa[i], Aa[i + 1]; lo = lambda a, d, k_: P(side, a, 1) - Y * d * m - o * k_ * m * V3(1, 0, 1); X = [P(side, a0, 1), P(side, a1, 1), lo(a1, .55, .05), lo(a0, .55, .05)]; f = newell(X) @ (o - Y) > 0; s.face(X if f else X[::-1], None, None, 1, gold); X = [lo(a0, .55, .05), lo(a1, .55, .05), lo(a1, .45, 2.2), lo(a0, .45, 2.2)]; f = newell(X)[1] < 0; s.face(X if f else X[::-1], None, None, None, trim)   # 簷口金邊＋簷底
            if not s.lite:
                wv = (rl + (D - rl)) if side < 2 else W; n = int(2 * wv / m / ribs)
                for i in range(1, n): 
                    x = (2 * i / n - 1) * wv; pts = []
                    for v in np.linspace(0, 1, 5):
                        lim = (rl + (D - rl) * v) if side < 2 else W * v
                        if abs(x) <= lim * .995 + 1e-9: a = x / lim if lim else 0; pts.append(P(side, a, v) + nn(a, max(v, .05)) * .05 * m)
                    if len(pts) > 1: s.tube(pts, .17 * m, 5, col * 1.5, 0, caps=False); s.tube([pts[-1], pts[-1] + unit(pts[-1] - pts[-2]) * .16 * m], .21 * m, 6, gold, 1)
        q0, q1 = c + ax * (rl + .15 * m) + Y * H, c - ax * (rl + .15 * m) + Y * H; s.box_o((q0 + q1) / 2 + Y * .3 * m, ax, Y, np.linalg.norm(q0 - q1), 1.1 * m, .7 * m, col * 1.7)   # 正脊
        for e, q in ((1, q0), (-1, q1)): s.tube([q + Y * .3 * m - ax * e * .6 * m, q + Y * .8 * m, q + ax * e * .7 * m + Y * 1.9 * m, q + ax * e * .25 * m + Y * 2.7 * m], [.38 * m, .34 * m, .26 * m, .16 * m], 6, gold, 1, sm=4)   # 鴟吻
        for sa in (1, -1):
            for sr in (1, -1): s.tube([P(0 if sr > 0 else 1, sa, v) + Y * .22 * m for v in np.linspace(.02, 1, 6)] + [P(0 if sr > 0 else 1, sa, 1) + (ax * sa * D + r * sr * W) / (D + W) * .9 * m + Y * .75 * m], [.32 * m, .3 * m, .3 * m, .2 * m], 6, gold * .9, 1)   # 垂脊＋翹角
    def beam(s, p0, p1, up, w0, w1, h0, h1, col=None, mat=None, c=None, plates=None, ends=True):   # 漸縮方樑：p0→p1；w 橫向、h 沿 up；plates＝armor 參數
        p0, p1 = V3(p0), V3(p1); d = unit(p1 - p0); r = unit(np.cross(up, d)); u = np.cross(d, r); col = s.col if col is None else V3(col); V = [p + r * x * w / 2 + u * y * h / 2 for p, w, h in ((p0, w0, h0), (p1, w1, h1)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; q = s.solid(V, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (3, 0, 4, 7)], .25 * s.M if c is None else c, col=col * (.55 if plates else 1), mat=mat)
        if plates is not None: [s.armor(q[0][i], q[1][i], col=col, mat=mat, along=d, **plates) for i in ((1, 2, 3, 4, 5) if ends else (2, 3, 4, 5))]
        return q
    def sweep(s, P, prof, side, col=None, mat=None, sm=0, closed=False, caps=True):   # 沿路徑掃掠一個多邊形截面 [(徑向, 側向)…]；side＝側向的固定方向；稜角分明、沿路徑平滑
        P = spline(P, sm if not s.lite else max(2, sm // 2)) if sm else np.asarray(P, float); n = len(P); side = unit(side); T = [unit(P[min(i + 1, n - 1)] - P[max(i - 1, 0)]) for i in range(n)]
        if closed: T[0] = T[-1] = unit(P[1] - P[-2])
        R_ = [unit(np.cross(side, t)) for t in T]; m = len(prof); k = 1 / s.T; L = 0; C = np.mean(prof, 0)
        for i in range(n - 1):
            mi = [1., 1.]
            for q, j in enumerate((i, i + 1)):   # 轉折處斜接，維持等粗
                e = unit(P[i + 1] - P[i]); mi[q] = 1 / max(.35, abs(e @ T[j]))
            X = lambda j, a, f: P[j] + R_[j] * a[0] * f + side * a[1]; d = np.linalg.norm(P[i + 1] - P[i])
            for a in range(m):
                p, q = prof[a], prof[(a + 1) % m]; nn = np.array([q[1] - p[1], -(q[0] - p[0])]); nn = nn if nn @ ((np.add(p, q)) / 2 - C) > 0 else -nn; N = [unit(R_[j] * nn[0] + side * nn[1]) for j in (i, i, i + 1, i + 1)]; F = [X(i, p, mi[0]), X(i, q, mi[0]), X(i + 1, q, mi[1]), X(i + 1, p, mi[1])]; w = math.dist(p, q) * k; uv = np.array([[L * k, 0], [L * k, w], [(L + d) * k, w], [(L + d) * k, 0]]); ok = newell(F) @ N[0] > 0; s.face(F if ok else F[::-1], N if ok else N[::-1], uv if ok else uv[::-1], mat, col)
            L += d
        if caps and not closed:
            for j, sg in ((0, -1), (n - 1, 1)): F = np.array([P[j] + R_[j] * a[0] + side * a[1] for a in prof]); s.face(F if newell(F) @ T[j] * sg > 0 else F[::-1], None, None, mat, col)
        return P
    def box_o(s, cen, d, up, L, h, w, col=None, mat=None, c=None):   # 任意方向的長方體：L 沿 d、h 沿 up、w 橫向
        cen, d, up = V3(cen), unit(d), unit(up); r = unit(np.cross(up, d)); up = np.cross(d, r); V = [cen + r * x * w / 2 + up * y * h / 2 + d * z * L / 2 for z in (-1, 1) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; return s.solid(V, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (3, 0, 4, 7)], .08 * s.M if c is None else c, col=col, mat=mat)
    def mirror(s, k0, k1=None):   # 把第 k0 面起的零件鏡射到另一舷（x→−x）；文字與方向性圖樣不要放進來
        f = V3(-1, 1, 1); s.F += [(P[::-1] * f, N[::-1] * f, U[::-1], m, c, a) for P, N, U, m, c, a in s.F[k0:k1]]
class Rail:   # 縱向稜線：控制點 → 平滑曲線，以弧長取樣
    def __init__(r, pts, k=10, raw=False, sharp=False): P = np.asarray(pts, float); r.P = P if raw or sharp or len(P) < 3 else spline(P, k); d = np.linalg.norm(np.diff(r.P, axis=0), axis=1); r.s = np.concatenate([[0], np.cumsum(d)]); r.L = r.s[-1] or 1e-9; r.s = r.s / r.L if not raw else np.linspace(0, 1, len(P))
    def __call__(r, t): return np.array([np.interp(t, r.s, r.P[:, i]) for i in range(3)])
    def z(r, z): return r(np.interp(z, r.P[:, 2], r.s) if r.P[-1, 2] > r.P[0, 2] else np.interp(-z, -r.P[:, 2], r.s))   # 依 z 取點
    def by_z(r, n=48): z0, z1 = r.P[0, 2], r.P[-1, 2]; return Rail([r.z(z0 + (z1 - z0) * i / n) for i in range(n + 1)], raw=True)   # 改成 z 等距參數：讓上下兩條稜線的隔框對齊
def arc(c, r, z, a0=0, a1=2 * np.pi, n=96): t = np.linspace(a0, a1, n + 1); return Rail(np.stack([c[0] + r * np.cos(t), c[1] + r * np.sin(t), np.full(n + 1, z)], -1), raw=True)
def spline(P, k=8):   # Catmull-Rom
    P = np.asarray(P, float); Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); O = []
    for i in range(1, len(Q) - 2):
        for t in np.linspace(0, 1, k, endpoint=False): a, b, c, d = Q[i - 1], Q[i], Q[i + 1], Q[i + 2]; O.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(O + [P[-1]])

# ════ 輸出（Blender）：合併、環境遮蔽烘到頂點色、匯出 GLB（只帶材質名稱，貼圖由遊戲共用）
def materials(tex=None):
    import bpy; R = []
    for nm, t in (('ax_hull', 'ax_hull'), ('ax_mech', 'ax_hull'), ('ax_trim', 'ax_trim'), ('ax_white', 'ax_ceram')):
        m = bpy.data.materials.new(nm); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']; b.inputs['Metallic'].default_value = {'ax_hull': .12, 'ax_mech': .85, 'ax_trim': .5, 'ax_white': 0.}[nm]; b.inputs['Roughness'].default_value = {'ax_hull': .5, 'ax_mech': .42, 'ax_trim': .5, 'ax_white': .3}[nm]; R.append(m)
        vc = nt.nodes.new('ShaderNodeVertexColor'); vc.layer_name = 'Color'
        if not tex: nt.links.new(vc.outputs[0], b.inputs['Base Color']); continue
        def img(k, cs): i = nt.nodes.new('ShaderNodeTexImage'); i.image = bpy.data.images.load(f'{tex}/{t}_{k}.jpg', check_existing=True); i.image.colorspace_settings.name = cs; return i
        mx = nt.nodes.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.blend_type = 'MULTIPLY'; mx.inputs[0].default_value = 1; nt.links.new(img('base', 'Non-Color').outputs[0], mx.inputs[6]); nt.links.new(vc.outputs[0], mx.inputs[7]); sep = nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(img('orm', 'Non-Color').outputs[0], sep.inputs[0]); m2 = nt.nodes.new('ShaderNodeMix'); m2.data_type = 'RGBA'; m2.blend_type = 'MULTIPLY'; m2.inputs[0].default_value = 1; nt.links.new(mx.outputs[2], m2.inputs[6]); nt.links.new(sep.outputs[0], m2.inputs[7]); nt.links.new(m2.outputs[2], b.inputs['Base Color'])
        ru = nt.nodes.new('ShaderNodeMath'); ru.operation = 'MULTIPLY'; ru.inputs[1].default_value = {'ax_hull': 1.05, 'ax_mech': .8, 'ax_trim': 1, 'ax_white': .62}[nm]; nt.links.new(sep.outputs[1], ru.inputs[0]); nt.links.new(ru.outputs[0], b.inputs['Roughness']); nm_ = nt.nodes.new('ShaderNodeNormalMap'); nm_.inputs[0].default_value = 1; nt.links.new(img('nrm', 'Non-Color').outputs[0], nm_.inputs[1]); nt.links.new(nm_.outputs[0], b.inputs['Normal'])
        if nm == 'ax_trim': nt.links.new(sep.outputs[2], b.inputs['Metallic']); nt.links.new(img('emi', 'sRGB').outputs[0], b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = 3.
    return R
def slices(k, step):   # 長面沿艦身長軸切段：碎裂時才能沿板縫分開（只切跨越過長的面）
    out = []
    for f in k.F:
        P, N, U, m, c, a = f; z = P[:, 2]
        if len(P) < 3 or area(P) < 1e-10: continue
        if z.max() - z.min() < step * 1.35: out.append(f); continue
        cuts = np.arange(math.ceil(z.min() / step) * step, z.max(), step); A = [np.hstack([P, N, U])]
        for zc in cuts:
            nw = []
            for Q in A:
                for sg in (1, -1):
                    d = (Q[:, 2] - zc) * sg; R = []
                    if d.max() < 1e-6: continue
                    if d.min() > -1e-6:
                        nw.append(Q); break
                    for i in range(len(Q)):
                        x, y, dx, dy = Q[i], Q[(i + 1) % len(Q)], d[i], d[(i + 1) % len(Q)]
                        if dx >= 0: R.append(x)
                        if dx * dy < 0: R.append(x + (y - x) * dx / (dx - dy))
                    if len(R) > 2: nw.append(np.array(R))
            A = nw
        out += [(Q[:, :3], Q[:, 3:6], Q[:, 6:8], m, c, a) for Q in A]
    k.F = out
def mesh(k, name):   # Kit → Blender 網格（自訂法線、UV、頂點色）
    import bpy; V, N, U, C, FL, MI, NA = [], [], [], [], [], [], []
    for P, n, u, m, c, a in k.F:
        if len(P) < 3 or area(P) < 1e-10: continue
        u = np.asarray(u, float); u = u - np.array([math.floor(u[:, 0].min()), math.floor(u[:, 1].min()) if m != 2 else 0])   # 移回 0 附近：打包時才壓得小
        V.append(P); N.append(n); U.append(u); C.append(np.broadcast_to(c, (len(P), 3))); FL.append(len(P)); MI.append(m); NA.append(np.full(len(P), a))
    V, N, U, C, NA = np.vstack(V), np.vstack(N), np.vstack(U), np.vstack(C), np.concatenate(NA); g = lambda A: np.stack([A[:, 0], -A[:, 2], A[:, 1]], -1)
    me = bpy.data.meshes.new(name); FL = np.array(FL); st = np.concatenate([[0], np.cumsum(FL)[:-1]])   # 每面自己的頂點：避免非流形面被 Blender 修掉；匯出時會自動合併相同頂點
    me.vertices.add(len(V)); me.vertices.foreach_set('co', g(V).ravel()); me.loops.add(len(V)); me.loops.foreach_set('vertex_index', np.arange(len(V), dtype=np.int32)); me.polygons.add(len(FL)); me.polygons.foreach_set('loop_start', st.astype(np.int32)); me.polygons.foreach_set('loop_total', FL.astype(np.int32)); me.polygons.foreach_set('material_index', np.array(MI, np.int32)); me.update(calc_edges=True)
    uvl = me.uv_layers.new(name='UVMap'); uvl.data.foreach_set('uv', U.astype(np.float32).ravel()); me.color_attributes.new('Color', 'FLOAT_COLOR', 'CORNER'); me.polygons.foreach_set('use_smooth', np.ones(len(FL), bool)); NN = g(N); NN /= np.linalg.norm(NN, axis=1, keepdims=True) + 1e-12; me.normals_split_custom_set(NN.astype(np.float32)); return me, V, C, NA
def write(out):
    import bpy; bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_yup=True, export_apply=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_image_format='NONE', export_cameras=False, export_lights=False, export_animations=False)
def setcol(me, C): C4 = np.ones((len(C), 4), np.float32); C4[:, :3] = np.clip(C, 0, 1); me.color_attributes['Color'].data.foreach_set('color', C4.ravel()); me.color_attributes.active_color = me.color_attributes['Color']; me.color_attributes.render_color_index = 0
def export(k, name, out, anchors, ao=(9., .38), step=None, seed=None):   # ao＝(距離公尺, 最暗)
    import bpy
    if step: slices(k, step)
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; me, V, C, NA = mesh(k, name); [me.materials.append(m) for m in materials()]; ob = bpy.data.objects.new(name, me); sc.collection.objects.link(ob); aov = np.ones(len(V))
    if ao:
        sc.render.engine = 'CYCLES'; sc.cycles.samples = 48; w = bpy.data.worlds.new('w'); sc.world = w; w.light_settings.distance = ao[0] * k.M; ab = me.color_attributes.new('AO', 'FLOAT_COLOR', 'CORNER'); me.color_attributes.active_color = ab; bpy.context.view_layer.objects.active = ob; ob.select_set(True); sc.render.bake.target = 'VERTEX_COLORS'; sc.render.bake.margin = 0; bpy.ops.object.bake(type='AO'); b = np.zeros(len(V) * 4, np.float32); me.color_attributes['AO'].data.foreach_get('color', b); aov = np.clip(b.reshape(-1, 4)[:, 0] * 1.12, 0, 1); me.color_attributes.remove(me.color_attributes['AO'])
    f = np.where(NA, 1, ao[1] + (1 - ao[1]) * aov if ao else 1); k.shade = f; setcol(me, C * f[:, None])
    if seed is not None:   # 切成 6 段（名稱＿0…＿5）
        k.F = [q for q in k.F if len(q[0]) >= 3 and area(q[0]) >= 1e-10]; AT = atoms(k, cut_planes(k, seed)); st = np.concatenate([[0], np.cumsum([len(q[0]) for q in k.F])]); bpy.data.objects.remove(ob, do_unlink=True); M4 = list(me.materials); nt = len(k.F)
        for a in range(6):
            ids = np.nonzero(AT == a)[0]
            if not len(ids): continue
            sub = Kit(k.M); sub.F = [k.F[i] for i in ids]; m2, V2, C2, _ = mesh(sub, f'{name}_{a}'); setcol(m2, C2 * np.concatenate([f[st[i]:st[i + 1]] for i in ids])[:, None]); [m2.materials.append(q) for q in M4]; sc.collection.objects.link(bpy.data.objects.new(f'{name}_{a}', m2))
    if getattr(k, 'glass', None):   # 穹頂玻璃：單層扁球殼 (x, y0, z, 半徑, 高)；材質名 v3_glass，遊戲端給玻璃著色器
        gv, gn, gf = [], [], []
        for cx, y0, cz, R_, H_ in k.glass:
            nu, nv, b0 = 64, 14, len(gv)
            for j in range(nv + 1):
                for i in range(nu): a, e = 2 * np.pi * i / nu, np.pi / 2 * j / nv; q = V3(math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e)); gv.append(V3(cx, y0, cz) + q * V3(R_, H_, R_)); gn.append(unit(q / V3(R_, H_, R_)))
            for j in range(nv):
                for i in range(nu): a, b = b0 + j * nu + i, b0 + j * nu + (i + 1) % nu; gf.append((a, a + nu, b + nu, b) if j < nv - 1 else (a, b0 + nv * nu, b))
        g2 = bpy.data.meshes.new('GLASS'); g2.from_pydata([(p[0], -p[2], p[1]) for p in gv], [], gf); gm = bpy.data.materials.new('v3_glass'); gm.use_nodes = True; gm.node_tree.nodes['Principled BSDF'].inputs['Alpha'].default_value = .08; gm.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = .05; g2.materials.append(gm); g2.normals_split_custom_set_from_vertices([(q[0], -q[2], q[1]) for q in gn]); sc.collection.objects.link(bpy.data.objects.new('V3_Glass', g2))
    for src, keep in getattr(k, 'extra', []):   # 沿用原模型裡的物件（例：無畏艦的穹頂城市）
        old = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=src); new = [o for o in bpy.data.objects if o not in old]; ks = [o for o in new if o.type == 'MESH' and any(o.name.startswith(q) for q in keep)]; [(setattr(o, 'parent', None)) for o in ks]; [bpy.data.objects.remove(o, do_unlink=True) for o in new if o not in ks]
    for an, p in anchors.items(): e = bpy.data.objects.new(an, None); e.location = (p[0], -p[2], p[1]); sc.collection.objects.link(e)
    me.calc_loop_triangles(); write(out); print(f'{name}: {len(me.loop_triangles)} 三角形、{len(k.F)} 面、{os.path.getsize(out) // 1024} KB、範圍 {np.round(V.min(0), 2)} {np.round(V.max(0), 2)}')

# ════ 碎裂：每個面整片歸給一塊（沿鋼板縫裂開），斷口另外長出凹凸的剖面
PLANS = {'A': (2,), 'B': (1, 3), 'C': (0, 2, 4)}   # 每艘預先切成 6 段；三種斷裂方案各用其中幾個切面，所以碎塊不必另存
def cut_planes(k, seed):   # 5 個與艦身長軸大致垂直的切面 (點, 法線)，由艦艉到艦艏
    V = np.vstack([f[0] for f in k.F]); z0, z1 = V[:, 2].min(), V[:, 2].max(); L = z1 - z0; rg = np.random.default_rng(seed); return [(V3(0, 0, z0 + L * (j / 6 + rg.uniform(-.035, .035))), unit(V3(rg.uniform(-.24, .24), rg.uniform(-.2, .2), 1))) for j in range(1, 6)]
def atoms(k, planes): cen = np.array([f[0].mean(0) for f in k.F]); return np.cumprod([((cen - o) @ n > 0) for o, n in planes], 0).sum(0)   # 每個面屬於第幾段（傾斜的切面交叉時仍依序）
def section(k, o, n, res=40):   # 切面處的實心區域 → 起伏的斷面網格（四個方向都碰得到外殼的格子算在裡面）
    u = unit(np.cross(V3(0, 1, 0), n)); v = np.cross(n, u); S = []
    for f in k.F:
        P = f[0]; d = (P - o) @ n
        if d.min() > 0 or d.max() < 0: continue
        X = [P[i] + (P[(i + 1) % len(P)] - P[i]) * d[i] / (d[i] - d[(i + 1) % len(P)]) for i in range(len(P)) if d[i] * d[(i + 1) % len(P)] < 0]
        if len(X) >= 2: S.append(((X[0] - o) @ u, (X[0] - o) @ v, (X[1] - o) @ u, (X[1] - o) @ v))
    if not S: return []
    S = np.array(S); lo = np.minimum(S[:, :2], S[:, 2:]).min(0); hi = np.maximum(S[:, :2], S[:, 2:]).max(0); h = max(hi - lo) / res; nx, ny = (np.ceil((hi - lo) / h).astype(int) + 1); G = np.zeros((nx, ny), int)
    def hits(a, swap):   # 每條掃描線上的交點
        A = S[:, [1, 0, 3, 2]] if swap else S; m = (np.minimum(A[:, 0], A[:, 2]) <= a) & (np.maximum(A[:, 0], A[:, 2]) > a); B = A[m]; return B[:, 1] + (B[:, 3] - B[:, 1]) * (a - B[:, 0]) / (B[:, 2] - B[:, 0] + 1e-12)
    cx, cy = lo[0] + np.arange(nx) * h, lo[1] + np.arange(ny) * h; IN = np.ones((nx, ny), bool)
    for i, a in enumerate(cx): q = hits(a, False); IN[i] &= (cy >= q.min()) & (cy <= q.max()) if len(q) else False
    for j, a in enumerate(cy): q = hits(a, True); IN[:, j] &= (cx >= q.min()) & (cx <= q.max()) if len(q) else False
    rg = np.random.default_rng(3); a, b = [rg.random((9, 9)) for _ in range(2)]
    def nz(i, j, g, f): x, y = i / f, j / f; x0, y0 = int(x), int(y); fx, fy = x - x0, y - y0; at = lambda p, q: g[p % 9, q % 9]; return (at(x0, y0) * (1 - fx) + at(x0 + 1, y0) * fx) * (1 - fy) + (at(x0, y0 + 1) * (1 - fx) + at(x0 + 1, y0 + 1) * fx) * fy
    amp = max(hi - lo) * .05; W = lambda i, j: o + u * cx[i] + v * cy[j] + n * amp * ((nz(i, j, a, 9.) - .5) * 1.6 + (nz(i, j, b, 3.) - .5) * .7); return [np.array([W(i, j), W(i + 1, j), W(i + 1, j + 1), W(i, j + 1)]) for i in range(nx - 1) for j in range(ny - 1) if IN[i:i + 2, j:j + 2].all()]
def fracture(k, seed, name, full=None, caps=None):   # full 留空：遊戲在載入時自己分塊
    """full：給 Godot 的完整碎塊 GLB（路徑樣板含 {}）；caps：給網頁的斷面 GLB（碎塊在載入時由完整模型分出來）。回傳切面資料"""
    import bpy; PL = cut_planes(k, seed); AT = atoms(k, PL); R = {p: [PL[i] for i in ix] for p, ix in PLANS.items()}; info = {'len': float(max(f[0][:, 2].max() for f in k.F) - min(f[0][:, 2].min() for f in k.F)), 'plans': {p: list(ix) for p, ix in PLANS.items()}, 'planes': [[*map(float, np.round(o, 4)), *map(float, np.round(n, 4))] for o, n in PL], 'cuts': {}}; cen = np.array([f[0].mean(0) for f in k.F]); st = np.concatenate([[0], np.cumsum([len(f[0]) for f in k.F])])
    for plan, pl in R.items():
        idx = sum((AT > i).astype(int) for i in PLANS[plan]); capsF = [section(k, o, n) for o, n in pl]
        for (o, n), q in zip(pl, capsF):   # 斷口位置：給損傷著色器畫焦黑與餘燼
            if q: X = np.vstack(q); c = X.mean(0); info['cuts'].setdefault(plan, []).append([round(float(v), 3) for v in (*c, *n, np.percentile(np.linalg.norm(X - c, axis=1), 95))])
        for path, whole in ((full, True), (caps, False)):
            if not path: continue
            bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; M3 = materials(); brk = bpy.data.materials.new('break_face')
            for ci in range(len(pl) + 1):
                sub = Kit(k.M); fs = [i for i in range(len(k.F)) if idx[i] == ci]; e = bpy.data.objects.new(f'FRAG{ci}', None); c = cen[fs].mean(0); e.location = (c[0], -c[2], c[1]); sc.collection.objects.link(e)
                if whole: sub.F = [k.F[i][:3] + k.F[i][3:] for i in fs]; me, V, C, NA = mesh(sub, f'FRAG{ci}_{name}'); sh = np.concatenate([k.shade[st[i]:st[i + 1]] for i in fs]) if len(k.shade) == st[-1] else 1; setcol(me, C * (sh[:, None] if np.ndim(sh) else 1)); [me.materials.append(m) for m in M3]; sc.collection.objects.link(bpy.data.objects.new(f'FRAG{ci}_{name}', me))
                cp = Kit(k.M); cp.F = [(Q, np.broadcast_to(pl[j][1] * sg, Q.shape), Q[:, :2] * .1, 0, V3(1, 1, 1), True) for j, sg in ((ci - 1, -1), (ci, 1)) if 0 <= j < len(pl) for Q in (capsF[j] if sg > 0 else [q[::-1] for q in capsF[j]])]
                if cp.F: me, V, C, NA = mesh(cp, f'FRAG{ci}_cap'); me.color_attributes.remove(me.color_attributes['Color']); me.uv_layers.remove(me.uv_layers[0]); me.materials.append(brk); sc.collection.objects.link(bpy.data.objects.new(f'FRAG{ci}_cap', me))
            write(path.format(plan))
    return info
def ship_main(build, name, seed, fix, extra=None, frag=True):   # 共用命令列：來源.glb 貼圖夾 輸出.glb [all]
    import sys; src, tex, out = sys.argv[1:4]; an = anchors_of(src); an.update(fix); at = f'{tex}/ax_trim.json'; k = build(at); k.extra = [(src, extra)] if extra else []; V = np.vstack([f[0] for f in k.F]); step = (V[:, 2].max() - V[:, 2].min()) / 28; export(k, name, out, an, step=step, seed=seed if frag else None)
    if len(sys.argv) > 4:
        b = out[:-4]
        if not frag: return
        info = fracture(k, seed, name, None, b + '_caps_{}.glb'); json.dump(info, open(b + '_planes.json', 'w')); l = build(at, True); export(l, name, b + '_lod.glb', {}, ao=(9., .5))
def anchors_of(glb):
    import struct; d = open(glb, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; j = json.loads(d[20:20 + n]); return {x['name']: x.get('translation', [0, 0, 0]) for x in j['nodes'] if x['name'].startswith('HP_')}
