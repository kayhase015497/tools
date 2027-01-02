extends SceneTree
## 飛踢處決（T11、T12）：兩個場景、大蟲兩種，完整播完與中途跳過都要能正常結束。通過印 RIDER OK
var bad := 0
func _initialize() -> void:
	seed(3)
	for lv in ["plains", "forest"]:
		RiftGame.mode = "field"
		RiftGame.level = lv
		var g: RiftGame = (load("res://rift.tscn") as PackedScene).instantiate()
		root.add_child(g)
		await process_frame
		g.set_process(false)
		for i in 60:
			g.tick(1.0 / 60.0)
		for q in [[3, -1], [3, 20], [4, -1], [3, 90]]:
			var d := g.duel
			if d.on:
				d._finish()
			g.core.clear()
			var p: Vector3 = g.pl.pos + g.pl.fwd() * 7.0
			p.y = g.core.ground(p.x, p.z) + .6
			d.rider_t = -99.0
			var bid: int = g.core.spawn(q[0], p, Vector3.ZERO)
			d.start(bid)
			d.beats = ["k_mae"]
			d.fin_q = []
			var w := 0
			var n := 0
			var done := false
			for i in 900:
				g.god = true
				if d.ph != 6 and not done:
					g.qte.on = true
					g.qte.state = 1
					g.qte.t = 0.0
					w += 1 if d.ph == 1 else 0
					if w > 20:
						g.qte.state = 2
						g.qte.grade = 2
				if d.ph == 6:
					done = true
					n += 1
					if n == int(q[1]):
						d.rider_skip()
				g.tick(1.0 / 60.0)
				if done and d.ph != 6:
					break
			var at := d.sam.global_position
			var s: Vector3 = g.core.solid(at, .6)
			s.y = at.y
			var ok := done and d.rider == null and d.id != bid and s.distance_to(at) < 1.0 and absf(at.y - g.core.ground(at.x, at.z)) < 1.0
			print("RIDER %s 蟲%d 跳過%d → %d 幀 %s" % [lv, q[0], q[1], n, "通過" if ok else "失敗 done %s rider %s id %d 岩石 %.1f 離地 %.1f" % [done, d.rider, d.id, s.distance_to(at), at.y - g.core.ground(at.x, at.z)]])
			bad += int(not ok)
		g.queue_free()
		await process_frame
	print("RIDER OK" if bad == 0 else "RIDER 未過 %d" % bad)
	quit()
