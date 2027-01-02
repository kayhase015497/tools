class_name RiftRider
extends RefCounted
## 飛踢處決（T11、T12）：蓄力 → 起跳 → 逆光剪影 → 俯衝 → 命中停格 → 穿過 → 單膝落地 → 極靜 → 背後爆炸 → 起身
## 分鏡依第 3 次審查；紋章是自己的圖案（六瓣螢火）。全程無敵，按任何按鍵可以跳過
const T := [.25, .17, .34, .20, .27, .20, .32, .42, .62, .40]   # 每一鏡的秒數
const GAP := 20.0               # 完整版至少隔這麼久
var d: RiftDuel
var g: RiftGame
var k := 0                      # 第幾鏡
var t := 0.0
var A := Vector3.ZERO           # 起點
var F := Vector3.FORWARD
var S := Vector3.RIGHT
var top := Vector3.ZERO
var C := Vector3.ZERO           # 蟲心
var E := Vector3.ZERO           # 落點
var emb: MeshInstance3D
var em: ShaderMaterial
var sun: OmniLight3D
var shake := 0.0
var fix := Vector3.ZERO
var up := false
var pl_ := Vector3.ZERO
var b0 := Basis.IDENTITY
const TILT := .42                # 俯衝時身體往下壓的角度
var dark := CameraAttributesPractical.new()   # 剪影、背對爆炸：壓低曝光，人只剩輪廓
func _init(duel: RiftDuel) -> void:
	d = duel
	g = d.g
	F = d.F
	dark.exposure_multiplier = .62
	S = F.cross(Vector3.UP) * d.side
	A = d.sam.global_position
	A.y = g.core.ground(A.x, A.z)
	C = d.bug_x.origin
	top = A - F * 4.5 + Vector3(0, 7.5, 0)
	E = C + F * (d.rad + 7.5)
	for i in range(8):   # 落點不可在岩石裡
		var q: Vector3 = g.core.solid(E, 1.2)
		if q.distance_to(E) < .3 and absf(g.core.ground(E.x, E.z) - A.y) < 5.0:
			break
		E -= F * .8
	E.y = g.core.ground(E.x, E.z)
	d.sam.mv = {}
	d.sam.pose("duck", .12)
	d.cu = ""
	emb = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(5, 5)
	qm.orientation = PlaneMesh.FACE_Y
	emb.mesh = qm
	em = ShaderMaterial.new()
	em.shader = load("res://shaders/emblem.gdshader")
	emb.material_override = em
	emb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(emb)
	var n: Vector3 = g.core.normal(A.x, A.z)
	emb.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, n)), A + n * .07)
	g.eye.dim(A + Vector3(0, 1, 0), C, 2.6, .30)
	g.sfx("rift_spool", 2.0, .8)
	g.hud.clean = true
func free_() -> void:
	if is_instance_valid(sun):
		sun.queue_free()
	if is_instance_valid(emb):
		emb.queue_free()
	d.cam.attributes = null
	d.sam.set_sil(0.0)
func _enter() -> void:
	var s := d.sam
	match k:
		1:
			s.pose("tuck", .10)
			g.sfx("explosion_med", 0.0, .8)
			for i in range(18):
				var a := TAU * i / 18.0
				g.fx.puff(A, Vector3(cos(a) * 9.0, 1.2, sin(a) * 9.0), Color(.30, .20, .14), .9, .9, 2.2, 2.2, 0)
			g.fb(A, Vector3.UP * 3.0, 1.1, .35, 0, 0.0, 1.2)
		2:
			s.pose("rider", .09)
			s.set_sil(1.0)
			g.sfx("rift_swing", 2.0, .5)
		3:
			s.set_sil(0.0)
			g.sfx("rift_dash", 3.0, .8)
		4:
			d.bug_x.origin = C
			d._power(0.0)
			b0 = d.bug_x.basis
			var tp := C - F * d.rad * .9 + Vector3(0, .5, 0)
			g.eye.dim_gap = 0.0
			d.dent_p = d.bug_x.affine_inverse() * tp
			s.global_transform = Transform3D(Basis(Vector3.UP, atan2(F.x, F.z)) * Basis(Vector3.RIGHT, TILT), _hitpos())
			fix = tp + F * .15 - s.tip("r_shin")   # 腳跟沒入殼十五公分
			s.global_position += fix
			d._impact([0.0, "r_shin", 2.4, 0], true, true)
			d.ph = 6
			d.hs = 0.0
			d.cu = ""
			d.re_p = Vector3.ZERO
			g.stop_t = T[4]
			shake = .5
		5:
			g.sfx("hit_flame", 3.0, .7)
			g.deb.gibs(C + F, F * 14.0 + Vector3(0, 5, 0), d.kind, 8, 2.2)
			for i in range(26):
				g.fx.puff(C + F * .5, FxCore.cone(F, 30.0) * randf_range(6, 20), Color(.30, .012, .016), randf_range(.08, .2), randf_range(.6, 1.1), .6, 0.0, 1)
			g.burst(C + F * 1.0, F, 1.5)
			d.wounds = [[d.dent_p, 2, .9], [d.bug_x.affine_inverse() * (C + F * d.rad * .5), 2, .9]]
		6:
			s.pose("hero_in", .05)
			s.pose("hero", .09)
			shake = .7
			g.sfx("rift_land", 2.0, .8)
			g.deb.mark(E, 3.0, false)
			for i in range(22):
				var a := TAU * i / 22.0
				g.fx.puff(E + Vector3(0, .1, 0), Vector3(cos(a) * 11.0, .9, sin(a) * 11.0), Color(.32, .21, .15), 1.0, 1.1, 2.6, 2.4, 0)
		7:
			g.sfx("rift_spool", -8.0, .5)
		8:
			var bid := d.id
			d.boom_kill(C)
			if d.id < 0 and bid >= 0:   # 整隻炸碎：不留一具站著的屍體
				g.core.place(bid, Vector3(-362, 0, 850), F)
			g.deb.gibs(C, F * 9.0 + Vector3(0, 9, 0), d.kind, 10, 2.6)
			for i in range(9):   # 一整面火牆在背後捲起來：先亮、後翻黑煙
				var a := (i - 4) * .9
				g.fx.boom(C + S * a + F * randf_range(-1, 1.5) + Vector3(0, randf_range(-.5, 2.8), 0), Vector3(0, randf_range(2, 6), 0) + S * a * 1.2, randf_range(2.6, 4.4), randf_range(.75, 1.15), 0, absf(a) * .035 + randf_range(0, .06), 1.5)
			for i in range(6):
				g.fx.puff(C + S * randf_range(-4, 4), Vector3(0, randf_range(3, 7), 0), Color(.05, .042, .04), randf_range(3, 5), randf_range(1.6, 2.6), .5, 2.2, 0, randf_range(.25, .6))
			sun = OmniLight3D.new()
			sun.light_color = Color(1.0, .55, .22)
			sun.omni_range = 34.0
			g.add_child(sun)
			sun.position = C + Vector3(0, 2.5, 0)
			shake = 1.0
		9:
			s.pose("hero_rise", .16)
			up = false
