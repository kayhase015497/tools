class_name RiftDebris
extends Node3D
## 碎塊、地面印記、可打垮的工事（R20、R21）。工事平時是批次繪製的靜態模型；被重擊時換成一組 Jolt 剛體，底部的支撐件打掉，上面就垮下來
const GIB := 150
const BODY := 110
var g: RiftGame
var gib: Array = []            # 每種兩批：[MultiMesh, 下一格]
var st: Array = []             # 碎塊狀態 [位置, 速度, 轉軸, 角速, 尺寸, 基底, 時間, 批, 格, 品種]
var dec: Array = []
var di := 0
var tex_burn: ImageTexture
var tex_blood: ImageTexture
var bodies: Array = []         # [RigidBody3D, 剩餘秒數]
var hm: StaticBody3D
var hm_at := Vector2(1e9, 0)
var shape: HeightMapShape3D
var broken := {}

func setup(game) -> void:
	g = game
	for nm in ["king_man0", "king_man1"]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = g.world.bugs[nm][0]
		mm.instance_count = GIB
		mm.visible_instance_count = 0
		mm.custom_aabb = AABB(Vector3(-500, -100, -800), Vector3(1000, 900, 1800))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = g.world.bug_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		gib.append([mm, 0])
	tex_burn = _splat(1, true)
	tex_blood = _splat(2, false)
	for i in range([64, 44, 18][g.world.quality]):
		var d := Decal.new()
		d.visible = false
		d.distance_fade_enabled = true
		d.distance_fade_begin = 55.0
		d.distance_fade_length = 15.0
		d.upper_fade = .3
		d.lower_fade = .3
		add_child(d)
		dec.append(d)
	shape = HeightMapShape3D.new()
	shape.map_width = 65
	shape.map_depth = 65
	hm = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	hm.add_child(cs)
	add_child(hm)

static func _splat(sd: int, burn: bool) -> ImageTexture:   # 程序生成焦痕／血跡
	var n := FastNoiseLite.new()
	n.seed = sd
	n.frequency = .035 if burn else .06
	n.fractal_octaves = 4
	var im := Image.create(128, 128, true, Image.FORMAT_RGBA8)
	for y in range(128):
		for x in range(128):
			var p := Vector2(x - 63.5, y - 63.5) / 63.5
			var r := p.length()
			var a := p.angle()
			var v := n.get_noise_2d(x, y) * .5 + .5
			var e := (.62 if burn else .40) + .34 * (n.get_noise_2d(cos(a) * 40.0 + 300.0, sin(a) * 40.0) if burn else absf(n.get_noise_2d(cos(a) * 90.0 + 300.0, sin(a) * 90.0)) * 2.2)
			var k := clampf((e - r) * (2.2 if burn else 7.0) + (v - .5) * .5, 0, 1)
			im.set_pixel(x, y, Color(.012, .010, .009, k * (.55 + .5 * v)) if burn else Color(.10 + .05 * v, .008, .012, k))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func mark(p: Vector3, r: float, blood: bool) -> void:   # 在地上留下印記
	if dec.is_empty() or p.distance_squared_to(g.pl.pos) > 3000.0:
		return
	var y: float = g.core.ground(p.x, p.z)
	if p.y - y > r * 1.5 + 1.0 or (g.world.forest and y < .0):
		return
	var d: Decal = dec[di]
	di = (di + 1) % dec.size()
	d.texture_albedo = tex_blood if blood else tex_burn
	d.size = Vector3(r * 2.0, maxf(1.5, r), r * 2.0)
	var n: Vector3 = g.core.normal(p.x, p.z)
	var x := n.cross(Vector3(sin(p.x * 7.0), .01, cos(p.z * 5.0))).normalized()
	d.transform = Transform3D(Basis(x, n, x.cross(n)), Vector3(p.x, y, p.z))
	d.visible = true

