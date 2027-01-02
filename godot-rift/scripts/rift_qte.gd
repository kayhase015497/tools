class_name RiftQte
extends RefCounted
## 亂數按鍵 QTE：tap 單鍵、chain 連續多鍵、hold 按住蓄力（使用者 2027-01-02：連打太吵，全部改按住，不要再加連打）。用真實時間計時，不受慢動作影響
const POOL := ["Q", "W", "E", "R", "A", "S", "D", "F"]   # 只用左手主鍵位（使用者 2027-01-01 指定）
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
var wrong := false       # 失敗原因：true 按錯、false 逾時
var label := ""
var at := Vector2(.5, .62)
var last := ""
var sum := 0            # 連鍵中完美的次數
var easy := false        # 簡易模式（R96，使用者指定）：只要按 F 或長按 F，其他鍵一律不算錯
var auto := -1.0        # 測試：剩餘比例低於此值就自動按對
var human := -1.0       # 測試：平均反應秒數（隨機加減），並有 4% 按錯
var h_rt := .4
var sfx: Callable
var tag := ""            # 這次 QTE 屬於誰；結束時寫到 result
var result := ""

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
	wrong = false
	tag = ""
	label = lab
	keys = []
	at = Vector2(randf_range(.40, .60), randf_range(.54, .66))
	for i in range(n):
		var c := last
		while c == last:
			c = POOL[randi() % POOL.size()]
		last = c
		keys.append(c)
	if easy:
		keys = ["F"]
		if k == "chain":   # 多鍵改成長按一次
			kind = "hold"
			dur = .45
	if fixed != "" and not easy:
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
		if human > 0.0 and kind in ["tap", "chain"]:
			if t >= h_rt:
				h_rt = maxf(.2, randfn(human, .09))
				press(keys[idx] if randf() > .04 else ("Q" if keys[idx] != "Q" else "W"))
		elif (auto >= 0.0 or human > 0.0) and (left() < auto or kind == "hold"):
			press(keys[idx])
		if kind == "hold":
			if held or auto >= 0.0:
				fill += dt / dur
				if fill >= 1.0:
					_end(2 if t < dur + .7 else 1)
			else:   # 放開只會慢慢退，不必重來
				fill = maxf(0.0, fill - dt * .5)
				if t > dur + 2.6:
					_end(0)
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
	if easy and k != "F":
		return kind != "hold" or k in ["Q", "E", "R"]
	match kind:
		"hold":
			if k == keys[0]:
				held = true
		_:
			if k != keys[idx]:
				if t < .09:   # 上一鍵的殘留輸入不算錯
					return true
				wrong = true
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
	result = tag
	state = 2 if gr > 0 else 3
	t = 0.0
	if sfx.is_valid():
		sfx.call(["rift_qte_bad", "rift_qte_ok", "rift_qte_best"][gr])
