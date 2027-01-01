"""陸戰動態配樂（R25）：用 VSCO 2 Community Edition 的真實管弦樂取樣（CC0，作者 Samulis，經 FSD50K）演奏自行創作的曲子。
D 小調、120 BPM、16 小節（32 秒）無縫循環。三層同步：0 潛行（弦樂長音、法國號動機）1 交戰（大提琴頓弓、低音銅管、鼓）2 高潮（長號小號主題、定音鼓、小提琴）。
用法：python score.py fetch <原始夾> <FSD50K 中繼資料夾>；python score.py <原始夾> <godot-rift/assets/music>"""
import sys, os, re, json, subprocess, tempfile, numpy as np, scipy.signal as sg, soundfile as sf
SR = 44100; BPM = 120; B = 60 / BPM; BAR = 4 * B; H = os.path.dirname(os.path.abspath(__file__))
N = dict(C=0, D=2, E=4, F=5, G=7, A=9, B=11); midi = lambda s: 12 * (int(s[-1]) + 1) + N[s[0]] + (1 if '#' in s else 0)
INS = {'vc_sp': 'Cello Section - spiccato', 'vc_tr': 'Cello Section - tremolo', 'vc_su': 'Cello Section - vibrato sustain', 'va_su': 'Viola Section - vibrato sustain', 'va_sp': 'Viola Section - spiccato', 'vn_sp': 'Violin Section - spiccato', 'vn_su': 'Violin Section - vibrato sustain', 'vn_tr': 'Violin Section - tremolo', 'tb_su': 'Tenor Trombone - vibrato sustain', 'tb_st': 'Tenor Trombone - staccato', 'ot_su': 'OldTrombone', 'tu_st': 'Tuba - staccato', 'tu_su': 'Tuba - sustain', 'hn_st': 'F Horn - staccato', 'hn_su': 'F Horn - sustain', 'tp_su': 'Trumpet - vibrato sustain', 'tp_st': 'Trumpet - staccato', 'tm': 'Timpani - ', 'tm_r': 'Timpani - rolls'}
if sys.argv[1] == 'fetch':
    C = json.load(open(sys.argv[3] + '/cc0.json')); os.makedirs(sys.argv[2], exist_ok=True); M = {}
    for i, x in C.items():
        if x['uploader'] != 'Samulis': continue
        for k, p in INS.items():
            if x['title'].startswith(p) and not (k == 'tm' and 'rolls' in x['title']) and not (k == 'ot_su' and 'Sustain' not in x['title']):
                m = re.search(r'([A-G]#?\d)(?= \(|\)|$)', x['title'])
                if m: M.setdefault(k, []).append([i, midi(m[1]), x['split'], x['title']])
    import concurrent.futures as F; need = {(q[0], q[2]) for v in M.values() for q in v}
    def g(q): p = f'{sys.argv[2]}/{q[0]}.wav'; os.path.exists(p) or subprocess.run(['curl', '-sL', '--retry', '4', '-o', p, f'https://huggingface.co/datasets/Fhrozen/FSD50k/resolve/main/clips/{q[1]}/{q[0]}.wav'])
    with F.ThreadPoolExecutor(12) as e: list(e.map(g, need))
    json.dump(M, open(H + '/samples.json', 'w'), indent=0); print({k: (len(v), min(q[1] for q in v), max(q[1] for q in v)) for k, v in M.items()}, len(need)); sys.exit()
W, OUT = sys.argv[1:3]; M = json.load(open(H + '/samples.json')); rng = np.random.default_rng(3); _c = {}; L = int(16 * BAR * SR)
def load(i):
    if i not in _c:
        y, sr = sf.read(f'{W}/{i}.wav', dtype='float64'); y = y if y.ndim == 1 else y.mean(1); y = y if sr == SR else sg.resample_poly(y, SR, sr); e = np.abs(y); o = int(np.argmax(e > e.max() * .06)); y = y[max(0, o - 120):]; n = int(.03 * SR); r = np.sqrt(np.convolve(y ** 2, np.ones(n) / n, 'same')).max(); _c[i] = y / (r + 1e-9)
    return _c[i]
def f0(y, m):   # 標題的八度偶爾標錯：用自相關驗證，差一個八度就修正
    seg = y[int(.08 * SR):int(.35 * SR)]
    if len(seg) < 4000: return m
    best = m
    a = sg.fftconvolve(seg, seg[::-1])[len(seg) - 1:]; a /= a[0]; sc = {}
    for o in (-12, 0, 12): p = SR / (440 * 2 ** ((m + o - 69) / 12)); k = int(round(p)); sc[o] = a[max(1, k - 3):k + 4].max() if k + 4 < len(a) else -1
    o = max((12, 0, -12), key=lambda q: sc[q] + (.03 if q == 0 else 0)); return m + o if sc[o] > sc[0] + .12 else m
