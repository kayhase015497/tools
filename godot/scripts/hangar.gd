class_name Hangar
extends Node3D
## 黑塔空間站的發射甲板與整備區（Build 53，移植自網頁 sw-hangar.js；放在 cabin 的近身場景裡）。
## 軌道座標（公尺）：原點＝艦首出口中心，+Z 朝艦外；軌道 z=-300→0，甲板 y=-4.5；整備區在下層（地板 -33.5），升降台把戰機送上軌道起點。

const LEN := 300.0
const Z0 := -318.0
const BAY_Y := -29.0
const FLOOR := -4.5
const BAY_FLOOR := -33.5
var cab: Cabin
var N := {}
var rail := Node3D.new()
var bay := Node3D.new()
var arms: Array = []
var carts: Array = []
var shafts: ShaderMaterial
var cones: Array = []
var spots: Array = []        # 整備區的探照燈（即時、有陰影）
var sweep: Array = []        # 軌道頂燈：兩盞循環，彈射時一明一暗掃過艙內
var door_x := 0.0
var t := 0.0
var parked := false
var _m := {}

func setup(c: Cabin) -> void:
	cab = c
	visible = false
	cab.vp.add_child(self)
	add_child(rail)
	add_child(bay)
	var src := cab.part("hangar", self, _mat)
	for n in ["Mod", "Mouth", "Start", "Door_L", "Door_R", "Carriage", "Bay", "Table", "Lift", "Arm0", "Arm1", "Arm2", "Arm3", "Cart"]:
		N[n] = src.find_child(n, true, false)
		(N[n] as Node).get_parent().remove_child(N[n])
	remove_child(src)
	src.queue_free()
	for i in range(14):
		var m := (N["Mod"] as Node3D).duplicate() as Node3D
		m.position = Vector3(0, 0, -280 + i * 20)
		rail.add_child(m)
	(N["Mod"] as Node).queue_free()
	for k in ["Mouth", "Start", "Door_L", "Door_R", "Carriage"]:
		rail.add_child(N[k])
	bay.add_child(N["Bay"])
	bay.add_child(N["Table"])
	add_child(N["Lift"])
	door_x = (N["Door_L"] as Node3D).position.x
	for q in [[-23.0, -325.0, 0.0], [23.0, -325.0, 2.1], [-12.5, -345.0, 4.0], [12.5, -345.0, 5.2]]:   # 吊在頂樑下的機械臂
		var a: Array = []
		for i in range(4):
			a.append((N["Arm%d" % i] as Node3D).duplicate())
		a[0].position = Vector3(q[0], -9.6, q[1])
		a[1].position = Vector3(0, -1.0, 0)
		a[2].position = Vector3(0, 0, 4.4)
		a[3].position = Vector3(0, 0, 3.5)
		a[0].add_child(a[1])
		a[1].add_child(a[2])
		a[2].add_child(a[3])
		bay.add_child(a[0])
		arms.append([a, q[2]])
	for i in range(3):
		var c_ := (N["Cart"] as Node3D).duplicate() as Node3D
		bay.add_child(c_)
		carts.append([c_, i / 3.0])
	for k in ["Arm0", "Arm1", "Arm2", "Arm3", "Cart"]:
		(N[k] as Node).queue_free()
	shafts = ShaderMaterial.new()
	shafts.shader = load("res://shaders/shaft.gdshader")
	shafts.set_shader_parameter("detail", cab.detail)
	for x in [-19.0, 19.0]:
		for z in [-350.0, -334.0, -318.0, -302.0]:
			_cone(bay, Vector3(x, -9.7, z), 1.2, 5.5, 22.0)
			spots.append(_spot(bay, Vector3(x, -9.9, z), 26.0, 3.2, 30.0, z in [-334.0, -318.0]))
	for z in [-332.0, -304.0]:
		_cone(rail, Vector3(0, 14.2, z), 3.4, 8.0, 18.0)
		spots.append(_spot(rail, Vector3(0, 14.0, z), 24.0, 3.0, 36.0, false))
	for i in range(2):
		sweep.append(_spot(self, Vector3.ZERO, 26.0, 0.0, 62.0, i == 0))

func _spot(par: Node, p: Vector3, r: float, e: float, ang: float, sh: bool) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.position = p
	l.rotation.x = -PI / 2
	l.spot_range = r
	l.spot_angle = ang
	l.spot_attenuation = 0.8
	l.spot_angle_attenuation = 0.7
	l.light_energy = e
	l.light_color = Color(1.0, 0.92, 0.80)
	l.light_volumetric_fog_energy = 14.0
	l.shadow_enabled = sh
	l.light_size = 0.12
	par.add_child(l)
	return l

