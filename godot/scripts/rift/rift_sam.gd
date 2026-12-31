class_name RiftSam
extends Node3D
## 薩姆裝甲（分關節）：姿勢用角度表擺，兩個姿勢之間補間。隊友、格鬥演出、結局都用同一具。原點＝腳底，前方 +Z
## 角度：x 負＝往前抬；手肘、膝蓋：手肘 x 負＝彎、膝 x 正＝彎。l_/r_ 開頭是左右（r＝角色右手＝−X 側）
const REST := {"hip": Vector3(0, 1.12, 0), "torso": Vector3(0, .08, 0), "head": Vector3(0, .43, .0), "wing": Vector3(.165, .37, -.02), "uarm": Vector3(.215, .32, 0), "farm": Vector3(0, -.30, 0), "thigh": Vector3(.12, -.03, 0), "shin": Vector3(0, -.40, 0)}
const POSE := {
	"idle": {"torso": Vector3(4, 0, 0), "l_uarm": Vector3(-6, 0, 12), "r_uarm": Vector3(-6, 0, -12), "l_farm": Vector3(-24, 0, 0), "r_farm": Vector3(-24, 0, 0), "l_thigh": Vector3(-6, 0, 5), "r_thigh": Vector3(8, 0, -5), "l_shin": Vector3(8, 0, 0), "r_shin": Vector3(8, 0, 0)},
	"guard": {"drop": Vector3(0, -.12, 0), "torso": Vector3(10, -22, 0), "head": Vector3(0, 18, 0), "l_uarm": Vector3(-62, 0, 16), "l_farm": Vector3(-88, 0, 0), "r_uarm": Vector3(-34, 0, -24), "r_farm": Vector3(-108, 0, 0), "l_thigh": Vector3(-38, 0, 8), "l_shin": Vector3(42, 0, 0), "r_thigh": Vector3(26, 0, -12), "r_shin": Vector3(34, 0, 0), "wing": Vector3(0, 0, 8)},
	"aim": {"torso": Vector3(4, 28, 0), "head": Vector3(0, -24, 0), "r_uarm": Vector3(-88, 0, -4), "r_farm": Vector3(-4, 0, 0), "l_uarm": Vector3(-20, 0, 24), "l_farm": Vector3(-40, 0, 0), "l_thigh": Vector3(-20, 0, 8), "l_shin": Vector3(22, 0, 0), "r_thigh": Vector3(18, 0, -8), "r_shin": Vector3(14, 0, 0), "drop": Vector3(0, -.05, 0)},
	"r_wind": {"drop": Vector3(0, -.2, -.1), "torso": Vector3(12, -58, 0), "head": Vector3(0, 48, 0), "r_uarm": Vector3(38, 0, -42), "r_farm": Vector3(-122, 0, 0), "l_uarm": Vector3(-78, 0, 10), "l_farm": Vector3(-50, 0, 0), "l_thigh": Vector3(-50, 0, 10), "l_shin": Vector3(58, 0, 0), "r_thigh": Vector3(30, 0, -14), "r_shin": Vector3(40, 0, 0), "wing": Vector3(0, 0, 14)},
	"r_punch": {"drop": Vector3(0, -.22, .55), "torso": Vector3(18, 52, -4), "head": Vector3(-6, -44, 0), "r_uarm": Vector3(-96, 0, 4), "r_farm": Vector3(-3, 0, 0), "l_uarm": Vector3(24, 0, 34), "l_farm": Vector3(-96, 0, 0), "l_thigh": Vector3(-64, 0, 8), "l_shin": Vector3(62, 0, 0), "r_thigh": Vector3(42, 0, -8), "r_shin": Vector3(16, 0, 0), "wing": Vector3(0, 0, -16)},
	"l_wind": {"drop": Vector3(0, -.2, -.05), "torso": Vector3(10, 56, 0), "head": Vector3(0, -46, 0), "l_uarm": Vector3(34, 0, 44), "l_farm": Vector3(-118, 0, 0), "r_uarm": Vector3(-74, 0, -12), "r_farm": Vector3(-70, 0, 0), "r_thigh": Vector3(-46, 0, -10), "r_shin": Vector3(56, 0, 0), "l_thigh": Vector3(28, 0, 12), "l_shin": Vector3(40, 0, 0)},
	"l_hook": {"drop": Vector3(0, -.2, .45), "torso": Vector3(8, -62, 8), "head": Vector3(0, 48, 0), "l_uarm": Vector3(-84, 0, 58), "l_farm": Vector3(-82, 0, 0), "r_uarm": Vector3(14, 0, -30), "r_farm": Vector3(-100, 0, 0), "r_thigh": Vector3(-52, 0, -8), "r_shin": Vector3(50, 0, 0), "l_thigh": Vector3(36, 0, 8), "l_shin": Vector3(20, 0, 0)},
	"elbow": {"drop": Vector3(0, -.24, .62), "torso": Vector3(20, 66, 0), "head": Vector3(-8, -52, 0), "r_uarm": Vector3(-88, 0, -34), "r_farm": Vector3(-146, 0, 0), "l_uarm": Vector3(10, 0, 30), "l_farm": Vector3(-80, 0, 0), "l_thigh": Vector3(-66, 0, 8), "l_shin": Vector3(66, 0, 0), "r_thigh": Vector3(44, 0, -6), "r_shin": Vector3(20, 0, 0)},
	"kick_wind": {"drop": Vector3(0, -.06, 0), "turn": Vector3(0, -70, 0), "torso": Vector3(14, -38, 10), "head": Vector3(0, 60, 0), "r_thigh": Vector3(-78, 0, -34), "r_shin": Vector3(112, 0, 0), "l_thigh": Vector3(-10, 0, 6), "l_shin": Vector3(24, 0, 0), "l_uarm": Vector3(-50, 0, 40), "l_farm": Vector3(-70, 0, 0), "r_uarm": Vector3(20, 0, -50), "r_farm": Vector3(-60, 0, 0)},
	"kick": {"drop": Vector3(0, .02, .30), "turn": Vector3(0, 64, 0), "torso": Vector3(-26, 20, -34), "head": Vector3(10, 10, 20), "r_thigh": Vector3(-14, 0, -98), "r_shin": Vector3(6, 0, 0), "l_thigh": Vector3(6, 0, 12), "l_shin": Vector3(10, 0, 0), "l_uarm": Vector3(-40, 0, 64), "l_farm": Vector3(-40, 0, 0), "r_uarm": Vector3(30, 0, -44), "r_farm": Vector3(-30, 0, 0), "wing": Vector3(0, 0, 18)},
	"duck": {"drop": Vector3(0, -.62, .1), "torso": Vector3(46, -24, 0), "head": Vector3(-34, 20, 0), "l_uarm": Vector3(-70, 0, 26), "l_farm": Vector3(-110, 0, 0), "r_uarm": Vector3(-20, 0, -30), "r_farm": Vector3(-120, 0, 0), "l_thigh": Vector3(-104, 0, 16), "l_shin": Vector3(118, 0, 0), "r_thigh": Vector3(-34, 0, -24), "r_shin": Vector3(112, 0, 0), "wing": Vector3(0, 0, -22)},
	"block": {"drop": Vector3(0, -.24, -.12), "torso": Vector3(14, 0, 0), "head": Vector3(12, 0, 0), "l_uarm": Vector3(-92, 0, -22), "l_farm": Vector3(-104, 0, 0), "r_uarm": Vector3(-92, 0, 22), "r_farm": Vector3(-104, 0, 0), "l_thigh": Vector3(-46, 0, 12), "l_shin": Vector3(60, 0, 0), "r_thigh": Vector3(26, 0, -12), "r_shin": Vector3(46, 0, 0), "wing": Vector3(0, 0, -26)},
	"upper": {"drop": Vector3(0, .34, .42), "torso": Vector3(-22, 34, 0), "head": Vector3(-20, -20, 0), "r_uarm": Vector3(-166, 0, 6), "r_farm": Vector3(-26, 0, 0), "l_uarm": Vector3(24, 0, 30), "l_farm": Vector3(-70, 0, 0), "l_thigh": Vector3(-70, 0, 6), "l_shin": Vector3(86, 0, 0), "r_thigh": Vector3(16, 0, -6), "r_shin": Vector3(24, 0, 0), "wing": Vector3(0, 0, 20)},
	"grab": {"drop": Vector3(0, -.12, .32), "torso": Vector3(14, 0, 0), "head": Vector3(-10, 0, 0), "l_uarm": Vector3(-104, 0, 14), "l_farm": Vector3(-26, 0, 0), "r_uarm": Vector3(-104, 0, -14), "r_farm": Vector3(-26, 0, 0), "l_thigh": Vector3(-50, 0, 8), "l_shin": Vector3(56, 0, 0), "r_thigh": Vector3(34, 0, -10), "r_shin": Vector3(26, 0, 0)},
	"slam_up": {"drop": Vector3(0, .9, .1), "torso": Vector3(-28, 0, 0), "head": Vector3(20, 0, 0), "l_uarm": Vector3(-172, 0, 10), "l_farm": Vector3(-50, 0, 0), "r_uarm": Vector3(-172, 0, -10), "r_farm": Vector3(-50, 0, 0), "l_thigh": Vector3(20, 0, 8), "l_shin": Vector3(80, 0, 0), "r_thigh": Vector3(10, 0, -8), "r_shin": Vector3(90, 0, 0), "wing": Vector3(0, 0, 26)},
	"slam": {"drop": Vector3(0, -.58, .5), "torso": Vector3(58, 0, 0), "head": Vector3(-40, 0, 0), "l_uarm": Vector3(-70, 0, 6), "l_farm": Vector3(-6, 0, 0), "r_uarm": Vector3(-70, 0, -6), "r_farm": Vector3(-6, 0, 0), "l_thigh": Vector3(-96, 0, 14), "l_shin": Vector3(112, 0, 0), "r_thigh": Vector3(-20, 0, -16), "r_shin": Vector3(104, 0, 0), "wing": Vector3(0, 0, -18)},
	"hurt": {"drop": Vector3(0, -.14, -.6), "torso": Vector3(-26, 26, 12), "head": Vector3(-24, 14, 0), "l_uarm": Vector3(-40, 0, 62), "l_farm": Vector3(-40, 0, 0), "r_uarm": Vector3(-20, 0, -70), "r_farm": Vector3(-30, 0, 0), "l_thigh": Vector3(-44, 0, 10), "l_shin": Vector3(30, 0, 0), "r_thigh": Vector3(14, 0, -14), "r_shin": Vector3(50, 0, 0)},
	"kneel": {"drop": Vector3(0, -.50, 0), "torso": Vector3(40, 0, 0), "head": Vector3(22, 0, 0), "l_uarm": Vector3(-30, 0, 16), "l_farm": Vector3(-20, 0, 0), "r_uarm": Vector3(-46, 0, -10), "r_farm": Vector3(-10, 0, 0), "l_thigh": Vector3(-88, 0, 8), "l_shin": Vector3(92, 0, 0), "r_thigh": Vector3(2, 0, -8), "r_shin": Vector3(96, 0, 0), "wing": Vector3(0, 0, -34)},
	"dead": {"drop": Vector3(0, -.86, 0), "lie": Vector3(-86, 0, 0), "torso": Vector3(-6, 18, 0), "head": Vector3(-20, 40, 0), "l_uarm": Vector3(-10, 0, 74), "l_farm": Vector3(-30, 0, 0), "r_uarm": Vector3(-20, 0, -48), "r_farm": Vector3(-50, 0, 0), "l_thigh": Vector3(-24, 0, 16), "l_shin": Vector3(40, 0, 0), "r_thigh": Vector3(4, 0, -20), "r_shin": Vector3(14, 0, 0), "wing": Vector3(0, 0, -20)},
	"fly": {"lie": Vector3(62, 0, 0), "torso": Vector3(-8, 0, 0), "head": Vector3(-52, 0, 0), "l_uarm": Vector3(22, 0, 26), "l_farm": Vector3(-16, 0, 0), "r_uarm": Vector3(22, 0, -26), "r_farm": Vector3(-16, 0, 0), "l_thigh": Vector3(8, 0, 6), "l_shin": Vector3(16, 0, 0), "r_thigh": Vector3(16, 0, -6), "r_shin": Vector3(10, 0, 0), "wing": Vector3(0, 0, 24)},
	"fly_punch": {"lie": Vector3(70, 0, 0), "torso": Vector3(-4, 34, 0), "head": Vector3(-56, -20, 0), "r_uarm": Vector3(-168, 0, 4), "r_farm": Vector3(-4, 0, 0), "l_uarm": Vector3(26, 0, 34), "l_farm": Vector3(-60, 0, 0), "l_thigh": Vector3(-20, 0, 6), "l_shin": Vector3(50, 0, 0), "r_thigh": Vector3(16, 0, -6), "r_shin": Vector3(10, 0, 0), "wing": Vector3(0, 0, 30)},
	"hover": {"torso": Vector3(-8, 0, 0), "head": Vector3(6, 0, 0), "l_uarm": Vector3(6, 0, 42), "l_farm": Vector3(-30, 0, 0), "r_uarm": Vector3(6, 0, -42), "r_farm": Vector3(-30, 0, 0), "l_thigh": Vector3(-14, 0, 6), "l_shin": Vector3(34, 0, 0), "r_thigh": Vector3(10, 0, -6), "r_shin": Vector3(26, 0, 0), "wing": Vector3(0, 0, 22)}}
