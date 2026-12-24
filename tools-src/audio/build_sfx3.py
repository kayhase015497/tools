"""build_sfx3.py — 電影感太空戰音效（程序化合成；網頁 v3 與 Godot 共用）。

    pip install numpy scipy          # 另需 ffmpeg
    python build_sfx3.py --out ../../assets/space-war/fpv/sfx3 [名稱…]

和舊版 build_sfx.py 的差別（舊版聽起來像 MIDI，主因是固定音高的正弦／鋸齒波）：
  * 本體一律用噪聲＋隨時間變化的濾波與亂數起伏；音高只出現在快速下墜的次聲。
  * 金屬聲用「共振模型」（一堆不成整數比的衰減共振峰），不是合成器音色。
  * 碎片、火花、電弧是數百顆隨機顆粒。
  * 立體聲、左右獨立的長殘響、前反射、匯流壓縮與軟削波。
"""
import argparse, json, os, subprocess, wave
import numpy as np
import scipy.signal as sg

SR = 48000
rng = np.random.default_rng(1)


def N(d): return int(d * SR)
def T(d): return np.arange(N(d)) / SR
def white(d): return rng.standard_normal(N(d))
def sos(kind, f, order=2):
    f = np.clip(np.asarray(f, float), 12, SR * 0.46)
    return sg.butter(order, f / (SR / 2), kind, output='sos')
def lp(x, f, o=2): return sg.sosfilt(sos('low', f, o), x)
def hp(x, f, o=2): return sg.sosfilt(sos('high', f, o), x)
def bp(x, a, b, o=2): return sg.sosfilt(sos('band', [a, b], o), x)
def brown(d):
    y = sg.lfilter([1], [1, -0.995], white(d)); y = hp(y, 18); return y / (np.std(y) + 1e-9)
def pink(d):
    y = sg.lfilter([0.049922, -0.095993, 0.050612, -0.004408], [1, -2.494956, 2.017265, -0.522189], white(d)); return y / (np.std(y) + 1e-9)


def sweep(x, curve, kind='low', q=None, block=96):
    """時變濾波：curve(t 秒) → 截止頻率。q 給定時用帶通。"""
    out = np.zeros_like(x); zi = None
    for i in range(0, len(x), block):
        f = float(curve(i / SR))
        s = sos(kind, f) if q is None else sos('band', [f * (1 - 0.5 / q), f * (1 + 0.5 / q)], 1)
        if zi is None: zi = np.zeros((s.shape[0], 2))
        out[i:i + block], zi = sg.sosfilt(s, x[i:i + block], zi=zi)
    return out


def env(d, a, tau, hold=0.0):
    t = T(d); return np.minimum(1, t / max(a, 1e-4)) * np.exp(-np.maximum(t - a - hold, 0) / tau)
def lfo(d, rate, depth=1.0):
    """亂數起伏（不是週期振盪）：讓火焰、噴流像真的在翻騰。"""
    y = lp(white(d + 0.25), rate, 2)[N(0.2):][:N(d)]; y /= np.max(np.abs(y)) + 1e-9
    return 1 + y * depth
def drop(d, f0, f1, tau):
    """快速下墜的次聲：頻率指數下滑，不停留在任何音高上。"""
    t = T(d); f = f1 + (f0 - f1) * np.exp(-t / tau); return np.sin(2 * np.pi * np.cumsum(f) / SR)
def sat(x, k): return np.tanh(x * k) / np.tanh(k)
def place(dst, src, at=0.0, g=1.0):
    i = N(at)
    if i < len(dst):
        n = min(len(src), len(dst) - i); dst[i:i + n] += src[:n] * g
    return dst
def unit(x): return x / (np.max(np.abs(x)) + 1e-9)


def modal(exc, freqs, taus, amps):
    out = np.zeros(len(exc))
    for f, tau, a in zip(freqs, taus, amps):
        if f >= SR * 0.45: continue
        r = np.exp(-1.0 / (tau * SR)); w = 2 * np.pi * f / SR
        out += a * sg.lfilter([np.sin(w)], [1, -2 * r * np.cos(w), r * r], exc)
    return out
def metal(d, base, n=14, tau=0.5, exc=None):
    f = base * np.cumprod(rng.uniform(1.13, 1.47, n)); e = exc if exc is not None else np.concatenate([white(0.006), np.zeros(N(d) - N(0.006))])
    return unit(modal(e, f, tau * (base / f) ** 0.45 * rng.uniform(0.6, 1.4, n), rng.uniform(0.3, 1, n) * (base / f) ** 0.35))
def grains(d, rate0, rate1, f=(1200, 7000), dur=(0.002, 0.02), decay=1.0):
    """隨機顆粒（碎片、火星、電弧），左右隨機散開。"""
    out = np.zeros((N(d), 2)); t = 0.0
    while t < d:
        r = rate0 + (rate1 - rate0) * t / d; t += rng.exponential(1 / max(r, 0.5))
        if t >= d: break
        L = rng.uniform(*dur); c = white(L) * env(L, 0.0002, L * 0.3)
        lo = rng.uniform(f[0], f[1] * 0.6); c = bp(c, lo, lo * rng.uniform(1.4, 2.6), 1)
        a = rng.uniform(0.15, 1) ** 2 * np.exp(-t / (d * decay)); p = rng.uniform(0, 1)
        place(out[:, 0], c, t, a * np.cos(p * np.pi / 2)); place(out[:, 1], c, t + rng.uniform(0, 0.004), a * np.sin(p * np.pi / 2))
    return out


def st(x, width=0.0, ms=11):
    """單聲道 → 立體聲；width>0 時用左右互補的短延遲加寬（低頻保持置中）。"""
    if x.ndim == 2: return x
    if width <= 0: return np.stack([x, x], 1)
    s = hp(x, 220); d = N(ms / 1000); s = np.concatenate([np.zeros(d), s[:-d]])
    return np.stack([x + s * width, x - s * width], 1)


def reverb(x, rt, wet, damp=4500, pre=0.015, lowrt=1.3):
    x = st(x); n = N(rt * lowrt); t = np.arange(n) / SR; out = np.zeros((len(x) + n, 2))
    for c in range(2):
        hi = lp(rng.standard_normal(n), damp) * np.exp(-6.9 * t / rt)
        lo = lp(rng.standard_normal(n), 420) * np.exp(-6.9 * t / (rt * lowrt)) * 1.6
        ir = hp(hi + lo, 45) * np.minimum(1, t / 0.02)
        for _ in range(9):                                            # 前反射
            k = N(rng.uniform(0.004, 0.09)); ir[k] += rng.uniform(-1, 1) * 9 * np.exp(-k / SR / 0.06)
        ir = np.concatenate([np.zeros(N(pre)), ir])[:n]; ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
        y = sg.fftconvolve(x[:, c], ir)
        out[:len(y), c] = y * wet * 1.5
    out[:len(x)] += x * (1 - wet * 0.6)
    return out


def master(x, peak=0.95, drive=1.6, comp=0.5, fade=0.08, air=1.0):
    x = st(x); x = np.stack([hp(x[:, 0], 34), hp(x[:, 1], 34)], 1)
    x = x - 0.45 * np.stack([lp(x[:, 0], 130, 1), lp(x[:, 1], 130, 1)], 1)          # 低頻擱架約 -5 dB：混戰時不會糊成一片轟鳴
    x /= np.max(np.abs(x)) + 1e-9
    e = sg.lfilter([1 - 0.9993], [1, -0.9993], np.max(np.abs(x), 1)); e = np.maximum(e, 0.04)
    x *= ((e / e.max()) ** (-comp * 0.6))[:, None]                    # 匯流壓縮：把尾巴拉起來
    x /= np.max(np.abs(x)) + 1e-9
    x = sat(x, drive)
    hi = np.stack([hp(x[:, 0], 2200, 1), hp(x[:, 1], 2200, 1)], 1); x = x + hi * air          # 臨場感：把高頻提亮
    idx = np.where(np.max(np.abs(x), 1) > 0.004)[0]
    if len(idx): x = x[:idx[-1] + 1]
    n = min(N(fade), len(x)); x[-n:] *= np.linspace(1, 0, n)[:, None] ** 2
    x[:48] *= np.linspace(0, 1, 48)[:, None]
    x /= np.max(np.abs(x)) + 1e-9
    w = min(N(0.5), len(x)); e = np.concatenate([[0], np.cumsum(np.mean(x ** 2, 1))])
    loud = np.sqrt(np.max(e[w:] - e[:-w]) / w) + 1e-9                  # 以最響的 0.5 秒對齊舊版混音（略高），峰值留餘裕給 mp3
    return x * min(peak * 0.86, 0.27 / loud * (peak / 0.95))


