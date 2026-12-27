"""聯軍艦艇共用貼圖（網頁 build 82／Godot build 81 起）。python textures.py <輸出資料夾>
 ax_hull_*  塗裝鋼板：2048²＝16 m 見方，四邊無縫（底色灰階、法線、ORM）。顏色由頂點色決定
 ax_trim_*  細節圖集：2048²＝32 m 寬的橫條（舷窗、百葉、管線、機件、散熱鰭…）＋右下方的獨立小件；含發光
 ax_trim.json  圖集每一格的位置與實際尺寸，kit.py 依它貼 UV
設計規則：乾淨。只有拼接縫、焊道、螺栓、檢修蓋；不加髒污與刮痕"""
import sys, json, numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd
OUT = sys.argv[1]; SS = 2
def save(a, name, q=93): Image.fromarray(np.clip(a * 255 + .5, 0, 255).astype(np.uint8)).save(f'{OUT}/{name}', quality=q, subsampling=0)
def down(a): n = a.shape[0] // SS; return a.reshape(n, SS, a.shape[1] // SS, SS, *a.shape[2:]).mean((1, 3))
def normal(h, mpp, k=1.0, wrap=('wrap', 'wrap')):   # h：公尺；mpp：每像素公尺
    gx = nd.convolve1d(h, [.5, 0, -.5], 1, mode=wrap[1]) / mpp * k; gy = nd.convolve1d(h, [.5, 0, -.5], 0, mode=wrap[0]) / mpp * k
    n = np.stack([-gx, gy, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); return n * .5 + .5   # +Y 朝上（OpenGL）
def noise(n, cells, rng, aniso=(1, 1)):
    g = rng.random((max(1, int(cells * aniso[1])), max(1, int(cells * aniso[0])))).astype(np.float32); y = np.arange(n) * g.shape[0] / n; x = np.arange(n) * g.shape[1] / n
    return nd.map_coordinates(g, np.meshgrid(y, x, indexing='ij'), order=1, mode='grid-wrap')

class Sheet:
    """以公尺為單位在高度圖上畫形狀；全部環狀接續"""
    def __init__(s, w, h, mpp, wrapy=True):
        s.w, s.hh, s.m, s.wy = w, h, mpp, wrapy; z = lambda v=0.: np.full((h, w), v, np.float32); s.h, s.a, s.r, s.mt, s.e, s.ao = z(), z(.93), z(.46), z(0), np.zeros((h, w, 3), np.float32), z(1)
    def reg(s, x, y, w, h, pad):
        m = s.m; x0, x1, y0, y1 = int((x - pad) / m) - 1, int((x + w + pad) / m) + 2, int((y - pad) / m) - 1, int((y + h + pad) / m) + 2
        if not s.wy: y0, y1 = max(0, y0), min(s.hh, y1)
        X, Y = np.meshgrid((np.arange(x0, x1) + .5) * m, (np.arange(y0, y1) + .5) * m); return np.ix_(np.arange(y0, y1) % s.hh, np.arange(x0, x1) % s.w), X, Y
    def box(s, x, y, w, h, rad=0., pad=.2, cham=0.):   # 回傳（索引, 有號距離：內負外正）
        ix, X, Y = s.reg(x, y, w, h, pad); qx, qy = np.abs(X - x - w / 2) - w / 2 + rad, np.abs(Y - y - h / 2) - h / 2 + rad
        d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - rad
        if cham: d = np.maximum(d, (np.abs(X - x - w / 2) + np.abs(Y - y - h / 2) - (w / 2 + h / 2 - cham)) * .7071)
        return ix, d
    def disc(s, x, y, r, pad=.1): ix, X, Y = s.reg(x - r, y - r, 2 * r, 2 * r, pad); return ix, np.hypot(X - x, Y - y) - r
def st(a, b, d): t = np.clip((d - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def seam(S, ix, d, w=.012, dep=.012, dark=.45):   # 拼接縫：V 形細溝＋兩側極窄倒角
    k = 1 - st(w, w * 2.6, np.abs(d)); S.h[ix] -= k * dep; S.a[ix] *= 1 - k * dark; S.ao[ix] *= 1 - k * .55; S.r[ix] += k * .12
def raise_(S, ix, d, hgt, bev=.03): S.h[ix] += hgt * (1 - st(-bev, 0, d))
def bolt(S, x, y, r=.022): ix, d = S.disc(x, y, r, .05); S.h[ix] += .008 * (1 - st(-.008, 0, d)); k = 1 - st(.002, .016, np.abs(d - .006)); S.a[ix] *= 1 - .25 * k; S.ao[ix] *= 1 - .3 * k

def hull():
    N = 2048 * SS; m = 16 / N; S = Sheet(N, N, m); R = np.random.default_rng(7)
    rows = [2.0, 3.2, 1.6, 2.8, 2.0, 2.4, 2.0]; y = 0.
    for ri, rh in enumerate(rows):
        x = R.random() * 3; left = 16.; L = []
        while left > 0:
            w = float(R.choice([3.2, 4.0, 4.8, 5.6, 6.4])); w = left if left - w < 2.6 else w; L.append((x, w)); x += w; left -= w
        for x, w in L:
            ix, d = S.box(x, y, w, rh, .0); ins = d < 0; tone = R.normal(0, .016); S.a[ix] += ins * tone; S.r[ix] += ins * R.normal(0, .035); S.h[ix] += R.choice([0, 0, .004, -.004]) * (1 - st(-.02, 0, d)); seam(S, ix, d)
            t = R.random()
            if t < .22:   # 螺栓沿長邊
                for bx in np.arange(x + .2, x + w - .15, .4):
                    for by in (y + .10, y + rh - .10): bolt(S, bx, by)
            elif t < .40:   # 檢修蓋：圓角方蓋＋四角扣件
                hw, hh = float(R.choice([.9, 1.2])), float(R.choice([.7, .9])); hx, hy = x + R.uniform(.4, w - hw - .4), y + (rh - hh) / 2; ix, d = S.box(hx, hy, hw, hh, .12); raise_(S, ix, d + .03, .012, .02); seam(S, ix, d, .010, .012); S.a[ix] += (d < 0) * -.03
                for cx in (hx + .14, hx + hw - .14):
                    for cy in (hy + .14, hy + hh - .14): bolt(S, cx, cy, .028)
            elif t < .52:   # 淺壓型：兩道長凹槽
                for k in (.3, .7): ix, d = S.box(x + .5, y + rh * k - .07, w - 1., .14, .07); S.h[ix] -= .012 * (1 - st(-.04, .02, d)); S.ao[ix] *= 1 - .18 * (d < 0)
            elif t < .62:   # 小散熱口
                gx, gy = x + R.uniform(.4, w - 1.4), y + rh / 2 - .3; ix, d = S.box(gx - .08, gy - .08, 1.16, .76, .06); seam(S, ix, d, .008, .008)
                for k in range(5): ix, d = S.box(gx, gy + k * .13, 1., .06, .03); S.h[ix] -= .03 * (1 - st(-.02, .01, d)); S.a[ix] *= 1 - .7 * (1 - st(-.01, .01, d)); S.ao[ix] *= 1 - .6 * (1 - st(-.01, .01, d))
            elif t < .74:   # 板中焊道
                ix, d = S.box(x + w * R.uniform(.35, .65), y + .02, .0, rh - .04, 0); k = 1 - st(.006, .022, np.abs(d)); S.h[ix] += .004 * k; S.a[ix] *= 1 - .07 * k
        y += rh
    fine = noise(N, 1024, R, (.06, 1)) - .5; mid = noise(N, 24, R) - .5; S.a += fine * .016 + mid * .012; S.r += fine * .07 + mid * .05
    a, r, ao = down(S.a), down(S.r), down(S.ao); save(np.repeat(np.clip(a, 0, 1)[..., None], 3, -1), 'ax_hull_base.jpg', 92); save(down(normal(S.h, m)), 'ax_hull_nrm.jpg', 94)
    save(np.stack([ao, np.clip(r, .05, 1), np.zeros_like(a)], -1), 'ax_hull_orm.jpg', 90)

def ceram():   # 黑塔空間站的白陶瓷：大片釉面、極細接縫、沒有鉚釘
    N = 1024 * SS; m = 16 / N; S = Sheet(N, N, m); R = np.random.default_rng(5); S.a[:] = .965; S.r[:] = .46; y = 0.
    for rh in (5.2, 6.4, 4.4):
        x = R.random() * 6
        for w in (9.0, 7.0):
            ix, d = S.box(x, y, w, rh); S.a[ix] += (d < 0) * R.normal(0, .008); S.r[ix] += (d < 0) * R.normal(0, .02); seam(S, ix, d, .010, .010, .22)
            if R.random() < .6: hw = R.uniform(1.2, 2.4); ix, d = S.box(x + R.uniform(.8, w - hw - .8), y + rh * .3, hw, rh * .28, .18); seam(S, ix, d, .008, .008, .16)
            x += w
        y += rh
    mid = noise(N, 12, R) - .5; S.a += mid * .008; S.r += mid * .05; a, r, ao = down(S.a), down(S.r), down(S.ao); save(np.repeat(np.clip(a, 0, 1)[..., None], 3, -1), 'ax_ceram_base.jpg', 93); save(down(normal(S.h, m)), 'ax_ceram_nrm.jpg', 94); save(np.stack([ao, np.clip(r, .05, 1), np.zeros_like(a)], -1), 'ax_ceram_orm.jpg', 90)

def trim():
    W = 2048 * SS; m = 32 / W; S = Sheet(W, W, m, False); R = np.random.default_rng(21); J = {}; y = 0.; S.a[:] = .55
    def strip(name, h):
        nonlocal y; J[name] = dict(v0=1 - (y + h) / 32, v1=1 - y / 32, h=h); r = y; y += h; return r
    def fill(y0, h, a, r, mt=0.): ix, d = S.box(0, y0, 32, h, 0, 0); k = d <= 0; S.a[ix] = np.where(k, a, S.a[ix]); S.r[ix] = np.where(k, r, S.r[ix]); S.mt[ix] = np.where(k, mt, S.mt[ix])
    def edge(y0, h, w=.05, dep=.02):   # 條帶上下緣的框
        for yy in (y0, y0 + h - w): ix, d = S.box(0, yy, 32, w, 0, .05); S.h[ix] += dep * (1 - st(-.015, .01, d))
    WARM = np.array([1., .74, .42]); COOL = np.array([.62, .86, 1.])
    def windows(name, h, ww, wh, pitch, lit, grp, frame=.05, col=WARM):
        y0 = strip(name, h); fill(y0, h, .50, .5); cy = y0 + (h - wh) / 2; x = 0.; k = 0
        while x < 32 - 1e-6:
            if (k % grp[0]) < grp[1]:
                wx = x + (pitch - ww) / 2; ix, d = S.box(wx - frame, cy - frame, ww + 2 * frame, wh + 2 * frame, .06); S.h[ix] += .02 * (1 - st(-.02, 0, d)); S.a[ix] *= 1 - .15 * (d < 0)
                ix, d = S.box(wx, cy, ww, wh, .05); g = 1 - st(-.008, .008, d); S.h[ix] -= .05 * g; S.a[ix] = S.a[ix] * (1 - g) + .025 * g; S.r[ix] = S.r[ix] * (1 - g) + .12 * g
                if R.random() < lit:
                    b = R.uniform(.55, 1.); yy = np.linspace(0, 1, g.shape[0])[:, None]; S.e[ix] += (g * b * (.62 + .38 * (1 - yy)))[..., None] * (col * R.uniform(.9, 1.05, 3))
            x += pitch; k += 1
    windows('win', 1.0, .55, .34, 1.0, .72, (8, 6)); windows('win2', 1.0, .42, .42, .8, .45, (10, 7)); windows('port', 1.5, .5, .85, 1.0, .8, (16, 13)); windows('bridge', 2.0, 1.75, .95, 2.0, 1., (16, 16), .07, COOL)
    y0 = strip('vent', 1.5); fill(y0, 1.5, .30, .5, .5)
    for x in np.arange(0, 32, 4.):
        ix, d = S.box(x + .12, y0 + .12, 3.76, 1.26, .08); S.h[ix] -= .10 * (1 - st(-.03, 0, d)); S.ao[ix] *= 1 - .35 * (d < 0)
        for k in range(9): ix, d = S.box(x + .2, y0 + .19 + k * .128, 3.6, .075, .0, .03); t = 1 - st(-.02, 0, d); S.h[ix] += .07 * t; S.a[ix] = S.a[ix] * (1 - .5 * (1 - t)); S.ao[ix] *= .6 + .4 * t
    y0 = strip('fin', 1.0); fill(y0, 1., .34, .42, .8)
    for x in np.arange(0, 32, .25): ix, d = S.box(x + .07, y0 + .06, .11, .88, .02, .05); t = 1 - st(-.02, .005, d); S.h[ix] += .10 * t; S.ao[ix] *= .5 + .5 * t; S.a[ix] *= .75 + .35 * t
    y0 = strip('pipe', 2.0); fill(y0, 2., .20, .6, .3); yy = y0 + .1
    for r in (.16, .10, .22, .10, .14, .07): 
        ix, X, Y = S.reg(0, yy, 32 - 1e-6, 2 * r, .06); q = (Y - yy - r) / r; prof = np.sqrt(np.clip(1 - q * q, 0, 1)); k = np.abs(q) < 1; c = R.uniform(.38, .62); S.h[ix] = np.maximum(S.h[ix], prof * r * .8); S.a[ix] = np.where(k, c, S.a[ix]); S.mt[ix] = np.where(k, .85, S.mt[ix]); S.r[ix] = np.where(k, .36, S.r[ix]); S.ao[ix] = np.where(k, .55 + .45 * prof, S.ao[ix] * .6)
        for x in np.arange(R.random() * 2, 32, 32 / 12): ix, d = S.box(x, yy - .03, .16, 2 * r + .06, .02, .03); t = d < 0; S.h[ix] += .03 * t; S.a[ix] = np.where(t, .32, S.a[ix])
        yy += 2 * r + .09
    y0 = strip('greeb', 4.0); fill(y0, 4., .26, .5, .55)   # 機件面：多層方塊、導軌、管束
    for lay, (n, sx, sy, hg) in enumerate([(90, (1.2, 3.6), (.5, 1.4), .06), (150, (.5, 1.6), (.3, .8), .06), (260, (.2, .7), (.12, .4), .05)]):
        for _ in range(n):
            w, h = np.round(R.uniform(*sx) / .1) * .1, np.round(R.uniform(*sy) / .1) * .1; x, yy = np.round(R.uniform(0, 32) / .2) * .2, y0 + .1 + np.round(R.uniform(0, 3.8 - h) / .1) * .1; ix, d = S.box(x, yy, w, h, .02, .08); t = 1 - st(-.02, 0, d); hh = R.choice([hg, hg * 1.6, -hg * .8]); S.h[ix] += hh * t; c = R.uniform(.20, .46); S.a[ix] = S.a[ix] * (1 - t) + c * t; o = 1 - st(0, .08, np.maximum(d, 0)); S.ao[ix] *= 1 - .4 * o * (d > 0); S.r[ix] = np.where(d < 0, R.uniform(.32, .6), S.r[ix])
            if lay == 1 and R.random() < .3:
                for k in np.arange(.1, w - .05, .12): ix, d = S.box(x + k, yy + .06, .05, h - .12, .01, .02); S.h[ix] -= .04 * (d < 0); S.a[ix] *= np.where(d < 0, .4, 1)
    for _ in range(26): x, yy = R.uniform(0, 32), y0 + R.uniform(.3, 3.7); ix, d = S.disc(x, yy, .05, .04); g = 1 - st(-.01, .01, d); S.e[ix] += g[..., None] * (WARM if R.random() < .7 else COOL)
    y0 = strip('rail', 1.0); fill(y0, 1., .42, .45, .3); edge(y0, 1., .12, .05)   # 結構軌：上下凸緣＋等距減重孔
    for x in np.arange(0, 32, .8): ix, d = S.box(x + .17, y0 + .28, .46, .44, .2); g = 1 - st(-.03, .0, d); S.h[ix] -= .08 * g; S.a[ix] *= 1 - .72 * g; S.ao[ix] *= 1 - .5 * g
    for nm, c in dict(white=(1, .95, .85), cyan=(.10, .72, .80), amber=(1., .55, .12), red=(1., .08, .05), pink=(1., .12, .38), green=(.25, 1., .45)).items():   # 發光條
        y0 = strip('lamp_' + nm, .5); fill(y0, .5, .16, .5, .2); ix, d = S.box(0, y0 + .15, 32, .2, .0, .05); g = 1 - st(-.02, .01, d); S.e[ix] += g[..., None] * np.array(c); S.a[ix] = S.a[ix] * (1 - g) + .5 * g
    y0 = strip('haz', .75); fill(y0, .75, .10, .5); ix, X, Y = S.reg(0, y0, 32 - 1e-6, .75, 0); tri = ((X + Y) % 1.0) < .5; S.a[ix] = np.where(tri, .85, S.a[ix])   # 斜紋警示帶
    y0 = strip('tri', 1.0); fill(y0, 1., .30, .5, .2)   # 三角燈列（黑塔空間站的標誌性飾帶）
    for i in range(32):
        ix, X, Y = S.reg(i, y0, 1, 1, 0); u, v = X - i, (Y - y0) if i % 4 != 3 else 1 - (Y - y0); d = np.maximum(np.abs(u - .5) * 1.15 - (v - .18) * .62, np.maximum(v - .80, .18 - v)); g = 1 - st(-.02, .015, d); fr = 1 - st(.03, .06, np.abs(d)); S.h[ix] -= .05 * g; S.a[ix] = S.a[ix] * (1 - g) + .5 * g; S.a[ix] *= 1 - .4 * fr * (1 - g); S.e[ix] += g[..., None] * np.array([1., .56, .12]) * (1 if R.random() < .85 else .25)
    y0 = strip('solar', 2.0); fill(y0, 2., .55, .30, .7)   # 金色太陽能板
    for i in range(32):
        for j in range(2): ix, d = S.box(i + .04, y0 + .04 + j, .92, .92, .02); g = d < 0; S.h[ix] += .02 * (1 - st(-.02, 0, d)); S.a[ix] = np.where(g, .62 + .1 * R.random(), .22); [S.a.__setitem__(ix2, np.where(np.abs(d2) < .012, S.a[ix2] * .55, S.a[ix2])) for ix2, d2 in [S.box(i + .04, y0 + .04 + j + q, .92, .001, 0) for q in (.23, .46, .69)]]
    y0 = strip('plain', .75); fill(y0, .75, .93, .46)   # 素面（標誌、色帶用）
    # ── 獨立小件 ──
    X0 = [0.]; yb = y + .1
    def cell(name, w, h):
        if X0[0] + w > 32: X0[0] = 0.; nonlocal_y[0] += rowh[0] + .15; rowh[0] = 0
        x = X0[0]; yy = nonlocal_y[0]; X0[0] += w + .15; rowh[0] = max(rowh[0], h); J[name] = dict(u0=x / 32, u1=(x + w) / 32, v0=1 - (yy + h) / 32, v1=1 - yy / 32, w=w, h=h); return x, yy
    nonlocal_y = [yb]; rowh = [0.]
    def base(x, y, w, h, a, r, mt=0.): ix, d = S.box(x, y, w, h, 0, .06); k = d < .06; S.a[ix] = np.where(k, a, S.a[ix]); S.r[ix] = np.where(k, r, S.r[ix]); S.mt[ix] = np.where(k, mt, S.mt[ix]); S.h[ix] = np.where(k, 0, S.h[ix]); S.ao[ix] = np.where(k, 1, S.ao[ix])
    x, yy = cell('hatch', 3., 3.); base(x, yy, 3, 3, .55, .45)
    ix, d = S.box(x + .1, yy + .1, 2.8, 2.8, 0, .1, .5); raise_(S, ix, d, .05); seam(S, ix, d, .02, .03); ix, d = S.box(x + .45, yy + .45, 2.1, 2.1, .2); S.h[ix] -= .05 * (1 - st(-.04, 0, d)); S.a[ix] *= np.where(d < 0, .78, 1); ix, d = S.box(x + 1.47, yy + .5, .06, 2., 0); seam(S, ix, d, .015, .03, .6)
    for cx in (.3, 2.7):
        for cy in (.75, 1.5, 2.25): bolt(S, x + cx, yy + cy, .07)
    x, yy = cell('dock', 4., 4.); base(x, yy, 4, 4, .30, .5, .3); ix, d = S.disc(x + 2, yy + 2, 1.9, .05); raise_(S, ix, d, .08, .08)
    for rr, dp, c in ((1.55, .10, .5), (1.2, .12, .35), (.8, .10, .5)): ix, d = S.disc(x + 2, yy + 2, rr, .05); S.h[ix] -= dp * (1 - st(-.05, 0, d)); S.a[ix] = np.where(d < 0, c, S.a[ix]); S.ao[ix] *= np.where(np.abs(d) < .05, .5, 1)
    for k in range(12): t = k * np.pi / 6; bolt(S, x + 2 + 1.72 * np.cos(t), yy + 2 + 1.72 * np.sin(t), .07)
    ix, d = S.disc(x + 2, yy + 2, 1.36, .05); g = 1 - st(.02, .05, np.abs(d)); S.e[ix] += g[..., None] * COOL * .8
    x, yy = cell('fan', 4., 4.); base(x, yy, 4, 4, .28, .5, .5); ix, d = S.disc(x + 2, yy + 2, 1.85, .05); S.h[ix] -= .25 * (1 - st(-.06, 0, d)); S.a[ix] = np.where(d < 0, .09, S.a[ix]); S.ao[ix] *= np.where(d < 0, .5, 1); ix, X, Y = S.reg(x, yy, 4, 4, 0); rr, th = np.hypot(X - x - 2, Y - yy - 2), np.arctan2(Y - yy - 2, X - x - 2); bl = ((th + rr * .35) % (np.pi / 6)) / (np.pi / 6); k = (rr < 1.8) & (rr > .5); S.h[ix] += np.where(k, .12 * bl, 0); S.a[ix] = np.where(k, .14 + .16 * bl, S.a[ix]); ix, d = S.disc(x + 2, yy + 2, .5, .05); S.h[ix] += .2 * (1 - st(-.2, 0, d)); S.a[ix] = np.where(d < 0, .4, S.a[ix])
    for nm, c in dict(blue=(.45, .75, 1.), cyan=(.3, 1., .95), amber=(1., .62, .25)).items():   # 噴口內部
        x, yy = cell('noz_' + nm, 4., 4.); base(x, yy, 4, 4, .05, .5, .4); ix, X, Y = S.reg(x, yy, 4, 4, 0); rr, th = np.hypot(X - x - 2, Y - yy - 2), np.arctan2(Y - yy - 2, X - x - 2); g = np.exp(-(rr / 1.15) ** 2.4); S.e[ix] += np.minimum(g[..., None] * (np.array(c) * 1.1 + .5 * g[..., None] ** 3), 1); S.a[ix] = np.where(rr < 2, .08 + .2 * g, .05); vane = (np.abs(((th / (2 * np.pi) * 24) % 1) - .5) < .1) & (rr > .75) & (rr < 1.95); S.e[ix] *= np.where(vane, .10, 1)[..., None]
    x, yy = cell('shut', 8., 4.); base(x, yy, 8, 4, .40, .46, .1)   # 機庫捲門
    for k in range(8): ix, d = S.box(x + .1, yy + .1 + k * .475, 7.8, .45, .03, .05); raise_(S, ix, d, .05, .06); seam(S, ix, d, .015, .03, .5)
    x, yy = cell('grid', 4., 4.); base(x, yy, 4, 4, .10, .6, .4)
    for i in range(8):
        for j in range(8): ix, d = S.box(x + .06 + i * .5, yy + .06 + j * .5, .4, .4, .05, .04); S.h[ix] -= .12 * (1 - st(-.03, 0, d)); S.a[ix] *= np.where(d < 0, .35, 1); S.ao[ix] *= np.where(d < 0, .5, 1)
    f = lambda px: ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', px)
    def text(name, t, h, col=.95):   # 標誌字（白字透明無法做，改成底色近黑＋白字；頂點色決定顏色）
        px = int(h / m); fo = f(int(px * 1.0)); b = fo.getbbox(t); w = (b[2] - b[0] + px * .2) * m; x, yy = cell(name, w, h * 1.2); im = Image.new('L', (int(w / m), int(h * 1.2 / m)), 0); ImageDraw.Draw(im).text((-b[0] + px * .1, -b[1] + px * .1), t, 255, font=fo); g = np.asarray(im, np.float32) / 255; j, i = int(yy / m), int(x / m); sl = np.s_[j:j + g.shape[0], i:i + g.shape[1]]; S.a[sl] = .16 + .8 * g; S.r[sl] = .45; S.mt[sl] = 0; S.h[sl] = 0; S.ao[sl] = 1
    for n_, t in (('t_ipc', 'IPC'), ('t_07', '07'), ('t_12', '12'), ('t_sid', 'SID'), ('t_hss', 'HSS'), ('t_xz', 'XZ-3')): text(n_, t, 2.)
    fine = noise(W, 1400, R, (.08, 1)) - .5; S.a *= 1 + fine * .05; S.r += fine * .08; ds = down
    print('trim 用到', nonlocal_y[0] + rowh[0], '/ 32 m'); a = ds(S.a); save(np.repeat(np.clip(a, 0, 1)[..., None], 3, -1), 'ax_trim_base.jpg', 93); save(ds(normal(S.h, m, .8, ('nearest', 'wrap'))), 'ax_trim_nrm.jpg', 94); save(np.stack([ds(S.ao), np.clip(ds(S.r), .05, 1), np.clip(ds(S.mt), 0, 1)], -1), 'ax_trim_orm.jpg', 90); save(np.clip(ds(S.e), 0, 1), 'ax_trim_emi.jpg', 93)
    json.dump(J, open(f'{OUT}/ax_trim.json', 'w'), indent=0)
{'hull': hull, 'trim': trim, 'ceram': ceram}[sys.argv[2]]() if len(sys.argv) > 2 else (hull(), ceram(), trim())
