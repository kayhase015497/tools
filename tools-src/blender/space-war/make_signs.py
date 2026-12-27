"""黑塔空間站內裝的招牌／螢幕／地面塗裝圖集 1024×1024（白字透明底）。python make_signs.py 輸出.png
圖形是自己設計的幾何字與介面，不是遊戲素材。R＝各圖案在圖集裡的位置（像素：左、上、寬、高）"""
import sys, math, random
R = dict(logo=(0, 0, 1024, 180), stripe=(0, 192, 512, 256), info=(512, 192, 512, 128), hexes=(512, 328, 512, 232), arrow=(0, 456, 512, 48), n07=(0, 512, 240, 240), n03=(248, 512, 240, 240), scrA=(512, 568, 512, 448), scrB=(0, 760, 504, 256))
def uv(k, W=1024): x, y, w, h = R[k]; return (x / W, 1 - (y + h) / W, (x + w) / W, 1 - y / W)
if __name__ == '__main__':
    from PIL import Image, ImageDraw; from make_decals import font
    S = 2; im = Image.new('L', (1024 * S, 1024 * S), 0); d = ImageDraw.Draw(im); q = lambda *a: [v * S for v in a]; rg = random.Random(5)
    def glyph(ch, x, y, w, h, t):   # 粗體切角字：每字由斜切筆畫組成
        sk = h * .22; X = lambda u, v: ((x + u * w + (1 - v) * sk) * S, (y + v * h) * S)
        def st(u0, v0, u1, v1): dx, dy = (u1 - u0) * w, (v1 - v0) * h; L = math.hypot(dx, dy) or 1; nx, ny = -dy / L * t / 2 / w, dx / L * t / 2 / h; d.polygon([X(u0 + nx, v0 + ny), X(u1 + nx, v1 + ny), X(u1 - nx, v1 - ny), X(u0 - nx, v0 - ny)], fill=255)
        for s in {'H': [(0, 0, 0, 1), (1, 0, 1, 1), (0, .5, 1, .5)], 'E': [(0, 0, 0, 1), (0, .08, 1, .08), (0, .5, .8, .5), (0, .92, 1, .92)], 'R': [(0, 0, 0, 1), (0, .08, 1, .08), (1, 0, 1, .55), (0, .5, 1, .5), (.45, .5, 1, 1)], 'T': [(-.05, .08, 1.05, .08), (.5, 0, .5, 1)], 'A': [(0, .2, 0, 1), (1, .2, 1, 1), (0, .2, .3, .05), (.25, .08, .75, .08), (.7, .05, 1, .2), (0, .6, 1, .6)]}[ch]: st(*s)
    for i, ch in enumerate('HERTA'): glyph(ch, 178 + i * 136, 22, 84, 100, 20)
    d.polygon(q(40, 70, 90, 20, 140, 70, 90, 120), outline=255, width=12 * S); d.polygon(q(68, 70, 90, 48, 112, 70, 90, 92), fill=255); d.polygon(q(884, 70, 934, 20, 984, 70, 934, 120), outline=255, width=12 * S)
    d.text(q(512, 156), 'S P A C E   S T A T I O N  —  F L I G H T   D E C K', font=font(26 * S), fill=255, anchor='mm')
    x, y, w, h = R['stripe']
    for k in range(7): a = x + 6 + k * 62; d.polygon(q(a + 70, y + 8, a + 106, y + 8, a + 46, y + 168, a + 10, y + 168), fill=255)
    d.text(q(x + 14, y + 212), 'DECK 07', font=font(62 * S), fill=255, anchor='lm'); d.text(q(x + 330, y + 200), 'KEEP CLEAR', font=font(24 * S), fill=255, anchor='lm'); d.rectangle(q(x + 330, y + 220, x + 498, y + 226), fill=255)
    x, y, w, h = R['info']; d.rectangle(q(x + 2, y + 2, x + w - 3, y + h - 3), outline=130, width=3 * S); d.text(q(x + 440, y + 64), '03', font=font(84 * S), fill=255, anchor='mm'); d.text(q(x + 20, y + 28), 'FLIGHT OPS', font=font(28 * S), fill=255, anchor='lm')
    for k in range(5): d.rectangle(q(x + 20, y + 52 + k * 13, x + 20 + rg.randint(180, 330), y + 58 + k * 13), fill=200)
    x, y, w, h = R['hexes']
    for cx, cy, r, f in ((70, 70, 56, 1), (170, 126, 56, 1), (70, 180, 44, 0), (276, 74, 44, 0), (280, 172, 52, 1), (384, 122, 40, 0), (452, 60, 34, 1)): P = [v for a in range(6) for v in (x + cx + r * math.cos(a * math.pi / 3), y + cy + r * math.sin(a * math.pi / 3))]; d.polygon(q(*P), fill=255 if f else None, outline=255, width=6 * S)
    x, y, w, h = R['arrow']
    for k in range(9): a = x + 8 + k * 56; d.polygon(q(a, y + 6, a + 16, y + 6, a + 36, y + 24, a + 16, y + 42, a, y + 42, a + 20, y + 24), fill=255)
    for k, t in (('n07', '07'), ('n03', '03')): x, y, w, h = R[k]; d.text(q(x + w / 2, y + h / 2), t, font=font(190 * S), fill=255, anchor='mm')
    x, y, w, h = R['scrA']; d.rectangle(q(x + 3, y + 3, x + w - 4, y + h - 4), outline=160, width=3 * S); d.text(q(x + 22, y + 34), 'SORTIE BOARD', font=font(34 * S), fill=255, anchor='lm'); d.rectangle(q(x + 20, y + 60, x + w - 20, y + 63), fill=200)
    for k in range(7): yy = y + 92 + k * 32; d.text(q(x + 24, yy), 'WING %02d' % (k + 1), font=font(22 * S), fill=235, anchor='lm'); n = rg.randint(3, 11); [d.rectangle(q(x + 150 + j * 17, yy - 9, x + 162 + j * 17, yy + 9), fill=255 if j < n else 70) for j in range(12)]; d.text(q(x + 380, yy), ('READY', 'REFIT', 'OUT', 'READY')[rg.randrange(4)], font=font(22 * S), fill=235, anchor='lm')
    P = [(x + 22 + k * 15.6, y + 400 - 40 * abs(math.sin(k * .5) * math.sin(k * .17 + 1)) - rg.random() * 22) for k in range(31)]; d.line([(a * S, b * S) for a, b in P], fill=255, width=4 * S); d.rectangle(q(x + 20, y + 420, x + w - 20, y + 423), fill=160)
    x, y, w, h = R['scrB']; d.rectangle(q(x + 3, y + 3, x + w - 4, y + h - 4), outline=160, width=3 * S); cx, cy = x + 128, y + 128
    for r in (34, 66, 98): d.ellipse(q(cx - r, cy - r, cx + r, cy + r), outline=190, width=3 * S)
    d.line(q(cx - 108, cy, cx + 108, cy), fill=130, width=2 * S); d.line(q(cx, cy - 108, cx, cy + 108), fill=130, width=2 * S)
    for _ in range(26): a, r = rg.random() * 6.28, rg.random() * 94; u, v = cx + r * math.cos(a), cy + r * math.sin(a); d.polygon(q(u - 5, v + 4, u + 5, v + 4, u, v - 6), fill=255)
    d.text(q(x + 262, y + 34), 'SECTOR MAP', font=font(28 * S), fill=255, anchor='lm'); [d.rectangle(q(x + 262, y + 64 + k * 22, x + 262 + rg.randint(60, 220), y + 74 + k * 22), fill=200) for k in range(8)]
    a = im.resize((1024, 1024), Image.LANCZOS); o = Image.new('LA', a.size, (255, 0)); o.putalpha(a); o.save(sys.argv[1], optimize=True)