T = {k: [(i, m) for i, m, s, t in v] for k, v in M.items()}
st = {0: np.zeros((L * 2, 2)), 1: np.zeros((L * 2, 2)), 2: np.zeros((L * 2, 2)), 3: np.zeros((L * 2, 2)), 4: np.zeros((L * 2, 2))}; PAN = dict(vc=.35, va=.2, vn=-.4, tb=.3, ot=.35, tu=.15, hn=-.25, tp=.1, tm=0.)
def note(l, ins, t, m, d, g=1., rel=.12):   # l 層、t 拍、m 音高、d 拍長
    c = sorted(T[ins], key=lambda q: abs(q[1] - m)); c = [q for q in c if abs(q[1] - m) <= abs(c[0][1] - m) + 1]; i, mm = c[rng.integers(len(c))]; y = load(i); r = 2 ** ((m - mm) / 12)
    if abs(r - 1) > 1e-3: y = np.interp(np.arange(0, len(y) - 1, r), np.arange(len(y)), y)
    n = int(d * B * SR); R = int(rel * SR)
    if d and n + R < len(y): y = y[:n + R].copy(); y[-R:] *= np.linspace(1, 0, R) ** 1.5
    a = int(max(0, t * B + rng.normal() * .005) * SR); g *= rng.uniform(.9, 1.08); p = PAN[ins[:2]]; y = y[:L * 2 - a]; st[l][a:a + len(y), 0] += y * g * np.sqrt((1 - p) / 2); st[l][a:a + len(y), 1] += y * g * np.sqrt((1 + p) / 2)
def longn(l, ins, t, m, d, g=1.):   # 長音：取樣不夠長就重疊接續
    c = min(T[ins], key=lambda q: abs(q[1] - m)); ln = len(load(c[0])) / SR / B * .8 / 2 ** ((m - c[1]) / 12); a = 0.
    while a < d: q = min(ln, d - a); note(l, ins, t + a, m, q, g, .35); a += max(q - .35, .5)
CH = [('D', 'm'), ('C', ''), ('A#', ''), ('F', ''), ('G', 'm'), ('A#', ''), ('A', ''), ('A', '')] * 2; root = lambda c, o: midi(c[0] + str(o)); third = lambda c: 3 if c[1] else 4
MEL = [(0, 'D4', 3), (3, 'A4', 1), (4, 'G4', 2), (6, 'E4', 2), (8, 'F4', 3), (11, 'D4', 1), (12, 'C5', 3), (15, 'A4', 1), (16, 'A#4', 3), (19, 'A4', 1), (20, 'D5', 3), (23, 'C5', 1), (24, 'C#5', 4), (28, 'A4', 4)]
MEL += [(32 + a, n, d) for a, n, d in [(0, 'D5', 2), (2, 'C5', 1), (3, 'A4', 1), (4, 'C5', 2), (6, 'G4', 2), (8, 'A#4', 2), (10, 'A4', 1), (11, 'F4', 1), (12, 'A4', 4), (16, 'G4', 1.5), (17.5, 'A4', .5), (18, 'A#4', 2), (20, 'D5', 3), (23, 'E5', 1), (24, 'E5', 2), (26, 'C#5', 2), (28, 'D5', 2), (30, 'C#5', 2)]]
for b, c in enumerate(CH):
    t = b * 4; r2, r3 = root(c, 2), root(c, 3); r2 = r2 if r2 < 46 else r2 - 12; q = third(c)
    # 0 潛行
    longn(0, 'vc_su', t, r2 + 12 if r2 < 40 else r2, 4, .55); longn(0, 'vc_tr', t, r2 + 7 + 12 - (12 if r2 > 41 else 0), 4, .28); longn(0, 'va_su', t, r3 + q, 4, .34); longn(0, 'va_su', t, r3 + 7, 4, .30)
    if b % 4 == 0: note(0, 'tm', t, 38, 4, .5, 1.)
    # 1 交戰：大提琴頓弓十六分音符骨架
    pat = [0, 0, 7, 0, 12, 0, 7, 10 if c[1] else 9, 0, 0, 7, 0, 12, 7, q, 2]
    for s, iv in enumerate(pat): note(1, 'vc_sp', t + s * .25, r2 + iv + (0 if r2 >= 36 else 12), .25, (1.15 if s % 4 == 0 else .62 if s % 2 else .8) * .62)
    for s in (0, 1.5, 3): note(1, 'tu_st', t + s, r2 if r2 > 33 else r2 + 12, .5, .62)
    for s in (0, 1, 1.5, 2, 3, 3.5): note(1, 'va_sp', t + s, r3 + (q if s in (1, 3) else 7), .25, .34)
    for s, g in ((0, 1.), (1.5, .55), (2, .8), (3.5, .5)): note(1, 'tm', t + s, 38 if s != 2 else 33 + 12, 1, .55 * g, .5)
    # 2 高潮：銅管和弦＋快速小提琴
    for s, d in ((0, 1.4), (1.5, .4), (2, 1.8)): [note(2, 'tb_su' if d > 1 else 'tb_st', t + s, r3 + iv, d, .46) for iv in (0, 7)]; note(2, 'tu_su' if d > 1 else 'tu_st', t + s, r2 if r2 > 33 else r2 + 12, d, .6)
    note(2, 'hn_st', t, r3 + q + 12, .6, .34)
    for s in range(16): note(2, 'vn_sp', t + s * .25, root(c, 4) + (0, q, 7, 12, 7, q, 0, q, 7, 12, q + 12, 12, 7, q, 7, 12)[s], .25, .30 if s % 4 else .42)
    for s, g in ((0, 1.), (.75, .5), (1.5, .75), (2, 1.), (2.75, .5), (3, .7), (3.5, .8)): note(2, 'tm', t + s, 38 if s < 2 else 41, .8, .85 * g, .4)
    if b % 8 == 7: [note(2, 'tm', t + 2 + k * .25, 45, .25, .35 + .09 * k, .2) for k in range(8)]
