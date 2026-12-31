class_name Cabin
extends Node
@warning_ignore_start("shadowed_variable")   # 刻意的寫法，不必提醒（真正的錯誤才看得到）
## 近身場景（Build 52）：座艙、雙手、身體（之後的機庫、降落、擊毀演出也畫在這裡）。
## 獨立的 3D 世界＋自己的相機、陽光與 4K 陰影，座標＝機身座標（公尺；+X 左、+Y 上、+Z 前），以預乘 alpha 疊在戰場上：
## 公里級世界座標的浮點誤差不會讓座艙抖動，陰影也能只涵蓋 1.5 公尺而非常銳利。

const MAT := {   # 名稱: [r,g,b, 粗糙, 金屬, 磨損, 細節尺度]
	"c_paint": [0.034, 0.039, 0.054, 0.50, 0.30, 1.0, 2.2], "c_panel": [0.095, 0.107, 0.135, 0.44, 0.45, 0.8, 2.2], "c_ivory": [0.60, 0.57, 0.50, 0.40, 0.05, 0.7, 2.2], "c_gold": [0.60, 0.37, 0.11, 0.30, 1.0, 0.3, 3.0],
	"c_rubber": [0.013, 0.013, 0.015, 0.74, 0.0, 0.0, 5.0], "c_fabric": [0.040, 0.046, 0.064, 0.93, 0.0, 0.0, 6.0], "c_metal": [0.42, 0.43, 0.46, 0.30, 1.0, 0.2, 4.0], "c_btn": [0.30, 0.31, 0.33, 0.48, 0.0, 0.5, 6.0], "c_red": [0.42, 0.018, 0.014, 0.42, 0.0, 0.7, 4.0],
	"g_armor": [0.165, 0.190, 0.160, 0.52, 0.08, 0.22, 7.0], "g_plate": [0.060, 0.066, 0.076, 0.46, 0.25, 0.22, 7.0], "g_under": [0.030, 0.032, 0.038, 0.80, 0.0, 0.0, 9.0],
	"h_wall": [0.5, 0.53, 0.58, 0.42, 0.08, 0.15, 0.16], "h_wall2": [0.3, 0.32, 0.36, 0.46, 0.1, 0.1, 0.16], "h_white": [0.66, 0.68, 0.71, 0.36, 0.05, 0.15, 0.3], "h_navy": [0.05, 0.066, 0.11, 0.46, 0.25, 0.2, 0.16], "h_navy2": [0.030, 0.052, 0.095, 0.6, 0.05, 0.1, 0.3], "h_teal": [0.035, 0.17, 0.23, 0.4, 0.2, 0.2, 0.3], "h_teal2": [0.05, 0.135, 0.18, 0.58, 0.05, 0.1, 0.3], "h_orange": [0.4, 0.18, 0.06, 0.45, 0.2, 0.1, 0.3], "h_orange2": [0.15, 0.075, 0.036, 0.5, 0.1, 0.1, 0.16], "h_leaf": [0.07, 0.23, 0.05, 0.55, 0.0, 0.0, 0.5], "h_leafr": [0.34, 0.05, 0.12, 0.55, 0.0, 0.0, 0.5], "h_dark": [0.055, 0.060, 0.075, 0.48, 0.45, 0.7, 0.2], "h_floor": [0.070, 0.077, 0.094, 0.50, 0.35, 0.6, 0.12], "h_gold": [0.46, 0.27, 0.085, 0.36, 0.9, 0.4, 0.3], "h_metal": [0.34, 0.35, 0.38, 0.36, 1.0, 0.3, 0.3], "h_hazard": [0.50, 0.27, 0.025, 0.55, 0.0, 0.8, 0.25],
}
var battle
var on := false
var vp: SubViewport
var rect: TextureRect
var root: Node3D          # 座艙（可整個隱藏）
var cam: Camera3D
var env: Environment
var key: DirectionalLight3D
var fill: OmniLight3D
var flash: DirectionalLight3D
var fire_l: OmniLight3D
var nodes := {}
var rest := {}
var hands := Hands.new()
var has_hands := false
var hands_node: Node3D
var plates: Array = []
var fire_boost := 0.0   # 擊毀演出的火光
var body: Node3D
var nfx: FxCore
var glass: ShaderMaterial
var glass_meshes: Array = []
var crack := 0.0
var crack_t := 0.0
var mfd: Control
var mfd_vp: SubViewport
var pov := Pov.new()
var ctrl := {"sx": 0.0, "sz": 0.0, "tr": 0.0, "th": 0.0, "pl": 0.0, "pr": 0.0}
var kind := ""
var detail: Texture2D
var _mats := {}
var _mfd_t := 0.0
var _flash_k := 0.0
var _flash_d := Vector3.FORWARD
var _spark_t := 2.0
var _dust := 0.0
var _muz := 0.0
var _muz_c := Color(0.4, 1.2, 2.0)
var _muz_side := 0.0
var _br := 2.0
var _cr := 0.0
var _g0 := 0.0
var sun_k := 1.0
var hq := true
var preset := 0
var over = null   # 外部視角的相機（近身座標 Transform3D）

