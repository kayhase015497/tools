extends SceneTree
## 機制測試（R49）：部位破壞、手砲三模式、支援口令不衝突、重裝小隊、伏擊與精英。--headless --fixed-fps 60 -s res://tools/mech_test.gd
var bad := 0
func ck(ok: bool, s: String) -> void:
	print("MECH %s %s" % ["○" if ok else "✕", s])
	bad += int(not ok)
func _initialize() -> void:
	RiftGame.mode = "field"
	var g: RiftGame = (load("res://rift.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	g.set_process(false)
	g.god = true
	# 口令
	var ok := true
	for a in RiftSupport.L:
		for b in RiftSupport.L:
			if a != b and str(RiftSupport.L[a][0]).begins_with(str(RiftSupport.L[b][0])):
				ok = false
	ck(ok, "支援口令互不衝突（%d 種）" % RiftSupport.L.size())
	# 部位
	for pt in 2:
		g.core.clear()
		var p: Vector3 = g.pl.pos + Vector3(0, 8, -20)
		var id: int = g.core.spawn(3, p, Vector3.ZERO)
		var broke := false
		for i in 30:
			broke = g.core.part(id, pt, 1.0) or broke
		ck(broke, "%s打得壞" % ["翅膀", "毒腺"][pt])
		if pt == 0:
			for i in 90:
				g.core.step(1.0 / 60.0, g.pl.pos, Vector3.ZERO, true, g.core.army_pos())
			var I: PackedFloat32Array = g.core.info(id)
			ck(I.size() > 0 and I[1] - g.core.ground(I[0], I[2]) < 2.2, "斷翅後墜地（離地 %.1f 公尺）" % (I[1] - g.core.ground(I[0], I[2]) if I.size() else 99.0))
	# 手砲：同一隻蟲打三秒的傷害
	var out: Array = []
	for m in 3:
		g.pl.mode = m
		for kd in [0, 2]:
			g.core.clear()
			g.pl.pitch = 0.0
			var dead := 0
			g.pl.cast = {"fire": true, "charge": false, "run": false, "jump": false, "move": Vector2.ZERO}
			for i in 180:
				if g.core.count() < 6:
					var q: Vector3 = g.pl.eye() + g.pl.aim() * (9.0 + randf() * 3.0) + g.pl.aim().cross(Vector3.UP) * randf_range(-1.2, 1.2)
					g.core.spawn(kd, q, Vector3.ZERO)
				var k0: int = g.core.get_kills()
				g.pl.step(1.0 / 60.0)
				dead += g.core.get_kills() - k0
				g.core.step(0.0001, g.pl.pos, Vector3.ZERO, false, PackedVector3Array())
			out.append(dead)
	g.pl.cast = {}
	print("MECH 三秒擊殺 速射 幼%d 蝕%d｜霰射 幼%d 蝕%d｜貫穿 幼%d 蝕%d" % out)
	ck(out.min() > 0, "三種模式都打得死")
	# 重裝小隊
	g.core.army_clear()
	g.mission.support.call_("heavy")
	ck(g.core.army_alive() == 3, "重裝小隊三台")
	g.mission.support.call_("napalm")
	for i in 600:
		g.tick(1.0 / 60.0)
		g.god = true
	g.mission._elite_pack()
	g.mission.ambush_t = .1
	for i in 120:
		g.tick(1.0 / 60.0)
		g.god = true
	ck(g.core.count() > 20, "精英與伏擊出得來（場上 %d 隻）" % g.core.count())
	print("MECH OK" if bad == 0 else "MECH 失敗 %d 項" % bad)
	quit()
