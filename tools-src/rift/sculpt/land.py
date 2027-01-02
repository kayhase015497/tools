"""大型景物（第三輪 T1～T4）：python land.py <輸出夾> [名稱,…]。單位公尺，原點＝地面中心，往地下多做幾公尺好埋進坡裡。"""
import sys, os, json, numpy as np; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from sdf import *
V = lambda *a: np.array(a, float); OUT = sys.argv[1]; only = sys.argv[2].split(',') if len(sys.argv) > 2 else None
def smooth(P, R, n=14):   # Catmull-Rom：彎曲的肢體不會有折角
    P = np.array(P, float); R = np.array(R, float); Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); o = []; u = np.linspace(0, len(P) - 1, n)
    for t in u: i = min(int(t), len(P) - 2); f = t - i; a, b, c, d = Q[i:i + 4]; o.append(.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
    return o, np.interp(u, range(len(R)), R)
def ribs():   # 巨蟲遺骸：脊椎拱起、肋骨插地，人可以從中間跑過去；頭骨側倒
    S = Scene(); r = np.random.default_rng(3); sp = lambda t: V(2.2 * np.sin(t * 2.4), 15.5 + 4.5 * np.sin(t * np.pi) - 9 * max(0, t - .78) / .22, -30 + 62 * t)
    n = 22
    for i in range(n): a, b = sp(i / n), sp((i + 1) / n); S.cap(a, b, 1.25 - .5 * i / n, 1.25 - .5 * (i + 1) / n, BONE, .8); S.sph(a, (2.1 - .9 * i / n, 1.6 - .6 * i / n, 1.25), BONE, .7); S.cap(a, a + V(0, 3.9 - 2.2 * i / n, -1.1), .62, .08, BONE, .6)
    for i in np.arange(1, 17.5, 1.75):
        t = (i + .5) / n; c = sp(t); w = 12.8 * np.sin(np.pi * (.18 + .66 * i / 17)) + 1.5
        for s in (-1, 1):
            br = r.uniform(.45, .8) if r.random() < .28 else 1.; Q = [c + V(s * .8, -.2, 0), c + V(s * w * .62, 1.3, .8), c + V(s * w * 1.02, -c[1] * .32, 1.6), c + V(s * w * .98, -c[1] * .74, 2.0), V(c[0] + s * w * .70, -3.2, c[2] + 1.6)]
            C, W = smooth(Q, [1.15, 1.2, 1.1, .85, .42]); m = max(4, int(round(14 * br))); S.path(C[:m], W[:m], BONE, .5)
    for i in range(26): t = r.uniform(.05, .75); c = sp(t); s = r.choice((-1, 1)); a = c + V(s * r.uniform(1, 7), r.uniform(-1.5, .8), r.uniform(-1, 1)); S.path([a, a + V(s * .4, -r.uniform(1.5, 3), .3), a + V(s * .2, -r.uniform(3.5, 6.5), .8)], [.42, .2, .04], FLESH, .5)   # 沒爛完的筋肉
    c = V(-3, 3.6, -39); S.sph(c, (5.2, 4.2, 7.2), BONE, .8, R=rot('z', 14)); S.sph(c + V(0, -2.6, -4.6), (3.4, 2.1, 5.2), BONE, 1.2)
    for s in (-1, 1):
        S.sph(c + V(s * 3.5, .6, -3.6), (1.9, 1.5, 1.9), BONE, .5, 1); S.sph(c + V(s * 2.0, -2.6, -8.4), (1.0, .8, 1.5), BONE, .4, 1); S.path([c + V(s * 3.6, 2.2, 1.0), c + V(s * 7.5, 5.8, 0), c + V(s * 8.6, 10.5, -3.6), c + V(s * 6.6, 14.2, -7.5)], [1.15, .95, .6, .08], CRYS, .4, g=.35); S.path([c + V(s * 3.2, -2.4, -3), c + V(s * 4.6, -3.2, -9), c + V(s * 1.6, -3.6, -13.2)], [.95, .8, .1], BONE, .4)
    [S.cap(c + V(x, -3.4, -5.5 - 3.6 * (1 - (x / 3) ** 2)), c + V(x, -5.0, -5.9 - 3.9 * (1 - (x / 3) ** 2)), .28, .05, BONE, .15) for x in np.linspace(-2.6, 2.6, 8)]
    return S, (-17, -3, -54), (17, 26, 34), .17, 190000
def hive():   # 蟲巢塔：三股絞在一起往上長，孔洞裡透光，根鬚往外爬
    S = Scene(); r = np.random.default_rng(8); H = 33
    for k in range(3): P = []; R = []; [(P.append(V(np.cos(k * 2.094 + t * 4.4) * 3.0 * (1 - .72 * t), t * (H - 4 * k) - 3, np.sin(k * 2.094 + t * 4.4) * 3.0 * (1 - .72 * t))), R.append(3.3 * (1 - t) ** .8 + .35)) for t in np.linspace(0, 1, 13)]; S.path(P, R, FLESH, 1.3)
    for i in range(17): t = r.uniform(.05, .8); a = r.uniform(0, 6.28); rr = 4.9 * (1 - .78 * t); c = V(np.cos(a) * rr, t * H - 2, np.sin(a) * rr); q = r.uniform(.7, 1.7) * (1.15 - .6 * t); S.sph(c, q, FLESH, .5, 1); S.sph(c * V(.72, 1, .72), q * .92, SAC, .15, 0, 1.)
    for i in range(13): a = i * .483 + r.uniform(-.15, .15); L = r.uniform(7, 15); d = V(np.cos(a), 0, np.sin(a)); s = V(-d[2], 0, d[0]) * r.uniform(-3, 3); S.path([d * 2.6 + V(0, 2.8, 0), d * L * .45 + s * .5 + V(0, r.uniform(1.2, 3.2), 0), d * L * .8 + s + V(0, .1, 0), d * L * 1.1 + s + V(0, -2, 0)], [1.3, .85, .55, .15], FLESH, .7)
    for i in range(9): a = r.uniform(0, 6.28); t = r.uniform(.35, .95); c = V(np.cos(a), 0, np.sin(a)) * 3.0 * (1 - .7 * t) + V(0, t * H - 3, 0); d = V(np.cos(a) * 1.5, 1.2, np.sin(a) * 1.5); S.path([c, c + d * 1.6, c + d * 2.4 + V(0, 1.8, 0)], [.75, .4, .04], FLESH, .5)
    for i in range(12): a = r.uniform(0, 6.28); q = r.uniform(5, 11); S.sph((np.cos(a) * q, -.1, np.sin(a) * q), V(1, 1.25, 1) * r.uniform(.5, 1.1), SAC, .25, 0, .9)
    return S, (-17, -3, -17), (17, 34, 17), .16, 170000
def tower(seed, W, D, H, lean):   # 格拉默高樓殘骸：外殼、樓板、窗格、被咬掉的上半截
    S = Scene(); r = np.random.default_rng(seed); f = 4.2; hw, hd = W / 2, D / 2; y0 = -4
    S.box((0, H / 2 + y0 / 2, 0), (hw, H / 2 - y0 / 2, hd), STONE, rnd=.12); S.box((0, H / 2 + 1, 0), (hw - .7, H / 2 + 3, hd - .7), STONE, sub=1, rnd=.02)
    n = int(H / f)
    for i in range(1, n): S.box((0, i * f, 0), (hw - .2, .24, hd - .2), STONE, rnd=.03)
    for sx in (-1, 1): S.grid((sx * hw, H / 2 + f * .5 + f * (.5 if n % 2 else 0), 0), (1.3, H / 2 - f, hd - 1.1), (0, f, 2.5), (3, 1.15, .78), STONE)
    for sz in (-1, 1): S.grid((0, H / 2 + f * .5 + f * (.5 if n % 2 else 0), sz * hd), (hw - 1.1, H / 2 - f, 1.3), (2.5, f, 0), (.78, 1.15, 3), STONE)
    for x in np.arange(-hw + 1.25, hw, 5.0): [S.box((x, H / 2, s * (hd + .28)), (.34, H / 2, .34), METAL, rnd=.05) for s in (-1, 1)]
    for z in np.arange(-hd + 1.25, hd, 5.0): [S.box((s * (hw + .28), H / 2, z), (.34, H / 2, .34), METAL, rnd=.05) for s in (-1, 1)]
    for y in (H * .28, H * .62): S.box((0, y, 0), (hw + .75, .55, hd + .75), GOLD if y < H * .5 else METAL, rnd=.1)
    for i in range(4): S.box((r.uniform(-hw, hw) * .9, r.uniform(.2, .8) * H, hd + .5), (.9, r.uniform(1.5, 4), .5), METAL, rnd=.1)
    for i in range(3): S.box((r.uniform(-.6, .6) * hw, r.uniform(.15, .5) * H, hd + .36), (.07, r.uniform(3, 8), .07), GLOW, g=1., rnd=.02)
    for i in range(11): a = r.uniform(0, 6.28); S.sph((np.cos(a) * hw * 1.05, H * r.uniform(.66, 1.05), np.sin(a) * hd * 1.05), r.uniform(3.2, 7.2) * V(1, r.uniform(.7, 1.2), 1), STONE, .5, 1)
    for i in range(4): a = r.uniform(0, 6.28); S.sph((np.cos(a) * hw * 1.1, H * r.uniform(.1, .55), np.sin(a) * hd * 1.1), r.uniform(2.0, 3.8), STONE, .4, 1)
    for i in range(34): a = r.uniform(0, 6.28); q = r.uniform(.5, 1.0); y = f * r.integers(int(n * .5), n); c = V(np.cos(a) * hw * q, y, np.sin(a) * hd * q); d = V(np.cos(a), r.uniform(-.7, .25), np.sin(a)); S.path([c, c + d * 1.4, c + d * 2.3 + V(0, -r.uniform(.2, 1.2), 0)], [.09, .08, .07], RUST, .02)   # 鋼筋
    for i in range(26): a = r.uniform(0, 6.28); q = r.uniform(.9, 1.35); S.box((np.cos(a) * (hw + 1.5) * q, r.uniform(-.6, .7), np.sin(a) * (hd + 1.5) * q), r.uniform(.4, 1.7, 3), STONE, rot('y', r.uniform(0, 90)) @ rot('x', r.uniform(-40, 40)), .08)
    for q in S.P:   # 整棟歪斜
        R = rot('z', lean); q[4:7] = R @ q[4:7]; q[7:16] = (R @ q[7:16].reshape(3, 3)).ravel()
        if q[0] == 0: q[16:19] = R @ q[16:19]; q[19:22] = R @ q[19:22]
    m = H * abs(np.sin(np.radians(lean))) + 6; return S, (-hw - m, -3, -hd - 6), (hw + m, H + 3, hd + 6), .165, 190000
def viaduct():   # 斷掉的高架：兩座門形橋墩，橋面一端垮到地上，底下可以跑過去
    S = Scene(); r = np.random.default_rng(5); Y = 13.5
    for z in (-15, 9): [S.box((s * 4.6, Y / 2 - 2.5, z), (1.15, Y / 2 + 2, 1.5), STONE, rot('z', -s * 4), .25) for s in (-1, 1)]; S.box((0, Y - 1.5, z), (6.6, .95, 1.7), STONE, rnd=.2); S.box((0, Y - 1.5, z), (6.75, .25, 1.85), METAL, rnd=.05)
    S.box((0, Y, -5), (5.2, .55, 21), STONE, rnd=.1); [S.box((x, Y - .95, -5), (.35, .6, 21), METAL, rnd=.05) for x in (-3.6, -1.2, 1.2, 3.6)]; [S.box((s * 5.1, Y + .95, -5), (.28, .75, 21), STONE, rnd=.08) for s in (-1, 1)]
    R = rot('x', 33); S.box((0.3, Y - 6.9, 25.2), (5.2, .55, 11.5), STONE, R, .1); [S.box((.3 + x, Y - 7.8, 24.6), (.35, .6, 11.5), METAL, R, .05) for x in (-3.6, -1.2, 1.2, 3.6)]; [S.box((.3 + s * 5.1, Y - 6.1, 25.7), (.28, .75, 11.5), STONE, R, .08) for s in (-1, 1)]
    [S.box((s * 5.42, Y + 1.0, -5), (.05, .09, 20.5), GLOW, g=.8, rnd=.02) for s in (-1, 1)]
    for c, q in (((0, Y + .5, 17.4), 3.0), ((4.5, Y + .4, 15.5), 2.6), ((-4, Y, 17), 2.8), ((5.5, Y + 1, -12), 2.0), ((-5.6, Y + .5, 2), 1.9), ((0, Y + 1, -27), 3.4), ((-4, Y, -26), 2.6), ((3.4, Y, 6), 1.5)): S.sph(c, q, STONE, .3, 1)
    for i in range(40): e = r.integers(0, 2); c = V(r.uniform(-4.8, 4.8), Y + r.uniform(-.3, .3), 14.6 if e else -24.3); d = V(r.uniform(-.3, .3), r.uniform(-.6, .1), 1. if e else -1.); S.path([c, c + d * 1.3, c + d * 2.1 + V(0, -r.uniform(.1, 1.4), 0)], [.085, .075, .065], RUST, .02)
    for i in range(9): x = r.uniform(-5, 5); z = r.uniform(-20, 12); L = r.uniform(3, 7.5); S.path([(x, Y - .5, z), (x + .3, Y - L * .6, z + .2), (x + .1, Y - L, z + .5)], [.10, .08, .07], RUST, .03)   # 垂下的纜線
    for i in range(26): S.box((r.uniform(-7, 7), r.uniform(-.5, .5), r.uniform(18, 36)), r.uniform(.3, 1.5, 3), STONE, rot('y', r.uniform(0, 90)) @ rot('z', r.uniform(-35, 35)), .07)
    return S, (-9.5, -3, -29), (9.5, 17, 39), .15, 170000
def ring():   # 古代環門：半埋的巨環，分節石塊＋內側一圈發光刻線，缺一段
    S = Scene(); r = np.random.default_rng(12); R0 = 30; c = V(0, 15, 0); n = 30
    for i in range(n):
        a = i / n * 2 * np.pi; p = c + V(np.cos(a), np.sin(a), 0) * R0
        if p[1] < -9 or i in (5, 6): continue
        R = rot('z', np.degrees(a)) @ rot('y', r.uniform(-2, 2)); big = i % 3 == 0; S.box(p + R @ V(r.uniform(-.2, .25), 0, 0), (3.5 if big else 2.7, 3.02, 3.3 if big else 2.6), STONE, R, .22)
        if big: S.box(p, (3.75, .55, 3.55), GOLD, R, .1); S.box(p + R @ V(3.4, 0, 0), (.9, 1.5, 1.9), METAL, R, .15)
        for s in (-1, 1): S.box(p + R @ V(.4, 0, s * (3.32 if big else 2.62)), (.11, 2.2 if i % 2 else 1.2, .12), GLOW, R, .02, g=1.); S.box(p + R @ V(-.9, .6, s * (3.3 if big else 2.6)), (.55, .09, .1), GLOW, R, .02, g=.8)
        S.box(p + R @ V(-(3.4 if big else 2.62), 0, 0), (.14, 2.8, .32), GLOW, R, .02, g=1.)
    for a, q in ((.85, 3.6), (1.5, 3.2), (2.3, 2.2), (.1, 2.4), (2.95, 2.6), (1.9, 1.6)): S.sph(c + V(np.cos(a), np.sin(a), 0) * (R0 + 2.6), q, STONE, .4, 1)
    for i in range(5): a = r.uniform(.9, 1.4); S.box(V(r.uniform(4, 16), r.uniform(0, 2), r.uniform(-8, 8)), r.uniform(1.2, 2.8, 3), STONE, rot('y', r.uniform(0, 180)) @ rot('z', r.uniform(-40, 40)), .2)
    return S, (-36, -4, -11), (36, 50, 11), .2, 190000
def arch():   # 天然石拱
    S = Scene(); P = [(-19, -4, 0), (-17.5, 6, 1), (-12, 15, 1.5), (-3, 20.5, .5), (7, 19.5, -1), (14.5, 13, -1.2), (18, 4, -.5), (19.5, -4, 0)]; S.path(P, [6.8, 5.4, 4.3, 3.7, 3.6, 4.0, 4.9, 6.6], ROCK, 2.0); S.path([(-20, -4, 6), (-19, 9, 3), (-15, 17, 2)], [5, 3.6, 1.6], ROCK, 2.5); S.path([(20, -4, -6), (19, 7, -3)], [5, 2.4], ROCK, 2.5); S.sph((-3, 24, .5), (4, 2.4, 2.8), ROCK, 2); return S, (-29, -3, -13), (29, 29, 13), .2, 170000
def karst():   # 岩柱群
    S = Scene(); [S.path([(x, -4, z), (x + dx * .5, H * .5, z), (x + dx, H, z + dx * .4)], [r0, r0 * .92, r0 * .62], ROCK, 2.4) for x, z, H, r0, dx in ((0, 0, 41, 6.6, 2), (-7.5, 4, 27, 4.6, -1.5), (6.5, 5.5, 21, 4.2, 1.5), (3.5, -7.5, 31, 4.3, 1.), (-5.5, -6.5, 15, 3.8, -1))]; [S.sph((2, y, .6), (8.1, 1.5, 7.6), ROCK, 1.6) for y in (13, 29)]; return S, (-16, -3, -15), (16, 45, 15), .19, 170000
def gtree(seed):   # 巨樹：板根、扭轉的樹幹、往上張開的主枝（葉團另外放）
    S = Scene(); r = np.random.default_rng(seed); H = 34; T = [V(0, -3, 0), V(0, 4, 0), V(r.uniform(-1, 1), 13, r.uniform(-1, 1)), V(r.uniform(-2.5, 2.5), 24, r.uniform(-2.5, 2.5)), V(r.uniform(-3.5, 3.5), H, r.uniform(-3.5, 3.5))]; S.path(T, [4.0, 3.1, 2.5, 2.1, 1.3], BARK, 1.2); tips = []
    for k in range(5): P = []; [P.append(np.array([np.interp(y, [-3, 4, 13, 24, H], [q[j] for q in T]) for j in range(3)]) + V(np.cos(k * 1.257 + y * .085), 0, np.sin(k * 1.257 + y * .085)) * (2.6 - y * .045)) for y in np.linspace(-3, 27, 9)]; S.path(P, np.linspace(1.25, .5, 9), BARK, .9)
    for i in range(9): a = i * .698 + r.uniform(-.2, .2); L = r.uniform(8, 13.5); d = V(np.cos(a), 0, np.sin(a)); s = V(-d[2], 0, d[0]) * r.uniform(-2.5, 2.5); S.path([d * 1.8 + V(0, 6.2, 0), d * 4.0 + V(0, 2.8, 0), d * L * .62 + s * .5 + V(0, 1.0, 0), d * L + s + V(0, -1.6, 0)], [1.0, 1.05, .78, .25], BARK, 1.1)
    for i in range(11):
        y = r.uniform(13, 33); a = i * 2.4 + r.uniform(-.3, .3); c = np.array([np.interp(y, [-3, 4, 13, 24, H], [q[j] for q in T]) for j in range(3)]); d = V(np.cos(a), 0, np.sin(a)); L = r.uniform(9, 16) * (1.15 - .4 * (y - 15) / 18); P = [c, c + d * L * .35 + V(0, 1.6, 0), c + d * L * .7 + V(0, 4.6, 0), c + d * L + V(0, 6.8, 0)]; S.path(P, [1.25, .85, .55, .18], BARK, .9); tips += [P[3], P[2] + V(0, 1.2, 0)]
        for s in (-1, 1): e = P[2] + (rot('y', s * 48) @ d) * L * .42 + V(0, 2.6, 0); S.path([P[2], e], [.5, .12], BARK, .5); tips.append(e)
    tips.append(T[-1] + V(0, 1.5, 0)); S.tips = tips; return S, (-21, -3, -21), (21, 45, 21), .19, 150000
def log():   # 倒下的空心巨木：人可以從裡面跑過去
    S = Scene(); r = np.random.default_rng(31); S.path([(0, 2.6, -17), (.6, 2.7, 0), (0, 3.1, 17)], [4.6, 4.3, 5.2], BARK, .8); S.path([(0, 2.1, -22), (.5, 2.2, 0), (0, 2.6, 22)], [3.5, 3.3, 3.9], BARK, .3, 1); S.sph((3.2, 6.4, 4), (3.2, 2.6, 4.6), BARK, .5, 1); S.sph((-3.5, 6.2, -9), (2.4, 2.0, 2.6), BARK, .5, 1)
    for i in range(11): a = i * .571; d = V(np.cos(a), np.sin(a), 0); S.path([d * 4.4 + V(0, 3.1, 15), d * 7.0 + V(0, 3.3, 18.5), d * r.uniform(8.5, 11) + V(r.uniform(-1, 1), 3.0, 20 + r.uniform(0, 3))], [1.1, .7, .1], BARK, .8)
    for z, s in ((-7, 1), (8, -1)): S.path([(s * 3.4, 5.6, z), (s * 6.6, 9.2, z + 1), (s * 7.8, 12.5, z + 2.4)], [.95, .6, .15], BARK, .7)
    return S, (-12, -2.6, -19), (12, 15, 24), .16, 150000
def titan():   # 倒下半埋的巨大騎士像：頭、胸、一隻撐地的手臂、插在地上的劍
    S = Scene(); r = np.random.default_rng(41); R = rot('z', 9) @ rot('x', -16); c = V(0, 6.5, 0); B = lambda p, h, m=STONE, q=np.eye(3), rd=.25, k=.0, **kw: S.box(c + R @ V(*p), h, m, R @ q, rd, k, **kw)
    S.sph(c + R @ V(0, 1.0, 0), (7.6, 7.5, 4.8), STONE, .5, R=R)
    for s in (-1, 1): B((s * 3.6, 4.0, 3.5), (3.5, 2.6, 1.7), q=rot('y', s * 22) @ rot('z', s * -8)); B((s * 3.0, 6.2, 4.2), (.45, 3.2, .7), GOLD, rot('z', s * 32) @ rot('x', -14)); B((s * 9.3, 6.0, 0), (3.1, 2.6, 3.3), q=rot('z', s * -14), rd=.7); B((s * 9.6, 8.1, .2), (3.3, .5, 3.5), GOLD, rot('z', s * -14), .2); B((s * 8.6, 9.4, -3.2), (1.0, 5.2, 2.2), q=rot('z', s * -30) @ rot('x', -16)); [B((s * (1.7 + .15 * i), -.6 - 1.9 * i, 4.0 - .3 * i), (1.5, .8, .8), METAL, rot('z', s * 14)) for i in range(3)]; B((s * 3.9, 3.6, 5.3), (1.3, .13, .12), GLOW, rot('y', s * 22), .02, g=.9)
    h = V(0, 13.2, 1.0); S.cap(c + R @ V(0, 7.5, .2), c + R @ V(0, 11, .8), 2.0, 1.8, METAL, .3); S.sph(c + R @ h, (3.0, 3.7, 3.5), STONE, .5, R=R); B(h + V(0, 1.2, 2.5), (1.7, 1.9, 1.2), GOLD, rot('x', -12), .4); B(h + V(0, 2.6, 2.6), (.5, 2.2, 1.0), STONE, rot('x', -24), .2)
    for s in (-1, 1): B(h + V(s * 1.5, .2, 3.0), (.95, .24, .5), GLOW, rot('z', s * 20), .05, g=1.); B(h + V(s * 2.9, 2.6, -.4), (.35, 3.0, 1.1), STONE, rot('z', s * -16) @ rot('x', -20), .15); B(h + V(s * 1.5, -1.9, 2.5), (.8, 1.3, .8), METAL, rot('z', s * 12), .2)
    a = c + R @ V(9.8, 4.6, 1); e = V(17.5, 9.5, 8); w = V(16.5, 1.2, 15); S.cap(a, e, 2.1, 1.7, METAL, .4); S.cap(e, w, 2.3, 1.9, STONE, .3); S.sph(e, 2.5, STONE, .3); S.sph(w + V(0, -.6, 1), (2.6, 1.6, 2.8), STONE, .4); [S.path([w + V(x, -.3, 2.6), w + V(x * 1.35, .5, 5.0), w + V(x * 1.5, -1.6, 6.6)], [.72, .62, .42], STONE, .2) for x in (-1.9, -.65, .65, 1.9)]
    a = c + R @ V(-9.8, 4.6, 1); S.path([a, (-16.5, 7.5, 6)], [2.1, 1.6], METAL, .4); S.sph((-17, 7.2, 6.5), (2.6, 2.4, 2.6), STONE, .4, 1)
    Q = rot('z', 11) @ rot('y', 35); p = V(-20, 0, 15); S.box(p + Q @ V(0, 12, 0), (1.9, 15, .45), METAL, Q, .2); S.box(p + Q @ V(0, 12, 0), (.5, 14, .62), GLOW, Q, .05, g=.55); S.box(p + Q @ V(0, 27.5, 0), (5.0, .9, 1.1), GOLD, Q, .25); S.cap(p + Q @ V(0, 28, 0), p + Q @ V(0, 34, 0), .7, .6, METAL, .2); S.sph(p + Q @ V(0, 35, 0), 1.3, GOLD, .2)
    for q, d in ((V(8, 13.5, 2), 2.6), (V(-4, 11, 4), 2.0), (V(-11, 15, -2), 2.9), (V(3, 21.5, -1), 1.7), (V(-20, 22, 15), 1.3)): S.sph(q, d, STONE, .4, 1)
    for i in range(24): a = r.uniform(0, 6.28); q = r.uniform(9, 17); S.box((np.cos(a) * q, r.uniform(-.7, .4), np.sin(a) * q * .8), r.uniform(.5, 1.8, 3), STONE, rot('y', r.uniform(0, 90)) @ rot('x', r.uniform(-40, 40)), .12)
    return S, (-29, -3, -13), (25, 38, 25), .2, 200000
def hulk():   # 墜毀戰艦：艦首朝天斜插，中段斷開露出一層層甲板；側舷破口透橘光
    S = Scene(); r = np.random.default_rng(77); L = 62
    for i in range(14):   # 艦身：一節一節往艦首收窄，側面上寬下窄
        t = i / 13; z = -L / 2 + L * t; w = 9.0 * (1 - .82 * max(0, t - .45) ** 1.35 / .45); h = 6.8 * (1 - .55 * max(0, t - .5) / .5); S.box((0, -.6 * t, z), (w, h, L / 26 + .25), METAL, rot('z', 0), .5, .25)
        for s in (-1, 1): S.box((s * (w - .25), h * .15, z), (.8, h * .42, L / 26 - .22), METAL, rot('z', s * -12), .12); S.box((s * (w * .72), h * .93, z), (1.2, .55, L / 26 - .15), METAL, rnd=.1)
    S.box((0, .8, -L / 2 - 1), (7.9, 5.6, 9), METAL, sub=1, rnd=.3); [S.box((0, y, -L / 2 + 3.4), (7.9, .2, 5.4), METAL, rnd=.05) for y in (-3.2, -.4, 2.4, 5.0)]; [S.box((x, .8, -L / 2 + 4), (.18, 5.4, 4.2), METAL, rnd=.05) for x in (-4.2, 0, 4.2)]
    for i in range(7): a = r.uniform(0, 6.28); S.sph((np.cos(a) * 8.4, np.sin(a) * 6.5, -L / 2 - .5 + r.uniform(-1, 1.5)), r.uniform(1.6, 3.4), METAL, .4, 1)
    for s, y, z, q in ((1, 1.5, -8, 4.2), (-1, 0, 4, 3.6), (1, -2, 13, 2.8), (-1, 3, -17, 3.9), (1, 3.5, 2, 2.2)): S.sph((s * 9.0, y, z), (q * .9, q, q * 1.3), METAL, .5, 1); S.sph((s * 4.6, y, z), (q * .6, q * .72, q), SAC, .2, 0, .9)
    S.box((0, 9.6, -12), (4.0, 3.6, 7), METAL, rnd=.5); S.box((0, 14.2, -14), (2.8, 2.2, 4.6), METAL, rot('x', -6), .4); S.box((0, 14.6, -9.6), (2.3, .42, .35), GLOW, rnd=.05, g=.35); S.path([(0, 15, -16), (.3, 22, -17.5), (.8, 26, -18)], [.5, .3, .08], METAL, .2); S.box((0, 20.5, -17.2), (2.9, .16, .3), METAL, rnd=.05)
    for z in (4, 13): S.cyl((0, 7.4 - .06 * z, z), 3.0, 1.0, METAL, rnd=.3); S.box((0, 9.0 - .06 * z, z), (2.5, 1.0, 2.6), METAL, rnd=.3); [S.cap((x, 9.2 - .06 * z, z + 2), (x, 10.1 - .06 * z + (2.0 if z == 4 else -.6), z + 9), .38, .30, METAL, .1) for x in (-1.1, 1.1)]
    for s in (-1, 1): S.box((s * 9.15, 2.4, -14), (.35, .55, 11), GOLD, rot('z', s * -12), .06); S.box((s * 9.4, 1.3, -14), (.3, .10, 10), GLOW, rot('z', s * -12), .03, g=.5)
    for s in (-1, 1):
        for y in (-2.6, .6, 3.6): S.box((s * (9.15 + y * .17), y, -8), (.28, .34, 21), METAL, rnd=.06)   # 三道橫向結構線
    for i in range(70): z = r.uniform(-28, 24); s = r.choice((-1, 1)); w = 9.2 - max(0, z / 31 + .05) * 7.2; S.box((s * w, r.uniform(-4, 5), z), (.35, r.uniform(.2, 1.1), r.uniform(.4, 2.2)), METAL, rnd=.06)
    for i in range(46): a = r.uniform(0, 6.28); c = V(np.cos(a) * 7.6, .8 + np.sin(a) * 5.4, -L / 2 - .2); d = V(np.cos(a) * r.uniform(-.2, .7), np.sin(a) * r.uniform(-.2, .7), -1); S.path([c, c + d * 1.5, c + d * 2.6 + V(0, -r.uniform(0, 1.3), 0)], [.14, .11, .08], RUST, .03)
    R = rot('x', -27) @ rot('z', 13); c0 = V(0, 13.5, 2)
    for q in S.P:
        q[4:7] = R @ q[4:7] + c0; q[7:16] = (R @ q[7:16].reshape(3, 3)).ravel()
        if q[0] == 0: q[16:19] = R @ q[16:19] + c0; q[19:22] = R @ q[19:22] + c0
    for i in range(34): a = r.uniform(0, 6.28); k = r.uniform(7, 19); S.box((np.cos(a) * k, r.uniform(-.6, .5), np.sin(a) * k * 1.5 - 8), r.uniform(.3, 2.2, 3) * V(1, .4, 1), METAL, rot('y', r.uniform(0, 90)) @ rot('x', r.uniform(-50, 50)), .05)
    return S, (-22, -3, -44), (22, 46, 38), .18, 220000
def _layers(S, C, L, seed):   # 大峽谷岩層：硬岩成直壁、軟岩退縮成台階；直壁上刻豎溝
    r = np.random.default_rng(seed)
    for y0, y1, s in L: [S.cyl((x, (y0 + y1) / 2, z), q - s + r.uniform(-.5, .5), (y1 - y0) / 2, ROCK, rnd=.5, k=1.4) for x, z, q in C]
    top = L[-1][1]
    for x, z, q in C:
        for i in range(int(q * 1.1)):
            a = r.uniform(0, 6.28); u = V(np.cos(a), 0, np.sin(a)); p = V(x, 0, z) + u * (q + r.uniform(.2, 1.2))
            if any(np.hypot(p[0] - X, p[2] - Z) < Q - 1.5 for X, Z, Q in C): continue
            y = r.uniform(-4, top * .5); S.cap(p + V(0, y, 0), p - u * 1.6 + V(0, y + r.uniform(8, top * .7), 0), r.uniform(.5, 1.7), r.uniform(.3, .9), -1, .8, 1)
    return S
def butte(): C = ((0, 0, 12), (8, 5, 9), (-7, 6, 9.5), (4, -8, 9)); return _layers(Scene(), C, ((-6, 6, -1.2), (6, 21, 0), (21, 24, .9), (24, 27, 2.6), (27, 38, 3.4), (38, 41, 2.5)), 3), (-22, -6, -22), (22, 44, 22), .26, 170000   # 孤立方山
def mesa(): C = tuple((x, 6 * np.sin(x * .11), q) for x, q in ((-34, 11), (-23, 15), (-10, 17), (4, 15), (17, 18), (31, 13))); return _layers(Scene(), C, ((-6, 7, -1.5), (7, 18, 0), (18, 21, 2.4), (21, 31, 3.2), (31, 34, 5.0), (34, 44, 5.6), (44, 46.5, 4.8)), 5), (-50, -6, -30), (50, 49, 30), .38, 220000   # 長桌山
def spire():   # 石針群：粗細交替，頂上頂著硬岩帽
    S = Scene(); r = np.random.default_rng(9)
    for x, z, h, q in ((0, 0, 37, 4.2), (7, 3, 25, 3.3), (-5.5, 5, 17, 3.0), (3, -7, 12, 2.8)):
        y = -5.
        while y < h: d = r.uniform(2.2, 5); t = max(0, y / h); S.cyl((x + r.uniform(-.3, .3), y + d / 2, z + r.uniform(-.3, .3)), q * (1 - .55 * t) * r.uniform(.8, 1.12), d / 2 + .3, ROCK, rnd=.5, k=1.1); y += d
        S.cyl((x, h + .6, z), q * .72, 1.0, ROCK, rnd=.4, k=.5)
    return S, (-11, -5, -13), (14, 42, 11), .2, 110000
def _turn(S, R, c):   # 整個場景轉向、平移
    c = V(*c)
    for q in S.P:
        q[4:7] = R @ q[4:7] + c; q[7:16] = (R @ q[7:16].reshape(3, 3)).ravel()
        if q[0] == 0: q[16:19] = R @ q[16:19] + c; q[19:22] = R @ q[19:22] + c
    return S
def _dead(S):   # 星球末期：刻線的光全滅
    for q in S.P:
        if q[3] == GLOW: q[3] = RUST; q[27] = 0
    return S
def ringfall(): S = _dead(ring()[0]); _turn(S, rot('x', 84), (0, .3, 16)); return S, (-36, -3, -36), (36, 5.5, 36), .24, 130000   # 森林裡那座石環，倒平、埋了一半
def viafall():   # 森林裡的高架，橋面塌在地上，橋墩只剩短樁
    S = Scene(); r = np.random.default_rng(14)
    for z in (-16, 8):
        for s in (-1, 1): h = r.uniform(.8, 3.0); S.box((s * 4.6, h / 2 - 1, z), (1.3, h / 2 + 1, 1.3), STONE, rot('y', r.uniform(-4, 4)), .12); S.sph((s * 4.6 + r.uniform(-1, 1), h + .7, z), 1.5, STONE, .2, 1); [S.path([(s * 4.6 + a, h - .5, z + b), (s * 4.6 + a * 1.4, h + r.uniform(.4, 1.3), z + b * 1.5)], [.06, .04], RUST, .02) for a, b in ((-.6, -.6), (.6, .5), (-.5, .6), (.5, -.6))]
    for z, a, b, y in ((-22, 5, 3, -.2), (-7, -4, -6, .1), (4, 7, 4, -.1), (17, -6, -3, -.4)): R = rot('y', r.uniform(-9, 9)) @ rot('x', a) @ rot('z', b); S.box((r.uniform(-1, 1), y, z), (6.2, .5, r.uniform(4.2, 5.6)), STONE, R, .1); S.box(V(r.uniform(-1, 1), y, z) + R @ V(5.9, .8, 0), (.3, .6, 4), STONE, R, .08)
    for i in range(12): S.sph((r.uniform(-7, 7), r.uniform(-.2, 1.2), r.uniform(-25, 22)), r.uniform(.7, 2.0), STONE, .3, 1)
    for i in range(34): S.box((r.uniform(-9, 9), r.uniform(-.5, .25), r.uniform(-27, 24)), r.uniform(.25, 1.2, 3) * V(1, .5, 1), STONE, rot('y', r.uniform(0, 90)) @ rot('x', r.uniform(-30, 30)), .06)
    return S, (-12, -3, -30), (12, 5, 28), .17, 120000
def _ruin(seed, nx, nz):   # 樓房只剩地基與及胸斷牆（最高約 3 公尺），牆頂被風沙磨圓
    S = Scene(); r = np.random.default_rng(seed); w = 6.5
    for i in range(nx + 1):
        for k in range(nz + 1):
            x, z = (i - nx / 2) * w, (k - nz / 2) * w; h = r.choice([.4, .9, 1.7, 3.0], p=[.3, .35, .25, .1]); S.box((x, h / 2 - 1, z), (.55, h / 2 + 1, .55), STONE, rot('y', r.uniform(-5, 5)), .12)
            for dx, dz in ((1, 0), (0, 1)):
                if (i + dx <= nx and k + dz <= nz) and r.random() < .62:
                    L = r.uniform(.5, 1) * w / 2; a = V(x, 0, z) + V(dx, 0, dz) * L; H = r.uniform(.3, 2.1); S.box(a + V(0, H / 2 - 1, 0), (L if dx else .32, H / 2 + 1, L if dz else .32), STONE, rnd=.1)
                    for _ in range(3): t = r.uniform(0, 2 * L); S.sph(V(x, H + r.uniform(-.1, .5), z) + V(dx, 0, dz) * t, (r.uniform(.6, 1.5), r.uniform(.4, .9), r.uniform(.6, 1.5)), STONE, .5, 1)
    for i in range(3 * nx): S.box((r.uniform(-.5, .5) * nx * w, -.15, r.uniform(-.5, .5) * nz * w), (r.uniform(1.2, 2.8), .28, r.uniform(1.2, 2.8)), STONE, rot('y', r.uniform(-8, 8)) @ rot('x', r.uniform(-9, 9)) @ rot('z', r.uniform(-9, 9)), .07)
    for i in range(12 * nx): S.box((r.uniform(-.6, .6) * nx * w, r.uniform(-.3, .12), r.uniform(-.6, .6) * nz * w), r.uniform(.15, .7, 3), STONE, rot('y', r.uniform(0, 90)) @ rot('x', r.uniform(-40, 40)), .05)
    for i in range(6): x, z = r.uniform(-.5, .5) * nx * w, r.uniform(-.5, .5) * nz * w; S.path([(x, -.3, z), (x + r.uniform(-.6, .6), r.uniform(.8, 1.9), z + r.uniform(-.6, .6))], [.08, .05], RUST, .03)
    S.box((r.uniform(-4, 4), .1, r.uniform(-4, 4)), (.32, .32, 3.6), GOLD, rot('y', 35) @ rot('x', 6), .05); X = nx * w / 2 + 4; Z = nz * w / 2 + 4; return S, (-X, -2.2, -Z), (X, 4, Z), .14, 110000
def stones(seed, big):   # 貼地石堆：用六倍尺寸雕（細節才對得上），擺放時縮成六分之一；縮小後最高約 0.8 公尺
    S = Scene(); r = np.random.default_rng(seed)
    for i in range(big):
        a = i * 2.4 + r.uniform(-.5, .5); k = 19 * (i / big) ** .8 * r.uniform(.8, 1.1); q = r.uniform(1.6, 4.4) * (1.1 - k * .022); x, z = np.cos(a) * k, np.sin(a) * k
        for _ in range(2): S.box((x, q * .22, z), (q * r.uniform(.8, 1.15), q * r.uniform(.5, .72), q * r.uniform(.6, 1.0)), ROCK, rot('y', r.uniform(0, 180)) @ rot('x', r.uniform(-22, 22)) @ rot('z', r.uniform(-22, 22)), q * .10, .6)
    return S, (-27, -4, -27), (27, 8, 27), .33, 26000
def fleet(seed):   # 天邊的完整戰艦：長軸 z，乾淨大塊輪廓
    S = Scene(); r = np.random.default_rng(seed); L = 10
    for i in range(12): t = i / 11; z = -L / 2 + L * t; S.box((0, 0, z), (1.5 * (1 - .8 * max(0, t - .45) ** 1.2 / .5) + .1, 1.05 * (1 - .5 * max(0, t - .5) / .5), L / 22 + .03), METAL, rnd=.06)
    S.box((0, 1.35, -2.0), (.7, .75, 1.3), METAL, rnd=.1); S.box((0, 2.2, -2.2), (.45, .35, .8), METAL, rnd=.08); S.cap((0, 2.5, -2.4), (0, 3.7, -2.6), .08, .03, METAL); S.box((0, 0, -5.3), (1.7, 1.2, .5), METAL, rnd=.1)
    for s in (-1, 1): S.box((s * 1.7, -.1, -2.2), (.35, .55, 2.4), METAL, rnd=.1); S.box((s * 1.2, .9, 1.0 + seed % 2), (.3, .3, .9), METAL, rnd=.06)
    for z in (.6, 2.2): S.box((0, 1.15, z), (.5, .22, .5), METAL, rnd=.05); S.cap((0, 1.25, z + .4), (0, 1.35, z + 1.7), .08, .06, METAL)
    return S, (-2.5, -1.8, -6.3), (2.5, 4, 5.9), .09, 9000
M = dict(stones0=(lambda: stones(5, 15), 41), stones1=(lambda: stones(8, 10), 42), fleet0=(lambda: fleet(2), 43), fleet1=(lambda: fleet(3), 44), ringfall=(ringfall, 24), viafall=(viafall, 25), ruin0=(lambda: _ruin(31, 4, 3), 26), ruin1=(lambda: _ruin(47, 3, 2), 27), butte=(butte, 21), mesa=(mesa, 22), spire=(spire, 23), hulk=(hulk, 13), ribs=(ribs, 1), hive=(hive, 2), tower0=(lambda: tower(21, 17, 14, 58, 0), 3), tower1=(lambda: tower(22, 13, 13, 40, 7), 4), viaduct=(viaduct, 5), ring=(ring, 6), arch=(arch, 7), karst=(karst, 8), gtree0=(lambda: gtree(51), 9), gtree1=(lambda: gtree(63), 10), log=(log, 11), titan=(titan, 12))
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True); tp = {}
    for n, (f, s) in M.items():
        if only and n not in only: continue
        S, lo, hi, h, tr = f(); build(n, S, lo, hi, h, s * 100, OUT, tr, warp=.5 if n in ('arch', 'karst') else 0., amp=.6 if n.startswith(('tower', 'viaduct', 'ring')) else 1.)
        if hasattr(S, 'tips'): json.dump([[round(float(v), 2) for v in t] for t in S.tips], open(f'{OUT}/{n}_tips.json', 'w'))
