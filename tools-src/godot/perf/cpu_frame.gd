extends Node
## 固定種子跑 N 幀，印每幀平均與最慢幀的組成
var battle
var n := 0
var N := 260
var tot := {}
var worst := []
var t_last := 0
func _process(_d: float) -> void:
	n += 1; if n % 20 == 0: print("F", n, " t=", Time.get_ticks_msec())
	if n == 1: seed(7)
	if n == 3: battle.gov_on = false; battle.cam_mode = 1; RenderingServer.render_loop_enabled = false
	if n == 3: battle.core_rest = {"hss": true, "xzd": true, "moon": true}; battle.glow_cpu = []; if battle.get("list_spawn") != null: battle.list_spawn = -1
	if n < 60: return
	if n == 60: battle.prof = {}; if battle.get("prof_d") != null: battle.prof_d = {}
	if n == 60: battle.prof_on = true; battle.prof_t = -1e9; return
	battle.pl["hull"] = 400.0
	var f := {}; var sum := 0.0
	for D in [battle.prof, battle.get("prof_d") if battle.get("prof_d") != null else {}]:
		for k in D: f[k] = D[k]; tot[k] = tot.get(k, 0.0) + D[k]
	for k in battle.prof: sum += battle.prof[k] if k != "cam+cabin" else 0.0
	worst.append([sum, n, f]); battle.prof.clear(); if battle.get("prof_d") != null: battle.prof_d.clear()
	if n >= N:
		var ks := tot.keys(); ks.sort_custom(func(a, b): return tot[a] > tot[b]); var L := ""
		var avg := 0.0
		for w in worst: avg += w[0]
		for k in ks: L += "%s %.2f | " % [k, tot[k] / worst.size() / 1000.0]
		worst.sort_custom(func(a, b): return a[0] > b[0])
		print("PROF 平均 %.2f ms 中位 %.2f 船=%d 砲=%d :: %s" % [avg / worst.size() / 1000.0, worst[worst.size() / 2][0] / 1000.0, battle.allies.size() + battle.enemies.size(), battle.shot_count(), L])
		for w in worst.slice(0, 6):
			var q: Array = w[2].keys(); q.sort_custom(func(a, b): return w[2][a] > w[2][b]); var z := ""
			for k in q.slice(0, 7): z += "%s %.1f " % [k, w[2][k] / 1000.0]
			print("  最慢 幀%d %.1f ms: %s" % [w[1], w[0] / 1000.0, z])
		get_tree().quit()
