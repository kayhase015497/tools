"""陸戰音效第二版候選（槍聲、肉搏、翅膀、慢動作）。
用法：python -I build2.py <原始 wav 夾> <輸出夾> [只做哪幾組,逗號分隔]
需要 numpy、scipy、soundfile。素材編號＝Freesound 編號（CC0，見 raw/manifest.json）。同一份素材與程式，每次輸出相同。
每個聲音＝起音（清脆）＋本體（重量）＋低頻（震動）＋機械或殼裂＋尾巴；每個變化版換不同錄音，不只換音高。"""
import json, os, sys, zlib
import numpy as np, soundfile as sf, scipy.signal as sg
SR = 44100; W, OUT = sys.argv[1], sys.argv[2]; ONLY = sys.argv[3].split(',') if len(sys.argv) > 3 else None
rng = np.random.default_rng(1); NAME = ''; USED = {}

# ───── 基本工具（bp、env、sub、sat、mix、space、loop 沿用 build.py 的做法）─────
def bp(y, a=None, b=None, o=2):
    if a: y = sg.sosfilt(sg.butter(o, a, 'high', fs=SR, output='sos'), y)
    if b: y = sg.sosfilt(sg.butter(o, min(b, 21000), 'low', fs=SR, output='sos'), y)
    return y
def nz(y): return y / (np.abs(y).max() + 1e-9)
def hi(y, a): return nz(bp(y, a))
def lo(y, b): return nz(bp(y, None, b))
def env(y, ms=5): n = max(1, int(SR * ms / 1000)); return np.sqrt(np.convolve(y ** 2, np.ones(n) / n, 'same') + 1e-12)
def rp(a=.05): return 1 + rng.uniform(-a, a)
def pick(L, k): return L[k % len(L)]
_raw = {}
def raw(i):
    i = str(i); USED.setdefault(NAME, set()).add(i)
    if i not in _raw:
        y, sr = sf.read(f'{W}/{i}.wav', dtype='float64', always_2d=True); y = y.mean(1)
        _raw[i] = bp(y if sr == SR else sg.resample_poly(y, SR, sr), 30)
    return _raw[i]
def rate(y, p):
    """改播放速度（音高跟著變）；p 可以是陣列＝隨時間變的速度"""
    q = np.cumsum(p) if np.ndim(p) else np.arange(0, len(y) - 1, p)
    if np.max(p) > 1.01: y = bp(y, None, 20000 / np.max(p))
    return np.interp(q[q < len(y) - 1], np.arange(len(y)), y)
def fade(y, a=64, f=None):
    y = y.copy(); f = f or min(len(y) // 2, int(SR * .02 + .25 * len(y))); a = min(a, len(y) // 2); y[:a] *= np.linspace(0, 1, a); y[-f:] *= np.linspace(1, 0, f) ** 1.5; return y
def hit(i, L, p=1., t=None, pre=.003, gate=True):
    """切出一下撞擊。t＝從哪一秒附近找（None＝整支最強的那一下）；起音精準對齊，底噪用擴展器壓掉"""
    y = raw(i); e = env(y, 3); a, b = (0, len(y)) if t is None else (int(max(0, t - .03) * SR), int((t + .10) * SR)); o = a + int(np.argmax(e[a:b])); th = e[o] * .14; s = o
    while s > a and e[s] > th and o - s < SR * .10: s -= 1
    s = max(0, s - int(pre * SR)); z = rate(y[s:s + int(L * p * SR) + 64], p) if abs(p - 1) > .004 else y[s:s + int(L * SR)]; z = z[:int(L * SR)].copy()
    if gate: q = np.percentile(env(y, 30), 10); z *= np.clip((env(z, 12) / (q * 2.2 + 1e-9)) ** 1.5, 0, 1)
    return nz(fade(z))
def part(i, t, L, p=1.): z = rate(raw(i)[int(t * SR):int((t + L * p) * SR) + 64], p); return nz(z[:int(L * SR)])   # 一段連續聲
def sub(L, f0, f1, c=9., k=18., h=0.):
    """低頻下沉。h＝加多少泛音：小喇叭和筆電聽不到 60 Hz，要靠泛音「騙」出重量"""
    t = np.arange(int(L * SR)) / SR; f = f1 + (f0 - f1) * np.exp(-t * k); y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * c) * np.minimum(1, t / .002); return fade(nz(y + h * np.tanh(4 * y)), 1, int(.2 * len(y)))
def sat(y, k): return np.tanh(y * k) / np.tanh(k)
def decay(y, c): return y * np.exp(-np.arange(len(y)) / SR * c)
def swell(y, p=2.): return y * np.linspace(0, 1, len(y)) ** p
def rev(y): return y[::-1]
def tick(y, a=2200, ms=14): n = int(ms * SR / 1000); z = hi(y, a)[:n * 3]; return nz(z * np.exp(-np.arange(len(z)) / n))   # 起音：只留最前面十幾毫秒的高頻
def mix(*L):
    n = max(len(y) + int(d * SR) for y, g, d in L); o = np.zeros(n)
    for y, g, d in L: a = int(d * SR); o[a:a + len(y)] += y * g
    return o
