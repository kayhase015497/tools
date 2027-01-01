"""陸戰隊友的短呼叫（R24）。每類一到兩句、三位聲線；合成與無線電後製沿用 tools-src/audio/build_radio.py 的 radio()。
用法：v/bin/python squad_lines.py say <模型夾> <原音夾> [語言] ；v/bin/python squad_lines.py mix <原音夾> <godot-rift/assets/voice>；python3 squad_lines.py text > godot-rift/data/squad.json"""
import sys, os, json, zlib; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../audio'))
# 編號用無線電數字呼號（使用者 2027-01-02 指定）：中文 洞么兩三四五六拐八勾；英文逐字；日文自衛隊式（まる・ひと・ふた…）；韓文軍用式（공·하나·둘…）
# 語氣：不圍著主角轉，所有人都只是編號、都是砲灰，倒一個補一個
L = {   # 類別: [(英, 中, 日, 韓, 演出)]
 'start': [("Iron Cavalry, advance! If one falls, the next one steps over!", "鐵騎出擊！倒一個，就補一個！", "鉄騎、前進！一人倒れたら次が出ろ！", "철기, 전진! 하나 쓰러지면 다음이 채운다!", "Loud, grim rallying command."), ("Sound off! No answer means you're dead. Move!", "報數！沒出聲的就當陣亡！前進！", "番号！返事がなければ戦死扱いだ！前へ！", "번호! 대답 없으면 전사 처리다! 전진!", "Harsh, hurried roll call.")],
 'contact': [("Contact front! Fire at will!", "正面接敵！自由開火！", "正面に接敵！各個に撃て！", "정면 접촉! 자유 사격!", "Sharp, urgent shout."), ("Don't wait for them! Charge!", "別等牠們過來！殺過去！", "待つな！こっちから突っ込め！", "기다리지 마! 먼저 쳐들어가!", "Fierce battle cry."), ("Swarm, twelve o'clock! Push up!", "蟲群，十二點鐘！頂上去！", "群れ、十二時方向！押し返せ！", "벌레 떼, 열두 시 방향! 밀어붙여!", "Loud, steady under pressure.")],
 'charge': [("I'm going in! Cover the right!", "我上了！掩護右邊！", "行くぞ！右を頼む！", "내가 간다! 오른쪽 엄호해!", "Adrenaline, shouting while sprinting."), ("One-zero-seven-three-four, going hand to hand!", "么洞拐三四，貼身接敵！", "ヒトマルナナサンヨン、白兵に入る！", "하나공칠삼넷, 근접전 돌입!", "Short radio call, teeth clenched."), ("Out of my way, this one's mine!", "讓開，這隻我的！", "どけ、こいつは俺がやる！", "비켜, 이놈은 내 거다!", "Aggressive, excited.")],
 'breach': [("They're coming up from below! Plug the gap!", "牠們從地底鑽出來了！堵住缺口！", "地下から湧いてくる！穴を塞げ！", "땅속에서 올라온다! 구멍을 막아!", "Alarmed shouted warning over gunfire."), ("Bugs inside the line! Turn around!", "蟲進到陣線裡了！回頭打！", "戦線の中に入られた！後ろだ！", "벌레가 전선 안에 들어왔다! 뒤를 쳐!", "Panicked but commanding.")],
 'big': [("True Sting! Three of you pin it, the rest aim for the head!", "真蟄蟲！三個人拖住，其他人打頭！", "真蟄虫だ！三人で押さえろ、残りは頭を狙え！", "진칩충이다! 셋이 붙잡고 나머지는 머리를 쏴!", "Urgent tactical order.")],
 'chain': [("That's how you do it! Everyone, get in close!", "就這樣打！全隊貼上去！", "その調子だ！全員、詰めろ！", "그렇게 하는 거다! 전원 붙어!", "Fierce, exhilarated cheer."), ("They bleed too! Keep killing!", "牠們也會流血！繼續殺！", "奴らも血を流す！殺し続けろ！", "놈들도 피를 흘린다! 계속 죽여!", "Savage, hoarse shout.")],
 'nest': [("Nest destroyed! Next!", "蟲巢炸掉了！下一個！", "巣を破壊！次だ！", "둥지 파괴! 다음!", "Triumphant, no time to rest.")],
 'hold': [("Hold here! The beacon needs time. We pay for it!", "守住！信標要時間，我們拿命換！", "ここを守れ！時間は命で買う！", "여기를 지켜! 시간은 목숨으로 산다!", "Firm command, grim.")],
 'done': [("Objective done. Whoever's left, move on!", "目標完成，還活著的往下一個！", "目標達成。生き残りは次へ行け！", "목표 완료. 살아남은 자는 다음으로!", "Crisp, tired, hard.")],
 'exit': [("Extraction called! Hold until it lands!", "撤離已呼叫！撐到船來！", "脱出要請！船が来るまで耐えろ！", "탈출 요청! 배가 올 때까지 버텨!", "Loud, determined.")],
 'ship': [("Ship's down! Get aboard, it won't wait for the dead!", "船到了！快上，船不等死人！", "船が来た！乗れ、死人は待たん！", "배가 왔다! 타라, 죽은 자는 기다리지 않아!", "Shouted, hurried.")],
 'down': [("Two-six-seven-one-zero is down! Next one, fill in!", "兩六拐么洞倒了！下一個遞補！", "フタロクナナヒトマル、倒れた！次、入れ！", "둘여섯칠하나공 쓰러졌다! 다음, 채워!", "Hard, matter-of-fact shout.")],
 'low': [("Two-six-seven-one-zero, armour critical, fall back!", "兩六拐么洞，裝甲見底，退後！", "フタロクナナヒトマル、装甲が限界だ、下がれ！", "둘여섯칠하나공, 장갑 한계다, 물러나!", "Clipped, urgent radio call.")],
 'loss': [("Another number gone. Don't stop firing!", "又少一個編號。別停火！", "また番号が消えた。撃ち続けろ！", "또 번호 하나가 사라졌다. 사격 멈추지 마!", "Grief pressed down under anger."), ("Four-zero-three-eight-one is gone! I'll take the spot!", "四洞三八么沒了！位置我接！", "ヨンマルサンハチヒト、戦死！俺が入る！", "넷공삼팔하나 전사! 내가 메운다!", "Hoarse, resolute."), ("Seven-one-nine-two-zero, no response… fill the gap!", "拐么勾兩洞，沒回應……補上！", "ナナヒトキュウフタマル、応答なし……埋めろ！", "칠하나아홉둘공, 응답 없음…… 메워!", "A beat of silence, then hard command.")],
 'support': [("Support inbound! Heads down!", "支援來了！低頭！", "支援が来る！伏せろ！", "지원 온다! 고개 숙여!", "Warning shout.")],
 'boss': [("What is that thing?! All squads, on it!", "那是什麼東西？！全隊集火！", "なんだあれは？！全隊、集中攻撃！", "저게 뭐야?! 전 분대, 집중 사격!", "Terrified disbelief turning to resolve.")],
 'win': [("Survivors, sound off… Is this all of us?", "活著的報數……就剩這些？", "生存者、番号……これだけか？", "생존자, 번호…… 이게 다인가?", "Exhausted, quiet, hollow.")],
}
CAST = ['A tough young male soldier in his twenties with a strong, clear, slightly hoarse voice', 'A battle-hardened female sergeant in her thirties with a low, firm, commanding voice', 'A big male heavy trooper in his forties with a deep, rough voice']
LG = {'en': 'English', 'zh': 'Chinese', 'ja': 'Japanese', 'ko': 'Korean'}
def jobs(l):
    i = list(LG).index(l)
    for c, Q in L.items():
        for n, t in enumerate(Q):
            for v, w in enumerate(CAST): yield f'{c}{n}_{v}', t[i], f'{w}, shouting on a helmet radio in the middle of a chaotic ground battle against giant insects. {t[4]} Speaks LOW from the chest even when shouting, never shrill. Intense and real, like a war film; not like reading.'