def lowcut(x, f, d0, tau, peak=0.82, loud=0.27):
    """build 50：拿掉低頻共鳴——陡峭高通、縮短拖尾，再重新對齊響度，讓每一種爆炸的中高頻性格露出來"""
    x = np.stack([sg.sosfilt(sg.butter(4, f, 'high', fs=SR, output='sos'), x[:, c]) for c in (0, 1)], 1)
    t = np.arange(len(x)) / SR; x = x * np.where(t > d0, np.exp(-(t - d0) / tau), 1.0)[:, None]
    idx = np.where(np.max(np.abs(x), 1) > 0.003)[0]; x = x[:idx[-1] + 1]; n = min(N(0.2), len(x)); x[-n:] *= np.linspace(1, 0, n)[:, None] ** 2
    for _ in range(3):                                                  # 拉到目標響度，超過峰值的部分柔性壓回
        w = min(N(0.5), len(x)); e = np.concatenate([[0], np.cumsum(np.mean(x ** 2, 1))]); x = x * (loud / (np.sqrt(np.max(e[w:] - e[:-w]) / w) + 1e-9)); x = peak * np.tanh(x / peak)
    return x


# ───────────────────────── 爆炸 ─────────────────────────
# 十種爆炸性格（小／中／大各一套）。欄位：倒吸長度比、倒吸量、爆裂、重擊、次聲倍率、火球、亮度倍率、低吼、殉爆數倍率、碎片、嘶嘶、金屬、殘響倍率
EXPLO = [
    #  名稱            suck  sg    crack punch sub   body  top   roar  pops  deb   siz   met   rt
    ('fireball 火球',   1.0, 0.35,  1.1,  1.0,  1.0,  1.1,  1.0,  0.9,  1.0,  1.0,  0.28, 0.45, 1.0),
    ('crack 脆裂',      0.6, 0.25,  2.2,  1.1,  0.5,  0.55, 1.5,  0.35, 0.5,  1.7,  0.35, 0.9,  0.8),
    ('deep 深沉',       1.6, 0.30,  0.4,  1.3,  1.9,  0.6,  0.35, 1.5,  0.3,  0.35, 0.04, 0.2,  1.25),
    ('chain 連爆',      0.8, 0.30,  1.0,  0.8,  0.8,  0.7,  0.9,  0.6,  2.6,  1.0,  0.25, 0.4,  1.0),
    ('tear 撕裂',       1.0, 0.25,  0.9,  0.8,  0.8,  0.6,  0.8,  0.6,  0.6,  1.2,  0.20, 2.2,  1.1),
    ('reactor 能量爐',  2.5, 0.55,  0.8,  0.9,  1.1,  0.9,  1.3,  0.6,  0.4,  0.4,  0.30, 0.25, 1.15),
    ('implode 內爆',    9.0, 0.95,  1.3,  1.4,  1.5,  0.8,  0.7,  0.8,  0.3,  0.6,  0.12, 0.35, 1.2),
    ('thud 悶轟',       0.5, 0.15,  0.5,  2.0,  1.2,  0.9,  0.28, 0.9,  0.4,  0.3,  0.0,  0.3,  0.6),
    ('cookoff 彈藥殉爆', 0.7, 0.20,  1.4,  0.7,  0.6,  0.5,  1.2,  0.5,  1.2,  1.3,  0.7,  0.5,  0.9),
    ('shockwave 衝擊波', 3.0, 0.45,  1.0,  1.2,  1.0,  0.8,  1.1,  1.3,  0.3,  0.7,  0.2,  0.3,  1.3),
]


