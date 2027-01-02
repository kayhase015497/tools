class_name RiftDebris
extends Node3D
## 蟲的碎塊與地面印記（R20、R21）。工事破壞在 rift_break.gd
const GIB := 220
var g: RiftGame
var gib: Array = []            # 每種兩批：[MultiMesh, 下一格]
var st: Array = []             # 碎塊狀態 [位置, 速度, 轉軸, 角速, 尺寸, 基底, 時間, 批, 格, 品種]
var dec: Array = []
var di := 0
var tex_burn: ImageTexture
var tex_spray: Array = []
var grow: Array = []
var tex_blood: ImageTexture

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
	for i in range(4):
		tex_spray.append(_spray(i))
	tex_blood = _splat(2, false)
	for i in range([110, 72, 26][g.world.quality]):
		var d := Decal.new()
		d.visible = false
		d.distance_fade_enabled = true
		d.distance_fade_begin = 55.0
		d.distance_fade_length = 15.0
		d.upper_fade = .3
		d.lower_fade = .3
		add_child(d)
		dec.append(d)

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

static func _spray(sd: int) -> ImageTexture:   # 方向性血漬：x 軸＝噴濺方向，近端一灘、遠端拉成細絲，外圍八到十五滴
	var n := FastNoiseLite.new()
	n.seed = sd * 7 + 3
	n.frequency = .05
	var R := RandomNumberGenerator.new()
	R.seed = sd + 50
	var B: Array = [[Vector2(-.45, 0), .20]]
	for i in range(7):
		B.append([Vector2(R.randf_range(-.62, .05), R.randf_range(-.22, .22)), R.randf_range(.07, .17)])
	for i in range(R.randi_range(8, 15)):
		var u := R.randf_range(-.1, .9)
		B.append([Vector2(u, R.randf_range(-.18, .18) * (1.2 + u * 1.6)), R.randf_range(.012, .05)])
	var L: Array = []
	for i in range(5):
		var a := R.randf_range(-.35, .35)
		L.append([Vector2(-.3, R.randf_range(-.1, .1)), Vector2(cos(a), sin(a)), R.randf_range(.4, 1.0), R.randf_range(.018, .04)])
	var im := Image.create(128, 128, true, Image.FORMAT_RGBA8)
	for y in range(128):
		for x in range(128):
			var p := Vector2(x - 63.5, y - 63.5) / 63.5
			var q := p + Vector2(n.get_noise_2d(x, y), n.get_noise_2d(x + 300, y)) * .09
			var k := 0.0
			for b in B:
				k = maxf(k, 1.0 - q.distance_to(b[0]) / float(b[1]))
			for l in L:
				var d: Vector2 = q - l[0]
				var s := d.dot(l[1])
				if s > 0.0 and s < float(l[2]):
					k = maxf(k, 1.0 - absf(d.cross(l[1])) / (float(l[3]) * (1.2 - s / float(l[2]))))
			k = clampf(k * 5.0, 0, 1) * smoothstep(1.0, .9, maxf(absf(p.x), absf(p.y)))
			im.set_pixel(x, y, Color(.062, .0032, .0040, k * .94))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func warm(p: Vector3) -> void:   # 預熱貼花
	for i in range(mini(2, dec.size())):
		var d: Decal = dec[i]
		d.texture_albedo = tex_blood if i else tex_burn
		d.size = Vector3(.1, 30.0, .1)
		d.position = p
		d.visible = true
func mark(p: Vector3, r: float, blood: bool, dir := Vector3.ZERO) -> void:   # 在地上留下印記
	if dec.is_empty() or p.distance_squared_to(g.pl.pos) > 3000.0:
		return
	var y: float = g.core.ground(p.x, p.z)
	if p.y - y > r * 1.5 + 1.0 or (g.world.forest and y < .0):
		return
	var d: Decal = dec[di]
	di = (di + 1) % dec.size()
	d.texture_albedo = tex_spray[randi() % 4] if blood else tex_burn
	d.size = Vector3(r * 2.0, maxf(1.5, r), r * 2.0)
	if blood:
		if dir == Vector3.ZERO:
			dir = Vector3(sin(p.x * 7.0 + p.z), 0, cos(p.z * 5.0))
		d.size = Vector3(r * 3.0, maxf(1.5, r), r * 1.35)
		grow.append([d, 0.0, d.size])
	var n: Vector3 = g.core.normal(p.x, p.z)
	var x := n.cross(Vector3(sin(p.x * 7.0), .01, cos(p.z * 5.0))).normalized() if not blood else (dir - n * dir.dot(n)).normalized()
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
	for j in range(grow.size() - 1, -1, -1):   # 血漬沿噴濺方向長出來
		grow[j][1] = float(grow[j][1]) + dt / .25
		var k := 1.0 - pow(1.0 - minf(1.0, float(grow[j][1])), 3.0)
		(grow[j][0] as Decal).size = (grow[j][2] as Vector3) * Vector3(maxf(.05, k), 1, .4 + .6 * k)
		if float(grow[j][1]) >= 1.0:
			grow.remove_at(j)
	var i := 0
	while i < st.size():
		var s: Array = st[i]
		s[6] = float(s[6]) + dt
		var mm: MultiMesh = gib[s[7]][0]
		if float(s[6]) > 18.0:
			mm.set_instance_transform(s[8], Transform3D(Basis.from_scale(Vector3.ONE * .0001), Vector3(0, -900, 0)))
			st.remove_at(i)
			continue
		i += 1
		if float(s[3]) == 0.0 and float(s[6]) < 17.0:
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
		var sink := maxf(0.0, float(s[6]) - 17.0) * .5
		mm.set_instance_transform(s[8], Transform3D((s[5] as Basis).scaled(Vector3.ONE * float(s[4])), p - Vector3(0, sink, 0)))
		mm.set_instance_custom_data(s[8], Color(3.0 + s[8], float(s[9]), 0, 9.0))
