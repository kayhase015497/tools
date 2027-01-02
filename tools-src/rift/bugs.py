"""陸戰用的蟲（第三輪 T18）：沿用太空戰的外形（tools-src/swarm/small.py，輪廓、水晶弱點、大小都不變），近看細模加上疊壓甲片、眉骨、顎、關節、腹節。
bugs.py <godot-rift/data/rift/bugs.bin>；只改陸戰這份，太空戰與網頁的 bugs.bin 不動。"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'swarm'))
import bugkit as kit, small, king; from bugkit import *
def plates(m, P, W, C, n, pal=0, lift=.012, rev=False, wk=1.03, lo=0., hi=1.):   # 疊壓甲片：沿脊線一片壓一片，後緣翹起、邊緣有厚度
    S = spline(P, 41); at = lambda s: V(*[np.interp(s, np.linspace(0, 1, 41), S[:, k]) for k in range(3)]); w = lambda s: float(np.interp(s, np.linspace(0, 1, len(W)), W)); c = lambda s: float(np.interp(s, np.linspace(0, 1, len(C)), C))
    for i in range(n):
        a = lo + (hi - lo) * i / n - .015; b = lo + (hi - lo) * (i + 1) / n + .035; a, b = max(0., a), min(1., b); T = np.linspace(a, b, 4); up = np.linspace(1, .25, 4) if not rev else np.linspace(.25, 1, 4); e = V(0, 1, 0)
        m.blade([at(t) + e * lift * u for t, u in zip(T, up)], [w(t) * wk for t in T], th=[lift * .9, lift * .7, lift * .6, lift * .5] if not rev else [lift * .5, lift * .6, lift * .7, lift * .9], cam=[c(t) + lift * .4 for t in T], n=5, k=5, pal=pal, shade=1.12 - .05 * (i % 2))
def brow(m, a, b, c, r, pal=3):   # 眉骨：壓在眼睛上方的粗骨脊，眼神才兇
    g = Mesh(); g.blade([a, b, c], [r * .6, r, r * .3], th=[r * .9, r * 1.1, r * .3], nrm=(0, 1, .4), cam=r * .4, n=7, k=3, pal=pal); m.mirror(g)
def jaw(m, root, mid, tip, r, pal=3):   # 大顎：兩節，內側鋸齒，會開合
    g = Mesh(); g.ball(root, (r * 1.2, r * 1.2, r * 1.2), n=5, k=8, pal=1, part=4, w=.1); g.blade([root, mid, tip], [r, r * 1.15, 0], th=[r * .9, r * .8, 0], nrm=(0, 1, .2), cam=r * .3, n=8, k=3, pal=pal, part=4, w=(.1, .9), tip=(1,), tipat=.8)
    for t in (.35, .55, .75): p = V(*root) * (1 - t) ** 2 + 2 * V(*mid) * t * (1 - t) + V(*tip) * t * t; g.blade([p, p + V(-r * 1.3, 0, r * .5)], [r * .35, 0], th=[r * .3, 0], n=3, k=2, pal=pal, part=4, w=(.1 + t * .8, .1 + t * .8))
    m.mirror(g)
def feeler(m, a, b, c, r=.006):   # 觸角：細長，跟著顎的節奏慢慢擺
    g = Mesh(); g.blade([a, b, c], [r, r * .8, 0], th=[r, r * .8, 0], nrm=(1, 0, 0), n=9, k=2, pal=1, part=4, w=(0, 1)); m.mirror(g)
def belly(m, c, r, n, pal=2, k=1.03):   # 腹節：一環一環的腹甲，不是一顆光滑的球
    for i in range(n):
        a = np.radians(-38 + 150 * i / max(1, n - 1)); d = V(0, -np.cos(a), np.sin(a) * -1.); z = V(*c) + d * V(1, r[1], r[2]) * k; s = np.sin(np.radians(60)); q = lambda x: V(x * r[0] * 1.02, c[1] + (z[1] - c[1]) * np.sqrt(max(0, 1 - x * x)), c[2] + (z[2] - c[2]) * np.sqrt(max(0, 1 - x * x)))
        m.blade([q(-.9), q(-.5), q(0), q(.5), q(.9)], [r[2] * .16, r[2] * .23, r[2] * .25, r[2] * .23, r[2] * .16], th=r[2] * .10, nrm=tuple(d), n=9, k=2, pal=pal, shade=1.0 - .06 * (i % 2))
_legs = small.legs
def legs(m, L, r=.022, pal=2, tip=None):   # 三節腿：膝、踝各有骨節，外側骨片，小腿後面兩根刺，足端兩趾
    _legs(m, L, r, pal, tip)
    if kit.Q < .6: return
    for hip, knee, ank, claw, k in L:
        g = Mesh(); H, K, A, C = V(*hip), V(*knee), V(*ank), V(*claw); g.ball(K, (r * 1.15 * k, r * 1.2 * k, r * 1.15 * k), n=5, k=8, pal=3, part=3, w=.35, facet=.08); g.ball(A, (r * .85 * k, r * .9 * k, r * .85 * k), n=5, k=7, pal=3, part=3, w=.75, facet=.08)
        g.blade([K + V(r * .8, r * .7, 0) * k, (K + A) / 2 + V(r * 1.5, 0, 0) * k, A + V(r * .7, r * .5, 0) * k], [r * .5 * k, r * .95 * k, r * .35 * k], th=r * .22 * k, nrm=(1, .1, 0), cam=r * .25 * k, n=6, k=2, pal=3, part=3, w=(.35, .75))
        for t in (.3, .62): p = K * (1 - t) + A * t; g.blade([p, p + V(r * .3, r * 1.0, -r * 2.4) * k], [r * .42 * k, 0], th=[r * .32 * k, 0], nrm=(1, 0, 0), n=3, k=2, pal=3, part=3, w=(.35 + .4 * t, .4 + .4 * t))
        g.blade([H * .5 + K * .5 + V(0, -r * .8 * k, 0), K + V(0, -r * .9 * k, 0)], [r * .25 * k, r * .2 * k], th=r * .2 * k, n=3, k=2, pal=1, part=3, w=(.15, .35))
        g.blade([A, C + V(r * .9 * k, r * .3 * k, r * 1.6 * k)], [r * .55 * k, 0], th=[r * .45 * k, 0], nrm=(1, 0, 0), n=4, k=2, pal=3, part=3, w=(.75, 1)); m.mirror(g)
small.legs = legs
def juvenile():
    m = small.juvenile()
    if kit.Q < .6: return m
    plates(m, [(0, .07, -.03), (0, .115, .1), (0, .1, .24), (0, .07, .34)], [.12, .165, .15, .1], [.03, .055, .045, .02], 5, lift=.019); plates(m, [(0, .1, -.02), (0, .11, -.18), (0, .03, -.33)], [.13, .15, .05], [.02, .05, .02], 4, rev=True, lift=.014)
    brow(m, (.045, .0, .325), (.105, .012, .275), (.15, .035, .19), .024); jaw(m, (.075, -.085, .33), (.085, -.11, .44), (.02, -.1, .5), .02); feeler(m, (.05, .06, .34), (.12, .16, .5), (.2, .17, .66)); belly(m, (0, -.01, -.12), (.13, .115, .19), 4); return m
def gnaw():
    m = small.gnaw()
    if kit.Q < .6: return m
    plates(m, [(0, .1, .0), (0, .15, -.13), (0, .1, -.3)], [.1, .135, .07], [.03, .045, .03], 5, rev=True, lift=.015); plates(m, [(0, .15, .03), (0, .18, .16), (0, .125, .27)], [.1, .125, .07], [.035, .04, .03], 4)
    brow(m, (.05, .02, .30), (.1, .03, .275), (.15, .05, .2), .026); jaw(m, (.06, -.09, .27), (.1, -.13, .38), (.015, -.13, .45), .022); belly(m, (0, 0, -.12), (.17, .13, .22), 5); return m
def truesting():
    m = small.truesting()
    if kit.Q < .6: return m
    plates(m, [(0, .06, -.04), (0, .13, .06), (0, .14, .2), (0, .085, .33), (0, .045, .42)], [.08, .15, .175, .11, .03], [.03, .06, .06, .035, .01], 7, lift=.020, hi=.94)
    brow(m, (.018, .032, .372), (.06, .034, .345), (.12, .05, .28), .02); jaw(m, (.05, -.09, .33), (.085, -.15, .41), (.012, -.17, .47), .017); feeler(m, (.05, .07, .38), (.16, .13, .55), (.27, .09, .74)); belly(m, (0, -.1, -.12), (.11, .1, .14), 5, k=1.05); belly(m, (0, .0, -.08), (.12, .11, .19), 3, pal=0)
    g = Mesh()
    for i in range(4): g.blade([(.105, .02 - i * .02, .02 - i * .055), (.15, -.03 - i * .012, .0 - i * .055), (.125, -.085, -.02 - i * .05)], [.014, .03, .012], th=.009, nrm=(1, 0, .1), cam=.01, n=6, k=2, pal=3 if i % 2 == 0 else 2)   # 側腹肋甲
    m.mirror(g); return m
if __name__ == '__main__':
    M = []
    for n, f in (('juvenile', juvenile), ('gnaw', gnaw), ('true', truesting)):
        L = []
        for q in (1., .4): kit.Q = q; L.append(f())
        M.append((n, L))
    kit.Q = 1.; P = [*small.PAL, king.PAL]; [M.append((n, [f()])) for n, (f, _) in king.RIG.items()]; M.append(('far', [small.far()])); write(sys.argv[1], M, P)
