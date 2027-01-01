"""裂谷關卡的模型：岩石、工事、鐵騎裝甲（分關節零件）、第一人稱手臂。models.py <輸出.bin>（格式同 bugs.bin；座標單位公尺，前方 +Z）
色票：0 白甲 1 暗色內襯 2 金 3 灰甲 4 青綠光 5 淺灰線 6 火焰光 7 岩石（岩石與工事由著色器上材質）"""
import sys, os; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../swarm'))
import bugkit as K; from bugkit import *
R = np.random.default_rng(7)
def plate(g, P, w, th=.01, nrm=(0, 0, 1), cam=.02, n=10, k=4, pal=0, wr=None, **kw): kw.setdefault('cp', 3.5); kw.setdefault('flat', .7); g.blade(P, w, wr, th=th, nrm=nrm, cam=cam, n=n, k=k, pal=pal, **kw)
def box(m, c, s, rot_=None, pal=0, shade=1., glow=0., bev=.12):   # 倒角方塊
    c = np.asarray(c, float); h = np.asarray(s, float) / 2; b = min(h) * bev * 2; V_, F = [], []; idx = {}
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                for ax in range(3): p = np.array([sx, sy, sz]) * (h - b); p[ax] = [sx, sy, sz][ax] * h[ax]; idx[(sx, sy, sz, ax)] = len(V_); V_.append(p)
    def quad(q): p = np.array([V_[i] for i in q]); n = np.cross(p[1] - p[0], p[2] - p[0]); q = q if n @ p.mean(0) > 0 else q[::-1]; F.extend([(q[0], q[1], q[2]), (q[0], q[2], q[3])])
    for ax in range(3):
        a, d = [i for i in range(3) if i != ax]
        for s_ in (-1, 1):
            def key(u, v): k = [0, 0, 0]; k[ax], k[a], k[d] = s_, u, v; return idx[(*k, ax)]
            quad([key(-1, -1), key(1, -1), key(1, 1), key(-1, 1)])
        for u in (-1, 1):
            for v in (-1, 1):
                def key(w_, which): k = [0, 0, 0]; k[ax], k[a], k[d] = w_, u, v; return idx[(*k, which)]
                quad([key(-1, a), key(1, a), key(1, d), key(-1, d)])
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1): q = [idx[(sx, sy, sz, i)] for i in range(3)]; p = np.array([V_[i] for i in q]); n = np.cross(p[1] - p[0], p[2] - p[0]); F.append(tuple(q if n @ p.mean(0) > 0 else q[::-1]))
    v = np.array(V_); v = v @ np.asarray(rot_).T if rot_ is not None else v; m.add(v + c, F, pal, shade, glow)
def ico(m, sub, fn, pal=7, shade=1.):   # 細分二十面體 → fn(方向)=半徑向量
    t = (1 + 5 ** .5) / 2; V_ = [unit(v) for v in [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]]
    F = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(sub):
        c, G = {}, []
        def mid(a, b): k = (min(a, b), max(a, b)); (k in c) or (c.__setitem__(k, len(V_)) or V_.append(unit(V_[a] + V_[b]))); return c[k]
        for a, b, d in F: x, y, z = mid(a, b), mid(b, d), mid(d, a); G += [(a, x, z), (b, y, x), (d, z, y), (x, y, z)]
        F = G
    m.add([fn(v) for v in V_], F, pal, shade)
def rock(seed, sq=(1, .8, 1), sub=3, cuts=13):   # 用隨機平面削出稜角
    r = np.random.default_rng(seed); N = [unit(r.normal(size=3)) for _ in range(cuts)]; D = r.uniform(.62, .95, cuts); ph = r.uniform(0, 6, 6)
    def f(v): t = min([1.05] + [d / max(v @ n, 1e-3) for n, d in zip(N, D) if v @ n > .05]); return v * t * (1 + .035 * np.sin(v[0] * 9 + ph[0]) * np.sin(v[1] * 11 + ph[1]) * np.sin(v[2] * 8 + ph[2])) * V(*sq)
    m = Mesh(); ico(m, sub if K.Q > .6 else 1, f); return m