for a, n, d in MEL:
    m = midi(n); longn(2, 'tp_su', a, m, d, .40); longn(2, 'tb_su', a, m - 12, d, .50)
    if a < 32 and d >= 2: longn(0, 'hn_su' if 'hn_su' in T else 'tb_su', a, m - 12 if m > 65 else m, d, .20)
# 3 重型（R63）：連段拉長、壓力最大時疊上去。失真的低音大提琴＋低音號當「金屬節奏吉他」，鼓用陸戰音效的 CC0 撞擊與金屬錄音（環境變數 SFXRAW＝fetch.py 的輸出夾）
PK = json.load(open(H + '/../sfx/picks.json')); SR_ = os.environ.get('SFXRAW', ''); _h = {}
def hitx(role, k, ln, pitch, hp=None, lp=None):
    key = (role, k, ln, pitch)
    if key not in _h:
        y, sr = sf.read(f'{SR_}/{PK[role][k % len(PK[role])]}.wav', dtype='float64'); y = y if y.ndim == 1 else y.mean(1); y = y if sr == SR else sg.resample_poly(y, SR, sr); n = int(.005 * SR); e = np.sqrt(np.convolve(y ** 2, np.ones(n) / n, 'same')); o = max(0, int(np.argmax(e)) - int(.006 * SR)); y = y[o:o + int(ln * pitch * SR) + 8]; y = np.interp(np.arange(0, len(y) - 1, pitch), np.arange(len(y)), y)[:int(ln * SR)]
        if hp: y = sg.sosfilt(sg.butter(2, hp, 'high', fs=SR, output='sos'), y)
        if lp: y = sg.sosfilt(sg.butter(2, lp, 'low', fs=SR, output='sos'), y)
        y *= np.linspace(1, 0, len(y)) ** 1.6; _h[key] = y / (np.abs(y).max() + 1e-9)
    return _h[key]