var j := {}
var mats: Array = []
var _a := {}
var _b := {}
var _t := 1.0
var _d := .001
var phase := 0.0          # 走路相位
var walk := 0.0           # 0 站、1 跑
var hot := {}             # 著火的部位：關節 → 強度

static func make(w: RiftWorld, lod := 0) -> RiftSam:
	var s := RiftSam.new()
	s._build(w, lod)
	return s

func _build(w: RiftWorld, lod: int) -> void:
	var m := w.prop_mat(0.0)
	m.set_shader_parameter("fixed_i", Vector4(.05, randf(), 0, 0))
	mats = [m]
	var mk := func(nm: String, mesh: String, par: Node3D, at: Vector3, flip: bool) -> void:
		var n := Node3D.new()
		n.position = at
		par.add_child(n)
		var mi := MeshInstance3D.new()
		mi.mesh = w.models[mesh][mini(lod, w.models[mesh].size() - 1)]
		mi.material_override = m
		if flip:
			mi.scale.x = -1.0
		n.add_child(mi)
		j[nm] = n
	var pv := Node3D.new()
	add_child(pv)
	j["root"] = pv
	mk.call("hip", "s_hip", pv, REST["hip"], false)
	mk.call("torso", "s_torso", j["hip"], REST["torso"], false)
	mk.call("head", "s_head", j["torso"], REST["head"], false)
	for q in [["l_", 1.0], ["r_", -1.0]]:
		var sx := Vector3(q[1], 1, 1)
		mk.call(q[0] + "wing", "s_wing", j["torso"], REST["wing"] * sx, q[1] < 0)
		mk.call(q[0] + "uarm", "s_uarm", j["torso"], REST["uarm"] * sx, q[1] < 0)
		mk.call(q[0] + "farm", "s_farm", j[q[0] + "uarm"], REST["farm"], q[1] < 0)
		mk.call(q[0] + "thigh", "s_thigh", j["hip"], REST["thigh"] * sx, q[1] < 0)
		mk.call(q[0] + "shin", "s_shin", j[q[0] + "thigh"], REST["shin"], q[1] < 0)
	_a = POSE["idle"]
	_b = POSE["idle"]
	_apply(1.0)