static func mip(path: String) -> Texture2D:   # 專案的貼圖匯入預設不含 mipmap；這裡補上，斜看才不會閃
	var im := (load(path) as Texture2D).get_image()
	if im.is_compressed():
		im.decompress()
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func setup(b) -> void:
	battle = b
	detail = mip("res://assets/tex/detail.png")
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.positional_shadow_atlas_size = 2048
	add_child(vp)
	var layer := CanvasLayer.new()   # 在後製（layer 0）之下：色調、色散、鏡頭條紋會一起作用在座艙上
	layer.layer = -1
	add_child(layer)
	rect = TextureRect.new()
	rect.texture = vp.get_texture()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cm := CanvasItemMaterial.new()
	cm.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	rect.material = cm
	rect.visible = false
	layer.add_child(rect)
	env = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.68, 0.72, 0.80)
	env.ambient_light_energy = 0.20
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.ssao_enabled = true
	env.ssao_radius = 0.12
	env.ssao_intensity = 2.2
	env.ssao_power = 1.4
	env.ssil_enabled = true
	env.ssil_radius = 0.6
	env.ssil_intensity = 1.0
	for c in battle.get_children():
		if c is WorldEnvironment:
			env.sky = (c as WorldEnvironment).environment.sky
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	cam = Camera3D.new()
	cam.near = 0.03
	cam.far = 900.0
	vp.add_child(cam)
	cam.current = true
	root = Node3D.new()
	vp.add_child(root)
	key = DirectionalLight3D.new()
	key.light_color = Color(0.92, 0.95, 1.0)
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 2.4
	key.directional_shadow_fade_start = 1.0
	key.directional_shadow_pancake_size = 4.0
	key.shadow_bias = 0.02
	key.shadow_normal_bias = 0.6
	key.light_specular = 0.55
	key.light_angular_distance = 0.6   # 真實太陽般的半影：離得越遠越柔
	vp.add_child(key)
	cam.cull_mask = 0xFFFFF
	fill = _omni(Vector3(0, -0.35, 0.72), Color("35c8ff"), 0.10, 1.6)
	fire_l = _omni(Vector3(0.3, -0.55, 0.5), Color("ff5a20"), 0.0, 2.6)
	flash = DirectionalLight3D.new()
	flash.light_energy = 0.0
	flash.visible = false
	vp.add_child(flash)
	_glass()
	mfd_vp = SubViewport.new()
	mfd_vp.size = Vector2i(1152, 286)
	mfd_vp.disable_3d = true
	mfd_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(mfd_vp)
	mfd = load("res://scripts/mfd.gd").new()
	mfd.battle = battle
	mfd.size = Vector2(1152, 286)
	mfd_vp.add_child(mfd)
	var ck := part("cockpit", root)
	for n in ck.find_children("*", "Node3D", true, false):
		nodes[String(n.name)] = n
		rest[String(n.name)] = (n as Node3D).position
	for q in [[Vector3(0, -0.95, 1.30), Vector3(1.3, 1.0, 0.03)], [Vector3(0, -1.30, 0.90), Vector3(1.3, 0.03, 0.85)], [Vector3(0, -1.30, 0.03), Vector3(1.3, 0.03, 0.85)]]:   # 腳踏板前方與地板的封板（原模型這裡是空的）
		var bm := BoxMesh.new()
		bm.size = q[1]
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color(0.03, 0.033, 0.042)
		pm.roughness = 0.6
		pm.metallic = 0.3
		bm.material = pm
		var pi_ := MeshInstance3D.new()
		pi_.mesh = bm
		pi_.position = q[0]
		(nodes["Root"] as Node3D).add_child(pi_)
		plates.append(pi_)   # 掛在座艙根節點：機頭折斷時前半會跟著飛走
	body = part("body", root)
	var h := part("hands", root)
	hands_node = h
	has_hands = hands.setup(h)
	nfx = FxCore.new()
	vp.add_child(nfx)
	for k in ["beam", "part", "boom"]:   # 加色特效在這裡不能動 alpha，否則會擋住後面的戰場
		var m: ShaderMaterial = nfx._mat[k]
		var sh := Shader.new()
		sh.code = (m.shader as Shader).code.replace("blend_add", "blend_premul_alpha").replace("ALPHA = 1.0;", "ALPHA = 0.0;")
		m.shader = sh

