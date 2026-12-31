"""蟲群音效合成（全部由程式產生，沒有外部素材）：make_sfx.py <輸出夾>　需要 numpy、ffmpeg"""
import numpy as np, subprocess, sys, os
SR = 44100; R = np.random.default_rng(7); t_ = lambda d: np.arange(int(SR * d)) / SR
def bp(x, lo, hi): F = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR); return np.fft.irfft(F / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4), len(x))
nz = lambda n: R.standard_normal(n)
def rev(x, d=1.2, k=.35): n = int(SR * d); h = nz(n) * np.exp(-np.arange(n) / SR * 5 / d); h = bp(h, 120, 4200); h /= np.sqrt((h ** 2).sum()); y = np.fft.irfft(np.fft.rfft(x, len(x) + n) * np.fft.rfft(h, len(x) + n)); y[:len(x)] += x / k; return y * k
def saw(ph): return 2 * (ph % 1) - 1
def save(name, x, pk=.85): x = x / np.abs(x).max() * pk; p = subprocess.Popen(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-b:a', '80k', f'{sys.argv[1]}/{name}.mp3'], stdin=subprocess.PIPE); p.communicate(x.astype('f4').tobytes())
def loop():   # 振翅聲群：上百對翅膀，頻率各差一點，忽遠忽近；頭尾交疊成可循環
    d = 6.; t = t_(d + 1); y = 0
    for i in range(46):
        f = R.uniform(70, 210); w = f * (1 + .035 * np.sin(2 * np.pi * R.uniform(.2, 1.1) * t + R.uniform(0, 6))); y = y + bp(saw(np.cumsum(w) / SR + R.random()), 90, R.uniform(700, 2600)) * (.35 + .65 * np.clip(np.sin(2 * np.pi * R.uniform(.08, .4) * t + R.uniform(0, 6)), 0, 1) ** 2)
    n = SR; k = np.linspace(0, 1, n); y[:n] = y[:n] * np.sqrt(k) + y[-n:] * np.sqrt(1 - k); return y[:-n]
def die(i):   # 甲殼碎裂＋汁液
    t = t_(.42); c = bp(nz(len(t)), 900, 6500) * np.exp(-t * 60); q = np.zeros(len(t))
    for _ in range(9): a = int(R.uniform(0, .16) * SR); m = len(t) - a; q[a:] += bp(nz(m), 300, R.uniform(900, 2600)) * np.exp(-t[:m] * R.uniform(40, 110)) * R.uniform(.3, 1)
    f = R.uniform(900, 1500) * np.exp(-t * 9) + 160; return c * .7 + q + .5 * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 16) * (1 + .5 * np.sin(2 * np.pi * 70 * t))
def hatch(): t = t_(1.1); f = 180 + 420 * t ** 1.5; x = saw(np.cumsum(f * (1 + .06 * np.sin(2 * np.pi * 31 * t))) / SR); return rev(bp(x, 150, 2400) * np.sin(np.pi * t / 1.1) ** 2 + bp(nz(len(t)), 500, 3000) * np.exp(-((t - .8) / .07) ** 2) * 1.5, .8)
def roar(d, f0, up):   # 王蟲嘶吼：低頻喉音＋不和諧金屬尖嘯
    t = t_(d); e = np.clip(t / .25, 0, 1) * np.clip((d - t) / (d * .45), 0, 1) ** 1.3; f = f0 * (1 + up * np.sin(np.pi * t / d)) * (1 + .03 * bp(nz(len(t)), 1, 14) * 6); x = 0
    for r, a in ((1, 1), (1.49, .7), (2.03, .55), (.5, .9)): x = x + a * np.tanh(2.2 * saw(np.cumsum(f * r) / SR + .13 * r))
    x = bp(x * (1 + .7 * np.sin(2 * np.pi * np.cumsum(23 + 14 * np.sin(2 * np.pi * .7 * t)) / SR)), 45, 1500); s = 0
    for r in (5.3, 7.1, 9.7): s = s + np.sin(2 * np.pi * np.cumsum(f * r * (1 + .02 * np.sin(2 * np.pi * 6 * t))) / SR + 3 * np.sin(2 * np.pi * np.cumsum(f * .5) / SR))
    return rev((x / np.abs(x).max() + .22 * s * np.clip(np.sin(np.pi * t / d), 0, 1) ** 3 + bp(nz(len(t)), 200, 1800) * .12) * e, 2.4, .5)
def charge(): d = 2.4; t = t_(d); f = 60 * 2 ** (t / d * 3.2); x = np.sin(2 * np.pi * np.cumsum(f) / SR) + .6 * np.sin(2 * np.pi * np.cumsum(f * 1.503) / SR) + .4 * saw(np.cumsum(f * .5) / SR); g = np.sin(2 * np.pi * np.cumsum(9 + 30 * t / d) / SR) * .4 + .6; return rev((x * g + bp(nz(len(t)), 1500, 7000) * .5 * (t / d) ** 2) * (t / d) ** 1.4, .9)
os.makedirs(sys.argv[1], exist_ok=True); save('swarm_loop', loop(), .6); [save(f'swarm_die_{i}', die(i)) for i in (1, 2, 3)]; save('swarm_hatch', hatch()); save('king_roar', roar(4.2, 52, .55)); save('king_hurt', roar(1.9, 78, .9)); save('king_charge', charge())