def explosion(kind, style=1):
    c = dict(small=dict(d=1.4, f=(150, 42), sub=0.20, body=0.22, top=9000, rt=1.1, wet=0.30, deb=(160, 20, 0.8), n2=0, met=0.35),
             med=dict(d=2.8, f=(120, 32), sub=0.55, body=0.55, top=7000, rt=2.4, wet=0.38, deb=(220, 15, 2.2), n2=2, met=0.5),
             big=dict(d=4.6, f=(95, 24), sub=1.10, body=1.15, top=5500, rt=3.8, wet=0.44, deb=(200, 10, 3.8), n2=4, met=0.6))[kind]
    _, sl, sg_, crack, punch, submul, bodyg, topmul, roarg, popmul, debg, sizg, metg, rtm = EXPLO[style - 1]
    d = c['d'] * (1.0 if submul < 1.5 else 1.15); y = np.zeros(N(d))
    at = min(0.035 * sl, d * 0.22)
    suck = bp(white(at), 300, 3000) * np.linspace(0, 1, N(at)) ** 3                   # 爆前的倒吸
    if style in (6, 7):                                                               # 能量爐／內爆：上升的吸入聲
        suck = unit(sweep(pink(at), lambda t: 150 + 3500 * (t / at) ** 3, q=2.0)) * np.linspace(0, 1, N(at)) ** 2
    place(y, suck, 0, sg_)
    place(y, sat(hp(white(0.012), 400) * env(0.012, 0.0002, 0.003), 4), at, crack)   # 爆裂
    place(y, sat(drop(0.5, c['f'][0] * 1.6, c['f'][1] * 1.4, 0.05) * env(0.5, 0.001, 0.09), 2.5), at, punch)
    sub = c['sub'] * submul
    place(y, drop(d, c['f'][0] * rng.uniform(.85, 1.1), c['f'][1], sub * 0.5) * env(d, 0.006, sub), at, 0.85)
    top, tb = c['top'] * topmul, c['body']
    body = sweep(pink(d), lambda t: 160 + top * np.exp(-t / (tb * 0.28)) + 500 * topmul * np.exp(-t / tb))
    body *= env(d, 0.004, tb * 0.8) * lfo(d, 17, 0.75)                                # 翻騰的火球
    place(y, unit(body), at, bodyg)
    roar = sweep(brown(d), lambda t: 110 + 420 * np.exp(-t / (tb * 1.3))) * env(d, 0.05, tb * 1.25) * lfo(d, 7, 0.8)
    place(y, unit(roar), at, roarg)
    if style == 2:                                                                    # 脆裂：金屬殼體一聲爆開
        place(y, metal(min(d, 1.6), rng.uniform(260, 420), 22, 0.35), at, 0.9)
    y = sat(y, 1.9)
    out = st(y, 0.45)
    npop = int(round(max(c['n2'], 1) * popmul)) if popmul > 1.5 else int(round(c['n2'] * popmul))
    for k in range(npop):                                                             # 殉爆
        L = 1.4
        t0 = at + rng.uniform(0.1, 0.25) + k * rng.uniform(0.12, 0.3) * (1.0 if popmul > 1.5 else 1.6)
        hi = rng.uniform(1500, 4200)
        s = unit(sweep(pink(L), lambda t: 140 + hi * np.exp(-t / 0.08)) * env(L, 0.004, 0.18) * lfo(L, 20, 0.7)) + drop(L, rng.uniform(70, 130), 28, 0.12) * env(L, 0.004, 0.22)
        p = rng.uniform(0.1, 0.9); g = (0.85 if popmul > 1.5 else 0.65) * 0.86 ** k
        place(out[:, 0], s, t0, g * (1 - p) * 1.4); place(out[:, 1], s, t0 + 0.006, g * p * 1.4)
    if style == 9:                                                                    # 彈藥殉爆：一串劈啪亂爆
        for _ in range(int(14 + d * 7)):
            L = rng.uniform(0.04, 0.16); t0 = at + rng.uniform(0.08, d * 0.75)
            s = unit(bp(white(L), rng.uniform(300, 900), rng.uniform(2500, 7000)) * env(L, 0.0003, L * 0.22)) + drop(L, 220, 70, 0.02) * env(L, 0.001, 0.03)
            p = rng.uniform(0, 1); g = rng.uniform(0.15, 0.55) * np.exp(-t0 / d)
            place(out[:, 0], s, t0, g * (1 - p) * 1.5); place(out[:, 1], s, t0, g * p * 1.5)
    if style == 6:                                                                    # 能量爐：電弧與能量浪
        a = arcs(min(d, 2.4), 420) * env(min(d, 2.4), 0.01, tb * 0.9)[:, None]
        out[N(at):N(at) + len(a)] += unit(a)[:len(out) - N(at)] * 0.55
        L = d - at
        surge = wave_comb(sweep(pink(L), lambda t: 250 + 3800 * np.exp(-t / (tb * 0.9))), rng.uniform(2.5, 4.5), 7, 0.85) * env(L, 0.01, tb * 0.9)
        out[N(at):N(at) + len(surge)] += st(unit(surge), 0.8)[:len(out) - N(at)] * 0.6
    if style == 10:                                                                   # 衝擊波：一道氣浪由一側掃到另一側
        L = d - at; t = T(L); tc = min(0.55, L * 0.35) * (1.0 if kind != 'small' else 0.6)
        w = unit(sweep(pink(L), lambda s_: 200 + 3600 * np.exp(-((s_ - tc) / (tc * 0.55)) ** 2), q=1.3)) * np.exp(-((t - tc) / (tc * 0.7)) ** 2)
        pan = 0.5 + 0.45 * np.tanh((t - tc) * 5); pan = pan if rng.random() < 0.5 else 1 - pan
        sw = np.stack([w * np.cos(pan * np.pi / 2), w * np.sin(pan * np.pi / 2)], 1) * 1.4
        out[N(at):N(at) + len(sw)] += sw[:len(out) - N(at)]
    g = grains(d * 0.95, c['deb'][0] * max(debg, 0.2), c['deb'][1], (900, 8000), (0.002, 0.016), 0.45)   # 碎片
    out[:len(g)] += unit(g) * c['met'] * debg
    sizzle = unit(hp(white(d), 3000)) * env(d, 0.003, c['body'] * (1.2 if style == 9 else 0.45)) * lfo(d, 60, 0.9)
    out += st(sizzle, 0.9)[:len(out)] * sizg
    creak = metal(d, rng.uniform(95, 190), 16, c['deb'][2] * 0.35, exc=grains(d, 30, 3, (200, 2500), (0.003, 0.02), 0.4)[:, 0])
    out += st(creak * env(d, 0.05, tb * (2.0 if style == 5 else 1.0)), 0.6)[:len(out)] * c['met'] * metg
    if style == 5:                                                                    # 撕裂：龍骨扭斷的呻吟
        ex = grains(d, 26, 8, (80, 900), (0.01, 0.05), 0.8)[:, 0]
        groan = sweep(sum(metal(d, b, 16, c['deb'][2] * 0.5, exc=ex) for b in (rng.uniform(55, 70), rng.uniform(100, 130))), lambda t: 1800 * np.exp(-t / (tb * 2)) + 220)
        out += st(unit(groan) * env(d, 0.08, tb * 1.5) * lfo(d, 5, 0.7), 0.8)[:len(out)] * 0.9
    n = int(len(out) * 0.3); out[-n:] *= (np.linspace(1, 0, n) ** 1.5)[:, None]          # 乾聲尾端淡出，避免長次聲被硬切出喀聲
    if style == 8:                                                                    # 悶轟：像隔著艦體傳來
        out = np.stack([lp(out[:, ch], 1500, 2) for ch in (0, 1)], 1)
    wet = c['wet'] * (0.6 if style == 8 else 1.0)
    x = master(reverb(out, c['rt'] * rtm * 0.6, wet * 0.4, 1800 if style == 8 else 7000), 0.8 if kind == 'small' else 0.95, 1.9, 0.45, 0.3,
               air=0.2 if style in (3, 8) else 1.0)
    return lowcut(x, *dict(small=(230, 0.5, 0.35), med=(210, 0.9, 0.6), big=(190, 1.6, 0.9))[kind])


def capital_death():
    d = 7.0; y = np.zeros(N(d))
    place(y, drop(4.5, 70, 17, 0.9) * env(4.5, 0.02, 1.6), 0.0, 0.9)
    for at, a in ((0, 1.0), (0.5, 0.65), (1.1, 0.8), (1.9, 0.55), (2.8, 0.7)):
        L = 2.0
        b = unit(sweep(pink(L), lambda t: 130 + 4200 * np.exp(-t / 0.12)) * env(L, 0.004, 0.36) * lfo(L, 16, 0.8))
        place(y, b, at, a); place(y, sat(drop(1.0, 130, 30, 0.08) * env(1.0, 0.002, 0.25), 2.2), at, a * 0.8)
    place(y, unit(sweep(brown(d), lambda t: 90 + 380 * np.exp(-t / 2.5)) * env(d, 0.3, 2.4) * lfo(d, 5, 0.85)), 0, 0.85)
    out = st(sat(y, 1.8), 0.5)
    ex = grains(d, 14, 3, (60, 900), (0.01, 0.06), 0.7)[:, 0]                          # 龍骨撕裂的呻吟
    groan = sum(metal(d, b, 18, 2.6, exc=ex) for b in (43, 67, 101))
    groan = sweep(groan, lambda t: 1400 * np.exp(-t / 3.5) + 180)
    out += st(unit(groan) * env(d, 0.5, 2.4) * lfo(d, 3, 0.6), 0.8) * 0.7
    g = grains(d * 0.9, 130, 12, (700, 6000), (0.003, 0.03), 0.6); out[:len(g)] += unit(g) * 0.5
    return lowcut(master(reverb(out, 2.6, 0.22, 4200, 0.03), 0.97, 2.0, 0.5, 0.8), 180, 3.2, 1.2)


# ───────────────────────── 離子砲 ─────────────────────────
def arcs(d, dens):
    g = grains(d, dens * 0.3, dens, (1800, 11000), (0.0008, 0.007), 9.0)
    return g


def wave_comb(x, base, rate, depth):
    """移動的梳狀濾波（能量浪潮的湧動感）。"""
    n = len(x); idx = np.arange(n)
    mod = lfo(n / SR, rate, 1.0)[:n] - 1
    dl = (base * (1 + depth * mod)) * SR / 1000
    return x + np.interp(idx - dl, idx, x) * 0.85


def ion_cannon(i):
    """艦砲：短蓄能 → 一記厚重的離子放電。"""
    ch = 0.22; d = 1.9; y = np.zeros(N(d))
    c = sweep(white(ch), lambda t: 250 * (20 ** (t / ch)), q=3) * np.linspace(0, 1, N(ch)) ** 2.5
    place(y, unit(c), 0, 0.5)
    at = ch + 0.02
    place(y, sat(hp(white(0.02), 700) * env(0.02, 0.0002, 0.005), 4), at, 0.9)
    place(y, sat(drop(1.2, rng.uniform(190, 230), 34, 0.07) * env(1.2, 0.002, 0.3), 2.4), at, 1.0)
    L = d - at
    jet = sweep(pink(L), lambda t: 300 + 6500 * np.exp(-t / 0.16)) * env(L, 0.004, 0.36, 0.1) * lfo(L, 45, 0.7)
    place(y, unit(wave_comb(jet, rng.uniform(1.6, 2.6), 9, 0.75)), at, 0.9)
    place(y, unit(lp(brown(L), 240) * env(L, 0.01, 0.45)), at, 0.6)
    out = st(sat(y, 2.0), 0.7)
    a = arcs(1.0, 260); a *= env(1.0, 0.005, 0.3)[:, None]; place(out[:, 0], a[:, 0], at, 0.8); place(out[:, 1], a[:, 1], at, 0.8)
    return master(reverb(out, 1.9, 0.34, 5200), 0.95, 1.8, 0.45, 0.15)