def space(y, wet=.25, T=1.1, dark=3800, st=False, seed=1):
    def one(s):
        r = np.random.default_rng(s); n = int(T * SR); t = np.arange(n) / SR; ir = bp(r.standard_normal(n) * np.exp(-t * 6.9 / T) * np.minimum(1, t / .03), 120, dark); ir /= np.sqrt((ir ** 2).sum())
        for _ in range(5): q = int(r.uniform(.03, min(.22, T * .8)) * SR); ir[q] += r.uniform(.15, .5) * r.choice((-1, 1)) * np.exp(-q / SR * 6)
        z = sg.fftconvolve(y, ir); return z * wet * (np.abs(y).max() / (np.abs(z).max() + 1e-9))
    d = np.concatenate([y, np.zeros(int(T * SR) - 1)]); return np.stack([d + one(seed), d + one(seed + 50)], 1) if st else d + one(seed)
def loop(y, s=1.):
    n = int(s * SR); w = np.linspace(0, 1, n); w = w[:, None] if y.ndim > 1 else w; o = y[:-n].copy(); o[:n] = o[:n] * np.sqrt(w) + y[-n:] * np.sqrt(1 - w); return o
def cbp(y, a=None, b=None, o=2): n = min(len(y), SR); return bp(np.concatenate([y[-n:], y]), a, b, o)[n:]   # 循環帶專用濾波：先餵結尾再濾，接縫才連續
def drive(k, tk, g, *L):
    """本體先過飽和變厚，起音最後才疊上去：不然起音會被飽和吃平，聽起來悶"""
    y = nz(sat(nz(mix(*L)), k)); n = len(tk); y = np.pad(y, (0, max(0, n - len(y)))); y[:n] += tk * g; return nz(y)
def ring(N, st=False): return np.zeros((N, 2) if st else N)
def put(o, y, t, g=1., pan=0.):
    """放進循環帶，超過結尾就繞回開頭：接縫天生就是連續的"""
    i = (int(t * SR) + np.arange(len(y))) % len(o)
    if o.ndim > 1: np.add.at(o[:, 0], i, y * g * np.cos((pan + 1) * np.pi / 4)); np.add.at(o[:, 1], i, y * g * np.sin((pan + 1) * np.pi / 4))
    else: np.add.at(o, i, y * g)
def cnoise(N, a, b, r):   # 頭尾相接的帶通雜訊
    f = np.fft.rfftfreq(N, 1 / SR); X = np.fft.rfft(r.standard_normal(N)) * ((f > a) & (f < b)) / np.sqrt(np.maximum(f, 20) / 100); return nz(np.fft.irfft(X, N))

# ───── 槍 ─────
SG = [(156904, None), (184418, 1.01), (148836, 4.53), (184418, 3.0), (148836, 1.89), (233044, 4.05)]; MAG = [(49512, 1.56), (49512, 4.88), (49512, .10), (49512, 6.26)]; SN = [(182435, 3.77), (182051, None), (182435, 10.62), (386842, None)]
PUMP = [(159710, 1.30, 1.71), (233044, 4.61, 4.92), (148836, 2.21, 2.29), (233044, 3.33, 3.54)]; RAP = [(431831, 1.28), (239138, 1.39), (182435, 5.87), (239138, 1.14), (49512, 3.13), (239138, 2.73)]
def rapid(k): return space(mix((tick(hit(*pick(RAP, k)[:1], .1, 1.15, pick(RAP, k)[1]), 2500, 7), .95, 0), (sat(hit(pick(RAP, k)[0], .17, .92 * rp(.03), pick(RAP, k)[1]), 2.4), 1, 0), (hit(401609, .12, 1.3 * rp()), .30, .004), (hi(hit(386113, .07, .8 * rp()), 900), .30, .003), (sub(.13, 190, 62, 22, 30, .35), .85, 0)), .15, .32, 5200, True, k + 1)
def shotgun(k):
    a, ta = pick(SG, k); b, tb = pick(SG, k + 2); m, tm = pick(MAG, k); p, t1, t2 = pick(PUMP, k)
    body = mix((tick(hit(a, .12, 1.1, ta), 2400, 16), 1.15, 0), (sat(hit(a, .55, .80 * rp(.03), ta), 4.5), 1., 0), (sat(hit(b, .5, .62 * rp(.03), tb), 3.), .75, .004), (hit(m, .4, .55, tm), .6, .002), (sat(hit(162260, .9, .70 * rp(.03)), 2.4), .62, .006), (hit((182431, 430977, 71274, 435414)[k % 4], .9, .8), .55, .002), (sub(.75, 135, 34, 5.5, 15, .4), 1.15, 0))
    y = space(nz(sat(nz(body), 1.9)), .34, 1.5, 3000, True, k + 1)
    me = mix((hit(p, .16, .72, t1), .9, .34), (hit(p, .20, .66, t2), 1., .55), (hi(hit(386117, .22, .55), 300), .35, .552), (hit(414827, .1, .5), .2, .55)); me = np.pad(me, (0, max(0, len(y) - len(me)))); y = y * (np.abs(y).max() ** -1); y[:len(me)] += me[:len(y), None] * .20
    return y
def pierce(k):
    s, ts = pick(SN, k); q = pick((386129, 386102, 386119, 386129), k)
    y = mix((tick(hit(s, .1, 1.35, ts), 3000, 9), 1.2, 0), (sat(hit(s, .55, .9 * rp(.03), ts), 3.5), .9, 0), (hi(sat(hit(162260, 1.1, 1.05 * rp(.03)), 3), 350), .55, .003), (hit(q, .9, .42 * rp(.03), None), .34, .004), (zap(.34, 3600, 170), .42, 0), (sub(.5, 210, 42, 7, 20, .45), 1., 0), (decay(hit(430977, 1., 1.1), 3), .4, .01))
    return space(nz(sat(nz(y), 1.6)), .30, 1.3, 4600, True, k + 7)
