class_name RiftMusic
extends Node
## 動態配樂（R25）：四層同步循環（tools-src/rift/music/score.py 產生），依戰況淡入淡出。0 潛行 1 交戰 2 高潮 3 重型（R63：連段拉長、被大批圍住時）
const FULL := [-5.0, -3.0, -3.5, -9.5]
var g: RiftGame
var p: AudioStreamPlayer
var s: AudioStreamSynchronized
var v := [0.0, 0.0, 0.0, 0.0]
var rage := 0.0                # 重型層的量（平滑）
var hot := 0.0                 # 交戰程度（平滑）
func setup(game) -> void:
	g = game
	s = AudioStreamSynchronized.new()
	s.stream_count = 4
	for i in range(4):
		var o: AudioStreamOggVorbis = (load("res://assets/music/field_%d.ogg" % i) as AudioStreamOggVorbis).duplicate()
		o.loop = true
		s.set_sync_stream(i, o)
		s.set_sync_stream_volume(i, -60.0)
	p = AudioStreamPlayer.new()
	p.bus = "Music"
	p.stream = s
	add_child(p)
	p.play()
func step(rdt: float, fight: float, peak: bool, calm: bool, heavy := 0.0) -> void:
	rage = lerpf(rage, heavy, 1.0 - exp(-rdt * (2.4 if heavy > rage else .16)))   # 上得快、退得慢，才不會忽有忽無
	hot = lerpf(hot, fight, 1.0 - exp(-rdt * (1.6 if fight > hot else .22)))   # 進場快、退場慢
	var w := [1.0 if not peak else .7, 0.0 if calm else smoothstep(.15, .6, hot), 1.0 if peak else 0.0, 0.0 if calm else smoothstep(.25, .7, rage)]
	w[1] *= 1.0 - .45 * float(w[3])   # 重型上來時讓出弦樂與長音的位置
	w[0] *= 1.0 - .5 * float(w[3])
	for i in range(4):
		v[i] = move_toward(v[i], w[i], rdt * ([.5, .7, .9, 1.6][i] if w[i] > v[i] else .28))
		s.set_sync_stream_volume(i, linear_to_db(maxf(.001, v[i])) + FULL[i])