def ion_tsunami():
    """主砲：電弧聚集的蓄能 → 真空般的一瞬寂靜 → 能量海嘯傾瀉。"""
    ch = 0.85; gap = 0.09; rel = 2.6; d = ch + gap + rel
    y = np.zeros((N(d), 2))
    ramp = np.linspace(0, 1, N(ch))
    rise = sweep(pink(ch), lambda t: 90 * (60 ** (t / ch)), q=2.2) * ramp ** 2 * lfo(ch, 30, 0.6)
    low = drop(ch, 28, 95, -10) if False else np.sin(2 * np.pi * np.cumsum(28 + 70 * ramp ** 2) / SR) * ramp ** 1.6 * lfo(ch, 11, 0.5)
    y[:N(ch)] += st(unit(rise) * 0.7 + low * 0.45, 0.8)
    a = arcs(ch, 520) * ramp[:, None] ** 1.5; y[:N(ch)] += unit(a) * 0.55
    at = ch + gap; z = np.zeros(N(rel))
    place(z, sat(hp(white(0.03), 500) * env(0.03, 0.0002, 0.008), 5), 0, 1.0)
    place(z, sat(drop(2.2, 150, 26, 0.16) * env(2.2, 0.002, 0.8), 2.6), 0, 1.0)
    body = []
    for c in range(2):                                                                 # 左右各自的浪潮
        j = sweep(pink(rel), lambda t: 500 + 7500 * np.exp(-t / 0.55) + 900 * np.sin(t * 7.3 + c * 2) * np.exp(-t / 0.9) + 900 * np.exp(-t / 1.4))
        j = wave_comb(wave_comb(j, rng.uniform(2.5, 4.0), 4.5, 0.85), rng.uniform(0.7, 1.3), 11, 0.6)
        rr_ = sweep(brown(rel), lambda t: 130 + 330 * np.exp(-t / 1.2))
        j = unit(j) * lfo(rel, 26, 0.65) + unit(rr_) * 0.85 * lfo(rel, 8, 0.7)
        body.append(j * env(rel, 0.012, 0.55, 1.15))
    r = np.stack(body, 1) * 0.8 + z[:, None]
    a2 = arcs(rel, 200); a2 = a2 * env(rel, 0.01, 0.7, 0.9)[:, None]; r[:len(a2)] += unit(a2)[:len(r)] * 0.4
    y[N(at):N(at) + len(r)] += sat(r, 2.2)[:len(y) - N(at)] * 1.25
    return master(reverb(y, 2.8, 0.34, 6000), 0.97, 1.9, 0.4, 0.35)


def lance():
    """鐵墓光矛：深淵般的低吼（BRAAM）＋撕裂空間的轟鳴。"""
    d = 6.5; t = T(d); sw = np.clip(t / 2.6, 0, 1) ** 1.7 * np.exp(-np.clip(t - 3.0, 0, None) / 1.3)
    ex = sat(pink(d) * lfo(d, 34, 0.9), 2.0)
    horn = modal(ex, [41, 55.2, 61.7, 82.9, 110.4, 123.1, 165.8, 207], [0.09] * 8, [1, .8, .7, .6, .45, .4, .25, .18])
    horn = sweep(unit(horn), lambda s: 160 + 2400 * min(1, s / 3.0) ** 2)
    air = sweep(white(d), lambda s: 400 + 5000 * min(1, s / 3.0), q=1.4) * lfo(d, 14, 0.6)
    y = unit(wave_comb(sat(unit(horn) * 2, 2.5), 5.5, 1.5, 0.7)) * sw + unit(air) * sw * 0.3 + np.sin(2 * np.pi * np.cumsum(24 + 12 * np.clip(t / 4, 0, 1)) / SR) * sw * 0.55
    place(y, sat(drop(2.5, 120, 24, 0.2) * env(2.5, 0.003, 0.8), 2.5), 2.6, 0.8)
    return master(reverb(st(y, 0.8), 4.2, 0.44, 3400, 0.04), 0.96, 1.8, 0.4, 0.8)


# ───────────────────────── 飛彈、穿梭、引擎低鳴 ─────────────────────────
def missile(i):
    """冷發射（管口悶爆＋金屬筒身共鳴）→ 點火 → 撕裂空氣的噴流遠去。"""
    d = 2.7; y = np.zeros(N(d))
    place(y, sat(drop(0.5, 170, 48, 0.04) * env(0.5, 0.001, 0.1), 2.5), 0, 0.9)
    place(y, unit(bp(white(0.12), 120, 1600) * env(0.12, 0.001, 0.03)), 0, 0.6)
    place(y, metal(0.9, rng.uniform(150, 230), 10, 0.22), 0.005, 0.28)
    place(y, unit(sweep(white(0.3), lambda t: 500 + 5000 * t, q=1.5) * env(0.3, 0.12, 0.08)), 0.05, 0.3)    # 出管的氣流
    ig = rng.uniform(0.30, 0.38); L = d - ig
    place(y, sat(hp(white(0.015), 1000) * env(0.015, 0.0002, 0.004), 4), ig, 0.8)
    place(y, drop(0.8, 110, 34, 0.07) * env(0.8, 0.002, 0.22), ig, 0.8)
    crk = 1 + 1.6 * np.abs(lp(white(L), 120)) / 0.07
    jet = sweep(pink(L), lambda t: 280 + 5200 * np.exp(-t / 0.75)) * env(L, 0.03, 0.62, 0.15) * lfo(L, 22, 0.55) * np.clip(crk, 0.6, 2.4)
    place(y, unit(sat(unit(jet) * 2.2, 2.0)), ig, 0.95)
    place(y, unit(lp(brown(L), 300) * env(L, 0.08, 0.7) * lfo(L, 9, 0.6)), ig, 0.7)
    out = st(y, 0.5)
    g = grains(1.2, 180, 40, (2500, 9000), (0.001, 0.006), 0.5); place(out[:, 0], g[:, 0], ig, 0.18); place(out[:, 1], g[:, 1], ig, 0.18)
    return master(reverb(out, 1.6, 0.28, 4200), 0.93, 1.7, 0.4, 0.3)


def flyby(i):
    """艦艇／戰機掠過：引擎低鳴隨都卜勒下滑＋氣流般的呼嘯，從左掃到右。"""
    d = 2.6; t = T(d); tc = rng.uniform(1.0, 1.2)
    near = np.exp(-((t - tc) / 0.34) ** 2) + 0.35 * np.exp(-((t - tc) / 0.9) ** 2)
    dop = 1.0 - 0.34 * np.tanh((t - tc) * 4.0)
    ex = pink(d) * lfo(d, 40, 0.5)
    eng = np.zeros(N(d))
    for base, a in ((62, 1.0), (97, 0.75), (151, 0.5), (233, 0.3)):                    # 共振峰跟著都卜勒移動
        eng += a * unit(sweep(ex, lambda s: base * np.interp(s, t, dop), q=6))
    air = unit(sweep(white(d), lambda s: 350 + 3200 * np.exp(-((s - tc) / 0.3) ** 2), q=1.2))
    rum = unit(lp(brown(d), 160))
    y = sat((unit(eng) * 0.9 + air * 0.55 + rum * 0.7) * near, 1.7)
    pan = 0.5 + 0.42 * np.tanh((t - tc) * 3.0); pan = pan if i % 2 else 1 - pan
    out = np.stack([y * np.cos(pan * np.pi / 2), y * np.sin(pan * np.pi / 2)], 1) * 1.3
    return master(reverb(out, 1.4, 0.24, 3600), 0.9, 1.6, 0.3, 0.3)


