class_name EngineFx
extends Node3D
## 引擎光點與尾焰（Build 70）：每種艦兩個 MultiMesh，實例本身不帶資料，著色器用實例編號查艦艇姿態。CPU 每幀只更新一張小貼圖與實例數。
const ROWS := 1024
var img: Image
var tex: ImageTexture
var kinds := {}    # 名稱 → {mm: [glow, trail], mats, n}
var vg

func setup(vgeo) -> void:
	vg = vgeo
	img = Image.create(4, ROWS, false, Image.FORMAT_RGBAF)
	tex = ImageTexture.create_from_image(img)

func add_kind(kind: String, engines: Array, sc: float, length: float, col: Color, cap: int) -> void:
	var n := mini(engines.size(), 8)
	if n == 0:
		return
	var pts := PackedVector3Array()
	var mid := Vector3.ZERO
	for i in range(n):
		pts.append(engines[i])
		mid += (engines[i] as Vector3) / n
	pts.resize(8)
	var e := {"mm": [], "mats": [], "n": n, "cap": cap}
	for sh in ["engine_glow", "engine_trail"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % sh)
		m.set_shader_parameter("ships", tex)
		m.set_shader_parameter("engines", n)
		m.set_shader_parameter("eng", pts)
		m.set_shader_parameter("mid", mid)
		m.set_shader_parameter("len_m", length)
		m.set_shader_parameter("sc", sc)
		m.set_shader_parameter("color", Vector3(col.r, col.g, col.b))
		var q := QuadMesh.new()
		q.material = m
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = q
		mm.custom_aabb = AABB(Vector3.ONE * -60000.0, Vector3.ONE * 120000.0)
		mm.instance_count = cap * n
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.custom_aabb = mm.custom_aabb
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		e["mm"].append(mm)
		e["mats"].append(m)
	kinds[kind] = e

func update(gt: float, on: bool) -> void:
	if on:
		img.set_data(4, ROWS, false, Image.FORMAT_RGBAF, vg.data.slice(0, ROWS * 16).to_byte_array())
		tex.update(img)
	for k in kinds:
		var e: Dictionary = kinds[k]
		var c: int = mini(int(vg.kinds[k]["count"]), int(e["cap"])) if on else 0
		for i in range(2):
			(e["mm"][i] as MultiMesh).visible_instance_count = c * int(e["n"])
			if c > 0:
				(e["mats"][i] as ShaderMaterial).set_shader_parameter("first", vg.kinds[k]["first"])
				(e["mats"][i] as ShaderMaterial).set_shader_parameter("gt", gt)