func step(dt: float) -> bool:   # 傳回 true＝結束
	t += dt
	if t >= float(T[k]):
		t = 0.0
		k += 1
		if k >= T.size():
			return true
		_enter()
	var u := t / float(T[k])
	var s := d.sam
	var p := A
	var look := F
	match k:
		0:
			p = A - Vector3(0, .0, 0)
			d._power(u)
		1:
			p = A.lerp(top, 1.0 - (1.0 - u) * (1.0 - u))
		2:
			p = top + Vector3(0, .25 * sin(u * PI), 0) + F * .5 * u
		3, 4:
			p = (top + F * .5).lerp(_hitpos(), u * u) if k == 3 else _hitpos() + fix
		5:
			p = (_hitpos() + fix).lerp(E + Vector3(0, .1, 0), u)
		_:
			p = E - F * 2.0 * (1.0 - smoothstep(0.0, .28, t)) if k == 6 else E
			p.y = g.core.ground(p.x, p.z)
	if k == 2:   # 剪影鏡頭：身體側過來，踢腿的線條才看得到
		var h := (g.world.sky_dir() as Vector3) * Vector3(1, 0, 1)
		var w := h.normalized().cross(Vector3.UP) * d.side   # 和下一鏡的俯衝同方向，不跨軸線
		look = (w * .92 - h.normalized() * .30).normalized()
	var b := Basis(Vector3.UP, atan2(look.x, look.z))
	if k in [3, 4, 5]:   # 飛踢：身體順著軌跡往下壓
		b = b * Basis(Vector3.RIGHT, lerpf(.10, TILT, u if k == 3 else 1.0) if k < 5 else .25)
	if k in [3, 5]:   # 飛踢路上的也一併撞死
		d._plow(pl_, p)
	pl_ = p
	s.global_transform = Transform3D(b, p)
	s.step(dt * (.25 if k == 2 and t > .11 else 1.0) if k != 4 else 0.0)
	if k == 9 and not up and t > .17:   # 先抬頭起身，再站直
		up = true
		s.pose("guard", .22)
	_bug(dt)
	if k in [1, 3, 5]:   # 噴口尾焰
		for n in ["l_shin", "r_shin", "back"]:
			var q := s.nozzle(n)
			g.fx.beam(q, q - (F * .9 - Vector3(0, .5 if k == 3 else -.9 if k == 1 else 0.0, 0)) * randf_range(1.2, 2.0), g.C_FLAME * 1.1, .07, .034)
			g.fx.emit(q, -F * 6.0 + FxCore.rdir() * 1.5, g.C_FLAME * 1.6, randf_range(.05, .12), .3, 2.0, 3)
	if k == 2:   # 腳尖一點白光
		g.fx.emit(s.tip("r_shin"), Vector3.ZERO, Color(3, 2.6, 1.8), .55 + .3 * u, .03, 0.0, 1)
	if k >= 8:   # 餘燼由後往前飄過鏡頭
		for i in range(2):
			g.fx.emit(E - F * randf_range(2, 8) + S * randf_range(-4, 4) + Vector3(0, randf_range(0, 3), 0), F * randf_range(2, 6) + Vector3(0, .6, 0), g.C_FLAME * 2.0, randf_range(.02, .05), 1.2, .4, 3)
	if sun != null:
		sun.light_energy = 16.0 * maxf(0.0, 1.0 - (t + (float(T[8]) if k == 9 else 0.0)) / 1.0) * randf_range(.8, 1.1)
	em.set_shader_parameter("k", smoothstep(0.0, .5, u) if k == 0 else (1.0 - u if k == 1 else 0.0))
	_cam(u, p, dt)
	return false
