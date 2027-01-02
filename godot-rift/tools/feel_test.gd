extends SceneTree
## 打擊感規則測試（R45）：--headless --fixed-fps 60 -s res://tools/feel_test.gd
## 量：停格中按的鍵有沒有算、停格時蟲有沒有先滑走、停格後才擊退、進出連段鏡頭有沒有硬切。全過印 FEEL OK
var g: RiftGame
func _initialize() -> void:
	RiftGame.mode = "field"
	g = (load("res://rift.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	g.set_process(false)
	seed(3)
	g.core.clear()
	for i in 260:
		g.god = true
		g.tick(1.0 / 60.0)
	var d := g.duel
	var early := 0      # 停格期間按下
	var used := 0       # 其中真的接出下一招
	var slip := 0.0     # 停格期間蟲移動（公尺）
	var stops: Array = []
	var kills: Array = []
	var jump_in := 0.0
	var jump_out := 0.0
	var want := false
	var last_kill := 0.0
	var runs := 0
	for turn in 8:
		for w in 40:
			g.god = true
			g.tick(1.0 / 60.0)
		var id: int = -1
		for k in g.core.near_ids(g.pl.pos + Vector3(0, 1, 0), 40.0, 30):
			if int((g.core.info(k) as PackedFloat32Array)[3]) < 3:
				id = k
				break
		if id < 0:
			continue
		runs += 1
		var c0 := root.get_camera_3d().global_position
		g.duel_begin(id)
		last_kill = g.rt
		var n := 0
		var h0 := Vector3.ZERO
		var was := 0.0
		var ch := 0
		while d.on and n < 1800:
			n += 1
			g.god = true
			g.tick(1.0 / 60.0)
			var c1 := root.get_camera_3d().global_position
			if n <= 3:
				jump_in = maxf(jump_in, c1.distance_to(c0))
			c0 = c1
			if d.hs > 0.0 and was <= 0.0:
				h0 = d.bug_x.origin
				stops.append(d.hs)
			elif d.hs > 0.0:
				var q := d.bug_x.origin.distance_to(h0)
				if q > .16 and not d.sam.mv.has("carry"):
					print("FEEL 　偷跑 %.0f 公分 %s lift %.2f off %.2f 第%d下" % [q * 100, d.beats[d.beat], d.lift, d.off, d.struck])
				if not d.sam.mv.has("carry"):   # 抓在手上的本來就跟著手走
					slip = maxf(slip, q)
			was = d.hs
			if d.chain > ch:
				ch = d.chain
				kills.append(g.rt - last_kill)
				last_kill = g.rt
				if want:
					want = false
			if g.qte.on and g.qte.state == 1:
				if g.qte.kind == "hold":
					g.qte.press(g.qte.keys[0])
				elif d.hs > 0.0 and g.qte.t > .02:
					g.qte.press(g.qte.keys[g.qte.idx])
					if g.qte.state == 2:
						early += 1
				elif d.hs <= 0.0 and (not d.small or d.ph == 1):
					g.qte.press(g.qte.keys[g.qte.idx])
			if d.ph == 2 and d.small and early > used and d.buf == 0 and d.hs <= 0.0 and d.struck == 0:
				used = early
			if d.chain >= 9:
				d.leave = true
		for w in 16:
			g.god = true
			g.tick(1.0 / 60.0)
			var c1 := root.get_camera_3d().global_position
			jump_out = maxf(jump_out, c1.distance_to(c0))
			c0 = c1
	stops.sort()
	kills.sort()
	print("FEEL 連段 %d 次：停格中按下 %d 次、接出 %d 次；停格中位 %.0f 毫秒、最長 %.0f；每隻間隔中位 %.2f 秒" % [runs, early, used, stops[int(stops.size() * .5)] * 1000, stops[-1] * 1000, kills[int(kills.size() * .5)] if kills.size() else 0.0])
	print("FEEL 停格時蟲的位移最多 %.0f 公分（含抖動）；鏡頭每幀最大跳動 進場 %.2f 退場 %.2f 公尺" % [slip * 100, jump_in, jump_out])
	print("FEEL 打倒 %d 隻，其中 %.0f%% 在停格中就按好下一鍵" % [kills.size(), 100.0 * early / maxf(1, kills.size())])
	var ok := early > kills.size() * .5 and used >= early - 2 and slip < .16 and jump_in < 1.0 and jump_out < 1.6
	print("FEEL OK" if ok else "FEEL 未過")
	quit()
