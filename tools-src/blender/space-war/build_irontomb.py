"""鐵墓 v3：骨瘦如柴的巨人，張臂相迎。直接輸出帶骨架與動畫的 GLB（不經 Blender 匯出器；bpy 只用來算遮蔽）。
座標＝遊戲座標：+X 觀眾右手邊、+Y 上、+Z 朝向聯軍；1 單位＝34 公尺，全高約 248（-122～126）。
動畫：idle（24 秒循環：呼吸、張臂、招手、攤手）、strike（0～1 秒＝雙臂舉到頭頂握劍、1～2 秒＝往前下刺；由遊戲依劇情時間定位）。
用法：python build_irontomb.py <輸出.glb>"""
import sys, json, struct, math, numpy as np
rng = np.random.default_rng(11); V = lambda *a: np.array(a, float); nz = lambda v: np.asarray(v, float) / (np.linalg.norm(v) or 1); rad = math.radians
def Rx(a): c, s = math.cos(a), math.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def Ry(a): c, s = math.cos(a), math.sin(a); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def Rz(a): c, s = math.cos(a), math.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
def frame(z, y): z = nz(z); x = nz(np.cross(y, z)); return np.stack([x, np.cross(z, x), z], 1)   # 欄＝X、Y、Z
sm = lambda x: (lambda t: t * t * (3 - 2 * t))(min(max(x, 0.0), 1.0)); mix = lambda a, b, t: a + (b - a) * t
MATS = {   # 名稱: 底色(線性), 金屬, 粗糙, 自發光
    'armor': ((.085, .058, .075), .15, .62, None), 'bone': ((.21, .150, .178), .05, .60, None), 'dark': ((.030, .020, .030), .1, .8, None), 'thorn': ((.15, .075, .078), .1, .6, None),
    'glow': ((.20, .13, .62), .0, .4, (.20, .13, .78)), 'core': ((.8, .7, 1.), .0, .3, (1., .82, 1.)), 'hand': ((.38, .24, .66), .0, .42, (.30, .13, .52))}

# ───── 關節 ─────
J = []; JI = {}
def joint(name, parent, t, R=None): JI[name] = len(J); J.append(dict(name=name, parent=parent, t=np.asarray(t, float), R=np.eye(3) if R is None else R)); return name
def glob(rots=None):
    G = []
    for j in J:
        R = (rots or {}).get(j['name'], j['R']); M = np.eye(4); M[:3, :3] = R; M[:3, 3] = j['t']; G.append(G[JI[j['parent']]] @ M if j['parent'] else M)
    return G
# ───── 網格 ─────
OUT = {m: [] for m in MATS}
def add(P, F, mat, jn, cr=38, flip=False):
    P = np.asarray(P, float); F = np.asarray(F, int); F = F[:, ::-1] if flip else F; a, b, c = P[F[:, 0]], P[F[:, 1]], P[F[:, 2]]; n = np.cross(b - a, c - a); l = np.linalg.norm(n, axis=1); k = l > 1e-9; F, n, l = F[k], n[k], l[k]; OUT[mat].append((P, F, n / l[:, None], l, JI[jn], cr))
def cat(st, n):   # 對站位表做平滑內插
    st = np.asarray(st, float); t = st[:, 0]; T = np.linspace(t[0], t[-1], n); T = np.unique(np.concatenate([T, t])); out = [T]
    for c in range(1, st.shape[1]):
        y = st[:, c]; d = np.diff(y) / np.diff(t); m = np.zeros(len(y)); m[0], m[-1] = d[0], d[-1]
        for i in range(1, len(y) - 1): m[i] = 0 if d[i - 1] * d[i] <= 0 else 2 * d[i - 1] * d[i] / (d[i - 1] + d[i])
        i = np.clip(np.searchsorted(t, T, 'right') - 1, 0, len(t) - 2); h = t[i + 1] - t[i]; u = (T - t[i]) / h; out.append((2 * u**3 - 3 * u**2 + 1) * y[i] + (u**3 - 2 * u**2 + u) * h * m[i] + (-2 * u**3 + 3 * u**2) * y[i + 1] + (u**3 - u**2) * h * m[i + 1])
    return np.stack(out, 1)
def sweep(pts, rx, ry, up, mat, jn, seg=10, n=1.6, M=None, flip=False, cr=38, rot=0.0):
    pts = np.asarray(pts, float); N = len(pts); rx = np.broadcast_to(rx, N); ry = np.broadcast_to(ry, N); T = np.gradient(pts, axis=0); P = []
    for i in range(N):
        t = nz(T[i]); X = nz(np.cross(up, t)); Y = np.cross(t, X)
        for k in range(seg): a = 2 * math.pi * k / seg + rot; c, s = math.cos(a), math.sin(a); P.append(pts[i] + X * rx[i] * math.copysign(abs(c) ** (2 / n), c) + Y * ry[i] * math.copysign(abs(s) ** (2 / n), s))
    F = [];
    for i in range(N - 1):
        for k in range(seg): a, b = i * seg + k, i * seg + (k + 1) % seg; F += [[a, b, b + seg], [a, b + seg, a + seg]]
    c0 = len(P); P += [pts[0], pts[-1]]
    for k in range(seg): F += [[c0, (k + 1) % seg, k], [c0 + 1, (N - 1) * seg + k, (N - 1) * seg + (k + 1) % seg]]
    P = np.array(P); P = P if M is None else P @ M[:3, :3].T + M[:3, 3]; add(P, F, mat, jn, cr, flip)
def spike(a, b, r0, r1, mat, jn, bend=(0, 0, 0), flat=.6, up=(0, 1, .01), seg=6, M=None, flip=False, n=1.5, k=7):
    a, b = np.asarray(a, float), np.asarray(b, float); t = np.linspace(0, 1, k)[:, None]; pts = a + (b - a) * t + np.asarray(bend, float) * 4 * t * (1 - t); r = r0 + (r1 - r0) * t[:, 0] ** .8; u = np.asarray(up, float); u = u if abs(np.dot(nz(u), nz(b - a))) < .97 else V(1, 0, .01); sweep(pts, r, r * flat, u, mat, jn, seg, n, M, flip)