def drum(t, y, g, pan=0.): a = int(t * B * SR); y = y[:L * 2 - a] * g * rng.uniform(.92, 1.06); st[4][a:a + len(y), 0] += y * np.sqrt((1 - pan) / 2); st[4][a:a + len(y), 1] += y * np.sqrt((1 + pan) / 2)
tk = np.arange(int(.22 * SR)) / SR; KICK = np.sin(2 * np.pi * np.cumsum(46 + 130 * np.exp(-tk * 42)) / SR) * np.exp(-tk * 15)
RIFF = [[0, 0, None, 0, 0, None, 0, 3, 0, 0, None, 0, 6, None, 5, 3], [0, 0, None, 0, 0, None, 0, 7, 0, 0, None, 0, 8, 7, 5, 3]]
if SR_:
    for b, c in enumerate(CH):
        t = b * 4; r2 = root(c, 2); r2 = r2 if r2 < 44 else r2 - 12
        for s, iv in enumerate(RIFF[b % 2]):
            if iv is None: continue
            ac = s % 8 in (0, 3) or iv; g = .9 if ac else .6; m = r2 + iv
            note(3, 'vc_sp', t + s * .25, m + (0 if m >= 36 else 12), .30 if ac else .16, g, .03); note(3, 'tu_st', t + s * .25, max(m, 28), .24 if ac else .14, g * .7, .03)
            if ac: note(3, 'vc_sp', t + s * .25, m + 7 + (0 if m >= 36 else 12), .28, g * .7, .03)
        for s in ((0, .75, 1.5, 2.5, 2.75) if b % 2 == 0 else (0, .25, .75, 1.5, 2.25, 2.5, 3.25)): drum(t + s, KICK, 1.); drum(t + s, hitx('thud', 1, .12, 1.1, 60, 3500), .45)
        for s in (1, 3): drum(t + s, hitx('metal_hit', 1, .30, .9, 180), .75, .05); drum(t + s, hitx('gun_heavy', 2, .22, 1.1, 300), .5, -.05); drum(t + s, hitx('thud', 3, .18, 1.3, 90), .6)
        for s in range(8): drum(t + s * .5 + .25, hitx('click', 2, .05, 1.4, 3000), .16, .3); drum(t + s * .5, hitx('blade', 3, .12, 1.6, 3500), .10, -.3)
        if b % 4 == 3: [drum(t + 3 + k * .25, hitx('metal_hit', 2 + k % 3, .25, .7 + .08 * k, 120), .5 + .08 * k, -.3 + .2 * k) for k in range(4)]
        if b % 8 == 0: drum(t, hitx('boom_l', 1, 1.6, .9, 40), .8)
    gt = st[3]; gt = gt / np.abs(gt).max(); o = np.zeros_like(gt)
    for ch in (0, 1): x = sg.sosfilt(sg.butter(2, [70, 3200], 'band', fs=SR, output='sos'), gt[:, ch] * .7 + gt[:, 1 - ch] * .3); x = np.tanh(x * 26 + .25) - np.tanh(.25); x = np.roll(x, ch * int(.011 * SR)); x = sg.sosfilt(sg.butter(4, [90, 4300], 'band', fs=SR, output='sos'), x); bq = sg.iirpeak(1700, 1.1, fs=SR); o[:, ch] = x + .5 * sg.lfilter(*bq, x)
    lo = sg.sosfilt(sg.butter(3, 130, 'low', fs=SR, output='sos'), gt.mean(1)); st[3] = o * .42 + lo[:, None] * 1.1 + np.tanh(st[4] * 1.5) * .95
def hall(x, wet, TT=2.4):
    r = np.random.default_rng(1); n = int(TT * SR); t = np.arange(n) / SR; o = np.zeros_like(x)
    for c in (0, 1): ir = r.standard_normal(n) * np.exp(-6.9 * t / TT) * np.minimum(1, t / .018); ir = sg.sosfilt(sg.butter(2, [160, 4800], 'band', fs=SR, output='sos'), ir); ir /= np.sqrt((ir ** 2).sum()); o[:, c] = x[:, c] + wet * sg.fftconvolve(x[:, c], ir)[:len(x)]
    return o
os.makedirs(OUT, exist_ok=True); mixd = []
for l, wet, hp in ((0, .55, 40), (1, .30, 38), (2, .40, 36), *(((3, .07, 34),) if SR_ else ())):
    x = np.vstack([st[l]])[:L * 2]; x = hall(x, wet); x = x[:L] + x[L:L * 2]; x = sg.sosfilt(sg.butter(2, hp, 'high', fs=SR, output='sos'), np.vstack([x[-SR:], x]), axis=0)[SR:]   # 尾音疊回開頭＝無縫
    mixd.append(x)
pk = np.abs(sum(mixd[:3])).max(); g = [1.5, 1., 1.]
if SR_: g.append(pk / 2.1 * .95 / np.abs(mixd[3]).max() * 1.5)
for l, x in enumerate(mixd):
    x = np.tanh(x * g[l] * 2.1 / pk); w = tempfile.mktemp('.wav'); sf.write(w, x, SR); subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', w, '-c:a', 'libvorbis', '-b:a', '112k', f'{OUT}/field_{l}.ogg'], check=True); os.remove(w); print(l, 'RMS', round(20 * np.log10(np.sqrt((x ** 2).mean())), 1), '峰', round(np.abs(x).max(), 2))
x = np.vstack([np.tanh(sum(m * q * g[k] for k, (m, q) in enumerate(zip(mixd, v))) * 2.1 / pk) for v in ((1, 0, 0), (1, 1, 0), (1, 1, 1), *(((.5, 1, 0, 1), (.5, 1, 1, 1)) if SR_ else ()))]); sf.write(OUT + '/preview.wav', x, SR)