def zap(L, f0, f1):   # 貫穿：高頻往下劃過的「破空」
    t = np.arange(int(L * SR)) / SR; f = f1 + (f0 - f1) * np.exp(-t * 16); ph = 2 * np.pi * np.cumsum(f) / SR; return nz((sg.sawtooth(ph) * .5 + np.sin(ph * 1.503) * .5) * np.exp(-t * 11) * np.minimum(1, t / .001))
def charge(k):   # 1.4 秒，對齊現在的集氣門檻 .55 與 1.35 秒；最後 50 毫秒最滿
    n = int(1.4 * SR); t = np.arange(n) / SR; u = t / 1.4; f = (62, 70, 55, 78)[k % 4] * 2 ** (2.3 * u ** 1.5); ph = 2 * np.pi * np.cumsum(f) / SR; r = np.random.default_rng(k); wob = .6 + .4 * np.sin(2 * np.pi * np.cumsum(5 + 30 * u ** 2) / SR)
    a = (sg.sawtooth(ph) + .7 * sg.sawtooth(ph * 1.507) + .5 * np.sin(ph * .5)) * wob; a = nz(bp(a, 60, 900) + .8 * bp(a, 900, 5200) * u ** 1.5); h = nz(bp(r.standard_normal(n), 2500, 11000)) * u ** 3
    j = rate(part(pick((372595, 345793, 372595, 94891), k), 3 + k, 1.4, 1.), np.full(n, 1.) * (.5 + 1.1 * u)); j = nz(np.pad(j, (0, max(0, n - len(j))))[:n])
    y = mix((a * (.15 + .85 * u ** 1.3), 1, 0), (h, .35, 0), (hi(j, 300) * u ** 2, .30, 0), (tick(hit(386117, .1, 1.5), 1500, 12), .5, .55), (tick(hit(386102, .1, 1.8), 1500, 16), .8, 1.34)); return space(fade(y[:int(1.44 * SR)], 400, int(.03 * SR)), .18, .6, 6000, True, k + 11)
def hold(k):   # 集滿後的循環（1 秒）：頻率都取整數，接縫天生連續
    n = SR; t = np.arange(n) / SR; r = np.random.default_rng(9); y = sg.sawtooth(2 * np.pi * 276 * t) + .7 * sg.sawtooth(2 * np.pi * 416 * t) + .6 * np.sin(2 * np.pi * 69 * t); F = np.fft.rfft(y); f = np.fft.rfftfreq(n, 1 / SR); y = np.fft.irfft(F / (1 + (f / 1800) ** 2), n); return nz(y) * (.7 + .3 * np.sin(2 * np.pi * 35 * t)) + .25 * cnoise(n, 2500, 9000, r)
def cfire(k): return space(nz(sat(mix((tick(hit(*[pick(SN, k + 1)[0], .1, 1., pick(SN, k + 1)[1]]), 2500, 12), 1.1, 0), (sat(hit(pick((162260, 162258, 162260, 67522), k), (1.3, 1.1, 1.3, .9)[k % 4], (.58, .55, .46, .7)[k % 4] * rp(.03), pick((.02, None, 2.98, None), k)), 4), .9, 0), (sat(hit(pick((396316, 156904, 396316, 266105), k), .45, .6), 3), .8, .002), (hit(pick((435414, 435415, 388329, 430977), k), 1.8, .7), .8, .006), (zap(.5, 1900, 60), .5, 0), (hit(386119, 1.2, .34), .28, .004), (sub(1.1, 125, 27, 3.6, 10, .4), 1.2, 0)), 1.7)), .36, 1.9, 3000, True, k + 21)
def far(y, cut_, k, T=1.6):   # 隊友與遠處：高頻被空氣吃掉、起音變鈍、山壁回音變多；單聲道給 3D 播放器
    y = y.mean(1) if y.ndim > 1 else y; return space(nz(bp(y, 90, cut_, 1)), .55, T, cut_ * .8, False, k + 31)

