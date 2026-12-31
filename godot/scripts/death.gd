class_name Death
extends RefCounted
@warning_ignore_start("integer_division", "shadowed_variable")   # 刻意的寫法，不必提醒（真正的錯誤才看得到）
## 玩家戰機被擊毀的十種第一人稱演出（Build 54，移植自網頁 sw-death.js、sw-cockfx.js）：洗牌輪播，不連續重複。
## face 遮臉｜both 雙手護住｜breach 側壁炸開｜fire 起火｜canopy 艙罩爆裂｜eject 彈射失效｜shrapnel 破片重傷｜nose 機頭折斷｜crush 擠壓｜drift 太空漂流
## 每種＝_s_名稱() 開場、_t_名稱(t, dt) 逐幀。駕駛只有喘息、驚呼、掙扎，沒有台詞。[Space] 可跳過。

const DUR := {"face": 2.6, "both": 2.6, "breach": 5.3, "fire": 4.3, "canopy": 7.3, "eject": 5.4, "shrapnel": 7.0, "nose": 6.7, "crush": 4.5, "drift": 9.4}
const DARK := ["shrapnel", "drift"]
var b                     # battle
var c: Cabin
var on := false
var type := ""
var t := 0.0
var side := 1.0
var spin := Vector3.ZERO
var out := false
var free := false
var boomed := false
var force := ""
var hush := 0.0           # >0：外部聲音悶掉（1 艙外近真空、2 太空中）
var wp := Vector3.ZERO
var wv := Vector3.ZERO
var done := {}
var wreck: FighterWreck = null   # 散架中的戰機（build 88）
var t0 := 0.0                  # 甩出艙外的時刻
var dur := 2.6
var tum := 1.0
var lookp := Vector3.ZERO
var coda := false
var fade := false
var cam_p := Vector3.ZERO
var bag: Array = []
var last := ""
# 道具
var visor: ColorRect
var vm: ShaderMaterial
var bbc: BackBufferCopy
var nose: Node3D
var nose_ring: MeshInstance3D
var plates_: Array = []   # 封板切開後的所有碎件
var torn_m: ShaderMaterial
var hole: Node3D
var ring: Node3D
var ring_c: MeshInstance3D
var flames: MeshInstance3D
var flame_m: ShaderMaterial
var shard_m: ShaderMaterial
var bits := {}
var bt := 0.0
# 聲音
var man := {}
var vp: Array = []
var br: AudioStreamPlayer = null   # 正在播的呼吸聲
var fire_p: AudioStreamPlayer
var vlast := {}
var vq: Array = []        # 排程 [時間, cue, 音量]
var vfade := 0.0
var ready := false

func _init(battle) -> void:
	b = battle
	c = b.cabin

static func R(a: float, z: float) -> float:
	return randf_range(a, z)
static func S(x: float) -> float:
	return smoothstep(0.0, 1.0, clampf(x, 0.0, 1.0))
func snd(n: String, v := 1.0) -> void:
	b.sfx_play(n, null, linear_to_db(maxf(v, 0.01)) + (3.0 if v > 1.0 else 0.0))

## 駕駛的聲音：隨機挑一個版本，避開上一次
func pv(cue: String, vol := 1.0, at := 0.0) -> void:
	vq.append([t + at if on else at, cue, vol])
func _say(cue: String, vol: float) -> void:
	var g: String = ["m", "f", "off"][clampi(int(b.opt.get("pilot_voice", 0)), 0, 2)]
	if g == "off" and not cue.begins_with("fx_"):
		return
	var pre := cue + "_" if cue.begins_with("fx_") else "%s_%s_" % [cue, g]
	var L: Array = []
	for n in man:
		if (n as String).begins_with(pre):
			L.append(n)
	if L.is_empty():
		return
	var n: String = L[randi() % L.size()]
	if L.size() > 1 and n == String(vlast.get(cue, "")):
		n = L[(L.find(n) + 1) % L.size()]
	vlast[cue] = n
	if not cue.begins_with("fx_"):   # 呼吸：同一時間只有一個（使用者 2026-12-28）。急喘與漸弱接在前一個後面，其餘蓋掉前一個
		if br != null and br.playing:
			if cue != "panic" and cue != "drift":
				var old := br
				var tw := c.create_tween()
				tw.tween_property(old, "volume_db", -50.0, .15)
				tw.tween_callback(old.stop)
			else:
				var left := br.stream.get_length() - br.get_playback_position()
				if left < 1.8 and on:
					vq.append([t + left + .04, cue, vol])
				return
	var p: AudioStreamPlayer = vp[0]
	for q in vp:
		if not q.playing:
			p = q
			break
	p.stream = load("res://assets/voice/pilot/%s.mp3" % n)
	p.volume_db = linear_to_db(clampf(vol, 0.05, 2.0)) + 1.5
	p.play()
	if not cue.begins_with("fx_"):
		br = p

# ───────────── 道具（第一次陣亡前才建立） ─────────────
func prepare() -> void:
	if ready:
		return
	ready = true
	var f := FileAccess.open("res://data/pilot_voice.json", FileAccess.READ)
	if f != null:
		man = JSON.parse_string(f.get_as_text())
	for i in range(5):
		var p := AudioStreamPlayer.new()
		p.bus = "Voice"
		c.add_child(p)
		vp.append(p)
	fire_p = AudioStreamPlayer.new()
	var fs := (load("res://assets/voice/pilot/fx_fire_1.mp3") as AudioStreamMP3).duplicate() as AudioStreamMP3
	fs.loop = true
	fire_p.stream = fs
	fire_p.bus = "Voice"
	c.add_child(fire_p)
	var par: Node = b.post_rect.get_parent()
	bbc = BackBufferCopy.new()
	bbc.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	bbc.visible = false
	par.add_child(bbc)
	vm = ShaderMaterial.new()
	vm.shader = load("res://shaders/visor.gdshader")
	vm.set_shader_parameter("frost_tex", Cabin.mip("res://assets/tex/frost.png"))
	vm.set_shader_parameter("crack_tex", Cabin.mip("res://assets/tex/crack.png"))
	visor = ColorRect.new()
	visor.set_anchors_preset(Control.PRESET_FULL_RECT)
	visor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visor.material = vm
	visor.visible = false
	par.add_child(visor)
	torn_m = ShaderMaterial.new()
	torn_m.shader = load("res://shaders/torn.gdshader")
	torn_m.set_shader_parameter("detail", c.detail)
	_nose()
	_hole()
	_ring()
	_flames()
	_bits()
	_hands()

func vset(k: String, v: float) -> void:
	vm.set_shader_parameter(k, clampf(v, 0.0, 1.0) if k != "dark_k" else v)
	if v > 0.0:
		visor.visible = true
		bbc.visible = true
func dark(k: float, r: float, red := 0.0) -> void:
	vset("dark_k", maxf(k, 0.0))
	vm.set_shader_parameter("dark_r", r)
	vm.set_shader_parameter("red", red / 255.0)