if __name__ == '__main__':
    if sys.argv[1] == 'text': print(json.dumps({c: [list(t[:4]) for t in Q] for c, Q in L.items()}, ensure_ascii=False)); sys.exit()
    import soundfile as sf
    if sys.argv[1] == 'say':
        import torch, warnings; warnings.filterwarnings('ignore'); from qwen_tts import Qwen3TTSModel; from opencc import OpenCC
        m = Qwen3TTSModel.from_pretrained(sys.argv[2], device_map='cpu', dtype=torch.bfloat16); C = OpenCC('t2s')
        for l in ([sys.argv[4]] if len(sys.argv) > 4 else LG):
            os.makedirs(f'{sys.argv[3]}/{l}', exist_ok=True); T = [(len(t), f'{sys.argv[3]}/{l}/{n}.wav', C.convert(t.replace('么', '幺')) if l == 'zh' else t, ins) for n, t, ins in jobs(l)]; T = sorted(x for x in T if not os.path.exists(x[1]))
            for i in range(0, len(T), 8):
                b = T[i:i + 8]; torch.manual_seed(zlib.crc32(b[0][1].encode())); w, sr = m.generate_voice_design(text=[x[2] for x in b], language=[LG[l]] * len(b), instruct=[x[3] for x in b], max_new_tokens=90)
                for x, y in zip(b, w): sf.write(x[1], y, sr)
                print(l, i + len(b), len(T), flush=True)
    else:
        import numpy as np, subprocess, tempfile; from build_radio import radio, SR
        for l in ([sys.argv[4]] if len(sys.argv) > 4 else LG):
            os.makedirs(f'{sys.argv[3]}/{l}', exist_ok=True)
            for n, _, _ in jobs(l):
                x, sr = sf.read(f'{sys.argv[2]}/{l}/{n}.wav'); y = np.clip(radio(x, np.random.default_rng(zlib.crc32(n.encode())), 'squad'), -.98, .98)
                with tempfile.NamedTemporaryFile(suffix='.wav') as w: sf.write(w.name, y, SR); subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', w.name, '-ac', '1', '-c:a', 'libmp3lame', '-b:a', '48k', f'{sys.argv[3]}/{l}/{n}.mp3'], check=True)
