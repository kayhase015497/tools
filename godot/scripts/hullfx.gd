class_name HullFx
extends Node3D
@warning_ignore_start("shadowed_variable_base_class", "confusable_local_declaration")   # 刻意的寫法，不必提醒（真正的錯誤才看得到）
## 艦體受損、大艦瀕死、空間站周邊交通（Build 56，移植自網頁 build 44、45）。
## 受損外觀在 vg_ship.gdshader（INSTANCE_CUSTOM.w：0～1 焦痕→熔融裂縫，1～2 瀕死燈光閃滅）。火光用一小池即時光源照亮附近艦體。

const N_LIGHT := 8
var b
var L: Array = []          # {l, t, dur, e}
var li := 0
var fx_t := 0.0
# 交通
const NT := 13
const NL := 260
var routes: Array = []
var tr: Node3D
var tugs: Array = []
var lamps: MultiMeshInstance3D
var weld: Array = []
var tt := 0.0
var blink := 0.0

func setup(battle) -> void:
	b = battle
	for i in range(N_LIGHT):
		var l := OmniLight3D.new()
		l.visible = false
		l.shadow_enabled = false
		l.omni_attenuation = 1.3
		l.light_volumetric_fog_energy = 5.0
		add_child(l)
		L.append({"l": l, "t": 0.0, "dur": 0.0, "e": 0.0})
	var g := RandomNumberGenerator.new()
	g.seed = 91
	for i in range(NT):
		routes.append({"rx": g.randf_range(330, 760), "rz": g.randf_range(700, 1500), "y": g.randf_range(-260, 330), "ph": g.randf() * TAU, "w": g.randf_range(.012, .026) * (1.0 if i % 2 else -1.0), "tilt": g.randf_range(-.3, .3)} if i < 9 else {"lane": true, "x": (1.0 if i % 2 else -1.0) * g.randf_range(95, 170), "y": g.randf_range(-60, 90), "ph": g.randf(), "w": g.randf_range(.010, .016)})

## 短暫的火光：真的照亮附近的艦體
func light(p: Vector3, col: Color, r: float, e: float, dur: float) -> void:
	if b.cam.global_position.distance_to(p) > r * 14.0 + 3000.0:
		return
	var q: Dictionary = L[li]
	li = (li + 1) % N_LIGHT
	var l: OmniLight3D = q["l"]
	l.global_position = p
	l.light_color = col
	l.omni_range = r
	l.visible = true
	q["t"] = 0.0
	q["dur"] = dur
	q["e"] = e

static func dmg_of(s, gt: float) -> float:
	if s.doomed:
		return 1.0 + clampf((gt - s.doom_t) / maxf(s.doom_l, 0.1), 0.0, 1.0)
	return clampf(1.0 - s.hp / maxf(s.hp_max, 1.0), 0.0, 1.0) if s.hp_max > 1000.0 else 0.0

## 大艦瀕死：先是內部接連殉爆、燈光閃滅，最後才斷裂
func doom(s, src) -> void:
	var D := clampf(s.rad / 260.0, .9, 3.2)
	s.doomed = true
	s.hp = 1.0
	s.doom_t = b.gt
	s.doom_l = D
	var n := int(round(3.0 + D * 2.4))
	for i in range(n):
		b.fxc.later(D * pow(float(i) / n, .75), func():
			if s.dead:
				return
			var e: Vector3 = b.hull_ext(s)
			var p: Vector3 = s.pos + b.basis_of(s) * Vector3(randf_range(-.6, .6) * e.x, randf_range(-.5, .7) * e.y, randf_range(-.85, .85) * e.z)
			var r := clampf(s.rad * .16, 14.0, 110.0) * randf_range(.8, 1.3)
			b.hdmg.add(s, p, b.hdmg.size_of(s) * 1.25)   # 每次殉爆都炸出一個破口
			if b.hst.has(s):
				b.hst.blast(s, p, (s.pos - p).normalized(), randf_range(14.0, 26.0))
			Explosion.spawn(b, p, r, s.side, -1, false, b.hull_out(s, p))
			b.fxc.boom(p, s.vel + b.hull_out(s, p) * r * 0.8, r * 1.2, 1.4, s.side)
			for k in range(16):
				b.fxc.emit(p, FxCore.rdir() * r * randf_range(1.0, 3.5) + s.vel, Color(3, 1.6, .5) if s.side == 0 else Color(1.7, .7, 3), r * .05, randf_range(.6, 1.6), 1.0, 3)
			light(p, Color(1, .6, .3) if s.side == 0 else Color(.7, .4, 1), r * 9.0, 9.0, .6)
			b.sfx_play("explosion_med", p, -2.0, 0.05, 900.0))
	b.fxc.later(D, func():
		if not s.dead:
			b._kill(s, src))