static func _cut(x: float, y: float) -> float:
	var a := atan2(y + .28, x)
	return .335 + .045 * sin(a * 7.0) + .03 * sin(a * 17.0 + 1.0)

func _nose() -> void:   # 把座艙沿不規則斷面切成機頭（儀表板、前擋風）與座位兩半
	var rt: Node3D = c.nodes["Root"]
	nose = Node3D.new()
	rt.add_child(nose)
	for m in rt.get_children():
		if m == nose:
			continue
		if not (m is MeshInstance3D):
			rt.remove_child(m)
			nose.add_child(m)
			continue
		var mi := m as MeshInstance3D
		var A := ArrayMesh.new()
		var B := ArrayMesh.new()
		var mats: Array = [[], []]
		for si in range(mi.mesh.get_surface_count()):
			var ar := mi.mesh.surface_get_arrays(si)
			var P: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
			var ia := PackedInt32Array()
			var ib := PackedInt32Array()
			for i in range(0, ix.size(), 3):
				var q := (P[ix[i]] + P[ix[i + 1]] + P[ix[i + 2]]) / 3.0
				(ib if q.z > _cut(q.x, q.y) else ia).append_array([ix[i], ix[i + 1], ix[i + 2]])
			for k in range(2):
				var id := ia if k == 0 else ib
				if id.is_empty():
					continue
				var a2 := ar.duplicate()
				a2[Mesh.ARRAY_INDEX] = id
				var am := A if k == 0 else B
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
				(mats[k] as Array).append(mi.get_active_material(si))
		if B.get_surface_count() > 0:
			var f := MeshInstance3D.new()
			f.mesh = B
			f.cast_shadow = mi.cast_shadow
			for i in range(B.get_surface_count()):
				f.set_surface_override_material(i, mats[1][i])
			nose.add_child(f)
			if c.plates.has(mi):
				plates_.append(f)
		mi.mesh = A
		if c.plates.has(mi):
			plates_.append(mi)
		for i in range(A.get_surface_count()):
			mi.set_surface_override_material(i, mats[0][i])
	for g in c.glass_meshes:
		(g as Node).get_parent().remove_child(g)
		nose.add_child(g)
	# 斷口：沿艙壁一圈翻捲、燒紅的撕裂金屬
	var rg := RandomNumberGenerator.new()
	rg.seed = 57
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := func(i: float, f: float, dz: float) -> Vector3:
		var a := i / 84.0 * TAU
		var x := signf(cos(a)) * pow(absf(cos(a)), .62) * .655 * f
		var y := -.27 + signf(sin(a)) * pow(absf(sin(a)), .62) * (.80 if sin(a) > 0.0 else .82) * f
		return Vector3(x, y, _cut(x, y) + dz)
	var tri := func(q: Array, h: Array) -> void:
		for i in range(3):
			st.set_color(Color(h[i], 0, 0))
			st.add_vertex(q[i])
	for i in range(84):
		var A: Vector3 = at.call(i, 1.03, -.06)
		var B: Vector3 = at.call(i + 1, 1.03, -.06)
		var C: Vector3 = at.call(i + 1, .97, rg.randf() * .05)
		var D: Vector3 = at.call(i, .97, rg.randf() * .05)
		tri.call([A, B, C], [0, 0, 1])
		tri.call([A, C, D], [0, 1, 1])
		if rg.randf() < .6:
			tri.call([D, C, at.call(i + .5, .80 + rg.randf() * .22, .05 + rg.randf() * .13)], [1, 1, .4])
	st.generate_normals()
	nose_ring = _mi(st.commit(), torn_m, c.root)
	nose_ring.visible = false

func _mi(mesh: Mesh, mat: Material, par: Node) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	par.add_child(m)
	return m

func _hole() -> void:   # 側壁破口：洞本身露出太空，周圍一圈燒紅、翻起的金屬
	hole = Node3D.new()
	hole.visible = false
	c.root.add_child(hole)
	var rg := RandomNumberGenerator.new()
	rg.seed = 31
	var rim: Array = []
	var w := .8
	for i in range(46):
		var a := i / 46.0 * TAU
		w = clampf(w + (rg.randf() - .5) * .42, .62, 1.12)
		rim.append(Vector2(cos(a) * .29 * w * 1.3, sin(a) * .29 * w))
	var q := func(p: Vector2, f: float, h: float) -> Vector3: return Vector3(p.y * f, h, p.x * f)
	var s1 := SurfaceTool.new()
	s1.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s2 := SurfaceTool.new()
	s2.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(46):
		var A: Vector2 = rim[i]
		var B: Vector2 = rim[(i + 1) % 46]
		for v in [Vector3.ZERO, q.call(A, 1.0, 0.0), q.call(B, 1.0, 0.0)]:
			s1.add_vertex(v)
		var k := 1.06 + rg.randf() * .16
		var h1 := rg.randf() * .035
		var h2 := rg.randf() * .035
		for z in [[q.call(A, .97, h1 + .004), 1.0], [q.call(B, .97, h2 + .004), 1.0], [q.call(B, k, .012 + h2), .12], [q.call(A, .97, h1 + .004), 1.0], [q.call(B, k, .012 + h2), .12], [q.call(A, k, .012 + h1), .12], [q.call(A, k, .012 + h1), .12], [q.call(B, k, .012 + h2), .12], [q.call(B, k + .16, .001), 0.0], [q.call(A, k, .012 + h1), .12], [q.call(B, k + .16, .001), 0.0], [q.call(A, k + .16, .001), 0.0]]:
			s2.set_color(Color(z[1], 0, 0))
			s2.add_vertex(z[0])
		if rg.randf() < .45:
			for z in [[q.call(A, .98, .006), .5], [q.call(B, .98, .006), .5], [q.call((A + B) * .5, .80 + rg.randf() * .12, .03 + rg.randf() * .05), 1.0]]:
				s2.set_color(Color(z[1], 0, 0))
				s2.add_vertex(z[0])
	s2.generate_normals()
	var hm := ShaderMaterial.new()
	hm.shader = load("res://shaders/hole.gdshader")
	hm.render_priority = -10
	_mi(s1.commit(), hm, hole)
	_mi(s2.commit(), torn_m, hole)

func breach(sd: float) -> void:
	hole.visible = sd != 0.0
	hole.transform = Transform3D(Basis(Vector3.BACK, sd * 1.42).scaled(Vector3.ONE * 1.05), Vector3(sd * .505, -.24, .22))

