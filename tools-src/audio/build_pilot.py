"""（build 85 起遊戲只用呼吸類：gasp、panic、drift、last；慘叫等已依使用者要求移除，不要再輸出進遊戲）
玩家駕駛的非語言聲音（build 56）：倒抽氣、急喘、掙扎、驚叫、嗆咳、臨終呼吸。沒有台詞。
  演出：v/bin/python build_pilot.py say --model <Qwen3-TTS VoiceDesign 資料夾> --raw <資料夾> [--takes 8]
  後製：v/bin/python build_pilot.py mix --raw <資料夾> --pick pick.json --out ../../assets/space-war/voice/pilot
每種先錄多次，再依量測（有沒有唸出字、響度起伏、長度）挑選；挑選結果寫在 pick.json。"""
import argparse, json, os, subprocess, tempfile, time, zlib
SR = 24000
WHO = {'m': 'A man in his early thirties', 'f': 'A woman in her late twenties'}
BASE = ' recorded extremely close inside a sealed flight helmet. Purely non-verbal human sounds, NO words, no speech, no narration. Raw, realistic, like a brutal Hollywood war film.'
CUES = {   # 名稱: (文字, 演出指示, 最多 token)
 'gasp': ('Hhhah!', 'One sudden, sharp, terrified gasp: sucking in air through the mouth in shock, then holding the breath.', 20),
 'cry': ('Ah! Hah!', 'A short startled cry of alarm punched out of the lungs by a violent impact, followed by a shaky inhale.', 26),
 'panic': ('Hah... hah... hah... hah... hah...', 'Hyperventilating in mortal panic: fast, shallow, trembling breaths, small whimpers leaking out.', 55),
 'strain': ('Nngh! Hnngh! Nnnngh!!', 'Straining with all their strength, teeth clenched, desperate grunts of physical effort while being dragged away, holding on for dear life.', 45),
 'pull': ('Hngh! ... Hngh! ... HNNGH!!', 'Yanking a jammed lever again and again: three separate violent grunts of effort, each more desperate, with panicked breaths between.', 55),
 'scream': ('Aaaaaaaaaaaaaaah!!', 'One long, raw, throat-tearing scream of pure terror that keeps going for several seconds, as if being ripped out into space.', 60),
 'burn': ('Aah! Aaagh! Aaaaaaaagh!!', 'Being burned alive: frantic cries of agony, coughing, building into an unbearable scream.', 65),
 'choke': ('Hkk... hhk... kuh... hhh...', 'Mortally wounded in the chest: choking, wet coughing, gurgling, struggling for each breath, growing weaker and weaker.', 70),
 'drift': ('Hhh... haaah... hhh... haaah... hhh...', 'Alone and running out of air: slow, ragged, shivering breaths, each one weaker and further apart, quiet sobs of despair.', 90),
 'last': ('Haaaaah...', 'One final long, trembling exhale as life leaves the body, fading into nothing.', 32),
}


def say(a):
    import torch, soundfile as sf, warnings; warnings.filterwarnings('ignore'); from qwen_tts import Qwen3TTSModel
    m = Qwen3TTSModel.from_pretrained(a.model, device_map='cpu', dtype=torch.bfloat16); os.makedirs(a.raw, exist_ok=True); t0 = time.time(); J = [(c, g) for c in CUES for g in WHO if not a.only or c in a.only.split(',')]
    for c, g in J:
        t, ins, mx = CUES[c]; n = int(a.takes); torch.manual_seed(zlib.crc32((c + g + str(a.seed)).encode())); w, sr = m.generate_voice_design(text=[t] * n, language=['English'] * n, instruct=[WHO[g] + ',' + BASE + ' ' + ins] * n, max_new_tokens=mx)
        for i, y in enumerate(w): sf.write(f'{a.raw}/{c}_{g}_{int(a.base) + i}.wav', y, sr)
        print(c, g, f'{time.time() - t0:.0f}s', flush=True)


