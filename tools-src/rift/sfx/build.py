"""陸戰音效（CC0 真實錄音分層混音，取代原本程式合成的版本）。
素材：Freesound 的 CC0 錄音（FSD50K 資料集，逐段授權標示），編號在 picks.json；原始檔不提交，用 fetch.py 重新下載。
用法：python build.py <原始 wav 夾> <輸出夾> [只做哪幾個,逗號分隔]
做法與電影音效相同：每個聲音＝起音（清脆）＋主體（重量）＋低頻（震動）＋尾巴（空間），每個變化版換不同錄音與音高。"""
import json, os, subprocess, sys, tempfile, zlib, numpy as np, soundfile as sf, scipy.signal as sg
SR = 44100; HERE = os.path.dirname(os.path.abspath(__file__)); W, OUT = sys.argv[1], sys.argv[2]; PK = json.load(open(HERE + '/picks.json')); rng = None; USED = {}
NAME = ''
def bp(y, a=None, b=None, o=2):
    if a: y = sg.sosfilt(sg.butter(o, a, 'high', fs=SR, output='sos'), y)
    if b: y = sg.sosfilt(sg.butter(o, min(b, 21000), 'low', fs=SR, output='sos'), y)
    return y
_raw = {}
def raw(i):
    if i not in _raw: y, sr = sf.read(f'{W}/{i}.wav', dtype='float64'); y = y if y.ndim == 1 else y.mean(1); _raw[i] = bp(y if sr == SR else sg.resample_poly(y, SR, sr), 28)
    return _raw[i]
def env(y, ms=5): n = int(SR * ms / 1000); return np.sqrt(np.convolve(y ** 2, np.ones(n) / n, 'same') + 1e-12)
def cut(role, k, L, pitch=1., pre=.004, strong=True):
    """從錄音裡切出最強的那一下：起音前 4 毫秒到尾巴；底噪用擴展器壓掉"""
    P = PK[role]; i = P[(k + zlib.crc32((NAME + role).encode())) % len(P)]; USED.setdefault(NAME, set()).add(i); y = raw(i); e = env(y)
    o = int(np.argmax(e)) if strong else int(np.argmax(e > e.max() * .25)); th = e[o] * .12; a = o
    while a > 0 and e[a] > th and o - a < SR * .12: a -= 1
    a = max(0, a - int(pre * SR)); y = y[a:a + int(L * pitch * SR) + 64].copy()
    if abs(pitch - 1) > .004: y = np.interp(np.arange(0, len(y) - 1, pitch), np.arange(len(y)), bp(y, None, 20000 / max(1, pitch)))
    y = y[:int(L * SR)]; e = env(y, 12); fl = np.percentile(env(raw(i), 30), 10); y *= np.clip((e / (fl * 2.2 + 1e-9)) ** 1.5, 0, 1); f = min(len(y) // 2, int(SR * .02 + .25 * len(y))); y[-f:] *= np.linspace(1, 0, f) ** 1.5; y[:64] *= np.linspace(0, 1, 64); return y / (np.abs(y).max() + 1e-9)
def sub(L, f0, f1, c=9.): t = np.arange(int(L * SR)) / SR; f = f1 + (f0 - f1) * np.exp(-t * 18); return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * c) * np.minimum(1, t / .003)   # 低頻震動：喇叭與耳機的「重量」
def swell(y, p=2.): return y * np.linspace(0, 1, len(y)) ** p
def sat(y, k): return np.tanh(y * k) / np.tanh(k)
def decay(y, c): return y * np.exp(-np.arange(len(y)) / SR * c)
def mix(*L):
    n = max(len(y) + int(d * SR) for y, g, d in L); o = np.zeros(n)
    for y, g, d in L: a = int(d * SR); o[a:a + len(y)] += y * g
    return o
