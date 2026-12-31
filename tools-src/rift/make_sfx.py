"""裂谷陸戰音效：全部用 numpy 合成，輸出 mp3。用法：python make_sfx.py <輸出夾>"""
import numpy as np, subprocess, sys, os, wave, tempfile
SR = 44100; rng = np.random.default_rng(4)
def T(d): return np.arange(int(SR * d)) / SR
def nz(d): return rng.uniform(-1, 1, int(SR * d))
try:
    from scipy.signal import butter, sosfilt, fftconvolve
    def flt(x, lo=None, hi=None, o=2):
        if lo and hi: return sosfilt(butter(o, [lo, hi], 'band', fs=SR, output='sos'), x)
        return sosfilt(butter(o, lo or hi, 'high' if lo else 'low', fs=SR, output='sos'), x)
except ImportError: raise SystemExit('需要 scipy')
def env(d, a=.003, k=6.): t = T(d); return np.minimum(1, t / a) * np.exp(-t * k)
def sweep(d, f0, f1, c=1.): t = T(d) / d; f = f0 * (f1 / f0) ** (t ** c); return np.sin(2 * np.pi * np.cumsum(f) / SR)
def sat(x, k=2.): return np.tanh(x * k) / np.tanh(k)
def mix(*L): n = max(len(x) + int(o * SR) for x, o in L); y = np.zeros(n); [y.__setitem__(slice(int(o * SR), int(o * SR) + len(x)), y[int(o * SR):int(o * SR) + len(x)] + x) for x, o in L]; return y
def rev(x, d=.5, m=.25):   # 簡單殘響
    n = nz(d) * np.exp(-T(d) * 7 / d); y = fftconvolve(x, n)[:len(x) + int(.6 * d * SR)]; y /= max(1e-6, np.abs(y).max()); z = np.zeros(len(y)); z[:len(x)] = x; return z + y * m * np.abs(x).max()