# ───── 肉搏 ─────
KF = [209490, 395357, 209392, 395356, 210897]; BODY = [348243, 346693, 348244, 346695, 346692]; BONE = [(379342, .34), (160828, 1.37), (379342, 1.50), (160828, 6.98), (379342, 1.95)]; SHELL = [(125521, 4.69), (144890, 1.10), (125521, 10.78), (164472, None), (379343, .08)]; CLANG = [386117, 386119, 386113, 386129, 386102]; SLAP = [(413292, .58), (413292, 4.88), (413292, 8.36), (413292, 10.85), (413292, 15.59)]
def sm(k, p=1., L=.3): return hit(pick(KF, k), L, p * rp(.03))   # 功夫片那種「啪」
def light(k): return space(mix((tick(hit(pick(SLAP, k)[0], .1, .8, pick(SLAP, k)[1]), 1500, 14), .85, 0), (sm(k, 1.12, .18), 1, .001), (hit(pick(BODY, k), .16, 1.35 * rp()), .75, 0), (hi(hit(pick(SHELL, k)[0], .1, 1.2, pick(SHELL, k)[1]), 900), .35, .004), (sub(.12, 170, 75, 24, 26, .3), .6, 0)), .10, .3, 5000, True, k + 1)
def mid(k): return space(drive(1.4, tick(hit(pick(SLAP, k + 1)[0], .1, .7, pick(SLAP, k + 1)[1]), 1400, 16), 0.76, (sm(k + 1, .92, .26), 1, .001), (sat(hit(pick(BODY, k), .34, 1. * rp()), 2.2), .95, 0), (hit(pick(BONE, k)[0], .12, .95, pick(BONE, k)[1]), .5, .008), (hi(hit(pick(CLANG, k), .25, .62 * rp()), 500), .24, .002), (sub(.26, 150, 52, 12, 20, .35), .9, 0)), .15, .5, 4500, True, k + 2)
def heavy(k): return space(drive(1.8, tick(hit(pick(SG, k)[0], .1, 1., pick(SG, k)[1]), 2000, 9), 0.85, (sat(hit(pick((71274, 256857, 71274, 346695, 256857), k), .5, (.9, .9, .72, .8, .7)[k % 5]), 3), 1, 0), (sm(k + 2, .72, .34), .85, .002), (hit(pick(BONE, k)[0], .22, .72, pick(BONE, k)[1]), .75, .010), (hit(pick(BONE, k + 2)[0], .18, .9, pick(BONE, k + 2)[1]), .45, .045), (hit(pick(CLANG, k + 1), .6, .45 * rp()), .34, .002), (hit(pick(SHELL, k)[0], .2, .7, pick(SHELL, k)[1]), .5, .02), (sub(.50, 140, 40, 7, 16, .4), 1.1, 0)), .22, .9, 3800, True, k + 3)
def finish(k): return space(drive(2., tick(hit(pick(SG, k)[0], .12, .9, pick(SG, k)[1]), 1800, 14), 1.04, (sat(hit(pick(SG, k + 1)[0], .4, .5, pick(SG, k + 1)[1]), 3), .6, .002), (sat(hit(pick((71274, 256857, 346695, 71274, 348243), k), .8, .6), 3), .9, 0), (hit(pick((430977, 435414, 182431, 435415, 388329), k), 2.2, .75), .85, .006), (hit(pick(BONE, k)[0], .35, .55, pick(BONE, k)[1]), .75, .012), (hit(pick(BONE, k + 1)[0], .3, .68, pick(BONE, k + 1)[1]), .5, .07), (hit(pick(CLANG, k), 1.4, .32), .34, .002), (hit(pick(SHELL, k)[0], .4, .6, pick(SHELL, k)[1]), .5, .03), (grit(1.1, k), .30, .12), (sub(1.1, 130, 29, 3.6, 11, .4), 1.25, 0)), .32, 1.7, 3200, True, k + 4)
def counter(k): return space(nz(sat(mix((hit(pick((386129, 386102, 386119, 386129, 386102), k), 1.2, (.8, .66, .9, .58, .95)[k % 5]), .8, 0), (hi(hit(203369, .5, .8 * rp()), 1500), .45, .003), (tick(hit(pick(SG, k + 3)[0], .1, 1.1, pick(SG, k + 3)[1]), 2200, 10), 1, 0), (sat(hit(pick(BODY, k), .5, .7), 3), 1, .012), (sm(k, .8, .3), .8, .012), (hit(pick((430977, 435414, 182431, 435415, 361592), k), 1.3, .95), .55, .02), (sub(.7, 160, 36, 5.5, 14, .4), 1.1, .008)), 1.7)), .28, 1.2, 5000, True, k + 5)
def grit(L, k):   # 碎片灑落：隨機小裂聲，越後面越疏
    r = np.random.default_rng(k + 70); o = np.zeros(int((L + .3) * SR)); T = [(219042, 1.36), (219042, 2.0), (219042, 2.27), (160828, 1.56), (160828, 1.79), (400653, 5.85), (400653, 6.16), (329744, 5.74), (329744, 6.30)]
    for _ in range(26): i, t = T[r.integers(len(T))]; a = int(L * r.random() ** 1.8 * SR); z = hit(i, .09, r.uniform(.6, 1.3), t); o[a:a + len(z)] += z * r.uniform(.15, 1) * np.exp(-a / SR * 1.6)
    return nz(o)
SW = [60013, 60007, 60002, 60023, 395341, 395353]
def wl(k): return fade(mix((hit(pick((60013, 60003, 395339, 60005), k), .26, 1.25 * rp(), pre=.05), 1, 0), (hi(hit(pick((388281, 395418, 388281, 394103), k), .22, 1.1, pre=.03), 700), .35, .01)), 300)
def wm(k): return fade(mix((hit(pick((60007, 60002, 60023, 395341), k), .40, .85 * rp(), pre=.07), 1, 0), (hit(pick((389170, 60006, 389170, 395353), k), .30, .9 * rp(), pre=.04), .5, .03), (hi(hit(402204, .4, 1.3 * rp(), pre=.1), 600), .25, 0)), 400)
def wh(k): return space(fade(mix((hit(pick((60027, 60003, 60027, 395342), k), .75, (.50, .42, .6, .55)[k % 4], pre=.14), 1, 0), (hit(pick((402262, 402238, 402262, 425704), k), .7, .8 * rp(), pre=.2), .7, 0), (hit(pick((244978, 389170, 280205, 244978), k), .3, .7), .30, .10), (sub(.35, 75, 48, 7, 8), .35, .08)), 600), .15, .6, 3800, True, k + 6)
def shellc(k): return space(drive(1.5, tick(hit(pick(SHELL, k)[0], .1, 1., pick(SHELL, k)[1]), 1800, 14), 0.95, (hit(pick(SHELL, k)[0], .35, .62 * rp(), pick(SHELL, k)[1]), 1, 0), (hit(pick(SHELL, k + 1)[0], .3, .8, pick(SHELL, k + 1)[1]), .6, .035), (hit(pick(BONE, k)[0], .25, .6, pick(BONE, k)[1]), .7, .012), (grit(.55, k + 9), .45, .05), (hit(pick(BODY, k), .2, .9), .5, 0), (sub(.18, 140, 60, 16, 20, .3), .5, 0)), .14, .5, 6000, False, k + 7)
WET = [148972, 166971, 166963, 166970, 402402]
def burst(k): return space(nz(sat(mix((hit(401609, .4, .7 * rp()), .7, 0), (sat(hit(pick((346693, 346694, 346692, 346693, 346694), k), .5, .75 * rp()), 3), 1, 0), (hit(pick(WET, k), .7, .62 * rp()), 1, .006), (hit(pick(WET, k + 2), .8, .85 * rp()), .6, .09), (hit(pick(SHELL, k)[0], .2, .7, pick(SHELL, k)[1]), .5, 0), (grit(.6, k + 20), .2, .15), (sub(.35, 130, 45, 9, 16, .3), .9, 0)), 1.6)), .16, .7, 4200, False, k + 8)

