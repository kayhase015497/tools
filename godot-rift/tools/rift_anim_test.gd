extends SceneTree
## 動作自動檢查：腳滑、關節上限、關節跳動、循環接縫。無畫面，約 10 秒。最後印 ANIM OK
const RAD := PI / 180.0
var bad := 0
func fail(s: String) -> void:
	bad += 1
	if bad < 14:
		print("ANIM 不合格：", s)
func _initialize() -> void:
	var w := RiftWorld.new()   # 不載入模型，只要骨架
	w.pals = [[]]
	var core = ClassDB.instantiate("RiftCore")
	RiftSam.core = core
	var s := RiftSam.make(w)
	root.add_child(s)
	await process_frame
	# 一、步態：各種速度
	for v in [1.4, 3.0, 5.0, 8.0, 12.0, 16.0, 22.0]:
		var S: float = core.gait(v, 0.0)[61]
		var N := 480
		var T: float = S / v
		var slide := 0.0
		var pen := 0.0
		var prev := {}
		var pa: Array = []
		var pv: Array = []
		var acc := 0.0
		var spd := 0.0
		var first: Array = []
		var headw := 0.0
		for i in range(N + 3):
			var f := fmod(i / float(N), 1.0)
			var g: PackedFloat32Array = core.gait(v, f)
			var P := {}
			var a: Array = []
			for q in range(RiftSam.JN.size()):
				P[RiftSam.JN[q]] = Vector3(g[q * 3], g[q * 3 + 1], g[q * 3 + 2])
				if q < 15:
					a.append(P[RiftSam.JN[q]])
			var raw := P.duplicate()
			s.position = Vector3(0, 0, v * T * i / N)
			s._apply(P, 0.0)
			for q in RiftSam.JN:
				if not q in ["drop", "lie", "turn", "wing"] and (raw[q] as Vector3).distance_to(P[q]) > .05:
					fail("步態 %.1f %s 超過關節上限 %s" % [v, q, raw[q]])
			for q in range(2):
				var nm := ["l_", "r_"][q] as String
				var b := s.ball(nm)
				if g[57 + q] > .5:
					if prev.has(nm):
						slide = maxf(slide, Vector2(b.x - prev[nm].x, b.z - prev[nm].z).length())
					else:
						prev[nm] = b
					pen = maxf(pen, absf(b.y))
				else:
					prev.erase(nm)
					if b.y < -.03:
						fail("步態 %.1f %s 擺動時腳掌穿地 %.3f φ=%.2f" % [v, nm, b.y, f])
			var fw := (s.j["head"] as Node3D).global_transform.basis.z
			headw = maxf(headw, absf(atan2(fw.x, fw.z)) / RAD)
			if pa.size() > 0:
				var va: Array = []
				for q in range(15):
					va.append(((a[q] as Vector3) - (pa[q] as Vector3)) / (T / N))
					spd = maxf(spd, (va[q] as Vector3).length())
				if pv.size() > 0:
					for q in range(15):
						acc = maxf(acc, ((va[q] as Vector3) - (pv[q] as Vector3)).length())
				pv = va
			pa = a
			if i == 0:
				first = a
			if i == N:
				for q in range(15):
					if (a[q] as Vector3).distance_to(first[q]) > .01:
						fail("步態 %.1f 循環接縫 %s" % [v, RiftSam.JN[q]])
		print("ANIM 步態 %.1f m/s 步幅 %.2f m 步頻 %.2f 步/秒 滑步 %.1f mm 腳離地誤差 %.1f mm 頭部擺動 %.1f° 最快關節 %.0f°/秒 速度跳動 %.0f°/秒" % [v, S * .5, 2 / T, slide * 1000, pen * 1000, headw, spd, acc])
		if slide > .012:
			fail("步態 %.1f 滑步 %.1f mm" % [v, slide * 1000])
		if pen > .012:
			fail("步態 %.1f 觸地高度誤差" % v)
		if headw > 6.0:
			fail("步態 %.1f 頭部不穩" % v)
		if acc > 60.0 + spd * .16:
			fail("步態 %.1f 關節跳動 %.0f" % [v, acc])
	# 二、招式
	s.position = Vector3.ZERO
	for n in RiftMoves.M:
		s.pose("guard", 0.0)
		s.play(RiftMoves.M[n])
		s.release()
		var dt := 1.0 / 240.0
		var pa := {}
		var pq := {}
		var pv := {}
		var mx := 0.0
		var ja := 0.0
		var slide := 0.0
		var pp := {}
		var t := 0.0
		while t < float(RiftMoves.M[n]["end"]) + .3:
			s.step(dt)
			t += dt
			for q in RiftSam.JN:
				if q in ["drop", "lie", "turn", "wing"]:
					continue
				var a: Vector3 = s.ang[q]
				if (RiftMoves.M[n] as Dictionary).has("clip"):   # 真人動作：看實際旋轉速度（角度數值會跳 180 度，不能直接相減）
					var qn: Quaternion = (s.j[q] as Node3D).quaternion
					if pq.has(q):
						mx = maxf(mx, rad_to_deg((pq[q] as Quaternion).angle_to(qn)) / dt)
					pq[q] = qn
					continue
				if pa.has(q):
					var va: Vector3 = (a - (pa[q] as Vector3)) / dt
					mx = maxf(mx, va.length())
					if pv.has(q):
						ja = maxf(ja, (va - (pv[q] as Vector3)).length() / dt)
					pv[q] = va
				pa[q] = a
			for q in s.plant:
				var b := s.ball(q)
				if pp.has(q) and s.mt - float(s.plant[q][1]) > .06 and not s.mv.is_empty():
					var e := 9.0
					for z in s.mv["plant"]:
						if z[0] == q:
							e = float(z[2])
					if s.mt < e - .07:
						slide = maxf(slide, b.distance_to(pp[q]))
				pp[q] = b
			for q in ["l_", "r_"]:
				if s.ball(q).y < -.16 and s.mv.is_empty():
					fail("招式 %s 收招時腳穿地 %.2f" % [n, s.ball(q).y])
		if mx > 4200.0:
			fail("招式 %s 關節太快 %.0f°/秒" % [n, mx])
		if slide > .006:
			fail("招式 %s 踩定的腳滑了 %.1f mm" % [n, slide * 1000])
		if ja > 330000.0:
			fail("招式 %s 關節跳動 %.0f" % [n, ja])
	print("ANIM 招式 %d 種" % RiftMoves.M.size())
	print("ANIM OK" if bad == 0 else "ANIM 失敗 %d 項" % bad)
	quit()
