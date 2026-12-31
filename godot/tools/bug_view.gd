extends SceneTree
## 蟲群模型檢視：godot --path . -s res://tools/bug_view.gd -- 輸出資料夾 [模型:品種:方位角:仰角 …]
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var M := SwarmFx.load_models()
	var w := Node3D.new()
	root.add_child(w)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.30, 0.31, 0.34)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.78, 0.9)
	e.ambient_light_energy = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.glow_enabled = true
	e.glow_intensity = 0.35
	var we := WorldEnvironment.new()
	we.environment = e
	w.add_child(we)
	for d in [[Vector3(-0.6, 0.9, 0.7), 2.6, Color(1, 0.97, 0.92)], [Vector3(0.8, 0.2, -0.6), 1.6, Color(0.7, 0.75, 1.0)]]:
		var l := DirectionalLight3D.new()
		l.light_energy = d[1]
		l.light_color = d[2]
		w.add_child(l)
		l.look_at_from_position(d[0], Vector3.ZERO)
	var cam := Camera3D.new()
	cam.fov = 30
	cam.near = 0.01
	w.add_child(cam)
	var mi := MeshInstance3D.new()
	w.add_child(mi)
	var mat := SwarmFx.material()
	mat.set_shader_parameter("still", 1.0)
	mi.material_override = mat
	await process_frame
	for a in args.slice(1):
		var q := a.split(":")
		if q[0] == "king":
			_king(w, M, mat, q[1])
			mi.mesh = null
		else:
			mi.mesh = M[q[0]][int(q[4]) if q.size() > 4 else 0]
		mat.set_shader_parameter("view_kind", float(q[1]))
		var az := deg_to_rad(float(q[2]))
		var el := deg_to_rad(float(q[3]))
		cam.position = Vector3(0, 0.08, 0) + Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * (float(q[5]) if q.size() > 5 else 2.35)
		cam.look_at(Vector3(0, 0.08, 0))
		for i in range(3):
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/bug_%s.png" % [out, a.replace(":", "_")])
	quit()

var kg: Node3D
func _king(w: Node3D, M: Dictionary, mat: ShaderMaterial, path: String) -> void:
	if kg != null:
		return
	kg = Node3D.new()
	w.add_child(kg)
	var g := GLTFDocument.new()
	var st := GLTFState.new()
	g.append_from_file(OS.get_environment("KING") if path == "x" else path, st)
	var n := g.generate_scene(st)
	kg.add_child(n)
	for m in n.find_children("*", "MeshInstance3D", true, false):
		for i in range(m.mesh.get_surface_count()):
			m.set_surface_override_material(i, SwarmFx.king_mat(m.mesh.surface_get_material(i).resource_name))
	mat = mat.duplicate()
	mat.set_shader_parameter("view_kind", 5.0)
	for r in SwarmFx.RIG:
		for sx in ([1, -1] if r[0].begins_with("king_man") else [1]):
			var i := MeshInstance3D.new()
			i.mesh = M[r[0]][0]
			i.material_override = mat
			i.position = r[1] * Vector3(sx, 1, 1)
			i.scale.x = sx
			kg.add_child(i)