def mix(a):   # 頭盔裡的聲音：貼近、微悶、極短的面罩反射；不加無線電雜訊
    import numpy as np, scipy.signal as sg, soundfile as sf
    P = json.load(open(a.pick)); os.makedirs(a.out, exist_ok=True); [os.remove(f'{a.out}/{f}') for f in os.listdir(a.out)]; man = {}
    ir = np.zeros(int(.07 * SR)); ir[0] = 1; r = np.random.default_rng(4)
    for d, g in ((.0011, .42), (.0019, -.30), (.0032, .24), (.0053, -.16), (.0088, .10)): ir[int(d * SR)] += g
    ir[200:] += r.standard_normal(len(ir) - 200) * np.exp(-np.arange(len(ir) - 200) / (.012 * SR)) * .03
    for c in CUES:
        for g in WHO:
            for k, i in enumerate(P[f'{c}_{g}']):
                x, sr = sf.read(f'{a.raw}/{c}_{g}_{i}.wav'); assert sr == SR; q = np.where(np.abs(x) > .012)[0]; x = x[max(0, q[0] - 240):q[-1] + 2400]; x = np.convolve(x, ir)[:len(x)]; x = sg.sosfilt(sg.butter(2, [110, 7200], 'band', fs=SR, output='sos'), x)
                e = np.sqrt(sg.lfilter([.0015], [1, -.9985], x ** 2)) + .004; x = x / e ** .4; x /= np.abs(x).max(); x = np.tanh(1.7 * x); w = min(len(x), SR // 3); l = np.sqrt(np.convolve(x ** 2, np.ones(w) / w, 'valid')[::200].max()); x = np.clip(x * {'gasp': .16, 'panic': .14, 'drift': .12, 'last': .11, 'choke': .15}.get(c, .22) / l, -.98, .98)
                f = int(.006 * SR); x[:f] *= np.linspace(0, 1, f); f = min(int(.12 * SR), len(x) // 3); x[-f:] *= np.linspace(1, 0, f); n = f'{c}_{g}_{k + 1}'
                with tempfile.NamedTemporaryFile(suffix='.wav') as t: sf.write(t.name, x, SR); subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', t.name, '-ac', '1', '-c:a', 'libmp3lame', '-b:a', '56k', f'{a.out}/{n}.mp3'], check=True)
                man[n] = round(len(x) / SR, 2)
    # 心跳（隔著身體聽到的悶響）與火焰（低吼＋爆裂聲，頭尾可循環）
    t = np.arange(int(.62 * SR)) / SR; th = lambda at, f, g: np.where(t > at, g * np.sin(2 * np.pi * (f * (t - at) + 14 * (1 - np.exp(-(t - at) * 30)) / 30)) * np.exp(-np.maximum(t - at, 0) * 17) * (1 - np.exp(-np.maximum(t - at, 0) * 260)), 0); heart = np.tanh(2.2 * (th(.01, 52, 1) + th(.25, 63, .62))) * .6
    n = int(6 * SR); w = r.standard_normal(n + SR); lo = sg.sosfilt(sg.butter(2, [70, 420], 'band', fs=SR, output='sos'), w); hi = sg.sosfilt(sg.butter(2, [900, 5200], 'band', fs=SR, output='sos'), w); m_ = np.abs(sg.sosfilt(sg.butter(2, 5, fs=SR, output='sos'), r.standard_normal(n + SR))); m_ /= m_.max(); fire = lo / lo.std() * (.5 + m_) * .5 + hi / hi.std() * m_ * .22
    for _ in range(150): i, L_ = r.integers(0, n), int(r.uniform(.002, .014) * SR); fire[i:i + L_] += r.standard_normal(L_) * np.exp(-np.arange(L_) / (L_ * .25)) * r.uniform(.8, 4)
    f = SR; k = np.linspace(0, 1, f); fire[:f] = fire[:f] * np.sqrt(k) + fire[n:n + f] * np.sqrt(1 - k); fire = np.tanh(fire[:n] / 3.2) * .75
    for nm, x in (('fx_heart_1', heart), ('fx_fire_1', fire)):
        with tempfile.NamedTemporaryFile(suffix='.wav') as t_: sf.write(t_.name, x, SR); subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', t_.name, '-ac', '1', '-c:a', 'libmp3lame', '-b:a', '64k', f'{a.out}/{nm}.mp3'], check=True)
        man[nm] = round(len(x) / SR, 2)
    json.dump(man, open(f'{a.out}/manifest.json', 'w'), indent=0, sort_keys=True); print(len(man), '個')


if __name__ == '__main__':
    ap = argparse.ArgumentParser(); ap.add_argument('do', choices=['say', 'mix']); [ap.add_argument('--' + k) for k in ('model', 'raw', 'out', 'pick', 'only')]; ap.add_argument('--takes', default=8); ap.add_argument('--seed', default=0); ap.add_argument('--base', default=0); a = ap.parse_args(); globals()[a.do](a)
