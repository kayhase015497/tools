extends SceneTree
## 鏡頭保底：每一招在平地、上坡、下坡的命中瞬間，主角與蟲都要在畫面裡。通過印 FRAME OK
func _initialize() -> void:
	seed(4)
	RiftGame.mode = "field"
	var g: RiftGame = (load("res://rift.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	for i in 30:
		g.tick(1.0 / 60.0)
	var d := g.duel
	var home := g.pl.pos
	var bad := 0
	var n := 0
	var L: Array = d.HIGH + d.DASH + d.NEAR
	for z in range(L.size()):
		for s in 3:
			if d.on:
				d._finish()
			g.core.clear()
			g.core.army_clear()
			g.pl.pos = home + Vector3([0, 14, -16][s], 0, [0, -9, 12][s])
			g.pl.pos.y = g.core.ground(g.pl.pos.x, g.pl.pos.z)
			g.god = true
			for i in 20:   # 讓第一人稱鏡頭先跟過去，不然過渡是從舊位置飛來
				g.tick(1.0 / 60.0)
			g.core.clear()
			g.core.army_clear()
			var p: Vector3 = g.pl.pos + g.pl.fwd() * 7.0
			p.y = g.core.ground(p.x, p.z) + .6
			d.start(g.core.spawn([0, 2, 1][z % 3], p, Vector3.ZERO))
			d.beats = [L[z]]
			d.t = 9.0
			var w := 0
			for i in 200:
				g.god = true
				g.qte.on = true
				g.qte.state = 1
				g.qte.t = 0.0
				w += int(d.ph == 1)
				if w > 20:
					g.qte.state = 2
					g.qte.grade = 2
				var k := d.struck
				d.step(1.0 / 60.0)
				if d.struck > k or not d.on:
					break
			if not d.on or d.id < 0:
				continue
			n += 1
			d.zoom = 0.0   # cam.fov 已經扣過推近量，這裡不可再扣一次
			d.push_in = 0.0
			if not (d._seen(d.sam.global_position + Vector3(0, 1.2, 0)) and d._seen(d.bug_x.origin.lerp(d.sam.global_position + Vector3(0, 1.2, 0), .3))):
				bad += 1
				if bad < 9:
					print("FRAME 出鏡 %s 地形%d" % [L[z], s])
	print("FRAME %s（%d 格，出鏡 %d）" % ["OK" if bad == 0 else "未過", n, bad])
	quit()
