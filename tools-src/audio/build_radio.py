"""僚機無線電語音（build 55：情感演出版）。Qwen3-TTS 1.7B VoiceDesign（Apache 2.0，離線、免費）→ 無線電處理 → mp3。

準備：python3 -m venv v && v/bin/pip install qwen-tts soundfile scipy opencc-python-reimplemented
      模型 huggingface.co/Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign（4.5 GB；純 CPU 約為語音長度的 2.5 倍時間，可中斷續跑）
  1. 演出：v/bin/python build_radio.py say --model <模型資料夾> --raw <原音資料夾> [--lang zh] [--only final5] [--redo 清單.txt]
  2. 後製：v/bin/python build_radio.py mix --raw <原音資料夾> --out ../../assets/space-war/voice/radio
  3. 文字：python3 build_radio.py text > ../../assets/space-war/v3/legacy/sw-radio-lines.js；python3 build_radio.py godot > ../../godot/data/radio.json
"""
import argparse, json, os, subprocess, sys, tempfile, time, zlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from radio_lines import LINES, CTRL, CAST, CONTROL, MANNER, MANNERS, SWARM, TOMB, SWARM_CAST, JA_SAY, SWARM_TONE
LANGS = {'en': 'English', 'zh': 'Chinese', 'ja': 'Japanese', 'ko': 'Korean'}; SR = 24000; CUT = 8.6


def jobs(lang):
    i = list(LANGS).index(lang)
    for c, L in LINES.items():
        for n, t in enumerate(L):
            for v, who in enumerate(CAST): yield f'{c}{n}_{v}', t[i], f'{who}, on a cockpit radio in the middle of a chaotic, deadly space battle. {t[4]} {MANNERS.get(v, MANNER)}'
    for f, c, n, t, pre, foe in ((f, c, n, t, pre, foe) for pre, T, foe in (('sw', SWARM, 'an endless insect swarm'), ('tb', TOMB, 'a world-destroying colossus and its legion')) for f, C in T.items() for c, L in C.items() for n, t in enumerate(L)):   # 主題台詞：sw＝蟲群、tb＝鐵墓；<陣營>_<類別><句序>_<聲線>
                for v, who in enumerate(SWARM_CAST[f]): yield f'{pre}_{f}_{c}{n}_{v}', t[i], f'{who}, on a cockpit radio in the middle of a desperate space battle against {foe}. {t[4]} {SWARM_TONE[lang]} {MANNER}'
    for k, t in CTRL.items(): yield 'ctrl_' + k, t[i], f'{CONTROL}. {t[4]}'


def kana(t):
    for k in sorted(JA_SAY, key=len, reverse=True): t = t.replace(k, JA_SAY[k])
    return t


def say(a):
    import torch, soundfile as sf, warnings; warnings.filterwarnings('ignore')
    from qwen_tts import Qwen3TTSModel; from opencc import OpenCC
    m = Qwen3TTSModel.from_pretrained(a.model, device_map='cpu', dtype=torch.bfloat16); C = OpenCC('t2s'); redo = set(open(a.redo).read().split()) if a.redo else None; todo = []
    for l in ([a.lang] if a.lang else LANGS):
        os.makedirs(f'{a.raw}/{l}', exist_ok=True)
        for n, t, ins in jobs(l):
            p = f'{a.raw}/{l}/{n}.wav'
            if (a.only and not n.startswith(a.only)) or (redo is not None and f'{l}/{n}' not in redo) or (redo is None and os.path.exists(p)): continue
            s = C.convert(t) if l == 'zh' else kana(t) if l == 'ja' and n[:3] in ('sw_', 'tb_') else t; todo.append((len(t) * (1 if l == 'en' else 3) + (200 if n.startswith('final') else 0), p, s, LANGS[l], ins))
    todo.sort(key=lambda x: (x[3], x[0])); t0 = time.time(); B = 8
    for i in range(0, len(todo), B):
        b = todo[i:i + B]; torch.manual_seed(zlib.crc32(b[0][1].encode()) + int(a.seed)); w, sr = m.generate_voice_design(text=[x[2] for x in b], language=[x[3] for x in b], instruct=[x[4] for x in b], max_new_tokens=260 if any('/sw_' in x[1] or '/tb_' in x[1] for x in b) else 115)
        for x, y in zip(b, w): sf.write(x[1], y, sr)
        print(f'{i + len(b)}/{len(todo)} {time.time() - t0:.0f}s', flush=True)


