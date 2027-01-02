"""森林植被模型：veg.py <godot-rift/data/forest/veg.bin>。樹（樹幹＋枝＋葉片卡）、發光菌菇、花、睡蓮。格式同 bugs.bin。
色票（veg.gdshader）：0 樹皮 1 葉 2 菌柄 3 菌傘（發光）4 花瓣（發光）5 花心 6 莖葉 7 睡蓮。w（擺動量）給風用。"""
import sys, os; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../swarm'))
import bugkit as K; from bugkit import *
def card(m, c, r, n, pal, up, w, shade):   # 葉片卡：UV 藏在 glow／part 沒用的欄位——改用四角編號（shade 存明暗、glow 存角）
    n = unit(n); x = unit(np.cross(n, up + V(.01, .02, .03))); y = np.cross(x, n); b = sum(len(q) for q in m.v)
    P = np.array([c - x * r - y * r, c + x * r - y * r, c + x * r + y * r, c - x * r + y * r]); m.add(P, [(0, 1, 2), (0, 2, 3)], pal, shade, 0, 0, w); m.a[-1][:, 3] = [1, 2, 3, 4]
def tree(seed):
    r = np.random.default_rng(seed); m = Mesh(); H = r.uniform(11, 15); lean = V(r.uniform(-1.6, 1.6), 0, r.uniform(-1.6, 1.6)); hi = K.Q > .6; T = [V(0, -.6, 0), V(0, 0, 0) + lean * .04, lean * .3 + V(0, H * .33, 0), lean * .75 + V(0, H * .66, 0), lean + V(0, H, 0)]
    m.blade(T, [.95, .62, .44, .34, .12], th=[.95, .62, .44, .34, .12], nrm=(0, 0, 1), n=16, k=5, pal=0, flat=.5)
    for i in range(6 if hi else 3): a = i * 1.05 + r.uniform(0, .5); d = V(np.cos(a), 0, np.sin(a)); m.blade([d * .3 + V(0, .7, 0), d * 1.0 + V(0, .12, 0), d * 1.9 + V(0, -.35, 0)], [.24, .17, .05], th=[.24, .17, .05], n=6, k=2, pal=0)   # 板根
    tips = []; sp = lambda t: spline(T[1:], 40)[int(t * 39)]
    for i in range(10):
        t = .42 + .55 * i / 9; a = i * 2.4 + r.uniform(-.4, .4); l = (1.15 - t) * H * .46 + 1.2; p = sp(t); d = V(np.cos(a), r.uniform(.15, .55), np.sin(a)); e = p + d * l; m.blade([p, p + d * l * .5 + V(0, -.15, 0), e], [.16, .10, .03], th=[.16, .10, .03], n=6, k=2, pal=0); tips += [e, p + d * l * .62]
    tips.append(T[-1]); C = np.mean(tips, 0)
    for p in tips:   # 每個枝梢一團葉
        R = r.uniform(1.3, 2.3)
        for j in range(17 if hi else 7): v = unit(r.normal(size=3)) * V(1, .68, 1); q = p + v * R * r.uniform(.45, 1.); n = unit((q - p) * .7 + (q - C) * .25 + V(0, .25, 0)); card(m, q, r.uniform(.55, .95) * (1 if hi else 1.5), n, 1, V(0, 1, 0), .55, np.clip(.55 + .30 * (q[1] - C[1]) / 3 + .25 * (np.linalg.norm(q - p) / R - .6), .25, 1.2))
    return m
def shroom():
    m = Mesh(); m.blade([(0, -.05, 0), (.015, .18, .01), (.0, .36, 0)], [.030, .020, .016], th=[.030, .020, .016], nrm=(0, 0, 1), n=7, k=3, pal=2, glow=.35, w=(0, .5)); k = count(14, 7); a = np.linspace(0, 2 * np.pi, k, endpoint=False)
    R = [(.0, .47), (.07, .455), (.125, .41), (.15, .355), (.13, .345), (.02, .375)]; vs = [V(0, R[0][1], 0)] + [V(np.cos(t) * r, y, np.sin(t) * r) for r, y in R[1:] for t in a]; F = [(0, 1 + (j + 1) % k, 1 + j) for j in range(k)] + [q for i in range(4) for j in range(k) for q in ((1 + i * k + j, 1 + i * k + (j + 1) % k, 1 + (i + 1) * k + (j + 1) % k), (1 + i * k + j, 1 + (i + 1) * k + (j + 1) % k, 1 + (i + 1) * k + j))]; m.add(vs, F, 3, 1., 1., 0, .5); return m
