extends SceneTree
## 斜坡站姿測試（R42）：隊友在斜坡上，支撐腳離地面多遠。--headless --fixed-fps 60 -s res://tools/slope_test.gd
## 印出：低腳的離地誤差（公分）、兩腳高低差是否跟著坡走；< 4 公分印 SLOPE OK
func _initialize() -> void:
	RiftGame.mode = "field"
	var g: RiftGame = (load("res://rift.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	await process_frame
	var far := PackedFloat32Array()
	var low: Array = []
	var deep := 0.0
	var steep := 0
	var last := {}
	var by := {}
	for i in 2400:
		g.god = true
		g.pl.cast = {"fire": false, "charge": false, "run": false, "jump": false, "move": Vector2.ZERO}
		g.tick(1.0 / 60.0)
		if i % 20 == 10:
			for m in 80:
				var I: PackedFloat32Array = g.core.army_info(m)
				if I.size():
					last[int(I[3])] = Vector3(I[0], I[1], I[2])
		if i < 300 or i % 20:
			continue
		var r: Array = g.core.army_draw(g.pl.pos + Vector3(0, 400, 0), far, 160, 1e6)
		var n: int = r[8][0]
		var a := (r[0] as PackedByteArray).to_float32_array()   # 骨架貼圖：上下兩半輪流，每台 17 個零件 × 16
		var hh := int(r[9]) * 160
		for k in range(n):
			var p: Array = []
			for q in [0, 15, 16]:
				var z: int = ((hh + k) * 17 + q) * 16
				p.append(Vector3(a[z + 3], a[z + 7], a[z + 11]))
			var c: Vector3 = p[0]
			var gr := Vector2(g.core.ground(c.x + 1, c.z) - g.core.ground(c.x - 1, c.z), g.core.ground(c.x, c.z + 1) - g.core.ground(c.x, c.z - 1)) * .5
			if gr.length() < .25 or c.y - g.core.ground(c.x, c.z) > 1.35 or c.y - g.core.ground(c.x, c.z) < .6:   # 只看 14 度以上的坡、站著或跑著的
				continue
			var st := -1
			for m in 80:
				var I: PackedFloat32Array = g.core.army_info(m)
				if I.size() and Vector2(I[0] - c.x, I[2] - c.z).length() < .6 and absf(I[1] + 1.1 - c.y) < .8:
					st = int(I[4])
					if last.has(int(I[3])) and (last[int(I[3])] as Vector3).distance_to(Vector3(I[0], I[1], I[2])) > .4:
						st += 20   # 在跑
			var h0: Array = []
			for f in [p[1], p[2]]:
				h0.append((f as Vector3).y - g.core.ground(f.x, f.z) - .105)
			by.get_or_add(st, []).append(minf(h0[0], h0[1]))
			if st != 0 and st != 1:
				continue
			steep += 1
			var h: Array = []
			for f in [p[1], p[2]]:
				h.append((f as Vector3).y - g.core.ground(f.x, f.z) - .105)
			low.append(minf(h[0], h[1]))
			deep = minf(deep, minf(h[0], h[1]))
	for s in by:
		var z: Array = by[s]
		z.sort()
		print("SLOPE 狀態 %d：%d 筆，最低 %.0f 中位 %.0f 最高 %.0f 公分" % [s, z.size(), z[0] * 100, z[int(z.size() * .5)] * 100, z[-1] * 100])
	low.sort()
	var ab := low.map(func(x: float) -> float: return absf(x))
	ab.sort()
	print("SLOPE 取樣 %d：較低那隻腳離地 中位 %.1f 公分、九成內 %.1f 公分、最深陷地 %.1f 公分" % [steep, ab[int(ab.size() * .5)] * 100, ab[int(ab.size() * .9)] * 100, deep * 100])
	print("SLOPE OK" if ab[int(ab.size() * .5)] < .04 else "SLOPE 未過")
	quit()
