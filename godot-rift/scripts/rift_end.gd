class_name RiftEnd
extends Node3D
## 結局：從太空看格拉默裂開、碎散，周圍的蟲群一起燒成灰；最後只剩一粒餘燼
var g: RiftGame
var t := 0.0
var cam: Camera3D
var mat: ShaderMaterial
var core_mi: MeshInstance3D
var core_m: StandardMaterial3D
var bugs: MultiMeshInstance3D
var ember: OmniLight3D
var step_i := 0
const R := 60.0
const AT := Vector3(0, 6000, 0)

func setup(game) -> void:
	g = game
	position = AT
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/rift_planet.gdshader")
	var mi := MeshInstance3D.new()
	mi.mesh = _shell()
	mi.material_override = mat
	mi.extra_cull_margin = 4000
	add_child(mi)
	core_mi = MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = R * .86
	sp.height = R * 1.72
	core_mi.mesh = sp
	core_m = StandardMaterial3D.new()
	core_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_m.disable_fog = true
	core_m.albedo_color = Color(3.5, 1.0, .2)
	core_mi.material_override = core_m
	add_child(core_mi)
	var mm := MultiMesh.new()   # 環繞星球的蟲群
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = g.world.bugs["far"][0]
	mm.instance_count = 2600
	for i in range(2600):
		var d := FxCore.rdir()
		d.y *= .45
		var p := d.normalized() * R * randf_range(1.15, 2.6)
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, 0)).scaled(Vector3.ONE * randf_range(.5, 1.6)), p))
	bugs = MultiMeshInstance3D.new()
	bugs.multimesh = mm
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.disable_fog = true
	bm.albedo_color = Color(.02, .008, .012)
	bugs.material_override = bm
	add_child(bugs)
	cam = Camera3D.new()
	cam.fov = 42
	cam.far = 4000
	add_child(cam)
	cam.make_current()
	g.world.visible = false
	g.world.sky.set_shader_parameter("space", 1.0)
	g.world.env.volumetric_fog_enabled = false
	g.world.env.ambient_light_energy = 0.0
	g.world.env.fog_enabled = false
	for m in g.bmm:
		(m as MultiMesh).visible_instance_count = 0

func _shell() -> ArrayMesh:   # 細分二十面體 → 每個三角形是一塊有厚度的地殼（相鄰的隨機併成大塊）
	var p := (1.0 + sqrt(5.0)) / 2.0
	var v: Array = []
	for q in [[-1, p, 0], [1, p, 0], [-1, -p, 0], [1, -p, 0], [0, -1, p], [0, 1, p], [0, -1, -p], [0, 1, -p], [p, 0, -1], [p, 0, 1], [-p, 0, -1], [-p, 0, 1]]:
		v.append(Vector3(q[0], q[1], q[2]).normalized())
	var f := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	var tri: Array = []
	for q in f:
		tri.append([v[q[0]], v[q[1]], v[q[2]]])
	for k in range(4):
		var o: Array = []
		for q in tri:
			var a: Vector3 = (q[0] + q[1]).normalized()
			var b: Vector3 = (q[1] + q[2]).normalized()
			var c: Vector3 = (q[2] + q[0]).normalized()
			o.append_array([[q[0], a, c], [a, q[1], b], [c, b, q[2]], [a, b, c]])
		tri = o
	var seeds: Array = []
	for i in range(170):
		seeds.append([FxCore.rdir(), randf()])
	var P := PackedVector3Array()
	var C := PackedColorArray()
	var U := PackedFloat32Array()
	for q in tri:
		var m: Vector3 = (q[0] + q[1] + q[2]) / 3.0
		var bd := -2.0
		var s: Array = seeds[0]
		for w in seeds:
			var d := (w[0] as Vector3).dot(m)
			if d > bd:
				bd = d
				s = w
		var c: Vector3 = s[0] * R * .93
		var put := func(x: Vector3, r: float, inner: float) -> void:
			P.append(x * r)
			C.append(Color(inner, 0, 0))
			U.append_array([c.x, c.y, c.z, s[1]])
		for i in [0, 1, 2]:
			put.call(q[i], R, 0.0)
		for i in [2, 1, 0]:
			put.call(q[i], R * .86, 1.0)
		for i in range(3):
			var a: Vector3 = q[i]
			var b: Vector3 = q[(i + 1) % 3]
			for w in [[a, R], [b, R], [b, R * .86], [a, R], [b, R * .86], [a, R * .86]]:
				put.call(w[0], w[1], 1.0)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = P
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_CUSTOM0] = U
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return am

func step(dt: float) -> void:
	t += dt
	var crack := smoothstep(1.0, 8.0, t)
	var b := maxf(0.0, t - 8.6)
	mat.set_shader_parameter("crack", crack)
	mat.set_shader_parameter("burst", 1.9 * (1.0 - exp(-b * .30)) + b * .03)
	var k := 1.0 + .06 * sin(t * 9.0) * crack + minf(b * .8, .5)
	core_mi.scale = Vector3.ONE * k * (1.0 if b <= 0 else maxf(.02, 1.0 - b * .11))
	core_m.albedo_color = Color(3.5, 1.0, .2) * (1.0 + minf(b * 3.0, 4.0)) * exp(-b * .16)
	cam.position = Vector3(sin(t * .02 - .3) * 215, 34 + t * .6, cos(t * .02 - .3) * 215)
	cam.look_at(global_position + Vector3(0, -4, 0))
	var F: FxCore = g.fx
	if step_i == 0 and b > 0:
		step_i = 1
		g.sfx("explosion_big", 6.0, .6)
		g.sfx("rift_slam", 4.0, .5)
		g.hud.white = .9
		for i in range(3):
			F.emit(global_position, Vector3.ZERO, Color(2.2, .8, .3), 6.0, 5.0 + i, 0.0, 2, 46.0 + i * 26.0)
		for i in range(900):
			var d := FxCore.rdir()
			F.emit(global_position + d * R * .8, d * randf_range(8, 60), Color(2.4, .6, .1) * randf_range(.6, 1.6), randf_range(.3, 1.4), randf_range(3, 9), .25, 3 if i % 3 else 0)
		for i in range(60):
			F.boom(global_position + FxCore.rdir() * R * randf_range(.5, 1.1), FxCore.rdir() * 6.0, randf_range(8, 26), randf_range(1.6, 3.4), 0, randf() * 2.0, 1.2)
	if b > 0.6 and bugs.visible:   # 震波掃過，蟲群逐層起火
		var r := (b - .6) * 46.0 + R
		for i in range(40):
			var x := bugs.multimesh.get_instance_transform(randi() % 2600)
			if x.origin.length() < r and x.origin.length() > r - 40:
				F.emit(global_position + x.origin, x.origin.normalized() * 6.0, Color(2.6, .8, .18), randf_range(.6, 1.8), randf_range(.5, 1.2), .5)
		bugs.scale = Vector3.ONE * (1.0 + b * .05)
		if r > R * 2.8:
			bugs.visible = false