def shard(ol, th, O, U, W, mat, jn, inset=.45, curve=0., ridge=(0, 0), back=.55, flip=False, M=None):
    """刀削般的骨片：邊緣是刃、中央鼓起。ol＝(u,v) 輪廓；U、W＝平面橫軸與正面法線；curve＝沿 u 往後彎。"""
    U, W = nz(U), nz(W); W = nz(W - U * np.dot(U, W)); Vv = np.cross(W, U); ol = np.asarray(ol, float)
    O = np.asarray(O, float); cv = ol[:, 1].mean() if W[2] > .6 and M is not None else 0.; O = O + V(0, cv, 0); ol = ol - V(0, cv)   # 傾斜以骨片中心為支點
    d = np.concatenate([[p + (q - p) * f for f in (0, .5)] for p, q in zip(ol, np.roll(ol, -1, 0))]); c = ol.mean(0) + np.asarray(ridge); R = [d, c + (d - c) * .72, c + (d - c) * inset]; H = [0, .62, 1.]; f = lambda q, h: np.asarray(O, float) + U * q[0] + Vv * q[1] + W * (h - curve * q[0] ** 2); P = []; n = len(d)
    for r, h in zip(R, H): P += [f(q, h * th) for q in r]
    P.append(f(c, th * 1.08)); top = len(P) - 1; b0 = len(P)
    for r, h in zip(R[1:], H[1:]): P += [f(q, -h * th * back) for q in r]
    P.append(f(c, -th * back * 1.05)); bot = len(P) - 1; F = []; rings = [0, n, 2 * n]; bk = [0, b0, b0 + n]; area = np.sum(d[:, 0] * np.roll(d[:, 1], -1) - d[:, 1] * np.roll(d[:, 0], -1)); s = area < 0
    for k in range(n):
        m = (k + 1) % n
        for a, b in zip(rings, rings[1:]): F += [[a + k, a + m, b + m], [a + k, b + m, b + k]]
        F.append([rings[-1] + k, rings[-1] + m, top])
        for a, b in zip(bk, bk[1:]): F += [[a + m, a + k, b + k], [a + m, b + k, b + m]]
        F.append([bk[-1] + m, bk[-1] + k, bot])
    P = np.array(P); P = P if M is None else P @ M[:3, :3].T + M[:3, 3]; add(P, F, mat, jn, 24, flip != s)
MX = np.diag([-1., 1, 1, 1])
def longbone(jn, L, r, e0, e1, mat='bone', z0=0., spur=1., s=1, flat=.62, bow=0.):
    """長骨：細幹、兩端外擴成稜角分明的骨頭與倒鉤（沿局部 +Z）。"""
    st = cat([(0, e0 * .45, e0 * .38), (.03, e0 * .95, e0 * flat), (.09, e0 * .92, e0 * flat * .95), (.2, r * 1.45, r * 1.05), (.36, r, r * .85), (.6, r * .9, r * .8), (.8, r * 1.3, r), (.92, e1 * .9, e1 * flat), (.975, e1, e1 * flat), (1, e1 * .5, e1 * .4)], 17); z = z0 + st[:, 0] * L; b = bow * 4 * st[:, 0] * (1 - st[:, 0]); sweep(np.stack([0 * z, b, z], 1), st[:, 1], st[:, 2], V(0, 1, 0), mat, jn, 10, 1.45)
    for q in (1, -1):
        spike((q * e0 * .7, 0, z0 + L * .06), (q * e0 * 1.55 * spur, -e0 * .25, z0 + L * .20), e0 * .42, .05, mat, jn, up=(0, 1, 0)); spike((q * e1 * .7, 0, z0 + L * .93), (q * e1 * 1.5 * spur, e1 * .2, z0 + L * .80), e1 * .40, .05, mat, jn, up=(0, 1, 0))
    spike((0, e0 * .3, z0 + L * .05), (0, r * .9 + b.max(), z0 + L * .62), e0 * .30, .1, mat, jn, up=(1, 0, 0), flat=.35)   # 背脊
def spur(jn, C, out, axis, s, mat='thorn', M=None):   # Y 形懸空骨刺
    o, a = nz(out), nz(axis); t = nz(np.cross(o, a)); C = np.asarray(C, float); spike(C - o * s * .9, C + o * s * .25, s * .10, s * .24, mat, jn, up=a, k=4, seg=5)
    for q in (1, -1): spike(C + o * s * .05, C + o * s * 1.0 + t * q * s * 1.15, s * .26, .03, mat, jn, up=a, bend=t * q * s * .18, k=5, seg=5)
def ring(jn, C, axis, R, n, s, ph=0., skip=()):
    a = nz(axis); u = nz(np.cross(a, V(.3, 1, .2))); v = np.cross(a, u)
    for k in range(n):
        if k in skip: continue
        q = 2 * math.pi * k / n + ph; o = u * math.cos(q) + v * math.sin(q); spur(jn, np.asarray(C, float) + o * R, o, a, s * (1 + .22 * math.sin(k * 2.4)))

# ───── 身體骨架 ─────
joint('root', None, (0, 0, 0)); joint('pelvis', 'root', (0, 4, 0)); joint('waist', 'pelvis', (0, 8, -1)); joint('thorax', 'waist', (0, 24, 0)); joint('head', 'thorax', (0, 38, -1), Rz(rad(-5)) @ Rx(rad(9)))
joint('ringW', 'pelvis', (0, 10, 0), Rz(rad(7)) @ Rx(rad(8))); joint('chain', 'waist', (0, 0, 0)); joint('legL', 'pelvis', (7, -9, 0)); joint('legR', 'pelvis', (-7, -9, 0))
FL = [.92, 1.0, .95, .76]; PH = (10.8, 8.2, 6.0); TH = (7.8, 6.8, 5.4)
ARMS = {}
def arm(name, parent, off, a, b, hs, side):   # side +1＝+X 側（牠的左手，鏡像）
    joint(name + '_up', parent, off); joint(name + '_fo', name + '_up', (0, 0, a)); joint(name + '_ha', name + '_fo', (0, 0, b)); m = -side
    for i in range(4):
        joint(f'{name}_f{i}0', name + '_ha', (m * (3.9 - 2.55 * i) * hs, .5 * hs * (1 - (i - 1.3) ** 2 * .3), (12.4 - .55 * abs(i - 1) ** 1.6) * hs)); joint(f'{name}_f{i}1', f'{name}_f{i}0', (0, 0, PH[0] * FL[i] * hs)); joint(f'{name}_f{i}2', f'{name}_f{i}1', (0, 0, PH[1] * FL[i] * hs))
    joint(f'{name}_t0', name + '_ha', (m * 3.6 * hs, -1.2 * hs, 3.2 * hs)); joint(f'{name}_t1', f'{name}_t0', (0, 0, TH[0] * hs)); joint(f'{name}_t2', f'{name}_t1', (0, 0, TH[1] * hs)); joint(name + '_grip', name + '_ha', (0, -2.2 * hs, 9 * hs)); ARMS[name] = dict(a=a, b=b, hs=hs, side=side, parent=parent)