def hum_capital():
    """大艦航行的低鳴（無縫循環）：低頻轟鳴＋反應爐緩慢脈動＋偶爾的艦體吱嘎。"""
    d = 10.0; xf = 2.0; L = d + xf; t = T(L)
    r = unit(lp(brown(L), 130, 3)) * lfo(L, 1.3, 0.3)
    ex = pink(L)
    res = unit(modal(ex, [34.5, 41.7, 57.9, 72.3, 101], [0.5, 0.6, 0.4, 0.35, 0.25], [1, .8, .7, .45, .25])) * lfo(L, 0.7, 0.35)
    turb = unit(sweep(white(L), lambda s: 620 + 130 * np.sin(2 * np.pi * s / d), q=9)) * 0.05 * lfo(L, 2.5, 0.5)
    pulse = 1 + 0.16 * np.sin(2 * np.pi * t * 0.8)
    y = (r * 0.8 + res * 0.75) * pulse + turb
    creak = sweep(metal(L, 180, 12, 0.6, exc=grains(L, 1.6, 1.6, (100, 900), (0.01, 0.05), 99)[:, 0]), lambda s: 900) * 0.10
    y = st(y + creak, 0.35, 17)
    a = np.linspace(0, 1, N(xf))[:, None]; body = y[:N(d)].copy()
    body[:N(xf)] = body[:N(xf)] * np.sin(a * np.pi / 2) + y[N(d):N(d) + N(xf)] * np.cos(a * np.pi / 2)
    body = np.stack([hp(np.tile(body[:, c], 3), 24)[len(body):2 * len(body)] for c in range(2)], 1)
    body = sat(body / (np.max(np.abs(body)) + 1e-9), 1.4) * 0.8
    return np.concatenate([body, body[:N(0.4)]])                     # 尾端重複開頭 0.4 秒：遊戲端在 0.2～10.2 秒之間循環，避開 mp3 的首尾空白


def afterburner():
    d = 2.0; y = sweep(pink(d), lambda t: 200 + 4200 * np.exp(-((t - 0.35) / 0.45) ** 2) + 500) * env(d, 0.18, 0.6, 0.3) * lfo(d, 28, 0.6)
    y = unit(y) + unit(lp(brown(d), 220) * env(d, 0.1, 0.8)) * 0.9 + sat(drop(d, 90, 36, 0.3) * env(d, 0.05, 0.4), 2) * 0.5
    return master(reverb(st(sat(y, 1.6), 0.6), 1.3, 0.24, 4000), 0.88, 1.6, 0.35, 0.3)


def respawn():
    d = 2.2; t = T(d); r = np.clip(t / 1.5, 0, 1)
    y = unit(sweep(pink(d), lambda s: 120 + 4500 * min(1, s / 1.5) ** 2, q=1.8)) * r ** 1.5 * np.exp(-np.clip(t - 1.55, 0, None) / 0.15)
    place(y, sat(drop(0.9, 110, 32, 0.09) * env(0.9, 0.002, 0.25), 2), 1.55, 1.0)
    return master(reverb(st(y, 0.7), 2.0, 0.36, 4500), 0.85, 1.5, 0.3, 0.4)


# ───────────────────────── 雷射、受擊 ─────────────────────────
def disperse(x, n, a):
    for _ in range(n): x = sg.lfilter([a, 1], [1, a], x)
    return x


def blaster(i, enemy=False):
    """色散脈衝（像敲擊鋼索的「咻」）＋下墜重擊，不含任何固定音高。"""
    d = 0.55; imp = np.zeros(N(d)); L = N(0.004)
    imp[:L] = rng.standard_normal(L) * np.hanning(L)
    z = disperse(imp, int(rng.uniform(150, 200)) if not enemy else int(rng.uniform(230, 290)), -rng.uniform(0.60, 0.66))
    z = unit(bp(z, 220 if enemy else 420, 4200 if enemy else 9000)) * env(d, 0.001, 0.10 if enemy else 0.075)
    y = z * 1.0 + sat(drop(d, 320 if enemy else 420, 52, 0.03) * env(d, 0.001, 0.07), 2.2) * 0.34
    place(y, hp(white(0.012), 2500) * env(0.012, 0.0002, 0.003), 0, 0.9)
    if enemy:
        y += unit(bp(white(d), 250, 1800) * lfo(d, 110, 1.0)) * env(d, 0.002, 0.07) * 0.4
    return master(reverb(st(sat(y, 2.0), 0.5, 7), 0.8, 0.24, 6000, 0.008), 0.86, 1.7, 0.3, 0.1)


def hit_hull(i):
    d = 1.0; y = np.zeros(N(d))
    place(y, metal(d, rng.uniform(320, 520), 22, 0.3), 0, 0.85)
    place(y, sat(drop(0.35, 190, 46, 0.03) * env(0.35, 0.001, 0.07), 2.6), 0, 0.6)
    place(y, sat(hp(white(0.02), 800) * env(0.02, 0.0002, 0.005), 4), 0, 0.8)
    out = st(y, 0.4); g = grains(0.6, 120, 15, (2500, 9000), (0.001, 0.008), 0.35); out[:len(g)] += unit(g) * 0.3
    return master(reverb(out, 0.7, 0.24, 4500), 0.92, 1.9, 0.35, 0.1)


def shield_hit(i):
    d = 1.5; t = T(d); y = np.zeros(N(d))
    place(y, sat(drop(0.8, 140, 38, 0.06) * env(0.8, 0.002, 0.18), 2.2), 0, 1.0)
    sh = sweep(pink(d), lambda s: 180 + 2600 * np.exp(-s / 0.09) + 300 * np.exp(-s / 0.5))
    sh = wave_comb(sh, rng.uniform(5, 8), 16, 0.8) * env(d, 0.003, 0.3) * lfo(d, 30, 0.7)
    out = st(y + unit(sh) * 0.8, 0.8); a = arcs(0.5, 350); out[:len(a)] += unit(a) * 0.25 * env(0.5, 0.002, 0.12)[:, None]
    return master(reverb(out, 1.3, 0.32, 3000), 0.9, 1.6, 0.35, 0.2)


# ───────────────────────── 介面音 ─────────────────────────
def hit_tick():
    y = bp(white(0.09), 2500, 7500) * env(0.09, 0.0003, 0.007) + metal(0.09, 1700, 5, 0.02) * 0.35
    return master(y, 0.7, 1.3, 0.0, 0.01)


def kill_confirm():
    y = np.zeros(N(0.6)); place(y, sat(drop(0.25, 220, 60, 0.02) * env(0.25, 0.001, 0.05), 2), 0, 1.0)
    for at, f in ((0.03, 1150), (0.12, 1720)):
        place(y, metal(0.35, f, 4, 0.09), at, 0.4)
    return master(reverb(st(y, 0.3), 0.5, 0.18, 6000), 0.82, 1.3, 0.0, 0.05)


def lock_tick():
    y = bp(white(0.12), 1200, 3800) * env(0.12, 0.0005, 0.008) + metal(0.12, 900, 5, 0.03) * 0.5
    return master(reverb(st(y), 0.3, 0.14, 5000), 0.55, 1.2, 0.0, 0.02)


def lock_acquired():
    y = np.zeros(N(0.5))
    for k, f in enumerate((820, 1230)):
        place(y, metal(0.3, f, 5, 0.07) * 0.8 + np.sin(2 * np.pi * f * T(0.3)) * env(0.3, 0.002, 0.035) * 0.4, k * 0.11)
    return master(reverb(st(y, 0.3), 0.45, 0.18, 5000), 0.55, 1.2, 0.0, 0.05)