func _omni(p: Vector3, c: Color, e: float, r: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = c
	l.light_energy = e
	l.omni_range = r
	vp.add_child(l)
	return l

## 載入一個近身模型：材質依名稱對應
func part(nm: String, parent: Node, mf := Callable()) -> Node3D:
	var n := (load("res://assets/models/%s.glb" % nm) as PackedScene).instantiate() as Node3D
	parent.add_child(n)
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var solid := false
		for i in range(mi.mesh.get_surface_count()):
			var m := mi.mesh.surface_get_material(i)
			if m == null:
				continue
			var x: Material = mf.call(m.resource_name) if mf.is_valid() else mat(m.resource_name)
			if x != null:
				mi.set_surface_override_material(i, x)
			solid = solid or MAT.has(m.resource_name)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if solid else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.skin != null:
			mi.custom_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
	return n

func mat(nm: String) -> Material:
	if _mats.has(nm):
		return _mats[nm]
	var m := ShaderMaterial.new()
	if MAT.has(nm):
		var q: Array = MAT[nm]
		m.shader = load("res://shaders/cabin.gdshader")
		m.set_shader_parameter("base", Vector3(q[0], q[1], q[2]))
		m.set_shader_parameter("rough0", q[3])
		m.set_shader_parameter("metal0", q[4])
		m.set_shader_parameter("wear_k", q[5])
		m.set_shader_parameter("scale", float(q[6]) * 0.5)
		m.set_shader_parameter("use_tint", 1.0 if nm in ["c_paint", "c_panel"] else 0.0)
		m.set_shader_parameter("weave", 900.0 if nm == "c_fabric" else (1500.0 if nm == "g_under" else 0.0))
		m.set_shader_parameter("coat", 0.2 if nm in ["c_paint", "c_ivory"] else (0.15 if nm in ["g_armor", "g_plate"] else 0.0))
		m.set_shader_parameter("brush", 1.0 if nm in ["c_metal", "c_gold"] else (0.35 if nm == "g_plate" else 0.0))
		m.set_shader_parameter("plate_k", 1.0 if nm in ["c_paint", "c_panel", "c_ivory"] else (0.0))
		m.set_shader_parameter("detail", detail)
	elif nm in ["c_decal", "h_decal"]:
		m.shader = load("res://shaders/cabin_decal.gdshader")
		m.set_shader_parameter("decals", mip("res://assets/tex/decals.png"))
		m.set_shader_parameter("detail", detail)
		m.set_shader_parameter("scale", 4.5 if nm == "c_decal" else 0.2)
		m.render_priority = 1
	elif nm in ["c_neon", "c_warn", "c_screen", "h_neon", "c_scr_l", "c_scr_c", "c_scr_r"]:
		m.shader = load("res://shaders/cabin_emit.gdshader")
		m.set_shader_parameter("kind", 3 if nm.begins_with("c_scr_") else (1 if nm == "c_warn" else (2 if nm == "c_screen" else 0)))
		if nm.begins_with("c_scr_"):
			m.set_shader_parameter("cell", float("lcr".find(nm.right(1))))
			m.set_shader_parameter("screen", mfd_vp.get_texture())
	else:
		return null
	_mats[nm] = m
	return m

## 用艦隊模型做近身場景的實體（材質已由 battle 轉換過，GLB 是共用資源）
func ship_node(k: String) -> Node3D:
	var f: Dictionary = battle.fleets[k]
	var g := Node3D.new()
	var n := (load("res://assets/models/%s.glb" % {"fgt": "fighter", "ifgt": "ipc_fighter"}[k]) as PackedScene).instantiate() as Node3D
	n.scale = Vector3.ONE * float(f["sc"])
	n.position = -(f["center"] as Vector3) * float(f["sc"])
	g.add_child(n)
	for q in n.find_children("*", "VisualInstance3D", true, false):
		(q as VisualInstance3D).layers |= 1 << 18   # 機庫的機腹補光只照這一層
	return g

## 座艙眼睛相對於戰機中心的位置（公尺）
func anchor() -> Vector3:
	var f: Dictionary = battle.fleets[battle.pl["ship"].kind]
	return ((f["cockpit"] as Vector3) - (f["center"] as Vector3)) * float(f["sc"])

func _surf(f: Callable, nu: int, nv: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(nv + 1):
		for i in range(nu + 1):
			st.set_uv(Vector2(float(i) / nu, float(j) / nv))
			st.add_vertex(f.call(float(i) / nu, float(j) / nv))
	for j in range(nv):
		for i in range(nu):
			var a := j * (nu + 1) + i
			for q in [a, a + 1, a + nu + 1, a + 1, a + nu + 2, a + nu + 1]:
				st.add_index(q)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = glass
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	glass_meshes.append(mi)

func _glass() -> void:   # 前擋風與兩側：參數曲面
	glass = ShaderMaterial.new()
	glass.shader = load("res://shaders/canopy.gdshader")
	glass.set_shader_parameter("detail", detail)
	glass.set_shader_parameter("crack_tex", mip("res://assets/tex/crack.png"))
	glass.render_priority = 10
	_surf(func(u: float, v: float) -> Vector3:
		var w := lerpf(.62, .34, v)
		var x := lerpf(w, -w, u)
		var b := 1.0 - (x / w) * (x / w)
		return Vector3(x, lerpf(-.29, .50, v) + b * .012, lerpf(.87, .605, v) + b * .10 + sin(v * PI) * .05), 14, 8)
	for s in [1.0, -1.0]:
		_surf(func(u: float, v: float) -> Vector3:
			var a := Vector3(s * .625, -.215, .84).lerp(Vector3(s * .615, -.20, -.60), u)
			var b := Vector3(s * .35, .50, .60).lerp(Vector3(s * .42, .47, -.62), u)
			var q := sin(v * PI) * .10
			return a.lerp(b, v) + Vector3(s * q, q * .35, 0), 12, 6)

## Build 92：座艙遮板（同網頁 sw-cabin.js 的 COCKMASK）。座艙是另一個畫面疊上去的，它後面的星空、船、煙火原本照畫不誤。
## 先把座艙本體（同一份網格）在戰場裡畫成黑色，顯示卡就會跳過被擋住的像素。整組以鏡頭為中心放大 12 倍：透視下輪廓完全一樣，只是移到近平面之後
var mask: MeshInstance3D = null
var mask_on := true
var _mask_root: Node3D = null
func _mask_build() -> void:
	mask = MeshInstance3D.new()
	var st := SurfaceTool.new()
	var n := 0
	for r in root.find_children("Root", "Node3D", true, false):
		_mask_root = r
		var inv := (r as Node3D).global_transform.affine_inverse()
		for c in r.get_children():
			var mi := c as MeshInstance3D
			if mi == null or mi.mesh == null or mi.skin != null:
				continue
			for i in range(mi.mesh.get_surface_count()):
				var m := mi.mesh.surface_get_material(i)
				if m != null and MAT.has(m.resource_name):
					st.append_from(mi.mesh, i, inv * mi.global_transform)
					n += 1
		break
	if n == 0:
		mask_on = false
		return
	var a := st.commit_to_arrays()
	var b := []
	b.resize(Mesh.ARRAY_MAX)
	b[Mesh.ARRAY_VERTEX] = a[Mesh.ARRAY_VERTEX]
	b[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	mask.mesh = am
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color.BLACK
	bm.disable_fog = true
	mask.material_override = bm
	mask.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mask.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mask.custom_aabb = AABB(Vector3.ONE * -60.0, Vector3.ONE * 120.0)
	battle.add_child(mask)

## Build 94：機庫遮板。發射軌道全封閉，只有出口看得到戰場；出口以外的部分先塗黑，顯示卡就不必畫牆後面的戰場。
## 做法：把出口框的四個角投影到鏡頭前 2 公尺，圍著它畫一圈黑色；氣密門關著時整面擋住
const MOUTH := [Vector3(-20.8, -7.0, .7), Vector3(20.8, -7.0, .7), Vector3(20.8, 16.8, .7), Vector3(-20.8, 16.8, .7)]
var hmask: MeshInstance3D = null
func _hangar_mask(main_cam: Camera3D) -> void:
	var L = battle.launch
	var v: bool = on and mask_on and L.on and L.hg != null and L.hg.visible and not battle.dying()
	var X := Transform3D.IDENTITY
	if v:
		X = cam.global_transform.affine_inverse() * L.hg.global_transform
		v = (X.affine_inverse() * Vector3.ZERO).z < -8.0   # 出了軌道就不遮
	if not v:
		if hmask != null:
			hmask.visible = false
		return
	if hmask == null:
		hmask = MeshInstance3D.new()
		hmask.mesh = ImmediateMesh.new()
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.albedo_color = Color.BLACK
		bm.disable_fog = true
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		hmask.material_override = bm
		hmask.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hmask.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		hmask.custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)
		battle.add_child(hmask)
	var P: Array = []
	var back := 0
	for q in MOUTH:
		var c: Vector3 = X * (q as Vector3)
		if c.z > -1.0:
			back += 1
		else:
			P.append(Vector3(c.x, c.y, 0.0) * (2.0 / -c.z) + Vector3(0, 0, -2.0))
	if back > 0 and back < 4:   # 出口剛好跨過鏡頭側邊：保守起見不遮
		hmask.visible = false
		return
	hmask.visible = true
	hmask.global_transform = main_cam.global_transform
	var im := hmask.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if back == 4 or (L.door <= 0.001 and (X.affine_inverse() * Vector3.ZERO).z < -288.0):
		for q in [Vector3(-60, -60, -2), Vector3(60, -60, -2), Vector3(60, 60, -2), Vector3(-60, -60, -2), Vector3(60, 60, -2), Vector3(-60, 60, -2)]:
			im.surface_add_vertex(q)
	else:
		var c0: Vector3 = (P[0] + P[1] + P[2] + P[3]) * .25
		var O: Array = P.map(func(q): return c0 + ((q as Vector3) - c0).normalized() * 300.0)
		for i in range(4):
			var k := (i + 1) % 4
			for q in [P[i], O[i], O[k], P[i], O[k], P[k]]:
				im.surface_add_vertex(q)
	im.surface_end()

func _mask_step(main_cam: Camera3D) -> void:
	_hangar_mask(main_cam)
	var v: bool = on and mask_on and over == null and not battle.launch.on and not battle.walking() and not battle.dying()
	if v and mask == null:
		_mask_build()
	if mask == null:
		return
	mask.visible = v and _mask_root != null and _mask_root.is_visible_in_tree()
	if mask.visible:
		mask.global_transform = main_cam.global_transform * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 12.0), Vector3.ZERO) * cam.global_transform.affine_inverse() * _mask_root.global_transform