# ───── 翅膀 ─────
FLAP = [(330965, .33), (330966, .31), (330966, .40), (330963, .70), (330963, 1.05), (244978, None), (153277, None)]
BUZ = [(328398, .62, .85), (328398, 1.26, .65), (197177, .9, 1.7), (328398, 2.0, .95), (117144, 2.2, 2.2), (94920, 6.9, 1.7)]
def flutter(N, f0, r, band, duty=3., jit=.03):
    """拍翅：帶通雜訊被「每拍兩次」的脈衝切開（下拍重、上拍輕）。N 秒內剛好整數拍，所以接得起來"""
    n = int(N * SR); t = np.arange(n) / n; B = round(f0 * N); w = sum(r.uniform(-1, 1) * np.sin(2 * np.pi * (q * t + r.random())) for q in (1, 2, 3, 5)) * jit * B / 6; ph = 2 * np.pi * (B * t + w); e = np.maximum(0, np.sin(ph)) ** duty + .45 * np.maximum(0, np.sin(ph + np.pi * 1.1)) ** duty
    a = nz(cnoise(n, band[0], band[1], r) * e); b = nz(e - e.mean()); return a, b
def wsmall(k):   # 小蟲：真蒼蠅、木蜂放慢到 .6 倍＋60 幾赫茲的合成拍翅；2.4 秒
    r = np.random.default_rng(k); n = int(2.4 * SR); i, t, L = pick(BUZ, k); z = nz(rate(raw(i)[int(t * SR):int((t + L) * SR)], (.62, .7, .55, .66)[k % 4])); z = z / (env(z, 90) + .15 * env(z, 90).max()); o = ring(n); q = len(z); s = int(.35 * q); w = np.ones(q); w[:s] = np.sqrt(np.linspace(0, 1, s)); w[-s:] = np.sqrt(np.linspace(1, 0, s)); m = max(1, round(n / (q - s))); [put(o, z * w, j * n / m / SR, r.uniform(.85, 1)) for j in range(m)]
    a, b = flutter(2.4, (64, 74, 57, 82)[k % 4], r, (900, 7500), 2.5); return nz(o) + .75 * a + .35 * b
def wbig(k):   # 大蟲：真的鳥翼與旗布拍擊，一秒十來下；聽得到一下一下的「噗噗噗」；3 秒
    r = np.random.default_rng(k + 40); N = 3.; f = (13, 11, 16)[k % 3]; B = int(f * N); o = ring(int(N * SR))
    for j in range(B):
        i, t = FLAP[r.integers(len(FLAP))]; z = hit(i, .13, r.uniform(.5, .72), t); put(o, z, j / f + r.uniform(-.006, .006), r.uniform(.7, 1)); put(o, sub(.09, 105, 58, 20, 20, .3), j / f, .55 * r.uniform(.7, 1)); put(o, hi(hit(i, .05, 1.1, t), 1200), (j + .5) / f, .30 * r.uniform(.5, 1))
    a, b = flutter(N, f, r, (250, 5000), 2.); c, d = flutter(N, f * 5, r, (1500, 8000), 3.); return nz(o) + .55 * a + .16 * c
def flyby(k, big):   # 飛過身邊：都卜勒（靠近高、離開低）＋風切；峰值在 45% 處
    T = (.95, 1.1, .8, 1.25)[k % 4] * (1.35 if big else 1); n = int(T * SR); x = np.linspace(-1, 1, n) * (7 if not big else 5) + .5; A = 1 / (1 + x ** 2); dp = 1 - .16 * x / np.sqrt(1 + x ** 2); b = wbig(k) if big else wsmall(k); b = np.tile(nz(b), 3); y = rate(b, dp[:min(n, len(dp))] * 1.0)[:n]; y = np.pad(y, (0, n - len(y)))
    r = np.random.default_rng(k + 90); w = nz(bp(r.standard_normal(n), 350 if not big else 160, 3800)); c = nz(mix((hit(pick((60023, 60007, 60002, 60013), k), .5, .55 if big else .8, pre=.12), 1, 0))); return fade(mix((nz(y) * A ** .75, 1, 0), (w * A ** 1.6, .5 if big else .35, 0), (c, .55 if big else .4, max(0, T * .46 - .14)), (sub(.5, 70, 45, 6, 8), .5 if big else 0, T * .42)), 400)[:n]
