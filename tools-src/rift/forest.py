"""森林草原夜戰地形（R16）。forest.py <godot-rift/data/forest> → height.dat、mask.dat（R 草 G 水邊 B 遮蔽 A 碎石）、place.json（擺放、障礙、目標點、湖面、瀑布、河道光點）
範圍與裂谷相同（768×1536，一格一公尺），實際戰場 z 220～820。氣氛依使用者 2027-01-01 提供的參考圖：湖、瀑布、發光菌菇、草丘；形狀自行設計。"""
import numpy as np, json, sys, zlib, struct
W, L, X0, Z0 = 768, 1536, -384, -672; HMIN, HR = -48., 260.; rg = np.random.default_rng(4127); O = sys.argv[1]
def noise(seed, x, z, p):
    g = np.random.default_rng(seed).uniform(-1, 1, (257, 257)); u, v = x / p + 40, z / p + 90; i, j = np.floor(u).astype(int), np.floor(v).astype(int); f, h = u - i, v - j; f, h = f * f * (3 - 2 * f), h * h * (3 - 2 * h); a = lambda q, w: g[(j + w) % 257, (i + q) % 257]
    return (a(0, 0) * (1 - f) + a(1, 0) * f) * (1 - h) + (a(0, 1) * (1 - f) + a(1, 1) * f) * h
fbm = lambda s, x, z, p, n=4: sum(noise(s + k, x, z, p / 2 ** k) * .5 ** k for k in range(n)); sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
z, x = np.meshgrid(np.arange(L) + Z0 + .5, np.arange(W) + X0 + .5, indexing='ij'); z, x = z.astype(float), x.astype(float)
H = fbm(1, x, z, 150., 4) * 11 + np.maximum(fbm(9, x, z, 60., 3), 0) * 8 + 3.   # 起伏的草丘
rim = np.maximum(np.maximum(sm(255, 345, np.abs(x) + noise(5, x, z, 70.) * 26), sm(775, 845, z + noise(6, x, z, 60.) * 14)), sm(262, 195, z + noise(7, x, z, 80.) * 22)); H += rim * (52 + 22 * fbm(8, x, z, 90., 3)) + sm(.15, .9, rim) * np.abs(fbm(12, x, z, 30., 3)) * 14
WL = 0.; lakes = [(-40, 500, 74, 52), (150, 400, 46, 34), (-190, 620, 40, 30)]; wet = np.zeros_like(H)   # 湖：水面高度 0
for cx, cz, a, b in lakes: q = np.hypot((x - cx) / a, (z - cz) / b) + noise(20, x, z, 34.) * .20 + noise(21, x, z, 13.) * .07; k = sm(1.28, .80, q); H = H * (1 - k) + (-4.2 * sm(1.0, .45, q) - .2) * k + .9 * sm(1.35, 1.0, q) * (1 - k); wet = np.maximum(wet, sm(1.45, .95, q))
def stream(P, w):   # 溪流：沿折線挖淺溝
    global H, wet
    P = np.array(P, float); best = np.full(H.shape, 1e9)
    for a, b in zip(P[:-1], P[1:]): v = b - a; t = np.clip(((x - a[0]) * v[0] + (z - a[1]) * v[1]) / (v @ v), 0, 1); best = np.minimum(best, np.hypot(x - a[0] - v[0] * t, z - a[1] - v[1] * t))
    q = best + noise(22, x, z, 11.) * 2; k = sm(w * 2.2, w * .4, q); H = H * (1 - k) + np.minimum(H, -.75) * k; wet = np.maximum(wet, sm(w * 3, w, q))
stream([(20, 470), (70, 440), (112, 412)], 5); stream([(-100, 540), (-140, 580), (-165, 606)], 4.5); stream([(150, 372), (168, 330), (214, 296)], 4.5)
isl = sm(17, 8, np.hypot((x + 40) * .8, z - 498) + noise(23, x, z, 9.) * 2.5); H = H * (1 - isl) + (1.3 + .5 * noise(24, x, z, 8.)) * isl   # 湖心小島
falls = []   # 瀑布：岩壁上的缺口
for cx, cz, yw, w in ((236, 436, -1.25, 9), (222, 300, -.9, 7), (-262, 640, 1.45, 8)):
    d = np.array([np.sin(yw), np.cos(yw)]); u = (x - cx) * d[1] - (z - cz) * d[0]; v = (x - cx) * d[0] + (z - cz) * d[1]; face = sm(5, -3, v + noise(25, x, z, 6.) * 1.5) * sm(34, 20, np.abs(u)) * sm(-46, -22, v); top = 23 + 3 * noise(26, x, z, 18.) - 3.2 * sm(w * .75, w * .3, np.abs(u)); H = H * (1 - face) + np.maximum(H, top) * face
    pool = sm(15, 7, np.hypot(u, v - 9)); H = H * (1 - pool) + np.minimum(H, -1.3) * pool; wet = np.maximum(wet, sm(24, 12, np.hypot(u, v - 9))); falls.append([cx + d[0] * 2.5, cz + d[1] * 2.5, yw, w, 20.])
st = (0, 730); q = np.hypot(x - st[0], z - st[1]); k = sm(30, 12, q); H = H * (1 - k) + (H[int(st[1] - Z0), int(st[0] - X0)] * .5 + 2) * k
def blur(a, r):
    for ax in (0, 1): c = np.cumsum(np.pad(a, [(r + 1, r) if k == ax else (0, 0) for k in (0, 1)], mode='edge'), ax); a = (np.take(c, range(2 * r + 1, c.shape[ax]), ax) - np.take(c, range(0, c.shape[ax] - 2 * r - 1), ax)) / (2 * r + 1)
    return a
