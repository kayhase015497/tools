class_name Bench
extends Node
@warning_ignore_start("integer_division")   # 刻意的寫法，不必提醒（真正的錯誤才看得到）
## 效能測試（Build 58，F8 或暫停選單 GAME 頁）：在會戰裡依序跑六個固定場景，各約 6 秒，量平均與最差 1% 幀率，並把一幀拆成：模擬腳本、繪製準備、其他（等顯示卡、驅動、引擎），以及兩個畫面的 GPU 毫秒（Build 67）。
## 結果顯示在畫面、複製到剪貼簿、寫入 user://bench.txt。

const SEC := 6.0
var b
var on := false
var out := ""
var lab: Label
var _keep := {}

func setup(battle) -> void:
	b = battle
	var l := CanvasLayer.new()
	l.layer = 9
	add_child(l)
	lab = Label.new()
	lab.position = Vector2(24, 90)
	lab.add_theme_font_size_override("font_size", 18)
	lab.add_theme_color_override("font_outline_color", Color.BLACK)
	lab.add_theme_constant_override("outline_size", 6)
	lab.visible = false
	l.add_child(lab)

func _swarm(hp: Vector3) -> void:   # 座艙前方就是滿滿的蟲雲
	_cockpit(hp)
	var s = b.pl["ship"]
	b.swarm.spawn(3, s.pos + Basis(s.q).z * 700.0, 420.0, Vector3.ZERO, 500)

func close() -> void:
	lab.visible = false

