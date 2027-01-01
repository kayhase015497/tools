class_name RiftBench
extends Node
## 效能測試（F4 或暫停選單，R26；F8 會被 Godot 編輯器拿去停止執行）：自動玩家接手約 40 秒，量平均、最差 1% 幀率與各段耗時，再依序關掉遮擋剔除、虛擬幾何比較。結果顯示在畫面、複製到剪貼簿、寫進 user://rift_bench.txt
var g: RiftGame
var on := false
var lab: Label
func setup(game) -> void:
	g = game
	var l := CanvasLayer.new()
	l.layer = 8
	add_child(l)
	lab = Label.new()
	lab.position = Vector2(30, 200)
	lab.add_theme_font_size_override("font_size", 18)
	lab.add_theme_color_override("font_outline_color", Color.BLACK)
	lab.add_theme_constant_override("outline_size", 6)
	lab.visible = false
	l.add_child(lab)
func toggle() -> void:
	if on:
		return
	if lab.visible:
		lab.visible = false
		return
	if g.mission.cine or g.mission.done or g.hud.dead:
		return
	_run()
func _run() -> void:
	on = true
	lab.visible = true
	var vp := get_viewport()
	var keep := [g.auto_play, g.opt["auto_res"], vp.scaling_3d_scale, vp.use_occlusion_culling, g.god, DisplayServer.window_get_vsync_mode()]
	g.auto_play = true
	g.opt["auto_res"] = false
	vp.scaling_3d_scale = clampf(float(g.opt["res_scale"]), .5, 1.0)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var z := vp.get_visible_rect().size
	var out := "Rift build R%d · %s · %dx%d · preset %s · %s\nscene            avg  1%%low |  gpu   sim  cpu(ms) | draws hidden bugs\n" % [RiftMenu.BUILD, RenderingServer.get_video_adapter_name(), int(z.x), int(z.y), ["High", "Balanced", "Low"][clampi(int(g.opt["preset"]), 0, 2)], g.world.level]
	for s in [["battle 1", 8.0, true, true], ["battle 2", 8.0, true, true], ["battle 3", 8.0, true, true], ["no occlusion", 6.0, false, true], ["no virtual geo", 6.0, true, false]]:
		lab.text = out + str(s[0]) + " …"
		vp.use_occlusion_culling = s[2]
		g.core.set_occ(s[2])
		if g.world.vg != null:
			g.world.vg.show_all(s[3])
		for i in 20:
			await get_tree().process_frame
		var T: Array = []
		var A := [0.0, 0.0, 0.0, 0.0, 0.0]
		var t := 0.0
		var last := Time.get_ticks_usec()
		while t < float(s[1]):
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			T.append((now - last) / 1e6)
			t += T[-1]
			last = now
			A[0] += RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid())
			A[1] += g.core_ms
			A[2] += RenderingServer.viewport_get_measured_render_time_cpu(vp.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu()
			A[3] += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			A[4] += g.core.get_occ()
		T.sort()
		var n := T.size()
		var w := maxi(1, int(n / 100.0))
		var ws := 0.0
		for i in range(w):
			ws += T[n - 1 - i]
		out += "%-15s %5.1f %6.1f | %5.2f %5.2f %6.2f | %5d %6d %5d\n" % [s[0], n / t, w / ws, A[0] / n, A[1] / n, A[2] / n, int(A[3] / n), int(A[4] / n), g.core.count()]
	g.auto_play = keep[0]
	g.opt["auto_res"] = keep[1]
	vp.scaling_3d_scale = keep[2]
	vp.use_occlusion_culling = keep[3]
	g.god = keep[4]
	g.core.set_occ(true)
	if g.world.vg != null:
		g.world.vg.show_all(true)
	DisplayServer.window_set_vsync_mode(keep[5])
	DisplayServer.clipboard_set(out)
	var f := FileAccess.open("user://rift_bench.txt", FileAccess.WRITE)
	if f != null:
		f.store_string(out)
	lab.text = out + "(copied to clipboard — F4 to close)"
	print(out)
	on = false