H = blur(H, 1); gy, gx = np.gradient(H); slope = np.hypot(gx, gy); ao = np.clip(1 - np.maximum(blur(H, 3) - H, 0) * .14 - np.maximum(blur(H, 12) - H, 0) * .03, .2, 1)
grass = np.clip((.62 + .55 * fbm(40, x, z, 42., 3)) * sm(.95, .55, slope) * sm(.05, .55, H - WL), 0, 1); rub = np.clip(fbm(80, x, z, 24., 3) * .8 + sm(.5, 1., slope) * .6 - .25 + wet * .3 * sm(.9, .1, H), 0, 1)
def png(p, a):
    h, w, c = a.shape; raw = b''.join(b'\0' + a[i].tobytes() for i in range(h)); k = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d)); open(p, 'wb').write(b'\x89PNG\r\n\x1a\n' + k(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, {3: 2, 4: 6}[c], 0, 0, 0)) + k(b'IDAT', zlib.compress(raw, 9)) + k(b'IEND', b''))
u = np.clip((H - HMIN) / HR * 65535, 0, 65535).astype(np.uint16); png(O + '/height.dat', np.stack([u >> 8, u & 255, np.zeros_like(u)], -1).astype(np.uint8)); png(O + '/mask.dat', (np.stack([grass, wet, ao, rub], -1) * 255).astype(np.uint8))
PL, block, glow = [], [], []; at = lambda A, a, b: A[int(np.clip(b - Z0, 0, L - 1)), int(np.clip(a - X0, 0, W - 1))]
spots = [(-40, 498), (176, 545), (-205, 470), (40, 330), (-110, 340), (215, 700)]; ex = (-95, 735)
free = lambda a, b, r: all(np.hypot(a - p, b - q) > 17 + r for p, q in spots + [ex, st])
def put(m, a, b, sink, s, t=.1, col=0.): PL.append([m, round(a, 2), round(b, 2), round(sink, 2), round(rg.uniform(0, 6.283), 3), round(rg.uniform(-t, t), 3), round(rg.uniform(-t, t), 3), round(s, 3)]); col > 0 and block.append([round(a, 2), round(b, 2), round(col, 2)])
n = 0
while n < 300:   # 樹：外圍成林、場中零星大樹
    a, b = rg.uniform(-370, 370), rg.uniform(190, 850); e = at(rim, a, b); dens = .9 if .03 < e < .75 else .12 if e <= .03 else .25
    if rg.random() < dens * (1 if at(wet, a, b) < .3 else 0) and at(slope, a, b) < 1.1 and free(a, b, 4): s = rg.uniform(.75, 1.45); put(f'tree{rg.integers(3)}', a, b, .5, s, .06, 1.05 * s); n += 1
n = 0
while n < 620:
    a, b = rg.uniform(-350, 350), rg.uniform(200, 830); s = rg.uniform(.3, 1.3) * (1 + 1.6 * at(rim, a, b) + .6 * (at(slope, a, b) > .7))
    if free(a, b, s) and (at(slope, a, b) > .45 or at(wet, a, b) > .35 or rg.random() < .12): put(f'rock{rg.integers(4)}', a, b, s * .3, s, .4, s * .82 if s > .9 else 0); n += 1
n = 0
while n < 900:   # 發光菌菇與花：水邊、石邊成叢
    a, b = rg.uniform(-340, 340), rg.uniform(205, 820)
    if (at(wet, a, b) > .25 or rg.random() < .10) and at(H, a, b) > .15 and at(slope, a, b) < .9:
        k = 'shroom' if rg.random() < .62 else 'flower'; c = rg.integers(3, 8)
        for _ in range(c): p, q = a + rg.normal() * 1.1, b + rg.normal() * 1.1; at(H, p, q) > .1 and put(k, p, q, .03, rg.uniform(.45, 1.5), .22)
        n += c; len(glow) < 60 and rg.random() < .5 and glow.append([round(a, 1), round(b, 1), 0 if k == 'shroom' else 1])
n = 0
while n < 170: cx, cz, a_, b_ = lakes[rg.integers(3)]; t, r = rg.uniform(0, 6.28), rg.uniform(.35, .92); a, b = cx + np.cos(t) * a_ * r, cz + np.sin(t) * b_ * r; (at(H, a, b) < -.5) and PL.append(['pad', round(a, 2), round(b, 2), 0, round(t * 3, 2), 0, 0, round(rg.uniform(.6, 1.7), 2)]); n += 1
dead = [['sam', int(rg.integers(1000)), round(rg.uniform(-240, 240), 1), round(rg.uniform(290, 760), 1), round(rg.uniform(0, 6.28), 2), 1.] for _ in range(26)]; dead = [d for d in dead if at(H, d[2], d[3]) > .4]
f = lambda p: [float(p[0]), 0, float(p[1])]; json.dump(dict(place=PL, block=block, dead=dead, spots=[f(p) for p in spots], exit=f(ex), start=f(st), falls=falls, glow=glow, water=WL, zlo=235.), open(O + '/place.json', 'w'), separators=(',', ':')); print('物件', len(PL), '障礙', len(block), '高', H.min().round(1), H.max().round(1), '水面積', int(((H < WL) & (z > 200)).sum()))
