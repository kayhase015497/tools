extends Node
## 無畫面：十種陣亡 × 兩種機型，記錄黑幕、倒數、殘骸數、重生
var battle
var jobs: Array = []
var st := 0
var log_ := {}
var maxb := 0
var cnt := 0
var t := 0.0
func _ready():
	for k in (OS.get_environment("KIND")).split(","):
		for ty in Death.DUR.keys(): jobs.append([ty, k])
func _process(d):
	t += d
	if battle.pl.is_empty() or t < 1.0: return
	var P = battle.pl; var D = battle.death; var ui = battle.ui
	match st:
		0:
			if jobs.is_empty(): print("完成 ", cnt); get_tree().quit(); return
			if battle.launch.on: battle.launch.release(true)
			if P["dead"] or D.on or not battle.cabin.on or t < 1.6: battle.cam_mode = 1; return
			P["ship"].kind = jobs[0][1]; P["ship"].d = battle.DEF[jobs[0][1]]; D.force = jobs[0][0]; D.start(); log_ = {}; maxb = 0; t = 1.0; st = 1
		1:
			if D.wreck != null: maxb = maxi(maxb, D.wreck.bodies.size())
			if not D.on:
				log_["end"] = [snappedf(ui.veil.color.a, .01), P["respawn"]]; st = 2; t = 1.0
		2:
			if P["dead"] and P["respawn"] < 1.5 and not log_.has("mid"): log_["mid"] = [snappedf(ui.veil.color.a, .01), snappedf(ui.resp.modulate.a, .01), ui.resp_n.text]
			if not P["dead"]:
				if not log_.has("t"): log_["t"] = snappedf(t - 1.0, .1)
				if t - 1.0 > float(log_["t"]) + 1.6:
					var w = D.wreck; print(jobs[0][0], " ", jobs[0][1], " 零件", maxb, " 結束時黑幕/倒數", log_["end"], " 中途黑幕/字/數字", log_["mid"], " 重生秒", log_["t"], " 之後黑幕", snappedf(ui.veil.color.a, .01), " 字", snappedf(ui.resp.modulate.a, .01), " 殘骸清掉 ", w == null, " 手 ", battle.cabin.hands_node.get_parent() == battle.cabin.root); jobs.pop_front(); cnt += 1; st = 0; t = 1.0
	if t > 25: print("卡住 ", jobs[0], " st", st); get_tree().quit()