def alarm():
    d = 1.3; y = np.zeros(N(d))
    for k in range(3):
        L = 0.36; ex = sat(pink(L) * 3, 2)
        f = 520 if k % 2 == 0 else 392
        tone = unit(modal(ex, [f, f * 1.503, f * 2.01], [0.05, 0.04, 0.03], [1, .5, .3])) * env(L, 0.012, 0.05, 0.22)
        place(y, tone, k * 0.4)
    return master(reverb(st(y, 0.4), 0.7, 0.22, 4000), 0.65, 1.6, 0.2, 0.1)


# ───────────────────────── 座艙、機庫、彈射（v3 build 39） ─────────────────────────
def loopify(y, d, xf):
    """把長 d+xf 的聲音做成 d 秒無縫循環，尾端再重複開頭 0.4 秒（遊戲端循環 0.2～d+0.2，避開 mp3 首尾空白）。"""
    y = st(y); a = np.linspace(0, 1, N(xf))[:, None]; b = y[:N(d)].copy(); b[:N(xf)] = b[:N(xf)] * np.sin(a * np.pi / 2) + y[N(d):N(d) + N(xf)] * np.cos(a * np.pi / 2)
    b = np.stack([hp(np.tile(b[:, c], 3), 40)[len(b):2 * len(b)] for c in range(2)], 1); b = sat(b / (np.max(np.abs(b)) + 1e-9), 1.3) * 0.8
    return np.concatenate([b, b[:N(0.4)]])
def knock(d, base, tau=0.12, body=0.5, click=0.6):
    """短促的機械敲擊：金屬共振＋悶身體＋觸點"""
    y = metal(d, base, 14, tau) * 0.7; place(y, unit(lp(brown(0.12), 420) * env(0.12, 0.001, 0.03)), 0, body); place(y, unit(hp(white(0.006), 1800) * env(0.006, 0.0002, 0.0015)), 0, click); return y
def servo(d, f0, f1, q=14):
    """伺服馬達：窄帶噪聲跟著轉速走，加齒輪顆粒"""
    c = lambda t: f0 + (f1 - f0) * np.sin(np.pi * min(1, t / d)) ** 0.6; y = unit(sweep(pink(d), c, q=q)) + 0.4 * unit(sweep(pink(d), lambda t: c(t) * 2.03, q=q)) + 0.25 * unit(sweep(white(d), lambda t: c(t) * 5.1, q=6))
    return y * env(d, 0.05, 0.12, max(0.01, d - 0.2)) * lfo(d, 40, 0.25)
def steam(d, f=5200):
    y = unit(sweep(white(d), lambda t: f * (0.55 + 0.45 * np.exp(-t / 0.2)), q=0.9)) * env(d, 0.012, d * 0.28, d * 0.12) * lfo(d, 30, 0.3); return y
def s_clamp():
    d = 1.6; y = np.zeros(N(d)); place(y, servo(0.35, 300, 900), 0, 0.35); place(y, knock(0.9, 95, 0.35, 1.0, 0.8), 0.34, 1.0); place(y, knock(0.7, 210, 0.22, 0.4, 0.9), 0.41, 0.7); place(y, sat(drop(0.4, 120, 48, 0.05) * env(0.4, 0.002, 0.10), 2), 0.34, 0.6); place(y, steam(0.7), 0.5, 0.22)
    return master(reverb(st(y, 0.5), 1.8, 0.34, 3600), 0.92, 1.8, 0.35, 0.3)
def s_blastdoor():
    d = 4.2; y = np.zeros(N(d)); place(y, knock(0.8, 70, 0.4, 1.0, 0.7), 0, 0.9); place(y, steam(1.1, 4200), 0.05, 0.4); g = unit(lp(brown(2.7), 260)) * lfo(2.7, 9, 0.5) * env(2.7, 0.25, 0.25, 2.1); place(y, g, 0.35, 0.55); place(y, servo(2.7, 140, 330, 7), 0.35, 0.35)
    scr = sweep(metal(2.7, 240, 16, 0.5, exc=grains(2.7, 90, 60, (200, 2200), (0.004, 0.02), 99)[:, 0]), lambda t: 1500); place(y, unit(scr) * env(2.7, 0.3, 0.3, 2.0), 0.35, 0.28); place(y, knock(0.9, 60, 0.5, 1.2, 0.5), 3.0, 1.0)
    return master(reverb(st(y, 0.6), 2.6, 0.40, 3200), 0.9, 1.7, 0.35, 0.5)
def s_lift():
    d = 5.0; y = servo(4.3, 120, 260, 9) * 0.6 + 0; y = np.concatenate([y, np.zeros(N(d) - len(y))]); place(y, unit(lp(brown(4.3), 180)) * env(4.3, 0.4, 0.3, 3.5) * lfo(4.3, 6, 0.3), 0, 0.5); [place(y, knock(0.3, rng.uniform(150, 260), 0.08, 0.5, 0.4), t, 0.14) for t in np.arange(0.4, 4.1, 0.41)]; place(y, knock(0.6, 110, 0.2), 0, 0.5)
    return master(reverb(st(y, 0.5), 2.0, 0.34, 3000), 0.8, 1.5, 0.3, 0.4)
def s_charge():
    d = 1.9; t = T(d); r = np.clip(t / 1.7, 0, 1); y = unit(sweep(pink(d), lambda s: 160 * (18 ** min(1, s / 1.7)), q=5)) * r ** 0.8 + 0.5 * unit(sweep(pink(d), lambda s: 330 * (15 ** min(1, s / 1.7)), q=9)) * r ** 1.4; g = grains(d, 20, 420, (2500, 9000), (0.001, 0.006), 99)[:, 0] * r ** 2
    y = y * (1 + 0.4 * np.sin(2 * np.pi * np.cumsum(10 + 46 * r ** 2) / SR)) + unit(g) * 0.5 + unit(lp(brown(d), 160)) * r * 0.5; y *= np.minimum(1, (d - t) / 0.05)
    return master(reverb(st(y, 0.6), 1.2, 0.26, 5000), 0.85, 1.5, 0.2, 0.05)
def s_catapult():
    d = 3.8; t = T(d); y = np.zeros(N(d)); place(y, sat(drop(0.8, 170, 40, 0.07) * env(0.8, 0.002, 0.22), 2.4), 0, 0.9); place(y, knock(0.6, 130, 0.2, 0.8, 1.0), 0, 0.8)
    ro = unit(sweep(pink(d), lambda s: 420 + 2600 * min(1, s / 3) ** 1.3)) * env(d, 0.06, 0.25, 2.85) * lfo(d, 22, 0.45); wh = unit(sweep(pink(d), lambda s: 190 * (9.5 ** min(1, s / 3)), q=11)) * env(d, 0.15, 0.12, 2.85); tk = np.zeros(N(d)); p = 0.0
    while p < 3.0: place(tk, bp(white(0.012), 900, 5200) * env(0.012, 0.0003, 0.003), p, 1.0); p += 20.0 / max(12, 66.7 * p) * 0.5 if p > 0.25 else 0.12      # 經過軌道接縫：越來越密
    y += ro * 0.85 + wh * 0.42 + unit(tk) * 0.45 + unit(grains(d, 150, 380, (3000, 10000), (0.001, 0.007), 99)[:, 0]) * env(d, 0.1, 0.2, 2.8) * 0.4
    return master(reverb(st(y, 0.8), 1.6, 0.26, 4200), 0.95, 1.9, 0.4, 0.25)
def s_railout():
    d = 2.2; y = np.zeros(N(d)); place(y, unit(sweep(pink(1.4), lambda s: 5200 * np.exp(-s / 0.35) + 180)) * env(1.4, 0.004, 0.32), 0, 1.0); place(y, sat(drop(0.7, 170, 52, 0.05) * env(0.7, 0.002, 0.10), 2.0), 0, 0.42); place(y, steam(1.2, 6500), 0.02, 0.7); place(y, metal(1.2, 180, 18, 0.35), 0, 0.35)
    return master(reverb(st(y, 0.9), 2.4, 0.34, 3600), 0.92, 1.8, 0.3, 0.5)
