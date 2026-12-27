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
var vg: HangarVG   # 固定部分（發射道、起點艙、整備區）走虛擬幾何；沒有時用一般網格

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
	_vgeo()
	for i in range(14):
		if vg != null:
			break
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
	for x in [-23.0, 23.0]:   # 地板反光：照亮停放戰機的機腹
		var l := OmniLight3D.new()
		l.position = Vector3(x, BAY_FLOOR + 1.4, -325.0)
		l.omni_range = 30.0
		l.omni_attenuation = 0.7
		l.light_energy = 7.0
		l.light_cull_mask = 1 << 18   # 只照戰機（cabin.ship_node 會加上這一層），不影響已烘好光的艙壁
		l.light_specular = 0.4
		l.light_color = Color(0.72, 0.84, 1.0)
		l.light_volumetric_fog_energy = 0.0
		bay.add_child(l)
	for z in [-332.0, -304.0]:
		_cone(rail, Vector3(0, 14.2, z), 3.4, 8.0, 18.0)
		spots.append(_spot(rail, Vector3(0, 14.0, z), 24.0, 3.0, 36.0, false))
	for i in range(2):
		sweep.append(_spot(self, Vector3.ZERO, 26.0, 0.0, 62.0, i == 0))

func _vgeo() -> void:
	var cf := ConfigFile.new()
	cf.load("user://settings.cfg")
	if "--no-vg" in OS.get_cmdline_user_args() or cab.battle.vg == null or not cab.battle.vg.ok:
		return
	var q := HangarVG.new()
	cab.vp.add_child(q)
	if not q.load_data("res://data/vgeo/hangar.vg"):
		q.queue_free()
		return
	for k in ["Mod", "Mouth", "Start", "Bay", "Table"]:
		q.add_part(k, func(nm: String) -> ShaderMaterial: return _mat(nm, true), 14 if k == "Mod" else 1)
		(N[k] as Node3D).visible = false
	vg = q

## 每幀：由 launch.view 在鏡頭更新後呼叫
func draw(c: Camera3D, height: float) -> void:
	if vg == null:
		return
	vg.begin()
	if visible:
		var g := global_transform
		vg.start_kind("Mod")
		if rail.visible:
			for i in range(14):
				vg.push("Mod", g * Transform3D(Basis.IDENTITY, Vector3(0, 0, -280 + i * 20)), 1.0, 0.0, 0.0)
		for k in ["Mouth", "Start", "Bay", "Table"]:
			vg.start_kind(k)
			if (bay if k in ["Bay", "Table"] else rail).visible:
				vg.push(k, g, 1.0, 0.0, 0.0)
	vg.finish(c, height)

func _spot(par: Node, p: Vector3, r: float, e: float, ang: float, sh: bool) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.position = p
	l.rotation.x = -PI / 2
	l.spot_range = r
	l.spot_angle = ang
	l.spot_attenuation = 0.8
	l.spot_angle_attenuation = 0.7
	l.light_energy = e
	l.light_color = Color(0.94, 0.97, 1.0)
	l.light_volumetric_fog_energy = 5.0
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

const EM := {"h_neon": [2, .12, .72, 1.0], "h_blue": [2, .16, .42, 1.7], "h_amb": [2, 1.5, .86, .36], "h_purp": [2, .72, .26, 1.5], "h_line": [2, .06, .26, .34], "h_sign": [5, .22, 1.25, 1.05], "h_signo": [5, 1.7, .78, .18]}
const PAINT := {"h_decal": [.42, .42, .44], "h_paint": [.045, .17, .72], "h_paintw": [.55, .57, .60], "h_goldp": [.62, .42, .09]}
func _mat(nm: String, vgs := false) -> ShaderMaterial:
	var key := nm + ("#" if vgs else "")
	if _m.has(key):
		return _m[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/vg_hangar.gdshader" if vgs else "res://shaders/hangar.gdshader")
	m.set_shader_parameter("detail", cab.detail)
	var kind := int({"h_lamp": 1, "h_red": 3}.get(nm, 0))
	if EM.has(nm):
		var e: Array = EM[nm]
		kind = e[0]
		m.set_shader_parameter("ecol", Vector3(e[1], e[2], e[3]))
		m.set_shader_parameter("wave_k", 1.0 if nm == "h_neon" else (0.5 if nm == "h_blue" else 0.0))
	if PAINT.has(nm):
		kind = 4
		var c: Array = PAINT[nm]
		m.set_shader_parameter("base", Vector3(c[0], c[1], c[2]))
	if kind >= 4:
		if not _m.has("_d" + str(nm == "h_decal")):
			_m["_d" + str(nm == "h_decal")] = Cabin.mip("res://assets/tex/decals.png" if nm == "h_decal" else "res://assets/tex/signs.png")
		m.set_shader_parameter("decals", _m["_d" + str(nm == "h_decal")])
	m.set_shader_parameter("kind", kind)
	if Cabin.MAT.has(nm):
		var q: Array = Cabin.MAT[nm]
		m.set_shader_parameter("base", Vector3(q[0], q[1], q[2]))
		m.set_shader_parameter("rough0", q[3])
		m.set_shader_parameter("metal0", q[4])
		m.set_shader_parameter("wear_k", q[5])
		m.set_shader_parameter("scale", q[6])
		m.set_shader_parameter("finish", 1.0 if nm == "h_floor" else (2.0 if nm in ["h_metal", "h_gold"] else 0.0))
		m.set_shader_parameter("mirror", 1.0 if nm in ["h_floor", "h_metal", "h_gold", "h_wall2", "h_orange2"] else 0.0)
	_m[key] = m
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