for s, q in ((1, 'L'), (-1, 'R')):
    arm('A' + q, 'thorax', (s * 18, 32 + s * 1.0, -1), 42, 45, 1.5, s); arm('B' + q, 'thorax', (s * 12.5, 17, 2), 28, 28, 1.02, s)
    for k in range(3): arm(f'C{k}{q}', 'pelvis', (s * (8.5 + 1.0 * k), 3 - 4.0 * k, -3 - 1.2 * k), 21 - k, 20 - k, .68 - .05 * k, s)

# ───── 姿勢 ─────
def fingers(name, curls, spl, thumb=(18, 20, 18), tspl=48, topp=18):
    m = -ARMS[name]['side']; R = {}
    for i in range(4): R[f'{name}_f{i}0'] = Ry(rad(m * spl * (1.35 - i) )) @ Rx(rad(curls[i][0])); R[f'{name}_f{i}1'] = Rx(rad(curls[i][1])); R[f'{name}_f{i}2'] = Rx(rad(curls[i][2]))
    R[name + '_t0'] = Ry(rad(m * tspl)) @ Rz(rad(-m * 55)) @ Rx(rad(topp)); R[name + '_t1'] = Rx(rad(thumb[1])); R[name + '_t2'] = Rx(rad(thumb[2])); return R
def reach(name, G, wrist, pole, f, dors, R):
    A = ARMS[name]; P = G[JI[A['parent']]]; S = (P @ np.append(J[JI[name + '_up']]['t'], 1))[:3]; W = np.asarray(wrist, float); d = W - S; L = np.linalg.norm(d); L2 = min(L, A['a'] + A['b'] - .05); d = d / L; u, b = A['a'], A['b']; ca = (u * u + L2 * L2 - b * b) / (2 * u * L2); p = np.asarray(pole, float); p = nz(p - d * np.dot(p, d)); E = S + d * u * ca + p * u * math.sqrt(max(0, 1 - ca * ca)); W = S + d * L2
    Fu, Ff, Fh = frame(E - S, -p), frame(W - E, -p), frame(f, np.asarray(dors, float)); R[name + '_up'] = P[:3, :3].T @ Fu; R[name + '_fo'] = Fu.T @ Ff; R[name + '_ha'] = Ff.T @ Fh; return R
OPEN = [(-9, 13, 12), (-3, 18, 16), (4, 25, 20), (12, 32, 25)]; BECK = [(48, 62, 40), (58, 70, 46), (64, 74, 48), (68, 76, 50)]; LIMP = [(16, 26, 20), (22, 32, 24), (28, 38, 28), (34, 42, 30)]; FIST = [(80, 95, 60)] * 4; CLAW = [(-14, 38, 34), (-10, 42, 38), (-6, 46, 40), (0, 50, 42)]
def blend(a, b, t): return [tuple(mix(x, y, t) for x, y in zip(p, q)) for p, q in zip(a, b)]
def pose(t=None, s0=0., s1=0.):
    """t＝idle 秒數（24 秒一圈）；s0＝舉臂 0～1、s1＝下刺 0～1"""
    w = 0 if t is None else 2 * math.pi * t / 24; k = 0 if t is None else 1; o = lambda n, p=0.: k * math.sin(n * w + p); R = {}; still = 1 - s0
    R['waist'] = Rx(rad(-1.5 * o(2) - 5 * s0 + 16 * s1)) @ Rz(rad(1.2 * o(1))); R['thorax'] = Rx(rad(-2.2 * o(2, .5) - 6 * s0 + 14 * s1)) @ Ry(rad(3.0 * o(1, 1.) * still)); R['head'] = Rz(rad(mix(-5 + 5 * o(1, 2.2), 0, s0))) @ Rx(rad(9 + 2.5 * o(2, 1.4) + 9 * s1)) @ Ry(rad(5 * o(1, .3) * still))
    R['ringW'] = Rz(rad(7)) @ Rx(rad(8)) @ Ry(w); R['chain'] = Ry(-w); R['legL'] = Rz(rad(.8 * o(1))) @ Rx(rad(1.2 * o(1, .7))); R['legR'] = Rz(rad(.8 * o(1))) @ Rx(rad(1.2 * o(1, 2.)))
    G = glob(R); win = lambda a, b: 0 if t is None else sm((t - a) / 1.6) * (1 - sm((t - b) / 1.8)); hug = win(12.5, 18.5); taunt = win(18.0, 21.5)
    def beckon(t0, i): return 0 if t is None else sum(sm((t - t0 - q * 2.1 - (3 - i) * .16) / .75) * (1 - sm((t - t0 - q * 2.1 - .95 - (3 - i) * .13) / .8)) for q in (0, 1))
    for q, s in (('L', 1), ('R', -1)):
        n = 'A' + q   # 主臂：一高一低。左手高舉、掌心向前；右手低垂前伸、掌心向上招手
        if s > 0: W, pl, f, d = V(88 + 3 * o(1) + 5 * hug, 88 + 3.5 * o(1, .8) + 3 * hug, 21 + 6 * hug), V(.1, -1, -.55), V(.50 + .12 * hug, .84, .10 + .16 * o(1, 1.)), V(.28, -.18, -.95); C = [blend([OPEN[i]], [(-16, 4, 5)], .7 * hug)[0] for i in range(4)]; C = [(c[0] + 4 * o(2, i * .55), c[1] + 5 * o(2, .4 + i * .55), c[2]) for i, c in enumerate(C)]; sp = 13 + 5 * hug
        else: W, pl, f, d = V(-85 - 7 * hug + 2.5 * o(1, 2.), 58 + 3 * o(1, 2.6) + 18 * hug, 33), V(-.1, -1, -.5), V(-.74, .34 + .16 * hug, .44), V(.12, -.52, -.84); C = [blend([OPEN[i]], [BECK[i]], beckon(4.2, i))[0] for i in range(4)]; C = [(c[0] + 3 * o(2, i * .5), c[1] + 4 * o(2, i * .5), c[2]) for i, c in enumerate(C)]; sp = 11 + 6 * hug
        if s0 > 0:   # 舉劍：雙手在頭頂相會、握柄；再往前下刺
            a = s1 * rad(40); g = V(s * 1.5, 88 + 78 * math.cos(a) + 3 * s, 78 * math.sin(a) + 3); fg = nz(V(-s * .75, .15, .65)); dg = nz(V(s * .72, .1, .69) ); Wg = g - frame(fg, dg) @ V(0, -2.2, 9) * ARMS[n]['hs']; arc = math.sin(math.pi * s0) * 26; W = mix(W, Wg, s0) + V(s * arc, 0, 0); f = nz(mix(nz(f), fg, s0)); d = nz(mix(nz(d), dg, s0)); pl = mix(pl, V(s * 1., -.1, -.5), s0); C = blend(C, FIST, sm((s0 - .55) / .4)); sp = mix(sp, 1, s0)
        reach(n, G, W, pl, f, d, R); R.update(fingers(n, C, sp, tspl=mix(50, 28, s0), topp=mix(8, 50, s0)))
        n = 'B' + q   # 第二對：貼身攤手，「來啊」時掌心往上一抬
        W = V(s * (49 + 2 * o(1, 1. + s) + 4 * taunt), 35 + 2 * o(2, s) + 7 * taunt + (3 if s > 0 else 0), 27 + 3 * taunt); C = [(c[0] - 6 * taunt + 4 * o(2, i * .6 + s), c[1] - 6 * taunt + 4 * o(2, i * .6), c[2]) for i, c in enumerate(OPEN)]
        reach(n, G, W, V(s * .35, -1, -.3), V(s * .82, .22 - .22 * taunt, .42), V(s * .12, -.72, -.62), R); R.update(fingers(n, C, 13 + 5 * taunt, tspl=56, topp=2))
        for j in range(3):   # 髖部垂手：掌心朝前、五指如爪
            n = f'C{j}{q}'; a = o(1, j * 1.1 + s); X = [(37, -15, 14), (33, -36, 9), (22, -51, 3)][j]; reach(n, G, V(s * (X[0] + 1.5 * a), X[1] + 1.8 * o(2, j + s), X[2] + 2 * a), V(s * 1, .25, -.7), V(s * (.62 - .2 * j), -.78, .30), V(s * .15, -.25, -1), R); R.update(fingers(n, [(c[0] + 6 * o(2, i * .7 + j), c[1], c[2]) for i, c in enumerate(CLAW if (j + s) % 2 else LIMP)], 11, tspl=46, topp=12))
    return R