def s_steam(i):
    return master(reverb(st(steam(1.3 + 0.3 * i, 4300 + 900 * i), 0.6), 1.2, 0.24, 6000), 0.6, 1.2, 0.1, 0.3)
def s_boot():
    d = 3.4; y = np.zeros(N(d)); place(y, knock(0.25, 620, 0.05, 0.3, 1.0), 0, 0.7); t = T(3.0); h = unit(sweep(pink(3.0), lambda s: 90 + 260 * min(1, s / 1.6), q=6)) * np.clip(t / 1.2, 0, 1) * env(3.0, 0.2, 0.5, 1.9); place(y, h, 0.15, 0.5); place(y, unit(sweep(white(3.0), lambda s: 1800 + 3800 * min(1, s / 1.5), q=8)) * np.clip(t / 1.4, 0, 1) * env(3.0, 0.2, 0.5, 1.9), 0.15, 0.16)
    for k, at in enumerate((0.75, 0.92, 1.02, 1.35, 1.62, 1.7, 2.1)): place(y, knock(0.12, rng.uniform(900, 1700), 0.02, 0.1, 0.8), at, 0.25)
    for k, f in enumerate((660, 990, 1320)): place(y, metal(0.3, f, 4, 0.06) * 0.7 + np.sin(2 * np.pi * f * T(0.3)) * env(0.3, 0.003, 0.05) * 0.3, 2.35 + k * 0.10, 0.28)
    return master(reverb(st(y, 0.4), 0.5, 0.16, 5000), 0.7, 1.3, 0.2, 0.3)
def s_switch(i):
    y = np.zeros(N(0.22)); place(y, knock(0.16, 780 + 260 * i, 0.018, 0.35, 1.0), 0, 0.9); place(y, knock(0.10, 1500 + 300 * i, 0.010, 0.1, 0.7), 0.028 + 0.006 * i, 0.5); return master(reverb(st(y, 0.2), 0.22, 0.12, 6000), 0.6, 1.3, 0.0, 0.03)
def s_step(i):
    d = 0.55; y = np.zeros(N(d)); place(y, knock(0.4, 105 + 14 * i, 0.10, 1.1, 0.35), 0, 0.9); place(y, unit(bp(white(0.06), 300, 2400) * env(0.06, 0.002, 0.015)), 0.004, 0.35); place(y, knock(0.3, 240 + 22 * i, 0.07, 0.5, 0.5), 0.075 + 0.006 * i, 0.38)
    return master(reverb(st(y, 0.3), 1.1, 0.22, 3400), 0.7, 1.5, 0.15, 0.1)
def s_harness():
    d = 1.1; y = np.zeros(N(d)); [place(y, knock(0.2, f, 0.03, 0.2, 1.0), a, g) for f, a, g in ((1300, 0, .7), (900, .06, .8), (2100, .34, .4))]; place(y, unit(bp(white(0.6), 700, 5200)) * env(0.6, 0.08, 0.12, 0.2) * lfo(0.6, 26, 0.7), 0.12, 0.28); return master(reverb(st(y, 0.4), 0.35, 0.14, 5500), 0.6, 1.3, 0.1, 0.1)
def s_canopy():
    d = 2.6; y = np.zeros(N(d)); place(y, knock(0.4, 260, 0.1, 0.7, 0.9), 0, 0.8); place(y, steam(0.8, 5600), 0.04, 0.45); place(y, servo(1.9, 210, 460, 10), 0.25, 0.5); place(y, knock(0.5, 170, 0.18, 0.9, 0.7), 2.05, 0.8); return master(reverb(st(y, 0.5), 1.1, 0.24, 4500), 0.75, 1.5, 0.2, 0.2)
def s_breath(i):
    d = 1.5; y = unit(sweep(pink(d), lambda s: (900 if i == 1 else 620) + 700 * np.sin(np.pi * min(1, s / 1.2)), q=1.3)) * np.sin(np.pi * np.clip(T(d) / (1.15 if i == 1 else 1.4), 0, 1)) ** 1.5; y += 0.35 * unit(bp(white(d), 2600, 6800)) * np.sin(np.pi * np.clip(T(d) / 1.1, 0, 1)) ** 2; return master(reverb(st(y, 0.2), 0.18, 0.10, 5000), 0.35, 1.1, 0.0, 0.1)
def s_decomp():
    d = 3.2; y = unit(sweep(pink(d), lambda s: 380 + 5200 * np.exp(-((s - 0.12) / 0.5) ** 2))) * env(d, 0.02, 0.8, 0.5) * lfo(d, 14, 0.5); place(y, unit(sweep(white(2.6), lambda s: 2400 * np.exp(-s / 1.1) + 500, q=7)) * env(2.6, 0.05, 0.8), 0.05, 0.35); out = st(y, 0.8); g = grains(1.6, 160, 20, (1800, 9000), (0.002, 0.012), 0.5); out[:len(g)] += unit(g) * 0.7; return master(reverb(out, 1.0, 0.2, 5000), 0.95, 1.9, 0.35, 0.4)
def s_crack():
    d = 0.9; g = grains(0.7, 380, 25, (2600, 11000), (0.0008, 0.006), 0.22); out = np.zeros((N(d), 2)); out[:len(g)] = unit(g); out += st(np.concatenate([unit(metal(0.5, 1900, 16, 0.08)), np.zeros(N(d) - N(0.5))]) * 0.4, 0.6); return master(reverb(out, 0.5, 0.16, 8000), 0.75, 1.6, 0.1, 0.1)
def s_dock():
    d = 2.6; y = np.zeros(N(d)); place(y, knock(0.8, 85, 0.3, 1.2, 0.8), 0, 1.0); place(y, servo(1.7, 520, 90, 6)[::-1], 0.05, 0.6); place(y, unit(sweep(pink(1.7), lambda s: 2800 * np.exp(-s / 0.6) + 200)) * env(1.7, 0.01, 0.5), 0.03, 0.6); place(y, knock(0.7, 120, 0.25, 0.9, 0.7), 1.75, 0.8); return master(reverb(st(y, 0.6), 2.0, 0.34, 3600), 0.9, 1.7, 0.3, 0.4)
def s_klaxon():
    d = 1.15; ex = sat(pink(0.62) * 3, 2); y = np.zeros(N(d)); f = 311; place(y, unit(modal(ex, [f, f * 1.26, f * 2.01, f * 3.02], [0.05, 0.045, 0.03, 0.02], [1, .8, .5, .3])) * env(0.62, 0.02, 0.05, 0.5), 0, 0.9); return master(reverb(st(y, 0.4), 2.2, 0.42, 2600), 0.55, 1.6, 0.2, 0.3)
def s_drone():
    d = 3.0; L = d + 0.8; y = unit(sweep(pink(L), lambda s: 470 + 40 * np.sin(2 * np.pi * s / d), q=12)) + 0.5 * unit(sweep(pink(L), lambda s: 960 + 70 * np.sin(2 * np.pi * s / d), q=12)) + 0.35 * unit(hp(white(L), 3200)) * lfo(L, 30, 0.4); return loopify(st(y * lfo(L, 18, 0.2), 0.5), d, 0.8)
def s_hangar_amb():
    d = 12.0; L = d + 2.0; y = unit(lp(brown(L), 210, 2)) * lfo(L, 0.8, 0.3) * 0.6 + unit(sweep(pink(L), lambda s: 320 + 60 * np.sin(2 * np.pi * s / d), q=4)) * 0.18 + unit(hp(pink(L), 2400)) * 0.05
    for t in np.arange(0.7, 13.2, 1.55): place(y, reverb(st(knock(0.5, rng.uniform(140, 620), 0.12, 0.5, 0.5)), 2.4, 0.7, 2600)[:, 0], t + rng.uniform(-.4, .4), rng.uniform(0.05, 0.16))
    [place(y, servo(1.4, rng.uniform(180, 320), rng.uniform(420, 700)), t, 0.07) for t in (2.2, 6.1, 9.7)]; return loopify(st(y, 0.6, 19), d, 2.0)