func show_near(v: bool) -> void:
	on = v
	if not v and mask != null:
		mask.visible = false
	if not v and hmask != null:
		hmask.visible = false
	rect.visible = v
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if v else SubViewport.UPDATE_DISABLED

var ao_fx: ContactAO = null
var ao_new := false
func set_contact_ao(on: bool) -> void:   # Build 77：開＝新的（座艙與機庫都有）；關＝恢復原本引擎內建的
	ao_new = on and RenderingServer.get_rendering_device() != null
	if ao_new and ao_fx == null:
		ao_fx = ContactAO.attach(cam, vp, true)
		ao_fx.checked.connect(_ao_checked)
	if ao_fx != null:
		ao_fx.set_on(ao_new)
		ao_fx.check_n = 30 if ao_new else -1
	env.ssao_enabled = preset < 2 and not ao_new

func _ao_checked(ok: bool) -> void:   # 這張顯示卡讀不到深度：座艙退回引擎內建的做法
	print("[ao] depth ", "ok" if ok else "empty, using built-in")
	if not ok:
		ao_new = false
		ao_fx.set_on(false)
		env.ssao_enabled = preset < 2

func apply_quality(q: int) -> void:
	preset = q
	hq = q == 0
	vp.msaa_3d = [Viewport.MSAA_4X, Viewport.MSAA_2X, Viewport.MSAA_DISABLED][preset]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if preset > 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	env.ssao_enabled = preset < 2 and not ao_new
	env.ssil_enabled = preset == 0
	key.shadow_enabled = preset < 2