def boom(d, f0=90, f1=28, k=5): return sat(sweep(d, f0, f1, .5) * env(d, .002, k), 3)
def crack(d, k=40): return flt(nz(d), 1800) * env(d, .0006, k)
def flame(d, a=.02, k=5, lo=120, hi=2600): x = flt(nz(d), lo, hi); m = 1 + .5 * flt(nz(d), None, 24) * 9; return x * m * env(d, a, k)
def jet(d, a=.03, k=4): return sat(flame(d, a, k, 90, 3800) * 1.4 + flt(nz(d), 3000, 9000) * env(d, a, k * 1.6) * .35, 1.6)
def metal(d, F, k=12): t = T(d); return sum(np.sin(2 * np.pi * f * t + i) * np.exp(-t * k * (1 + i * .35)) / (1 + i * .5) for i, f in enumerate(F))
S = {}
for i in range(3): S[f'rift_shot_{i+1}'] = rev(mix((sat(sweep(.16, 1500 + 160 * i, 240, .45) * env(.16, .001, 22), 2) * .8, 0), (crack(.05, 80) * .5, 0), (boom(.18, 190, 60, 18) * .7, 0)), .25, .15)
S['rift_shot_mid'] = rev(mix((sat(sweep(.4, 1100, 90, .4) * env(.4, .001, 9), 3) * .8, 0), (crack(.1, 40) * .7, 0), (boom(.5, 150, 38, 8), 0), (jet(.4, .004, 9) * .5, 0)), .5, .25)
S['rift_shot_big'] = rev(mix((sat(sweep(.9, 900, 45, .35) * env(.9, .001, 4.5), 4) * .8, 0), (crack(.16, 24) * .9, 0), (boom(1.2, 120, 24, 3.6) * 1.2, 0), (jet(1., .004, 4.5) * .7, 0)), 1., .35)
t = T(1.5); S['rift_charge'] = (np.sin(2 * np.pi * np.cumsum(180 * 5 ** (t / 1.5)) / SR) * .5 + np.sin(2 * np.pi * np.cumsum(361 * 5 ** (t / 1.5)) / SR) * .25 + flt(nz(1.5), 1500, 6000) * .18 * t) * np.minimum(1, t / .15) * (1 - np.maximum(0, t - 1.38) / .12)
S['rift_ready'] = rev(metal(.35, [1320, 1980, 2640], 10) * .6, .3, .3)
for i in range(3): S[f'rift_dash_{i+1}'] = rev(mix((jet(.55, .012, 6.5), 0), (boom(.3, 160 + 20 * i, 45, 11) * .7, 0), (flt(nz(.4), 700, 5000) * np.sin(np.pi * np.minimum(1, T(.4) / .4)) ** 2 * .3, .02)), .3, .15)
S['rift_jump'] = jet(.35, .008, 9) * .8; S['rift_spool'] = mix((flt(nz(.4), 300, 3000) * (T(.4) / .4) ** 2 * .7, 0), (sweep(.4, 300, 1500, 1.4) * (T(.4) / .4) ** 2 * .25, 0))
for i in range(3): S[f'rift_swing_{i+1}'] = mix((flt(nz(.24), 500, 3600 + 500 * i) * np.sin(np.pi * T(.24) / .24) ** 3, 0), (flame(.3, .03, 9) * .6, .02))
for i in range(4): S[f'rift_punch_{i+1}'] = rev(mix((boom(.32, 150 + 18 * i, 40, 11) * 1.2, 0), (crack(.07, 60), 0), (metal(.2, [310 + 40 * i, 730, 1190], 24) * .35, 0), (flame(.5, .004, 7) * .7, .01)), .3, .2)
for i in range(2): S[f'rift_punch_big_{i+1}'] = rev(mix((boom(.9, 130 + 12 * i, 26, 4.6) * 1.4, 0), (crack(.14, 28) * 1.1, 0), (metal(.5, [190, 470, 830, 1410], 9) * .4, 0), (flame(1., .004, 4) * .9, .01)), .7, .3)
S['rift_slam'] = rev(mix((boom(1.6, 110, 20, 2.6) * 1.6, 0), (crack(.2, 18), 0), (flame(1.6, .006, 2.6) * 1., .02), (flt(nz(1.4), 60, 700) * env(1.4, .01, 3) * 1.2, .04)), 1.2, .35)
for i in range(3): S[f'rift_blade_{i+1}'] = rev(mix((flt(nz(.3), 1500, 8000) * np.sin(np.pi * T(.3) / .3) ** 4 * .7, 0), (metal(.7, [880 + 90 * i, 1318, 2093, 3322], 6) * .22, .05), (flame(.5, .02, 6, 400, 4000) * .6, .04)), .5, .3)
S['rift_land'] = mix((boom(.45, 100, 30, 8) * 1.1, 0), (metal(.2, [220, 510], 22) * .25, 0), (flt(nz(.5), 100, 900) * env(.5, .004, 9) * .6, 0))
S['rift_hurt'] = mix((crack(.1, 34) * .8, 0), (metal(.4, [240, 415, 690, 1130], 11) * .6, 0), (boom(.3, 120, 40, 11), 0), (np.sign(np.sin(2 * np.pi * 57 * T(.3))) * flt(nz(.3), 2000) * env(.3, .002, 9) * .35, .04))
S['rift_claw'] = mix(*[(flt(nz(.13), 1200, 6500) * np.sin(np.pi * T(.13) / .13) ** 2 * .9, i * .045) for i in range(3)], (metal(.5, [520, 1240, 2330], 9) * .25, .03))
def scr(d, f0, f1, r=31): t = T(d); f = np.interp(t, [0, d * .2, d], [f0 * .6, f0, f1]) * (1 + .06 * np.sin(2 * np.pi * r * t)); p = np.cumsum(f) / SR; return sat((np.sin(2 * np.pi * p) + .6 * np.sin(4.02 * np.pi * p) + flt(nz(d), 900, 5000) * .8) * (1 + .7 * np.sin(2 * np.pi * r * t)) * np.minimum(1, t / .03) * np.minimum(1, (d - t) / (d * .5)), 1.7)
for i in range(3): S[f'rift_screech_{i+1}'] = rev(scr(.8 + .1 * i, 900 - 120 * i, 420, 27 + 6 * i), .8, .35)
S['rift_stagger'] = rev(mix((scr(.6, 620, 240, 19) * .8, 0), (metal(.6, [660, 990, 1485], 7) * .5, 0)), .5, .3); S['rift_spit'] = mix((flt(nz(.25), 300, 2200) * env(.25, .01, 14), 0), (sweep(.2, 700, 180) * env(.2, .004, 16) * .5, 0))
for i in range(3): S[f'rift_hit_{i+1}'] = mix((flt(nz(.09), 700, 5000) * env(.09, .001, 46), 0), (sweep(.09, 420 + 60 * i, 130) * env(.09, .001, 36) * .8, 0))
for i in range(3): S[f'rift_ally_{i+1}'] = rev(mix((sat(sweep(.2, 900 + 130 * i, 170, .4) * env(.2, .001, 20), 3) * .8, 0), (crack(.06, 60) * .6, 0)), .35, .3)
S['rift_qte'] = metal(.14, [1760, 2640], 30) * .6; S['rift_tick'] = metal(.09, [1480, 2960], 50) * .6; S['rift_qte_ok'] = rev(mix((metal(.3, [988, 1976], 12) * .6, 0), (metal(.4, [1480, 2960], 10) * .6, .05)), .3, .25); S['rift_qte_best'] = rev(mix((metal(.3, [1175, 2350], 12) * .6, 0), (metal(.3, [1568, 3136], 12) * .6, .045), (metal(.6, [2349, 4698], 7) * .6, .09)), .5, .35); S['rift_qte_bad'] = mix((np.sign(np.sin(2 * np.pi * 110 * T(.28))) * .4 * env(.28, .004, 7), 0), (np.sign(np.sin(2 * np.pi * 82 * T(.28))) * .4 * env(.28, .004, 7), .06))
S['rift_duel'] = rev(mix((boom(.8, 80, 30, 4), 0), (flt(nz(.5), 200, 2600) * (T(.5) / .5) ** 3, 0), (metal(1., [146, 220, 293], 3) * .5, .1)), .8, .35); S['rift_down'] = rev(mix((sweep(1.4, 420, 40, .6) * env(1.4, .01, 1.8) * .7, 0), (flt(nz(1.), 80, 1200) * env(1., .01, 4) * .5, 0)), .8, .3)
S['rift_radio'] = mix((flt(nz(.16), 1000, 3800) * env(.16, .002, 14) * .7, 0), (metal(.06, [1900], 40) * .3, .02)); t = T(3.2); S['rift_limit'] = rev(mix((sat(np.sin(2 * np.pi * np.cumsum(70 * 6 ** (t / 3.2)) / SR) * (t / 3.2) ** 1.5, 2) * .6, 0), (jet(3.2, .5, .4) * (t / 3.2), 0), (sum(np.sin(2 * np.pi * f * T(3.)) for f in (261.6, 392, 523.3, 784)) / 4 * env(3., .03, 1.2) * .8, 1.4)), 1.5, .4)
d = 24.; t = T(d); n = lambda lo, hi, f: flt(nz(d), lo, hi) * (.6 + .4 * np.sin(2 * np.pi * f * t + rng.uniform(0, 6))); a = n(30, 120, 1 / 12) * 3 + n(120, 600, 1 / 8) * .9 + n(600, 2400, 1 / 6) * .16
for _ in range(26): q = boom(2.2, rng.uniform(50, 80), 22, 2.4) * rng.uniform(.15, .55); o = int(rng.uniform(0, d - 2.3) * SR); a[o:o + len(q)] += flt(q, None, 340)
for _ in range(46): q = flt(sweep(.16, rng.uniform(500, 1100), 170, .4) * env(.16, .001, 18), None, 1300) * rng.uniform(.04, .12); o = int(rng.uniform(0, d - .3) * SR); a[o:o + len(q)] += q
x = int(2 * SR); w = np.linspace(0, 1, x); a[:x] = a[:x] * w + a[-x:] * (1 - w); S['rift_amb'] = a[:-x]
out = sys.argv[1]
for k, y in S.items():
    y = y / max(1e-6, np.abs(y).max()) * (.5 if k == 'rift_amb' else .82); f = tempfile.mktemp('.wav'); w = wave.open(f, 'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((y * 32767).astype('<i2').tobytes()); w.close(); subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', f, '-codec:a', 'libmp3lame', '-q:a', '4', os.path.join(out, k + '.mp3')], check=True); os.remove(f)
print(len(S), '個音效')
