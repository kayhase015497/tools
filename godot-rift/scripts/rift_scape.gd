class_name RiftScape
extends Node3D
## 戰場佈景（R57、R58）：彈坑、壕溝、墜毀的運輸艦、天邊的軌道艦隊、空氣中的火星／螢光
const SEED := 77
var g: RiftGame
var wreck: Array = []          # 冒煙的位置
var fleet: Array = []
var beam_t := 3.0
var smoke_t := 0.0

# ── 在高度圖上挖：要在地形、物理、擺放物件之前呼叫，畫面與物理才一致
static func carve(w: RiftWorld, mk: Image) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = SEED
	var C: Array = []
	for i in range(95):
		var x := r.randf_range(-300, 300)
		var z := r.randf_range(w.zlo + 15.0, 770)
		var rad := r.randf_range(3.0, 6.5) if r.randf() < .8 else r.randf_range(7.5, 11.0)
		if Vector2(x - w.start.x, z - w.start.z).length() < 12.0 or w.spots.any(func(s: Vector3) -> bool: return Vector2(s.x - x, s.z - z).length() < rad + 15.0):
			continue
		C.append([x, z, rad, rad * r.randf_range(.16, .22)])
	for c in C:
		_dig(w, mk, c[0], c[1], c[2], c[3])
	for q in [[-120.0, 40.0, 610.0], [20.0, 190.0, 490.0], [-210.0, -60.0, 420.0], [60.0, 230.0, 385.0]]:   # 壕溝：鋸齒形，前緣堆一道土
		var x: float = q[0]
		var z: float = q[2]
		var P: Array = [Vector2(x, z)]
		while x < float(q[1]):
			x += r.randf_range(9, 16)
			P.append(Vector2(x, z + r.randf_range(-7, 7)))
		_trench(w, mk, P)
static func _edit(w: RiftWorld, mk: Image, x: int, z: int, dh: float, burn: float, rub: float) -> void:
	var i := x - int(RiftWorld.X0)
	var j := z - int(RiftWorld.Z0)
	if i < 2 or j < 2 or i >= RiftWorld.W - 2 or j >= RiftWorld.L - 2:
		return
	w.hf[j * RiftWorld.W + i] += dh
	var c := mk.get_pixel(i, j)
	c.r = maxf(c.r, burn)
	c.a = maxf(c.a, rub)
	c.b *= 1.0 - clampf(-dh * .16, 0.0, .35)
	mk.set_pixel(i, j, c)
static func _dig(w: RiftWorld, mk: Image, cx: float, cz: float, rad: float, dep: float) -> void:
	var n := int(rad * 1.7) + 1
	for z in range(floori(cz) - n, floori(cz) + n + 1):
		for x in range(floori(cx) - n, floori(cx) + n + 1):
			var d := Vector2(x + .5 - cx, z + .5 - cz).length() / rad
			d *= 1.0 + .10 * sin(atan2(z - cz, x - cx) * 5.0 + cx)
			if d > 1.6:
				continue
			var k := maxf(0.0, 1.0 - d * d)
			_edit(w, mk, x, z, -dep * k * (2.0 - k) + dep * .42 * exp(-pow((d - 1.1) / .2, 2.0)), .9 * smoothstep(1.3, .2, d), .8 * exp(-pow((d - 1.0) / .3, 2.0)))
static func _trench(w: RiftWorld, mk: Image, P: Array) -> void:
	var done := {}
	for i in range(P.size() - 1):
		var a: Vector2 = P[i]
		var b: Vector2 = P[i + 1]
		for z in range(int(minf(a.y, b.y)) - 7, int(maxf(a.y, b.y)) + 8):
			for x in range(int(minf(a.x, b.x)) - 7, int(maxf(a.x, b.x)) + 8):
				var p := Vector2(x + .5, z + .5)
				var q := Geometry2D.get_closest_point_to_segment(p, a, b)
				var d := p.distance_to(q)
				var key := Vector2i(x, z)
				if d < 6.5 and (not done.has(key) or float(done[key][0]) > d):
					done[key] = [d, p.y < q.y]
	for k in done:
		var d: float = done[k][0]
		var dh := -1.15 * smoothstep(3.1, .7, d) + (.62 if done[k][1] else .25) * exp(-pow((d - 4.0) / 1.0, 2.0))
		_edit(w, mk, k.x, k.y, dh, .5 * smoothstep(3.0, 1.0, d), .7 * exp(-pow((d - 3.6) / 1.2, 2.0)))