func pose(p: String, dur := .18) -> void:   # 從目前姿勢補間過去
	_a = _now()
	_b = POSE[p]
	_t = 0.0
	_d = maxf(dur, .001)
	if dur <= .001:
		_t = 1.0
	_apply(_ease())

func _ease() -> float:
	var k := clampf(_t, 0.0, 1.0)
	return 1.0 - pow(1.0 - k, 3.0)

func _pv(d: Dictionary, k: String) -> Vector3:
	return d.get(k, Vector3.ZERO)

func _now() -> Dictionary:
	var o := {}
	var k := _ease()
	for n in ["hip", "torso", "head", "l_uarm", "r_uarm", "l_farm", "r_farm", "l_thigh", "r_thigh", "l_shin", "r_shin", "drop", "lie", "turn", "wing"]:
		o[n] = _pv(_a, n).lerp(_pv(_b, n), k)
	return o

func step(dt: float) -> void:
	_t = minf(1.0, _t + dt / _d)
	phase += dt * (3.0 + 8.5 * walk)
	_apply(_ease())

func _apply(k: float) -> void:
	for n in j:
		var e: Vector3
		if n == "root":
			continue
		if (n as String).ends_with("wing"):
			var w := _pv(_a, "wing").lerp(_pv(_b, "wing"), k)
			e = Vector3(w.x, 0, w.z if n == "l_wing" else -w.z)
		else:
			e = _pv(_a, n).lerp(_pv(_b, n), k)
		if walk > .01:
			var s := sin(phase + (PI if (n as String).begins_with("r_") else 0.0))
			if (n as String).ends_with("thigh"):
				e.x = lerpf(e.x, -s * 44.0 - 8.0, walk)
			elif (n as String).ends_with("shin"):
				e.x = lerpf(e.x, 34.0 + 34.0 * sin(phase + (PI if (n as String).begins_with("r_") else 0.0) + 1.9), walk)
			elif n == "torso":
				e.x += 9.0 * walk
		else:
			if n == "torso":
				e.x += sin(phase * .55) * 1.2
		(j[n] as Node3D).rotation_degrees = e
	var d := _pv(_a, "drop").lerp(_pv(_b, "drop"), k)
	var l := _pv(_a, "lie").lerp(_pv(_b, "lie"), k)
	var t := _pv(_a, "turn").lerp(_pv(_b, "turn"), k)
	(j["root"] as Node3D).position = d + Vector3(0, absf(sin(phase)) * .05 * walk, 0)
	(j["root"] as Node3D).rotation_degrees = Vector3(l.x, t.y, l.z)

