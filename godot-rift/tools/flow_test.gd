extends SceneTree
## 連段連貫性測試（R95）：--headless --fixed-fps 60 -s res://tools/flow_test.gd，過了印 FLOW OK
## 量：換招 4 幀內關節位移、起手第一幀跳位、命中後著地腳滑速、鏡頭單幀轉角（最快百分之一）、鏡頭換邊
const J := ["torso", "head", "l_hand", "r_hand", "l_shin", "r_shin", "l_foot", "r_foot"]
func _med(a: Array, q := .5) -> float:
	a.sort()
	return 0.0 if a.is_empty() else float(a[int((a.size() - 1) * q)])
func _initialize() -> void:
	RiftGame.mode = "field"
	var g: RiftGame = (load("res://rift.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	g.set_process(false)
	seed(11)
	g.core.clear()
	for i in 260:
		g.god = true
		g.tick(1.0 / 60.0)
	var d := g.duel
	var pose: Array = []
	var jump: Array = []
	var slide: Array = []
	var turn: Array = []
	var flips := 0
	var links := 0
	var all := 0
	for run in 10:
		for w in 50:
			g.god = true
			g.tick(1.0 / 60.0)
		var id := -1
		for k in g.core.near_ids(g.pl.pos + Vector3(0, 1, 0), 45.0, 40):
			if int((g.core.info(k) as PackedFloat32Array)[3]) < 3:
				id = k
				break
		if id < 0:
			continue
		g.duel_begin(id)
		var h: Array = []
		var n := 0
		while d.on and n < 900:
			n += 1
			g.god = true
			var sd := d.side
			g.tick(1.0 / 60.0)
			if not d.small:
				break
			var o: Vector3 = d.sam.j["hip"].global_position
			var q: Array = [o]
			for s in J:
				q.append((d.sam.j[s] as Node3D).global_position - o)
			h.append({"q": q, "ch": d.chain, "ph": d.ph, "st": d.struck, "hs": d.hs, "c": -d.cam.global_basis.z, "gy": g.core.ground(o.x, o.z)})
			flips += int(sd != d.side)
			if g.qte.on and g.qte.state == 1 and g.qte.t > .25:
				g.qte.press(g.qte.keys[g.qte.idx])
			if d.chain >= 12:
				d.leave = true
		for i in range(1, h.size() - 4):
			var a: Dictionary = h[i - 1]
			var b: Dictionary = h[i]
			if i > 15:
				turn.append(rad_to_deg((a["c"] as Vector3).angle_to(b["c"])))
			all += int(int(b["ch"]) > int(a["ch"]))
			if int(b["ch"]) > int(a["ch"]) and int(b["ph"]) != 5:
				links += 1
				var m := 0.0
				for k in range(1, J.size() + 1):
					m = maxf(m, ((h[i + 3]["q"][k] as Vector3) - (a["q"][k] as Vector3)).length())
				pose.append(m)
				jump.append(((b["q"][0] as Vector3) - (a["q"][0] as Vector3)).length())
			if int(a["st"]) > 0 and int(b["st"]) > 0 and int(a["ph"]) == 2 and int(b["ph"]) == 2 and int(a["ch"]) == int(b["ch"]) and float(a["hs"]) <= 0.0 and float(b["hs"]) <= 0.0:
				for k in [7, 8]:
					var p: Vector3 = a["q"][0] + a["q"][k]
					var r: Vector3 = b["q"][0] + b["q"][k]
					if p.y - g.core.ground(p.x, p.z) < .13 and r.y - g.core.ground(r.x, r.z) < .13:
						slide.append(Vector2(r.x - p.x, r.z - p.z).length() * 60.0)
	var v := [_med(pose), _med(jump, .9), _med(slide), _med(turn, .99), float(flips) / maxf(1.0, all)]
	print("FLOW 換招 %d 次：4 幀關節 %.2f 公尺｜首幀位移（九成內）%.2f｜命中後腳滑 %.2f 公尺／秒｜鏡頭最快 1%% 每幀 %.1f 度｜換邊 %.0f%%" % [links, v[0], v[1], v[2], v[3], v[4] * 100.0])
	print("FLOW OK" if links > 12 and v[0] < .85 and v[1] < .25 and v[2] < .5 and v[3] < 9.0 and v[4] < .30 else "FLOW 未過")
	quit()
