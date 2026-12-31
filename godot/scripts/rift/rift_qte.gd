class_name RiftQte
extends RefCounted
## 亂數按鍵 QTE：tap 單鍵、chain 連續多鍵、mash 連打、hold 按住。用真實時間計時，不受慢動作影響
const POOL := ["Q", "W", "E", "R", "A", "S", "D", "F", "Z", "X", "C", "V"]
var on := false
var state := 0          # 0 閒置 1 等按鍵 2 成功 3 失敗
var kind := "tap"
var keys: Array = []
var idx := 0
var t := 0.0
var dur := 1.0
var sweet := .3         # 縮圈剩這麼多時按下＝完美
var grade := 0          # 0 失手 1 成功 2 完美
var fill := 0.0
var held := false
var label := ""
var at := Vector2(.5, .62)
var last := ""
var sum := 0            # 連鍵中完美的次數
var auto := -1.0        # 測試：剩餘比例低於此值就自動按對
var sfx: Callable

func start(k: String, d: float, n := 1, lab := "", fixed := "") -> void:
	on = true
	state = 1
	kind = k
	dur = d
	t = 0.0
	idx = 0
	fill = 0.0
	sum = 0
	held = false
	label = lab
	keys = []
	at = Vector2(randf_range(.40, .60), randf_range(.54, .66))
	for i in range(n):
		var c := last
		while c == last:
			c = POOL[randi() % POOL.size()]
		last = c
		keys.append(c)
	if fixed != "":
		keys = [fixed]
		at = Vector2(.5, .62)
	if sfx.is_valid():
		sfx.call("rift_qte")

func left() -> float:
	return clampf(1.0 - t / dur, 0, 1)

func step(dt: float) -> void:
	if not on:
		return
	t += dt
	if state == 1:
		if auto >= 0.0 and (left() < auto or kind in ["mash", "hold"]):
			press(keys[idx])
		if kind == "mash":
			fill = maxf(0.0, fill - dt * .22)
		elif kind == "hold":
			if held or auto >= 0.0:
				fill += dt / dur
				if fill >= 1.0:
					_end(2)
			else:
				fill = maxf(0.0, fill - dt * .8)
			t = 0.0   # 按住型沒有時限
		if state == 1 and kind != "hold" and t >= dur:
			_end(0)
	elif t > .45:
		on = false
		state = 0

func press(k: String) -> bool:   # 回傳是否由 QTE 吃掉這個鍵
	if not on or state != 1:
		return on
	if not k in POOL:
		return false
	match kind:
		"mash":
			if k == keys[0]:
				fill += .115
				if sfx.is_valid():
					sfx.call("rift_tick")
				if fill >= 1.0:
					_end(2 if left() > .4 else 1)
		"hold":
			if k == keys[0]:
				held = true
		_:
			if k != keys[idx]:
				_end(0)
				return true
			if left() < sweet:
				sum += 1
			idx += 1
			if idx >= keys.size():
				_end(2 if sum * 2 >= keys.size() else 1)
			else:
				t = 0.0
				if sfx.is_valid():
					sfx.call("rift_tick")
	return true

func release(k: String) -> void:
	if on and kind == "hold" and k == keys[0]:
		held = false

func _end(gr: int) -> void:
	grade = gr
	state = 2 if gr > 0 else 3
	t = 0.0
	if sfx.is_valid():
		sfx.call(["rift_qte_bad", "rift_qte_ok", "rift_qte_best"][gr])