def ear(k):   # 擦過耳邊：立體聲，一耳進一耳出；左右交替
    y = flyby(k, k % 2 == 1); n = len(y); p = np.tanh(np.linspace(-3, 3, n) + .3) * (1 if k % 2 else -1); return np.stack([y * np.cos((p + 1) * np.pi / 4), y * np.sin((p + 1) * np.pi / 4)], 1)
def bed(i, t, L, p, x=1.):   # 真蜂群底：切一段、放慢、交疊成循環
    return loop(part(i, t, L + x, p), x)
def near(k):   # 近蟲群 12 秒立體聲：蜂群底＋28 次單隻掠過＋大翅＋殼的喀喀聲
    N = 12; r = np.random.default_rng(3); o = ring(N * SR, True)
    for i, t, p, g, pan in ((372595, 2, .72, .42, -.8), (372595, 14, .62, .42, .8), (345793, .3, .55, .22, 0), (94891, 6, .55, .26, .5), (94891, 9, .5, .26, -.5)): L = min(N, (len(raw(i)) / SR - t) / p - 1.1); q = bed(i, t, L, p); m = int(np.ceil(N / L)) if L < N else 1; z = loop(np.tile(q, m + 1)[:int((N + 1) * SR)], 1); put(o, nz(cbp(z, 90)), 0, g, pan)
    for j in range(28): B = j % 4 == 3; y = nz(flyby(int(r.integers(4)), B)); a = r.uniform(-1, 1); put(o, rate(y, r.uniform(.8, 1.25)), j * N / 28 + r.uniform(0, .3), r.uniform(.35, .95) * (1.15 if B else 1), a)
    for j in range(40): z = part(403714 if j % 2 else 348204, [1.52, 2.06, 4.74, 5.68, 7.41, 8.42][j % 6] if j % 2 else r.uniform(0, 1.2), .12, r.uniform(.5, .9)); put(o, hi(fade(z), 500), r.uniform(0, N), r.uniform(.03, .10), r.uniform(-1, 1))
    for c, p in ((0, .3), (1, -.3)): a, b = flutter(N, (47, 53)[c], r, (700, 6000), 2.); put(o, a * (.7 + .3 * np.sin(2 * np.pi * (2 + c) * np.arange(len(a)) / len(a))), 0, .20, p)
    return o
def farl(k):   # 遠蟲群 16 秒立體聲：低沉的「嗡——」牆，不規則起伏；幾乎沒有高頻
    N = 16; r = np.random.default_rng(5); o = ring(N * SR, True); u = np.arange(N * SR) / (N * SR)
    for i, t, p, g, pan in ((372595, 1, .42, .8, -.7), (372595, 12, .36, .8, .7), (94891, 5, .34, .5, 0), (201613, 4, .4, .35, 0)):
        L = min(N, (len(raw(i)) / SR - t) / p - 1.1); q = bed(i, t, L, p); z = loop(np.tile(q, int(np.ceil(N / L)) + 1)[:int((N + 1) * SR)], 1); z = z * (.65 + .35 * np.sin(2 * np.pi * (u * r.integers(1, 4) + r.random()))); put(o, nz(cbp(z, 45, 950)), 0, g, pan)
    for c in range(6): f = (31, 37, 41, 46, 52, 58)[c]; a, b = flutter(N, f, r, (150, 900), 1.5, .05); put(o, (a * .5 + b * .22) * (.5 + .5 * np.sin(2 * np.pi * (u * (c + 1) + r.random()))), 0, .30, (-1, 1, -.6, .6, -.2, .2)[c])
    return o
def takeoff(k): z = nz(rate(raw(352075)[int(.2 * SR):int(2.2 * SR)], (.6, .72, .5)[k % 3])); return fade(mix((z[:int(1.1 * SR)], 1, 0), (swell(hi(nz(wsmall(k))[:int(.9 * SR)], 200), .6) * np.exp(-np.linspace(0, 3, int(.9 * SR))), .5, .02), (hit(pick((330965, 330963, 330966), k), .2, .6), .6, 0)), 200)

# ───── 慢動作 ─────
def s_enter(k):   # 進入：世界像唱盤被按住，0.35 秒內掉兩個八度，留下低鳴
    T = .9; n = int(T * SR); t = np.arange(n) / SR; v = .22 + (1.15, 1., 1.3)[k % 3] * np.exp(-t * 9); z = nz(mix((part(372595, 4 + 3 * k, 1.2, 1.), .6, 0), (hit((156904, 430977, 435414)[k % 3], 1.1, 1.), 1, 0), (hit(60003, .4, 1.), .7, 0))); z = nz(rate(z, v)); z = np.pad(z, (0, max(0, n - len(z))))[:n]; f = 34 + 190 * np.exp(-t * 8); s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 2.6)
    q = bp(np.random.default_rng(k).standard_normal(n), 200, 7000); lp = np.exp(-t * 11); return space(fade(mix((lo(z, 4200), .8, 0), (nz(s + .25 * np.tanh(3 * s)), 1, 0), (nz(q) * lp, .22, 0)), 120, int(.3 * SR)), .32, 1.3, 1500, True, k + 61)
