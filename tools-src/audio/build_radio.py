"""僚機無線電語音（build 53 英文、build 54 加中日韓）。語音合成（皆離線、免費）→ 無線電處理 → mp3。

  en  Kokoro-82M v1.0      Apache 2.0   huggingface.co/onnx-community/Kokoro-82M-v1.0-ONNX
  zh  Kokoro-82M v1.1-zh   Apache 2.0   huggingface.co/onnx-community/Kokoro-82M-v1.1-zh-ONNX（config.json 取自 hexgrad/Kokoro-82M-v1.1-zh）
  ja、ko  Supertonic 3     OpenRAIL-M（產出的語音可自由使用，須遵守使用限制；選單已標明為 AI 合成）

準備：python3 -m venv v && v/bin/pip install kokoro-onnx soundfile scipy "misaki[zh]>=0.9.4" opencc-python-reimplemented supertonic
用法：v/bin/python build_radio.py --lang zh --model model.onnx --voices voices/ --out ../../assets/space-war/voice/radio [--only lock]
      （ja、ko 不需要 --model、--voices，模型會自動下載；zh 的 config.json 放在 model.onnx 旁邊）
檔名：<語言>/<類別><句序>_<聲線序>.mp3；句序必須與 battle-core.js 的 RADIO、sw-launch.js／sw-dock.js 的 LAUNCH_RADIO 一致。
"""
import argparse, os, subprocess, tempfile, zlib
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
TEXT = {   # 中日韓：句子與畫面文字相同
    'zh': (dict(lock=['發現目標，已鎖定。', '雷達鎖定，開始攻擊！', '他在我的準星裡了。', '鎖定完成，飛彈發射！'], pursue=['咬住他的尾巴了，持續追擊！', '正在追擊，別讓他脫離！', '左轉機動，緊跟敵機。', '正在逼近，快進入射程了。'],
                hit=['我中彈了！系統失靈！', '遭到攻擊，護盾已破！', '艙體破損，需要掩護！', '他們咬上我了，誰來幫忙！'], final=['我要墜毀了……告訴他們，我們守住了防線。', '撐不住了……能與你們並肩作戰，是我的榮幸。', '求救，求救！我失去控制了！', '引擎沒了……各位，再見。', '告訴我的僚機……我守住了約定。'],
                kill=['擊落一架！', '目標摧毀，轉往下一個。', '打中了！下一個是誰？']),
           dict(lift='一號軌道歸你，正在送你上去。', ready='閘門開啟，航道淨空。準備好就推油門。', out='順利離艦，祝你狩獵愉快。', dock='攔截成功，歡迎回來。', parked='開始整補，飛彈和船體馬上好。', drone='請保持穩定，正在裝填飛彈。')),
    'ja': (dict(lock=['ターゲット発見、ロックした。', 'レーダーロック、交戦開始。', '照準に捉えた。', 'ロックオン！フォックスツー！'], pursue=['後ろに食らいついた、追撃を続ける。', '追跡中！逃がすな！', '左旋回、敵機を追う。', '接近中、まもなく射程に入る。'],
                hit=['被弾した！システム異常！', '攻撃を受けている！シールド喪失！', '船体破損、援護を頼む！', '食いつかれた！誰か助けてくれ！'], final=['墜落する……戦線は守り抜いたと伝えてくれ。', 'もう持たない……共に戦えて光栄だった。', 'メーデー、メーデー！制御不能！', 'エンジン停止……みんな、さらばだ。', '僚機に伝えてくれ……約束は守ったと。'],
                kill=['一機撃墜！', '目標撃破、次へ移る。', '仕留めた！次は誰だ？']),
           dict(lift='一番レールを使え。上げるぞ。', ready='扉オープン、進路クリア。準備できたらスロットルを。', out='発進成功。健闘を祈る。', dock='着艦確認。おかえり。', parked='整備開始。ミサイルと船体、すぐ終わる。', drone='姿勢を保て。ミサイル装填中。')),
    'ko': (dict(lock=['표적 발견, 락온 완료.', '레이더 락온, 교전 개시.', '조준경에 잡았다.', '락온 완료! 폭스 투!'], pursue=['꼬리를 물었다, 계속 추격한다.', '추격 중! 놓치지 마!', '좌선회, 적기를 따라간다.', '접근 중, 곧 사거리에 들어간다.'],
                hit=['피격당했다! 시스템 이상!', '공격받고 있다! 보호막 상실!', '선체 파손, 엄호 요청!', '놈들이 달라붙었다! 누가 좀 도와줘!'], final=['추락한다…… 우리가 전선을 지켰다고 전해줘.', '더는 못 버텨…… 함께 싸워서 영광이었다.', '메이데이, 메이데이! 제어 불능!', '엔진이 죽었다…… 모두 잘 있어.', '내 윙맨에게 전해줘…… 약속을 지켰다고.'],
                kill=['한 대 격추!', '표적 격파, 다음으로 이동.', '잡았다! 다음은 누구지?']),
           dict(lift='일번 레일을 쓰게. 올려 보내지.', ready='문 개방, 항로 확보. 준비되면 스로틀을 밀어라.', out='발진 성공. 무운을 빈다.', dock='착함 확인. 돌아온 걸 환영하네.', parked='정비 시작. 미사일과 선체 금방 끝난다.', drone='자세 유지. 미사일 장전 중.')),
}
CAST = {'en': (PILOTS, CONTROL), 'zh': (['zm_080', 'zf_003', 'zm_050', 'zf_048', 'zm_012', 'zm_025'], 'zf_018'), 'ja': (['M5', 'F5', 'M1', 'F4', 'M4', 'M2'], 'F1'), 'ko': (['M3', 'F2', 'M5', 'F5', 'M2', 'M4'], 'F1')}
PACE = {'en': 1, 'zh': .94, 'ja': .93, 'ko': .95}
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


