"""仙舟無畏艦（2720 m）。依官方圖重建：弧底船身、綠野甲板一路升上卷曲艉台、階梯回紋翼牆、光環與 V 形垂飾、直立浮空膠囊；穹頂城市沿用"""
from kit import *
from city import city
HI = bool(os.environ.get('AX_HI'))   # 高細節版：只給 Godot 的虛擬幾何用
def build(atlas, lite=False):
    M = 84.8 / 2720; k = Kit(M, 19, atlas, lite); k.T = 40 * M; m = M; Y = V3(0, 1, 0); Z = V3(0, 0, 1)
    HU, UM, CH, JD, SL, X = V3(.040, .036, .040), V3(.062, .052, .050), V3(.60, .535, .38), V3(.135, .205, .190), V3(.27, .33, .32), V3(.020, .021, .026); LK = Y
    R = lambda *p: Rail([(x, y, z) for z, x, y in p]).by_z(60)
    Gt = R((-38.5, 5.6, 3.7), (-33, 8.2, 3.0), (-27, 10.8, 2.5), (-20, 13.2, 2.1), (-13, 14.6, 1.9), (-5, 15.1, 1.9), (2, 13.6, 1.9), (8, 10.2, 2.1), (14, 7.3, 2.5), (21, 4.7, 3.1), (27, 3.0, 3.9), (33, 1.75, 5.1), (38, .85, 6.6), (42.2, .16, 8.35)); Gl = R((-38.5, 5.2, 1.4), (-33, 7.9, .5), (-27, 10.5, .2), (-20, 12.9, 0), (-13, 14.3, 0), (-5, 14.8, 0), (2, 13.3, 0), (8, 10.1, -.1), (14, 7.4, -.1), (21, 4.9, .3), (27, 3.3, .9), (33, 2.0, 1.9), (37, 1.0, 2.7), (39.6, .22, 3.3))
    K = R((-37.4, 2.6, -2.2), (-33, 5.0, -4.2), (-27, 7.4, -5.3), (-20, 9.4, -5.7), (-13, 10.5, -5.8), (-5, 10.8, -5.8), (2, 9.7, -5.6), (8, 7.6, -5.1), (14, 5.2, -4.3), (21, 3.1, -2.6), (27, 2.0, -.9), (33, 1.2, .8), (37.5, .5, 2.2)); B = R((-36.2, .9, -4.6), (-32, 1.0, -8.0), (-27, 1.0, -9.9), (-13, 1.1, -10.9), (0, 1.1, -11.3), (8, 1.0, -11.4), (11, .9, -10.6), (14, .75, -8.0), (18, .62, -5.2), (24, .50, -2.3), (30, .40, -.1), (37.0, .24, 2.0))
    zu = lambda r_, z: float(np.clip((z - r_.P[0, 2]) / (r_.P[-1, 2] - r_.P[0, 2]), 0, 1)); s0 = len(k.F); on = lambda a, b, z, v, o=.06: (lambda p, q: p * (1 - v) + q * v + V3(o, 0, 0))(a.z(z), b.z(z)); bow = 21.2
    def cut(r_, z0, z1, d=0., n_=40): return Rail([r_.z(z) - V3(d, 0, 0) for z in np.linspace(max(z0, r_.P[0, 2]), min(z1, r_.P[-1, 2]), n_)], raw=True)
    zP = {'Gt': bow + .1, 'Gl': bow + .1, 'K': bow - 1.2, 'B': bow - 2.9}; mid = lambda r_, nm: cut(r_, -99, zP[nm] + .25); fwd = lambda r_, nm: cut(r_, zP[nm] - .25, 99)   # 兩段都伸進隔環底下
    bk = dict(lens=(300, 400), gap=.0, h=(.2, .2), c=.1, seg=60)
    for a_, b_, na, nb in ((Gt, Gl, 'Gt', 'Gl'), (Gl, K, 'Gl', 'K'), (K, B, 'K', 'B')): k.skin(cut(a_, zP[na] - 4, zP[na] + 4, .12), cut(b_, zP[nb] - 4, zP[nb] + 4, .12), 1, col=HU, **bk)   # 接縫後的襯板
    # 舷帶（玉綠）與艦艏（香檳金）
    gp = dict(lens=(70, 150), gap=1.6, h=(1.6, 4.), c=1.4, seg=30); k.skin(mid(Gt, 'Gt'), mid(Gl, 'Gl'), 1, col=JD, **gp); k.skin(fwd(Gt, 'Gt'), fwd(Gl, 'Gl'), 1, col=CH, mat=3, **{**gp, 'lens': (110, 190), 'h': (1.2, 2.4)})
    # 上層側舷：層疊街區（高低錯落的塊體＋燈火）
    k.skin(mid(Gl, 'Gl'), mid(K, 'K'), 5, lens=(90, 260), gap=3.4, h=(2.5, 6.), c=1.2, seg=40, col=UM * 1.25, under=.35, jit=.10); k.skin(fwd(Gl, 'Gl'), fwd(K, 'K'), 2, col=UM * 1.3, **gp)
    rg = np.random.default_rng(4)
    if not lite:
        for _ in range(92):
            z = rg.uniform(-34, 19.5); v = (rg.integers(5) + .5 + rg.choice((-.22, .22))) / 5; L = rg.uniform(1.4, 4.2); c = ('win', 'win2', 'port', 'win')[rg.integers(4)]; a, b = on(Gl, K, z + L, v, .42), on(Gl, K, z, v, .42); up = unit(Gl.z(z) - K.z(z)); k.strip(a, b, up, c, rg.uniform(7, 12), col=UM * 3, lift=3.5)
        for _ in range(26):
            z = rg.uniform(-33, 18); v = (rg.integers(5) + .5) / 5; o = on(Gl, K, z, v, .1); d = unit(Gl.z(z + .5) - Gl.z(z)); up = unit(Gl.z(z) - K.z(z)); k.box_o(o, d, up, rg.uniform(.6, 2.6), rg.uniform(.25, .7), rg.uniform(.5, 1.1), HU * rg.uniform(1.2, 2.6), None, .04)
    # 下層船底：大片暗色縱板；龍骨兩側暖光
    k.skin(cut(K, -99, 99), cut(B, -99, 99), (1, 1.3, 1.3), lens=(200, 420), gap=2.4, h=(1.6, 4.), c=1.4, seg=34, col=UM * .9, bulge=lambda t: .55 * math.sin(math.pi * min(1, t * 1.1))); k.skin(B, Rail([(0, p[1] - .02, p[2]) for p in B.P], raw=True), 1, col=HU, out=-Y, **gp); k.ribbon([B.z(z) + V3(.10, .32, 0) for z in np.linspace(-35, 10.4, 22)], 9., n=(1, -.35, 0), lift=2., cell='lamp_white', col=CH); k.tube([B.z(z) for z in np.linspace(-36, 36.8, 60)], .20, 6, CH * .5, 1); k.box(0, 1.25, -11.9, -11.2, 5.0, 11.0, .12, col=CH * .7)
    for p, w, c in ((Gt, .30, CH), (Gl, .22, CH * .75), (K, .20, JD * .7)): k.sweep([p.z(z) + V3(.05, 0, 0) for z in np.linspace(p.P[0, 2], p.P[-1, 2], 70 if not lite else 20)], [(-w, -w), (w, -w), (w, w), (-w, w)], Y, c, 3)   # 包邊
    # 艏艉分界的弧形隔環
    for z, w in ((bow + .1, .55),): k.sweep([Gt.z(z) + V3(.12, .3, 0), Gl.z(z) + V3(.22, 0, 0), on(Gl, K, z - .6, .5, .30), K.z(z - 1.3) + V3(.15, 0, 0), B.z(z - 3.) + V3(.2, 0, 0)], [(-.16, -w), (.16, -w), (.16, w), (-.16, w)], Z, CH * .9, 3, sm=6)
    # 回紋：舷帶與艦艏
    def key(z0, z1, per, va, vb, w, col=CH, f=(Gt, Gl)):
        z = z0
        while z < z1 - per * .9:
            q = [(0, vb), (0, va), (.72, va), (.72, vb - (vb - va) * .22), (.26, vb - (vb - va) * .22), (.26, va + (vb - va) * .42), (.48, va + (vb - va) * .42)]; n0 = len(k.F); k.ribbon([on(f[0], f[1], z + a * per, v, .16) for a, v in q], w, lift=1., cell='plain', sm=0, frame=False); k.F[n0:] = [(P, N, U, mt, col, False) for P, N, U, mt, c, a in k.F[n0:]]; z += per
    if not lite: key(-33, 20, 4.4, .20, .80, 7.5); key(23.5, 36.5, 3.4, .16, .62, 6., HU * 1.6); key(12.5, 20.5, 4.0, .12, .40, 7., CH, (Gl, K))
    # 內舷牆＋白光帶、甲板
    ins = lambda z: 1.9 * float(np.clip((40 - z) / 26, .12, 1)); dy = lambda z: -.2 if z < 13 else -.2 + (z - 13) ** 1.35 * .062; zs = np.linspace(-31.5, 40.2, 46); Gi = Rail([Gt.z(z) - V3(min(ins(z), Gt.z(z)[0] * .7), .05, 0) for z in zs], raw=True); Dk = Rail([(max(.05, Gi(i / 45)[0] - .9 * min(1, ins(z))), dy(z), z) for i, z in enumerate(zs)], raw=True)
    k.skin(Rail(Gt.P, raw=True), Rail([Gt.P[i] - V3(min(ins(p[2]), p[0] * .7), .05, 0) for i, p in enumerate(Gt.P)], raw=True), 1, col=SL * .8, out=Y, **gp); k.skin(Gi, Dk, 1, col=SL * 1.15, out=(-1, .3, 0), **{**gp, 'h': (.8, 1.6)}); k.ribbon([Gi(t) * .45 + Dk(t) * .55 + V3(-.10, .06, 0) for t in np.linspace(.04, .93, 40)], 9, n=(-1, .4, 0), lift=1., cell='lamp_white', col=SL)
    # 階梯回紋翼牆
    def fret(poly, inlay, c1=JD * 1.15):
        za, zb = max(p[0] for p in poly), min(p[0] for p in poly); xa, xb = Gt.z(za)[0] - 1.0, Gt.z(zb)[0] - 1.0; gx = lambda z: xa + (xb - xa) * (z - za) / (zb - za)   # 每片翼牆是平的
        def wall(P, x0, x1, col, c, mat=None): n = len(P); V = [(gx(z) + x0, y, z) for z, y in P] + [(gx(z) + x1, y, z) for z, y in P]; F = [tuple(range(n)), tuple(range(n, 2 * n))[::-1]] + [(j, j + n, (j + 1) % n + n, (j + 1) % n) for j in range(n)]; a2 = sum(P[i - 1][0] * P[i][1] - P[i][0] * P[i - 1][1] for i in range(n)); F = F if a2 < 0 else [f[::-1] for f in F]; ff = newell(np.array(V)[list(F[0])]); F = F if ff[0] < 0 else [f[::-1] for f in F]; k.solid(V, F, c, col=col, mat=mat)
        wall(poly, -.34, .34, c1, .12); lp = [(z, y) for z, y in poly] + [poly[0]]; k.sweep([V3(gx(z), y, z) for z, y in lp], [(-.20, -.46), (.20, -.46), (.20, .46), (-.20, .46)], (1, 0, 0), CH, 3, caps=False)
        for sx in (-.38, .38): n0 = len(k.F); k.ribbon([V3(gx(z) + sx, y, z) for z, y in inlay], 11, n=(np.sign(sx), 0, 0), lift=1.2, cell='plain', sm=0, frame=False); k.F[n0:] = [(P, N, U, mt, CH, False) for P, N, U, mt, c, a in k.F[n0:]]
        k.ribbon([V3(gx(z) + .36, y, z) for z, y in [(z, y + .55) for z, y in inlay[:2]]], 7, n=(1, 0, 0), lift=1.2, sm=0)
    fret([(-6.5, 1.7), (-8.0, 2.9), (-12.4, 3.3), (-13.4, 4.7), (-16.2, 5.0), (-18.3, 7.0), (-19.3, 6.8), (-18.0, 3.9), (-18.2, 1.7)], [(-9.0, 2.35), (-15.6, 2.6), (-15.6, 4.0), (-14.4, 4.0), (-14.4, 3.3)]); fret([(-19.6, 1.8), (-20.6, 4.4), (-24.6, 5.2), (-25.8, 7.9), (-29.4, 9.2), (-32.2, 12.4), (-33.6, 12.0), (-31.4, 7.4), (-31.0, 2.4)], [(-21.6, 3.2), (-29.4, 3.8), (-29.4, 7.2), (-27.2, 7.0), (-27.2, 5.2), (-28.4, 5.2)])
    # 月牙尾翼（外弧帶＋新月板）＋支臂
    wA = Rail([(15.0, -2.6, 3.4), (19.6, -2.2, .4), (22.3, -1.6, -4.5), (23.4, -1.3, -9.8), (22.5, -1.2, -15), (20.4, -1.25, -19.6), (18.4, -1.4, -23.0)]); wB = Rail([(14.8, -2.75, 2.6), (18.3, -2.35, -1.), (20.5, -1.8, -5), (21.3, -1.5, -10), (20.5, -1.4, -14.5), (18.6, -1.45, -18.6), (16.6, -1.55, -22.2)]); cA = Rail([(17.6, -1.5, -20.4), (22.6, -1.1, -21.8), (25.2, -.7, -25.6), (26.1, -.4, -30.4), (25.3, -.5, -35.2), (23.6, -.8, -38.4)]); cB = Rail([(16.6, -1.7, -23.2), (18.6, -1.5, -25.2), (20.7, -1.2, -28.4), (22.2, -1.0, -32.2), (22.9, -.95, -35.8), (23.2, -.9, -38.2)])
    bl = dict(lens=(90, 170), h=(1.2, 2.6), rim=7.); n_ = unit((-.14, 1, 0)); k.blade(wA, wB, lambda t: .42 - .08 * t, n_, 2, SL * .62, CH * .8, **bl); k.blade(cA, cB, lambda t: .40 - .20 * t, n_, 3, SL * .62, CH * .8, **bl)
    for A_, B_, v, t0, t1 in ((wA, wB, .30, .06, .97), (cA, cB, .22, .10, .95)): k.ribbon([A_(t) * (1 - v) + B_(t) * v + n_ * .40 for t in np.linspace(t0, t1, 14)], 8, n=n_, lift=1.6, cell='lamp_white', col=CH)
    for a, b in (((12.2, -1.8, -20.5), (17.4, -1.6, -22.2)), ((9.6, -2.2, -28.0), (18.8, -1.5, -25.6))): k.beam(a, b, Y, 1.0, .7, .55, .45, CH * .55, 1); k.ribbon([V3(*a) + Y * .29, V3(*b) + Y * .24], 6, n=Y, lift=.5, cell='lamp_white', sm=0, frame=False)
    # 光環：右半（圓心 (0,2.2)、半徑 16.3，z=-17.4）→ V 形垂飾
    rz = -17.4; oc = V3(0, 2.2, rz); q = lambda d: oc + V3(math.cos(math.radians(d)), math.sin(math.radians(d)), 0) * 16.3; path = [q(d) for d in np.arange(60, -69, -4 if not lite else -12)] + [V3(4.55, -13.0, rz), V3(3.7, -12.85, rz)]; sec_ = [(-.42, -.62), (.42, -.62), (.56, -.40), (.56, .40), (.42, .62), (-.42, .62), (-.56, .40), (-.56, -.40)]; k.sweep(path, sec_, Z, CH * .75, 3)
    for zz, sn in ((.64, 1), (-.64, -1)): k.ribbon([p + V3(0, 0, zz) for p in path[:-2]], 10, n=(0, 0, sn), lift=.6, sm=0, col=SL); k.ribbon([V3(3.45, -13.4, rz + zz), V3(1.45, -19.4, rz + zz)], 8, n=(0, 0, sn), lift=.6, sm=0, col=SL)
    k.sweep([V3(3.7, -12.6, rz), V3(1.15, -20.0, rz)], [(a * 1.05, b) for a, b in sec_], Z, CH * .75, 3); k.beam((0, -20.2, rz), (1.5, -20.2, rz), Y, 1.24, 1.24, 1.0, 1.0, CH * .75, 1)
    # 光環上端：弧線到頂後立起短柱（官方圖；粉絲 3D 圖的大綠球與 C 形環是誤植，已移除）
    e = q(60); k.sweep([e + V3(.15, -1.1, 0), e + V3(-.10, 1.4, 0), e + V3(-.18, 3.6, 0)], [(a * 1.25, b * 1.1) for a, b in sec_], Z, CH, 3); k.box_o(e + V3(-.18, 3.75, 0), Y, Z, .5, 1.75, 1.75, CH * 1.05, 1, .12); k.box_o(e + V3(.35, -.55, 0), q(58) - q(62), Z, 1.5, 1.7, 1.6, CH * .85, 1, .12); [k.ribbon([e + V3(-.08, 1.0, zz), e + V3(-.16, 3.2, zz)], 7, n=(0, 0, zz), lift=.6, sm=0, col=SL) for zz in (.70, -.70)]
    for i, d in enumerate((50, 47.5, 44, 42, 38.5)): k.box_o(q(d), q(d - 1) - q(d + 1), Z, (1.0, .5, .9, .4, .6)[i], 1.42, 1.28, CH * 1.1, 1, .06)   # 青銅→玉色的階梯過渡
    # 舷側砲與近防
    k.turret((12.3, 1.95, 1.4), Y, Z, 7.5, 2, JD * 1.4, 9); k.turret((7.0, 2.6, 12.0), Y, Z, 7.5, 2, JD * 1.4, 9); [k.ciws((Gt.z(z)[0] - .9, Gt.z(z)[1], z), Y, (1, .2, .6), 8, SL) for z in (-2.5, 5.5, 16.5)]; [0 for z, t in ((9, 'lamp_cyan'), (-4.6, 'lamp_red'), (19, 'lamp_cyan'))]
    # 引擎橫樑
    k.beam((0, -8.5, -35.2), (5.4, -8.5, -35.3), Y, 2.2, 2.0, 1.5, 1.3, UM * 1.6, 0, plates=dict(rows=(20,), lens=(40, 70), gap=1.5, h=(1, 2.), c=.9)); k.beam((5.2, -8.5, -35.3), (11.2, -8.95, -36.2), Y, 2.0, 1.2, 1.2, .8, UM * 1.6, 0, plates=dict(rows=(20,), lens=(40, 70), gap=1.5, h=(1, 2.), c=.9)); k.ribbon([(1.2, -7.85, -34.9), (5.2, -7.85, -35.0), (11.0, -8.50, -35.9)], 7, n=Y, lift=1.5, cell='lamp_white', sm=0, col=CH); k.nozzle((5., -8.5, -36.0), (0, 0, -1), .78, 1.5, 'noz_cyan', CH * .4, 28); k.nozzle((10., -8.9, -36.6), (0, 0, -1), .55, 1.1, 'noz_cyan', CH * .4, 24)
    # ── 艉台（右半）：綠坡＋卷頂
    fr = [(6.6, -.2, -30.2), (5.9, .5, -32.0), (5.0, 2.4, -34.0), (4.1, 5.4, -36.0), (3.4, 8.6, -37.8), (3.0, 11.2, -39.2)]; bk = [(6.9, .3, -34.5), (6.2, 1.4, -36.6), (5.4, 3.6, -38.4), (4.6, 6.4, -40.0), (4.0, 9.4, -41.3), (3.6, 12.0, -42.2)]; Fr, Bk = Rail(fr), Rail(bk); Fo = Rail([p + V3(.9, .5, .3) for p in Fr.P], raw=True); k.skin(Fo, Bk, 2, col=JD, out=(1, 0, 0), **gp); k.skin(Fr, Fo, 1, col=CH, out=(-.3, .5, 1), lens=(160, 240), gap=1.2, h=(1, 1.6), c=1., seg=30); k.sweep(Fo.P[::2], [(-.2, -.2), (.2, -.2), (.2, .2), (-.2, .2)], (1, 0, 0), CH, 1)
    fz = lambda z: float(np.interp(-z, [-p[2] for p in Fo.P], [p[0] for p in Fo.P])); zz_ = np.linspace(-29.4, -38.4, 14); k.skin(Rail([Gt.z(z) - V3(.1, .08, 0) for z in zz_], raw=True), Rail([(max(.5, fz(z) - .5), Gt.z(z)[1] - .35, z) for z in zz_], raw=True), 1, col=SL * .8, out=Y, **gp)   # 艉台兩側的平台
    n0 = len(k.F); k.ribbon([Fo(t) * .5 + Bk(t) * .5 + V3(.16, 0, 0) for t in (.12, .34)] + [Fo(.34) * .8 + Bk(.34) * .2 + V3(.16, 0, 0), Fo(.62) * .8 + Bk(.62) * .2 + V3(.16, 0, 0), Fo(.62) * .4 + Bk(.62) * .6 + V3(.16, 0, 0), Fo(.86) * .4 + Bk(.86) * .6 + V3(.16, 0, 0)], 10, n=(1, 0, 0), lift=1.4, cell='plain', sm=0, frame=False); k.F[n0:] = [(P, N, U, mt, CH, False) for P, N, U, mt, c, a in k.F[n0:]]
    k.skin(Bk, Rail([(0, p[1], p[2] - .2) for p in Bk.P], raw=True), 2, col=HU * 1.8, out=(0, .3, -1), **gp); k.skin(Rail([(5.4, 3.6, -38.4), (5.3, 1.6, -38.6), (3.4, -1.6, -37.6), (.9, -4.4, -36.4)]), Rail([(0, 3.6, -38.6), (0, 1.4, -38.9), (0, -1.8, -37.9), (0, -4.6, -36.6)]), 2, col=HU * 1.6, out=(0, 0, -1), **gp)
    k.mirror(s0)
    # ════ 甲板地形（綠野、田塊、林叢）與白色步道
    def dx(z): return Dk.z(float(np.clip(z, -31.4, 40)))[0]
    gr = np.array([(.060, .215, .105), (.085, .260, .120), (.125, .300, .135), (.170, .330, .150), (.050, .180, .110)]); nzg = np.random.default_rng(8).random((30, 30)); no = lambda x, z: float(nzg[int(x * .35 + 40) % 30, int(z * .28 + 60) % 30] * .5 + (math.sin(x * .55 + math.sin(z * .3) * 2) * .5 + .5) * .5); Zg = np.linspace(-31.2, 39.6, 72 if not lite else 20); nx = 14 if not lite else 4
    for z0, z1 in zip(Zg, Zg[1:]):
        for i in range(-nx, nx):
            P = [V3(dx(z) * j / nx, dy(z) + .10 * math.sin(j * 1.7 + z * .6) * (1 - abs(j) / nx) * 0 + (abs(j) / nx) ** 6 * .25, z) for j, z in ((i, z0), (i, z1), (i + 1, z1), (i + 1, z0))]; c = np.array([gr[int(no(p[0], p[2]) * 4.99)] * .5 + gr[int(no(p[0] * 1.6 + 9, p[2] * 1.4) * 4.99)] * .5 for p in P]); k.face(P, [Y] * 4, None, 0, c)
    slope = lambda t, u: V3(Fr(t)[0] * u, Fr(t)[1], Fr(t)[2])   # 艉坡
    for i in range(16 if not lite else 5):
        n_t = 16 if not lite else 5; t0, t1 = i / n_t, (i + 1) / n_t
        for j in range(-6, 6): P = [slope(t0, j / 6), slope(t0, (j + 1) / 6), slope(t1, (j + 1) / 6), slope(t1, j / 6)]; c = np.array([(gr[int(no(p[0], p[1] * 2 + 5) * 4.99)] if t0 < .93 else HU * 2.0 + JD * .1) for p in P]); P, c = (P, c) if newell(P)[2] > 0 else (P[::-1], c[::-1]); k.face(P, None, None, 0, c)
    WH = V3(.62, .64, .60)
    def road(pts, w=11, f=None): n0 = len(k.F); k.ribbon([V3(x, dy(z) + .03, z) for x, z in pts] if f is None else pts, w, n=Y if f is None else f, lift=1.2, cell='plain', sm=0, frame=False); k.F[n0:] = [(P, N, U, mt, WH, False) for P, N, U, mt, c, a in k.F[n0:]]
    for r_ in ([(5.6, -13.6), (8.3, -13.6), (8.3, -9.6)], [(8.3, -6.2), (8.3, -4.6), (7.2, -2.4)], [(2.6, -11.2), (4.6, -9.2), (4.6, -3.0)], [(3.1, 5.2), (1.3, 9.8)], [(5.4, 6.2), (2.2, 7.4)], [(-5.6, -13.6), (-8.2, -13.6), (-8.2, -10.0)], [(-8.2, -6.4), (-8.2, -5.4), (-7.6, -5.0)], [(-2.8, -11.2), (-5.0, -9.0), (-5.0, -5.8)], [(-5.4, 1.5), (-4.8, 3.0), (-4.8, 7.3), (-.8, 7.3), (-.8, 9.8)], [(0, 14.8), (0, 20.5), (1.2, 22.4), (0, 24.5)], [(0, -22.8), (0, -24.6)], [(0, -28.2), (0, -30.2)]): road(r_)
    road([slope(t, u) + V3(0, .06, .06) for t, u in ((.02, 0), (.16, 0), (.26, -.35), (.40, -.35), (.50, .1), (.58, .1))], 10, (0, .5, 1)); [k.lathe(slope(t, u) + V3(0, .02, .05), unit((0, .55, .83)), [(0, r_ * 1.15), (.08, r_ * 1.15), (.08, r_)] + [(.08 + r_ * .7 * math.sin(a), r_ * math.cos(a)) for a in np.linspace(.2, 1.57, 6)], 28, V3(.72, .80, .82), 3, (False, False)) for t, u, r_ in ((.26, -.35, .75), (.42, .30, .6), (.58, .1, .42))]; [k.lathe((x, dy(z), z), Y, [(0, r_ * 1.15), (.08, r_ * 1.15), (.08, r_)] + [(.08 + r_ * .7 * math.sin(a), r_ * math.cos(a)) for a in np.linspace(.2, 1.57, 6)], 28, V3(.72, .80, .82), 3, (False, False)) for x, z, r_ in ((0, 24.8, .55), (1.4, 18.0, .7))]
    if not lite:
        dm = ((0, -16.7, 6.6), (5.2, 1.5, 4.9), (-6.5, -2.2, 4.4), (0, 12.3, 3.1), (8.3, -7.8, 2.3), (-8.2, -8.2, 2.3), (-.1, -26.4, 2.4)); T = 0
        while T < 420:
            z = rg.uniform(-30, 27); x = rg.uniform(-1, 1) * (dx(z) - .5); edge = abs(x) / max(dx(z), .1)
            if any((x - a) ** 2 + (z - b) ** 2 < r_ * r_ for a, b, r_ in dm) or rg.random() > .25 + edge * .75: continue
            r_ = rg.uniform(.10, .26); k.lathe((x, dy(z), z), Y, [(0, r_ * .8), (r_ * .7, r_), (r_ * 1.5, r_ * .55), (r_ * 1.9, 0)], 6, V3(.060, .200, .085) * rg.uniform(.8, 1.5), 0, (False, False), sharp=-1, ph=rg.random()); T += 1
        for _ in range(60):   # 田莊、樓閣
            z = rg.uniform(-29, 22); x = rg.uniform(-1, 1) * (dx(z) - 1.); 
            if any((x - a) ** 2 + (z - b) ** 2 < (r_ + .4) ** 2 for a, b, r_ in dm): continue
            w, d_, h_ = rg.uniform(.14, .30), rg.uniform(.16, .36), rg.uniform(.10, .30); k.box(x - w, x + w, dy(z), dy(z) + h_, z - d_, z + d_, .01, col=V3(.42, .38, .30)); V = [(x - w * 1.3, dy(z) + h_, z - d_ * 1.2), (x + w * 1.3, dy(z) + h_, z - d_ * 1.2), (x + w * 1.3, dy(z) + h_, z + d_ * 1.2), (x - w * 1.3, dy(z) + h_, z + d_ * 1.2), (x, dy(z) + h_ + .14, z - d_ * .8), (x, dy(z) + h_ + .14, z + d_ * .8)]; [k.face(np.array([V[i] for i in f]), None, None, 0, V3(.06, .15, .15)) for f in ((0, 3, 5, 4), (2, 1, 4, 5), (1, 0, 4), (3, 2, 5))]
    for i, (x, z, r_, h_) in enumerate(((0, -16.7, 5.9, 3.75), (5.3, 1.45, 4.5, 2.95), (-6.55, -2.25, 3.75, 2.5), (0, 12.3, 2.5, 1.75), (8.3, -7.85, 1.75, 1.3), (-8.2, -8.25, 1.75, 1.3), (-.05, -26.45, 1.85, 1.35))): city(k, x, z, dy(z) + .36, r_, h_, 40 + i, HI)
    # 艉台卷頂
    k.lathe((-3.5, 12.1, -40.9), (1, 0, 0), [(0, 1.0), (.15, 1.25), (6.85, 1.25), (7.0, 1.0)], 32, HU * 2.2, 0); [k.lathe((x, 12.1, -40.9), (1, 0, 0), [(0, .9), (.1, 1.45), (.35, 1.45), (.45, .9)], 32, CH, 1) for x in (-3.75, 3.30)]; k.sweep([(-3.3, 11.4, -39.25), (-1.6, 11.95, -39.3), (0, 12.1, -39.3), (1.6, 11.95, -39.3), (3.3, 11.4, -39.25)], [(-.3, -.35), (.3, -.35), (.3, .35), (-.3, .35)], Z, CH, 1, sm=5); k.strip((-2.6, 10.1, -38.45), (2.6, 10.1, -38.45), unit((0, .87, -.45)), 'lamp_cyan', 10, lift=4)
    # 艏尖：包角與龍骨前緣
    k.sweep([(0, 8.5, 42.35), (0, 6.6, 42.0), (0, 4.9, 41.0), (0, 3.4, 39.7), (0, 2.6, 38.2), (0, 1.9, 36.6)], [(-.35, -.24), (.35, -.24), (.35, .24), (-.35, .24)], (1, 0, 0), CH, 1, sm=6); k.turret((0, dy(30.2) + .9, 30.6), unit((0, 1, -.18)), Z, 6.5, 2, CH * .9, 9); k.box(-1.25, 1.25, dy(30) - .6, dy(30) + .95, 28.8, 32.2, .15, col=CH * .8); 0
    # 直立浮空膠囊（官方圖與 3D 圖都是直立的）
    cy = 18.2; hx = lambda w, d_: [(w * a, d_ * b) for a, b in ((-1, -.55), (-.55, -1), (.55, -1), (1, -.55), (1, .55), (.55, 1), (-.55, 1), (-1, .55))]
    def pr(y0, y1, w0, w1, d0, d1, col, mat, c=.06): V = [(x, y0, rz + z) for x, z in hx(w0, d0)] + [(x, y1, rz + z) for x, z in hx(w1, d1)]; F = [tuple(range(8)), tuple(range(8, 16))[::-1]] + [(j, j + 8, (j + 1) % 8 + 8, (j + 1) % 8) for j in range(8)]; k.solid(V, F, c, col=col, mat=mat)
    for a in ((cy - 3.6, cy - 2.7, .35, .80, .30, .62), (cy + 2.7, cy + 3.6, .80, .35, .62, .30)): pr(*a, CH, 1)
    for s_ in (1, -1): k.box(*sorted((s_ * .46, s_ * .84)), cy - 2.75, cy + 2.75, rz - .62, rz + .62, .08, col=CH, mat=1)
    k.box(-.5, .5, cy - 2.7, cy + 2.7, rz - .34, rz + .34, .04, col=X, mat=1); [k.strip((0 - .0, cy - 2.4, rz + z), (0, cy + 2.4, rz + z), (-1 if z > 0 else 1, 0, 0), 'lamp_green', 60, lift=0) if False else k.ribbon([(0, cy - 2.35, rz + z), (0, cy + 2.35, rz + z)], 17, n=(0, 0, z), lift=1., cell='lamp_green', sm=0, frame=False) for z in (.36, -.36)]; k.box(-.28, .28, cy + 3.5, cy + 4.0, rz - .24, rz + .24, .06, col=CH, mat=1); k.box(-.28, .28, cy - 4.0, cy - 3.5, rz - .24, rz + .24, .06, col=CH, mat=1)
    # 中央引擎與腹部
    k.nozzle((0, -8.5, -36.1), (0, 0, -1), 1.0, 1.8, 'noz_cyan', CH * .4, 32); k.beam((0, -8.6, -28.5), (0, -8.5, -34.6), Y, 2.0, 2.2, 1.8, 1.6, UM, 0); 0
    return k
if __name__ == '__main__': ship_main(build, 'AX_XZD', 71, dict(HP_ENGINE_1=(0, -8.5, -38.0), HP_ENGINE_2=(-5, -8.5, -37.6), HP_ENGINE_3=(5, -8.5, -37.6), HP_ENGINE_4=(-10, -8.9, -37.8), HP_ENGINE_5=(10, -8.9, -37.8)), frag=False)