## 大艦殉爆：橫向鏡頭光條＋兩道衝擊環
func capital_flash(s) -> void:
	var R := maxf(60.0, s.rad)
	var col := Color(1.0, .55, 1.0) if s.side == 1 else Color(1.0, .8, .55)
	var x: Vector3 = b.cam.global_transform.basis.x * R * 9.0
	b.fxc.beam(s.pos - x, s.pos + x, Color(col.r * .8, col.g * .8, col.b * 1.3), R * .07, .55)
	b.fxc.emit(s.pos, Vector3.ZERO, col, R * 9.0, 1.1, 0.0, 2, 4.0)
	var p: Vector3 = s.pos
	b.fxc.later(.5, func(): b.fxc.emit(p, Vector3.ZERO, Color(.6, .75, 1), R * 7.0, 1.4, 0.0, 2, 5.0))
	light(p, Color(1, .7, .4) if s.side == 0 else Color(.75, .45, 1), clampf(R * 14.0, 800.0, 7000.0), 14.0, 1.6)

## 受損：固定傷口（每艦 3 處）沿航跡拖出煙與火；只處理鏡頭附近最多 9 艘
func damage_fx(dt: float) -> void:
	fx_t -= dt
	if fx_t > 0.0:
		return
	fx_t = .11
	var n := 0
	var fx: FxCore = b.fxc
	for list in [b.bigs()]:
		for s in list:
			if s.dead or s.hidden or s.is_player or float(s.d["hp"]) < 2500.0 or s.kind == "moon":
				continue
			var dm: float = 1.0 if s.doomed else 1.0 - s.hp / s.hp_max
			if dm < .32:
				continue
			var dc: float = s.pos.distance_to(b.cam.global_position)
			if dc > 9000.0:
				continue
			if not s.st.is_empty() and not (s.st["sites"] as Array).is_empty():   # build 92：有結構缺口的船由 hull_struct.gd 噴火冒煙，不重複噴一份
				continue
			n += 1
			if n > 9:
				return
			if s.wounds.is_empty():   # 腳本直接扣血、沒有命中點的情況
				var e: Vector3 = b.hull_ext(s)
				b.hdmg.add(s, s.pos + b.basis_of(s) * (FxCore.rdir() * e), b.hdmg.size_of(s))
				if s.wounds.is_empty():
					continue
			var k := clampf((dm - .32) / .6, 0.0, 1.0)
			var f := .4 if dc > 4500.0 else 1.0
			var foe: bool = s.side == 1
			for i in range(mini(s.wounds.size(), 1 + int(k * 2.4))):
				var wp: Array = b.hdmg.world(s, s.wounds[i])   # 從真正的破口冒出來，沿船殼法線往外
				var p: Vector3 = wp[0]
				var o: Vector3 = wp[1] * .7
				var r := minf(60.0, s.rad * .16) * (.6 + k * .7)
				if randf() < .55 * f:   # 濃煙：壓得很暗的火團，會擋住後面的星空
					fx.boom(p, s.vel * .15 + o * r * .9, r * randf_range(.16, .32), randf_range(1.8, 3.2), s.side, 0.0, .10)
				if k > .22 and randf() < .28 * f:
					fx.boom(p, s.vel * .7 + o * r * .6, r * randf_range(.22, .45), randf_range(.5, .9), s.side, 0.0, .9)
				if randf() < .5 * f:
					for j in range(3):
						fx.emit(p, o * randf_range(20, 70) + FxCore.rdir() * 24.0 + s.vel, Color(.9, .4, 1.4) if foe else Color(1.8, .9, .3), randf_range(1.0, 2.2), randf_range(.5, 1.3), 1.2, 3)
				if i == 0 and dm < .6 and randf() < .3 * f:   # 漏氣
					fx.emit(p, o * 60.0 + s.vel, Color(.16, .18, .2), r * .9, .7, 1.4, 0, 1.8)
				if k > .3 and dc < 5000.0 and randf() < .22:
					light(p + o * r * .8, Color(1, .5, .2) if not foe else Color(.65, .35, 1), r * 7.0, 2.5 + 3.0 * k, .45)