func set_flash(d: Vector3, col: Color, k: float) -> void:
	_flash_k = k
	_flash_d = d.normalized()
	flash.light_color = col

func sparks(p: Vector3, n: int, sp: float, d := Vector3.ZERO) -> void:
	for i in range(n):
		nfx.emit(p, FxCore.rdir() * sp * randf_range(.3, 1.0) + d, Color(3.2, randf_range(1.2, 2.4), randf_range(.3, .9)), randf_range(.0025, .006), randf_range(.25, .9), 2.2, 3)
	nfx.emit(p, Vector3.ZERO, Color(2.5, 2.2, 1.8), .10, .09, 0.0, 1)

## 開火：砲口閃光照亮座艙。gun＝砲口（機身座標，相對眼睛）；missile 時 gun 忽略
func muzzle(gun: Vector3, missile := false) -> void:
	if not on or not root.visible:
		return
	if missile:
		_muz = 1.3
		_muz_c = Color(1.6, .9, .45)
		_muz_side = 0.0
		for i in range(14):
			nfx.emit(Vector3(randf_range(-.3, .3), -2.4, 3.0 + randf() * 2.0), Vector3(randf_range(-3, 3), randf_range(-2, 2), randf_range(10, 40)), Color(.35, .3, .26), randf_range(.4, .9), randf_range(.3, .7), 2.0, 0, 1.4)
		hands.act("missile")
		return
	var c := Color(1.9, .55, .25) if kind == "ifgt" else Color(.4, 1.2, 2.0)
	_muz_c = c
	_muz = minf(1.0, _muz + .55)
	_muz_side = gun.x
	var z := maxf(gun.z, .8) + 1.2
	nfx.emit(Vector3(gun.x, gun.y, z), Vector3.ZERO, c, randf_range(.8, 1.3), .055, 0.0, 1)
	nfx.emit(Vector3(gun.x, gun.y, z + .5), Vector3(0, 0, 60), c * .6, .55, .05)

