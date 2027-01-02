class_name RiftSlowmo
extends RefCounted
## 慢動作的聲音（R97，使用者指定要誇張）：時間變慢時，正在響的音效全部像錄音帶被拖住一樣降調變慢、變悶、低頻轟起來；
## 進入有下沉聲、期間有心跳與低鳴、退出吸回爆開。按鍵提示與語音不受影響
var g: RiftGame
var k := 0.0                    # 慢的程度 0～1（平順後）
var bend := 1.0                 # 音高與速度倍率
var deep := false
var bed: AudioStreamPlayer
var shelf: AudioEffectLowShelfFilter
var mlp: AudioEffectLowPassFilter
var since := 9.0
var heard := -9.0
var duck := 0.0                 # 配樂主動讓路（分貝）
func press(db: float) -> void:
	duck = maxf(duck, db)
func setup(g_: RiftGame) -> void:
	g = g_
	var s := AudioServer.get_bus_index("SFX")
	var m := AudioServer.get_bus_index("Music")
	for i in range(AudioServer.get_bus_effect_count(s)):   # 換場景時匯流排還在，不可重複加
		if AudioServer.get_bus_effect(s, i) is AudioEffectLowShelfFilter:
			shelf = AudioServer.get_bus_effect(s, i)
	for i in range(AudioServer.get_bus_effect_count(m)):
		if AudioServer.get_bus_effect(m, i) is AudioEffectLowPassFilter:
			mlp = AudioServer.get_bus_effect(m, i)
	if shelf == null:
		shelf = AudioEffectLowShelfFilter.new()
		shelf.cutoff_hz = 130.0
		AudioServer.add_bus_effect(s, shelf, 1)
	if mlp == null:
		mlp = AudioEffectLowPassFilter.new()
		AudioServer.add_bus_effect(m, mlp)
	shelf.gain = 1.0
	mlp.cutoff_hz = 20000.0
	var st := g._stream("s_loop")
	if st != null:
		bed = AudioStreamPlayer.new()
		bed.stream = st
		bed.bus = "SlowFX"
		bed.volume_db = -60.0
		g.add_child(bed)
func step(dt: float) -> void:
	since += dt
	var v := g.duel.slk if g.duel.on and g.duel.ph != 6 else g.slow
	if g.duel.on and g.duel.ph != 6 and g.duel.hs > 0.0 and g.duel.slow_min > 0.0:   # 停格一開始聲音就往下沉，接進慢動作
		v = .2
	var w := 1.0 - smoothstep(.20, .85, v)
	if w > .6 and not deep and since > .25:
		deep = true
		since = 0.0
		g.sfx_raw("s_enter", -3.0 if g.rt - heard > 3.5 else -11.0)   # 連段第二拍起只輕輕帶過
		heard = g.rt
	elif w < .4 and deep:
		deep = false
		since = 0.0
		g.sfx_raw("s_exit", -3.0)
	k = lerpf(k, w, 1.0 - exp(-dt * (9.0 if w > k else 22.0)))
	if k < .002 and w <= 0.0:
		k = 0.0
	var b := lerpf(1.0, .46, k)
	if absf(b - bend) > .002 or k == 0.0 and bend != 1.0:
		bend = b
		g.rebend(bend)
	shelf.gain = lerpf(1.0, 2.6, k)
	mlp.cutoff_hz = lerpf(20000.0, 620.0, pow(k, .45))
	if bed != null:
		if k > .03 and not bed.playing:
			bed.play()
		elif k <= .01 and bed.playing:
			bed.stop()
		bed.volume_db = linear_to_db(maxf(.001, k)) + 2.0
	duck = move_toward(duck, 0.0, dt * 13.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(.0001, float(g.opt["music"]))) - 4.0 * k - duck)
