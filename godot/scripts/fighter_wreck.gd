class_name FighterWreck
extends Node3D
@warning_ignore_start("shadowed_variable_base_class")   # 刻意的寫法，不必提醒（真正的錯誤才看得到）
## 玩家戰機散架（build 88，與網頁 v3/legacy/sw-wreck.js 同方案，要一起改）。零件由 tools-src/blender/space-war/build_fighter_wreck.py 切出。
## 一開始所有零件是同一個剛體；依時間把零件一組一組拆下來，沿用原本的速度與轉動，再加爆炸的推力。

## [時間, 拆下的零件（"*"＝全部散開；X＝被打中的那側、Y＝另一側）, 推力, 爆炸大小]
const PLANS := {
	"waist": {"fgt": [[0.0, ["bow", "canF"], 3.4, 5.0], [.85, ["tail"], 3.0, 3.0], [1.35, ["canR"], 4.0, 4.0], [2.0, "*", 6.0, 8.0]], "ifgt": [[0.0, ["tip", "neck"], 3.4, 5.0], [.8, ["wX", "wXt"], 4.0, 4.0], [1.45, ["wYt"], 3.0, 2.5], [2.0, "*", 6.0, 8.0]]},
	"wing": {"fgt": [[.10, ["hullX"], 4.2, 5.0], [.95, ["canF"], 3.0, 3.0], [1.5, ["bow"], 3.0, 3.0], [2.0, "*", 6.0, 8.0]], "ifgt": [[.10, ["wX", "wXt"], 4.6, 5.0], [.9, ["wYt"], 3.0, 2.5], [1.45, ["tip"], 3.0, 3.0], [2.0, "*", 6.0, 8.0]]},
	"peel": {"fgt": [[.05, ["canF"], 3.6, 3.0], [.4, ["canR"], 4.0, 4.0], [1.0, ["tail"], 3.0, 3.0], [1.4, ["hullX"], 3.6, 4.0], [2.0, "*", 6.0, 8.0]], "ifgt": [[.05, ["wXt"], 3.4, 2.5], [.35, ["wYt"], 3.4, 2.5], [.8, ["wX"], 4.0, 4.0], [1.15, ["wY"], 4.0, 4.0], [1.6, ["tip"], 3.0, 3.0], [2.05, "*", 6.0, 8.0]]},
	"burst": {"fgt": [[.12, "*", 6.5, 9.0]], "ifgt": [[.12, "*", 6.5, 9.0]]},
	"drift": {"fgt": [[1.0, ["tail"], 2.6, 3.0], [2.1, ["hullX"], 3.2, 4.0], [3.5, "*", 7.0, 10.0]], "ifgt": [[1.0, ["wXt"], 2.6, 2.5], [2.1, ["wY", "wYt"], 3.4, 4.0], [3.5, "*", 7.0, 10.0]]},
}
static var last := ""

class Body:
	var g: Node3D
	var list: Array = []
	var com := Vector3.ZERO
	var pos := Vector3.ZERO
	var q := Quaternion.IDENTITY
	var v := Vector3.ZERO
	var w := Vector3.ZERO
	var m := 0.0
	var acc := [0.0, 0.0, 0.0]
	var tr := 1.0
	var follow := Callable()

var b                          # battle
var t := 0.0
var ev: Array = []
var held: Array = []
var bodies: Array = []
var src := {}                  # 名稱 → {n 節點, c 中心, r 半徑, hot 斷口熱點}
var ctr := Vector3.ZERO
var heat: ShaderMaterial
var glow: OmniLight3D
var on_boom := Callable()
var eye := Vector3.INF         # 駕駛的位置：火光打在朝向他的那一面

static func spawn(battle, ship, vel: Vector3, w: Vector3, plan := "", side := 1.0) -> FighterWreck:
	var f := FighterWreck.new()
	f.b = battle
	battle.add_child(f)
	if plan == "":
		var L := ["waist", "wing", "peel", "burst"].filter(func(n): return n != last)
		plan = L[randi() % L.size()]
	last = plan
	f._setup(ship, vel, w, plan, side)
	return f

