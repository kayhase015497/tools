"""裂谷地形（格拉默的餘燼，陸戰 FPS）。terrain.py <輸出夾> → height.dat（PNG，RG＝高度）、mask.dat（PNG，R 焦黑 G 裂縫火光 B 遮蔽 A 碎石）、place.json（物件擺放）
範圍 768×1536 公尺，一格一公尺；x＝−384～384、z＝−672～864。前段（z 860～220）是凹凸不平的焦土平原，z≈200 收進裂谷，王蟲在 z≈−560 的崖後。
玩家降落在 z≈790 往 −Z 打（使用者 2026-12-31 指定：平原戰一路推進到裂谷）。"""
import numpy as np, json, sys, zlib, struct
W, L, X0, Z0 = 768, 1536, -384, -672; HMIN, HR = -48., 260.; rg = np.random.default_rng(26710)
def noise(seed, x, z, p):   # 週期 p 公尺的平滑亂數，-1～1
    g = np.random.default_rng(seed).uniform(-1, 1, (257, 257)); u, v = x / p + 40, z / p + 90; i, j = np.floor(u).astype(int), np.floor(v).astype(int); f, h = u - i, v - j; f, h = f * f * (3 - 2 * f), h * h * (3 - 2 * h); a = lambda q, w: g[(i + q) % 257, (j + w) % 257]
    return (a(0, 0) * (1 - f) + a(1, 0) * f) * (1 - h) + (a(0, 1) * (1 - f) + a(1, 1) * f) * h
def fbm(seed, x, z, p, n=4): return sum(noise(seed + k, x, z, p / 2 ** k) * .5 ** k for k in range(n))
sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
z, x = np.meshgrid(np.arange(L) + Z0 + .5, np.arange(W) + X0 + .5, indexing='ij'); z, x = z.astype(float), x.astype(float)
PLN = sm(150, 262, z + 26 * noise(71, x, z, 70.)); cx = (34 * np.sin(z / 150) + 14 * np.sin(z / 57 + 1)) * (1 - sm(150, 330, z)); hw = (64 + 15 * np.sin(z / 88 + 1) + 20 * sm(-250, -380, z)) * (1 - PLN) + (322 + 22 * np.sin(z / 61)) * PLN
side = np.sign(x - cx); d = np.abs(x - cx)
stri = np.abs(noise(31, z + side * 700, x * .12, 9.)) * 7 + np.abs(noise(32, z + side * 300, x * .1, 23.)) * 13 + noise(33, x, z, 60.) * 9   # 岩壁豎紋：沿牆變化快、往上幾乎不變
e = d - hw + stri; top = 104 + 26 * noise(34, x, z, 130.) + 10 * noise(35, x, z, 40.); top = top * (1 - .52 * sm(300, 420, z))
wall = sm(0, 15, e) * .42 + sm(17, 31, e) * .36 + sm(36, 70, e) * .22   # 兩層台階
end = z + 418 + 16 * noise(36, x, z, 34.) + np.abs(noise(37, x, z * .1, 11.)) * 9; wend = sm(0, -34, end) * .8 + sm(-34, -80, end) * .2; back = sm(812, 856, z + 8 * noise(38, x, z, 25.)) * .6
rise = np.maximum(np.maximum(wall, wend), back * .8)
floor = fbm(1, x, z, 70., 5) * 4.2 + np.abs(fbm(9, x, z, 19., 3)) * 1.5 + 4.5 * sm(20, 64, d) * (1 - PLN)
swell = fbm(90, x, z, 120., 3) * 9.5 + np.abs(fbm(93, x, z, 46., 3)) * 7.5 - 3.5 + (1 - np.abs(fbm(96, x * .55 + z * .2, z, 64., 2))) ** 3 * 5.0   # 平原：長浪、土丘、被炮火翻起的稜
floor = floor * (1 - .25 * PLN) + swell * PLN
mounds = [(rg.uniform(-230, 230), rg.uniform(290, 740), rg.uniform(7, 17)) for _ in range(34)]   # 蟲屍堆
for a, b, r in mounds: q = np.hypot((x - a), (z - b) * 1.25) + noise(97, x, z, 6.) * 1.6; floor += r * .34 * np.exp(-(q / r * 1.35) ** 2)
H = floor * (1 - rise * .7) + top * rise + fbm(50, x, z, 14., 3) * 2.2 * sm(.05, .5, rise)
# 深裂縫：折線，兩側陡、底部透出火光
crack = np.zeros_like(H)
def cut(P, w, dep):
    global H, crack
    best = np.full(H.shape, 1e9); P = np.array(P, float)
    for a, b in zip(P[:-1], P[1:]):
        v = b - a; t = np.clip(((x - a[0]) * v[0] + (z - a[1]) * v[1]) / (v @ v), 0, 1); best = np.minimum(best, np.hypot(x - a[0] - v[0] * t, z - a[1] - v[1] * t))
    k = 1 - sm(w * .45, w, best + noise(60, x, z, 7.) * 1.7 + noise(61, x, z, 19.) * 2.0); H -= k * dep * (1 - rise); crack = np.maximum(crack, k * (1 - sm(.02, .16, rise)))
