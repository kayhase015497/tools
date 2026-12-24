"""僚機無線電語音（英文，build 53）。語音合成：Kokoro-82M（Apache 2.0，離線、免費）→ 無線電處理 → mp3。

準備（只需一次）：
  python3 -m venv v && v/bin/pip install kokoro-onnx soundfile scipy
  模型與聲線：https://huggingface.co/onnx-community/Kokoro-82M-v1.0-ONNX （onnx/model.onnx、voices/<名稱>.bin）
用法：v/bin/python build_radio.py --model model.onnx --voices voices/ --out ../../assets/space-war/voice/radio [--only lock]
檔名：<類別><句序>_<聲線序>.mp3；句序必須與 battle-core.js 的 RADIO、sw-launch.js／sw-dock.js 的 LAUNCH_RADIO 一致。
"""
import argparse, json, os, subprocess, tempfile, zlib
import numpy as np, scipy.signal as sg, soundfile as sf

PILOTS = ['am_michael', 'af_bella', 'am_fenrir', 'bf_emma', 'am_echo', 'bm_george']     # 每位僚機固定一種聲線
CONTROL = 'af_heart'                                                                      # 太空站管制
LINES = {   # 合成用的文字：與畫面文字同義同字，只調整標點讓語氣自然
    'lock': ['Tally ho! Target locked.', 'Radar lock. Engaging!', "I've got him in my sights.", 'Locked on! Fox two!'],
    'pursue': ['On his tail, pushing in!', "Chasing! Don't let him break away!", 'Breaking left, following the bandit.', 'Closing in! Almost in range.'],
    'hit': ["I'm hit! Systems failing!", 'Taking fire! Shields down!', 'Hull breach! I need cover!', "They're all over me! Somebody help!"],
    'final': ['Going down... Tell them, we held the line.', "Can't hold it... It's been an honor.", "Mayday, mayday! I've lost control!", 'Engines are gone... So long, everyone.', 'Tell my wingmate... I kept my promise.'],
    'kill': ['Splash one!', 'Target destroyed, moving on.', "Got him! Who's next?"],
}
CTRL = {'lift': 'Rail one is yours. Lifting you up.', 'ready': 'Doors open, lane is clear. Push the throttle when ready.', 'out': 'Good launch. Good hunting.',
        'dock': 'Hook caught. Welcome back.', 'parked': 'Refit under way. Missiles and hull, coming up.', 'drone': 'Hold steady. Loading missiles.'}
SPEED = dict(lock=1.08, pursue=1.1, hit=1.12, final=0.98, kill=1.12)
SR = 24000


def bp(x, a, b, o=4): return sg.sosfilt(sg.butter(o, [a, b], 'band', fs=SR, output='sos'), x)


def radio(x, rng, dirt):
    """無線電：窄頻、壓縮、輕微失真、沙沙底噪、開關機的喀聲；dirt 0 乾淨～1 機體重創（斷訊）"""
    i = np.where(np.abs(x) > 0.01)[0]; x = x[max(0, i[0] - 400):i[-1] + 1800]
    x = bp(x, 320, 3300); e = np.sqrt(sg.lfilter([0.004], [1, -0.996], x ** 2)) + 1e-3; x = x / e ** 0.55; x /= np.abs(x).max()
    x = np.tanh(x * (2.0 + 2.2 * dirt)); x += 0.10 * bp(np.sign(x) * x ** 2, 900, 3300)
    a, b = int(.09 * SR), int(.16 * SR); y = np.concatenate([np.zeros(a), x, np.zeros(b)]); n = len(y); t = np.arange(n) / SR
    hiss = bp(rng.standard_normal(n), 500, 3600); hiss /= hiss.std()
    if dirt > .3:                                                         # 斷訊：短暫掉到只剩雜訊，不落在頭尾
        for _ in range(int(1 + dirt * 2)):
            c, w = rng.uniform(.25, .85) * n, rng.uniform(.018, .045) * SR; k = np.exp(-((np.arange(n) - c) / w) ** 4); y = y * (1 - .85 * k); hiss = hiss * (1 + 3 * k)
        y *= 1 + .10 * dirt * np.sin(2 * np.pi * (11 + 5 * np.sin(t * 3)) * t)
    y += hiss * (.016 + .022 * dirt)
    for at, g, d in ((0, .35, .010), (n - int(.13 * SR), .42, .045)):       # 按下與放開發話鍵
        m = int(d * 5 * SR); m = min(m, n - at); y[at:at + m] += g * bp(rng.standard_normal(m + 400), 700, 3400)[400:] * np.exp(-np.arange(m) / (d * SR))
    f = int(.012 * SR); y[:f] *= np.linspace(0, 1, f); y[-f:] *= np.linspace(1, 0, f); return y * (.16 / np.sqrt((x ** 2).mean())) if len(x) else y


def main():
    ap = argparse.ArgumentParser(); [ap.add_argument('--' + k, required=k != 'only') for k in ('model', 'voices', 'out', 'only')]; a = ap.parse_args()
    from kokoro_onnx import Kokoro
    names = sorted(set(PILOTS + [CONTROL])); tmp = tempfile.mkdtemp(); vp = os.path.join(tmp, 'voices.npz'); np.savez(vp, **{n: np.fromfile(os.path.join(a.voices, n + '.bin'), np.float32).reshape(-1, 1, 256) for n in names})
    K = Kokoro(a.model, vp); os.makedirs(a.out, exist_ok=True); mp = os.path.join(a.out, 'manifest.json'); man = json.load(open(mp)) if a.only and os.path.exists(mp) else {}
    jobs = [(f'{c}{i}_{v}', t, vo, SPEED[c], {'hit': .4, 'final': .9}.get(c, .1)) for c, L in LINES.items() for i, t in enumerate(L) for v, vo in enumerate(PILOTS)] + [('ctrl_' + k, t, CONTROL, 1.08, .0) for k, t in CTRL.items()]
    for name, text, vo, sp, dirt in jobs:
        if a.only and not name.startswith(a.only): continue
        x, sr = K.create(text, voice=vo, speed=sp, lang='en-gb' if vo[0] == 'b' else 'en-us'); assert sr == SR
        y = np.clip(radio(np.asarray(x, float).ravel(), np.random.default_rng(zlib.crc32(name.encode())), dirt), -.98, .98); w = os.path.join(tmp, name + '.wav'); sf.write(w, y, SR)
        subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', w, '-ac', '1', '-c:a', 'libmp3lame', '-b:a', '40k', os.path.join(a.out, name + '.mp3')], check=True); man[name] = round(len(y) / SR, 2)
    json.dump(man, open(mp, 'w'), indent=0, sort_keys=True); print(len(man), '句')


main()