func tip(n: String) -> Vector3:   # 拳頭／腳尖的世界座標
	var o := Vector3(0, -.34, .01) if n.ends_with("farm") else Vector3(0, -.64, .08) if n.ends_with("shin") else Vector3.ZERO
	return (j[n] as Node3D).global_transform * o

func set_power(over: float, glow := 0.0) -> void:
	for m in mats:
		m.set_shader_parameter("overdrive", over)
		m.set_shader_parameter("glow_k", 3.2 + glow)
func set_burnt(k: float) -> void:
	for m in mats:
		m.set_shader_parameter("fixed_i", Vector4(k, .4, 0, 0))

# ───────────── 最終形態：銀紫裝甲、金冠、火焰披風、雙手水晶劍 ─────────────
const FINAL_PAL := {0: Vector3(.36, .37, .47), 3: Vector3(.13, .135, .17), 5: Vector3(.24, .25, .32), 2: Vector3(.62, .38, .09)}
var capes: Array = []
var fin := false
func final_form(w: RiftWorld) -> void:
	if fin:
		return
	fin = true
	var m: ShaderMaterial = mats[0]
	var p: PackedVector3Array = m.get_shader_parameter("pal")
	for k in FINAL_PAL:
		p[k] = FINAL_PAL[k]
	m.set_shader_parameter("pal", p)
	var cm := ShaderMaterial.new()
	cm.shader = load("res://shaders/rift_cape.gdshader")
	capes.append(cm)
	for q in [["head", "s_crown", m, false], ["head", "tail", cm, false], ["l_wing", "cape", cm, false], ["r_wing", "cape", cm, true], ["l_farm", "blade_sword", m, false], ["r_farm", "blade_sword", m, true]]:
		var mi := MeshInstance3D.new()
		mi.mesh = w.models[q[1]][0]
		mi.material_override = q[2]
		if q[3]:
			mi.scale.x = -1
		if q[1] == "blade_sword":
			mi.scale = Vector3.ONE
			mi.position = Vector3(0, -.335, .01)
			mi.rotation_degrees = Vector3(12, 0, 0)
		if q[1] == "cape":
			mi.position = Vector3(0, .04, -.05)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(j[q[0]] as Node3D).add_child(mi)
func blow(v: Vector3) -> void:
	for c in capes:
		(c as ShaderMaterial).set_shader_parameter("wind", v)
