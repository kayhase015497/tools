"""仙舟無畏艦的穹頂城市。以真實尺度規劃（一層樓 4 公尺）：中央寶塔與廣場 → 水渠環 → 環狀街廓與放射大道 → 外圈四合院與園林。
建築高度受玻璃罩限制、由中心往外遞減。hi＝Godot 虛擬幾何用的高細節版，否則為網頁精簡版。"""
from kit import *
IV, GR, SL_, VM, GD = V3(.56, .53, .46), V3(.40, .43, .45), V3(.25, .27, .29), V3(.30, .055, .035), V3(.50, .30, .085)
ROOFS = [V3(.030, .118, .118), V3(.042, .145, .132), V3(.040, .054, .072), V3(.068, .078, .092), V3(.17, .056, .036)]; RP = [.34, .24, .22, .15, .05]
PAVE, ROAD, GRASS, WATER = V3(.335, .335, .315), V3(.165, .17, .175), V3(.070, .205, .085), V3(.020, .105, .135)
Y = V3(0, 1, 0)
def city(k, cx, cz, y0, Rr, H, seed, hi=False):
    f0 = len(k.F); m = k.M; rg = np.random.default_rng(seed); C = V3(cx, y0, cz); R_ = Rr / m; HM = H / m   # 以下長度用公尺
    lim = lambda r: HM * math.sqrt(max(0., 1 - (min(r, R_) / R_) ** 2)) * .86 - 3.   # 玻璃罩下的淨高
    def W(r, a, y=0.): return C + V3(math.cos(a) * r, y, math.sin(a) * r) * m
    def quad(P, col, mat=0, N=None):
        P = np.array(P); n = newell(P); k.face(P if N is None or n @ N > 0 else P[::-1], None, None, mat, col)
    def block(c, ux, uz, w, d, y0_, y1_, col, mat=3, top=True, sh=1.):   # 無倒角方體（底面省略）；w、d 半寬，sh＝頂面收縮
        B = [c + ux * a * w * m + uz * b * d * m + Y * y0_ * m for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; T = [c + ux * a * w * sh * m + uz * b * d * sh * m + Y * y1_ * m for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for i in range(4): j = (i + 1) % 4; mid = (B[i] + B[j]) / 2 - c; mid[1] = 0; quad([B[i], B[j], T[j], T[i]], col, mat, mid)
        if top: quad(T, col, mat, Y)
        return B, T
    def ngon(c, r, y0_, y1_, n, col, mat=3, r1=None, ph=0., top=True):
        r1 = r if r1 is None else r1; P = lambda q, y, i: c + V3(math.cos(ph + 2 * np.pi * i / n) * q, y, math.sin(ph + 2 * np.pi * i / n) * q) * m
        for i in range(n): X = [P(r, y0_, i), P(r, y0_, i + 1), P(r1, y1_, i + 1), P(r1, y1_, i)]; o = V3(math.cos(ph + 2 * np.pi * (i + .5) / n), 0, math.sin(ph + 2 * np.pi * (i + .5) / n)); quad(X, col, mat, o if abs(y1_ - y0_) > .01 else Y)
        if top and r1 > .01: quad([P(r1, y1_, i) for i in range(n)], col, mat, Y)
    def windows(c, ux, uz, w, d, y, h, cell='win', off=.06, col=None):   # 四面窗帶
        for o, u, e, f in ((uz, ux, w, d), (-uz, -ux, w, d), (ux, -uz, d, w), (-ux, uz, d, w)):
            if e < 1.6: continue
            p, q = c + o * (f + off) * m - u * e * .86 * m + Y * y * m, c + o * (f + off) * m + u * e * .86 * m + Y * y * m; n0 = np.cross(q - p, Y); a, b = (p, q) if n0 @ o > 0 else (q, p); k.strip(a, b, Y, cell, h / k.A[cell]['h'], lift=0., col=V3(.62, .58, .50) if col is None else col * 1.25)
    def eave(c, ux, uz, w, d, y, rise, over, col, ridge=.0, tip=1.2, fin=True):   # 曲面屋簷：w、d＝牆身半寬；ridge>0 收成屋脊，否則收成平頂
        nv, na = (3, 5) if hi else (2, 2); ew, ed = w + over, d + over; long_x = ew >= ed
        iw, id_ = ((ew - ed * .92, .12) if long_x else (.12, ed - ew * .92)) if ridge else (w * .80, d * .80)
        def P(s_, a, v):   # v 0 頂→1 簷
            if s_ < 2: sg = 1 - 2 * s_; hw = iw + (ew - iw) * v; dd = id_ + (ed - id_) * v; q = ux * a * hw + uz * sg * dd
            else: sg = 1 - 2 * (s_ - 2); hw = id_ + (ed - id_) * v; dd = iw + (ew - iw) * v; q = uz * a * hw + ux * sg * dd
            return c + (q + Y * (y + rise * (1 - v) ** 1.7 + abs(a) ** 5 * v ** 3 * tip)) * m
        for s_ in range(4):
            o = (uz, -uz, ux, -ux)[s_] + Y
            for i in range(na):
                a0, a1 = -1 + 2 * i / na, -1 + 2 * (i + 1) / na
                for j in range(nv):
                    X = [P(s_, a0, j / nv), P(s_, a1, j / nv), P(s_, a1, (j + 1) / nv), P(s_, a0, (j + 1) / nv)]
                    if np.linalg.norm(X[0] - X[1]) < 1e-6: X = X[1:]
                    quad(X, col * (1 + .06 * ((i + j) % 2)), 3, o)
                X = [P(s_, a0, 1), P(s_, a1, 1)]; X += [X[1] - Y * .45 * m, X[0] - Y * .45 * m]; quad(X, GD, 1, o - Y)   # 簷口金線
                if hi: b0, b1 = P(s_, a0, 1) - Y * .45 * m, P(s_, a1, 1) - Y * .45 * m; z = c + Y * (y - .5) * m; quad([b0, b1, b1 * .72 + z * .28 + Y * .2 * m, b0 * .72 + z * .28 + Y * .2 * m], VM * .8, 0, -Y)   # 簷底朱紅
        if hi:
            for s_ in (0, 1):
                for a in (-1, 1): k.tube([P(s_, a, v) + Y * .16 * m for v in (0, .35, .7, 1.)], .22 * m, 4, col * 1.6, 0, caps=False)   # 戧脊
        if ridge:
            u, L = (ux, iw) if long_x else (uz, id_); v_ = uz if long_x else ux; block(c, u, v_, L + .3, .32, y + rise - .15, y + rise + .75, col * 1.7)
            if hi and fin: [k.tube([c + (u * e * L + Y * (y + rise + .5)) * m, c + (u * e * (L + .7) + Y * (y + rise + 1.5)) * m, c + (u * e * (L + .3) + Y * (y + rise + 2.3)) * m], [.34 * m, .26 * m, .12 * m], 4, GD, 1) for e in (1, -1)]
    def roofcol(): return ROOFS[rg.choice(5, p=RP)]
    def pavilion(c, ux, uz, w, d, n, wall=None, col=None, fl=4.2):   # 層疊樓閣：台基＋逐層內縮的樓身、每層一圈簷
        wall = IV * rg.uniform(.85, 1.1) if wall is None else wall; col = roofcol() if col is None else col; block(c, ux, uz, w + 1.6, d + 1.6, 0, 1.1, GR); y = 1.1
        for i in range(n):
            s = 1 - .13 * i; ww, dd = w * s, d * s; h = fl * (1.25 if i == 0 else 1.); block(c, ux, uz, ww, dd, y, y + h, wall, top=False); windows(c, ux, uz, ww, dd, y + h * .28, h * .46, 'port' if i == 0 else 'win', col=wall)
            if hi:   # 朱柱與欄杆
                for a in np.linspace(-1, 1, max(3, int(ww / 2.4) + 1)):
                    for b in (-1, 1): block(c + (ux * a * ww + uz * b * (dd + .12)) * m, ux, uz, .20, .20, y, y + h, VM * 1.2, top=False)
                if i: [block(c + (o * (f + .95)) * m, u, o, e + .95, .07, y - .15, y + .75, VM * 1.4) for o, u, e, f in ((uz, ux, ww, dd), (-uz, ux, ww, dd), (ux, uz, dd, ww), (-ux, uz, dd, ww))]
            y += h; last = i == n - 1; eave(c, ux, uz, ww, dd, y, min(ww, dd) * (.72 if last else .22) + .6, 1.9 if last else 1.6, col, ridge=1 if last else 0, tip=1.3)
            y += .55 if not last else 0
        return y
    def tower(c, r, h, col=None):   # 現代仙舟高塔：八角塔身、凹線燈帶、分段簷冠、玉頂
        col = roofcol() if col is None else col; wall = (IV if rg.random() < .6 else GR) * rg.uniform(.9, 1.15); ph = rg.random(); ngon(c, r * 1.35, 0, 2.2, 8, GR, ph=ph); y = 2.2; n = max(2, int(h / 17)); 
        for i in range(n):
            q = r * (1 - .13 * i); hh = (h - 2.2) / n; ngon(c, q, y, y + hh - 1.2, 8, wall, ph=ph, top=False)
            for e in range(8):
                a0, a1 = ph + 2 * np.pi * e / 8, ph + 2 * np.pi * (e + 1) / 8; o = V3(math.cos((a0 + a1) / 2), 0, math.sin((a0 + a1) / 2)); A, B = c + V3(math.cos(a1) * q, 0, math.sin(a1) * q) * m, c + V3(math.cos(a0) * q, 0, math.sin(a0) * q) * m; A, B = (A, B) if np.cross(B - A, Y) @ o > 0 else (B, A)
                fl = 4. if hi else 8.; A2, B2 = A * .9 + B * .1, A * .1 + B * .9
                for f in np.arange(1.2, hh - 3, fl):
                    if rg.random() < .84: k.strip(A2 + Y * (y + f) * m, B2 + Y * (y + f) * m, Y, 'win' if rg.random() < .6 else 'win2', (1.9 if hi else 3.6), lift=.06, col=wall * 1.3)
                if hi: p = c + V3(math.cos(a0) * q, 0, math.sin(a0) * q) * m; block(p, o, np.cross(o, Y), .34, .34, y, y + hh - 1.2, GD * .7 if i == n - 1 else wall * .45, 0, top=False)
            y += hh - 1.2; ngon(c, q * 1.34, y, y + .5, 8, GD, 1, r1=q * 1.42, ph=ph); ngon(c, q * 1.42, y + .5, y + 1.9, 8, col, r1=q * .86, ph=ph); y += 1.2
        q = r * (1 - .13 * n); ngon(c, q * 1.05, y, y + q * 1.5, 8, col, r1=q * .12, ph=ph, top=False); k.cyl(c + Y * (y + q * 1.4) * m, c + Y * (y + q * 1.4 + 4.5) * m, .22 * m, 6 if hi else 4, col=GD, mat=1); k.lamp(c + Y * (y + q * 1.4 + 4.8) * m, .5 * m, 'lamp_cyan')
    def court(c, ux, uz, w, d):   # 四合院：四面單層房＋庭樹
        col = roofcol(); wall = IV * rg.uniform(.85, 1.1); t = 2.7; quad([c + (ux * a * w + uz * b * d + Y * .25) * m for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], PAVE * .9, 0, Y)
        for o, u, e, f in ((uz, ux, w, d), (-uz, ux, w, d), (ux, uz, d - 2 * t - .4, w), (-ux, uz, d - 2 * t - .4, w)):
            if e < 2: continue
            q = c + o * (f - t) * m; h = 3.8 + (o is uz) * 1.4; block(q, u, o, e, t, 0, h, wall, top=False); windows(q, u, o, e, t, 1.1, 1.7, 'port', col=wall); eave(q, u, o, e, t, h, 1.9, 1.1, col, ridge=1, tip=.7, fin=False)
        tree(c, 2.4)
    def tree(c, r):   # 樹：樹幹＋兩三團樹冠
        g = V3(.055, .17, .07) * rg.uniform(.75, 1.5) if rg.random() < .86 else V3(.42, .13, .17); n = 6 if hi else 4; k.cyl(c, c + Y * r * .8 * m, r * .10 * m, 4, col=V3(.09, .06, .04)) if hi else None
        for i in range(2 if hi else 1): q = r * (1, .7, .6)[i]; o = c + V3(rg.uniform(-.5, .5) * r * (i > 0), r * (1.15 + .3 * i), rg.uniform(-.5, .5) * r * (i > 0)) * m; k.lathe(o, Y, [(-q * .75 * m, q * .35 * m), (-q * .2 * m, q * .95 * m), (q * .35 * m, q * .75 * m), (q * .8 * m, 0)], n, g * (1 + .25 * i), 0, (False, False), sharp=-1, ph=rg.random())
    def lampost(c): k.cyl(c, c + Y * 4.4 * m, .10 * m, 4, col=SL_ * .5, mat=1); k.lamp(c + Y * 4.7 * m, .42 * m, 'lamp_amber')
    def gate(r, a):   # 牌坊：跨在大道上
        c = W(r, a); uz = V3(math.cos(a), 0, math.sin(a)); ux = np.cross(Y, uz)
        for x in (-5.2, -2.6, 2.6, 5.2): block(c + ux * x * m, ux, uz, .42, .42, 0, 7.6 if abs(x) < 3 else 5.8, VM * 1.3)
        block(c, ux, uz, 3.4, .36, 6.2, 7.3, GD, 1); eave(c, ux, uz, 3.2, .5, 7.6, 1.5, 1.2, ROOFS[0], ridge=1, tip=.9); [eave(c + ux * x * m, ux, uz, 1.6, .4, 5.8, 1.1, .9, ROOFS[0], ridge=1, tip=.7, fin=False) for x in (-4.2, 4.2)]
    def ring(r0, r1, y, col, mat=0, n=None, y1=None):   # 環狀路面
        n = n or (72 if hi else 40); y1 = y if y1 is None else y1
        for i in range(n): a0, a1 = 2 * np.pi * i / n, 2 * np.pi * (i + 1) / n; quad([W(r0, a0, y), W(r0, a1, y), W(r1, a1, y1), W(r1, a0, y1)], col, mat, Y)
    # ── 地基、外緣
    sm = 96 if hi else 56; k.lathe(C, Y, [(-.62, Rr * 1.055), (-.10, Rr * 1.055), (.035, Rr * 1.035), (.075, Rr * 1.01), (.075, Rr * .985), (0, Rr * .975)], sm, V3(.22, .16, .085), 1, (False, False)); ring(R_ * .975, R_ * .945, .1, PAVE); k.tube([W(R_ * 1.052, a, -4) for a in np.linspace(0, 2 * np.pi, sm + 1)], .5 * m, 4, GD, 1, caps=False); k.ribbon([W(R_ * .96, a, .35) for a in np.linspace(0, 2 * np.pi, sm + 1)], 1.4, n=Y, lift=.1, cell='lamp_amber', sm=0, frame=False)
    ring(0, R_ * .945, 0, ROAD, n=sm); big = R_ > 120; mid = R_ > 70; NA = 8 if big else (6 if mid else 4); a0_ = rg.random()
    av = [a0_ + 2 * np.pi * i / NA for i in range(NA)]; aw = 5.2 if big else 4.2   # 大道半寬
    # ── 街廓
    if big: rr = list(np.linspace(R_ * .24, R_ * .93, 1 + int(round(R_ * .69 / 27))))
    elif mid: rr = list(np.linspace(R_ * .30, R_ * .93, 4))
    else: rr = list(np.linspace(R_ * .34, R_ * .92, 3))
    canal = 1 if len(rr) > 3 else None
    for ri, (r0, r1) in enumerate(zip(rr, rr[1:])):
        g = 2.6; r0_, r1_ = r0 + g, r1 - g; rc = (r0_ + r1_) / 2; dp = (r1_ - r0_) / 2; ns = NA * max(1, int(round(2 * np.pi * rc / NA / (30 if big else 27))))
        for si in range(ns):
            q0, q1 = a0_ + 2 * np.pi * si / ns, a0_ + 2 * np.pi * (si + 1) / ns; e0, e1 = (aw if si % (ns // NA) == 0 else 1.8), (aw if (si + 1) % (ns // NA) == 0 else 1.8); nn = 5 if hi else 3
            park = rg.random() < (.12 if big else .16) or (ri == len(rr) - 2 and rg.random() < .16); base = GRASS if park else PAVE
            f = lambda r, t: (q0 + e0 / r) * (1 - t) + (q1 - e1 / r) * t
            for i in range(nn): t0, t1 = i / nn, (i + 1) / nn; quad([W(r0_, f(r0_, t0), .5), W(r0_, f(r0_, t1), .5), W(r1_, f(r1_, t1), .5), W(r1_, f(r1_, t0), .5)], base, 0, Y); quad([W(r0_, f(r0_, t0), 0), W(r0_, f(r0_, t1), 0), W(r0_, f(r0_, t1), .5), W(r0_, f(r0_, t0), .5)], PAVE * .7, 0, -unit(W(1, f(r0_, t0)) - C)); quad([W(r1_, f(r1_, t0), 0), W(r1_, f(r1_, t1), 0), W(r1_, f(r1_, t1), .5), W(r1_, f(r1_, t0), .5)], PAVE * .7, 0, unit(W(1, f(r1_, t0)) - C))
            am = (q0 + q1) / 2; uz = V3(math.cos(am), 0, math.sin(am)); ux = np.cross(Y, uz); hw = (rc * (q1 - q0) - e0 - e1) / 2; c = W(rc, am, .5); top = lim(r1_)
            if park:
                [tree(c + (ux * rg.uniform(-.9, .9) * hw + uz * rg.uniform(-.85, .85) * dp) * m, rg.uniform(1.8, 3.4)) for _ in range(9 if hi else 5)]; pavilion(c, ux, uz, 3.4, 3.4, 1, wall=VM * 1.1)
                continue
            if top < 9 or (rg.random() < .22 and hw > 8): court(c, ux, uz, hw * .92, dp * .92); continue
            if top > 30 and rg.random() < (.34 if ri < 2 else .15):   # 高塔＋兩側裙樓
                r = min(hw, dp) * rg.uniform(.50, .68); tower(c, r, min(top, rg.uniform(.52, .98) * lim(rc)), None); [pavilion(c + ux * s_ * hw * .72 * m + uz * s_ * dp * .35 * m, ux, uz, hw * .2, dp * .42, int(rg.integers(1, 4))) for s_ in (1, -1)] if hw > 9 else None; continue
            nl = 2 if hw > 9.5 else 1
            for j in range(nl):
                x = 0 if nl == 1 else (j - .5) * hw; w = hw / nl * .74; d = dp * .74; n = int(np.clip(rg.normal(.72, .2) * (top - 6) / 4.8, 1, 7)); n = min(n, int(max(1, min(w, d) / 1.1))); pavilion(c + ux * x * m, ux, uz, w, d, n)
            if hi: [tree(c + (ux * s_ * hw * .96 + uz * t_ * dp * .9) * m, 1.6) for s_ in (-1, 1) for t_ in (-1, 0, 1) if rg.random() < .6]
    # ── 水渠與拱橋（第一條環路）
    if canal: 
        rc = rr[canal]; ring(rc - 2.1, rc + 2.1, .12, WATER, 3); [ring(rc + s_ * 2.35 - .3, rc + s_ * 2.35 + .3, .7, GR * 1.2) for s_ in (-1, 1)]
        for a in av:   # 拱橋
            uz = V3(math.cos(a), 0, math.sin(a)); ux = np.cross(Y, uz); nb = 8 if hi else 4; pt = lambda t, x, dy=0.: W(rc, a) + (uz * (t * 2 - 1) * 4.2 + ux * x + Y * (.2 + 1.9 * math.sin(math.pi * t) + dy)) * m
            for i in range(nb): t0, t1 = i / nb, (i + 1) / nb; quad([pt(t0, -3.4), pt(t0, 3.4), pt(t1, 3.4), pt(t1, -3.4)], GR * 1.25, 0, Y); [quad([pt(t0, s_ * 3.4), pt(t1, s_ * 3.4), pt(t1, s_ * 3.4, 1.), pt(t0, s_ * 3.4, 1.)], IV, 0, ux * z_) for s_ in (-1, 1) for z_ in (-1, 1)]
    for a in av: gate(rr[-1] - 1.5, a) if R_ > 90 else None
    if hi: [lampost(W(r, a + s_ * (aw - .9) / r)) for a in av for r in np.arange(rr[0] + 6, rr[-1], 13) for s_ in (-1, 1)]
    # ── 中央：廣場、寶塔、四隅樹
    r0 = rr[0] - 2.6; ring(0, r0, .35, PAVE * 1.1); ring(r0 * .60, r0 * .66, .42, GD * .8, 1); ring(r0 * .86, r0 * .90, .42, ROOFS[0] * 1.6); h = lim(r0 * .3) * .97
    pr = min(r0 * .34, h * .2); ngon(C, pr * 1.75, .3, 1.9, 8, GR * 1.3); ngon(C, pr * 1.45, 1.9, 3.4, 8, IV); y = 3.4; n = 7 if big else (5 if mid else 3); hh = (h - 3.4 - pr * 1.3) / n
    for i in range(n):   # 八角寶塔
        q = pr * (1 - .09 * i); ngon(C, q, y, y + hh * .74, 8, VM * 1.25 if i % 2 == 0 else IV, top=False)
        for e in range(8):
            a0, a1 = 2 * np.pi * e / 8, 2 * np.pi * (e + 1) / 8; o = V3(math.cos((a0 + a1) / 2), 0, math.sin((a0 + a1) / 2)); A, B = W(q, a1, y + hh * .2), W(q, a0, y + hh * .2); A, B = (A, B) if np.cross(B - A, Y) @ o > 0 else (B, A); k.strip(A * .88 + B * .12, A * .12 + B * .88, Y, 'port', hh * .36 / k.A['port']['h'], lift=.08, col=V3(.8, .72, .6))
            nv = 4 if hi else 2; na = 4 if hi else 2; E = lambda a, v: W((q * .92 + (q * 1.42 - q * .92) * v) * (math.cos(np.pi / 8) / math.cos((a - .5) * np.pi / 4)), a0 + (a1 - a0) * a, y + hh * .74 + hh * .30 * (1 - v) ** 1.7 + abs(a * 2 - 1) ** 5 * v ** 3 * 1.1)
            for x in range(na):
                for z in range(nv): quad([E(x / na, z / nv), E((x + 1) / na, z / nv), E((x + 1) / na, (z + 1) / nv), E(x / na, (z + 1) / nv)], ROOFS[1], 3, o + Y)
                p, r = E(x / na, 1), E((x + 1) / na, 1); quad([p, r, r - Y * .4 * m, p - Y * .4 * m], GD, 1, o); hi and quad([p - Y * .4 * m, r - Y * .4 * m, W(q, a1, y + hh * .7), W(q, a0, y + hh * .7)], VM * .8, 0, -Y)
        y += hh
    q = pr * (1 - .09 * n); ngon(C, q * 1.2, y, y + pr * .8, 8, ROOFS[1], r1=q * .1, top=False); k.lathe(C + Y * (y + pr * .72) * m, Y, [(0, .5 * m), (.8 * m, 1.1 * m), (1.6 * m, .9 * m), (2.2 * m, .35 * m), (3. * m, .6 * m), (3.6 * m, .25 * m), (5.5 * m, .08 * m)], 10, GD, 1); k.lamp(C + Y * (y + pr * .72 + 5.8) * m, .6 * m, 'lamp_green')
    [tree(W(r0 * .77, a0_ + 2 * np.pi * (i + .5) / (NA * 2), .4), 2.4) for i in range(NA * 2)]
    # ── 穹頂骨架：經線細肋＋環（玻璃另外輸出）
    P = lambda r, a, e: W(r * 1.0 * math.cos(e), a, HM * math.sin(e)); nr = 12 if big else 8
    for i in range(nr): a = 2 * np.pi * i / nr; k.tube([P(R_ * 1.003, a, e) for e in np.linspace(.02, 1.45, 14 if hi else 8)], (.55 if big else .42) * m, 5 if hi else 4, GD * .8, 1, caps=False)
    for e in ((.52, 1.45) if big else (1.45,)): k.tube([P(R_ * 1.003, a, e) for a in np.linspace(0, 2 * np.pi, sm + 1)], (.55 if big else .42) * m, 5 if hi else 4, GD * .8, 1, caps=False)
    k.glass = getattr(k, 'glass', []) + [(cx, y0, cz, Rr, H)]
    g = 1.75 if hi else 1.2; k.F[f0:] = [(P_, N_, U_, t_, np.minimum(c_ * g, .9), a_) for P_, N_, U_, t_, c_, a_ in k.F[f0:]]   # 巷弄的環境陰影很重，整體提亮（兩個遊戲曝光不同）
