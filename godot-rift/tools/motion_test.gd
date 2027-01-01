extends SceneTree
## 動作庫檢查：一、走跑循環的腳滑（著地腳在世界上移動多少）；二、實戰 90 秒各動作觸發次數、有沒有壞值。印 MOTION OK
func _initialize() -> void:
	var w := RiftWorld.new()
	w.pals = [[]]
	var core = ClassDB.instantiate("RiftCore")
	await process_frame
	RiftMotion.setup(core, root)
	RiftSam.core = core
	var s := RiftSam.make(w)
	root.add_child(s)
	await process_frame
	var bad := false
	for v in [1.4, 2.6, 3.8, 5.2, 6.6, 8.0, 12.0, 20.0]:
		var S: float = core.loco(v, 0.0)[61]
		var N := 120
		var T: float = S / v
		var slide := 0.0
		var cnt := 0
		var low := 9.0
		var jump := 0.0
		var pq := {}
		var pf := {}
		for i in range(N * 2):
			var lo: PackedFloat32Array = core.loco(v, fmod(i / float(N), 1.0))
			(s.j["root"] as Node3D).position = Vector3(lo[45], lo[46], lo[47] + v * T * i / N)
			for q in range(15):
				(s.j[RiftSam.JN[q]] as Node3D).rotation_degrees = Vector3(lo[q * 3], lo[q * 3 + 1], lo[q * 3 + 2])
			for f in ["l_", "r_"]:
				var b := s.ball(f)
				low = minf(low, b.y)
				if pf.has(f) and b.y < .035 and (pf[f] as Vector3).y < .035:
					slide += Vector2(b.x - pf[f].x, b.z - pf[f].z).length()
					cnt += 1
				pf[f] = b
			for q in range(15):
				var a := (s.j[RiftSam.JN[q]] as Node3D).quaternion
				if pq.has(q):
					jump = maxf(jump, a.angle_to(pq[q]))
				pq[q] = a
		print("MOTION %.1f m/s 步幅 %.2f 著地滑速 %.2f m/s（%.0f%% 移動速度） 最低 %.3f 最大跳動 %.1f°" % [v, S, slide / maxf(1, cnt) / (T / N), 100.0 * slide / maxf(1, cnt) / (T / N) / v, low, rad_to_deg(jump)])
	w.free()
	s.queue_free()
	RiftGame.mode = "field"
	var g: RiftGame = (load("res://rift.tscn") as PackedScene).instantiate()
	root.add_child(g)
	root.disable_3d = true
	var was := {}
	var n := {}
	while g.rt < 90.0:
		await process_frame
		for i in range(70):
			var a: PackedFloat32Array = g.core.army_info(i)
			if a.is_empty():
				break
			bad = bad or is_nan(a[0]) or is_nan(a[6]) or absf(a[1] - g.core.ground(a[0], a[2])) > 400.0
			if int(a[4]) == 8 and was.get(i, 0) != 8:
				n[int(a[7])] = int(n.get(int(a[7]), 0)) + 1
			was[i] = int(a[4])
	print("MOTION 觸發 ", n)
	print("MOTION 壞值" if bad else "MOTION OK")
	quit()
