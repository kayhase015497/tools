extends Node
## 故事模式末日段（舉劍→捅下→衝擊波掃過全場→白畫面→結尾）冒煙測試，要有畫面：
## 分兩段同時跑比較快：FROM=DOOM TO=WHITE 與 FROM=WHITE TO=END，godot/tools/dev_run.sh godot/tools/doom_flow.gd --auto-start=script　最後要印 DOOM OK、沒有 SCRIPT ERROR
var battle
var n := 0
var last := -1
func key(n: String, d: String) -> String:
	return OS.get_environment(n) if OS.get_environment(n) != "" else d
func _process(_d: float) -> void:
	n += 1
	if n == 3:
		battle.gov_on = false
		while not battle.hst.ready_: battle.hst.step(0.0)
		for s in battle.allies:   # 讓幾艘先帶著缺口進入末日
			if battle.hst.has(s): s.sh = 0.0; battle.damage(s, 900.0, s.pos + Vector3(250, 0, 0), null, Vector3(-1, 0, 0))
		battle.gt = float(battle.data["T"][key("FROM", "DOOM")]) - 1.0
	if n < 4: return
	var T: Dictionary = battle.data["T"]
	if int(battle.gt) != last:
		last = int(battle.gt); print("t=%.1f 末日=%s 衝擊=%s 波=%d 聯軍=%d 敵=%d" % [battle.gt, battle.doom, battle.impacted, battle.wave_r, battle.allies.size(), battle.enemies.size()])
	if battle.gt > float(T[key("TO", "END")]) + 2.0: print("DOOM OK"); get_tree().quit()