func _ring() -> void:   # 彈射拉環：座椅前緣的黃黑環
	ring = Node3D.new()
	ring.visible = false
	c.root.add_child(ring)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p := func(i: float, j: float) -> Array:
		var a := i / 48.0 * TAU
		var q := j / 10.0 * TAU
		var n := Vector3(cos(a) * cos(q), sin(a) * cos(q), sin(q))
		return [Vector3(cos(a) * .058, sin(a) * .058, 0) + n * .010, n]
	for i in range(48):
		for j in range(10):
			st.set_color(Color(.02, .02, .02) if (i / 4) % 2 == 1 else Color(1.0, .45, 0))
			for q in [[i, j], [i + 1, j + 1], [i + 1, j], [i, j], [i, j + 1], [i + 1, j + 1]]:
				var v: Array = p.call(q[0], q[1])
				st.set_normal(v[1])
				st.add_vertex(v[0])
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = .5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mi(st.commit(), m, ring).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var cy := CylinderMesh.new()
	cy.top_radius = .0055
	cy.bottom_radius = .0055
	cy.height = 1.0
	var k := StandardMaterial3D.new()
	k.albedo_color = Color(.02, .02, .02)
	ring_c = _mi(cy, k, ring)
	ring_c.position.y = -.558

func _flames() -> void:   # 一圈面向駕駛的火焰，從地板、儀表板、兩側往中間逼近
	flame_m = ShaderMaterial.new()
	flame_m.shader = load("res://shaders/flame.gdshader")
	flame_m.render_priority = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var i := 0
	for q in [[-.42, -.95, .62, .62, 1.05], [.40, -.95, .66, .66, 1.1], [0, -1.0, .72, .7, 1.0], [-.56, -.70, .30, .5, 1.15], [.56, -.70, .26, .5, 1.2], [-.22, -.56, .80, .44, .70], [.24, -.56, .80, .46, .75], [-.36, -.92, .16, .46, .95], [.34, -.92, .12, .46, 1.0]]:
		var a := atan2(q[0], q[2] + .15)
		var o := Vector3(cos(a), 0, -sin(a)) * float(q[3]) * .5
		var p := Vector3(q[0], q[1], q[2])
		var u := Vector3(0, q[4], 0)
		st.set_color(Color((i * 1.37 + .5) / 20.0, 0, 0))
		for v in [[p - o, Vector2(0, 0)], [p + o, Vector2(1, 0)], [p + o + u, Vector2(1, 1)], [p - o, Vector2(0, 0)], [p + o + u, Vector2(1, 1)], [p - o + u, Vector2(0, 1)]]:
			st.set_uv(v[1])
			st.add_vertex(v[0])
		i += 1
	flames = _mi(st.commit(), flame_m, c.root)
	flames.visible = false
func fl(k: float) -> void:
	flames.visible = k > 0.0
	flame_m.set_shader_parameter("k", k)
	flame_m.set_shader_parameter("t", t + 3.0)

