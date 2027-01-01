extends SceneTree
## 裝甲款式轉面圖：-- 輸出.png [款式…]；環境變數 POSE＝姿勢、BIN＝模型檔
func _initialize() -> void:
	var A := OS.get_cmdline_user_args()
	var w := RiftWorld.new()
	w.detail = RiftKit.mip("res://assets/tex/detail.png")
	w.models = RiftKit.load_models(OS.get_environment("BIN") if OS.has_environment("BIN") else "res://data/rift/rift.bin")
	w.pals = RiftKit.PALS.duplicate(true)
	var r := Node3D.new()
	root.add_child(r)
	await process_frame
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(.16, .15, .19)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(.55, .6, .75)
	e.ambient_light_energy = .35
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = e
	r.add_child(we)
	for q in [[Vector3(-.6, .9, .8), 1.05], [Vector3(.9, .3, -.5), .6], [Vector3(.5, .4, .9), .2]]:
		var l := DirectionalLight3D.new()
		l.light_energy = q[1]
		r.add_child(l)
		l.look_at_from_position(q[0], Vector3.ZERO)
	var V := [.45, PI * .5, PI + .45, PI]
	var n := A.size() - 1
	for i in range(n):
		for v in range(4):
			var s := RiftSam.make(w, 0, int(A[i + 1]))
			r.add_child(s)
			s.pose(OS.get_environment("POSE") if OS.has_environment("POSE") else "idle", 0.0)
			s.aim_gun(float(OS.get_environment("GUN")) if OS.has_environment("GUN") else 0.0)
			s.position = Vector3((v - 1.5) * 1.75, -i * 2.35, 0)
			s.rotation.y = V[v]
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = n * 2.35
	r.add_child(c)
	c.position = Vector3(0, 1.08 - (n - 1) * 1.175, 10)
	for i in 6: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(A[0])
	quit()