REST = pose(0.0); 
for j in J: j['R'] = REST.get(j['name'], j['R'])
G0 = glob()

# ───── 雕刻：手 ─────
def hand(name):
    hs, s = ARMS[name]['hs'], ARMS[name]['side']; M = np.diag([hs * (-s), hs, hs, 1.]); fl = s > 0; j = name + '_ha'; tip = 'hand'
    for x, z, r in ((2.6, 1.6, 1.7), (.2, 1.2, 1.9), (-2.2, 1.7, 1.6), (1.4, 3.4, 1.4), (-1.0, 3.5, 1.4)): sweep([(x, .2, z - r), (x * 1.02, .35, z), (x * 1.05, .2, z + r)], [r * .55, r, r * .55], [r * .45, r * .7, r * .45], V(0, 1, 0), 'bone', j, 7, 1.5, M, fl)   # 腕骨
    for i in range(4):   # 掌骨：扇形、中段極細，露出掌心的光
        a, b = V(2.7 - 1.75 * i, .1, 4.6), V(3.9 - 2.55 * i, .5 * (1 - (i - 1.3) ** 2 * .3), 11.8 - .55 * abs(i - 1) ** 1.6); T = np.linspace(0, 1, 9); prof = np.interp(T, [0, .1, .35, .65, .9, 1], [.5, .95, .50, .46, 1.0, .4]); sweep(a + (b - a) * T[:, None] + V(0, -.15, 0) * (4 * T * (1 - T))[:, None], prof, prof * .85, V(0, 1, 0), 'bone', j, 7, 1.5, M, fl)
    sweep([(-.1, .75, 3.0), (0, 1.05, 5.5), (.1, 1.05, 8.6), (.1, .85, 11.0)], [1.6, 2.9, 3.7, 3.3], [.12, .22, .22, .08], V(0, 1, 0), 'hand', j, 10, 1.7, M, fl)   # 掌心的光：在掌骨後面，從骨縫透出來
    for x0, x1 in ((2.6, 3.9), (-2.0, -3.6)): spike((x0, -.5, 3.6), (x1, -1.0, 10.6), .75, .3, 'bone', j, M=M, flip=fl, flat=.7, bend=(0, -.5, 0))   # 掌緣
    shard([(-.6, 0), (.7, .4), (1.0, 4), (.2, 8.5), (-.9, 4.2)], .5, (0, 1.7, 3.6), (-1, 0, 0), (0, 1, 0), 'armor', j, M=M, flip=fl)
    for i in range(5):
        Ls = [PH[q] * FL[i] for q in range(3)] if i < 4 else list(TH); r = (.66, .72, .66, .56, .78)[i]
        for q in range(3):
            jn = f'{name}_f{i}{q}' if i < 4 else f'{name}_t{q}'; L, k = Ls[q], (1, .86, .70)[q] * r; T = np.linspace(0, 1, 10)
            if q < 2: pr = np.interp(T, [0, .06, .2, .5, .8, .94, 1], [.45, 1.18, .92, .58, .66, 1.10, .35]) * k; pts = np.stack([0 * T, .28 * np.sin(np.pi * T), .35 + T * (L - .7)], 1); sweep(pts, pr, pr * .82, V(0, 1, 0), 'bone', jn, 8, 1.32, M, fl)
            else: L *= 1.35; pr = np.interp(T, [0, .06, .2, .55, 1], [.6, 1.25, .85, .55, .03]) * k; pts = np.stack([0 * T, .5 * np.sin(np.pi * T) - .9 * T ** 2, .35 + T * L], 1); c = 5; sweep(pts[:c + 1], pr[:c + 1], pr[:c + 1] * .82, V(0, 1, 0), 'bone', jn, 8, 1.32, M, fl); sweep(pts[c - 1:], pr[c - 1:] * 1.06, pr[c - 1:] * .9, V(0, 1, 0), tip, jn, 8, 1.32, M, fl)   # 爪尖
            if q < 2 and hs > .7: spike((0, k * .9, L * .92), (0, k * 2.0, L * .72), k * .55, .04, 'bone', jn, up=(1, 0, 0), M=M, flip=fl, k=4, seg=5)   # 指節上的骨刺