def s_tool():
    d = 1.4; y = np.zeros(N(d)); place(y, servo(0.9, 700, 1500, 9), 0, 0.5); [place(y, knock(0.12, 1100, 0.02, 0.1, 1.0), t, 0.3) for t in np.arange(0.9, 1.25, 0.045)]; return master(reverb(st(y, 0.4), 1.2, 0.26, 5000), 0.6, 1.4, 0.1, 0.1)

def s_eng_idle():
    d = 4.0; L = d + 1.0; y = unit(sweep(pink(L), lambda t: 128 + 5 * np.sin(2 * np.pi * t / d), q=7)) * .8 + unit(sweep(pink(L), lambda t: 262 + 9 * np.sin(2 * np.pi * t / d), q=10)) * .4 + unit(sweep(pink(L), lambda t: 1180 + 30 * np.sin(2 * np.pi * t / d), q=14)) * .12 + unit(lp(brown(L), 170)) * .35; return loopify(st(y * lfo(L, 5, .12), .4), d, 1.0)
def s_eng_thrust():
    d = 4.0; L = d + 1.0; y = unit(bp(pink(L), 150, 900, 1)) * lfo(L, 16, .3) + unit(sweep(pink(L), lambda t: 520 + 20 * np.sin(2 * np.pi * t / d), q=5)) * .5 + unit(hp(pink(L), 1500)) * lfo(L, 40, .3) * .22; return loopify(st(sat(y, 1.4), .55), d, 1.0)
def s_eng_ab():
    d = 4.0; L = d + 1.0; y = unit(bp(pink(L), 110, 1500, 1)) * lfo(L, 24, .5) + unit(sweep(pink(L), lambda t: 330, q=3)) * lfo(L, 9, .4) * .6 + unit(hp(white(L), 2200)) * lfo(L, 55, .5) * .30; return loopify(st(sat(y, 2.4), .7), d, 1.0)
def s_creak(i):
    d = 1.5; ex = grains(d, 26, 6, (90, 900), (.008, .04), .6)[:, 0]; y = unit(metal(d, 130 + 45 * i, 16, .5, exc=ex)) * env(d, .12, .5) + unit(sweep(metal(d, 420 + 90 * i, 10, .3, exc=ex), lambda t: 1600 - 600 * t)) * .3; return master(reverb(st(y, .5), .5, .16, 3500), .55, 1.6, .1, .3)
def s_near_miss(i):
    d = .7; c = .22; y = unit(sweep(white(d), lambda t: 900 + 5200 * np.exp(-((t - c) / .07) ** 2), q=1.6)) * np.exp(-np.abs(T(d) - c) / .055) + unit(sweep(pink(d), lambda t: 700 - 420 * np.tanh((t - c) / .05), q=8)) * np.exp(-np.abs(T(d) - c) / .09) * .7; return master(reverb(st(y, .5), .6, .16, 6000), .75, 1.6, .1, .1)
def s_ui(i):
    f = (740, 1180, 520)[i - 1]; d = .22; y = np.zeros(N(d)); place(y, knock(.1, f * 1.9, .012, .05, .5), 0, .5); place(y, metal(.18, f, 4, .05) * .6 + np.sin(2 * np.pi * f * T(.18)) * env(.18, .002, .035) * .35, .012, .7); return master(reverb(st(y, .3), .25, .12, 6500), .5, 1.2, 0, .03)


SOUNDS = {}
for _n, _f in (('eng_idle', s_eng_idle), ('eng_thrust', s_eng_thrust), ('eng_ab', s_eng_ab)): SOUNDS[_n] = _f
for _i in (1, 2): SOUNDS['creak_%d' % _i] = lambda i=_i: s_creak(i); SOUNDS['near_miss_%d' % _i] = lambda i=_i: s_near_miss(i)
for _i in (1, 2, 3): SOUNDS['ui_%d' % _i] = lambda i=_i: s_ui(i)
for _i in (1, 2, 3): SOUNDS['switch_%d' % _i] = lambda i=_i: s_switch(i)
for _i in (1, 2, 3, 4): SOUNDS['step_%d' % _i] = lambda i=_i: s_step(i)
for _i in (1, 2): SOUNDS['steam_%d' % _i] = lambda i=_i: s_steam(i); SOUNDS['breath_%d' % _i] = lambda i=_i: s_breath(i)
for _n, _f in (('clamp', s_clamp), ('blastdoor', s_blastdoor), ('lift', s_lift), ('charge', s_charge), ('catapult', s_catapult), ('railout', s_railout), ('boot', s_boot), ('harness', s_harness), ('canopy', s_canopy), ('decomp', s_decomp), ('glass_crack', s_crack),
               ('dock', s_dock), ('klaxon', s_klaxon), ('drone', s_drone), ('hangar_amb', s_hangar_amb), ('tool', s_tool)): SOUNDS[_n] = _f
CABIN_SOUNDS = list(SOUNDS)
for _i in range(1, 4):
    SOUNDS['blaster_%d' % _i] = lambda i=_i: blaster(i)
    SOUNDS['cannon_%d' % _i] = lambda i=_i: ion_cannon(i)
    SOUNDS['hit_hull_%d' % _i] = lambda i=_i: hit_hull(i)
    SOUNDS['missile_launch_%d' % _i] = lambda i=_i: missile(i)
for _i in range(1, 11):
    for _k in ('small', 'med', 'big'):
        SOUNDS['explosion_%s_%d' % (_k, _i)] = lambda k=_k, i=_i: explosion(k, i)
for _i in range(1, 3):
    SOUNDS['enemy_blaster_%d' % _i] = lambda i=_i: blaster(i, True)
    SOUNDS['shield_hit_%d' % _i] = lambda i=_i: shield_hit(i)
    SOUNDS['flyby_%d' % _i] = lambda i=_i: flyby(i)
for _n, _f in (('beam_fire', ion_tsunami), ('capital_death', capital_death), ('lance', lance), ('hum_capital', hum_capital), ('afterburner', afterburner), ('respawn', respawn),
               ('hit_tick', hit_tick), ('kill_confirm', kill_confirm), ('lock_tick', lock_tick), ('lock_acquired', lock_acquired), ('alarm', alarm)):
    SOUNDS[_n] = _f


def main():
    global rng
    ap = argparse.ArgumentParser(); ap.add_argument('--out', required=True); ap.add_argument('names', nargs='*'); a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    mp = os.path.join(a.out, 'manifest.json')
    manifest = json.load(open(mp)) if a.names and os.path.exists(mp) else {}
    if a.names == ['cabin']: a.names = CABIN_SOUNDS
    for name in (a.names or list(SOUNDS)):
        rng = np.random.default_rng(abs(hash_name(name)))          # 每個聲音固定種子：重建某一個不影響其他
        x = SOUNDS[name]()
        assert np.all(np.isfinite(x)), name
        tmp = os.path.join(a.out, name + '.wav')
        with wave.open(tmp, 'wb') as w:
            w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', tmp, '-codec:a', 'libmp3lame', '-q:a', '4', os.path.join(a.out, name + '.mp3')], check=True)
        os.remove(tmp)
        manifest[name] = round(len(x) / SR, 2)
        print('%-20s %5.2fs rms %.3f' % (name, len(x) / SR, np.sqrt(np.mean(x ** 2))))
    json.dump(manifest, open(mp, 'w'), indent=1, sort_keys=True)


def hash_name(s):
    h = 2166136261
    for c in s.encode():
        h = ((h ^ c) * 16777619) % (2 ** 32)
    return h


if __name__ == '__main__':
    main()
