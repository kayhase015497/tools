extends SceneTree
## 招式接觸測試（R39）：每一招擊中的瞬間，拳腳離蟲表面多遠。--headless --fixed-fps 60 -s res://tools/contact_test.gd　環境變數 KIND＝只測一種蟲
## 印出每招最差距離（公分）；小蟲 < 60、真蟄蟲 < 100 印 CONTACT OK（旋身連踢一幀就轉過幾十度，留餘裕）
var g: RiftGame
func _initialize() -> void:
	RiftGame.mode = "field"
	g = (load("res://rift.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	g.set_process(false)
	var d := g.duel
	var bad := 0
	var home := g.pl.pos
	var out: Array = []
	for kind in ([int(OS.get_environment("KIND"))] if OS.has_environment("KIND") else [0, 2, 3]):
		for n in RiftMoves.M:
			if (n as String).begins_with("x_"):
				continue
			if kind < 3 and not (n in d.HIGH or n in d.DASH or n in d.NEAR):
				continue
			for mir in 2:
				g.core.clear()
				g.core.army_clear()
				g.pl.pos = home
				var p: Vector3 = g.pl.pos + g.pl.fwd() * 7.0
				p.y = g.core.ground(p.x, p.z) + .6
				d.start(g.core.spawn(kind, p, Vector3.ZERO))
				d.beats = [n, n]
				d.t = 9.0
				var w := 0.0
				var s0 := 0
				var guard := 0
				var wait := 0
				while guard < 400 and d.on:
					guard += 1
					g.god = true
					g.qte.on = true
					g.qte.state = 1
					g.qte.t = 0.0
					if d.ph == 0:
						d.t = 9.0
					d.struck = d.struck
					s0 = d.struck
					var was := d.ph
					var idb := d.id
					if d.ph == 1:   # 照實際情況先對峙三分之一秒
						wait += 1
					if d.ph == 1 and wait > 20:
						g.qte.on = true
						g.qte.state = 2
						g.qte.grade = 2
					d.step(1.0 / 60.0)
					if was == 2 and (d.struck > s0 or d.id != idb) and not d.con.is_empty():
						var q := d.sam.tip(d.sam.mv["hit"][s0][1]) if not d.sam.mv.is_empty() else Vector3.ZERO
						var m := 9e9
						var X := d.bug_x.affine_inverse()
						var l := X * q
						for v in d._skin():
							m = minf(m, v.distance_squared_to(l))
						w = maxf(w, sqrt(m) * d.len_)
						if OS.has_environment("DBG") and sqrt(m) * d.len_ > .5:
							print("CONTACT 　%s 第%d下 拳腳 %s 蟲 %s lift %.1f off %.1f kind %d beat %d" % [n, s0, (q - d.P).snapped(Vector3.ONE * .1), (d.bug_x.origin - d.P).snapped(Vector3.ONE * .1), d.lift, d.off, d.kind, d.beat])
						if s0 + 1 >= (d.sam.mv["hit"] as Array).size():
							break
				if d.on:
					d._finish()
				out.append([w, "%s%s 蟲%d" % [n, "（第二次）" if mir else "", kind]])
				var no := w > (.60 if kind < 3 else 1.0) or w == 0.0
				bad += int(no)
				if no:
					print("CONTACT 不合格：%s%s 蟲%d %.0f 公分（%s）" % [n, "（第二次）" if mir else "", kind, w * 100.0, "沒打到" if w == 0.0 else "太遠"])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for i in range(mini(24, out.size())):
		print("CONTACT %s %.0f 公分" % [out[i][1], out[i][0] * 100.0])
	print("CONTACT %s（%d 種情況，中位 %.0f 公分，超過 %d）" % ["OK" if bad == 0 else "未過", out.size(), out[int(out.size() * .5)][0] * 100.0, bad])
	quit()