for n, A in ARMS.items():
    hand(n); a, b = A['a'], A['b']; big = n[0] == 'A'; k = {'A': 1., 'B': .66, 'C': .44}[n[0]]
    longbone(n + '_up', a - 4 * k, 1.9 * k, 4.8 * k, 5.6 * k, 'bone' if not big else 'armor', 2 * k, 1.05, bow=.8 * k)
    longbone(n + '_fo', b - 5.5 * k, 1.55 * k, 5.0 * k, 3.1 * k, 'bone', 2.4 * k, 1.1, bow=1.0 * k)
    T = np.linspace(0, 1, 11); pr = np.interp(T, [0, .08, .3, .7, .93, 1], [.4, 1.25, .7, .6, 1.1, .3]) * k; sweep(np.stack([(2.6 + 1.3 * np.sin(np.pi * T)) * k * -A['side'], -.9 * k + 0 * T, 5 * k + T * (b - 10 * k)], 1), pr, pr * .8, V(0, 1, 0), 'bone', n + '_fo', 7, 1.5)   # 尺骨：與橈骨之間留縫
    if big:
        ring(n + '_fo', (0, 0, -1.2), (0, 0, 1), 9.4, 9, 2.9, .3, skip=(2,)); ring(n + '_up', (0, 0, 1.5), (0, 0, 1), 9.0, 8, 2.6, .1, skip=(5,)); ring(n + '_ha', (0, 0, -1.5), (0, 0, 1), 5.2, 7, 1.6)
        for q in (1, -1): shard([(-1, 0), (3.2, 3), (4.6, 12), (2.8, 24), (.4, 13), (-1.4, 6)], 1.1, (q * 1.2, 1.4, 5), (q, .5, 0), nz(V(q * .4, 1, 0)), 'armor', n + '_fo', M=None) if False else spike((q * 2.6, .8, 4), (q * 1.4, 2.2, 27), 2.0, .1, 'armor', n + '_fo', up=(0, 1, 0), flat=.4, bend=(q * 1.0, .6, 0))
    elif n[0] == 'B': ring(n + '_fo', (0, 0, -.6), (0, 0, 1), 5.6, 7, 1.7, .4)

# ───── 雕刻：軀幹（世界座標 → 各關節） ─────
def W(jn): M = np.eye(4); M[:3, 3] = 0; return M
B0 = {}
def body(jn): return np.linalg.inv(G0[JI[jn]]) if jn != 'head' else np.linalg.inv(np.block([[np.eye(3), G0[JI['head']][:3, 3:]], [np.zeros((1, 3)), np.ones((1, 1))]]))
def vert(jn, C, s, back=1., tr=1.):
    M = body(jn); C = np.asarray(C, float); sweep([C + V(0, h * s, 0) for h in (-.62, -.42, 0, .42, .62)], V(.62, 1, .66, 1, .6) * s, V(.5, .82, .56, .82, .5) * s, V(0, 0, 1), 'bone', jn, 9, 1.7, M)
    spike(C + V(0, 0, -.5 * s), C + V(0, -.9 * s, -2.7 * s * back), .62 * s, .05, 'bone', jn, up=(1, 0, 0), M=M, flat=.45)
    for q in (1, -1): spike(C + V(q * .6 * s, 0, -.2 * s), C + V(q * 2.3 * s * tr, .55 * s, -.9 * s), .5 * s, .04, 'bone', jn, M=M, flat=.7)
for i in range(6): y = 11 + i * 4.5; vert('pelvis' if i < 1 else 'waist', (0, y, -1.8 + .9 * math.sin(i * .6)), 2.9 - .14 * i if i < 3 else 2.35 + .12 * (i - 2), 1.1, 1.1 - .1 * i)
T = np.linspace(0, 1, 12); sweep(np.stack([0 * T, 8 + 30 * T, -1 + .9 * np.sin(T * 3)], 1), .85, .85, V(0, 0, 1), 'glow', 'waist', 6, 2, body('waist'))   # 脊髓：骨節之間透出紫光
for i in range(7): vert('thorax', (0, 38.5 + i * 4.6, -5.5 + .16 * (i - 3) ** 2), 2.6, 1.25, .8)
for i in range(3): vert('thorax', (0, 70.5 + i * 2.7, -2.4), 1.9 - .15 * i, 1.0, 1.2)
RW = [8.5, 12.2, 14.6, 15.4, 14.6, 12.4, 9.4]
for i, w in enumerate(RW):   # 肋骨：薄刃、由脊椎繞到前方，中央敞開
    for s in (1, -1):
        e = (142, 150, 150, 146, 138, 118, 96)[i]; ph = np.radians(np.linspace(10, e, 20)); y = 68 - 4.7 * i - 12.5 * (ph / math.pi) ** 1.3 * (1 - .04 * i); D = .60 * w + 1.6; u = np.linspace(0, 1, 20); p = np.stack([s * w * np.sin(ph) ** .85, y, -2.6 - D * np.cos(ph)], 1); pr = np.interp(u, [0, .12, .5, .85, 1], [.9, 1.3, 1.4, 1.1, .05]); sweep(p, pr * .42, pr, V(0, 1, 0), 'bone', 'thorax', 7, 1.5, body('thorax'))
        if 0 < i < 6: spike(p[9], p[9] + V(s * 3.4, -2.6, -1.5), .75, .04, 'bone', 'thorax', M=body('thorax'), k=4, seg=5)