func _cone(par: Node, p: Vector3, r0: float, r1: float, h: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(18):
		for q in [[i, 0], [i + 1, 0], [i, 1], [i + 1, 0], [i + 1, 1], [i, 1]]:
			var a: float = q[0] / 18.0 * TAU
			var r := r1 if q[1] == 1 else r0
			st.set_uv(Vector2(q[0] / 18.0, q[1]))
			st.set_normal(Vector3(cos(a), 0.2, sin(a)).normalized())
			st.add_vertex(Vector3(cos(a) * r, -h * q[1], sin(a) * r))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = shafts
	mi.position = p
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	par.add_child(mi)
	cones.append(mi)

func _mat(nm: String) -> Material:
	if _m.has(nm):
		return _m[nm]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/hangar.gdshader")
	m.set_shader_parameter("detail", cab.detail)
	var k := {"h_lamp": 1, "h_neon": 2, "h_red": 3, "h_decal": 4}
	m.set_shader_parameter("kind", int(k.get(nm, 0)))
	if nm == "h_decal":
		m.set_shader_parameter("decals", Cabin.mip("res://assets/tex/decals.png"))
	if Cabin.MAT.has(nm):
		var q: Array = Cabin.MAT[nm]
		m.set_shader_parameter("base", Vector3(q[0], q[1], q[2]))
		m.set_shader_parameter("rough0", q[3])
		m.set_shader_parameter("metal0", q[4])
		m.set_shader_parameter("wear_k", q[5])
		m.set_shader_parameter("scale", q[6])
		m.set_shader_parameter("finish", 1.0 if nm == "h_floor" else (2.0 if nm in ["h_metal", "h_gold"] else 0.0))
		m.set_shader_parameter("mirror", 1.0 if nm in ["h_floor", "h_metal", "h_gold"] else 0.0)
	_m[nm] = m
	return m

## 停放的友軍戰機（共用艦隊模型）
func park() -> void:
	if parked:
		return
	parked = true
	for q in [[-23.0, -338.0, "fgt"], [-23.0, -312.0, "ifgt"], [23.0, -338.0, "ifgt"], [23.0, -312.0, "fgt"]]:
		var s := cab.ship_node(q[2])
		s.position = Vector3(q[0], BAY_FLOOR + 4.35, q[1])
		bay.add_child(s)

func set_state(lit: float, wv: float, door: float, lift_y: float, start: float, bay_k: float, red: float, yaw: float) -> void:
	RenderingServer.global_shader_parameter_set("hg_a", Vector4(lit, wv, start, bay_k))
	RenderingServer.global_shader_parameter_set("hg_b", Vector4(red, cos(yaw), sin(yaw), 0))
	(N["Door_L"] as Node3D).position.x = door_x + door * 9.6
	(N["Door_R"] as Node3D).position.x = -door_x - door * 9.6
	(N["Lift"] as Node3D).position.y = BAY_FLOOR + (lift_y - BAY_Y)
	for i in range(spots.size()):
		(spots[i] as Light3D).light_energy = (3.2 * bay_k) if i < 8 else 3.0 * start

func animate(dt: float) -> void:
	t += dt
	for q in arms:
		var a: Array = q[0]
		var s: float = t * 0.32 + q[1]
		var k := func(n: float, f: float) -> float: return sin(s * f + n) + 0.35 * sin(s * f * 2.7 + n * 3.0)
		a[0].rotation.y = 0.9 * k.call(0.0, .7)
		a[1].rotation.x = 0.95 + 0.28 * k.call(1.0, 1.0)
		a[2].rotation.x = 0.55 + 0.42 * k.call(2.0, 1.13)
		a[3].rotation = Vector3(0.3 * k.call(3.0, 1.4), 0, 0.8 * k.call(4.0, .8))
	const P := [Vector2(-12.8, -357), Vector2(-12.8, -293), Vector2(12.8, -293), Vector2(12.8, -357)]
	for q in carts:
		var c: Node3D = q[0]
		var per: float = fposmod(t * 0.018 + q[1], 1.0) * 4.0
		var i := int(per)
		var f := smoothstep(0.0, 1.0, clampf((per - i) * 1.12, 0.0, 1.0))
		var a: Vector2 = P[i]
		var b: Vector2 = P[(i + 1) % 4]
		var p := a.lerp(b, f)
		c.position = Vector3(p.x, BAY_FLOOR, p.y)
		c.rotation.y = lerp_angle(c.rotation.y, atan2(b.x - a.x, b.y - a.y), minf(1.0, dt * 3.0))