def engine(lang, model, voices, names, tmp):
    """→ f(text, voice, speed) = 24 kHz 單聲道"""
    if lang in ('ja', 'ko'):
        from supertonic import TTS
        T = TTS(intra_op_num_threads=2); st = {n: T.get_voice_style(n) for n in names}
        def f(t, v, sp): x, _ = T.synthesize(t, st[v], total_steps=14, speed=sp, lang=lang); return sg.resample_poly(np.asarray(x, float).ravel(), 80, 147)
        return f
    from kokoro_onnx import Kokoro
    vp = os.path.join(tmp, 'voices.npz'); np.savez(vp, **{n: np.fromfile(os.path.join(voices, n + '.bin'), np.float32).reshape(-1, 1, 256) for n in names})
    if lang == 'en':
        K = Kokoro(model, vp); return lambda t, v, sp: np.asarray(K.create(t, voice=v, speed=sp, lang='en-gb' if v[0] == 'b' else 'en-us')[0], float).ravel()
    from misaki import zh; from opencc import OpenCC
    K = Kokoro(model, vp, vocab_config=os.path.join(os.path.dirname(model), 'config.json')); G = zh.ZHG2P(version='1.1'); C = OpenCC('t2s')
    return lambda t, v, sp: np.asarray(K.create(G(C.convert(t))[0], voice=v, speed=sp, is_phonemes=True)[0], float).ravel()


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('--lang', default='en', choices=list(CAST)); ap.add_argument('--out', required=True); [ap.add_argument('--' + k) for k in ('model', 'voices', 'only', 'cast')]; a = ap.parse_args()
    pilots, control = CAST[a.lang]; lines, ctrl = (LINES, CTRL) if a.lang == 'en' else TEXT[a.lang]
    if a.cast: pilots = a.cast.split(',')                                # 試聲線用
    tmp = tempfile.mkdtemp(); say = engine(a.lang, a.model, a.voices, sorted(set(pilots + [control])), tmp); out = os.path.join(a.out, a.lang); os.makedirs(out, exist_ok=True); n = 0; k_ = PACE[a.lang]
    jobs = [(f'{c}{i}_{v}', t, vo, SPEED[c] * k_, {'hit': .4, 'final': .9 if a.lang == 'en' else .5}.get(c, .1)) for c, L in lines.items() for i, t in enumerate(L) for v, vo in enumerate(pilots)] + [('ctrl_' + k, t, control, 1.08 * k_, .0) for k, t in ctrl.items()]
    for name, text, vo, sp, dirt in jobs:
        if a.only and not name.startswith(a.only): continue
        y = np.clip(radio(say(text, vo, sp), np.random.default_rng(zlib.crc32(name.encode())), dirt), -.98, .98); w = os.path.join(tmp, name + '.wav'); sf.write(w, y, SR); n += 1
        subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', w, '-ac', '1', '-c:a', 'libmp3lame', '-b:a', '40k', os.path.join(out, name + '.mp3')], check=True)
    print(a.lang, n, '句')


if __name__ == '__main__': main()
