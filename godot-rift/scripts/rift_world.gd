class_name RiftWorld
extends Node3D
## 裂谷場景：地形、岩石、工事、屍骸、天空、光與煙塵（資料由 tools-src/rift/ 產生）
const X0 := -384.0
const Z0 := -672.0
const W := 768
const L := 1536
var hf := PackedFloat32Array()      # 高度（公尺），[z * W + x]
var block: Array = []               # 障礙物 [x, z, 半徑]
var models := {}
var pals: Array = []
var scales := {}
var terrain: ShaderMaterial
var sky: ShaderMaterial
var env: Environment
var sun: DirectionalLight3D
var detail: Texture2D
var bug_mat: ShaderMaterial
var bugs := {}
var quality := 1
var level := "plains"
var J: Dictionary = {}
var forest := false
var scat: Array = []
var mask: Image
var fogs: Array = []

static func _img(p: String) -> Image:
	var im := Image.new()
	im.load_png_from_buffer(FileAccess.get_file_as_bytes(p))
	return im

func build(q: int) -> void:
	quality = q
	forest = level == "forest"
	var dir := "res://data/forest/" if forest else "res://data/rift/"
	J = JSON.parse_string(FileAccess.get_file_as_string(dir + "place.json"))
	if forest:
		start = _v(J["start"])
		dust_c = Color(.16, .19, .20)
		exit_at = _v(J["exit"])
		zlo = float(J["zlo"])
		spots = (J["spots"] as Array).map(_v)
	detail = RiftKit.mip("res://assets/tex/detail.png")
	models = RiftKit.load_models("res://data/rift/rift.bin")
	pals = RiftKit.PALS.duplicate(true)
	scales = JSON.parse_string(FileAccess.get_file_as_string("res://data/rift/rift_scale.json"))
	bugs = RiftKit.load_models()
	bug_mat = RiftKit.material()
	var hi := _img(dir + "height.dat").get_data()
	hf.resize(W * L)
	for i in range(W * L):
		hf[i] = (hi[i * 3] * 256 + hi[i * 3 + 1]) / 65535.0 * 260.0 - 48.0
	_terrain(dir)
	far_ground()
	_occluder()
	if forest:
		_veg()
	_props()
	if scape:
		RiftScape.blocks(self)
		RiftLand.blocks(self)
	if forest:
		_light_forest()
	else:
		_light()
	_scatter()