bt = body('thorax')
sweep([(0, 35, -1), (0, 41, .5), (0, 50, 1.6), (0, 58, 1.8), (0, 66, .5), (0, 70, -1)], [.4, 2.6, 5.0, 6.0, 4.4, 1], [.3, 2.2, 4.0, 4.2, 2.8, .6], V(0, 0, 1), 'glow', 'thorax', 8, 1.25, bt, cr=20)   # 胸腔內的紫晶
for s in (1, -1):
    shard([(1.4, 47), (2.6, 51), (4.4, 57), (4.8, 62), (3.0, 60), (1.8, 55)], 1.0, (0, 0, 6.4), (s, 0, .0), (0, 0, 1), 'glow', 'thorax', .5, .02, M=bt, flip=s < 0) if s > 0 else shard([(-1.4, 47), (-2.6, 51), (-4.4, 57), (-4.8, 62), (-3.0, 60), (-1.8, 55)], 1.0, (0, 0, 6.4), (1, 0, 0), (0, 0, 1), 'glow', 'thorax', .5, .02, M=bt)
    def P2(ol): return [(s * a, b) for a, b in ol]
    shard(P2([(1.0, 55), (5.0, 63), (14, 71), (22, 75.5), (16.5, 68), (8.6, 61.5), (3.4, 53), (1.2, 47)]), 1.7, (0, 0, 8.6), (1, 0, 0), (0, .10, 1), 'armor', 'thorax', .4, .012, M=bt)   # 鎖骨到胸口的 V 形大骨片
    shard(P2([(9, 64), (12, 77), (17, 85), (21, 80), (30, 84), (25, 74), (29, 65), (20, 66), (17, 57)]), 2.6, (0, 0, -1.5), (1, 0, 0), (0, .15, 1), 'armor', 'thorax', .35, .008, M=bt)   # 肩胛：破碎外翻
    shard(P2([(13, 68), (15, 75), (18.5, 78), (23, 75.5), (21.5, 70), (17.5, 67)]), .9, (0, 0, .9), (1, 0, 0), (0, .15, 1), 'glow', 'thorax', .5, .008, M=bt)
    shard(P2([(4, 72), (10, 80), (14, 92), (15, 80), (13, 71), (8, 66)]), 1.6, (0, 0, -5.5), (1, 0, 0), (0, 0, 1), 'bone', 'thorax', .4, .01, M=bt)
    for h, x, l in ((62, 6, 21), (53, 6, 17), (45, 5, 12)): shard(P2([(x, h), (x + l * .5, h + 3), (x + l, h - 5), (x + l * .55, h - 4), (x + l * .35, h - 10), (x + 1, h - 5)]), 1.1, (0, 0, -9), (1, 0, 0), (0, 0, 1), 'armor', 'thorax', .4, .02, M=bt)   # 背後的翼狀骨片
sweep([(0, 45, 9.6), (0, 51, 10.6), (0, 55, 10.7), (0, 63, 9.2)], [.05, 1.1, 1.25, .05], [.05, .5, .55, .05], V(0, 0, 1), 'core', 'thorax', 6, 1.2, bt, cr=15)
# 兜帽：高聳、向後微彎的尖錐；臉的位置是空的，只有一道豎縫的光
bh = body('head'); st = cat([(72, 5.0, 4.0, -1), (75, 10.5, 7.0, -.8), (79, 12.2, 8.2, -.4), (85, 10.4, 8.0, 0), (93, 7.2, 6.4, -.2), (103, 4.6, 4.4, -1.0), (114, 2.3, 2.3, -2.4), (126, .05, .05, -4.6)], 22); sweep(np.stack([0 * st[:, 0], st[:, 0], st[:, 3]], 1), st[:, 1], st[:, 2], V(0, 0, 1), 'armor', 'head', 14, 1.45, bh, cr=26)
shard([(0, 107), (4.0, 92), (6.9, 82), (4.4, 74), (0, 69.5), (-4.4, 74), (-6.9, 82), (-4.0, 92)], .7, (0, 0, 7.5), (1, 0, 0), (0, .10, 1), 'dark', 'head', .4, .03, M=bh)
sweep([(0, 73, 9.6), (0, 81, 9.4), (0, 86, 8.9), (0, 101, 6.6)], [.05, .95, .8, .04], [.05, .45, .4, .04], V(0, 0, 1), 'core', 'head', 6, 1.2, bh, cr=15)
for s in (1, -1):
    P2 = lambda ol: [(s * a, b) for a, b in ol]
    shard(P2([(1.4, 104), (5.8, 92), (10.5, 82), (13.8, 73), (9.0, 77), (6.8, 68), (4.6, 79), (2.7, 91)]), 1.7, (0, 0, 8.6), (1, 0, 0), (s * .22, .12, 1), 'armor', 'head', .4, .03, M=bh)   # 兩側垂簷
    shard(P2([(9, 86), (15.5, 83), (19.5, 73), (14.5, 76), (12.5, 69), (9.5, 77)]), 1.4, (0, 0, 1.5), (1, 0, 0), (0, .1, 1), 'armor', 'head', .4, .02, M=bh)
    shard(P2([(2.6, 97), (5.2, 89), (8.4, 81), (5.6, 85), (3.4, 91)]), .5, (0, 0, 10.1), (1, 0, 0), (s * .22, .12, 1), 'glow', 'head', .5, .03, M=bh)