def beat(k=0): return mix((hit(348244, .30, .42), .7, 0), (sub(.30, 72, 41, 11, 20, .35), 1, 0), (hit(348243, .24, .5), .45, .20), (sub(.24, 62, 44, 14, 20, .3), .65, .20))
def s_loop(k, heart=True):   # 8 秒循環：第一下心跳就在開頭，QTE 再短也聽得到；每秒少於一下
    N = 8; n = N * SR; r = np.random.default_rng(8); o = ring(n, True); u = np.arange(n) / n
    if heart: [put(o, nz(lo(beat(), 1800)), j * N / 7 + .01, .95, 0) for j in range(7)]
    for f, g, p in ((41, .30, 0), (41.5, .22, -.5), (61.5, .16, .5), (82.25, .07, -.7), (123.25, .04, .7)): put(o, np.sin(2 * np.pi * round(f * N) * u) + .25 * np.sin(4 * np.pi * round(f * N) * u), 0, g, p)
    for c, p in ((0, -1), (1, 1)): a = cnoise(n, 70, 620, r); put(o, a * (.6 + .4 * np.sin(2 * np.pi * (u * (2 + c) + .3 * c))), 0, .22, p)
    a = bed(372595, 6, N, .28); put(o, nz(cbp(a, 60, 700)), 0, .30, 0); return o
def s_exit(k):   # 退出：70 毫秒倒吸→爆開（按鍵要馬上有反應，所以倒吸很短）
    d = .07; p = rev(hi(hit(pick((60003, 425704, 401609), k), .3, 1.2), 500))[-int(d * SR):]; p = swell(nz(p), 2.); n = int(.35 * SR); t = np.arange(n) / SR; up = np.sin(2 * np.pi * np.cumsum(45 + 420 * (t / .35) ** 1.4) / SR) * np.exp(-t * 7)
    return space(mix((p, .6, 0), (tick(hit(pick(SG, k)[0], .1, 1., pick(SG, k)[1]), 1800, 10), .8, d), (hit(pick((71274, 401609, 182431), k), .5, .9), .9, d), (up, .55, d), (hit(pick((402262, 60002, 402260), k), .4, 1.2), .6, d), (sub(.4, 150, 45, 9, 16, .35), 1, d)), .22, .8, 6000, True, k + 64)
def s_suck(k):   # 長倒吸 .45 秒：知道何時會打到時用，結尾對齊擊中
    L = .45; z = rev(hit(pick((430977, 435414, 401609), k), L, 1.)); w = rev(hi(hit(pick((402238, 425704, 402204), k), L, .9), 300)); return fade(swell(mix((z, 1, 0), (w, .8, 0))[:int(L * SR)], 1.6), 200, int(.006 * SR))
def s_hit(k): return space(drive(1.7, tick(hit(pick(SG, k)[0], .1, .8, pick(SG, k)[1]), 1500, 18), 0.76, (sat(hit(pick((71274, 256857, 346695, 71274), k), 1.3, (.34, .38, .36, .3)[k % 4]), 2.5), 1, 0), (hit(pick(BONE, k)[0], .9, .30, pick(BONE, k)[1]), .7, .02), (lo(hit(pick((430977, 435414, 182431, 435415), k), 2., .45), 1400), .7, .01), (sub(1.5, 95, 25, 2.4, 6, .4), 1.2, 0)), .42, 2., 1700, True, k + 67)   # 慢動作擊中：起音不放慢（保持乾脆），本體放慢三倍，低頻拖長
def s_whoosh(k): return space(fade(lo(mix((hit(pick((60027, 60003, 60007), k), 1.3, (.28, .25, .30)[k % 3], pre=.4), 1, 0), (hit(402238, 1.2, .5, pre=.4), .5, 0), (swell(sub(.9, 60, 40, .5, 3), 1.), .25, 0)), 2400), 2000), .30, 1.4, 1600, True, k + 70)