def zig(a, b, n, amp): t = np.linspace(0, 1, n); a, b = np.array(a, float), np.array(b, float); o = np.array([-(b - a)[1], (b - a)[0]]) / np.linalg.norm(b - a); return [a + (b - a) * q + o * (rg.uniform(-amp, amp) if 0 < q < 1 else 0) for q in t]
cut(zig((-95, 118), (-8, 86), 6, 9), 5.5, 17); cut(zig((36, 62), (112, 26), 6, 9), 6.5, 19); cut(zig((-92, -40), (18, -74), 7, 11), 7.5, 22); cut(zig((10, -150), (118, -128), 6, 10), 6.5, 19); cut(zig((-70, -196), (62, -236), 8, 12), 8.5, 24); cut(zig((-34, -300), (92, -268), 6, 12), 7, 20); cut(zig((-110, -330), (20, -372), 7, 12), 9, 26); cut(zig((14, 146), (74, 116), 5, 7), 3.6, 10)
for a, b, w, dp in (((-210, 660), (-60, 700), 6, 13), ((60, 610), (250, 560), 7, 15), ((-260, 480), (-90, 430), 7.5, 16), ((-30, 400), (170, 440), 6, 13), ((110, 330), (290, 300), 7, 15), ((-240, 330), (-120, 290), 6, 13)): cut(zig(a, b, 8, 13), w, dp)
# 玩家降落點砸出的坑
q = np.hypot(x - 2, z - 790); H += -3.2 * (1 - sm(0, 11, q)) + 1.3 * np.exp(-((q - 12.5) / 2.6) ** 2)
# 炸坑
for _ in range(70):
    a, b, r = rg.uniform(-85, 85), rg.uniform(-390, 170), rg.uniform(2, 7); q = np.hypot(x - a - 34 * np.sin(b / 150), z - b); H += (-r * .32 * (1 - sm(0, r, q)) + r * .11 * np.exp(-((q - r * 1.12) / (r * .3)) ** 2)) * (1 - rise)
for _ in range(250):   # 平原彈坑：大小不一，密密麻麻
    a, b, r = rg.uniform(-300, 300), rg.uniform(215, 800), rg.uniform(2, 4) + rg.exponential(3.2); q = np.hypot(x - a, z - b); H += (-r * .30 * (1 - sm(0, r, q)) + r * .12 * np.exp(-((q - r * 1.12) / (r * .3)) ** 2)) * (1 - rise)
def blur(a, r):
    for ax in (0, 1): c = np.cumsum(np.pad(a, [(r + 1, r) if k == ax else (0, 0) for k in (0, 1)], mode='edge'), ax); a = (np.take(c, range(2 * r + 1, c.shape[ax]), ax) - np.take(c, range(0, c.shape[ax] - 2 * r - 1), ax)) / (2 * r + 1)
    return a
ao = np.clip(1 - np.maximum(blur(H, 3) - H, 0) * .16 - np.maximum(blur(H, 12) - H, 0) * .030, .12, 1); burn = np.clip(.5 + .7 * fbm(70, x, z, 38., 4), 0, 1); rub = np.clip(fbm(80, x, z, 24., 3) * .9 + .25, 0, 1) * (1 - rise)
def png(p, a):
    h, w, c = a.shape; raw = b''.join(b'\0' + a[i].tobytes() for i in range(h)); k = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d)); open(p, 'wb').write(b'\x89PNG\r\n\x1a\n' + k(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, {3: 2, 4: 6}[c], 0, 0, 0)) + k(b'IDAT', zlib.compress(raw, 9)) + k(b'IEND', b''))