func gibs(p: Vector3, v: Vector3, kind: int, n: int, s: float) -> void:
	for i in range(n):
		var q: int = randi() % 2
		var e: Array = gib[q]
		var k: int = e[1]
		e[1] = (k + 1) % GIB
		(e[0] as MultiMesh).visible_instance_count = maxi((e[0] as MultiMesh).visible_instance_count, k + 1)
		for j in range(st.size() - 1, -1, -1):
			if st[j][7] == q and st[j][8] == k:
				st.remove_at(j)
		st.append([p + FxCore.rdir() * s * .4, v * randf_range(.3, .8) + FxCore.half(Vector3.UP) * randf_range(3, 10), FxCore.rdir(), randf_range(4, 16), s * randf_range(.7, 1.5), Basis.from_euler(FxCore.rdir() * 3.0), 0.0, q, k, kind])

func step(dt: float) -> void:
	var i := 0
	while i < st.size():
		var s: Array = st[i]
		s[6] = float(s[6]) + dt
		var mm: MultiMesh = gib[s[7]][0]
		if float(s[6]) > 9.0:
			mm.set_instance_transform(s[8], Transform3D(Basis.from_scale(Vector3.ONE * .0001), Vector3(0, -900, 0)))
			st.remove_at(i)
			continue
		i += 1
		if float(s[3]) == 0.0 and float(s[6]) < 8.0:
			continue
		var v: Vector3 = s[1]
		v.y -= 20.0 * dt
		var p: Vector3 = (s[0] as Vector3) + v * dt
		var gy: float = g.core.ground(p.x, p.z) + float(s[4]) * .12
		if p.y < gy:
			p.y = gy
			if v.y < -4.0:
				v = Vector3(v.x * .5, -v.y * .28, v.z * .5)
				g.fx.puff(p, Vector3(0, 1, 0), Color(.16, .008, .012), .10, .4, 1.0, 0.0, 1)
			else:
				v = v * exp(-dt * 9.0)
				v.y = 0.0
				s[3] = 0.0 if v.length() < .4 else float(s[3]) * .9
		s[1] = v
		s[0] = p
		s[5] = (Basis(s[2], float(s[3]) * dt) * (s[5] as Basis)).orthonormalized()
		var sink := maxf(0.0, float(s[6]) - 8.0) * .5
		mm.set_instance_transform(s[8], Transform3D((s[5] as Basis).scaled(Vector3.ONE * float(s[4])), p - Vector3(0, sink, 0)))
		mm.set_instance_custom_data(s[8], Color(3.0 + s[8], float(s[9]), 0, 9.0))
	for b in range(bodies.size() - 1, -1, -1):
		var e: Array = bodies[b]
		e[1] = float(e[1]) - dt
		if float(e[1]) < 0.0:
			(e[0] as Node).queue_free()
			bodies.remove_at(b)