# 名稱: (變化數, 最響 60 毫秒 RMS 目標 dBFS, 是否循環, 做法)
S = {
 'g_rapid': (4, -13, 0, rapid), 'g_shotgun': (4, -6.5, 0, shotgun), 'g_pierce': (4, -8, 0, pierce), 'g_charge': (4, -17, 0, charge), 'g_charge_hold': (1, -19, 1, hold), 'g_cfire': (4, -6.5, 0, cfire),
 'a_rapid': (4, -19, 0, lambda k: far(rapid(k + 1), 2600, k, 1.)), 'a_shotgun': (4, -14, 0, lambda k: far(shotgun(k + 1), 2200, k)), 'a_pierce': (4, -15, 0, lambda k: far(pierce(k + 1), 2800, k)), 'a_cfire': (4, -14, 0, lambda k: far(cfire(k + 1), 1800, k, 2.)),
 'm_light': (5, -14, 0, light), 'm_mid': (5, -11, 0, mid), 'm_heavy': (5, -8.5, 0, heavy), 'm_finish': (5, -7, 0, finish), 'm_counter': (5, -7.5, 0, counter), 'm_whoosh_l': (4, -19, 0, wl), 'm_whoosh_m': (4, -17, 0, wm), 'm_whoosh_h': (4, -14, 0, wh), 'm_shell': (5, -11, 0, shellc), 'm_burst': (5, -10.5, 0, burst),
 'w_small': (4, -21, 1, wsmall), 'w_big': (3, -18, 1, wbig), 'w_near': (1, -18, 1, near), 'w_far': (1, -21, 1, farl), 'w_pass_s': (4, -16, 0, lambda k: flyby(k, False)), 'w_pass_b': (4, -13, 0, lambda k: flyby(k, True)), 'w_ear': (4, -13, 0, ear), 'w_takeoff': (3, -17, 0, takeoff),
 's_enter': (3, -10, 0, s_enter), 's_loop': (1, -19, 1, s_loop), 's_drone': (1, -23, 1, lambda k: s_loop(k, False)), 's_heart': (1, -13, 0, lambda k: fade(lo(beat(), 1800))), 's_exit': (3, -10, 0, s_exit), 's_suck': (3, -13, 0, s_suck), 's_hit': (4, -8, 0, s_hit), 's_whoosh': (3, -16, 0, s_whoosh),
}
LOW = {'g_shotgun': .45, 'g_pierce': .38, 'g_cfire': .5, 'm_light': .25, 'm_mid': .42, 'm_heavy': .48, 'm_finish': .52, 'm_counter': .42, 'm_burst': .45, 'm_shell': .28, 'm_whoosh_h': .35, 's_enter': .6, 's_exit': .5, 's_hit': .68, 's_whoosh': .5, 's_loop': .85, 's_heart': .85, 's_drone': .8, 'w_big': .5, 'w_pass_b': .45, 'w_ear': .4}
MID = {'m_light': .30, 'm_mid': .22, 'm_heavy': .20, 'm_finish': .20, 'm_counter': .28, 'm_burst': .25, 'm_whoosh_m': .18, 'm_whoosh_h': .16, 'g_rapid': .36, 's_hit': .08, 's_exit': .16, 's_enter': .06, 'w_big': .25, 'w_pass_b': .20, 'w_ear': .25}
def shelf(y, f0, db, high, lp):
    """RBJ 棚型等化"""
    A = 10 ** (db / 40); w = 2 * np.pi * f0 / SR; c = np.cos(w); al = np.sin(w) / 2 * np.sqrt(2); r = 2 * np.sqrt(A) * al; m = -1 if high else 1
    B = [A * ((A + 1) - m * (A - 1) * c + r), m * 2 * A * ((A - 1) - m * (A + 1) * c), A * ((A + 1) - m * (A - 1) * c - r)]; D = [(A + 1) + m * (A - 1) * c + r, -m * 2 * ((A - 1) + m * (A + 1) * c), (A + 1) + m * (A - 1) * c - r]
    n = min(len(y), SR) if lp else 0; z = np.concatenate([y[len(y) - n:], y]) if n else y; return sg.lfilter(B, D, z, axis=0)[n:]
def lean(y, x, hx, lp):
    """低於 120 Hz 的能量佔比壓到 x 以下、500 Hz 以上拉到 hx 以上：全堆在低頻，小喇叭聽起來只剩悶悶一下"""
    def sh(q): X = np.abs(np.fft.rfft(q.mean(1) if q.ndim > 1 else q)) ** 2; w = np.fft.rfftfreq(len(q), 1 / SR); t = X.sum(); return X[w < 120].sum() / t, X[w > 500].sum() / t
    L = H = 0.
    for _ in range(40):
        q = shelf(shelf(y, 130, L, False, lp), 700, H, True, lp) if L or H else y; l, h = sh(q)
        if l > x and L > -15: L -= .5
        elif h < hx and H < 12: H += .5
        else: break
    return q
def peak4(y): return max(np.abs(sg.resample_poly(c, 4, 1)).max() for c in (y.T if y.ndim > 1 else [y]))
def save(n, y, db, lp):
    y = np.asarray(y, float); b = n.rsplit('_', 1)[0] if n[-1].isdigit() else n; y = lean(y, LOW.get(b, 1.), MID.get(b, 0.), lp); m = y.mean(1) if y.ndim > 1 else y
    if not lp:   # 尾巴低於 −62 dB 就剪掉
        e = env(m, 20); q = np.where(e > e.max() * 8e-4)[0][-1]; y = y[:min(len(y), q + 900)].copy(); f = min(800, len(y) // 4); w = np.linspace(1, 0, f); y[-f:] *= w[:, None] if y.ndim > 1 else w; m = y.mean(1) if y.ndim > 1 else y
    L = int(.06 * SR); tgt = 10 ** (db / 20); G = tgt / np.sqrt(np.convolve(m ** 2, np.ones(L) / L, 'valid').max())
    for _ in range(4):   # 軟削峰會吃掉一點音量，重量幾次補回來
        z = y * G; a = np.abs(z); z = np.where(a > .7, np.sign(z) * (.7 + .17 * np.tanh((a - .7) / .17)), z); q = z.mean(1) if z.ndim > 1 else z; G *= min(1.25, tgt / np.sqrt(np.convolve(q ** 2, np.ones(L) / L, 'valid').max()))
    p = peak4(z); z = z * min(1, 10 ** (-1.05 / 20) / p); sf.write(f'{OUT}/{n}.wav', z, SR, subtype='PCM_16')
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for NAME, (c, db, lp, fn) in S.items():
        if ONLY and not any(NAME.startswith(o) for o in ONLY): continue
        for k in range(c): rng = np.random.default_rng(zlib.crc32(f'{NAME}{k}'.encode())); save(NAME if c == 1 else f'{NAME}_{k + 1}', fn(k), db, lp)
        print(NAME, c, flush=True)
    if not ONLY: json.dump({k: sorted(v, key=int) for k, v in USED.items()}, open(f'{OUT}/used.json', 'w'), indent=0)