func hurt(dmg: float) -> void:
	hands.hit = minf(1.5, hands.hit + .35 + dmg * .01)
	if dmg > 12.0:
		hands.act("brace")
	var d := FxCore.rdir()
	pov.kick(d * .25, d * minf(1.2, .2 + dmg * .012))

func _sounds(dt: float, low: float) -> void:   # 高 G 或重傷時聽得到喘息；G 力突變時艙體吱嘎
	var st := clampf((pov.g - 3.5) / 5.0, 0.0, 1.0) + low * .8
	_br -= dt * (1.0 + st * .8)
	if st > .15 and _br < 0.0:
		_br = lerpf(2.1, 1.15, clampf(st, 0.0, 1.0))
		battle.sfx_play("breath", null, linear_to_db(.35 + .4 * minf(1.0, st)))
	_cr -= dt
	if absf(pov.g - _g0) > 2.6 and _cr < 0.0:
		_cr = randf_range(1.2, 2.4)
		battle.sfx_play("creak", null, linear_to_db(clampf(.25 + pov.g * .04, 0.05, .7)))
	_g0 += (pov.g - _g0) * minf(1.0, dt * 1.2)

## 每幀：dt＝遊戲時間（暫停時 0）。由 battle._update_cam 在主相機定位之後呼叫
func update(dt: float, main_cam: Camera3D) -> void:
	var P: Dictionary = battle.pl
	var s = P["ship"]
	var size := Vector2i(battle.get_viewport().get_visible_rect().size)
	if vp.size != size:
		vp.size = size
	vp.scaling_3d_scale = battle.get_viewport().scaling_3d_scale
	cam.fov = main_cam.fov
	var dying: bool = battle.dying()
	var drift: bool = dying and battle.death.free
	cam.transform = Transform3D(Pov.FLIP, Vector3(0, sin(pov.t * 1.9) * .004, 0)) if drift else over if over != null else Transform3D(pov.basis() * Pov.FLIP, pov.pos)
	_mask_step(main_cam)
	var iq: Quaternion = s.q.inverse()
	var iqb := Basis(iq)
	env.sky_rotation = iqb.get_euler()
	var low := 1.0 - clampf(P["hull"] / P["hull_max"] / 0.4, 0.0, 1.0)
	# 陽光照進座艙：機身轉向時光影會掃過儀表板；從機腹來的光被地板擋掉
	var wk := battle.get_node_or_null("KeyLight") as DirectionalLight3D
	var sun: Vector3 = iq * (wk.global_transform.basis.z if wk != null else Vector3(0.4, 0.8, 0.3))
	key.transform = Transform3D(Basis.looking_at(-sun, Vector3.UP if absf(sun.y) < 0.99 else Vector3.RIGHT), Vector3.ZERO)
	key.light_energy = 2.1 * clampf(0.55 + sun.y * 1.1 + maxf(0.0, sun.z) * 0.35, 0.0, 1.0) * sun_k
	if drift:   # 漂流時手由固定方向的陽光照亮
		key.transform = Transform3D(Basis.looking_at(-Vector3(3, 4, -2), Vector3.UP), Vector3.ZERO)
		key.light_energy = 1.8
	# 附近的爆炸與砲口閃光
	_flash_k *= exp(-dt * 6.0)
	_muz *= exp(-dt * 22.0)
	for b in battle.fxc.booms:
		var d: Vector3 = (b[0] as Vector3) - s.pos
		var kf: float = clampf(float(b[1]) * float(b[1]) / maxf(d.length_squared(), 1.0) * 22.0, 0.0, 2.6)
		if kf > _flash_k:
			_flash_k = kf
			_flash_d = (iq * d).normalized()
			flash.light_color = Color(0.75, 0.4, 1.0) if int(b[2]) == 1 else Color(1.0, 0.66, 0.4)
	battle.fxc.booms.clear()
	var fe := _flash_k * sun_k
	if _muz * 0.9 > fe:
		fe = _muz * 0.9
		flash.light_color = Color(_muz_c.r, _muz_c.g, _muz_c.b) / maxf(_muz_c.r, maxf(_muz_c.g, _muz_c.b))
		_flash_d = Vector3(_muz_side * .8, .15, 2.2).normalized()
	flash.visible = fe > 0.01
	flash.light_energy = fe
	if flash.visible:
		flash.transform = Transform3D(Basis.looking_at(-_flash_d, Vector3.UP if absf(_flash_d.y) < 0.99 else Vector3.RIGHT), Vector3.ZERO)
	if kind != s.kind:
		kind = s.kind
		var ipc := kind == "ifgt"
		RenderingServer.global_shader_parameter_set("cab_accent", Vector4(1.0, 0.42, 0.10, 1) if ipc else Vector4(0.16, 0.82, 1.0, 1))
		RenderingServer.global_shader_parameter_set("cab_tint", Vector4(1.25, 1.02, 0.88, 1) if ipc else Vector4(0.92, 1.0, 1.15, 1))
		fill.light_color = Color("ff8a3c") if ipc else Color("35c8ff")
	RenderingServer.global_shader_parameter_set("cab_state", Vector4(power, 1.0 if low > 0.0 else (0.7 if battle.gt - float(P["last_hit"]) < 0.6 else 0.0), low, 0.0))
	fill.light_energy = 0.10 * power
	_rig(dt, P)
	var c := maxf(crack_t, .35 + low * .4 if low > .05 else 0.0)
	crack += (c - crack) * minf(1.0, dt * (14.0 if c > crack else 3.0))
	glass.set_shader_parameter("sun", sun)
	glass.set_shader_parameter("sun_k", sun_k)
	glass.set_shader_parameter("crack", crack)
	glass.set_shader_parameter("flash", Vector3(flash.light_color.r, flash.light_color.g, flash.light_color.b) * minf(.5, fe * .12))
	fire_l.shadow_enabled = fire_boost > 0.0 and preset < 2
	fire_l.position = Vector3(0.3, -0.55, 0.5) if fire_boost <= 0.0 else Vector3(sin(pov.t * 13.0) * .12, -.52 + .04 * sin(pov.t * 21.0), .52)
	fire_l.light_energy = fire_boost if fire_boost > 0.0 else low * maxf(0.0, .25 + .2 * Pov.noise(pov.t * 9.0, 4.0))
	if dt > 0.0:
		if not dying:
			_sounds(dt, low)
		if low > .25 and not dying:
			_spark_t -= dt
			if _spark_t < 0.0:
				_spark_t = randf_range(.8, 3.0) / (.4 + low)
				sparks(Vector3(randf_range(-.55, .55), randf_range(-.5, -.3), randf_range(.6, .85)), 16, .8)
		var v := (P["vel"] as Vector3).length()   # 高速時微塵掠過艙罩
		if v > 120.0 and dust_on and not dying:
			_dust += dt * minf(46.0, v * .11)
			while _dust > 1.0:
				_dust -= 1.0
				var a := randf() * TAU
				var r := randf_range(1.3, 7.0)
				nfx.emit(Vector3(cos(a) * r, sin(a) * r, 42), Vector3(0, 0, -v * .55), Color(.22, .25, .32), randf_range(.012, .035), 1.1)
	nfx.update(dt)
	_mfd_t += 0.016 if dt <= 0.0 else dt
	if _mfd_t > 0.05:
		_mfd_t = 0.0
		mfd.queue_redraw()
		mfd_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