func _process(dt: float) -> void:
	if b == null or not b.started:
		return
	for q in L:
		var l: OmniLight3D = q["l"]
		if l.visible:
			q["t"] += dt
			var k: float = 1.0 - q["t"] / maxf(q["dur"], .01)
			l.light_energy = q["e"] * maxf(k, 0.0) * maxf(k, 0.0)
			l.visible = k > 0.0
	if not b.bpaused:
		_traffic(dt)

# ───────────── 空間站周邊 ─────────────
func _build(h) -> void:
	tr = Node3D.new()
	add_child(tr)
	var mats := {}
	for q in [["t_hull", Color(.42, .41, .38), .5, .1], ["t_dark", Color(.045, .05, .062), .5, .4], ["t_gold", Color(.45, .26, .07), .4, .7]]:
		var m := StandardMaterial3D.new()
		m.albedo_color = q[1]
		m.roughness = q[2]
		m.metallic = q[3]
		mats[q[0]] = m
	for q in [["t_win", Color(1.5, 1.05, .55)], ["t_glow", Color(.5, 1.5, 2.6)]]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = q[1]
		mats[q[0]] = m
	var sc := (load("res://assets/models/tug.glb") as PackedScene).instantiate()
	for n in sc.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in range(mi.mesh.get_surface_count()):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mi.mesh
			mm.custom_aabb = AABB(Vector3.ONE * -60000.0, Vector3.ONE * 120000.0)
			mm.instance_count = NT
			var q := MultiMeshInstance3D.new()
			q.multimesh = mm
			q.material_override = mats.get(mi.mesh.surface_get_material(i).resource_name, mats["t_hull"])
			q.custom_aabb = AABB(Vector3.ONE * -4000, Vector3.ONE * 8000)
			tr.add_child(q)
			tugs.append(mm)
	sc.free()
	# 艦身燈與維修點：直接取模型表面的頂點
	var f: Dictionary = b.fleets["hss"]
	var pts: Array = []
	var hs := (load("res://assets/models/hss.glb") as PackedScene).instantiate() as Node3D
	var g := RandomNumberGenerator.new()
	g.seed = 7
	for n in hs.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var xf := Transform3D.IDENTITY
		var p: Node = mi
		while p != null and p is Node3D:
			xf = (p as Node3D).transform * xf
			p = p.get_parent()
		for si in range(mi.mesh.get_surface_count()):
			var ar := mi.mesh.surface_get_arrays(si)
			var V: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			var N: PackedVector3Array = ar[Mesh.ARRAY_NORMAL]
			for i in range(70):
				var k := g.randi() % V.size()
				pts.append([(xf * V[k] - (f["center"] as Vector3)) * float(f["sc"]) * h.k, (xf.basis * N[k]).normalized()])
	hs.free()
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	var lm := ShaderMaterial.new()
	lm.shader = Shader.new()
	lm.shader.code = "shader_type spatial;\nrender_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;\nvoid vertex() { vec4 mv = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0); float s = max(length(MODEL_MATRIX[0].xyz), -mv.z * 0.0016); mv.xy += VERTEX.xy * s; POSITION = PROJECTION_MATRIX * mv; }\nvoid fragment() { float d = length(UV - 0.5) * 2.0, a = max(1.0 - d, 0.0); ALBEDO = COLOR.rgb * (a * a * a * 2.5 + smoothstep(0.22, 0.1, d) * 1.5); }"
	qm.material = lm
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = qm
	mm.custom_aabb = AABB(Vector3.ONE * -60000.0, Vector3.ONE * 120000.0)
	mm.instance_count = NL
	var T := [Color(1.3, .95, .55), Color(.5, .9, 1.4), Color(1.5, .12, .08), Color(1.1, 1.05, 1)]
	for i in range(NL):
		var a: Array = pts[g.randi() % pts.size()]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * g.randf_range(3, 8)), a[0] + a[1] * 3.0))
		mm.set_instance_color(i, T[2 if i % 9 == 0 else (1 if i % 3 == 0 else (0 if i % 2 else 3))] * g.randf_range(.35, 1.0))
	lamps = MultiMeshInstance3D.new()
	lamps.multimesh = mm
	lamps.custom_aabb = AABB(Vector3.ONE * -4000, Vector3.ONE * 8000)
	lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tr.add_child(lamps)
	for i in range(7):
		var a: Array = pts[(i * 37 + 5) % pts.size()]
		weld.append([a[0], a[1], g.randf() * 9.0])

