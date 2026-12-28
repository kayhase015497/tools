extends SceneTree
## 步態對照：godot --headless --path godot -s tools/gait_parity.gd -- <gait.js --dump 的檔案>。同一組輸入，逐幀比對網頁版
func _init() -> void:
	var D: Array = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var C := {"走路": [2.1, 0.0, 0.0, 0.0], "跑步": [5.6, 1.0, 0.0, 0.0], "小艙慢走": [1.1, 0.0, 0.0, 0.0], "後退": [2.1, 0.0, PI, 0.0], "左移": [2.1, 0.0, PI / 2, 0.0], "右前": [2.1, 0.0, -PI / 4, 0.0], "原地轉身": [0.0, 0.0, 0.0, 2.2], "邊走邊轉": [2.1, 0.0, 0.0, 1.5]}
	var worst := 0.0
	var n := 0
	for nm in C:
		var c: Array = C[nm]
		var rows := {}
		for r in D:
			if r[0] == nm:
				rows[int(r[1])] = r
		var g := Gait.new()
		var dt := 1.0 / 60.0
		var x := 0.0
		var z := 0.0
		var yaw := 0.0
		var vx := 0.0
		var vz := 0.0
		var run := 0.0
		for i in range(360):
			var tt := i * dt
			var sp: float = 0.0 if tt < .3 else c[0]
			yaw += c[3] * dt
			run += (c[1] - run) * minf(1.0, dt * 6.0)
			var s: float = (2.1 + 3.5 * run if sp > 0.0 else 0.0) if c[1] > 0.0 else sp
			var a := minf(1.0, dt * 9.0)
			vx += (sin(yaw + c[2]) * s - vx) * a
			vz += (cos(yaw + c[2]) * s - vz) * a
			x += vx * dt
			z += vz * dt
			g.step(dt, x, z, yaw, vx, vz, run)
			if rows.has(i):
				var q: Array = rows[i]
				var w := [g.ph, g.up, g.side, g.pelvis_y, g.L.x, g.L.z, g.L.h, g.L.knee, g.R.x, g.R.z, g.R.toe, g.arm["L"].sh, g.arm["R"].el, g.torso_yaw]
				for k in range(w.size()):
					var e := absf(w[k] - float(q[k + 2]))
					if k == 0:
						e = minf(e, 1.0 - e)
					n += 1
					if e > worst:
						worst = e
						print(nm, " 幀 ", i, " 第 ", k, " 項 差 ", e)
	print("比對 ", n, " 個數值，最大差 ", worst, "  ", "一致" if worst < 1e-3 and n > 1000 else "不一致")
	quit()