def spire(): return rock(77, (.85, 3.4, .75), 3, 16)
def wall():   # 格拉默防禦牆：厚板、破口、內部鋼筋
    m = Mesh(); H = [2.3, 2.35, 1.7, .9, 1.5, 2.2]
    for i, h in enumerate(H): x = -2.5 + i; box(m, (x, h / 2, 0), (.985, h, .55), pal=3, shade=.9 + .1 * (i % 2), bev=.05); box(m, (x, .22, .32), (.94, .44, .16), pal=1); h > 2 and box(m, (x, h - .22, .30), (.7, .12, .05), pal=5)
    if K.Q > .6: [m.blade([(x, h - .1, z), (x + .05, h + .22, z + .04), (x + R.uniform(-.2, .2), h + R.uniform(.3, .6), z + .1)], [.012] * 3, th=.012, n=5, k=2, pal=1) for x, h in ((-.5, 1.7), (.5, .9), (1.5, 1.5)) for z in (-.15, 0, .15)]
    box(m, (-2.5, 1.7, .31), (.5, .5, .04), pal=2); return m
def barrier():   # 路障：斜撐三角塊
    m = Mesh(); [box(m, (x, .55, 0), (.24, 1.25, .30), rot('x', 34 * s), 3, .85, bev=.08) for x in (-1., 1.) for s in (-1, 1)]; box(m, (0, .72, 0), (2.7, .20, .20), pal=3); box(m, (0, .34, .3), (2.5, .5, .08), rot('x', -34), 0, .6); box(m, (0, .74, .11), (1.6, .05, .02), pal=4, glow=.35); return m
def pylon():   # 哨塔殘骸
    m = Mesh(); [plate(m, [(x * 1.5, 0, z * 1.5), (x * 1.0, 3.2, z * 1.0), (x * .7, 6.4, z * .7)], [.18, .15, .12], th=.1, nrm=(x, 0, z), cam=0, n=6, k=2, pal=3) for x in (-1, 1) for z in (-1, 1)]
    for y, w in ((1.1, 1.33), (2.7, 1.07), (4.3, .88), (5.9, .73)): [box(m, (0, y, s * w), (w * 2, .12, .1), pal=1) or box(m, (s * w, y, 0), (.1, .12, w * 2), pal=1) for s in (-1, 1)]
    box(m, (0, 6.5, 0), (2.2, .22, 2.2), rot('z', 7), 3); box(m, (.5, 7.3, .3), (1.0, 1.5, 1.1), rot('z', 7), 0, .55); box(m, (.5, 7.35, .87), (.6, .12, .04), rot('z', 7), 4, 1., .8); m.blade([(-.6, 6.6, -.5), (-.75, 8.6, -.5), (-.6, 10.2, -.6)], [.04, .03, .0], th=.03, n=6, k=2, pal=1); return m
def girder(): m = Mesh(); [box(m, (0, y, 0), (.42, .07, 5.2), pal=1, shade=1.6) for y in (.05, .55)]; box(m, (0, .3, 0), (.06, .5, 5.2), pal=3, shade=.6); [box(m, (0, .3, z), (.36, .46, .05), pal=3, shade=.6) for z in (-2, -1, 0, 1, 2)]; return m
def ruin():
    m = Mesh(); box(m, (0, .5, 0), (2.4, 1.2, .4), rot('z', 9), 3, .8, bev=.05); box(m, (1.3, .3, .5), (1.2, .7, .5), rot('y', 30), 3, .7, bev=.08); box(m, (-.9, 1.35, .1), (.7, .8, .36), rot('z', -14), 0, .5, bev=.06)
    [box(m, (R.uniform(-1.8, 1.8), .1, R.uniform(-1.2, 1.4)), R.uniform(.15, .5, 3), rot('y', R.uniform(0, 90)), 3, .7) for _ in range(9)]; return m
# ── 鐵騎裝甲（191 公分）：每個零件的原點＝關節
import sam as SM   # 薩姆各零件在 sam.py
# ── 第一人稱手臂：原點＝腕、+Z＝指尖方向、+Y＝手背
def finger(m, p, L_, curl, w=.0125, side=0.):
    p = V(*p); a = 0.; d = V(side, 0, 1)
    for i, l in enumerate(L_): a += curl[i]; c, s = np.cos(np.radians(a)), np.sin(np.radians(a)); e = p + V(d[0] * l, -s * l, c * l * d[2]); r = w * (1 - i * .10); m.blade([p, (p + e) / 2, e], [r, r * 1.02, r * .86], th=[r * .95, r, r * .8], n=6, k=3, pal=1); n = V(0, c, s); plate(m, [p + n * r * .75 + (e - p) * .08, (p + e) / 2 + n * r * 1.12, e + n * r * .7 - (e - p) * .05], [r * .7, r * .98, r * .6], .004, n, .003, 6, 3, pal=0 if i < 2 else 3); p = e