for k in range(9): a = rad(-160 + 40 * k); spike((7 * math.sin(a), 76, 5 * math.cos(a) - 1), (13 * math.sin(a), 66 - 2 * (k % 2), 9.5 * math.cos(a) - 2), 1.6, .05, 'armor', 'head', M=bh, up=(math.cos(a), 0, -math.sin(a)), flat=.4)
# 骨盆：外翻的腸骨翼
bp = body('pelvis')
for s in (1, -1):
    P2 = lambda ol: [(s * a, b) for a, b in ol]
    shard(P2([(2, 5), (7, 12.5), (14, 17), (21, 16.5), (18, 10), (21.5, 5), (15, 2.5), (14, -5), (8, -8), (5, -2)]), 2.4, (0, 0, .5), (1, 0, 0), (s * -.15, .25, 1), 'bone', 'pelvis', .38, .014, M=bp); shard(P2([(6, 5), (10, 10.5), (15, 12), (13.5, 6.5), (11.5, 1), (8, -1)]), .8, (0, .3, 2.5), (1, 0, 0), (s * -.15, .25, 1), 'glow', 'pelvis', .5, .014, M=bp)
    for k, (x, L, z, w, fl_) in enumerate(((13, 34 + 7 * s, 1.0, 4.4, 15), (9.5, 58 - 5 * s, -5.0, 4.6, 8), (4.6, 40, -6.5, 4.0, 3), (9.0, 22 - 3 * s, 6.0, 3.0, 5))):   # 殘破的骨裙：由髖部外翻、長短不一
        u = np.linspace(0, 1, 13); jag = V(1, 1.15, .92, 1.1, .8, .96, .66, .82, .5, .62, .34, .2, .02) * w; X = x + fl_ * u ** 1.6; sweep(np.stack([s * X, 3 - L * u, z + (-4 if z < 0 else 3) * u ** 2], 1), jag, .9 - .75 * u, V(s * .2, 0, 1), 'armor' if k % 2 == 0 else 'thorn', 'pelvis', 8, 1.15, bp, cr=20)
        for h in (3, 6): q = V(s * (X[h] + jag[h] * .7), 3 - L * u[h], z); spike(q, q + V(s * w * 1.1, -L * .16, 0), 1.1, .04, 'armor', 'pelvis', up=(0, 0, 1), M=bp, flat=.4)
    spike((s * 12.6, -2, 2.6), (s * 17, -26, 3.6), .5, .04, 'glow', 'pelvis', up=(0, 0, 1), M=bp)
shard([(-3, 6), (3, 6), (4, -2), (1.6, -11), (0, -30), (-1.6, -11), (-4, -2)], 1.8, (0, 0, 3.6), (1, 0, 0), (0, 0, 1), 'armor', 'pelvis', .4, M=bp); sweep([(0, 5, 5.6), (0, 0, 6.0), (0, -9, 5.4), (0, -24, 4.4)], [.05, .8, .5, .04], [.05, .3, .3, .03], V(0, 0, 1), 'glow', 'pelvis', 6, 1.3, bp)
# 腿：兩支並攏、極長的骨錐
for q, s in (('L', 1), ('R', -1)):
    j = 'leg' + q; M = body(j); st = cat([(0, 2.6, 2.4), (.05, 5.0, 3.8), (.2, 5.6, 4.6), (.45, 4.0, 3.6), (.75, 2.6, 2.6), (.92, 4.2, 3.6), (1, 2.0, 1.8)], 16); y = -5 - 55 * st[:, 0]; x = s * (7.6 - 1.6 * st[:, 0]); sweep(np.stack([x, y, 2.6 * np.sin(np.pi * st[:, 0])], 1), st[:, 1], st[:, 2], V(0, 0, 1), 'armor', j, 11, 1.45, M)
    spike((s * 7.4, -8, 5.2), (s * 6.2, -57, 3.4), 1.0, .1, 'glow', j, up=(0, 0, 1), M=M, bend=(0, 0, 2.2), flat=.4); P2 = lambda ol: [(s * a, b) for a, b in ol]; shard(P2([(6, -52), (9.4, -58), (7.6, -68), (6, -72), (4.4, -68), (3, -58)]), 1.7, (0, 0, 3.4), (1, 0, 0), (0, 0, 1), 'bone', j, .4, M=M)   # 膝
    for dx, r, m in ((0, 1.9, 'armor'), (3.1, 1.0, 'bone')):
        st = cat([(0, r * .8, r * .7), (.06, r * 1.9, r * 1.6), (.22, r * 1.35, r * 1.35), (.6, r * .8, r * .8), (.9, r * 1.25, r * 1.1), (1, r * .5, r * .5)], 14); sweep(np.stack([s * (6 + dx - 2.6 * st[:, 0] - dx * .55 * st[:, 0]), -64 - 44 * st[:, 0], 1 - 3 * st[:, 0]], 1), st[:, 1], st[:, 2], V(0, 0, 1), m, j, 8, 1.5, M)
    spike((s * 7.0, -68, .5), (s * 4.6, -103, -1.6), .55, .1, 'glow', j, up=(0, 0, 1), M=M); shard(P2([(.8, -103), (6.0, -103), (5.4, -111), (3.6, -122), (2.0, -112)]), 1.5, (0, 0, -1.5), (1, 0, 0), (0, .25, 1), 'armor', j, .4, M=M); spike((s * 3.4, -108, -3), (s * 3.8, -113, -9), 1.3, .05, 'bone', j, M=M, up=(1, 0, 0))
# 懸浮的骨環與骨鏈
ring('ringW', (0, 0, 0), (0, 1, 0), 33, 34, 2.7, 0, skip=(5, 6, 17, 27))
for k in range(46): u = k / 45; a = u * math.pi * 3.1 + .6; r = 29 - 5 * u + 3 * math.sin(u * 9); C = V(r * math.sin(a), 2 + 78 * u, r * math.cos(a)); T_ = V(math.cos(a), .32, -math.sin(a)); s_ = 2.0 * (1 - .3 * u); spike(C - nz(T_) * s_ * .5, C + nz(T_) * s_ * .5, s_ * .55, s_ * .75, 'bone', 'chain', up=(0, 1, 0), k=3, seg=6, flat=.8); spike(C, C + V(math.sin(a), .25, math.cos(a)) * s_ * 1.7, s_ * .45, .03, 'bone', 'chain', up=(0, 1, 0), k=3, seg=5)

# ───── 轉成頂點緩衝：摺角法線＋遮蔽 ─────
import bpy; from mathutils import Vector; from mathutils.bvhtree import BVHTree
AV, AF, base = [], [], 0; BUF = {}
for m, L in OUT.items():
    PP, NN, JJ, II, vb = [], [], [], [], 0
    for P, F, fn, l, ji, cr in L:
        M = G0[ji]; inc = [[] for _ in P]
        for i, f in enumerate(F):
            for v in f: inc[v].append(i)
        c = math.cos(rad(cr)); key = {}; idx = []
        for i, f in enumerate(F):
            for v in f:
                q = [k for k in inc[v] if fn[k] @ fn[i] > c]; n = nz((fn[q] * l[q, None]).sum(0)); k = (v, tuple(np.round(n, 2)))
                if k not in key: key[k] = len(PP); PP.append(M[:3, :3] @ P[v] + M[:3, 3]); NN.append(M[:3, :3] @ n); JJ.append(ji)
                idx.append(key[k])
        II += idx; w = P @ M[:3, :3].T + M[:3, 3]; AV += w.tolist(); AF += (F + base).tolist(); base += len(P)
    if PP: BUF[m] = [np.array(PP, 'f4'), np.array(NN, 'f4'), np.array(JJ, 'u2'), np.array(II, 'u4')]