func _bits() -> void:   # 玻璃碎片、血滴
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [Vector3(-.6, -.4, 0), Vector3(.7, -.25, 0), Vector3(.1, .8, 0)]:
		st.set_normal(Vector3.BACK)
		st.add_vertex(v)
	shard_m = ShaderMaterial.new()
	shard_m.shader = load("res://shaders/shard.gdshader")
	shard_m.render_priority = 6
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 2.0
	sp.radial_segments = 14
	sp.rings = 8
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(.10, .002, .004)
	bm.roughness = .16
	bm.clearcoat_enabled = true
	for q in [["glass", st.commit(), shard_m, 150], ["blood", sp, bm, 70]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = q[1]
		mm.instance_count = q[3]
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = q[2]
		mi.custom_aabb = AABB(Vector3.ONE * -50, Vector3.ONE * 100)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.vp.add_child(mi)
		bits[q[0]] = {"mm": mm, "p": [], "n": q[3]}
func bit(k: String, p: Vector3, v: Vector3, r: float) -> void:
	var L: Array = bits[k]["p"]
	if L.size() >= int(bits[k]["n"]):
		L.pop_front()
	L.append([p, v, r, randf() * TAU, randf() * TAU, R(-7, 7), R(-7, 7)])
func _bits_step(dt: float) -> void:
	bt += dt
	for k in bits:
		var L: Array = bits[k]["p"]
		var mm: MultiMesh = bits[k]["mm"]
		mm.visible_instance_count = L.size()
		for i in range(L.size()):
			var o: Array = L[i]
			o[0] += (o[1] as Vector3) * dt
			var bs: Basis
			if k == "glass":
				o[3] += o[5] * dt
				o[4] += o[6] * dt
				bs = Basis.from_euler(Vector3(o[3], o[4], 0)).scaled(Vector3.ONE * o[2])
			else:
				var w := .12 * sin(bt * 9.0 + o[3])
				bs = Basis.from_scale(Vector3(o[2] * (1 + w), o[2] * (1 - w), o[2]))
				o[1] *= 1.0 - dt * .5
			mm.set_instance_transform(i, Transform3D(bs, o[0]))
func shatter(vz: float, n: int) -> void:
	for i in range(n):
		var x := R(-.5, .5)
		var y := R(-.25, .48)
		bit("glass", Vector3(x, y, lerpf(.86, .62, (y + .25) / .75)), Vector3(x * R(.4, 1.6) + R(-.4, .4), y * .8 + R(-.3, .6), vz * R(.4, 1.3)), R(.008, .042))
	(c.glass_meshes[0] as Node3D).visible = false

# ───────────── 手勢 ─────────────
func _hands() -> void:
	var F := func(P, p: Vector3, z: Vector3, y: Vector3, cu: String, sp := 0.0): Hands.free_pose(P, p, z, y, cu, sp)
	var g := func(s) -> float: return -1.0 if s == "R" else 1.0
	c.hands.defs.merge({
		"dieFace": {"side": "R", "dur": 2.7, "w": func(q): return S((q - .06) / .20), "pose": func(P, q, _s):
			F.call(P, Vector3(-.135 + sin(q * 30) * .004, -.115 + q * .03, .300 - q * .06), Vector3(.80, .56, -.12), Vector3(-.10, -.16, -.98), "claw", .10)
			P.pole = 1.1},
		"dieFaceL": {"side": "L", "dur": 2.7, "w": func(q): return S((q - .10) / .25), "pose": func(P, _q, _s): F.call(P, Vector3(.43, .115, .47), Vector3(-.05, .70, .70), Vector3(.75, .45, -.45), "grip")},
		"dieBoth": {"side": "RL", "dur": 2.7, "w": func(q): return S((q - .05) / .18), "pose": func(P, q, s):
			var k: float = g.call(s)
			F.call(P, Vector3(k * (.150 - q * .03) + sin(q * 40 + k) * .004, -.150 + q * .05, .345 - q * .07), Vector3(-k * .22, .96, .05), Vector3(k * .10, -.02, -1), "open", .14)},
		"dieBreach": {"side": "RL", "dur": 2.7, "w": func(q): return S((q - .10) / .16), "pose": func(P, q, s):
			var k: float = g.call(s)
			var u := S((q - .15) / .35)
			F.call(P, Vector3(-side * (.10 + u * .10) + k * .14, -.10 + u * .05 + sin(q * 21 + k) * .02, .36 + u * .03), Vector3(-side * .62, .35, .70), Vector3(k * .3, .75, -.55), "open", .16)},
		"dBeat": {"side": "RL", "dur": 4.0, "w": func(q): return S(q / .07), "pose": func(P, q, s):
			var k: float = g.call(s)
			var T: float = q * 4.0
			var h := maxf(0.0, sin(T * 19 + (0.0 if k > 0 else 2.4)))
			if S((T - 2.35) / .45) < .5:
				F.call(P, Vector3(k * (.13 + .05 * sin(T * 7 + k)), -.42 + h * .15, .40 + .07 * sin(T * 5 + k * 2)), Vector3(-k * .25, -.18, .95), Vector3(k * .15, .98, .1), "open", .16)
			else:
				F.call(P, Vector3(k * .125 + sin(T * 37 + k) * .008, -.10 + sin(T * 31) * .008, .27), Vector3(-k * .30, .93, .05), Vector3(k * .15, -.05, -1), "claw", .12)},
		"dPress": {"side": "RL", "dur": 2.0, "w": func(q): return S(q / .22), "pose": func(P, q, s):
			var k: float = g.call(s)
			F.call(P, Vector3(k * .15 + sin(q * 90 + k) * .003, .05 + k * .03, .555), Vector3(-k * .12, .80, .52), Vector3(k * .1, .52, -.84), "open", .20)},
		"dHold": {"side": "R", "dur": 3.0, "w": func(q): return S(q / .10) * (1.0 - S((q - .60) / .10)), "pose": func(P, q, _s):
			var k := clampf(q / .6, 0, 1)
			F.call(P, Vector3(-.40, .13 + sin(q * 60) * .004, .50), Vector3(.05, .72, .68), Vector3(-.75, .42, -.48), "grip")
			var cu: Array = []
			for i in range(16):   # 手指一根一根鬆開
				cu.append(lerpf(Hands.CURL["grip"][i], Hands.CURL["open"][i], 1.0 if i < 12 and i / 3 >= 3 - int(k * 3.6) else k * .25))
			P.cur = cu},
		"dFlail": {"side": "RL", "dur": 3.0, "w": func(q): return S(q / .08), "pose": func(P, q, s):
			var k: float = g.call(s)
			var T: float = q * 3.0
			F.call(P, Vector3(k * (.20 + .10 * sin(T * 6.3 + k)), -.02 + .13 * sin(T * 7.7 + k * 1.7), .44 + .05 * sin(T * 5)), Vector3(-k * .2, .60 + .3 * sin(T * 7), .70), Vector3(k * .3, .55, -.75), "open", .22)},
		"dPull": {"side": "RL", "dur": 3.7, "w": func(q): return S(q / .09), "pose": func(P, _q, s):
			var k: float = g.call(s)
			F.call(P, ring.position + Vector3(k * .055, .055, -.085), Vector3(-k * .30, -.62, .72), Vector3(k * .25, .72, .62), "fist")
			P.pole = 1.0},
		"dHoldRing": {"side": "RL", "dur": 2.0, "w": func(_q): return 1.0, "pose": func(P, q, s):
			var k: float = g.call(s)
			var j := sin(q * 70 + k) * .005
			F.call(P, Vector3(k * .058 + j, -.225 + j, .30), Vector3(-k * .55, .30, .78), Vector3(k * .2, .90, -.35), "fist")
			P.pole = 1.0},
		"dWound": {"side": "R", "dur": 6.0, "w": func(q): return S((q - .02) / .06), "pose": func(P, q, _s):
			var T: float = q * 6.0
			var lk := Hands.bell(clampf((T - 1.5) / 1.9, 0, 1), .25, .72)
			F.call(P, Vector3(lerpf(-.015, -.085, lk), lerpf(-.330 + sin(T * 3.4) * .008, -.150, lk) - S((T - 4.7) / .9) * .22, lerpf(.165, .335, lk)), Vector3(lerpf(.93, .25, lk), lerpf(.10, .93, lk), lerpf(.35, .20, lk)), Vector3(lerpf(.05, .08, lk), lerpf(.30, .15, lk), lerpf(.95, .98, lk)), "relax" if lk > .5 else "claw", .08)
			P.pole = 1.1},
		"dReachDash": {"side": "L", "dur": 6.0, "w": func(q): return S((q - .08) / .10), "pose": func(P, q, _s):
			var T: float = q * 6.0
			var f := S((T - 3.6) / 1.1)
			var j := sin(T * 23) * .005 * (1 - f)
			F.call(P, Vector3(.17 + j, lerpf(-.27, -.62, f) + j, lerpf(.60, .34, f)), Vector3(-.10, lerpf(.10, -.55, f), .97), Vector3(.1, .98, .05), "relax", .1)},
		"dBrace": {"side": "RL", "dur": 4.0, "w": func(q): return S(q / .07), "pose": func(P, q, s):
			var k: float = g.call(s)
			var j := sin(q * 160 + k) * .004
			F.call(P, Vector3(k * .19 + j, -.30 + j, maxf(.30, .60 + nose.position.z * 1.02)), Vector3(-k * .10, .74, .60), Vector3(k * .05, .60, -.80), "open", .20)
			P.pole = 1.2},
		"dAdrift": {"side": "RL", "dur": 9.0, "w": func(_q): return 1.0, "pose": func(P, q, s):   # 甩出艙外：雙手張開在畫面兩側
			var k: float = g.call(s)
			var T: float = q * 9.0
			var f := exp(-T * .9)
			var o := 0.0 if s == "R" else 1.7
			F.call(P, Vector3(k * (.40 + .05 * sin(T * 1.3 + o)) + k * f * .05 * sin(T * 8 + o), -.24 + .05 * sin(T * .9 + o * 2) + f * .12 * sin(T * 7 + o), .40 + .03 * sin(T * 1.1 + o)), Vector3(k * .30, .42, .86), Vector3(-k * .25, .62, -.74), "open", .20)
			P.pole = 1.0},
		"dReach": {"side": "RL", "dur": 9.0, "w": func(_q): return 1.0, "pose": func(P, q, s):
			var k: float = g.call(s)
			var T: float = q * 9.0
			var a := S((T - .8) / 1.4) * (1 - S((T - 5.4) / 1.8)) * (1.0 if s == "R" else .55)
			F.call(P, Vector3(k * lerpf(.25, .10, a) + sin(T * 1.1 + k) * .02, lerpf(-.36, -.06, a) + sin(T * .8 + k * 2) * .02, lerpf(.36, .57, a)), Vector3(-k * lerpf(.35, .10, a), lerpf(-.05, .28, a), .94), Vector3(k * .2, .93, -.25), "open" if a > .3 else "relax", .14 * a)},
	})

# ───────────── 主流程 ─────────────
func pick(calm: bool) -> String:
	if force != "":
		return force
	if calm:   # 固定鏡頭的玩家只給不晃的兩種
		return ["face", "shrapnel"][randi() % 2]
	if bag.is_empty():
		bag = DUR.keys()
		bag.shuffle()
		if bag[-1] == last:
			bag.push_front(bag.pop_back())
	last = bag.pop_back()
	return last

func start() -> void:
	if on or b.pl["dead"]:
		return
	prepare()
	b.walk.end()
	on = true
	t = 0.0
	type = pick(c.pov.k + c.pov.shake_k < 0.05)
	side = 1.0 if randf() < .5 else -1.0
	spin = Vector3(R(-.5, .5), R(-.4, .4), R(.7, 1.3) * (1.0 if randf() < .5 else -1.0))
	out = false
	free = false
	boomed = false
	hush = 0.0
	done = {}
	coda = false
	fade = false
	dur = DUR[type]
	clear_wreck()
	vq.clear()
	c.hands.acts.clear()
	c.hands.max_speed = 3.6
	c.pov.look = Vector2.ZERO
	b.cam_shake = 1.4
	b.hurt_k = 1.0
	b.pl["boost"] = false
	if b.voice_player != null and b.game_mode != "script":
		b.voice_player.stop()
	snd("explosion_med", .9)
	call("_s_" + type)

func hit(k: String, at: float) -> bool:   # 時間軸上只觸發一次
	if t >= at and not done.has(k):
		done[k] = true
		return true
	return false
func jolt(k: float, f := "") -> void:
	b.cam_shake = maxf(b.cam_shake, k)
	c.pov.kick(Vector3(R(-.6, .6), R(-.4, .5), R(-.5, .1)) * k, Vector3(R(-.8, .8), R(-.8, .8), R(-1, 1)) * k)
	if f != "":
		snd(f, .9)
func wind(n: int, to: Vector3) -> void:
	for i in range(n):
		var p := Vector3(R(-.5, .5), R(-.7, .4), R(-.2, .7))
		c.nfx.emit(p, (to - p) * 2.2, Color(.5, .58, .68), R(.003, .010), .42)
func flame(p: Vector3, k: float) -> void:
	c.nfx.emit(p + Vector3(R(-.06, .06), 0, R(-.06, .06)), Vector3(R(-.2, .2), R(.7, 1.7) * k, R(-.3, .1)), Color(1.5 * k, R(.38, .66) * k, .07), R(.045, .10) * k, R(.28, .55), .6, 0, .9)
	if randf() < .3:
		c.nfx.emit(p, Vector3(R(-.5, .5), R(1, 2.6), R(-.5, .2)), Color(3, 1.4, .3), R(.003, .006), R(.4, .9), .5, 3)

## 由 _step_player 呼叫：戰機失控打轉，不接受操作
func step(dt: float) -> void:
	t += dt
	var P: Dictionary = b.pl
	var s = P["ship"]
	b.mouse_dx = 0.0
	b.mouse_dy = 0.0
	P["hull"] = maxf(1.0, P["hull"])
	P["shield"] = 0.0
	var calm := type == "shrapnel"
	P["w"] = (P["w"] as Vector3).lerp(spin, minf(1.0, dt * (.5 if calm else 1.6)))
	s.q = (s.q * Quaternion(Basis.from_euler(P["w"] * dt, EULER_ORDER_XYZ))).normalized()
	P["vel"] = (P["vel"] as Vector3) * (1.0 - dt * .12)
	s.pos += P["vel"] * dt
	s.vel = P["vel"]
	var quiet := calm or free
	b.cam_shake = maxf(b.cam_shake * exp(-dt * 5.0), .06 if quiet else .28)
	c.hands.hit = maxf(c.hands.hit, .12 if quiet else .5)
	if not quiet:
		if randf() < dt * 14.0:
			c.sparks(Vector3(R(-.5, .5), R(-.5, -.25), R(.5, .85)), 10, .9)
		if randf() < dt * 3.0:
			b.cam_shake = minf(1.5, b.cam_shake + .5)
			c.pov.kick(Vector3(R(-.4, .4), R(-.3, .3), R(-.3, .2)), Vector3(R(-.6, .6), R(-.6, .6), R(-1, 1)))
			snd("hit_hull", .8)
	call("_t_" + type, t, dt)
	for i in range(vq.size() - 1, -1, -1):
		if t >= float(vq[i][0]):
			_say(vq[i][1], vq[i][2])
			vq.remove_at(i)
	_bits_step(dt)
	shard_m.set_shader_parameter("sun", -c.key.basis.z * -1.0)
	_out_step(dt)
	if t >= dur and not free and not coda and type != "shrapnel":   # 在座艙裡被炸的：最後一聲爆炸把人拋出去，看著戰機散架
		coda = true
		dur = t + 3.2
		fl(0.0)
		vset("heat", 0.0)
		ring.visible = false
		fire_p.stop()
		snd("explosion_big")
		b.cam_shake = 1.5
		pilot_out("", Vector3(side * .8, .9, .3), 8.0, 3.0, 1.0, 1.0, Color("ffe2bd"))
		vset("crack", .5)
	if not fade and t > dur - .8 and (free or type == "shrapnel"):   # 順順淡到全黑，倒數的白字在黑幕上
		fade = true
		b.ui.set_veil(Color.BLACK, 1.0, .78)
	if t >= dur:
		finish()

func clear_wreck() -> void:
	if wreck != null and is_instance_valid(wreck):
		wreck.queue_free()
	wreck = null

## 第三人稱等沒有演出的陣亡：直接散架
func scatter(s, vel: Vector3, w: Vector3) -> void:
	clear_wreck()
	wreck = FighterWreck.spawn(b, s, vel, w, "", 1.0 if randf() < .5 else -1.0)

## 每幀（battle._process）：推進散架；陣亡黑幕期間仍繼續，重生後清掉
func wreck_step(dt: float) -> void:
	if wreck == null:
		return
	if not on and not b.pl["dead"]:
		clear_wreck()
		return
	wreck.eye = b.cam.global_position if free else Vector3.INF
	wreck.step(dt)

## 甩出艙外：主相機留在太空中翻滾、望著自己的戰機散架，近身相機只畫雙手
func pilot_out(plan: String, d: Vector3, dist: float, speed: float, tumble := 1.0, fl_a := .5, col := Color.WHITE, keep := false) -> void:
	if free:
		return
	var P: Dictionary = b.pl
	var s = P["ship"]
	free = true
	out = true
	t0 = t
	tum = tumble
	var dir: Vector3 = s.q * d.normalized()
	wp = b.cam.global_position + dir * dist
	wv = (P["vel"] as Vector3) + dir * speed
	lookp = s.pos
	if keep and wreck != null:
		for o in wreck.bodies:
			o.follow = Callable()
			o.g.visible = true
			for n in o.list:
				wreck.src[n]["n"].visible = true
	else:
		clear_wreck()
		wreck = FighterWreck.spawn(b, s, P["vel"], P["w"], plan, side)
	wreck.on_boom = func(k: float):
		b.cam_shake = maxf(b.cam_shake, minf(1.0, k * .07))
		snd("explosion_big" if k > 7.0 else "explosion_med", minf(1.0, .35 + k * .05))
		c.set_flash(Vector3(0, .1, 1), Color(1, .72, .45), minf(4.5, 1.0 + k * .4))
	s.hidden = true
	boomed = true
	c.hands.acts.clear()
	c.root.visible = false
	c.root.remove_child(c.hands_node)
	c.vp.add_child(c.hands_node)
	c.hands.act("dAdrift")
	(bits["glass"]["p"] as Array).clear()
	hush = 2.0
	spin *= .55
	b.ui.flash_veil(col, fl_a, .5)

func _out_step(dt: float) -> void:
	if not free:
		return
	wp += wv * dt
	lookp = (lookp + (b.pl["vel"] as Vector3) * dt).lerp(wreck.ctr if wreck != null else b.pl["ship"].pos, minf(1.0, dt * 3.0))
	if t - t0 < 2.0 and randf() < dt * 14.0:
		c.nfx.emit(Vector3(R(-.4, .4), R(-.3, .3), .9), Vector3(R(-.1, .1), R(-.1, .1), R(.3, .9)), Color(.5, .56, .62), R(.002, .006), 2.4)

## 機頭折斷時，真正的機鼻跟著座艙前半一起飛走
func _nose_wreck() -> void:
	var s = b.pl["ship"]
	clear_wreck()
	wreck = FighterWreck.spawn(b, s, b.pl["vel"], b.pl["w"], "waist", side)
	var e: Array = wreck.ev.pop_front()
	var front: Array = e[1]
	wreck._split(wreck.bodies[0], [front], 0.0, 0.0)
	wreck.held = wreck.ev
	wreck.ev = []
	var a := c.anchor()
	var lift := Vector3(0, .75, 1.6) if s.kind == "fgt" else Vector3(0, .1, .25)
	for o in wreck.bodies:
		var is_f: bool = o.list.has(front[0])
		o.g.visible = is_f
		if is_f and o.list.has("canF"):
			wreck.src["canF"]["n"].visible = false
		o.follow = func(q):
			var nt := nose.transform if is_f else Transform3D.IDENTITY
			q.q = (Quaternion(s.q) * nt.basis.get_rotation_quaternion()).normalized()
			q.pos = s.pos + s.q * (nt * (q.com - a + (lift if is_f else Vector3.ZERO)) + a)
			q.v = (b.pl["vel"] as Vector3) + (s.q * Vector3(0, 0, 2.2) if is_f else Vector3.ZERO)
			q.w = s.q * (b.pl["w"] as Vector3)

func _plates(v: bool) -> void:
	for m in plates_:
		(m as Node3D).visible = v

func finish() -> void:
	if not on:
		return
	var bm := boomed
	var fd := fade
	var keep := wreck
	wreck = null
	_clean()
	wreck = keep
	if not fd:
		b.ui.set_veil(Color.BLACK, 1.0, .35)
	b.ui.resp_black = true
	b._player_die(bm)
	b.pl["respawn"] = 3.0

func cancel() -> void:
	if on:
		if fade:
			b.ui.set_veil(Color.BLACK, 0.0, .2)
		_clean()

func _clean() -> void:
	on = false
	if free:
		c.vp.remove_child(c.hands_node)
		c.root.add_child(c.hands_node)
	free = false
	out = false
	hush = 0.0
	clear_wreck()
	breach(0.0)
	nose.transform = Transform3D.IDENTITY
	_plates(true)
	nose_ring.visible = false
	ring.visible = false
	ring_c.scale.y = 1.0
	ring_c.position.y = -.558
	fl(0.0)
	for k in bits:
		(bits[k]["p"] as Array).clear()
		(bits[k]["mm"] as MultiMesh).visible_instance_count = 0
	for k in ["heat", "frost", "crack", "dark_k", "soft"]:
		vm.set_shader_parameter(k, 0.0)
	visor.visible = false
	bbc.visible = false
	fire_p.stop()
	vq.clear()
	for p in vp:
		var tw := c.create_tween()
		tw.tween_property(p, "volume_db", -50.0, .25)
		tw.tween_callback(p.stop)
	(c.glass_meshes[0] as Node3D).visible = true
	c.root.visible = true
	c.crack_t = 0.0
	c.fire_boost = 0.0
	c.hands.acts.clear()
	c.hands.max_speed = 0.0
	c.pov.look = Vector2.ZERO
	c.pov.roll = 0.0
	c.pov.ext = Vector3.ZERO
	c.pov.rumble = 0.0
	b.pl["ship"].hidden = false

## 主相機：離開機體之後的兩種視角。回傳 false＝沿用座艙視角
func camera(cam: Camera3D) -> bool:
	if free:
		var u := t - t0
		var up := Vector3.UP.rotated(Vector3(.3, .2, 1).normalized(), u * .13)
		var w := maxf(0.0, 1.0 - u / .75) * tum
		var k: float = minf(1.0, b.cam_shake) * c.pov.shake_k * .02
		cam.global_transform = Transform3D(Basis.looking_at(lookp - wp, up) * Basis.from_euler(Vector3(sin(u * .6) * .05 + w * w * 1.9 + Pov.noise(t * 23.0, 3) * k, sin(u * .43) * .07 + w * w * .9 * side + Pov.noise(t * 21.0, 5) * k, w * w * 1.6), EULER_ORDER_XYZ), wp)
		return true
	return false

# ───────────── 十條時間軸 ─────────────
func lk(p: float, k: float) -> void:
	c.pov.look.y = lerpf(c.pov.look.y, p, minf(1.0, k))

func _s_face() -> void:
	c.hands.act("dieFace")
	c.hands.act("dieFaceL")
	pv("gasp", 1.1, .05)
	pv("panic", .95, .7)
func _t_face(_q: float, dt: float) -> void:
	lk(.04, dt * 3.0)
	if hit("c", 1.2):
		c.crack_t = .8
		snd("glass_crack")
func _s_both() -> void:
	c.hands.act("dieBoth")
	pv("gasp", 1.1, .05)
	pv("panic", .95, .7)
func _t_both(_q: float, dt: float) -> void:
	lk(-.05, dt * 3.0)
	if hit("c", 1.2):
		c.crack_t = .8
		snd("glass_crack")

func _s_breach() -> void:
	c.hands.act("dieBreach", 1.15)
	pv("gasp", 1.1, .05)
	pv("strain", 1.1, .8)
func _t_breach(q: float, _dt: float) -> void:
	var g := side
	if hit("a", .35):
		breach(g)
		c.crack_t = 1.0
		b.hurt_k = 1.0
		b.cam_shake = 1.6
		c.pov.rumble = 1.4
		c.pov.kick(Vector3(-g * .9, .1, -.2), Vector3(.2, -g * 1.6, g * 1.4))
		c.sparks(Vector3(g * .5, -.2, .25), 90, 2.6, Vector3(-g * 1.2, 0, 0))
		snd("explosion_big")
		snd("decomp")
		hush = 1.0
	if q > .35:
		wind(5, Vector3(g * .52, -.24, .22))
		torn_m.set_shader_parameter("heat", exp(-(q - .35) * .7))
	var k := clampf((q - 1.0) / 1.15, 0, 1)
	var e := k * k * (1.6 - .6 * k)
	c.pov.ext = Vector3(g * 1.35 * e, -.12 * sin(e * 3) + .12 * e, .10 * e)
	c.pov.look = Vector2(g * S((q - .4) / 1.1) * (1.15 + e * .2) - g * S((q - 2.05) / .7) * 2.6, .12 * sin(q * 3))
	c.pov.roll = g * e * 1.2
	if q > 2.05 and not free:   # 已在艙外：望著自己的戰機從破口那一側散開
		pilot_out("wing", Vector3(g, .35, .4), 7.0, 3.0)

func _s_fire() -> void:
	c.hands.act("dBeat", 1.08)
	snd("explosion_small", .8)
	pv("gasp", 1.0, .05)
	pv("panic", 1.1, .8)
	fire_p.play()
func _t_fire(q: float, dt: float) -> void:
	var k := clampf(q / 2.9, 0, 1)
	fl(.12 + k * 1.05)
	fire_p.volume_db = linear_to_db(.25 + k * .75)
	var n := dt * (30.0 + k * 70.0)
	while n > 0.0:
		if randf() < n:
			var h := randf()
			flame(Vector3(R(-.5, .5) if h < .5 else (1.0 if h < .75 else -1.0) * R(.3, .55), lerpf(-.85, -.42, k * randf()), lerpf(.72, .05, pow(randf(), 1.2 - k * .7))), .7 + k * .55)
		n -= 1.0
	if k > .35:
		for s in ["R", "L"]:
			if randf() < dt * 60.0 * k:
				flame(c.hands.side[s].pos + Vector3(0, 0, .06), .55)
	lk(.42 if q < 2.5 else .05, dt * 5.0)
	c.pov.look.x = sin(q * 5.2) * .20 * (1.0 - clampf((q - 2.4) / .5, 0, 1))
	c.fire_boost = (1.0 + 3.2 * k) * R(.7, 1.1)
	vset("heat", pow(k, 1.6) * (.75 + .2 * sin(q * 27)) + ((q - 3.6) * .8 if q > 3.6 else 0.0))
	if hit("a", 1.6):
		c.crack_t = .7
		snd("glass_crack")
		jolt(.7, "explosion_small")
	if hit("b", 3.0):
		jolt(1.0, "explosion_med")

func _s_canopy() -> void:
	c.hands.act("dPress")
	c.crack_t = .30
	snd("glass_crack")
	pv("gasp", 1.1, .1)
	pv("panic", .8, .85)
func _t_canopy(q: float, dt: float) -> void:
	const T1 := 1.85
	const O := 4.05
	if q < T1:
		c.crack_t = .30 if q < .55 else (.52 if q < 1.05 else (.74 if q < 1.5 else 1.0))
		if hit("a", .55):
			snd("glass_crack", .9)
			jolt(.35)
		if hit("b", 1.05):
			snd("glass_crack")
			snd("creak", .9)
			jolt(.45)
		if hit("c", 1.5):
			snd("glass_crack", 1.1)
		lk(-.10, dt * 6.0)
		return
	if hit("d", T1):
		c.hands.acts.clear()
		shatter(4.5, 150)
		jolt(1.6, "explosion_med")
		snd("glass_crack", 1.2)
		snd("decomp", 1.1)
		hush = 1.0
		b.hurt_k = .8
		c.hands.act("dHold")
		c.hands.act("dFlail", .9)
		pv("strain", 1.15, .1)
	if q > O:
		if not free:
			pilot_out("peel", Vector3(side * .6, 1, .1), 7.0, 3.0, 1.0, .5, Color("ffe9d0"))
		return
	wind(7, Vector3(0, .3, 1.4))
	var k := clampf((q - T1) / .5, 0, 1)
	var sl := clampf((q - T1 - 1.75) / .5, 0, 1)
	var e := sl * sl
	c.pov.ext = Vector3(-.05 * k * (1 - sl), .10 * k + .55 * e, .10 * k + 1.5 * e)
	lk(-.22 + .06 * sin(q * 17) if q < T1 + 1.7 else .5, dt * 7.0)
	c.pov.look.x = lerpf(c.pov.look.x, -.42 if q < T1 + 1.7 else 0.0, minf(1.0, dt * 6.0))
	c.pov.roll = .12 * sin(q * 13) * k + sl * .8
	b.cam_shake = maxf(b.cam_shake, .7)

func _s_eject() -> void:
	ring.visible = true
	ring.position = Vector3(0, -.40, .30)
	c.hands.act("dPull")
	snd("klaxon", .7)
	pv("gasp", 1.0, .05)
	pv("pull", 1.15, .7)
func _t_eject(q: float, dt: float) -> void:
	var y := 0.0
	var i := 0
	for a in [.75, 1.75, 2.75]:
		var u: float = q - a
		if u > 0.0 and u < .55:
			y = maxf(y, sin(u / .55 * PI) * (.035 + i * .012))
		if hit("p%d" % i, a + .08):
			snd("clamp", .8 + i * .15)
			c.pov.kick(Vector3(0, .35 + i * .15, -.15), Vector3(-.35, 0, R(-.3, .3)))
		i += 1
	if q < 3.35:
		ring.position.y = -.40 + y
		lk(.58, dt * 6.0)
	else:   # 整個拉環被扯斷，握在手裡
		if hit("x", 3.35):
			snd("clamp", 1.1)
			snd("creak", .8)
			c.hands.acts.clear()
			c.hands.act("dHoldRing", 1.1)
			jolt(.6)
			pv("gasp", 1.1, .15)
			pv("panic", 1.2, 1.0)
			ring_c.scale.y = .10
			ring_c.position.y = -.108
		ring.position = Vector3(0, -.175 + sin(q * 40) * .003, .385)
		lk(.30, dt * 6.0)
	if randf() < dt * 9.0:
		b.sfx_play("steam", null, -8.0, 0.4)
	var k := clampf((q - 2.2) / 3.0, 0, 1)
	fl(.15 + k * .85 if k > 0.0 else 0.0)
	for j in range(4):
		if randf() < dt * 60.0 * k:
			flame(Vector3(R(-.6, .6), R(-.9, -.5), R(-.1, .3)), .9)
	c.fire_boost = k * 2.2 * R(.7, 1.1)
	vset("heat", k * k * .8)
	if hit("z", 4.2):
		jolt(1.3, "explosion_med")
		c.crack_t = 1.0

func _s_shrapnel() -> void:
	jolt(1.1)
	c.crack_t = .85
	snd("glass_crack", 1.1)
	snd("hit_hull")
	c.hands.act("dWound", 1.2)
	c.hands.act("dReachDash", 1.15)
	pv("gasp", 1.2, .02)
	pv("choke", 1.1, 1.0)
	pv("last", 1.0, 5.9)
	vset("crack", .9)
	for i in range(34):
		bit("glass", Vector3(R(-.2, .2), R(-.05, .25), R(.5, .7)), Vector3(R(-.5, .5), R(-.2, .4), -R(.4, 1.8)), R(.004, .014))
	for a in [1.5, 2.55, 3.7, 5.0]:
		pv("fx_heart", .9 - a * .08, a)
func _t_shrapnel(q: float, dt: float) -> void:
	vset("soft", S((q - .4) / 1.2) * .8)
	if q > .12 and q < 4.6 and randf() < dt * 15.0:
		bit("blood", Vector3(R(-.06, .05), R(-.32, -.24), R(.17, .22)), Vector3(R(-.10, .10), R(.02, .16), R(.04, .20)), R(.0025, .0085))
	lk(.52 if q < 1.3 else (.24 if q < 3.6 else lerpf(.30, .62, clampf((q - 3.6) / 2.6, 0, 1))), dt * 2.6)
	c.pov.look.y += sin(q * 3.4) * .02 * dt
	var k := S((q - 3.0) / 3.0)
	c.pov.roll = -.20 * S((q - 3.0) / 3.4)
	c.pov.ext = Vector3(0, -.06 * k, .05 * k)
	var d := clampf((q - 2.0) / 4.4, 0, 1)
	dark(d * d * 1.12 + .08 * maxf(0.0, sin(q * 5.4)) * (1 - d) + (.16 if q > .1 else 0.0), 1.0 - d * .95, 46.0 * (1 - d))

func _s_nose() -> void:
	jolt(.8, "creak")
	snd("creak", 1.1)
	pv("gasp", 1.1, .15)
	c.crack_t = .6
func _t_nose(q: float, dt: float) -> void:
	const T1 := .95
	if q < T1:
		nose.position = Vector3(R(-1, 1) * .006 * q, R(-1, 1) * .006 * q, .03 * q * q)
		nose.rotation.x = .025 * q * q
		if randf() < dt * 30.0:
			c.sparks(Vector3(R(-.6, .6), R(-.9, .4), .36), 9, 1.2)
		return
	if hit("a", T1):
		nose_ring.visible = true
		_nose_wreck()
		_plates(false)
		c.hands.acts.clear()
		c.hands.act("dFlail", 1.6)
		snd("explosion_big")
		snd("decomp", 1.2)
		hush = 1.0
		jolt(1.6)
		b.hurt_k = .9
		shatter(3.0, 90)
		for i in range(12):
			var a := randf() * TAU
			c.sparks(Vector3(cos(a) * .6, -.27 + sin(a) * .7, .36), 16, 2.0, Vector3(0, 0, 1.5))
		pv("gasp", 1.2, .05)
		pv("panic", 1.15, .9)
	var u := q - T1
	if u > 2.6:
		if not free:
			jolt(1.4, "explosion_big")
			for e in wreck.held:
				wreck.ev.append([float(e[0]) + wreck.t - .45, e[1], e[2], e[3]])
			wreck.held = []
			pilot_out("waist", Vector3(side * .9, .75, -.35), 7.0, 3.0, 1.0, .9, Color("ffe2bd"), true)
		return
	nose.position = Vector3(side * .10 * u * u, -.05 * u - .055 * u * u, .30 * u + .34 * u * u)
	nose.rotation = Vector3(.13 * u + .03 * u * u, side * -.055 * u * u, side * .17 * u)
	torn_m.set_shader_parameter("heat", exp(-u * .35))
	wind(6, Vector3(0, -.1, 1.6))
	if randf() < dt * 12.0:
		var a := randf() * TAU
		c.sparks(Vector3(cos(a) * .6, -.27 + sin(a) * .7, .36), 10, 1.0)
	c.pov.ext = Vector3(0, .02 * sin(q * 11), .07 * S(u / 1.2))
	lk(.06 if u < 1.6 else (.38 if u < 2.7 else .06), dt * 4.0)
	c.pov.look.x = lerpf(c.pov.look.x, side * .15 if u > 2.3 else 0.0, minf(1.0, dt * 3.0))
	b.cam_shake = maxf(b.cam_shake, .45)

func _s_crush() -> void:
	c.hands.act("dBrace", 1.15)
	jolt(1.3, "explosion_med")
	snd("creak", 1.1)
	pv("gasp", 1.2, .05)
	pv("strain", 1.15, .8)
	c.crack_t = .5
func _t_crush(q: float, dt: float) -> void:
	var z := S(q / .35) * .15 + S((q - 1.15) / .3) * .13 + S((q - 2.2) / 2.1) * .20
	var j := sin(q * 71) * .002
	nose.position = Vector3(j, z * .42 + j, -z)
	nose.rotation = Vector3(-z * .70, side * z * .25, side * z * .35)
	if hit("a", 1.15):
		jolt(1.2, "hit_hull")
		snd("creak", 1.2)
		snd("glass_crack")
		c.crack_t = .8
	if hit("b", 2.2):
		snd("creak", 1.2)
		jolt(.8)
	if hit("c", 3.3):
		shatter(-1.6, 110)
		snd("glass_crack", 1.2)
		jolt(1.3, "explosion_med")
		b.hurt_k = 1.0
	if randf() < dt * 22.0:
		c.sparks(Vector3(R(-.55, .55), R(-.5, -.1), .62 - z), 9, 1.1)
	c.pov.ext = Vector3(0, .1 * z, -minf(.06, z * .15))
	lk(.20, dt * 5.0)
	c.pov.look.x = .10 * sin(q * 8) * clampf(q - 1.0, 0, 1)
	b.cam_shake = maxf(b.cam_shake, .35)
	var d := clampf((q - 2.4) / 2.1, 0, 1)
	dark(d * .8, 1.0 - d * .7, 70.0)

func _s_drift() -> void:
	breach(side)
	torn_m.set_shader_parameter("heat", 1.0)
	jolt(1.6, "explosion_big")
	snd("decomp", 1.2)
	c.hands.act("dieBreach")
	pv("gasp", 1.25, .03)
func _t_drift(q: float, _dt: float) -> void:
	const O := 1.15
	if q < O:
		var k := clampf((q - .25) / .9, 0, 1)
		c.pov.ext = Vector3(side * 1.5 * k * k, .1 * k, .1 * k)
		c.pov.look.x = side * S(q / .7) * 1.1
		c.pov.roll = side * k * k
		wind(8, Vector3(side * .8, -.24, .22))
		return
	if hit("a", O):
		pilot_out("drift", Vector3(side, .35, -.25), 8.0, 4.0, 1.2)
		for p in vp:
			p.stop()
		pv("drift", 1.25, .9)
		vset("crack", .55)
	var u := q - O
	if hit("b", O + 3.5):
		pv("gasp", .9, .15)
		pv("drift", .95, 1.5)
		pv("last", 1.1, 3.75)
	for a in [1.6, 3.0, 4.6, 6.4]:
		if hit("h%.1f" % a, O + a):
			pv("fx_heart", .85 - a * .06)
	vset("frost", S((u - .8) / 6.0))
	var d := clampf((u - 5.0) / 3.0, 0, 1)
	dark(d * 1.15, 1.0 - d * .9)