static func blocks(w: RiftWorld) -> void:   # 殘骸的碰撞
	for q in _ships(w):
		var f := Vector2(sin(q[1]), cos(q[1]))
		for k in [-12.0, -8.0, -4.0, 0.0, 4.0, 8.0, 12.0]:
			w.block.append([q[0].x + f.x * k, q[0].z + f.y * k, 2.9])
static func _ships(w: RiftWorld) -> Array:
	if w.forest:
		return [[Vector3(w.start.x + 46.0, 0, w.start.z - 62.0), .8]]
	return [[Vector3(-128, 0, 470), -1.1]]

static func _mesh(nm: String) -> Mesh:
	var s: Node = (load("res://assets/models/%s.glb" % nm) as PackedScene).instantiate()
	var m: Mesh = (s.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	s.free()
	return m
func setup(game) -> void:
	g = game
	var w: RiftWorld = g.world
	var bm := w.prop_mat(0.0)   # 燒黑的艦體
	bm.set_shader_parameter("fixed_i", Vector4(.72, .3, 0, 0))
	for q in _ships(w):
		var s := Node3D.new()
		var k := wreck.size() % 2
		var hl := MeshInstance3D.new()
		hl.mesh = _mesh("wreck%d" % k)
		hl.material_override = bm
		hl.scale = Vector3.ONE * (3.4 if k == 0 else 3.8)
		s.add_child(hl)
		var li := OmniLight3D.new()
		li.light_color = Color(1, .38, .1)
		li.light_energy = 3.5
		li.omni_range = 16.0
		li.position = Vector3(0, 5.0, -3)
		s.add_child(li)
		add_child(s)
		var p: Vector3 = q[0]
		p.y = w.height(p.x, p.z) + 1.2
		s.transform = Transform3D(Basis.from_euler(Vector3(.16, q[1], .20 if wreck.size() % 2 else -.24)), p)
		wreck.append(p + Vector3(0, 3.6, 0))
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/mote.gdshader")
	m.render_priority = 2
	m.set_shader_parameter("kind", 1 if w.forest else 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var qm := QuadMesh.new()
	mm.mesh = qm
	mm.instance_count = [700, 420, 160][w.quality]
	for i in range(mm.instance_count):
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (1.0 + i * .01)), Vector3(randf() * 36.0, randf() * 12.0, randf() * 36.0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3.ONE * -3000.0, Vector3.ONE * 6000.0)
	mm.custom_aabb = mi.custom_aabb
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if not w.forest and w.quality < 2:
		_fleet()
func _fleet() -> void:   # 天邊的軌道艦隊：只看得到剪影與引擎光，隔幾秒往戰線另一頭開火
	var hull := StandardMaterial3D.new()
	hull.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED   # 平塗剪影：帶一點天色，邊緣乾淨
	hull.albedo_color = Color(.30, .165, .17)
	hull.disable_fog = true
	var eng := StandardMaterial3D.new()
	eng.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eng.albedo_color = Color(2.2, 1.3, .8)
	eng.disable_fog = true
	for q in [[-620, 400, -420, .5, 1.0], [-380, 470, -560, .35, .7], [520, 430, -500, -.5, 1.15], [760, 380, -140, -.9, .8], [-820, 350, 40, .9, .9], [300, 520, -700, -.2, .55]]:
		var n := Node3D.new()
		add_child(n)
		n.position = Vector3(q[0], q[1], q[2])
		n.rotation = Vector3(0, q[3] + PI * .5, 0)
		n.scale = Vector3.ONE * float(q[4])
		var mi := MeshInstance3D.new()
		mi.mesh = RiftScape.fleet_mesh(fleet.size() % 2)
		mi.material_override = hull
		mi.scale = Vector3.ONE * 21.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
		for sx in [-13.0, 0.0, 13.0]:
			var e := MeshInstance3D.new()
			var sp := BoxMesh.new()
			sp.size = Vector3(4, 4, 2)
			e.mesh = sp
			e.material_override = eng
			e.position = Vector3(sx * .7, 0, -122)
			e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(e)
		fleet.append(n)
static func fleet_mesh(i: int) -> Mesh:   # 乾淨輪廓的艦影（tools-src/rift/sculpt/land.py 的 fleet）
	var n := (load("res://assets/models/fleet%d.glb" % i) as PackedScene).instantiate()
	var m: Mesh = (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	n.free()
	return m
var dust_t := 0.0
func step(dt: float) -> void:
	dust_t -= dt
	if dust_t <= 0.0 and not g.world.forest:   # 貼地飄沙與遠處的塵捲：空曠處也有動靜
		dust_t = .16
		var a := randf() * TAU
		var q: Vector3 = g.pl.pos + Vector3(cos(a), 0, sin(a)) * randf_range(8, 46)
		q.y = g.core.ground(q.x, q.z) + .7
		g.fx.puff(q, Vector3(randf_range(5, 9), .15, randf_range(1.5, 3.5)), Color(.20, .125, .080), randf_range(1.2, 2.4), randf_range(1.2, 2.2), .1, 1.6, 3)
		for k in range(3):
			var c := Vector3(cos(g.rt * .05 + k * 2.1) * 130.0 + k * 40.0 - 40.0, 0, 430.0 + sin(g.rt * .04 + k * 2.6) * 150.0)
			var h := randf_range(0, 22)
			c.y = g.core.ground(c.x, c.z) + h
			var b := g.rt * 3.0 + h * .5
			g.fx.puff(c + Vector3(cos(b), 0, sin(b)) * (1.0 + h * .14), Vector3(-sin(b), .5, cos(b)) * 5.0, Color(.17, .105, .068), 2.0 + h * .12, 1.6, .4, 1.4, 0)
	for n in fleet:
		(n as Node3D).position += (n as Node3D).basis.z.normalized() * dt * 1.6
	smoke_t -= dt
	if smoke_t <= 0.0:
		smoke_t = .22
		for p in wreck:
			if g.pl.pos.distance_squared_to(p) < 40000.0:
				g.fx.puff(p + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)), Vector3(randf_range(.8, 2.0), randf_range(3.0, 5.0), randf_range(-.5, .5)), Color(.030, .026, .025), randf_range(1.2, 2.0), randf_range(4.0, 6.5), .18, 3.2)
				if randf() < .6:
					g.fx.emit(p, Vector3(randf_range(-.5, .8), randf_range(2, 4), randf_range(-.5, .5)), g.C_FLAME * 1.3, randf_range(.5, 1.1), randf_range(.4, .8), .6, 4)
				if randf() < .5:
					g.fx.emit(p, Vector3(randf_range(-1, 2), randf_range(3, 7), randf_range(-1, 1)), Color(3, 1.0, .2), .05, randf_range(1.5, 3.0), .5, 3)
	beam_t -= dt
	if beam_t <= 0.0 and not fleet.is_empty():
		beam_t = randf_range(2.2, 5.5)
		var n: Node3D = fleet[randi() % fleet.size()]
		var a := n.position + n.basis * Vector3(0, -30, 30)
		var b := Vector3(a.x * randf_range(.7, 1.0) + randf_range(-120, 120), 20, a.z + randf_range(-160, 160))
		for k in range(randi_range(1, 3)):
			g.fx.beam(a, b + Vector3(k * 26.0, 0, k * 14.0), Color(1.5, 2.0, 3.2), 2.6, .55, 0.0, k * .16)
			g.fx.boom(b + Vector3(k * 26.0, 8, k * 14.0), Vector3(0, 6, 0), randf_range(34, 52), 2.2, 0, .1 + k * .16, 1.5)
		g.sfx3("explosion_big", b, 2.0, .5, 160.0)