func _hitpos() -> Vector3:   # 腳尖剛好碰到殼的位置
	return C - F * (d.rad * .9 + 1.35) + Vector3(0, .55, 0)
func _bug(dt: float) -> void:
	if d.id < 0:
		return
	var b := d.bug_x.basis if k < 4 else Basis(F.cross(Vector3.UP), -.5 * smoothstep(0.0, .06, t if k == 4 else 1.0)) * b0   # 頭往反方向折
	var o := C + Vector3(sin(g.rt * 90.0), cos(g.rt * 77.0), 0) * (.05 if k == 4 else .0)
	if k < 4:   # 蟲驚覺、往後縮
		o += Vector3(0, sin(g.rt * 9.0) * .05, 0)
	d.bug_x = Transform3D(b, o)
	d.bug.multimesh.set_instance_transform(0, d.bug_x)
	d.bug.multimesh.set_instance_custom_data(0, Color(.37, float(d.kind) + d.rip * .1, .3 * (1.0 - t * 12.0) if k == 4 and t < .08 else 0.0, 0.0))
	d._hurt_step(dt if k != 4 else 0.0)
func _cam(u: float, p: Vector3, dt: float) -> void:
	var c := d.cam
	var o: Vector3
	var a: Vector3
	var f := 50.0
	var roll := 0.0
	shake = maxf(0.0, shake - dt * 1.8)
	match k:
		0:   # 離地拍腳與紋章
			o = A + F * 1.9 + S * 1.3 + Vector3(0, .32, 0)
			a = A + Vector3(0, .85, 0)
			f = 58.0
		1:   # 蟲肩後看主角衝出上緣
			o = C + F * (d.rad * 1.1 + 2.0) + S * (d.rad + 1.6) + Vector3(0, 1.0, 0)
			a = A.lerp(p, .55) + Vector3(0, 1, 0)
			f = 52.0
		2:   # 貼地仰拍、逆光剪影
			var h := (g.world.sky_dir() as Vector3)
			h = Vector3(h.x, 0, h.z).normalized()
			a = p + Vector3(0, 1.55, 0)
			o = a - h.rotated(Vector3.UP, .07 - .14 * u) * 3.7 + Vector3(0, -2.3, 0)
			a += Vector3(0, .15, 0)
			f = 40.0
		3:   # 側面平行跟拍
			o = p + S * 4.2 - F * .2 + Vector3(0, .9, 0)
			a = p + F * 1.5 + Vector3(0, .6, 0)
			roll = .14
			f = 56.0
		4:
			var m := _hitpos() + F * 1.1 + Vector3(0, .5, 0)
			o = m + S * (4.4 + d.rad * .4) - F * 1.8 + Vector3(0, -.2, 0)
			a = m
			f = 46.0
		5:   # 從蟲後方迎面看他穿出來
			o = E + F * 2.2 + S * 1.9 + Vector3(0, .6, 0)
			a = p + Vector3(0, 1.0, 0)
			f = 54.0
		_:
			var v := F * (3.3 - .3 * clampf((k - 6) + u - 1.0, 0, 1)) + S * .9 + Vector3(0, .42, 0)
			o = E + v
			a = E + S * -.35 + Vector3(0, 1.0, 0)
			f = 52.0
			if k == 9:
				var w := smoothstep(0.0, 1.0, u)
				o = o.lerp(E + F * 2.6 + S * 2.4 + Vector3(0, 1.6, 0), w)
				a = a.lerp(E + Vector3(0, 1.3, 0), w)
	o.y = maxf(o.y, g.core.ground(o.x, o.z) + .28)
	var l := (o - a).length()
	var free: float = g.core.march(a, (o - a) / l, l)
	if free < l - .1:
		o = a + (o - a) / l * maxf(.9, free - .25)
	var j := Vector3(sin(g.rt * 83), sin(g.rt * 71 + 1), 0) * shake * shake * .07
	c.position = o + j
	c.look_at(a + j * .5, Vector3.UP)
	if roll != 0.0:
		c.global_basis = c.global_basis * Basis(Vector3(0, 0, 1), roll)
	c.fov = f
	c.attributes = dark if k in [2, 7, 8] else null
	d.key_l.visible = not k in [2, 7, 8]   # 剪影與背光的鏡頭不補光
	d.rim_l.visible = k in [0, 4]
	d.key_l.position = a + (o - a) * .6 + Vector3(0, 1.8, 0)
	d.rim_l.position = a - (o - a).normalized() * 3.6 + Vector3(0, 2.4, 0)
