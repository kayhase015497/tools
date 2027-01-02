class_name RiftLens
extends CanvasLayer
## 鏡頭衝擊（R59）：重擊的放射模糊、爆炸的衝擊波扭曲。選單可關（lens_fx）
var g: RiftGame
var r: ColorRect
var m: ShaderMaterial
var blur := 0.0
var chroma := 0.0
var focus := Vector3.ZERO
var has_focus := false
var waves: Array = []          # [世界位置, 時間, 半徑公尺, 強度]
func setup(game) -> void:
	g = game
	layer = 2
	r = ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m = ShaderMaterial.new()
	m.shader = load("res://shaders/fxpost.gdshader")
	r.material = m
	r.visible = false
	add_child(r)
# 背景褪色（T5）：大招命中後約九幀，再六幀恢復；至少隔六秒，不會一直閃
var dimq: MeshInstance3D
var dimm: ShaderMaterial
var dim_t := 9.0
var dim_gap := 0.0
var dim_len := .20
func dim(a: Vector3, b: Vector3, rad: float, hold := .20) -> void:
	if dim_gap > 0.0 or float(g.opt["lens_fx"]) < .05:
		return
	if dimq == null:
		dimq = MeshInstance3D.new()
		var q := QuadMesh.new()
		dimq.mesh = q
		dimq.extra_cull_margin = 16000.0
		dimq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dimm = ShaderMaterial.new()
		dimm.shader = load("res://shaders/dim.gdshader")
		dimm.render_priority = -120
		dimq.material_override = dimm
		g.add_child(dimq)
	dim_gap = 6.0
	dim_len = hold
	dim_t = 0.0
	dimm.set_shader_parameter("pa", a)
	dimm.set_shader_parameter("pb", b)
	dimm.set_shader_parameter("rad", rad)
	var c := (a + b) * .5
	dimm.set_shader_parameter("gp", Vector3(c.x, g.core.ground(c.x, c.z), c.z))
	dimm.set_shader_parameter("gn", g.core.normal(c.x, c.z))
func _dim(dt: float) -> void:
	dim_gap -= dt
	if dimq == null:
		return
	dim_t += dt
	var k := smoothstep(0.0, .03, dim_t) * (1.0 - smoothstep(dim_len, dim_len + .12, dim_t))
	dimq.visible = k > .003
	dimm.set_shader_parameter("k", k)
func hit(p: Vector3, k: float) -> void:   # 重擊：以命中點為中心往外模糊
	blur = maxf(blur, k)
	chroma = maxf(chroma, k * .10)
	focus = p
	has_focus = true
func rush(k: float) -> void:   # 高速衝刺：以畫面中央為準
	if k > blur:
		blur = k
		has_focus = false
func wave(p: Vector3, rad: float, k: float) -> void:
	if waves.size() < 2:
		waves.append([p, 0.0, rad, k])
func step(dt: float) -> void:
	_dim(dt)
	blur = move_toward(blur, 0.0, dt * (.35 + blur * 3.0))
	chroma = move_toward(chroma, 0.0, dt * .12)
	for i in range(waves.size() - 1, -1, -1):
		waves[i][1] = float(waves[i][1]) + dt
		if float(waves[i][1]) > .55:
			waves.remove_at(i)
	var on: bool = float(g.opt["lens_fx"]) > .05 and (blur > .004 or not waves.is_empty())
	r.visible = on
	if not on:
		return
	var k := float(g.opt["lens_fx"])
	var c := get_viewport().get_camera_3d()
	var vs := get_viewport().get_visible_rect().size
	m.set_shader_parameter("aspect", vs.x / maxf(vs.y, 1.0))
	m.set_shader_parameter("blur", blur * k)
	m.set_shader_parameter("chroma", chroma * k)
	m.set_shader_parameter("center", (c.unproject_position(focus) / vs).clamp(Vector2(.1, .1), Vector2(.9, .9)) if has_focus and not c.is_position_behind(focus) else Vector2(.5, .5))
	for i in range(2):
		var v := Vector4.ZERO
		if i < waves.size() and not c.is_position_behind(waves[i][0]):
			var q: Array = waves[i]
			var u := float(q[1]) / .55
			var s := c.unproject_position(q[0]) / vs
			var d := maxf(2.0, c.global_position.distance_to(q[0]))
			v = Vector4(s.x, s.y, float(q[2]) * sqrt(u) / d / (2.0 * tan(deg_to_rad(c.fov) * .5)), float(q[3]) * (1.0 - u) * (1.0 - u) * .03 * k)
		m.set_shader_parameter("w%d" % i, v)