# ───────────── 工事破壞 ─────────────
const PART := {   # 零件：[尺寸, 位置]；由下往上疊，下面的先被打飛，上面的自然垮
	"wall": [[Vector3(1, 1.1, .55), Vector3(-2.5, .55, 0)], [Vector3(1, 1.1, .55), Vector3(-1.5, .55, 0)], [Vector3(1, 1.5, .55), Vector3(-.5, .75, 0)], [Vector3(1, .9, .55), Vector3(.5, .45, 0)], [Vector3(1, 1.5, .55), Vector3(1.5, .75, 0)], [Vector3(1, 1.1, .55), Vector3(2.5, .55, 0)], [Vector3(1, 1.1, .5), Vector3(-2.5, 1.7, 0)], [Vector3(1, 1.1, .5), Vector3(-1.5, 1.7, 0)], [Vector3(1, 1.0, .5), Vector3(2.5, 1.65, 0)]],
	"barrier": [[Vector3(.24, 1.25, .3), Vector3(-1, .6, 0)], [Vector3(.24, 1.25, .3), Vector3(1, .6, 0)], [Vector3(2.7, .2, .2), Vector3(0, 1.0, 0)], [Vector3(2.5, .5, .1), Vector3(0, .5, .35)]],
	"pylon": [[Vector3(.35, 3.3, .35), Vector3(-1.2, 1.65, -1.2)], [Vector3(.35, 3.3, .35), Vector3(1.2, 1.65, -1.2)], [Vector3(.35, 3.3, .35), Vector3(-1.2, 1.65, 1.2)], [Vector3(.35, 3.3, .35), Vector3(1.2, 1.65, 1.2)], [Vector3(2.6, .2, 2.6), Vector3(0, 3.4, 0)], [Vector3(.3, 3.0, .3), Vector3(-.9, 5.0, -.9)], [Vector3(.3, 3.0, .3), Vector3(.9, 5.0, -.9)], [Vector3(.3, 3.0, .3), Vector3(-.9, 5.0, .9)], [Vector3(.3, 3.0, .3), Vector3(.9, 5.0, .9)], [Vector3(2.2, .25, 2.2), Vector3(0, 6.6, 0)], [Vector3(1.0, 1.5, 1.1), Vector3(.5, 7.5, .3)]],
	"ruin": [[Vector3(2.0, .9, .45), Vector3(0, .45, 0)], [Vector3(1.0, .6, .5), Vector3(1.2, .3, .5)], [Vector3(.7, .8, .36), Vector3(-.8, 1.3, .1)]],
	"girder": [[Vector3(.4, .6, 2.6), Vector3(0, .3, -1.3)], [Vector3(.4, .6, 2.6), Vector3(0, .3, 1.3)]],
}
func blast(p: Vector3, r: float) -> void:
	var n := 0
	for q in g.world.breaks:   # [種類, 位置, 變換, MultiMesh, 格, 障礙物編號…]
		if broken.has(q[4]) or (q[1] as Vector3).distance_squared_to(p) > pow(r + 2.2, 2):
			continue
		broken[q[4]] = true
		n += 1
		_shatter(q, p, r)
		if n >= 3:
			return

func _shatter(q: Array, p: Vector3, r: float) -> void:
	(q[2] as MultiMesh).set_instance_transform(q[3], Transform3D(Basis.from_scale(Vector3.ONE * .0001), Vector3(0, -900, 0)))
	g.core.unblock((q[1] as Vector3).x, (q[1] as Vector3).z, 4.0)   # 路也通了
	var c := Vector2(roundf(p.x / 8.0) * 8.0, roundf(p.z / 8.0) * 8.0)
	if c != hm_at:   # 附近 64 公尺的地面碰撞，需要時才更新
		hm_at = c
		var d := PackedFloat32Array()
		d.resize(65 * 65)
		for j in range(65):
			for i in range(65):
				d[j * 65 + i] = g.core.ground(c.x + i - 32, c.y + j - 32)
		shape.map_data = d
		hm.position = Vector3(c.x, 0, c.y)
	var T: Transform3D = q[5]
	var m := g.world.prop_mat(0.0)
	m.set_shader_parameter("fixed_i", Vector4(.45, randf(), 0, 0))
	var base := T.basis.orthonormalized()
	for e in PART[q[0]]:
		if bodies.size() >= BODY:
			(bodies[0][0] as Node).queue_free()
			bodies.pop_front()
		var b := RigidBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = (e[0] as Vector3) * .96
		cs.shape = bs
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = g.world.chunk_mesh(e[0])
		mi.material_override = m
		b.add_child(mi)
		b.mass = clampf((e[0] as Vector3).x * (e[0] as Vector3).y * (e[0] as Vector3).z * 900.0, 40.0, 1500.0)
		add_child(b)
		b.global_transform = Transform3D(base, (q[1] as Vector3) + base * (e[1] as Vector3))
		var o := b.global_position - p
		var k := clampf(1.3 - o.length() / (r + 2.5), 0.0, 1.0)
		b.linear_velocity = (o.normalized() + Vector3(0, .35, 0)) * k * randf_range(8, 17)
		b.angular_velocity = FxCore.rdir() * k * 7.0
		bodies.append([b, randf_range(9.0, 13.0)])
	for i in range(14):
		g.fx.puff((q[1] as Vector3) + Vector3(randf_range(-2, 2), randf_range(.3, 2.5), randf_range(-1, 1)), FxCore.rdir() * 3.0 + Vector3(0, 2, 0), Color(.30, .25, .22), randf_range(1.2, 2.4), randf_range(1.2, 2.6), 1.2, 2.2)
	g.sfx3("rift_land", q[1], 3.0, .05)