def space(y, wet=.25, T=1.1, dark=3800, st=False):
    """戶外空間：幾道地形反射＋漸暗的散射尾巴；st＝左右各用不同的反射，聽起來更寬"""
    def one(s):
        r = np.random.default_rng(s); n = int(T * SR); t = np.arange(n) / SR; ir = r.standard_normal(n) * np.exp(-t * 6.9 / T) * np.minimum(1, t / .03); ir = bp(ir, 120, dark); ir /= np.sqrt((ir ** 2).sum())
        for _ in range(5): q = int(r.uniform(.03, .22) * SR); ir[q] += r.uniform(.15, .5) * r.choice((-1, 1)) * np.exp(-q / SR * 6)
        z = sg.fftconvolve(y, ir); return z * wet * (np.abs(y).max() / (np.abs(z).max() + 1e-9))
    d = np.concatenate([y, np.zeros(int(T * SR) - 1)])
    return np.stack([d + one(1), d + one(2)], 1) if st else d + one(1)
def rp(a=.06): return 1 + rng.uniform(-a, a)
def punch(k, big):
    s = .72 if big else .95; L = 1.1 if big else .45
    return mix((sat(cut('thud', k, L, s * rp()), 2.2), 1., 0), (cut('metal_hit', k, L * .8, s * .85 * rp()), .55 if big else .45, .002), (cut('crunch', k, .35, .85 * rp()), .6, .006), (sub(.5 if big else .28, 120, 38 if big else 48, 6 if big else 12), .9, 0), (hi(cut('crunch', k + 2, .28, 1.05 * rp()), 1000), .85, .001), (hi(cut('metal_hit', k + 1, .2, 1.3), 1800), .4, 0), *(((cut('boom_s', k, 1.3, .8 * rp()), .75, .004), (cut('debris', k, 1.2, 1.), .25, .12)) if big else ()))
def hi(y, a): y = bp(y, a); return y / (np.abs(y).max() + 1e-9)   # 高通後重新拉滿，不然剩下的高頻小到聽不見
def crack(k): return mix((hi(cut('gun_heavy', k + 1, .30, 1.2 * rp()), 1100), .9, 0), (hi(cut('crunch', k, .40, .9 * rp()), 1400), .6, .008), (hi(cut('debris', k + 1, .9, 1.15), 1600), .35, .05))   # 中高頻的「裂」（R60）：小喇叭也聽得到爆炸的邊
def boomx(k, size):
    if size == 0: return mix((cut('boom_s', k, 1.3, 1.05 * rp()), 1, 0), (cut('gun_heavy', k, .3, .8), .35, 0), (cut('debris', k, 1., 1.1), .22, .10), (sub(.4, 110, 42, 8), .6, 0), (crack(k), .55, 0))
    if size == 1: return mix((cut('boom_s', k, 1.8, .85 * rp()), .9, 0), (cut('boom_l', k, 2.6, 1. * rp()), .8, .004), (cut('debris', k, 1.5, .95), .28, .18), (sub(.8, 95, 34, 5), .8, 0), (crack(k), .75, 0))
    return mix((cut('boom_l', k, 4., .82 * rp()), 1, 0), (cut('cannon', k, 2., .8 * rp()), .75, .003), (cut('boom_far', k, 3.5, .8), .5, .12), (cut('debris', k, 2.2, .85), .3, .3), (sub(1.5, 85, 27, 3), 1., 0), (crack(k), .95, 0), (crack(k + 3), .4, .16))
def beast(k, L, p): return mix((cut('creature', k, L, p * rp()), 1, 0), (cut('creature', k + 3, L * .9, p * .72 * rp()), .6, .02), (cut('insect', k, L, .8), .18, 0))
def loop(y, s=3.): n = int(s * SR); w = np.linspace(0, 1, n); o = y[:-n].copy(); o[:n] = o[:n] * np.sqrt(w) + y[-n:] * np.sqrt(1 - w); return o
def long_(role, k, L):   # 長環境音：不夠長就交疊接起來
    P = PK[role]; i = P[k % len(P)]; USED.setdefault(NAME, set()).add(i); y = raw(i); y = y / (env(y, 200).max() + 1e-9); o = np.zeros(int(L * SR)); f = int(min(1.5 * SR, len(y) * .3)); w = np.ones(len(y)); w[:f] = np.sqrt(np.linspace(0, 1, f)); w[-f:] = np.sqrt(np.linspace(1, 0, f)); a = 0
    while a < len(o): n = min(len(y), len(o) - a); o[a:a + n] += (y * w)[:n]; a += len(y) - f
    return o
