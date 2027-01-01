extends SceneTree
## 薩姆姿勢檢視：-- 輸出夾 姿勢 [姿勢 …]（一張圖排一列）
func _initialize() -> void:
	var A := OS.get_cmdline_user_args()
	var w := RiftWorld.new()
	w.detail = RiftKit.mip("res://assets/tex/detail.png")
	w.models = RiftKit.load_models("res://data/rift/rift.bin")
	w.pals = RiftKit.PALS.duplicate(true)
	var r := Node3D.new()
	root.add_child(r)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(.16, .13, .14)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(.6, .6, .7)
	e.ambient_light_energy = .5
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = e
	r.add_child(we)
	for q in [[Vector3(-.6, .9, .8), 1.6], [Vector3(.9, .3, -.6), 1.2]]:
		var l := DirectionalLight3D.new()
		l.light_energy = q[1]
		r.add_child(l)
		l.look_at_from_position(q[0], Vector3.ZERO)
	var n := A.size() - 1
	for i in range(n):
		var s := RiftSam.make(w)
		r.add_child(s)
		s.position = Vector3((i % 6 - 2.5) * 1.7, -int(i / 6.0) * 2.7, 0)
		s.rotation.y = .75
		s.pose(A[i + 1], 0.0)
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	var rows := int((n + 5) / 6.0)
	c.size = rows * 2.7
	r.add_child(c)
	c.position = Vector3(0, 1.1 - (rows - 1) * 1.35, 10)
	if n == 3:   # 三個姿勢＝近看頭胸
		c.size = float(OS.get_environment("SZ")) if OS.has_environment("SZ") else 2.1
		for i in range(3):
			r.get_child(3 + i).position = Vector3((i - 1) * c.size * .55, 0, 0)
			r.get_child(3 + i).rotation.y = [0.0, .85, PI][i]
		c.position = Vector3(0, .98 if c.size > 1.5 else 1.55, 10)
	for i in range(6):
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(A[0] + "/sam.png")
	quit()