var start := Vector3(4, 0, 690)        # 平原戰：出生點、目標候選位置、撤離點、活動範圍下緣
var spots := [Vector3(-170, 0, 560), Vector3(150, 0, 540), Vector3(-20, 0, 440), Vector3(-190, 0, 360), Vector3(180, 0, 350), Vector3(10, 0, 300)]
var exit_at := Vector3(70, 0, 660)
var dust_c := Color(.34, .24, .19)
var lands: Array = []                    # 大型景物 [名稱, 位置, 轉角, 縮放]（rift_land.gd）
var stones: Array = []                   # 貼地石堆、落石
var fars: Array = []                     # 遠景剪影，不擋路
var scape := true                       # 平原戰／森林戰：挖彈坑、壕溝，擺殘骸（劇情任務不要）
var zlo := 230.0
func _mi(par: Node3D, m: Mesh, mat: Material, p := Vector3.ZERO, r := Vector3.ZERO, s := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = p
	mi.rotation = r
	mi.scale = s
	par.add_child(mi)
	return mi
func _std(c: Color, rough := .7, met := 0.0, em := Color.BLACK, ek := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = met
	if ek > 0.0:
		m.emission_enabled = true
		m.emission = em
		m.emission_energy_multiplier = ek
	return m
func _model(par: Node3D, n: String, p := Vector3.ZERO, r := Vector3.ZERO, s := 1.0) -> void:
	_mi(par, models[n][0], prop_mat(0.0), p, r, Vector3.ONE * s * float(scales.get(n, 1.0)))
func make_nest() -> Node3D:   # 卵巢：肉質土丘＋發光卵囊
	var n := Node3D.new()
	var sp := SphereMesh.new()
	sp.radial_segments = 24
	sp.rings = 12
	_mi(n, sp, _std(Color(.10, .035, .045), .35), Vector3(0, .2, 0), Vector3.ZERO, Vector3(5.2, 3.8, 5.2))
	var egg := _std(Color(.35, .06, .05), .18, 0.0, Color(1, .22, .06), 1.6)
	for i in range(11):
		var a := i * 2.4
		var q := sqrt(i / 11.0)
		_mi(n, sp, egg, Vector3(cos(a) * 2.1 * q, 2.0 - 1.5 * q * q, sin(a) * 2.1 * q), Vector3(cos(a) * .3, 0, sin(a) * .3), Vector3(.8, 1.15, .8) * randf_range(.75, 1.2))
	return n
func make_beacon() -> Node3D:
	var n := Node3D.new()
	_model(n, "pylon")
	var o := OmniLight3D.new()
	o.light_color = Color(.3, .9, 1)
	o.light_energy = 4.0
	o.omni_range = 26.0
	o.position.y = 5.0
	n.add_child(o)
	var rng := TorusMesh.new()   # 守備範圍
	rng.inner_radius = 14.7
	rng.outer_radius = 15.0
	_mi(n, rng, _std(Color.BLACK, 1.0, 0.0, Color(.2, .8, 1), 2.0), Vector3(0, .5, 0))
	return n
func make_wreck() -> Node3D:
	var n := Node3D.new()
	_model(n, "ruin", Vector3.ZERO, Vector3(.1, .4, .2), 1.5)
	_model(n, "girder", Vector3(1.6, 0, 1.0), Vector3(.3, 1.2, .1), 1.3)
	var o := OmniLight3D.new()
	o.light_color = Color(1, .7, .25)
	o.light_energy = 4.0
	o.omni_range = 16.0
	o.position.y = 2.6
	n.add_child(o)
	return n
func make_pod() -> Node3D:
	var n := Node3D.new()
	var c := CylinderMesh.new()
	c.top_radius = .55
	c.bottom_radius = .8
	c.height = 2.4
	c.radial_segments = 8
	_mi(n, c, _std(Color(.20, .22, .23), .45, .7), Vector3(0, 1.0, 0), Vector3(.1, 0, .06))
	var b := BoxMesh.new()
	b.size = Vector3(.12, 1.2, 1.3)
	_mi(n, b, _std(Color.BLACK, .5, 0.0, Color(.2, 1, .7), 3.0), Vector3(0, 1.3, 0))
	return n
func make_turret() -> Node3D:
	var n := Node3D.new()
	var mt := _std(Color(.22, .22, .21), .45, .75)
	var c := CylinderMesh.new()
	c.top_radius = .28
	c.bottom_radius = .75
	c.height = 1.3
	c.radial_segments = 6
	_mi(n, c, mt, Vector3(0, .65, 0))
	var gun := Node3D.new()
	gun.name = "gun"
	gun.position.y = 1.7
	n.add_child(gun)
	var b := BoxMesh.new()
	b.size = Vector3(.62, .5, .9)
	_mi(gun, b, mt)
	for sx in [-.17, .17]:
		var t := CylinderMesh.new()
		t.top_radius = .06
		t.bottom_radius = .08
		t.height = 1.3
		_mi(gun, t, _std(Color(.08, .08, .08), .4, .9), Vector3(sx, .02, -.95), Vector3(PI / 2, 0, 0))
	return n
func make_ship() -> Node3D:   # 撤離運輸艦
	var n := Node3D.new()
	var mt := _std(Color(.26, .27, .28), .42, .7)
	for q in [[Vector3(4.6, 2.8, 12.0), Vector3(0, 3.2, 0)], [Vector3(3.2, 1.6, 4.0), Vector3(0, 3.4, -7.4)], [Vector3(13.0, .5, 3.4), Vector3(0, 4.6, 1.6)], [Vector3(.5, 3.0, 2.6), Vector3(2.0, 5.8, 5.0)], [Vector3(.5, 3.0, 2.6), Vector3(-2.0, 5.8, 5.0)], [Vector3(3.6, .3, 4.0), Vector3(0, 1.0, 7.4)]]:
		var b := BoxMesh.new()
		b.size = q[0]
		_mi(n, b, mt, q[1])
	for sx in [-1, 1]:
		for z in [-2.0, 4.6]:
			var c := CylinderMesh.new()
			c.top_radius = 1.0
			c.bottom_radius = 1.2
			c.height = 1.8
			_mi(n, c, mt, Vector3(5.2 * sx, 3.9, z))
	var o := OmniLight3D.new()
	o.light_color = Color(.4, 1, .8)
	o.light_energy = 6.0
	o.omni_range = 30.0
	n.add_child(o)
	return n

func phys() -> PackedFloat32Array:   # 給碰撞用的高度：水深超過 0.85 公尺的地方墊起來，涉水而不會走到湖底
	if not forest:
		return hf
	var o := hf.duplicate()
	var lo := float(J["water"]) - .85
	for i in range(o.size()):
		o[i] = maxf(o[i], lo)
	return o
func height(x: float, z: float) -> float:
	var u := clampf(x - X0 - .5, 0.0, W - 1.001)
	var v := clampf(z - Z0 - .5, 0.0, L - 1.001)
	var i := int(u)
	var j := int(v)
	var f := u - i
	var g := v - j
	var k := j * W + i
	return lerpf(lerpf(hf[k], hf[k + 1], f), lerpf(hf[k + W], hf[k + W + 1], f), g)

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
func lava(x: float, z: float) -> bool:   # 裂縫底
	if forest:
		return false
	return mask.get_pixel(clampi(int(x - X0), 0, W - 1), clampi(int(z - Z0), 0, L - 1)).g > .72

func normal(x: float, z: float, e := 1.0) -> Vector3:
	return Vector3(height(x - e, z) - height(x + e, z), 2.0 * e, height(x, z - e) - height(x, z + e)).normalized()

func _grid(size: float, step: float, skirt: float) -> ArrayMesh:   # 平面格＋往下垂的裙邊（遮住不同細節之間的縫）
	var n := int(size / step)
	var P := PackedVector3Array()
	var I := PackedInt32Array()
	for j in range(-1, n + 2):
		for i in range(-1, n + 2):
			var e := i < 0 or j < 0 or i > n or j > n
			P.append(Vector3(clampi(i, 0, n) * step, -skirt if e else 0.0, clampi(j, 0, n) * step))
	var w := n + 3
	for j in range(n + 2):
		for i in range(n + 2):
			var a := j * w + i
			I.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = P
	arr[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _terrain(dir: String) -> void:
	terrain = ShaderMaterial.new()
	terrain.shader = load("res://shaders/rift_terrain.gdshader")
	var mk := _img(dir + "mask.dat")
	if scape and not forest:
		RiftScape.carve(self, mk)
	if scape:
		RiftLand.plan(self)
	var im := Image.create_from_data(W, L, false, Image.FORMAT_RF, hf.to_byte_array())
	terrain.set_shader_parameter("height_tex", ImageTexture.create_from_image(im))
	mask = mk.duplicate()
	mk.generate_mipmaps()
	terrain.set_shader_parameter("mask_tex", ImageTexture.create_from_image(mk))
	RiftKit.bind(terrain)
	if scape and not forest:
		terrain.set_shader_parameter("strata_k", 1.0)
	if forest:
		for q in [["lay", Vector4(3, 1, 9, 3)], ["t_ground", Vector3(.16, .22, .24)], ["t_rock", Vector3(.15, .18, .24)], ["t_rub", Vector3(.20, .24, .30)], ["t_alt", Vector3(.05, .19, .11)], ["sat", Vector4(.35, .4, .5, .35)], ["lava_k", 0.0], ["wet", .6], ["alt_k", 1.5]]:
			terrain.set_shader_parameter(q[0], q[1])
	var S := 64.0
	var g := [_grid(S, 1.0, 2.0), _grid(S, 2.0, 4.0), _grid(S, 4.0, 8.0)]
	var rg := [[0.0, 110.0], [110.0, 260.0], [260.0, 0.0]]
	for j in range(int(L / S)):
		for i in range(int(W / S)):
			var o := Vector3(X0 + i * S, 0, Z0 + j * S)
			var lo := 1e9
			var hi := -1e9
			for b in range(0, 65, 8):
				for a in range(0, 65, 8):
					var h := height(o.x + a, o.z + b)
					lo = minf(lo, h)
					hi = maxf(hi, h)
			for k in range(3):
				var mi := MeshInstance3D.new()
				mi.mesh = g[k]
				mi.material_override = terrain
				mi.position = o
				mi.custom_aabb = AABB(Vector3(0, lo - 26, 0), Vector3(S, hi - lo + 40, S))
				mi.visibility_range_begin = rg[k][0]
				mi.visibility_range_end = rg[k][1]
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if k < 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mi)

func _occluder() -> void:   # 遮擋剔除（R26）：粗地形（取低值，寧可少擋不可誤擋）給引擎，山後面的地塊與物件不畫
	var st := 16.0
	var nx := int(W / st)
	var nz := int(L / st)
	var V := PackedVector3Array()
	var I := PackedInt32Array()
	for j in range(nz + 1):
		for i in range(nx + 1):
			var x := X0 + i * st
			var z := Z0 + j * st
			var lo := 1e9
			for b in range(-16, 17, 8):
				for a in range(-16, 17, 8):
					lo = minf(lo, height(clampf(x + a, X0, X0 + W), clampf(z + b, Z0, Z0 + L)))
			V.append(Vector3(x, lo - 1.5, z))
	for j in range(nz):
		for i in range(nx):
			var a := j * (nx + 1) + i
			I.append_array([a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1])
	var oc := ArrayOccluder3D.new()
	oc.set_arrays(V, I)
	var oi := OccluderInstance3D.new()
	oi.occluder = oc
	add_child(oi)
func far_ground() -> void:   # 地圖外的大地：空降時從高空看才不會看到邊界
	var mi := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(16000, 16000)
	mi.mesh = p
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(.012, .022, .035) if forest else Color(.16, .105, .080)
	m.roughness = 1.0
	var nt := NoiseTexture2D.new()
	nt.seamless = true
	nt.noise = FastNoiseLite.new()
	(nt.noise as FastNoiseLite).frequency = .012
	m.albedo_texture = nt
	m.uv1_scale = Vector3(14, 14, 1)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = -30.0
	add_child(mi)

func sky_dir() -> Vector3:   # 天空最亮的方向：剪影鏡頭對著它拍
	return Vector3(.5, .6, -.55).normalized() if forest else Vector3(0, .16, -1).normalized()
func prop_mat(custom := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/rift_prop.gdshader")
	var p := PackedVector3Array()
	for k in pals:
		for c in k:
			p.append(Vector3(c[0], c[1], c[2]))
	m.set_shader_parameter("pal", p)
	RiftKit.bind(m)
	m.set_shader_parameter("use_custom", custom)
	if forest:
		m.set_shader_parameter("dust", Vector3(.05, .075, .07))
		m.set_shader_parameter("t_rock", Vector3(.15, .18, .24))
		m.set_shader_parameter("moss", 1.0)
	return m

# 散落物依 96 公尺區塊分組（R51）：近的用細模＋陰影，遠的換低模不投影；以前整張地圖一大批，永遠畫滿、還乘上四層陰影
func _cells(near: Mesh, far_: Mesh, mat: Material, xf: Array, cu: Array, mid: float, end: float) -> void:
	var G := {}
	for i in range(xf.size()):
		var o: Vector3 = (xf[i] as Transform3D).origin
		var e: Array = G.get_or_add(Vector2i(floori(o.x / 96.0), floori(o.z / 96.0)), [[], []])
		e[0].append(xf[i])
		e[1].append(cu[i])
	for k in G:
		_multi(near, mat, G[k][0], G[k][1], mid)
		if far_ != null:
			_multi(far_, mat, G[k][0], G[k][1], end, mid)
func _multi(mesh: Mesh, mat: Material, xf: Array, cu: Array, far := 0.0, near := 0.0) -> MultiMesh:
	if xf.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in range(xf.size()):
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_custom_data(i, cu[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.visibility_range_end = far
	mi.visibility_range_begin = near
	if near > 0.0:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm

var vg: RiftVGeo
var breaks: Array = []         # 可打垮的工事 [種類, 位置, MultiMesh, 格, 編號, 變換, 外觀參數]
func _props() -> void:
	block = J["block"]
	var mat := prop_mat()
	# 依模型與 128 公尺區塊分組，視野外整組不畫
	var G := {}
	var R := {}
	var hi := RenderingServer.get_rendering_device() != null and not "--no-vg" in OS.get_cmdline_user_args()
	for q in J["place"]:
		if veg.has(q[0]):
			continue
		if hi and (str(q[0]).begins_with("rock") or q[0] == "spire"):   # 岩石走虛擬幾何
			(R.get_or_add(q[0], []) as Array).append(Transform3D(Basis.from_euler(Vector3(q[5], q[4], q[6])).scaled(Vector3.ONE * float(q[7])), Vector3(q[1], height(q[1], q[2]) - float(q[3]), q[2])))
			continue
		var k := "%s|%d|%d" % [q[0], floori(float(q[1]) / 128.0), floori(float(q[2]) / 128.0)]
		var s: float = float(q[7]) * float(scales[q[0]])
		var b := Basis.from_euler(Vector3(q[5], q[4], q[6])).scaled(Vector3.ONE * s)
		var o := Vector3(q[1], height(q[1], q[2]) - float(q[3]), q[2])
		var e: Array = G.get_or_add(k, [[], []])
		e[0].append(Transform3D(b, o))
		e[1].append(Color(.45 if q[0] in ["wall", "barrier", "pylon", "girder", "ruin"] else 0.0, randf(), 0, 0))
	for k in G:
		var nm := (k as String).get_slice("|", 0)
		var mm := _multi(models[nm][0], mat, G[k][0], G[k][1])
		if nm in ["wall", "barrier", "pylon", "girder", "ruin"]:
			for i in range((G[k][0] as Array).size()):
				breaks.append([nm, (G[k][0][i] as Transform3D).origin, mm, i, breaks.size(), G[k][0][i], G[k][1][i]])
	if hi:
		vg = RiftVGeo.new()
		add_child(vg)
		var rm := ShaderMaterial.new()
		rm.shader = load("res://shaders/vg_rock.gdshader")
		for k in ["dust", "t_rock", "moss"]:
			var v: Variant = mat.get_shader_parameter(k)
			if v != null:
				rm.set_shader_parameter(k, v)
		RiftKit.bind(rm)
		if not vg.setup("res://data/rift/rocks.vg", R, rm):
			for k in R:
				var cu: Array = []
				for t in R[k]:
					cu.append(Color(0, randf(), 0, 0))
				_multi(models[k][0], mat, (R[k] as Array).map(func(t: Transform3D) -> Transform3D: return Transform3D(t.basis * float(scales[k]), t.origin)), cu)
	# 屍骸：蟲殼翻倒半埋、鐵騎零件散落
	var B := [[], [], []]
	var C := [[], [], []]
	var P := {}
	for q in J["dead"]:
		var o := Vector3(q[2], height(q[2], q[3]), q[3])
		if q[0] == "bug":
			var kd: int = q[1]
			var g: int = [0, 0, 1, 2][kd]
			var s: float = [2.0, 1.9, 2.3, 4.4][kd] * float(q[5])
			B[g].append(Transform3D(Basis.from_euler(Vector3(PI - .3, q[4], .35 if int(q[1]) % 2 else -.5)).scaled(Vector3.ONE * s), o + Vector3(0, s * .16, 0)))
			C[g].append(Color(randf(), float(kd), 0, 9.0))   # 狀態 9＝屍體：不發光、不動
		else:
			seed(int(q[1]))
			for n in ["s_torso", "s_wing", "s_farm", "s_thigh", "s_shin", "s_head", "s_wing", "s_hip", "s_uarm"]:
				if randf() < .3:
					continue
				var a := randf() * TAU
				var r := randf_range(.1, 1.3)
				var x := o.x + cos(a) * r
				var z := o.z + sin(a) * r
				var e: Array = P.get_or_add(n, [[], []])
				e[0].append(Transform3D(Basis.from_euler(Vector3(randf_range(-1.8, -.9), randf() * TAU, randf_range(-.6, .6))), Vector3(x, height(x, z) + .05, z)))
				e[1].append(Color(randf_range(.75, 1.0), randf(), 0, 0))
	for g in range(3):
		_cells(bugs[["juvenile", "gnaw", "true"][g]][1], bugs["far"][0], bug_mat, B[g], C[g], 80.0, 210.0)
	for n in P:
		_cells(models[n][2], null, mat, P[n][0], P[n][1], 95.0, 0.0)
	randomize()

# ───────────── 森林 ─────────────
var veg := {}
var veg_m: ShaderMaterial
func _veg() -> void:   # 樹、菌菇、花、睡蓮、湖、瀑布
	var vp := RiftKit.PALS
	veg = RiftKit.load_models("res://data/forest/veg.bin")
	RiftKit.PALS = vp
	var sc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/forest/veg_scale.json"))
	veg_m = ShaderMaterial.new()
	veg_m.shader = load("res://shaders/veg.gdshader")
	RiftKit.bind(veg_m)
	var G := {}
	for q in J["place"]:
		if not veg.has(q[0]):
			continue
		var big: bool = (q[0] as String).begins_with("tree")
		var k := "%s|%d|%d" % [q[0], floori(float(q[1]) / 96.0), floori(float(q[2]) / 96.0)]
		var y := float(J["water"]) + .03 if q[0] == "pad" else height(q[1], q[2]) - float(q[3])
		var e: Array = G.get_or_add(k, [[], [], big])
		e[0].append(Transform3D(Basis.from_euler(Vector3(q[5], q[4], q[6])).scaled(Vector3.ONE * float(q[7]) * float(sc[q[0]])), Vector3(q[1], y, q[2])))
		e[1].append(Color(0, randf(), 0, 0))
	for k in G:
		var n: String = (k as String).get_slice("|", 0)
		var e: Array = G[k]
		if e[2]:
			_lod(veg[n][0], e, 0.0, 95.0, true)
			_lod(veg[n][1], e, 95.0, 0.0, false)
		else:
			_lod(veg[n][0], e, 0.0, 34.0, false)
			_lod(veg[n][1], e, 34.0, 170.0, false)
	var w := PlaneMesh.new()
	w.size = Vector2(640, 640)
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/water.gdshader")
	var mi := _mi(self, w, wm, Vector3(0, float(J["water"]), 520))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/fall.gdshader")
	for f in J["falls"]:   # 瀑布：往外彎的水簾
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var top: float = height(float(f[0]) - sin(f[2]) * 9.0, float(f[1]) - cos(f[2]) * 9.0) + .5
		var R := 14
		for r in range(R + 1):
			var v := r / float(R)
			for c in range(7):
				var u := c / 6.0
				var lx := (u - .5) * float(f[3]) * (1.0 + .25 * v)
				var ly := lerpf(top, -.2, v * v * .35 + v * .65)
				var out := -9.0
				while out < 16.0:   # 貼著岩壁外緣往下掛
					var wx := float(f[0]) + cos(f[2]) * lx + sin(f[2]) * out
					var wz := float(f[1]) - sin(f[2]) * lx + cos(f[2]) * out
					if height(wx, wz) < ly - .35:
						break
					out += .4
				st.set_uv(Vector2(u, 1.0 - v))
				st.add_vertex(Vector3(lx, ly, out + .5 + sin(u * 9.0 + v * 4.0) * .2))
		for r in range(R):
			for c in range(6):
				var a := r * 7 + c
				for q in [a, a + 1, a + 7, a + 1, a + 8, a + 7]:
					st.add_index(q)
		var fi := _mi(self, st.commit(), fm, Vector3(f[0], 0, f[1]), Vector3(0, f[2], 0))
		fi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var o := OmniLight3D.new()
		o.light_color = Color(.25, .8, 1)
		o.light_energy = 3.0
		o.omni_range = 30.0
		add_child(o)
		o.position = Vector3(float(f[0]) + sin(f[2]) * 6.0, 5.0, float(f[1]) + cos(f[2]) * 6.0)

func _lod(mesh: Mesh, e: Array, a: float, b: float, shadow: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = e[0].size()
	for i in range(e[0].size()):
		mm.set_instance_transform(i, e[0][i])
		mm.set_instance_custom_data(i, e[1][i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = veg_m
	mi.visibility_range_begin = a
	mi.visibility_range_end = b
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _scatter() -> void:   # 草與碎石：固定數量，跟著鏡頭走
	var ht: Texture2D = terrain.get_shader_parameter("height_tex")
	var mk: Texture2D = terrain.get_shader_parameter("mask_tex")
	var L_ := [[1, [5200, 3200, 1200][quality], 90.0]]
	if forest:
		L_.append([0, [46000, 26000, 10000][quality], [88.0, 68.0, 50.0][quality]])
		L_.append([2, [2600, 1400, 400][quality], [76.0, 60.0, 44.0][quality]])   # 蕨類（R58）
	for q in L_:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/scatter.gdshader")
		RiftKit.bind(m)
		m.set_shader_parameter("height_tex", ht)
		m.set_shader_parameter("mask_tex", mk)
		m.set_shader_parameter("kind", q[0])
		m.set_shader_parameter("span", q[2])
		m.set_shader_parameter("t_rock", Vector3(.085, .105, .13) if forest else Vector3(.17, .115, .095))
		if forest:
			m.set_shader_parameter("water", float(J["water"]))
		var mesh: Mesh = _tuft() if q[0] == 0 else (_fern() if q[0] == 2 else models["rock1"][1])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = q[1]
		mm.custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
		var r := RandomNumberGenerator.new()
		r.seed = 5 + q[0]
		for i in range(q[1]):
			var s := 1.0 if q[0] != 1 else r.randf_range(.10, .24)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * s), Vector3(r.randf() * q[2], 0, r.randf() * q[2])))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = m
		mi.custom_aabb = mm.custom_aabb
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		scat.append(m)
func detail_step(p: Vector3) -> void:
	for m in scat:
		(m as ShaderMaterial).set_shader_parameter("foot", p)
static func _fern() -> ArrayMesh:   # 蕨：九片弧形羽葉，小葉用鋸齒邊剪影表現
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in range(9):
		var a := i * 2.4 + r.randf() * .5
		var d := Vector3(cos(a), 0, sin(a))
		var sd := d.cross(Vector3.UP)
		var ln := r.randf_range(.55, .95)
		var hi := r.randf_range(.45, .75)
		var n := 9
		for k in range(n):
			var u := k / float(n)
			var v := (k + 1) / float(n)
			var p := d * ln * u + Vector3(0, hi * sin(u * 2.5), 0)
			var q := d * ln * v + Vector3(0, hi * sin(v * 2.5), 0)
			var w := .17 * sin(minf(1.0, u * 1.15 + .12) * PI) + .01
			for s in [-1.0, 1.0]:   # 一對小葉
				for z in [[p, u], [p.lerp(q, .35) + sd * s * w + d * .03 - Vector3(0, w * .35, 0), u], [q, v]]:
					st.set_uv(Vector2(.5 + s * .5, .25 + .75 * float(z[1])))
					st.set_normal(Vector3.UP)
					st.add_vertex(z[0])
	return st.commit()
static func _tuft() -> ArrayMesh:   # 一叢七片草
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var n := 0
	for i in range(7):
		var a := i * 2.4 + r.randf() * .6
		var d := Vector3(cos(a), 0, sin(a))
		var s := d.cross(Vector3.UP) * r.randf_range(.016, .028)
		var b := d * r.randf_range(.02, .16)
		var h := r.randf_range(.34, .62)
		var l := r.randf_range(.08, .26)
		for q in [[0.0, 1.0], [.45, .8], [.8, .45], [1.0, 0.0]]:
			var v: float = q[0]
			var p := b + Vector3(0, h * v, 0) + d * l * v * v
			for sg in ([-1.0, 1.0] if v < 1.0 else [0.0]):
				st.set_uv(Vector2(.5 + sg * .5, v))
				st.set_normal(Vector3.UP)
				st.add_vertex(p + s * sg * q[1])
		for t in [0, 1, 2, 1, 3, 2, 2, 3, 4, 3, 5, 4, 4, 5, 6]:
			st.add_index(n + t)
		n += 7
	return st.commit()

func _light_forest() -> void:   # 藍紫夜空＋冷月光；地面靠菌菇、湖水自己發光
	env = Environment.new()
	sky = ShaderMaterial.new()
	sky.shader = load("res://shaders/sky_forest.gdshader")
	var s := Sky.new()
	s.sky_material = sky
	s.radiance_size = Sky.RADIANCE_SIZE_128
	s.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = s
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.30, .42, .50)
	env.ambient_light_energy = 1.7
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.35
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.08
	env.glow_enabled = true
	env.glow_intensity = .7
	env.glow_bloom = .06
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(.026, .052, .098)
	env.fog_density = .0024
	env.fog_height = 1.0
	env.fog_height_density = .05
	env.fog_sky_affect = .0
	if quality < 2:
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = .0065
		env.volumetric_fog_albedo = Color(.45, .62, .85)
		env.volumetric_fog_emission = Color(.002, .006, .012)
		env.volumetric_fog_length = 120.0 if quality == 0 else 80.0
		env.volumetric_fog_anisotropy = .65
		env.volumetric_fog_ambient_inject = .3
		env.volumetric_fog_sky_affect = .0
		env.ssao_enabled = true
		env.ssao_radius = 1.4
		env.ssao_intensity = 2.0
		env.ssr_enabled = quality == 0
		env.ssil_enabled = quality == 0
		env.sdfgi_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = Color(.66, .80, 1.0)
	sun.light_energy = 1.5
	sun.shadow_enabled = quality < 2
	sun.directional_shadow_max_distance = 130.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if quality == 0 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.light_volumetric_fog_energy = .8   # 月光光束
	sun.light_angular_distance = .5 if quality == 0 else 0.0
	add_child(sun)
	sun.look_at_from_position(Vector3(.5, .75, -.55) * 100, Vector3.ZERO)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(.42, .34, .72)
	fill.light_energy = .35
	fill.light_specular = .2
	add_child(fill)
	fill.look_at_from_position(Vector3(-.6, .5, .8) * 100, Vector3.ZERO)
	for q in (J["glow"] as Array).slice(0, [60, 40, 20][quality]):
		var o := OmniLight3D.new()
		o.light_color = Color(.10, .85, 1) if int(q[2]) == 0 else Color(.9, .25, .85)
		o.light_energy = 1.7
		o.omni_range = 9.0
		o.distance_fade_enabled = true
		o.distance_fade_begin = 60.0
		o.distance_fade_length = 15.0
		add_child(o)
		o.position = Vector3(q[0], height(q[0], q[1]) + 1.0, q[1])

func _light() -> void:
	env = Environment.new()
	sky = ShaderMaterial.new()
	sky.shader = load("res://shaders/rift_sky.gdshader")
	var s := Sky.new()
	s.sky_material = sky
	s.radiance_size = Sky.RADIANCE_SIZE_128
	s.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = s
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.50, .45, .60)
	env.ambient_light_energy = 2.1   # R56：拉開明暗
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.25
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = .96
	env.glow_enabled = true
	env.glow_intensity = .55
	env.glow_bloom = .04
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(.125, .066, .054)
	env.fog_light_energy = 1.0
	env.fog_density = .0027
	env.fog_sun_scatter = .025
	env.fog_height = 2.0
	env.fog_height_density = .012
	env.fog_sky_affect = .0
	if quality < 2:
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = .0065
		env.volumetric_fog_albedo = Color(.62, .50, .48)
		env.volumetric_fog_emission = Color(.010, .0028, .0022)
		env.volumetric_fog_length = 150.0 if quality == 0 else 96.0
		env.volumetric_fog_anisotropy = .45
		env.volumetric_fog_ambient_inject = .25
		env.volumetric_fog_sky_affect = .0
		env.ssao_enabled = true
		env.ssao_radius = 1.4
		env.ssao_intensity = 2.4
		env.ssil_enabled = quality == 0
		env.ssil_radius = 4.0
		env.sdfgi_enabled = quality == 0   # 即時全域光照：只有高畫質
		env.sdfgi_min_cell_size = .4
		env.sdfgi_cascades = 4
		env.sdfgi_use_occlusion = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()   # 王蟲背後的火光：逆光，岩壁邊緣與豎紋透紅
	sun.light_color = Color(1.0, .66, .44)
	sun.light_energy = 2.8
	sun.shadow_enabled = quality < 2
	sun.directional_shadow_max_distance = 150.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if quality == 0 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.light_volumetric_fog_energy = .15
	sun.light_angular_distance = .6 if quality == 0 else 0.0   # 影子越遠越柔
	add_child(sun)
	sun.look_at_from_position(Vector3(.45, .62, -1.0) * 100, Vector3.ZERO)
	var fill := DirectionalLight3D.new()   # 冷一點的天光，讓背光面讀得出形狀
	fill.light_color = Color(.42, .50, .68)
	fill.light_energy = .8
	fill.light_specular = .2
	add_child(fill)
	fill.look_at_from_position(Vector3(-.4, 1.0, .8) * 100, Vector3.ZERO)
	# 裂縫裡的火光：沿裂縫放幾盞
	for q in [[-50, 100, 17.0], [74, 46, 18.0], [-36, -56, 20.0], [64, -140, 18.0], [-4, -216, 22.0], [30, -284, 19.0], [-44, -350, 24.0], [-130, 682, 0], [150, 586, 0], [-170, 455, 0], [70, 420, 0], [200, 315, 0], [-180, 310, 0]]:
		var o := OmniLight3D.new()
		o.light_color = Color(1, .26, .08)
		o.light_energy = 5.0
		o.omni_range = 46.0
		o.omni_attenuation = 1.3
		o.light_volumetric_fog_energy = .7
		add_child(o)
		o.position = Vector3(q[0], height(q[0], q[1]) + 5.0, q[1])

# ───────────── 天上的蟲海 ─────────────
var flock: ShaderMaterial
var flock_vg: RiftVGeo
var flock_t := 0.0
func add_flock(n: int) -> void:   # 正式的蟲模型＋虛擬幾何；沒有運算著色器時退回簡化剪影
	var A := {"gnaw": [], "true": [], "juvenile": []}
	for i in range(n):
		var z := randf_range(-760, 840)
		var k: String = ["gnaw", "gnaw", "gnaw", "true", "true", "juvenile"][i % 6]
		(A[k] as Array).append(PackedFloat32Array([randf_range(-330, 330) * (1.0 if z < 200 else 1.5), (88.0 if z < 200 else 46.0) + pow(randf(), 1.6) * 260.0, z, randf_range(3.0, 7.5) if randf() < .93 else randf_range(12.0, 24.0), randf(), randf(), randf_range(.3, 1.3), {"juvenile": 0.0, "gnaw": 1.0 if i % 2 else 2.0, "true": 3.0}[k], 0, 0, 0, 0, 0, 0, 0, 0]))
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/vg_flock.gdshader")
	m.set_shader_parameter("pal", bug_mat.get_shader_parameter("pal"))
	m.set_shader_parameter("gather", 0.0)
	m.set_shader_parameter("burn", 0.0)
	if forest:
		m.set_shader_parameter("haze", Vector3(.030, .034, .100))
	flock_vg = RiftVGeo.new()
	flock_vg.cull = "res://shaders/vg_flock_cull.glsl"
	flock_vg.tau = 1.6
	flock_vg.shadow_far = 0.0
	add_child(flock_vg)
	if flock_vg.setup("res://data/rift/flock.vg", A, m):
		flock = m
	else:
		flock_vg.queue_free()
		flock_vg = null
		_flock_far(n)
func flock_step(c: Camera3D, h: float, dt: float) -> void:
	if flock_vg == null:
		return
	flock_t += dt
	var kp := Vector3(0, 210, -700)
	flock_vg.extra = PackedFloat32Array([flock_t, flock.get_shader_parameter("gather"), flock.get_shader_parameter("burn"), 0, kp.x, kp.y, kp.z, 0])
	flock_vg.step(c, h)
func _flock_far(n: int) -> void:
	flock = ShaderMaterial.new()
	flock.shader = load("res://shaders/rift_flock.gdshader")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = bugs["far"][0]
	mm.instance_count = n
	mm.custom_aabb = AABB(Vector3(-1100, -100, -1300), Vector3(2200, 900, 2500))
	for i in range(n):
		var z := randf_range(-760, 840)
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(randf_range(-330, 330) * (1.0 if z < 200 else 1.5), (88.0 if z < 200 else 46.0) + pow(randf(), 1.6) * 260.0, z)))
		mm.set_instance_custom_data(i, Color(randf(), randf(), randf_range(.3, 1.3), randf_range(3.0, 7.5) if randf() < .93 else randf_range(12.0, 24.0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = flock
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ───────────── 母蟲（碎星王蟲）：比山還高，壓在裂谷盡頭 ─────────────
var king: Node3D
var king_parts: Array = []     # [節點, 名稱, 支點, 左右]
var king_rig: ShaderMaterial
var king_glow: Array = []
var king_y := -330.0           # 登場時從懸崖後升起，最後停在 0
var king_jaw := 0.0
var king_charge := 0.0
var king_sway := 0.0
const KING_SC := 520.0
const KING_AT := Vector3(10, 236, -830)
var king_at := KING_AT

func add_king() -> void:
	king = Node3D.new()
	add_child(king)
	var body: Node3D = (load("res://assets/models/king.glb") as PackedScene).instantiate()
	king.add_child(body)
	var seen := {}
	for q in body.find_children("*", "MeshInstance3D", true, false):
		var mi := q as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 400.0
		for i in range(mi.mesh.get_surface_count()):
			var nm := str(mi.mesh.surface_get_material(i).resource_name)
			if not seen.has(nm):
				var m: StandardMaterial3D = RiftKit.king_mat(nm).duplicate()
				m.disable_fog = true
				if nm == "king_shell" or not nm in ["king_glow", "king_cheek"]:
					m.albedo_color = Color(.30, .22, .26)
				seen[nm] = m
				if nm in ["king_glow", "king_cheek"]:
					king_glow.append([m, 1.0 if nm == "king_glow" else .35])
			mi.set_surface_override_material(i, seen[nm])
	king_rig = RiftKit.material()
	var sh := Shader.new()
	sh.code = (king_rig.shader as Shader).code.replace("render_mode cull_disabled,", "render_mode fog_disabled, cull_disabled,")
	king_rig.shader = sh
	for i in range(1):
		var p := PackedVector3Array()
		for k in RiftKit.PALS:
			for c in k:
				p.append(Vector3(c[0], c[1], c[2]))
		king_rig.set_shader_parameter("pal", p)
	king_rig.set_shader_parameter("view_kind", 5.0)
	king_rig.set_shader_parameter("rate", .07)
	king_rig.set_shader_parameter("shell_k", .22)
	for q in RiftKit.RIG:
		for sx in ([1, -1] if (q[0] as String).begins_with("king_man") else [1]):
			var mi := MeshInstance3D.new()
			mi.mesh = bugs[q[0]][0]
			mi.material_override = king_rig
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.extra_cull_margin = 400.0
			king.add_child(mi)
			king_parts.append([mi, q[0], q[1], float(sx)])
	king.visible = false

func king_pt(l: Vector3) -> Vector3:
	return king.global_transform * l

func king_step(dt: float, t: float) -> void:
	if king == null or not king.visible:
		return
	king_sway += dt
	king.transform = Transform3D(Basis(Vector3.UP, sin(t * .11) * .06) * Basis(Vector3.RIGHT, .16 + sin(t * .17) * .025) * Basis.from_scale(Vector3.ONE * KING_SC), king_at + Vector3(sin(t * .13) * 10.0, king_y + sin(t * .31) * 6.0, 0))
	for q in king_parts:
		var n: MeshInstance3D = q[0]
		var sx: float = q[3]
		var r := Basis.IDENTITY
		match q[1]:
			"king_jaw":
				r = Basis(Vector3.RIGHT, .06 + king_jaw * .55 + sin(t * .7) * .03)
			"king_man0":
				r = Basis(Vector3.BACK, sx * (.05 + king_jaw * .34 + sin(t * .9) * .05)) * Basis(Vector3.RIGHT, -king_jaw * .2)
			"king_man1":
				r = Basis(Vector3.BACK, sx * (.03 + king_jaw * .24 + sin(t * .8 + 1.0) * .06)) * Basis(Vector3.RIGHT, -king_jaw * .12)
		n.transform = Transform3D(r * Basis.from_scale(Vector3(sx, 1, 1)), (q[2] as Vector3) * Vector3(sx, 1, 1))
	king_rig.set_shader_parameter("charge", king_charge)
	for g in king_glow:
		(g[0] as StandardMaterial3D).emission_energy_multiplier = float(g[1]) * (1.1 + king_charge * 6.0)