u = np.clip((H - HMIN) / HR * 65535, 0, 65535).astype(np.uint16); O = sys.argv[1]; png(O + '/height.dat', np.stack([u >> 8, u & 255, np.zeros_like(u)], -1).astype(np.uint8)); png(O + '/mask.dat', (np.stack([burn, crack, ao, rub], -1) * 255).astype(np.uint8))
# ── 擺放：[模型, x, z, 下沉, 轉向, 傾斜x, 傾斜z, 大小]
gy, gx = np.gradient(H); slope = np.hypot(gx, gy); at = lambda A, a, b: A[int(np.clip(b - Z0, 0, L - 1)), int(np.clip(a - X0, 0, W - 1))]; cen = lambda b: (34 * np.sin(b / 150) + 14 * np.sin(b / 57 + 1)) * float(1 - sm(150, 330, b)); wid = lambda b: 1 + 3.4 * float(sm(170, 262, b)); PL = []; block = []
def put(m, a, b, sink=0., s=1., t=.12, ry=None, col=0.): PL.append([m, round(a, 2), round(b, 2), round(sink, 2), round(rg.uniform(0, 6.283) if ry is None else ry, 3), round(rg.uniform(-t, t), 3), round(rg.uniform(-t, t), 3), round(s, 3)]); col and block.append([round(a, 2), round(b, 2), round(col, 2)])
free = lambda a, b, r: np.hypot(a - 2, b - 790) > 14 + r and at(crack, a, b) < .05
n = 0
while n < 900:   # 大小石塊：靠近岩壁較大
    b = rg.uniform(-400, 815); k = rg.beta(2.2, 1.3) * rg.choice((-1, 1)); a = cen(b) + k * 74 * wid(b); s = rg.uniform(.35, 1.5) * (1 + 2.6 * max(abs(k) - .6, 0) * 2)
    if free(a, b, s) and at(slope, a, b) < 1.4: put(f'rock{rg.integers(4)}', a, b, s * .28, s, .5, col=s * .82 if s > .9 else 0); n += 1
n = 0
while n < 96:
    b = rg.uniform(-400, 780); a = cen(b) + rg.uniform(.45, 1.05) * rg.choice((-1, 1)) * 66 * wid(b); s = rg.uniform(.7, 2.1)
    if free(a, b, 4): put('spire', a, b, s * .8, s, .22, col=s * 1.25); n += 1
for zb, cnt in ((700, 17), (585, 19), (470, 20), (350, 18), (225, 9), (70, 6), (-20, 6), (-120, 5)):   # 八道防線：矮牆、路障、哨塔殘骸
    for i in range(cnt):
        a = cen(zb) + (i - (cnt - 1) / 2) * 17 + rg.uniform(-3, 3); b = zb + rg.uniform(-4, 4)
        if free(a, b, 3): m = ('wall', 'barrier', 'wall', 'barrier', 'pylon')[int(rg.integers(5))]; put(m, a, b, .25, rg.uniform(.9, 1.15), .07, ry=rg.uniform(-.25, .25), col=0); [block.append([round(a + o, 2), round(b, 2), .95]) for o in ((-2.2, -.8, .8, 2.2) if m == 'wall' else (-1, 0, 1) if m == 'barrier' else (0,))]
n = 0
while n < 110:
    b = rg.uniform(-380, 800); a = cen(b) + rg.uniform(-60, 60) * wid(b)
    if free(a, b, 2): put(('girder', 'ruin', 'girder')[int(rg.integers(3))], a, b, .3, rg.uniform(.8, 1.5), .35, col=0); n += 1
dead = []   # 屍骸：蟲殼與鐵騎殘骸
for a0, b0, r in mounds:
    for _ in range(int(r * 1.5)): a, b = a0 + rg.normal() * r * .42, b0 + rg.normal() * r * .36; free(a, b, 1) and dead.append(['bug', int(rg.choice((0, 0, 2, 2, 3))), round(a, 2), round(b, 2), round(rg.uniform(0, 6.28), 3), round(rg.uniform(.95, 1.4), 2)])
for _ in range(430): b = rg.uniform(-390, 800); a = cen(b) + rg.normal() * 28 * wid(b); free(a, b, 1) and dead.append(['bug', int(rg.integers(4)), round(a, 2), round(b, 2), round(rg.uniform(0, 6.28), 3), round(rg.uniform(.9, 1.25), 2)])
for _ in range(130): b = rg.uniform(-390, 790); a = cen(b) + rg.normal() * 26 * wid(b); free(a, b, 1) and dead.append(['sam', int(rg.integers(1000)), round(a, 2), round(b, 2), round(rg.uniform(0, 6.28), 3), 1])
json.dump(dict(place=PL, block=block, dead=dead), open(O + '/place.json', 'w'), separators=(',', ':')); print('高度', H.min().round(1), H.max().round(1), '物件', len(PL), '障礙', len(block), '屍骸', len(dead))