# 名稱: (變化數, 響度, 立體聲, 做法)。響度＝最響 60 毫秒的 RMS（dBFS）
S = {
 'rift_shot': (5, -13, 1, lambda k: space(mix((sat(cut('gun_heavy', k, .30, 1.12 * rp(.03)), 1.8), 1, 0), (cut('thud', k, .18, 1.1), .5, 0), (bp(cut('jet', k, .25, 1.5), 900), .28, .01), (cut('click', k, .06, .9), .25, .07), (sub(.16, 150, 60, 20), .6, 0)), .16, .5, 5000, True)),
 'rift_shot_mid': (3, -10.5, 1, lambda k: space(mix((sat(cut('gun_heavy', k, .6, .82 * rp()), 2), 1, 0), (cut('boom_s', k, .8, 1.1 * rp()), .7, .003), (cut('servo', k, .25, 1.1), .18, .14), (sub(.4, 130, 44, 9), .8, 0)), .22, .9, 4500, True)),
 'rift_shot_big': (3, -8.5, 1, lambda k: space(mix((sat(cut('cannon', k, 1.8, .92 * rp()), 1.8), 1, 0), (cut('boom_s', k, 1.3, .8), .7, 0), (cut('metal_hit', k, .5, .55), .35, .005), (cut('servo', k, .5, .8), .16, .38), (sub(.9, 115, 30, 4.5), 1, 0)), .28, 1.5, 3800, True)),
 'rift_charge': (1, -19, 1, lambda k: space(mix((swell(cut('charge', k, 1.5, (.9, 1.15)[k % 2], strong=False), 1.2), .9, 0), (swell(cut('jet', k, 1.5, .8, strong=False), 2.4), .7, 0), (swell(cut('servo', 2, 1.4, 1., strong=False), 1.5), .35, .05)), .15, .7, 5000, True)),
 'rift_ready': (2, -17, 1, lambda k: space(mix((cut('click', k, .1, .8), 1, 0), (cut('blade', k, .45, .8), .5, .01), (sub(.12, 160, 80, 22), .4, 0)), .2, .6, 6000, True)),
 'rift_dash': (4, -13, 1, lambda k: space(mix((sat(cut('jet', k, .65, 1.05 * rp()), 1.6), 1, 0), (cut('whoosh', k, .5, .8 * rp()), .8, .02), (cut('boom_s', k, .35, 1.2), .35, 0), (sub(.28, 110, 45, 11), .6, 0)), .18, .7, 5000, True)),
 'rift_jump': (3, -16, 1, lambda k: mix((cut('jet', k + 2, .5, 1.15 * rp()), 1, 0), (cut('servo', k, .25, 1.15), .4, 0), (cut('step_metal', k, .2, .9), .6, 0))),
 'rift_spool': (3, -18, 1, lambda k: mix((swell(cut('jet', k + 1, .42, 1.2, strong=False), 2), 1, 0), (swell(cut('servo', k + 1, .42, 1.1, strong=False), 1.2), .5, 0))),
 'rift_swing': (4, -17, 1, lambda k: mix((cut('whoosh', k, .38, .85 * rp()), 1, 0), (cut('servo', k, .2, 1.2), .22, 0), (bp(cut('jet', k, .3, 1.3), 500), .3, .03))),
 'rift_punch': (6, -11.5, 1, lambda k: space(punch(k, False), .14, .5, 4500, True)),
 'rift_punch_big': (4, -8.5, 1, lambda k: space(punch(k, True), .24, 1.2, 3800, True)),
 'rift_slam': (2, -7.5, 1, lambda k: space(mix((boomx(k, 2), 1, 0), (cut('metal_hit', k, 1.2, .5), .5, 0), (cut('thud', k, .8, .6), .8, 0)), .3, 1.8, 3200, True)),
 'rift_blade': (4, -13, 1, lambda k: space(mix((cut('blade', k, .8, .95 * rp()), 1, .02), (cut('whoosh', k, .4, 1. * rp()), .9, 0), (cut('jet', k, .5, 1.2), .35, .02)), .25, 1., 6500, True)),
 'rift_land': (3, -13, 1, lambda k: space(mix((cut('thud', k + 1, .5, .75 * rp()), 1, 0), (cut('step_metal', k, .4, .7 * rp()), .7, 0), (cut('debris', k, .7, 1.1), .22, .03), (sub(.35, 90, 36, 9), .8, 0)), .16, .7, 4000, True)),
 'rift_hurt': (4, -12, 1, lambda k: mix((cut('metal_hit', k + 2, .6, .8 * rp()), 1, 0), (cut('crunch', k, .3, .8), .6, 0), (cut('thud', k, .4, .8), .8, 0), (bp(cut('radio', k, .3, 1., strong=False), 800, 6000), .25, .04))),
 'rift_claw': (4, -14, 1, lambda k: mix((cut('blade', k + 1, .4, .8 * rp()), .8, 0), (cut('crunch', k + 2, .3, 1.), .8, .03), (cut('creature', k, .4, .9), .45, 0))),
 'rift_screech': (6, -14, 0, lambda k: space(beast(k, 1.1, (.82, 1., 1.2, .68)[k % 4]), .22, 1.1, 5200)),
 'rift_stagger': (3, -13, 0, lambda k: space(mix((cut('roar', k, 1.1, .8 * rp()), 1, 0), (cut('crunch', k, .5, .7), .6, 0), (cut('metal_hit', k, .5, .8), .3, 0)), .3, 1.1, 4000)),
 'rift_spit': (4, -17, 0, lambda k: mix((cut('wet', k, .45, .85 * rp()), 1, 0), (cut('whoosh', k + 2, .35, 1.1), .6, .02), (cut('creature', k + 1, .3, 1.), .35, 0))),
 'rift_hit': (6, -17, 0, lambda k: mix((cut('wet', k, .2, 1. * rp()), 1, 0), (cut('crunch', k, .16, 1.1 * rp()), .8, 0), (cut('thud', k, .12, 1.3), .5, 0))),
 'rift_ally': (6, -17, 0, lambda k: space(mix((bp(cut('gun_heavy', k + 2, .4, .95 * rp()), 70, 6500), 1, 0), (cut('gun_dist', k, 1., 1.), .4, .01)), .4, 1.2, 3000)),
 'rift_qte': (1, -22, 1, lambda k: mix((cut('click', 0, .07, 1.2), 1, 0), (cut('blade', 2, .18, 1.5), .22, 0))),
 'rift_tick': (1, -21, 1, lambda k: mix((cut('click', 1, .06, 1.3), 1, 0), (cut('thud', 0, .08, 1.5), .5, 0))),
 'rift_qte_ok': (1, -16, 1, lambda k: space(mix((cut('click', 2, .08, .9), .7, 0), (cut('metal_hit', 1, .35, 1.3), .7, 0), (sub(.16, 170, 75, 16), .6, 0)), .15, .5, 6500, True)),
 'rift_qte_best': (1, -14, 1, lambda k: space(mix((cut('blade', 0, .9, 1.2), 1, 0), (cut('metal_hit', 2, .5, 1.1), .6, 0), (cut('thud', 1, .3, .9), .7, 0), (sub(.3, 150, 50, 9), .8, 0)), .28, 1.1, 7000, True)),
 'rift_qte_bad': (1, -17, 1, lambda k: mix((cut('metal_hit', 4, .4, .6), 1, 0), (bp(cut('radio', 1, .35, .8, strong=False), 400, 4000), .5, .02))),
 'rift_duel': (2, -12, 1, lambda k: space(mix((swell(cut('jet', k, .35, .9, strong=False), 2), .8, 0), (cut('whoosh', k, .5, .6), .9, .12), (cut('cannon', k, 1.1, .7), .8, .33), (sub(.8, 90, 32, 5), .9, .33)), .25, 1.1, 3500, True)),
 'rift_down': (1, -11, 1, lambda k: space(mix((cut('metal_hit', 0, 1.2, .5), 1, 0), (cut('boom_s', 1, 1.5, .7), .8, .02), (cut('servo', 0, 1.3, .6), .5, .2), (bp(cut('radio', 0, 1.2, .8, strong=False), 300, 5000), .3, .25), (sub(1.2, 90, 28, 3.5), .9, 0)), .25, 1.5, 3200, True)),
 'rift_radio': (3, -22, 1, lambda k: bp(mix((cut('radio', k, .18, 1., strong=False), 1, 0), (cut('click', k, .05, 1.), .8, 0)), 500, 5000)),
 'rift_limit': (1, -9, 1, lambda k: space(mix((swell(cut('charge', 1, 1.6, .7, strong=False), 1.6), .8, 0), (swell(cut('jet', 0, 1.6, .7, strong=False), 2.4), .8, 0), (boomx(2, 2), 1, 1.55), (cut('blade', 1, 1.5, .6), .35, 1.56)), .3, 2., 3800, True)),
 'explosion_small': (10, -11, 0, lambda k: space(boomx(k, 0), .22, 1., 3800)),
 'explosion_med': (10, -9.5, 0, lambda k: space(boomx(k, 1), .28, 1.6, 3200)),
 'explosion_big': (10, -8, 0, lambda k: space(boomx(k, 2), .32, 2.4, 2600)),
 # R60～R62：遠爆、遠方槍聲、依部位的打擊、蟲群層次
 'explosion_far': (4, -16, 0, lambda k: space(bp(mix((cut('boom_far', k, 3.2, .85 * rp()), 1, 0), (cut('boom_l', k, 3., .7 * rp()), .6, .05), (sub(1.4, 60, 26, 2.4), .5, .02)), None, 950), .75, 3.2, 1100)),
 'rift_ally_far': (4, -20, 0, lambda k: space(bp(cut('gun_dist', k, 1.1, rp()), 90, 2600), .6, 1.8, 1800)),
 'hit_shell': (5, -12, 1, lambda k: space(mix((cut('crunch', k, .34, .8 * rp()), 1, 0), (hi(cut('blade', k, .25, .7), 900), .5, 0), (cut('crunch', k + 4, .30, 1.2 * rp()), .7, .03), (cut('debris', k, .6, 1.3), .28, .06), (sub(.2, 140, 55, 16), .6, 0)), .12, .5, 6000, True)),
 'hit_flesh': (5, -13, 1, lambda k: mix((cut('wet', k, .34, .72 * rp()), 1, 0), (cut('thud', k, .3, .85 * rp()), .9, 0), (cut('wet', k + 3, .4, 1.1 * rp()), .5, .05), (sub(.24, 110, 45, 13), .7, 0))),
 'hit_bone': (4, -13, 1, lambda k: space(mix((cut('crunch', k + 5, .30, .62 * rp()), 1, 0), (hi(cut('crunch', k + 1, .18, 1.35 * rp()), 1200), .8, .012), (cut('thud', k + 1, .3, .7), .7, 0), (cut('wet', k + 1, .3, .8), .35, .04)), .12, .45, 5200, True)),
 'hit_flame': (4, -13, 1, lambda k: space(mix((sat(cut('jet', k, .55, .8 * rp()), 1.8), 1, 0), (cut('whoosh', k, .45, .65 * rp()), .7, 0), (cut('boom_s', k, .6, 1.15), .45, 0), (sub(.3, 100, 42, 10), .6, 0)), .16, .7, 4800, True)),
 'call_0': (5, -18, 0, lambda k: space(mix((cut('creature', k, .5, 1.55 * rp()), 1, 0), (cut('insect', k, .5, 1.3), .3, 0)), .2, .7, 6000)),
 'call_2': (5, -16, 0, lambda k: space(mix((cut('creature', k + 2, .8, 1.0 * rp()), 1, 0), (cut('insect', k + 1, .8, .8), .3, 0), (cut('crunch', k, .2, 1.2), .25, .05)), .25, 1., 5000)),
 'call_3': (4, -13, 0, lambda k: space(mix((cut('roar', k, 1.6, .7 * rp()), 1, 0), (cut('creature', k + 1, 1.3, .6), .6, .05), (sub(1., 75, 38, 3), .35, 0)), .35, 1.6, 3600)),
 'swarm_near': (1, -20, 1, None), 'swarm_far': (1, -23, 1, None),
 'swarm_die': (6, -16, 0, lambda k: mix((cut('wet', k + 1, .5, .8 * rp()), 1, 0), (cut('crunch', k + 1, .35, .85 * rp()), .9, 0), (cut('creature', k + 2, .45, 1.15 * rp()), .6, 0))),
 'step': (6, -20, 1, lambda k: space(mix((cut('step_metal', k, .3, .85 * rp()), .7, 0), (cut('step_dirt', k, .32, .95 * rp()), 1, .006), (cut('thud', k + 2, .2, .9), .5, 0), (sub(.1, 90, 50, 26), .3, 0)), .12, .35, 5000, True)),
 'king_roar': (1, -8, 1, lambda k: space(mix((cut('roar', 0, 4.2, .42), 1, 0), (cut('roar', 1, 4., .55), .7, .1), (cut('creature', 2, 3., .5), .45, .2), (long_('rumble', 0, 4.5) * np.hanning(int(4.5 * SR)), .6, 0), (sub(3., 60, 30, 1.2), .6, .1)), .45, 2.8, 2600, True)),
 'king_hurt': (1, -10, 1, lambda k: space(mix((cut('roar', 2, 2.2, .55), 1, 0), (cut('crunch', 3, .8, .5), .6, 0), (cut('boom_s', 3, 1.5, .7), .5, 0)), .4, 2.2, 3000, True)),
 'king_charge': (1, -13, 1, lambda k: space(mix((swell(cut('charge', 2, 2.3, .55, strong=False), 1.5), 1, 0), (swell(long_('rumble', 1, 2.3), 1.8), .9, 0), (swell(cut('insect', 1, 2.3, .5, strong=False), 1.3), .4, 0)), .3, 1.6, 3600, True)),
}
def amb(k=0):   # 戰場環境：風＋低鳴＋遠方零星炮火，60 秒無縫循環
    L = 46; o = np.stack([long_('wind', k, L), long_('wind', k + 1, L)], 1) * .5 + (long_('rumble', 2 + k // 3, L) * .35)[:, None]
    for j in range(15): y = space(bp(cut(('boom_far', 'gun_dist', 'boom_far')[j % 3], j, 3., rng.uniform(.75, 1.)), None, rng.uniform(900, 2400)), .6, 1.8, 1800); a = int(rng.uniform(0, L - 6) * SR); p = rng.uniform(.25, .75); o[a:a + len(y)] += np.stack([y * (1 - p), y * p], 1) * rng.uniform(.25, .7)
    return np.stack([loop(o[:, c]) for c in (0, 1)], 1)
def horde(near):   # 蟲群底噪（R62）：近＝無數腳步與翅膀、零星尖叫；遠＝悶悶的一片吼聲
    L = 19 if near else 27; o = np.zeros((L * SR, 2))
    for j in range(520 if near else 0): y = cut(('step_dirt', 'crunch', 'click')[j % 3], j, .10, rng.uniform(1.1, 2.0)); a = int(rng.uniform(0, L - .2) * SR); p = rng.uniform(.1, .9); o[a:a + len(y)] += np.stack([y * (1 - p), y * p], 1) * rng.uniform(.06, .26)
    for c in (0, 1): o[:, c] += long_('insect', c, L) * (.20 if near else .10) + bp(long_('rumble', c, L), None, 200) * (.10 if near else .35)
    for j in range(46 if near else 90): y = cut('creature', j, rng.uniform(.4, 1.1), rng.uniform(.8, 1.7) if near else rng.uniform(.45, .9)); y = space(y if near else bp(y, None, 1100), .5, 1.2, 3000 if near else 1200); a = int(rng.uniform(0, L - 3.2) * SR); y = y[:len(o) - a]; p = rng.uniform(.1, .9); o[a:a + len(y)] += np.stack([y * (1 - p), y * p], 1) * rng.uniform(.04, .16)
    return np.stack([loop(o[:, c]) for c in (0, 1)], 1)
def save(n, y, db, st, br):
    y = np.stack([y, y], 1) if st and y.ndim == 1 else y; m = y if y.ndim == 1 else y.mean(1); e = env(m, 60).max(); y = y * (10 ** (db / 20) / e); y = np.where(np.abs(y) > .7, np.sign(y) * (.7 + .28 * np.tanh((np.abs(y) - .7) / .28)), y)
    e = env(y if y.ndim == 1 else y.mean(1), 30); q = np.where(e > e.max() * .0016)[0]; y = y[:min(len(y), q[-1] + 2000)] if not n.startswith(('rift_amb', 'swarm_near', 'swarm_far')) else y; f = min(len(y) // 4, 1500)
    if not n.startswith(('rift_amb', 'swarm_near', 'swarm_far')): y[-f:] *= (np.linspace(1, 0, f) if y.ndim == 1 else np.linspace(1, 0, f)[:, None])
    with tempfile.NamedTemporaryFile(suffix='.wav') as w: sf.write(w.name, y, SR, subtype='FLOAT'); subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', w.name, '-c:a', 'libmp3lame', '-b:a', br, '-map_metadata', '-1', f'{OUT}/{n}.mp3'], check=True)
if __name__ == '__main__':
    # TRY=n：每種多做 n 倍候選（檔名 名稱__序號），給 choose.py 挑；平常照 choice.json 的序號輸出
    os.makedirs(OUT, exist_ok=True); only = sys.argv[3].split(',') if len(sys.argv) > 3 else None; TRY = int(os.environ.get('TRY', 0)); CH = json.load(open(HERE + '/choice.json')) if os.path.exists(HERE + '/choice.json') else {}
    S['rift_amb'] = (1, -24, 1, None)
    for n, (c, db, st, f) in S.items():
        if only and n not in only: continue
        NAME = n; ks = range(c * TRY) if TRY else CH.get(n, list(range(c)))
        for j, k in enumerate(ks):
            if TRY and os.path.exists(f'{OUT}/{n}__{k}.mp3') and os.path.getsize(f'{OUT}/{n}__{k}.mp3') > 900: continue
            rng = np.random.default_rng(zlib.crc32(f'{n}{k}'.encode())); save(f'{n}__{k}' if TRY else n if c == 1 else f'{n}_{j + 1}', amb(k) if n == 'rift_amb' else horde(n == 'swarm_near') if f is None else f(k), db, st, '96k' if n == 'rift_amb' else '128k' if st else '80k')
    if not TRY: U = json.load(open(HERE + '/used.json')); U.update({k: sorted(v) for k, v in USED.items()}); json.dump(U, open(HERE + '/used.json', 'w'), indent=0)
    print('完成', len(os.listdir(OUT)))