def hand(curl, thumb):
    m = Mesh(); m.blade([(0, 0, -.02), (0, 0, .045), (0, -.002, .1)], [.032, .043, .041], th=[.026, .021, .017], n=7, k=5, pal=1); plate(m, [(0, .022, -.005), (0, .028, .045), (0, .02, .095)], [.027, .038, .034], .006, (0, 1, 0), .008, 9, 4); plate(m, [(0, .036, .015), (0, .040, .05), (0, .032, .082)], [.004, .012, 0], .004, (0, 1, 0), .002, 6, 2, pal=2)
    for i, x in enumerate((-.031, -.0105, .0105, .031)): m.ball((x, .008, .1), (.0135, .0135, .0135), n=5, k=8, pal=3); finger(m, (x, .004, .104), [(.040, .029, .021), (.045, .032, .023), (.042, .030, .022), (.034, .024, .019)][i], curl, side=(-.06, -.02, .02, .07)[i])
    q = Mesh(); finger(q, (0, 0, 0), (.036, .031, .024), thumb, .0145); v = q.v; r = rot('y', -48) @ rot('z', 38); q.v = [a @ r.T + V(-.036, -.012, .02) for a in v]; m.join(q); return m
def fp_forearm():   # 前臂：層疊護甲、可發光的砲口環；原點＝腕，往 −Z 到肘
    m = Mesh(); m.blade([(0, 0, .0), (0, -.005, -.13), (0, -.01, -.30), (0, -.01, -.42)], [.034, .05, .058, .05], th=[.030, .046, .054, .05], n=12, k=6, pal=1); g = Mesh()
    plate(m, [(0, .034, .012), (0, .058, -.08), (0, .070, -.20), (0, .062, -.34), (0, .055, -.43)], [.026, .044, .058, .054, .03], .010, (0, 1, .05), .016, 18, 6); plate(m, [(0, .062, -.03), (0, .082, -.13), (0, .086, -.25)], [.004, .016, 0], .008, (0, 1, 0), .006, 11, 3, pal=2); plate(m, [(0, .080, -.16), (0, .10, -.28), (0, .135, -.42)], [.018, .032, 0], .008, (0, 1, .2), .008, 11, 3)
    plate(g, [(.036, .012, .0), (.062, .012, -.10), (.074, .008, -.22), (.064, .0, -.38)], [.024, .042, .05, .03], .010, (1, .25, 0), .014, 14, 5); plate(g, [(.030, -.026, -.02), (.046, -.042, -.13), (.05, -.05, -.27)], [.016, .03, .02], .008, (.6, -1, 0), .010, 11, 4, pal=3); g.blade([(.058, .040, -.05), (.068, .046, -.13), (.070, .044, -.21)], [.0025, .005, .0025], th=.006, nrm=(1, 1, 0), n=9, k=1, pal=4, glow=1); m.mirror(g)
    for z, r in ((-.005, .040), (-.022, .044)): m.blade([(r * np.cos(a), r * .86 * np.sin(a), z) for a in np.linspace(0, 2 * np.pi, 21)], [.006] * 3, th=.005, nrm=(0, 0, 1), n=26, k=2, pal=3)
    return m
def buster():   # 手砲（洛克人式）：前臂末端變形成砲管；原點＝腕，+Z＝砲口
    m = Mesh(); n = 28
    def ring(z, r, w, th, pal=0, glow=0., sh=1.): m.blade([(r * np.cos(a), r * np.sin(a), z) for a in np.linspace(0, 2 * np.pi, n + 1)], [w] * 3, th=th, nrm=(0, 0, 1), n=n + 6, k=2, pal=pal, glow=glow, shade=sh, cp=4.)
    m.blade([(0, 0, -.05), (0, 0, .02), (0, 0, .10), (0, 0, .20), (0, 0, .265)], [.046, .062, .070, .064, .052], th=[.046, .062, .070, .064, .052], n=14, k=8, pal=0, flat=.5)
    for z, r, w, t, p in ((.012, .064, .006, .008, 2), (.075, .071, .008, .010, 1), (.150, .070, .012, .009, 2), (.235, .061, .007, .010, 1)): ring(z, r, t, w, p)
    ring(.272, .046, .012, .014, 3); ring(.288, .043, .009, .008, 2); m.eye((0, 0, .262), (0, 0, 1), .034, pal=4, rim=1, depth=.9)
    for a in range(4):
        t = a * np.pi / 2 + np.pi / 4; c, s_ = np.cos(t), np.sin(t); plate(m, [(c * .066, s_ * .066, -.01), (c * .083, s_ * .083, .06), (c * .081, s_ * .081, .16), (c * .066, s_ * .066, .235)], [.012, .024, .022, .006], .008, (c, s_, 0), .006, 11, 3); m.blade([(c * .088, s_ * .088, .05), (c * .089, s_ * .089, .11), (c * .084, s_ * .084, .17)], [.002, .0045, .002], th=.004, nrm=(c, s_, 0), n=6, k=1, pal=4, glow=1)
    return m
