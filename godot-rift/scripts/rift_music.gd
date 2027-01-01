class_name RiftMusic
extends Node
## 動態配樂（R25）：三層同步循環（tools-src/rift/music/score.py 產生），依戰況淡入淡出。0 潛行 1 交戰 2 高潮
const FULL := [-5.0, -3.0, -3.5]
var g: RiftGame
var p: AudioStreamPlayer
var s: AudioStreamSynchronized
var v := [0.0, 0.0, 0.0]
var hot := 0.0                 # 交戰程度（平滑）
func setup(game) -> void:
	g = game
	s = AudioStreamSynchronized.new()
	s.stream_count = 3
	for i in range(3):
		var o: AudioStreamOggVorbis = (load("res://assets/music/field_%d.ogg" % i) as AudioStreamOggVorbis).duplicate()
		o.loop = true
		s.set_sync_stream(i, o)
		s.set_sync_stream_volume(i, -60.0)
	p = AudioStreamPlayer.new()
	p.bus = "Music"
	p.stream = s
	add_child(p)
	p.play()
func step(rdt: float, fight: float, peak: bool, calm: bool) -> void:
	hot = lerpf(hot, fight, 1.0 - exp(-rdt * (1.6 if fight > hot else .22)))   # 進場快、退場慢
	var w := [1.0 if not peak else .7, 0.0 if calm else smoothstep(.15, .6, hot), 1.0 if peak else 0.0]
	for i in range(3):
		v[i] = move_toward(v[i], w[i], rdt * ([.5, .7, .9][i] if w[i] > v[i] else .28))
		s.set_sync_stream_volume(i, linear_to_db(maxf(.001, v[i])) + FULL[i])