func _at(r: Dictionary, t: float) -> Vector3:
	if r.has("lane"):
		var u := fposmod(r["ph"] + t * r["w"], 1.0)
		return Vector3(r["x"] * (1.0 + u * .5), r["y"], 900.0 + u * 2600.0)
	var a: float = r["ph"] + t * r["w"]
	return Vector3(cos(a) * r["rx"], r["y"] + sin(a) * r["rz"] * r["tilt"] * .4, sin(a) * r["rz"])

func _traffic(dt: float) -> void:   # 全部用空間站的本地座標，跟著它移動、轉向
	var h = b.launch.home()
	if h == null or h.hidden or b.quality == 2:
		if tr != null:
			tr.visible = false
		return
	var D: float = h.pos.distance_to(b.cam.global_position)
	if D > 9000.0:
		if tr != null:
			tr.visible = false
		return
	if tr == null:
		_build(h)
	tr.visible = true
	tt += dt
	tr.global_transform = Transform3D(b.basis_of(h), h.pos)
	blink -= dt
	var bl := blink < 0.0
	if bl:
		blink = 1.1
	for i in range(NT):
		var r: Dictionary = routes[i]
		var p := _at(r, tt)
		var d := (_at(r, tt + .6) - p).normalized()
		var x := Transform3D(Basis.looking_at(-d, Vector3.UP), p)
		for mm in tugs:
			mm.set_instance_transform(i, x)
		if D < 5000.0:
			if randf() < dt * 24.0:
				b.fxc.emit(tr.global_transform * (p - d * 15.0), Vector3.ZERO, Color(.35, .75, 1.1), 7.0, .09)
			if bl:
				b.fxc.emit(tr.global_transform * (p + Vector3(0, 5, 0)), Vector3.ZERO, Color(1.6, .15, .2) if i % 2 else Color(.2, 1.5, .2), 9.0, .22)
	if D < 3500.0:
		for w in weld:   # 維修無人機的焊接火花
			w[2] -= dt
			if w[2] < 0.0:
				if w[2] < -1.4:
					w[2] = randf_range(1.5, 7.0)
				if randf() < dt * 26.0:
					var p: Vector3 = tr.global_transform * ((w[0] as Vector3) + (w[1] as Vector3) * 2.0)
					var d: Vector3 = tr.global_transform.basis * (w[1] as Vector3)
					b.fxc.emit(p, Vector3.ZERO, Color(.7, .9, 1.4), randf_range(5, 12), .06, 0.0, 1)
					for k in range(5):
						b.fxc.emit(p, (d + FxCore.rdir() * .7) * 16.0, Color(1.4, .9, .4), randf_range(.5, 1.1), randf_range(.5, 1.2), .8, 3)