def petal():   # 集氣時張開的護片（四片，由遊戲轉動），原點＝鉸鏈
    m = Mesh(); plate(m, [(0, 0, 0), (0, .010, .05), (0, .004, .115)], [.016, .024, .004], .006, (0, 1, 0), .006, 9, 3, pal=0); plate(m, [(0, .010, .01), (0, .018, .05), (0, .010, .09)], [.003, .008, 0], .004, (0, 1, 0), .002, 6, 2, pal=2); return m
def emitter(): m = Mesh(); m.eye((0, 0, 0), (0, 0, 1), .019, pal=4, rim=2); return m   # 掌心／腕下砲口
def sword():   # 焰刃本體（火焰外層由著色器畫）：握柄在原點，往 +Z
    m = Mesh(); m.blade([(0, 0, -.11), (0, 0, 0), (0, 0, .10)], [.013, .015, .017], th=[.013, .015, .017], n=6, k=3, pal=1); m.blade([(-.075, 0, .08), (0, 0, .125), (.075, 0, .08)], [.012, .024, .008], th=.014, nrm=(0, 1, 0), n=9, k=3, pal=2); m.blade([(0, 0, .11), (0, 0, .5), (0, 0, 1.0), (0, .02, 1.32)], [.022, .030, .026, 0], th=[.007, .007, .005, 0], nrm=(0, 1, 0), n=20, k=4, pal=6, glow=.9); return m
PAL = [[[.60, .60, .62], [.040, .044, .052], [.52, .33, .10], [.17, .175, .19], [.04, .85, .68], [.35, .36, .38], [1., .30, .05], [.12, .09, .085]], [[.075, .06, .058], [.018, .015, .015], [.11, .06, .025], [.045, .038, .038], [.004, .02, .018], [.05, .04, .04], [.25, .04, .01], [.12, .09, .085]]]
if __name__ == '__main__':
    M = []
    def add(n, f, low=True): L = []; [(setattr(K, 'Q', q), L.append(f())) for q in ((1.7, .85, .4) if n[0] == 's' and n[1:3] in ('_', 'h_', 'r_', 'c_') or n[:2] == 's_' and n != 's_crown' else (1., .45) if low else (1.4,))]; K.Q = 1.; M.append((n, L))
    for i in range(4): add(f'rock{i}', lambda: rock(10 + i, [(1, .75, .9), (1, .55, 1.2), (.8, 1, .8), (1.2, .5, .8)][i]))
    for n in ('spire', 'wall', 'barrier', 'pylon', 'girder', 'ruin'): add(n, globals()[n])
    for n in ('torso', 'hip', 'head', 'wing', 'uarm', 'farm', 'hand', 'thigh', 'shin', 'foot'): add('s_' + n, getattr(SM, n))
    import sam2 as S2
    for v in 'hrc': [add(f's{v}_{n}', getattr(S2, f'{v}_{n}')) for n in S2.PARTS]
    add('sc_cannon', S2.c_cannon)
    for n, f in (('s_crown', SM.crown), ('cape', SM.cape), ('tail', SM.tail), ('blade_sword', SM.blade_sword)): add(n, f, False)
    add('hand_fire', lambda: hand((-6, 10, 12), (12, 16, 14)), False); add('hand_grip', lambda: hand((62, 72, 50), (30, 44, 40)), False); add('fp_arm', fp_forearm, False); add('emitter', emitter, False); add('buster', buster, False); add('petal', petal, False); add('sword', sword, False)
    # 位置以 ±1.6 為滿刻度：大件先縮小，倍率寫在表頭
    import json; sc = {}
    for n, L in M:
        mx = max(np.abs(np.vstack(q.v)).max() for q in L); k = 1. if mx < 1.55 else 1.5 / mx; sc[n] = round(1 / k, 5)
        for q in L: q.v = [np.asarray(v) * k for v in q.v]
    write(sys.argv[1], M, PAL); json.dump(sc, open(sys.argv[1].replace('.bin', '_scale.json'), 'w'))