def radio(x, rng, kind, cut=CUT):
    """無線電：窄頻、壓縮、吼叫時麥克風過載、沙沙底噪、發話鍵；中彈有斷訊，陣亡以爆炸雜訊硬切斷線"""
    import numpy as np, scipy.signal as sg
    bp = lambda y, a, b, o=4: sg.sosfilt(sg.butter(o, [a, b], 'band', fs=SR, output='sos'), y)
    i = np.where(np.abs(x) > 0.02)[0]; x = x[max(0, i[0] - 400):i[-1] + 1800]; boom = kind == 'final'; dirt = {'hit': .4, 'final': .5}.get(kind, .1)
    if boom: x = x[:int(cut * SR)]
    x = bp(x, 165, 3500, 3); e = np.sqrt(sg.lfilter([0.002], [1, -0.998], x ** 2)) + 3e-3; x = x / e ** 0.42; x /= np.percentile(np.abs(x), 99.7); x = np.tanh(x * (1.7 + 1.3 * dirt)); x += .10 * bp(np.sign(x) * x ** 2, 900, 3300)   # 壓縮只做一半：保留耳語與嘶吼的落差
    a, b = int(.09 * SR), int((.55 if boom else .16) * SR); y = np.concatenate([np.zeros(a), x, np.zeros(b)]); n = len(y); t = np.arange(n) / SR; hiss = bp(rng.standard_normal(n), 500, 3600); hiss /= hiss.std()
    if dirt > .3:
        for _ in range(2 if boom else 1): c, w = rng.uniform(.3, .8) * n, rng.uniform(.015, .035) * SR; k = np.exp(-((np.arange(n) - c) / w) ** 4); y = y * (1 - .8 * k); hiss = hiss * (1 + 3 * k)
        y *= 1 + .03 * np.sin(2 * np.pi * (11 + 5 * np.sin(t * 3)) * t)
    g = np.full(n, .016 + .022 * dirt)
    if boom:                                                              # 斷線：最後 0.3 秒雜訊湧上，爆出一聲，全黑
        c = a + len(x); r = int(.30 * SR); g[c - r:c] += .30 * np.linspace(0, 1, r) ** 2; y[c - r:c] *= np.linspace(1, .55, r); d = np.arange(n - c) / SR; g[c:] = .85 * np.exp(-d / .055); y[c:] += .5 * np.tanh(3 * bp(rng.standard_normal(n - c + 400), 300, 1400)[400:]) * np.exp(-d / .09)
    y += hiss * g
    for at, q, d in ((0, .35, .010),) + (() if boom else ((n - int(.13 * SR), .42, .045),)): m = min(int(d * 5 * SR), n - at); y[at:at + m] += q * bp(rng.standard_normal(m + 400), 700, 3400)[400:] * np.exp(-np.arange(m) / (d * SR))
    f = int(.012 * SR); y[:f] *= np.linspace(0, 1, f); y[-f:] *= np.linspace(1, 0, f); w = min(len(x), SR // 2); cs = np.concatenate([[0.], np.cumsum(x ** 2)]); q = ((cs[w:] - cs[:-w]) / w)[::200].max() ** .5; return y * (.21 / q)   # 以最激動的半秒對齊響度


def mix(a):
    import numpy as np, soundfile as sf
    n = 0
    for l in LANGS:
        os.makedirs(f'{a.out}/{l}', exist_ok=True); keep = set()
        for name, _, _ in jobs(l):
            keep.add(name + '.mp3'); p = f'{a.raw}/{l}/{name}.wav'
            if not os.path.exists(p) or (a.only and not name.startswith(a.only)): continue
            x, sr = sf.read(p); assert sr == SR; kind = 'ctrl' if name.startswith('ctrl') else name.rstrip('0123456789_').split('_')[-1]; y = np.clip(radio(x, np.random.default_rng(zlib.crc32(name.encode())), kind, 19. if name[:3] in ('sw_', 'tb_') else CUT), -.98, .98)
            with tempfile.NamedTemporaryFile(suffix='.wav') as w: sf.write(w.name, y, SR); subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', w.name, '-ac', '1', '-c:a', 'libmp3lame', '-b:a', '40k', f'{a.out}/{l}/{name}.mp3'], check=True)
            n += 1
        for f in os.listdir(f'{a.out}/{l}'):
            if f not in keep: os.remove(f'{a.out}/{l}/{f}')
    print(n, '句')


def table():   # 每句：[英, 中, 日, 韓, 標記]
    g = lambda t: [*t[:4], t[5] if len(t) > 5 else '']
    return {c: [g(t) for t in L] for c, L in LINES.items()}, {k: {f: {c: [g(t) for t in L] for c, L in C.items()} for f, C in T.items()} for k, T in (('swarm', SWARM), ('tomb', TOMB))}


def text(a):
    base, theme = table(); J = lambda o: json.dumps(o, ensure_ascii=False).replace('], [', '],\n  [')
    print('/* 由 tools-src/audio/build_radio.py text 產生，請改 radio_lines.py：無線電畫面文字（與語音同一份來源） */\n\'use strict\';')
    print('{ const L_ = ' + J(base) + ';')
    print('  const T_ = ' + J(theme) + ';')
    print('  const tr = ([en, zh, ja, ko, tag]) => { STATIC_TR[en] = [ja, ko]; return [en, zh, tag]; };')
    print('  for (const c in L_) RADIO[c] = L_[c].map(tr);')
    print('  RADIO.theme = {}; for (const k in T_) { RADIO.theme[k] = {}; for (const f in T_[k]) { RADIO.theme[k][f] = {}; for (const c in T_[k][f]) RADIO.theme[k][f][c] = T_[k][f][c].map(tr); } } }')


def godot(a):   # python3 build_radio.py godot > ../../godot/data/radio.json
    base, theme = table(); print(json.dumps({**base, 'theme': theme}, ensure_ascii=False))


if __name__ == '__main__':
    ap = argparse.ArgumentParser(); ap.add_argument('do', choices=['say', 'mix', 'text', 'godot']); [ap.add_argument('--' + k) for k in ('model', 'raw', 'out', 'lang', 'only', 'redo')]; ap.add_argument('--seed', default=0); a = ap.parse_args(); globals()[a.do](a)