func run() -> void:
	if on or not b.started or not b.clashy() or b.pl.is_empty():
		lab.text = "BENCHMARK needs a running Fleet Clash or Swarm battle (F8)"
		lab.visible = true
		b.fxc.later(4.0, func(): if not on: lab.visible = false)
		return
	on = true
	lab.visible = true
	if b.bpaused:
		b.resume_game()
	if b.role != "pilot":
		b.set_role("pilot")
	if b.launch.on:
		b.launch.release(true)
	if b.cine.on:
		b.cine.q.clear()
		b.cine.end()
	_keep = {"gov": b.gov_on, "scale": get_viewport().scaling_3d_scale, "cam": b.cam_mode, "vs": DisplayServer.window_get_vsync_mode(), "fps": Engine.max_fps}
	b.gov_on = false
	b._set_scale(float(b.opt["res_scale"]))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var main := get_viewport().get_viewport_rid()
	var near: RID = b.cabin.vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(main, true)
	RenderingServer.viewport_set_measure_render_time(near, true)
	var sz := get_viewport().get_visible_rect().size
	var head := "Godot build %d · %s · %dx%d · preset %s · AA %d · shadows %d · backdrop %d" % [b.BUILD, RenderingServer.get_video_adapter_name(), int(sz.x), int(sz.y), ["High", "Balanced", "Low", "Custom"][int(b.opt["preset"])], int(b.opt["aa"]), int(b.opt["shadows"]), b.bg_n]
	out = head + " · debugger %s · Godot %s\nscene             avg 1%%low| frame|   sim render  other| gpu  cab | ships      (ms; other = GPU wait, driver, engine)\n" % ["ON" if EngineDebugger.is_active() else "off", Engine.get_version_info()["string"]]
	var h = b.launch.home()
	var hp: Vector3 = h.pos if h != null else Vector3.ZERO
	for sc in ([["swarm cockpit", _swarm]] if b.swarm != null else []) + [["cockpit combat", _cockpit], ["hangar launch", _hangar], ["armada wide", _wide], ["station close", _close], ["capital blasts", _blasts], ["commander view", _cmd]]:
		(sc[1] as Callable).call(hp)
		lab.text = out + String(sc[0]) + " …"
		if b.swarm != null:   # 蟲群：每個場景都補滿到上限再量
			b.swarm.spawn(3, hp + Vector3(0, 0, -2600), 1800.0, Vector3(0, 0, 90), b.swarm.cap / 2)
			b.swarm.spawn(0, hp + Vector3(0, 0, -2600), 1800.0, Vector3(0, 0, 90), b.swarm.cap / 2)
		for i in range(20):
			await get_tree().process_frame
		var T: Array = []
		var g := 0.0
		var gc := 0.0
		var c := 0.0
		var t := 0.0
		var last := Time.get_ticks_usec()
		var bt := 0.0
		b.prof = {}
		b.prof_d = {}
		b.prof_on = true
		var was := {}     # Build 94：每幀各段耗時，找出最慢的幀是誰造成的
		var F: Array = []
		var su := 0.0
		var rc := 0.0
		while t < SEC:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			var d := (now - last) / 1e6
			last = now
			t += d
			T.append(d)
			var fr1 := {}
			for D in [b.prof, b.prof_d]:
				for k in D:
					fr1[k] = float(D[k]) - float(was.get(k, 0.0))
					was[k] = D[k]
			F.append([d, fr1, RenderingServer.get_frame_setup_time_cpu() + RenderingServer.viewport_get_measured_render_time_cpu(main)])
			g += RenderingServer.viewport_get_measured_render_time_gpu(main)
			if b.cabin.on:
				gc += RenderingServer.viewport_get_measured_render_time_gpu(near)
			su += RenderingServer.get_frame_setup_time_cpu()
			rc += RenderingServer.viewport_get_measured_render_time_cpu(main) + (RenderingServer.viewport_get_measured_render_time_cpu(near) if b.cabin.on else 0.0)
			b.pl["hull"] = b.pl["hull_max"]
			if sc[0] == "capital blasts":
				bt -= d
				if bt < 0.0:
					bt = .5
					var p: Vector3 = b.cam.global_position - b.cam.global_transform.basis.z * randf_range(900, 2400) + FxCore.rdir() * 500.0
					Explosion.spawn(b, p, randf_range(60, 180), randi() % 2, -1, true)
					b.hfx.light(p, Color(1, .7, .4), 1500, 12, 1.0)
		T.sort()
		var n := T.size()
		var sum := 0.0
		for x in T:
			sum += x
		var w := maxi(1, n / 100)
		var ws := 0.0
		b.prof_on = false
		var parts := ""
		for k in b.prof:   # 模擬腳本各段
			var ms: float = float(b.prof[k]) / 1000.0 / n
			c += ms * n
			if ms >= 0.3:
				parts += " %s %.1f" % [k, ms]
		for i in range(w):
			ws += T[n - 1 - i]
		var fr := sum / n * 1000.0
		out += "%-16s %5.1f %5.1f | %5.1f | %5.1f %6.1f %6.1f | %4.1f %4.1f | %d\n" % [sc[0], n / sum, w / ws, fr, c / n, (su + rc) / n, maxf(0.0, fr - (c + su + rc) / n), g / n, gc / n, b.allies.size() + b.enemies.size()]
		var det := ""
		var dk: Array = b.prof_d.keys()
		dk.sort_custom(func(p, q): return b.prof_d[p] > b.prof_d[q])
		for k in dk.slice(0, 9):
			det += " %s %.2f" % [k, float(b.prof_d[k]) / 1000.0 / n]
		F.sort_custom(func(p, q): return p[0] > q[0])
		var slow := {}
		var m := mini(maxi(3, w), F.size())
		var sim := 0.0
		var rs := 0.0
		var sd := 0.0
		for i in range(m):
			sd += F[i][0] * 1000.0 / m
			rs += F[i][2] / m
			for k in F[i][1]:
				var v: float = F[i][1][k] / 1000.0 / m
				slow[k] = slow.get(k, 0.0) + v
				if b.prof.has(k):
					sim += v
		var sk: Array = slow.keys()
		sk.sort_custom(func(p, q): return slow[p] > slow[q])
		var sl := ""
		for k in sk.slice(0, 7):
			sl += " %s %.1f" % [k, slow[k]]
		out += "    detail:%s\n    slowest %d frames %.1f ms (sim %.1f, render %.1f):%s\n" % [det, m, sd, sim, rs, sl]
		out += "    sim:%s · draws %d · objs %d\n" % [parts, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)]
	b.lookdev = null
	b.gov_on = _keep["gov"]
	b._set_scale(_keep["scale"])
	b.cam_mode = _keep["cam"]
	DisplayServer.window_set_vsync_mode(_keep["vs"])
	Engine.max_fps = _keep["fps"]
	if b.role != "pilot":
		b.set_role("pilot")
	DisplayServer.clipboard_set(out)
	var f := FileAccess.open("user://bench.txt", FileAccess.WRITE)
	if f != null:
		f.store_string(out)
	lab.text = out + "\n(copied to clipboard — F8 to close)"
	print(out)
	on = false

var cam_locked := false
func _lock(p: Vector3, at: Vector3, fov: float) -> void:
	b.lookdev = self
	cam_locked = true
	b.cabin_hide()
	b.cam.global_position = p
	b.cam.look_at(at, Vector3.UP)
	b.cam.fov = fov

func _cockpit(_h: Vector3) -> void:
	cam_locked = false
	b.cam_mode = 1
func _hangar(_h: Vector3) -> void:
	b.launch.begin(true)
	b.launch.y = 0.0
	b.launch.z = -Hangar.LEN
	b.launch.lit = 20.0
	b.launch.door = 1.0
	b.launch.state("ready")
func _wide(h: Vector3) -> void:
	if b.launch.on:
		b.launch.release(true)
	_lock(h + Vector3(900, 700, 3200), h + Vector3(500, 0, -9000), 60)
func _close(h: Vector3) -> void:
	_lock(h + Vector3(700, 260, 1300), h, 55)
func _blasts(h: Vector3) -> void:
	_lock(h + Vector3(0, 900, 2600), h + Vector3(0, 0, -3000), 60)
func _cmd(_h: Vector3) -> void:
	cam_locked = false
	b.set_role("commander")