func _setup(ship, vel: Vector3, w: Vector3, plan: String, side: float) -> void:
	var kind: String = ship.kind
	heat = ShaderMaterial.new()
	heat.shader = load("res://shaders/torn.gdshader")
	heat.set_shader_parameter("detail", b.cabin.detail if b.cabin != null else null)
	var skin: Material = null
	var full := (load("res://assets/models/%s.glb" % {"fgt": "fighter", "ifgt": "ipc_fighter"}[kind]) as PackedScene).instantiate()
	for m in full.find_children("*", "MeshInstance3D", true, false):
		skin = (m as MeshInstance3D).get_active_material(0)
	full.free()
	var sc := (load("res://assets/models/%s_wreck.glb" % kind) as PackedScene).instantiate() as Node3D
	var names := ["bow", "canF", "canR", "hullL", "hullR", "tail"] if kind == "fgt" else ["tip", "neck", "core", "wL", "wR", "wLt", "wRt"]
	for nm: String in names:
		var n := sc.find_child(nm, true, false) as Node3D
		var c := n.position
		n.get_parent().remove_child(n)
		n.owner = null
		var hot := PackedVector3Array()
		var r := 1.0
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			for i in range(mi.mesh.get_surface_count()):
				var mm := mi.mesh.surface_get_material(i)
				if mm != null and mm.resource_name == "inner":
					mi.set_surface_override_material(i, heat)
					var ar := mi.mesh.surface_get_arrays(i)
					var P: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
					var C: PackedColorArray = ar[Mesh.ARRAY_COLOR]
					for k in range(0, P.size(), 7):
						if C.size() > k and C[k].r > .7:
							hot.append(P[k])
				else:
					mi.set_surface_override_material(i, skin)
					r = mi.mesh.get_aabb().size.length() * .5
		src[nm] = {"n": n, "c": c, "r": r, "hot": hot}
	sc.free()
	var X := "L" if side > 0.0 else "R"
	var Y := "R" if side > 0.0 else "L"
	for e in PLANS[plan][kind]:
		ev.append([e[0], e[1] if e[1] is String else (e[1] as Array).map(func(n): return (n as String).replace("X", X).replace("Y", Y)), e[2], e[3]])
	glow = OmniLight3D.new()
	glow.light_color = Color(1, .80, .62)
	glow.omni_range = 60.0
	glow.light_energy = 0.0
	add_child(glow)
	ctr = ship.pos
	_body(names, ship.pos, ship.q, vel, Basis(ship.q) * w)

func _body(list: Array, org: Vector3, q: Quaternion, v: Vector3, w: Vector3) -> Body:
	var o := Body.new()
	for n in list:
		var k: float = src[n]["r"] * src[n]["r"]
		o.com += (src[n]["c"] as Vector3) * k
		o.m += k
	o.com /= o.m
	o.g = Node3D.new()
	add_child(o.g)
	for n in list:
		var nd: Node3D = src[n]["n"]
		if nd.get_parent() != null:
			nd.get_parent().remove_child(nd)
		o.g.add_child(nd)
		nd.position = (src[n]["c"] as Vector3) - o.com
	o.list = list.duplicate()
	o.q = q
	o.pos = org + q * o.com
	o.v = v
	o.w = w
	o.tr = randf_range(.6, 1.3)
	o.g.global_transform = Transform3D(Basis(q), o.pos)
	bodies.append(o)
	return o

func _split(o: Body, sets: Array, force: float, boom: float) -> void:   # 沒列到的留在原剛體
	var org := o.pos - o.q * o.com
	bodies.erase(o)
	var rest := o.list.filter(func(n): return not sets.any(func(s): return s.has(n)))
	if not rest.is_empty():
		sets = sets + [rest]
	var out: Array = []
	for s in sets:
		var n := _body(s, org, o.q, o.v, o.w)
		var r := n.pos - o.pos
		n.v += o.w.cross(r)
		r += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * .35
		r = r.normalized() if r.length() > .01 else Vector3.UP
		var k := force * minf(1.5, sqrt(9.0 / (n.m + 2.0))) * randf_range(.75, 1.2)
		n.v += r * k
		n.w += FxCore.rdir() * minf(2.6, k * .42)
		out.append(n)
	o.g.queue_free()
	if boom > .1:
		_boom((out[0].pos as Vector3).lerp(out[-1].pos, .5), o.v, boom)

