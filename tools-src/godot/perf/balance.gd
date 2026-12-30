extends Node
## 平衡對照：跑 70 秒，看雙方損失；順便量遠處小艦位置是否連續
var battle
var n := 0
var prev := {}
var dev := []
var a0 := 0
func at(e) -> Vector3: return e.pos if e.get("t_ai") == null or e.t_ai < 0.0 else e.pos + e.vel * clampf(battle.gt - e.t_ai, 0.0, .3)
func _process(_d):
	n += 1
	if n == 1: seed(int(OS.get_environment("SD")))
	if n == 3:
		battle.gov_on = false; battle.core_rest = {"hss": true, "xzd": true, "moon": true}; battle.glow_cpu = []; battle.cam_mode = 1
		if battle.get("list_spawn") != null: battle.list_spawn = -1
	if n < 5: return
	battle.pl["hull"] = 400.0
	if n % 5 < 2:
		var cur := {}
		for s in battle.enemies + battle.allies:
			if s.dead or s.d["cls"] != "fgt" or s.is_player: continue
			var p := at(s); cur[s] = [p, battle.gt]
			if n % 5 == 1 and prev.has(s) and s.vel.length() > 30.0: dev.append(((p - prev[s][0]).length() / maxf(battle.gt - prev[s][1], .001)) / s.vel.length())
		prev = cur
	if battle.gt > 70.0:
		dev.sort(); var ca := {}
		for s in battle.allies + battle.enemies: if not s.dead: ca[s.kind] = ca.get(s.kind, 0) + 1
		print("BAL kills=%d 聯軍=%d 軍團=%d 位移/速度 1%%=%.2f 中=%.2f 99%%=%.2f %s" % [battle.kills, battle.allies.size(), battle.enemies.size(), dev[dev.size() / 100], dev[dev.size() / 2], dev[dev.size() * 99 / 100], ca]); get_tree().quit()
