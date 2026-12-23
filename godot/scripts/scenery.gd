class_name Scenery
extends Node3D
## Build 37：會戰模式的場景（外圍小行星帶、星塵、星雲光團；帶環行星畫在天空著色器）。
## 只有會戰模式建立／顯示；劇情與無限模式維持原樣。全部放在作戰範圍之外，純裝飾、沒有碰撞。數值與網頁版 sw-scenery.js 一致。

var _rng := RandomNumberGenerator.new()

func build(center: Vector3) -> void:
	_rng.seed = 7
	_rocks(center)
	_dust_and_clouds(center)

func _rock_mesh(k: int) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 14
	sm.rings = 8
	var a := sm.surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)   # 稜角分明
	for i in idx:
		var v := vs[i]
		var n := 1.0 + 0.28 * sin(v.x * 3.1 + k * 2) * sin(v.y * 2.7 + k) + 0.18 * sin(v.z * 5.3 + v.x * 4.1 + k * 5) + 0.08 * sin((v.x + v.y - v.z) * 9.0)
		st.add_vertex(Vector3(v.x * n, v.y * n * 0.78, v.z * n))
	st.generate_normals()
	return st.commit()

func _rocks(c: Vector3) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.13, 0.115, 0.14)
	mat.roughness = 0.98
	for k in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var mesh := _rock_mesh(k)
		mesh.surface_set_material(0, mat)
		mm.mesh = mesh
		mm.instance_count = 170
		for i in 170:
			var p: Vector3
			if i < 135:
				var a := _rng.randf() * TAU
				var r := 15800.0 + pow(_rng.randf(), 1.6) * 8500.0
				p = c + Vector3(cos(a) * r, -2600.0 + sin(a * 2.0 + 1.0) * 1400.0 + _rng.randf_range(-700, 700) * _rng.randf() * 1.6, sin(a) * r)
			else:
				var a2 := _rng.randf() * TAU
				var u := _rng.randf_range(-0.6, 0.8)
				var r2 := _rng.randf_range(17000, 27000)
				var cc := sqrt(1.0 - u * u)
				p = c + Vector3(cos(a2) * cc * r2, u * r2, sin(a2) * cc * r2)
			var moon_at := c + Vector3(cos(0.08) * sin(-0.95), sin(0.08), cos(0.08) * cos(-0.95)) * 14000.0
			if p.distance_to(moon_at) < 5200.0:
				p.y -= 9000.0   # 不和螺絲星重疊
			var sz := 35.0 + pow(_rng.randf(), 5.0) * 520.0
			var b := Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)).scaled(Vector3.ONE * sz)
			mm.set_instance_transform(i, Transform3D(b, p))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.custom_aabb = AABB(Vector3(-60000, -60000, -60000), Vector3(120000, 120000, 120000))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

func _glow_mm(count: int, falloff: float) -> MultiMesh:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform float falloff = 2.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= length(MODEL_MATRIX[0].xyz);
}
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = COLOR.rgb * pow(max(1.0 - d, 0.0), falloff);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("falloff", falloff)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = q
	mm.instance_count = count
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-60000, -60000, -60000), Vector3(120000, 120000, 120000))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm

func _dust_and_clouds(c: Vector3) -> void:
	var tint := [Color(0.55, 0.5, 0.75), Color(0.8, 0.65, 0.5), Color(0.45, 0.65, 0.9)]
	var dust := _glow_mm(4000, 2.0)
	for i in 4000:
		var a := _rng.randf() * TAU
		var r := 15000.0 + pow(_rng.randf(), 1.3) * 10000.0
		var p := c + Vector3(cos(a) * r, -2600.0 + sin(a * 2.0 + 1.0) * 1400.0 + _rng.randf_range(-900, 900) * _rng.randf(), sin(a) * r)
		dust.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * _rng.randf_range(20, 80)), p))
		dust.set_instance_color(i, (tint[i % 3] as Color) * _rng.randf_range(0.2, 0.8))
	var cl := [Color(0.42, 0.17, 0.82), Color(0.12, 0.36, 0.78), Color(0.69, 0.14, 0.35), Color(0.16, 0.52, 0.66)]
	var clouds := _glow_mm(26, 1.6)
	for i in 26:
		var a2 := _rng.randf() * TAU
		var r2 := _rng.randf_range(19000, 27000)
		clouds.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * _rng.randf_range(5000, 11000)), c + Vector3(cos(a2) * r2, _rng.randf_range(-7000, 3000), sin(a2) * r2)))
		clouds.set_instance_color(i, (cl[i % 4] as Color) * _rng.randf_range(0.03, 0.07))
