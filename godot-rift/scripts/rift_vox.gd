class_name RiftVox
extends Node
## 隊友呼叫（R24）：台詞與四語在 data/squad.json（tools-src/rift/squad_lines.py 產生）。同時只有一句；重要的可以打斷普通的
const PRI := {"chain": 1, "contact": 1, "loss": 1, "charge": 1, "big": 2, "hold": 2, "support": 2, "done": 3, "nest": 3, "low": 3, "breach": 4, "start": 4, "exit": 5, "ship": 5, "down": 5, "boss": 5, "win": 6}
const GAP := {"chain": 24.0, "contact": 26.0, "loss": 30.0, "charge": 16.0, "big": 28.0, "hold": 40.0, "support": 12.0, "low": 25.0}
const READY := ["zh", "en", "ja", "ko"]   # R38 台詞改寫後已重錄的語言；其他語言錄好、覆蓋 assets/voice 後加進來（先只有字幕）
var g: RiftGame
var L: Dictionary
var p: AudioStreamPlayer
var last := {}
var pri := 0
var mute := 0.0
func setup(game) -> void:
	g = game
	L = JSON.parse_string(FileAccess.get_file_as_string("res://data/squad.json"))
	p = AudioStreamPlayer.new()
	p.bus = "Voice"
	add_child(p)
var keep: Array = []
func preload_all() -> void:   # 先讀進記憶體，喊話時不會卡
	for c in L:
		for i in range((L[c] as Array).size()):
			for v in range(3):
				var f := "res://assets/voice/%s/%s%d_%d.mp3" % [g.lang, c, i, v]
				if g.lang in READY and ResourceLoader.exists(f):
					keep.append(load(f))
func step(dt: float) -> void:
	mute -= dt
	if not p.playing:
		pri = 0
func say(c: String) -> void:
	var k: int = PRI.get(c, 1)
	if g.rt - float(last.get(c, -99.0)) < float(GAP.get(c, 3.0)) or (p.playing and k <= pri) or (k < 3 and mute > 0.0):
		return
	last[c] = g.rt
	var i := randi() % (L[c] as Array).size()
	var v := randi() % 3
	var f := "res://assets/voice/%s/%s%d_%d.mp3" % [g.lang, c, i, v]
	g.hud.say_raw(L[c][i][maxi(0, ["en", "zh", "ja", "ko"].find(g.lang))], "SQUAD %02d" % (1 + v * 2), 3.6)
	if g.lang in READY and ResourceLoader.exists(f):
		p.stream = load(f)
		p.volume_db = 1.0
		p.play()
		pri = k
		mute = p.stream.get_length() + 5.0
