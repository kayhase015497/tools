extends Node
## 蟲群任務整場模擬（無畫面）：SD＝種子、TT＝秒數上限、SWT="t_gun=0.1,t_king=8.0" 覆寫 swarm.gd 的平衡參數、FULL=1 灌滿到上限量效能
## godot --headless --path godot --fixed-fps 30 -- --dev=<絕對路徑> --demo-cam --auto-start=swarm
var battle
var n := 0
var us := 0
var ud := 0
var mx := 0
var k := 0
func _process(_d):
	n += 1
	if n == 1: seed(int(OS.get_environment("SD")) + 1)
	if n == 3:
		battle.gov_on = false; battle.core_rest = {"hss": true, "xzd": true, "moon": true}; battle.glow_cpu = []; battle.list_spawn = -1
	if n < 5 or battle.swarm == null: return
	battle.pl["hull"] = 400.0
	if OS.get_environment("FULL") != "" and n % 30 == 5: battle.swarm.spawn(3, battle.hss_at + Vector3(0, 0, -3000), 1500.0, Vector3(0, 0, 100), 5000)
	var t := Time.get_ticks_usec(); battle.core.swarm_step(0.0, battle.cam.global_position); var u := Time.get_ticks_usec() - t; us += u; mx = maxi(mx, u); t = Time.get_ticks_usec(); battle.swarm.draw(); ud += Time.get_ticks_usec() - t; k += 1
	if n % 900 == 0:
		var h := 0.0; var ca := {}
		for s in battle.allies:
			if s.dead: continue
			if s.kind == "hss": h = (s.hp + s.sh) / (s.hp_max + s.sh_max)
			ca[s.kind] = ca.get(s.kind, 0) + 1
		var kg := "" if battle.king == null else " 王 %.0f%%" % (100.0 * battle.king.hp / battle.king.hp_max)
		print("SW %3.0fs 波%d 蟲 %s 站 %.0f%%%s 艦 巡%d 護%d 戰機%d | 計算 %.2f ms 最大 %.1f 繪製 %.2f" % [battle.gt, battle.wave, battle.core.swarm_stats(), h * 100, kg, ca.get("cruis", 0) + ca.get("ipc", 0), ca.get("frig", 0), ca.get("fgt", 0) + ca.get("ifgt", 0), us / 1000.0 / k, mx / 1000.0, ud / 1000.0 / k]); us = 0; ud = 0; k = 0; mx = 0
	if battle.gt > float(OS.get_environment("TT")) or battle.result != "": print("SW END ", battle.result, " ", battle.gt); get_tree().quit()
