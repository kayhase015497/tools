"""座艙用貼圖（Godot build 52）：detail.png＝R 細顆粒、G 刮痕、B 污漬、A 中頻（可重複）；crack.png＝裂紋（越亮越早出現）。
用法：python cabin_tex.py <輸出資料夾>"""
import sys, math, numpy as np
from PIL import Image, ImageDraw
out = sys.argv[1]; N = 1024; rng = np.random.default_rng(5)
def lat(n):   # 可重複的平滑雜訊
    a = rng.random((n, n)); t = np.arange(N) * n / N; i = t.astype(int); f = t - i; f = f * f * (3 - 2 * f); j = (i + 1) % n
    A = a[i][:, i] * (1 - f) + a[i][:, j] * f; B = a[j][:, i] * (1 - f) + a[j][:, j] * f; return A * (1 - f)[:, None] + B * f[:, None]
scr = Image.new('L', (N * 3, N * 3)); d = ImageDraw.Draw(scr)
for _ in range(900):
    x, y = rng.random(2) * N; a = (rng.random() - .5) * .5 if rng.random() < .7 else rng.random() * 6.28; L = 20 + rng.random() ** 2 * 330; v = 70 + rng.random() * 185
    for ox in (0, N, 2 * N):
        for oy in (0, N, 2 * N): d.line([x + ox, y + oy, x + ox + math.cos(a) * L, y + oy + math.sin(a) * L], fill=int(v), width=1 if rng.random() < .8 else 2)
s = np.asarray(scr.crop((N, N, 2 * N, 2 * N))) / 255.0
R = lat(512) * .5 + lat(256) * .5; B = lat(4) * .45 + lat(8) * .3 + lat(16) * .15 + lat(64) * .1; A = lat(16) * .35 + lat(32) * .3 + lat(64) * .2 + lat(128) * .15
Image.fromarray((np.clip(np.stack([R, s, B, A], -1), 0, 1) * 255).astype('uint8'), 'RGBA').save(out + '/detail.png')
c = Image.new('L', (2048, 1024)); g = ImageDraw.Draw(c); r = rng.random
for cx, cy, Rr, b0 in ((500, 340, 660, 255), (1600, 600, 520, 190), (1120, 160, 400, 130)):
    n = 19; pts = []
    for i in range(n):
        q = i / n * 6.283 + (r() - .5) * .3; x, y = cx, cy; L = Rr * (.4 + r() * .6); o = [(x, y)]
        for k in range(12): q += (r() - .5) * .5; x += math.cos(q) * L / 12; y += math.sin(q) * L / 12; o.append((x, y))
        pts.append(o)
    for k in range(6, 0, -1):
        for i in range(n):
            if r() < .78 - k * .09: g.line([pts[i][k], pts[(i + 1) % n][k]], fill=int(b0 * (.9 - k * .1)), width=2)
    for o in pts:
        for k in range(1, len(o)): g.line([o[k - 1], o[k]], fill=max(40, int(b0 * (1 - k / 16))), width=max(1, round(5 - k * .35)))
c.save(out + '/crack.png')
# frost.png：面罩結霜（樹枝狀冰晶，由四邊往中間長）
F = Image.new('L', (1920, 1080)); f = ImageDraw.Draw(F)
def branch(x, y, a, l, w, dp):
    if dp > 6 or l < 4: return
    X, Y = x + math.cos(a) * l, y + math.sin(a) * l; f.line([x, y, X, Y], fill=int(215 - dp * 22), width=max(1, round(w)))
    for _ in range(2 + int(r() * 2)): k = .35 + r() * .6; branch(x + (X - x) * k, y + (Y - y) * k, a + (1 if r() < .5 else -1) * (.7 + r() * .5), l * (.42 + r() * .22), w * .7, dp + 1)
    branch(X, Y, a + (r() - .5) * .5, l * .72, w * .8, dp + 1)
for _ in range(110):
    e = int(r() * 4); u = r(); x = u * 1920 if e < 2 else (0 if e == 2 else 1920); y = 0 if e == 0 else (1080 if e == 1 else u * 1080); branch(x, y, math.atan2(540 - y, 960 - x) + (r() - .5) * .9, 40 + r() * 80, 4, 0)
F.save(out + '/frost.png')