def flower():
    m = Mesh(); m.blade([(0, -.05, 0), (.03, .3, .02), (.0, .62, .05)], [.014, .011, .008], th=[.014, .011, .008], nrm=(0, 0, 1), n=7, k=2, pal=6, w=(0, .8))
    for i in range(3): a = i * 2.1 + .5; d = V(np.cos(a), 0, np.sin(a)); m.blade([(0, 0, 0), d * .16 + V(0, .18, 0), d * .34 + V(0, .10, 0)], [.02, .045, .0], th=.004, nrm=(0, 1, 0), cam=.02, n=7, k=2, pal=6, w=(0, .5))
    for i in range(5): a = i * 1.2566; d = V(np.cos(a), 0, np.sin(a)); m.blade([V(0, .62, .05), V(0, .70, .05) + d * .07, V(0, .67, .05) + d * .17], [.012, .045, .0], th=.004, nrm=(0, 1, 0), cam=.012, n=6, k=2, pal=4, glow=.9, w=(.8, .9))
    m.ball((0, .645, .05), (.022, .03, .022), n=5, k=6, pal=5, glow=1., w=.8); return m
def pad():
    m = Mesh(); k = 22; a = np.linspace(.22, 2 * np.pi - .22, k); vs = [V(0, .02, 0)] + [V(np.cos(t) * .5, .03, np.sin(t) * .5) for t in a] + [V(np.cos(t) * .52, .06, np.sin(t) * .52) for t in a]; m.add(vs, [(0, j + 2, j + 1) for j in range(k - 1)] + [q for j in range(k - 1) for q in ((1 + j, 2 + j, 2 + k + j), (1 + j, 2 + k + j, 1 + k + j))], 7, 1.); return m
def crown():   # 巨樹的葉團（第三輪 T4）：扁圓、外密內疏，每棵巨樹掛十幾團
    r = np.random.default_rng(7); m = Mesh(); hi = K.Q > .6
    for j in range(64 if hi else 18):
        v = unit(r.normal(size=3)) * V(1, .5, 1); q = v * 4.6 * r.uniform(.55, 1.) + V(0, .6, 0); n = unit(v * V(.6, 1, .6) + V(0, .35, 0) + r.normal(size=3) * .25); card(m, q, r.uniform(.95, 1.5) * (1 if hi else 1.9), n, 1, V(0, 1, 0), .6, np.clip(.62 + q[1] * .13 + .2 * (np.linalg.norm(q / V(1, .5, 1)) / 4.6 - .7), .25, 1.2))
    return m
def vine():   # 垂藤：三股長短不一，沿路掛小葉
    r = np.random.default_rng(5); m = Mesh(); hi = K.Q > .6
    for s in range(3):
        L = (9.5, 6.5, 7.8)[s]; o = V(s * .5 - .5, 0, r.uniform(-.3, .3)); P = [o + V(np.sin(i * 1.3 + s) * .22, -L * i / 5, np.cos(i * 1.1 + s) * .22) for i in range(6)]; m.blade(P, [.035] * 6, th=[.035] * 6, n=5 if hi else 3, k=2, pal=6, w=(0, 1.))
        for i in range(26 if hi else 9): t = r.uniform(.03, 1); p = o + V(np.sin(t * 6.5 + s) * .22, -L * t, np.cos(t * 5.5 + s) * .22); a = r.uniform(0, 6.28); card(m, p + V(np.cos(a), 0, np.sin(a)) * .16, r.uniform(.20, .34) * (1 if hi else 1.7), unit(V(np.cos(a), .5, np.sin(a))), 1, V(0, 1, 0), .3 + t * .7, r.uniform(.5, 1.05))
    return m
def broad():   # 大葉：膝到胸高，葉片寬，中肋明顯
    r = np.random.default_rng(11); m = Mesh()
    for i in range(9):
        a = i * 2.4 + r.uniform(-.2, .2); d = V(np.cos(a), 0, np.sin(a)); L = r.uniform(.9, 1.5); h = r.uniform(.5, 1.05); m.blade([d * .04, d * L * .35 + V(0, h * .8, 0), d * L * .5 + V(0, h, 0)], [.022, .016, .013], th=[.022, .016, .013], nrm=(0, 1, 0), n=5, k=2, pal=6, w=(0, .4)); m.blade([d * L * .45 + V(0, h, 0), d * L * .68 + V(0, h * 1.08, 0), d * L * .9 + V(0, h * .88, 0), d * L * 1.12 + V(0, h * .5, 0)], [.05, .30, .25, .0], th=.008, nrm=(0, 1, 0), cam=.06, n=9, k=3, pal=6, w=(.4, .9))
    return m
if __name__ == '__main__':
    import json; M = []; sc = {}
    def add(n, f): L = []; [(setattr(K, 'Q', q), L.append(f())) for q in (1., .45)]; K.Q = 1.; M.append((n, L))
    for i in range(3): add(f'tree{i}', lambda: tree(90 + i))
    for n in ('shroom', 'flower', 'pad', 'crown', 'vine', 'broad'): add(n, globals()[n])
    for n, L in M:
        mx = max(np.abs(np.vstack(q.v)).max() for q in L); k = 1.5 / mx; sc[n] = round(1 / k, 5)
        for q in L: q.v = [np.asarray(v) * k for v in q.v]
    write(sys.argv[1], M, [[[.5] * 3] * 8]); json.dump(sc, open(sys.argv[1].replace('.bin', '_scale.json'), 'w'))