bvh = BVHTree.FromPolygons(AV, AF); D = rng.normal(size=(22, 3)); D /= np.linalg.norm(D, axis=1)[:, None]
def ao(P, N):
    o = np.ones(len(P))
    for i, (p, n) in enumerate(zip(P, N)):
        h = 0; q = Vector(p + n * .12)
        for d in D:
            d = d if d @ n > 0 else -d; r = bvh.ray_cast(q, Vector(d), 16.); h += 0 if r[0] is None else (1 - r[3] / 16.) * 1.
        o[i] = max(0, 1 - 1.25 * h / len(D))
    return o
tris = sum(len(b[3]) for b in BUF.values()) // 3; print('三角形', tris, '頂點', sum(len(b[0]) for b in BUF.values()), '關節', len(J))

# ───── GLB ─────
bin_ = bytearray(); views, acc = [], []
def put(a, typ, ct, target=None, mm=False, norm=False):
    while len(bin_) % 4: bin_.append(0)
    a = np.ascontiguousarray(a); views.append({'buffer': 0, 'byteOffset': len(bin_), 'byteLength': a.nbytes, **({'target': target} if target else {})}); bin_.extend(a.tobytes()); e = {'bufferView': len(views) - 1, 'componentType': ct, 'count': len(a), 'type': typ}
    if mm: e['min'] = np.atleast_1d(a.min(0)).tolist(); e['max'] = np.atleast_1d(a.max(0)).tolist()
    if norm: e['normalized'] = True
    acc.append(e); return len(acc) - 1
def quat(R):
    t = np.trace(R)
    if t > 0: s = math.sqrt(t + 1) * 2; q = [(R[2, 1] - R[1, 2]) / s, (R[0, 2] - R[2, 0]) / s, (R[1, 0] - R[0, 1]) / s, s / 4]
    else:
        i = int(np.argmax(np.diag(R))); j, k = (i + 1) % 3, (i + 2) % 3; s = math.sqrt(max(1e-12, 1 + R[i, i] - R[j, j] - R[k, k])) * 2; q = [0] * 4; q[i] = s / 4; q[j] = (R[j, i] + R[i, j]) / s; q[k] = (R[k, i] + R[i, k]) / s; q[3] = (R[k, j] - R[j, k]) / s
    q = np.array(q); return q / np.linalg.norm(q)
nodes = [{'name': j['name'], 'translation': j['t'].tolist(), 'rotation': quat(j['R']).tolist()} for j in J]
for i, j in enumerate(J):
    if j['parent']: nodes[JI[j['parent']]].setdefault('children', []).append(i)
prims, mats = [], []
for m, (P, N, Jn, I) in BUF.items():
    k = ao(P, N); C = np.stack([k, k, k, np.ones_like(k)], 1); col, me, ro, em = MATS[m]; mt = {'name': m, 'pbrMetallicRoughness': {'baseColorFactor': [*col, 1], 'metallicFactor': me, 'roughnessFactor': ro}}
    if em: mt['emissiveFactor'] = list(em)
    mats.append(mt); jj = np.zeros((len(P), 4), 'u1'); jj[:, 0] = Jn; w = np.zeros((len(P), 4), 'f4'); w[:, 0] = 1
    prims.append({'attributes': {'POSITION': put(P, 'VEC3', 5126, 34962, True), 'NORMAL': put(N, 'VEC3', 5126, 34962), 'COLOR_0': put((C * 255).astype('u1'), 'VEC4', 5121, 34962, norm=True), 'JOINTS_0': put(jj, 'VEC4', 5121, 34962), 'WEIGHTS_0': put(w, 'VEC4', 5126, 34962)}, 'indices': put(I, 'SCALAR', 5125, 34963), 'material': len(mats) - 1})
ibm = put(np.array([np.linalg.inv(g).T for g in G0], 'f4').reshape(-1, 16), 'MAT4', 5126); nodes.append({'name': 'Tomb', 'mesh': 0, 'skin': 0}); assert len(J) < 256
anims = []
for nm, times, fn in (('idle', np.linspace(0, 24, 97), lambda t: pose(t % 24)), ('strike', np.linspace(0, 2, 41), lambda t: pose(0., sm(min(t, 1)) if t < 1 else 1., max(0, t - 1)))):
    K = [fn(float(t)) for t in times]; ti = put(times.astype('f4'), 'SCALAR', 5126, mm=True); sa, ch = [], []
    for i, j in enumerate(J):
        if j['name'] not in K[0]: continue
        q = np.array([quat(k[j['name']]) for k in K])
        for a in range(1, len(q)): q[a] *= 1 if q[a] @ q[a - 1] >= 0 else -1
        if np.abs(q - quat(j['R'])).max() < 1e-4 and nm == 'idle': continue
        sa.append({'input': ti, 'output': put(q.astype('f4'), 'VEC4', 5126), 'interpolation': 'LINEAR'}); ch.append({'sampler': len(sa) - 1, 'target': {'node': i, 'path': 'rotation'}})
    anims.append({'name': nm, 'samplers': sa, 'channels': ch})
for u in (0., 1.):   # 握劍點（給遊戲核對）
    g = glob(pose(0., 1., u)); print('grip', u, np.round((g[JI['AL_grip']][:3, 3] + g[JI['AR_grip']][:3, 3]) / 2, 1))
g = {'asset': {'version': '2.0', 'generator': 'build_irontomb.py'}, 'scene': 0, 'scenes': [{'nodes': [0, len(nodes) - 1]}], 'nodes': nodes, 'meshes': [{'name': 'Tomb', 'primitives': prims}], 'skins': [{'joints': list(range(len(J))), 'inverseBindMatrices': ibm, 'skeleton': 0}], 'materials': mats, 'animations': anims, 'accessors': acc, 'bufferViews': views, 'buffers': [{'byteLength': 0}]}
while len(bin_) % 4: bin_.append(0)
g['buffers'][0]['byteLength'] = len(bin_); js = json.dumps(g, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4); open(sys.argv[1], 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(bin_)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(bin_), 0x004E4942) + bytes(bin_)); print('MB', round((28 + len(js) + len(bin_)) / 1e6, 2))