func _boom(p: Vector3, v: Vector3, s: float) -> void:
	var F: FxCore = b.fxc
	F.boom(p, v, s * 1.15, 1.0 + s * .05, 0)
	F.boom(p + FxCore.rdir() * s * .4, v + FxCore.rdir() * 3.0, s * .7, .9, 0, .08)
	F.emit(p, v, Color(1, .85, .6), s * 2.4, .14, 0.0, 0, 1.0)
	for i in range(int(16 + s * 4)):
		F.emit(p, v + FxCore.rdir() * randf_range(4, 16 + s * 1.4), Color(1, randf_range(.4, .8), randf_range(.1, .3)) * 2.0, randf_range(.08, .22), randf_range(.5, 1.8), .5)
	if on_boom.is_valid():
		on_boom.call(s)

func step(dt: float) -> void:
	if dt <= 0.0:
		return
	t += dt
	heat.set_shader_parameter("heat", .45 + .55 * exp(-t * .22))
	while not ev.is_empty() and t >= float(ev[0][0]):
		var e: Array = ev.pop_front()
		if e[1] is String:
			var big: Body = bodies[0]
			for o in bodies:
				if o.m > big.m:
					big = o
			for o: Body in bodies.duplicate():
				if o.list.size() > 1:
					_split(o, o.list.map(func(n): return [n]), e[2], e[3] if o == big else e[3] * .35)
				else:
					o.v += (o.pos - ctr).normalized() * float(e[2]) * .4
		else:
			for o: Body in bodies.duplicate():
				var s := (e[1] as Array).filter(func(n): return o.list.has(n))
				if not s.is_empty() and s.size() < o.list.size():
					_split(o, [s], e[2], e[3])
					break
	var F: FxCore = b.fxc
	var c := Vector3.ZERO
	var m := 0.0
	for o: Body in bodies:
		if o.follow.is_valid():
			o.follow.call(o)
		else:
			o.pos += o.v * dt
			var w := o.w.length()
			if w > 1e-4:
				o.q = (Quaternion(o.w / w, w * dt) * o.q).normalized()
		o.g.global_transform = Transform3D(Basis(o.q), o.pos)
		c += o.pos * o.m
		m += o.m
		if not o.g.visible:
			continue
		var hot := o.list.filter(func(n): return not (src[n]["hot"] as PackedVector3Array).is_empty())
		if hot.is_empty():
			continue
		var burn := exp(-t * .28) * o.tr
		var open := 1.0 if o.list.size() < src.size() else .35
		for i in range(3):   # 火苗、煙、火星
			o.acc[i] += dt * open * [70.0 * burn, 5.0 * burn, 22.0 * burn][i]
			while o.acc[i] > 1.0:
				o.acc[i] -= 1.0
				var n: String = hot[randi() % hot.size()]
				var h: PackedVector3Array = src[n]["hot"]
				var p := o.pos + o.q * (h[randi() % h.size()] + (src[n]["c"] as Vector3) - o.com)
				if i == 0:
					F.emit(p, o.v * .94 + FxCore.rdir() * 1.2, Color(1.7, randf_range(.45, .75), .10), randf_range(.16, .38), randf_range(.12, .32), .8, 0, 1.6)
				elif i == 1:
					F.boom(p, o.v * .9, randf_range(.35, .75), randf_range(.45, .9), 0, 0.0, .8)
				else:
					F.emit(p, o.v + FxCore.rdir() * 4.0, Color(1, randf_range(.45, .8), .2) * 2.0, randf_range(.05, .13), randf_range(.4, 1.3), .4)
	if m > 0.0:
		ctr = c / m
	glow.light_energy = 0.0 if eye == Vector3.INF else randf_range(1.6, 2.6)
	if eye != Vector3.INF:
		glow.global_position = eye.lerp(ctr, .45) + Vector3(0, 5, 0)
