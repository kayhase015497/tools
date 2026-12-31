extends Node
## 整場會戰：玩家不出手，看戰況
var battle
var n := 0
var L := []
func _process(_d):
	n += 1
	if n == 1: seed(int(OS.get_environment("SD")))
	if n == 3: battle.gov_on = false; battle.core_rest = {"hss": true, "xzd": true, "moon": true}; battle.glow_cpu = []; if battle.get("list_spawn") != null: battle.list_spawn = -1
	if battle.pl.get("hull"): battle.pl["hull"] = 400.0
	if n % 1800 == 0:
		var h := 0.0; var ca := 0; var w := 0
		for s in battle.allies:
			if s.dead: continue
			if s.kind == "hss": h = (s.hp + s.sh) / (s.hp_max + s.sh_max)
			if s.kind in ["cruis", "ipc", "frig"]: ca += 1
		for s in battle.enemies: if not s.dead and s.kind == "whale": w += 1
		L.append("%ds 站%.0f%% 艦%d 母艦%d" % [int(battle.gt), h * 100, ca, w])
	if battle.gt > 330.0 or battle.result != "": print("WAR %s t=%.0f kills=%d | %s" % [battle.result, battle.gt, battle.kills, " | ".join(L)]); get_tree().quit()