var power := 1.0
var dust_on := true
func _rig(dt: float, P: Dictionary) -> void:   # 操縱桿、扳機、油門、踏板
	var w: Vector3 = P["w"]
	var live: bool = battle.control and not battle.bpaused and not battle.dying()
	var a := 1.0 - exp(-dt * 16.0)
	ctrl["sx"] += (clampf(w.x, -1.7, 1.7) * 0.15 - ctrl["sx"]) * a
	ctrl["sz"] += (clampf(-w.y * 0.14 + w.z * 0.10, -0.3, 0.3) - ctrl["sz"]) * a
	ctrl["tr"] += ((1.0 if live and battle.is_firing() else 0.0) - ctrl["tr"]) * (1.0 - exp(-dt * 40.0))
	ctrl["th"] += (P["thr"] + (0.18 if P["boost"] else 0.0) - ctrl["th"]) * (1.0 - exp(-dt * 9.0))
	ctrl["pl"] += ((1.0 if live and Input.is_physical_key_pressed(KEY_A) else 0.0) - ctrl["pl"]) * a
	ctrl["pr"] += ((1.0 if live and Input.is_physical_key_pressed(KEY_D) else 0.0) - ctrl["pr"]) * a
	if not nodes.has("Stick") or not nodes.has("Throttle"):
		return
	var st: Node3D = nodes["Stick"]
	var th: Node3D = nodes["Throttle"]
	st.basis = Basis(Vector3.RIGHT, ctrl["sx"]) * Basis(Vector3.BACK, ctrl["sz"])
	(nodes["Trigger"] as Node3D).rotation.x = ctrl["tr"] * 0.28
	th.position.z = (rest["Throttle"] as Vector3).z + (ctrl["th"] - 0.5) * 0.15
	th.rotation.x = (ctrl["th"] - 0.5) * 0.25
	(nodes["Pedal_L"] as Node3D).position.z = (rest["Pedal_L"] as Vector3).z + ctrl["pl"] * 0.05
	(nodes["Pedal_R"] as Node3D).position.z = (rest["Pedal_R"] as Vector3).z + ctrl["pr"] * 0.05
	if has_hands and not battle.walking():
		hands.update(dt, st.transform, th.transform, ctrl["tr"], pov.t, pov.shake_k)
