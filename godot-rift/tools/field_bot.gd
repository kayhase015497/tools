extends SceneTree
## 平原戰機器人：--headless --fixed-fps 60 -s res://tools/field_bot.gd -- --rift-auto --rift-mortal [--rift-diff=0..2]　環境變數 SEC＝秒、SD＝種子
## 印出：每分鐘死亡、連段長度、隊友擊殺佔比、隊友卡住比例。最後印 BOT OK
var g: RiftGame
var last := 0
var chains: Array = []
var prev := 0
var prev_pos: PackedVector3Array = []
var stuck := 0
var moving := 0
var tick_t := 0.0
var idle := 0      # 隊友發呆：一秒內幾乎沒移動，也不在近戰、重砲、演出、連段
var idle_n := 0
var close := 0     # 正在近戰或連段
var hurt := 0.0
var hp0 := 100.0
var worst := 0.0
var win: Array = []
func _initialize() -> void:
	for a_ in OS.get_cmdline_user_args():
		if a_.begins_with("--rift-level="):
			RiftGame.level = a_.get_slice("=", 1)
	seed(int(OS.get_environment("SD")) if OS.has_environment("SD") else 1)
	RiftGame.mode = "field"
	g = (load("res://rift.tscn") as PackedScene).instantiate()
	root.add_child(g)
	root.disable_3d = true
func _process(_d: float) -> bool:
	if g.mission == null:
		return false
	if not g.duel.on and last > 0:
		chains.append(last)
	last = g.duel.chain if g.duel.on else 0
	var l := maxf(0.0, hp0 - g.pl.hp - g.pl.armor)   # 一秒內掉多少血
	hp0 = g.pl.hp + g.pl.armor
	hurt += l
	win.append([g.rt, l])
	while win.size() > 0 and g.rt - float(win[0][0]) > 1.0:
		win.pop_front()
	var s1 := 0.0
	for w in win:
		s1 += float(w[1])
	worst = maxf(worst, s1)
	if g.time - tick_t > 1.0:   # 每秒檢查隊友：想走（目標還遠）卻沒動＝卡住
		tick_t = g.time
		var P: PackedVector3Array = g.core.army_pos()
		for i in range(mini(P.size(), prev_pos.size())):
			if P[i].y < -999.0 or prev_pos[i].y < -999.0:
				continue
			idle_n += 1
			close += int(int((g.core.army_info(i) as PackedFloat32Array)[4]) in [2, 9])
			if P[i].distance_to(prev_pos[i]) < 1.5 and int((g.core.army_info(i) as PackedFloat32Array)[4]) in [0, 1]:
				idle += 1
			if g.core.has_method("army_want") and not g.core.army_want(i):
				continue
			if not g.core.has_method("army_want") and Vector2(P[i].x - g.mission.front.x, P[i].z - g.mission.front.z).length() < 45.0:
				continue
			moving += 1
			if P[i].distance_to(prev_pos[i]) < .4:
				stuck += 1
		prev_pos = P
	if g.mission.ended > 0 or g.rt > float(OS.get_environment("SEC") if OS.has_environment("SEC") else "90"):
		var F: RiftField = g.mission
		var sum := 0
		for c in chains:
			sum += c
		print("BOT 難度%d %.0f 秒｜結果 %s 目標 %d/3 撤離 %.0f 支援 %d｜倒下 %d｜受傷 %.0f（一秒最多 %.0f）｜擊殺 %d（玩家 %.0f）｜連段 %d 次 平均 %.1f 最長 %d｜隊友 %d 陣亡 %d｜卡住 %.2f%%（%d）｜發呆 %.1f%%｜近戰 %.1f%%｜蟲 %d｜首領 %d 次（打斷 %d）｜模擬 %.2f ms" % [F.lv, g.rt, ["進行中", "成功", "失敗"][F.ended], F.obj.filter(func(o: Dictionary) -> bool: return o["done"] and int(o["kind"]) != 3).size(), F.exit_t, F.support.used, F.deaths, hurt, worst, g.score, g.mine, chains.size(), sum / maxf(1, chains.size()), g.duel.best, g.core.army_alive(), g.fallen, 100.0 * stuck / maxf(1, moving), moving, 100.0 * idle / maxf(1, idle_n), 100.0 * close / maxf(1, idle_n), g.core.count(), F.boss.beaten, F.boss.cuts, g.core_ms])
		print("BOT OK")
		return true
	return false
