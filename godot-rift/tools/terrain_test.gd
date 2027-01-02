extends SceneTree
## 地形尖刺檢查：相鄰格高低差的「來回跳」不可太大（犁溝曾因漏格長出一片尖刺）。通過印 TERRAIN OK
func _initialize() -> void:
	var bad := 0
	for lv in ["plains", "forest"]:
		RiftGame.mode = "field"
		RiftGame.level = lv
		var g: RiftGame = (load("res://rift.tscn") as PackedScene).instantiate()
		root.add_child(g)
		await process_frame
		var h: PackedFloat32Array = g.world.hf
		var W := RiftWorld.W
		var n := 0
		for z in range(940, 1480):
			for x in range(60, W - 60):
				var o := z * W + x
				if h[o] < -2.5 or h[o] > 10.0 or minf(minf(h[o - 3], h[o + 3]), minf(h[o - 3 * W], h[o + 3 * W])) < -3.0:   # 只看可走的地面：裂縫邊、岩壁不算
					continue
				var a := h[o] - h[o - 1]
				var b := h[o + 1] - h[o]
				var c := h[o] - h[o - W]
				var d := h[o + W] - h[o]
				if (a * b < 0.0 and minf(absf(a), absf(b)) > 1.5) or (c * d < 0.0 and minf(absf(c), absf(d)) > 1.5):
					n += 1
					if n < 4:
						print("TERRAIN 尖刺 %s (%d, %d)" % [lv, x - 384, z - 672])
		print("TERRAIN %s 尖刺 %d" % [lv, n])
		bad += int(n > 80)
		g.queue_free()
		await process_frame
	print("TERRAIN OK" if bad == 0 else "TERRAIN 未過")
	quit()
