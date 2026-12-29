extends Node
## 整場對戰：飛彈目標、結構損失、每幀耗時
var battle
var n := 0
var tg := {}
var us := 0
var mx := 0
var seen := {}
var lost := {}
var deb := 0
var lay := 0
func _process(_d: float) -> void:
	n += 1
	if n == 3: battle.gov_on = false; battle.cam_mode = 1
	if n < 5: return
	battle.pl["hull"] = 400.0
	var t := Time.get_ticks_usec(); battle.hst.step(0.0); var u := Time.get_ticks_usec() - t; us += u; mx = maxi(mx, u)
	for s in battle.hst.live:
		if not s.st.is_empty(): lost[s] = [s.kind, s.st["lost"]]
	deb = maxi(deb, battle.hst.debris.size()); lay = maxi(lay, battle.hst.live.size())
	if battle.gt > 75.0:
		var k := {}
		for s in lost: k.get_or_add(lost[s][0], []).append(lost[s][1])
		for z in k: k[z].sort(); print(z, " 艘=", k[z].size(), " 中位=", k[z][k[z].size() / 2], " 最大=", k[z][-1])
		print("脫落塊最多=", deb, " 受損艦最多=", lay, " fx us=", us / n, " max=", mx)
		if battle.has_method("prof_dump"): battle.prof_dump()
		get_tree().quit()
