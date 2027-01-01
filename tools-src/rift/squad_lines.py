"""陸戰隊友的短呼叫（R24）。每類一到兩句、三位聲線；合成與無線電後製沿用 tools-src/audio/build_radio.py 的 radio()。
用法：v/bin/python squad_lines.py say <模型夾> <原音夾> [語言] ；v/bin/python squad_lines.py mix <原音夾> <godot-rift/assets/voice>；python3 squad_lines.py text > godot-rift/data/squad.json"""
import sys, os, json, zlib; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../audio'))
L = {   # 類別: [(英, 中, 日, 韓, 演出)]
 'start': [("Iron Cavalry, move out! Stay on 26710!", "鐵騎出擊！跟緊 26710！", "鉄騎、前進！26710に続け！", "철기, 출격! 26710을 따라라!", "Loud, rallying command.")],
 'contact': [("Contact front! Open fire!", "正面接敵！開火！", "正面に接敵！撃て！", "정면 접촉! 사격 개시!", "Sharp, urgent shout."), ("Here they come! Hold the line!", "牠們來了！守住陣線！", "来るぞ！戦線を保て！", "온다! 전선을 지켜라!", "Loud, steady under pressure.")],
 'breach': [("Bug breach! They're coming up from below!", "蟲洞！牠們從地下鑽出來了！", "巣穴だ！地下から湧いてくる！", "벌레 굴이다! 땅속에서 올라온다!", "Alarmed shouted warning over gunfire.")],
 'big': [("True Sting! Focus its head!", "真蟄蟲！集中打牠的頭！", "真蟄虫だ！頭を狙え！", "완전체 칩충이다! 머리를 노려!", "Urgent tactical order.")],
 'chain': [("Keep going, 26710! Tear them apart!", "繼續，26710！撕碎牠們！", "止まるな、26710！引き裂け！", "계속해, 26710! 찢어버려!", "Fierce, exhilarated cheer."), ("Did you see that?!", "你們看到了嗎？！", "今の、見たか？！", "방금 그거 봤어?!", "Awed, thrilled shout.")],
 'nest': [("Nest destroyed! Good work!", "蟲巢摧毀！幹得好！", "巣を破壊！よくやった！", "둥지 파괴! 잘했다!", "Triumphant report.")],
 'hold': [("Hold here! The beacon needs time!", "守在這裡！信標需要時間！", "ここを守れ！ビーコンに時間が要る！", "여기를 지켜! 비컨에 시간이 필요하다!", "Firm command, urgent.")],
 'done': [("Objective complete. Next one!", "目標完成，往下一個！", "目標達成。次へ行くぞ！", "목표 완료. 다음으로!", "Crisp, confident.")],
 'exit': [("Extraction called! Hold until the ship lands!", "已呼叫撤離！撐到運輸艦降落！", "脱出要請！降下艇まで持ちこたえろ！", "탈출 요청! 수송선이 올 때까지 버텨!", "Loud, determined.")],
 'ship': [("Ship's down! Everyone aboard, now!", "船到了！所有人上船，快！", "船が来た！全員、乗れ！", "배가 왔다! 전원 탑승해!", "Shouted, hurried, hopeful.")],
 'down': [("26710 is down! Cover her!", "26710 倒下了！掩護！", "26710が倒れた！援護しろ！", "26710이 쓰러졌다! 엄호해!", "Shocked, then hard command.")],
 'low': [("26710, your armour's failing! Fall back!", "26710，你的裝甲撐不住了！後退！", "26710、装甲が限界だ！下がれ！", "26710, 장갑이 한계다! 물러나!", "Worried, urgent.")],
 'loss': [("We lost another one… keep firing!", "又少一個……繼續打！", "また一人やられた……撃ち続けろ！", "또 한 명 잃었다…… 계속 쏴!", "Grief pressed down under anger.")],
 'support': [("Support inbound! Watch your heads!", "支援來了！小心頭上！", "支援が来る！頭上に注意！", "지원 온다! 머리 조심해!", "Warning shout.")],
 'boss': [("What is that thing?! All squads, on it!", "那是什麼東西？！全隊集火！", "なんだあれは？！全隊、集中攻撃！", "저게 뭐야?! 전 분대, 집중 사격!", "Terrified disbelief turning to resolve.")],
 'win': [("We made it… we actually made it.", "我們活下來了……真的活下來了。", "生き延びた……本当に、生き延びたんだ。", "살았다…… 정말로 살아남았어.", "Exhausted, quiet relief.")],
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
            os.makedirs(f'{sys.argv[3]}/{l}', exist_ok=True); T = [(len(t), f'{sys.argv[3]}/{l}/{n}.wav', C.convert(t) if l == 'zh' else t, ins) for n, t, ins in jobs(l)]; T = sorted(x for x in T if not os.path.exists(x[1]))
            for i in range(0, len(T), 8):
                b = T[i:i + 8]; torch.manual_seed(zlib.crc32(b[0][1].encode())); w, sr = m.generate_voice_design(text=[x[2] for x in b], language=[LG[l]] * len(b), instruct=[x[3] for x in b], max_new_tokens=90)
                for x, y in zip(b, w): sf.write(x[1], y, sr)
                print(l, i + len(b), len(T), flush=True)
    else:
        import numpy as np, subprocess, tempfile; from build_radio import radio, SR
        for l in LG:
            os.makedirs(f'{sys.argv[3]}/{l}', exist_ok=True)
            for n, _, _ in jobs(l):
                x, sr = sf.read(f'{sys.argv[2]}/{l}/{n}.wav'); y = np.clip(radio(x, np.random.default_rng(zlib.crc32(n.encode())), 'squad'), -.98, .98)
                with tempfile.NamedTemporaryFile(suffix='.wav') as w: sf.write(w.name, y, SR); subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', w.name, '-ac', '1', '-c:a', 'libmp3lame', '-b:a', '48k', f'{sys.argv[3]}/{l}/{n}.mp3'], check=True)
