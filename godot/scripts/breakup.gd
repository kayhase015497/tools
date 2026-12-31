class_name Breakup
extends Node3D
@warning_ignore_start("confusable_local_declaration")   # 刻意的寫法，不必提醒（真正的錯誤才看得到）
## 艦艇斷裂：血量歸零後，用 Blender 預先切好的斷片 GLB（tools-src/blender/space-war/fracture_ships.py）取代完整艦。
## 每塊以簡單積分運動（初速＝艦速＋由艦心向外的分離速度，亂數角速度），斷面（break_face 材質）燃燒餘燼 1→0（約 7 秒），
## 沿斷面放餘燼粒子；餘燼顏色依陣營（聯軍橘、軍團紫）。
## 用法：Breakup.spawn(parent, ship_kind, ship_xform_without_center_offset, ship_velocity, style, hull_materials)
##   hull_materials：{材質名: ShaderMaterial}（艦隊已轉成 POM 的材質），斷片外表沿用，與完整艦一致。
const Lighting = preload("res://scripts/lighting.gd")

const FRAG_DIR := "res://assets/models/frag/"
const SHIP_DIR := "res://assets/models/"
static var segs := {}      # 艦種 → {plans: {A: [切面編號…]}}：模型檔已切成 6 段（名稱結尾 _0…_5），依方案分組

# Build 68：斷片模型在標題畫面就用背景執行緒載好並一直留著。原本第一次斷裂才從硬碟載入（一次凍結 70～240 毫秒），殘骸消失後又被釋放、下次重載
static var _scenes := {}
static func preload_all() -> void:
	for f in DirAccess.get_files_at(FRAG_DIR):
		var p := FRAG_DIR + f.trim_suffix(".import").trim_suffix(".remap")
		if p.ends_with(".glb") and not _scenes.has(p):
			_scenes[p] = null
			ResourceLoader.load_threaded_request(p)
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/frag_planes.json"))
	if j is Dictionary:
		segs = j
	for k in segs:   # 重建艦的碎塊就是完整模型的 6 段，不另存檔
		var p := SHIP_DIR + (k as String) + ".glb"
		if not _scenes.has(p) and ResourceLoader.exists(p):
			_scenes[p] = null
			ResourceLoader.load_threaded_request(p)
	_shader = load("res://shaders/ship_break.gdshader")
	_det = Cabin.mip("res://assets/tex/detail.png")
	Explosion._prep()

static var _shader: Shader
static var _det: Texture2D

## Build 71：這個斷片載好了沒。還在背景載入時不能硬拿，會讓整個畫面停下來等（量到一次 60 毫秒）
static func _loaded(p: String) -> bool:
	return _scenes.get(p) != null or ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_IN_PROGRESS

static func _scene(p: String) -> PackedScene:
	if _scenes.get(p) == null:
		_scenes[p] = ResourceLoader.load_threaded_get(p) if ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE else load(p)
	return _scenes[p]

## 每幀收一個已經載好的，免得第一次用到時才等
static func poll() -> void:
	for p in _scenes:
		if _scenes[p] == null and ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_LOADED:
			_scenes[p] = ResourceLoader.load_threaded_get(p)
			return

class Chunk:
	var node: Node3D
	var vel: Vector3
	var ang: Vector3

# ───── 殘骸效能保護 ─────
# 同時存在的斷裂組數上限（超過時最舊的一組在 1.2 秒內縮小消失）；離鏡頭很遠的斷裂組直接略過餘燼／火焰／煙；
# 存活 20 秒後最後 4 秒縮小淡出，大戰後不會到處飄著殘骸。
static var MAX_ACTIVE := 14
static var active: Array = []
static var LIFETIME := 60.0
const FAR_NO_FX := 16000.0
const FAR_REMOVE := 40000.0

var chunks: Array[Chunk] = []
var age := 0.0
var killed := -1.0
var fx_nodes: Array = []
var fx_on := true
var dead := false          # 給 hull_damage.gd 判斷這一列能不能回收
var st: Dictionary = {}    # 結構破壞的遮罩（hull_struct.gd）
var dmg_v := 0.0           # 損傷 ＋ 4×列號；損傷 2→3＝燈光熄滅
var hull: Array = []       # 外殼網格

## Build 71：標題畫面閒著時，在鏡頭前放一組小到看不見的斷裂（兩陣營各一），讓著色器與粒子先準備好；開戰後第一次斷裂就不會頓
static var _warm := 0
static func warm(parent: Node3D, cam: Camera3D, mats_of: Callable) -> void:
	if _warm >= 2 or cam == null:
		return
	for p in _scenes:
		if _scenes[p] == null:   # 還沒全部載好
			return
	var g := spawn(parent, ["frigate", "whale"][_warm], Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1e-4), cam.global_position - cam.global_basis.z * 40.0), Vector3.ZERO, _warm, mats_of.call(["frig", "whale"][_warm]))
	_warm += 1
	if g != null:
		get_tree_delay_node(g, 0.4, g.queue_free)

static func _get_break_material(ember: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader if _shader != null else load("res://shaders/ship_break.gdshader")
	m.set_shader_parameter("detail_tex", _det if _det != null else Cabin.mip("res://assets/tex/detail.png"))
	m.set_shader_parameter("ember_color", Vector3(ember.r, ember.g, ember.b))
	m.set_shader_parameter("burn_override", 1.0)
	return m

static func _collect(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_collect(c, out)

static func spawn(parent: Node, kind: String, xf: Transform3D, ship_vel: Vector3, style: int, hull_mats: Dictionary, plan: String = "", ship = null) -> Breakup:
	var plans := ["A", "B", "C"]
	if plan == "":
		plan = plans[randi() % plans.size()]
	var seg := segs.has(kind)
	if seg and not _loaded(SHIP_DIR + kind + ".glb"):
		return null
	var mid := "_caps_" if seg else "_frag_"
	var path := FRAG_DIR + kind + mid + plan + ".glb"
	if not _scenes.has(path) and not ResourceLoader.exists(path):
		return null
	if not _loaded(path):   # 這個方案還沒載好：換同艦種已經載好的，都沒有就只放爆炸
		path = ""
		for q in plans:
			var alt: String = FRAG_DIR + kind + mid + q + ".glb"
			if _scenes.has(alt) and _loaded(alt):
				path = alt
				plan = q
				break
		if path == "":
			return null
	var ember := Color(0.72, 0.3, 1.0) if style == 1 else Color(1.0, 0.3, 0.06)
	var root := Breakup.new()
	parent.add_child(root)   # 先放在原點以模型座標處理，最後才套上艦艇的世界變換
	var sc := xf.basis.get_scale().x
	var cam := parent.get_viewport().get_camera_3d() if parent.get_viewport() else null
	if cam != null and cam.global_position.distance_to(xf.origin) > FAR_REMOVE:
		root.queue_free()
		return null
	active.append(root)
	if ship != null:
		root.dmg_v = parent.hdmg.to_wreck(ship, root, kind + "_frag_" + plan)
	while active.size() > MAX_ACTIVE:
		var old = active.pop_front()
		if is_instance_valid(old):
			(old as Breakup).kill()
	var scene := _scene(path).instantiate() as Node3D
	root.add_child(scene)
	var meshes: Array = []
	_collect(scene, meshes)
	var groups := {}
	if seg:
		var whole := _scene(SHIP_DIR + kind + ".glb").instantiate() as Node3D
		root.add_child(whole)
		var hm: Array = []
		_collect(whole, hm)
		var cuts: Array = segs[kind]["plans"][plan]
		for mi in hm:
			var a_ := int((mi as Node).name.get_slice("_", (mi as Node).name.get_slice_count("_") - 1))
			var gi := 0
			for c_ in cuts:
				if a_ > int(c_):
					gi += 1
			var gk := "FRAG%d" % gi
			if not groups.has(gk):
				groups[gk] = []
			groups[gk].append(mi)
	for mi in meshes:
		var nm: String = (mi as Node).name
		var key := nm.substr(0, nm.find("_")) if nm.find("_") > 0 else nm   # FRAG0_xxx → FRAG0
		if not groups.has(key):
			groups[key] = []
		groups[key].append(mi)
	if seg:
		meshes.clear()
		for key in groups:
			meshes.append_array(groups[key])
	var bmat := _get_break_material(ember)
	# 以所有斷片的總 AABB 中心當作艦心
	var total := AABB()
	var first := true
	for mi in meshes:
		var a: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		total = a if first else total.merge(a)
		first = false
	var ship_center := total.get_center()
	bmat.set_shader_parameter("ship_len", total.size.z)
	var span_w := maxf(total.size.length() * sc, 1.0)   # 世界尺度的艦體尺寸
	for key in groups.keys():
		var holder := Node3D.new()
		var box := AABB()
		var f2 := true
		for mi in groups[key]:
			var a2: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			box = a2 if f2 else box.merge(a2)
			f2 = false
		var cen := box.get_center()
		root.add_child(holder)
		holder.position = cen
		for mi in groups[key]:
			var mnode := mi as MeshInstance3D
			var gt := mnode.global_transform
			mnode.get_parent().remove_child(mnode)
			holder.add_child(mnode)
			mnode.transform = Transform3D(Basis.IDENTITY, -cen) * gt
			var mesh := mnode.mesh
			for si in range(mesh.get_surface_count()):   # 只換材質、不複製網格（複製要把資料從顯示卡讀回來）
				var sm := mesh.surface_get_material(si)
				var nm2: String = sm.resource_name if sm != null else ""
				mnode.set_instance_shader_parameter("c_off", gt.origin)
				if nm2 == "break_face":
					mnode.set_surface_override_material(si, bmat)
				elif hull_mats.has(nm2):
					mnode.set_surface_override_material(si, hull_mats[nm2])
					if root.dmg_v > 0.0:
						mnode.set_instance_shader_parameter("c_dmg", root.dmg_v)
						if not root.hull.has(mnode):
							root.hull.append(mnode)
		if not root.st.is_empty() and parent.hst.guts.has(ship.kind):   # 缺口裡要看得到同一副骨架：用斷口面切成屬於這一塊的部分
			var gd: Dictionary = parent.hst.guts[ship.kind]
			var gm := MeshInstance3D.new()
			gm.mesh = gd["mesh"]
			gm.material_override = parent.hst.guts_mat
			gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var clip := 0.0
			var ci := 0
			for q in parent.hdmg.cuts.get(kind + "_frag_" + plan, []).slice(0, 3):
				clip += (1.0 if (cen - Vector3(q[0], q[1], q[2])).dot(Vector3(q[3], q[4], q[5])) > 0.0 else 2.0) * pow(4.0, ci)
				ci += 1
			holder.add_child(gm)
			gm.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(gd["k"])), -cen)
			gm.set_instance_shader_parameter("c_clip", clip)
			gm.set_instance_shader_parameter("c_dmg", root.dmg_v)
			root.hull.append(gm)
		var c := Chunk.new()
		c.node = holder
		var out_dir := (cen - ship_center)
		var span := span_w
		var vw := ship_vel + (xf.basis * out_dir).normalized() * span * randf_range(0.012, 0.03) + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * span * 0.004
		c.vel = xf.basis.inverse() * vw   # 世界速度 → 模型座標（父節點有縮放）
		c.ang = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * randf_range(0.12, 0.45)
		root.chunks.append(c)
		# 斷面餘燼粒子：由塊質心向外飄，持續 ~3 秒
		var ep := GPUParticles3D.new()
		ep.amount = 70
		ep.lifetime = 3.2
		ep.explosiveness = 0.0
		ep.local_coords = false
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = box.size * sc * 0.35
		pm.direction = Vector3.ZERO
		pm.spread = 180.0
		pm.initial_velocity_min = span * 0.002
		pm.initial_velocity_max = span * 0.012
		pm.gravity = Vector3.ZERO
		pm.scale_min = 0.5
		pm.scale_max = 1.3
		var g := Gradient.new()
		g.set_color(0, Color(ember.r, ember.g + 0.25, ember.b + 0.1, 1.0))
		g.set_color(1, Color(ember.r * 0.5, ember.g * 0.1, ember.b * 0.5, 0.0))
		var gt := GradientTexture1D.new()
		gt.gradient = g
		pm.color_ramp = gt
		ep.process_material = pm
		var qm := QuadMesh.new()
		qm.size = Vector2(span * 0.006, span * 0.006)
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		sm.vertex_color_use_as_albedo = true
		sm.albedo_color = Color(4, 4, 4, 1)
		qm.material = sm
		ep.draw_pass_1 = qm
		holder.add_child(ep)
		ep.emitting = true
		root.fx_nodes.append(ep)
		# 火焰：斷面持續噴出的小火舌（用爆炸的火球著色器，聯軍橘／軍團紫），前 ~4 秒
		var fmat := Explosion._fire_mat.duplicate() as ShaderMaterial if Explosion._fire_mat != null else null
		if fmat == null:
			Explosion._prep()
			fmat = Explosion._fire_mat.duplicate() as ShaderMaterial
		if style == 1:
			fmat.set_shader_parameter("cool_color", Vector3(0.22, 0.04, 0.45))
			fmat.set_shader_parameter("mid_color", Vector3(0.62, 0.22, 1.0))
			fmat.set_shader_parameter("hot_color", Vector3(2.0, 1.55, 2.4))
		fmat.set_shader_parameter("intensity", 1.6)
		var flame := Explosion._quad_particles(fmat, 14, 1.1, span * 0.09, box.size.length() * sc * 0.18, 0.0, span * 0.012, [Vector2(0, 0.4), Vector2(0.3, 1.0), Vector2(1, 0.2)])
		flame.one_shot = false
		flame.explosiveness = 0.0
		flame.randomness = 0.8
		holder.add_child(flame)
		flame.emitting = true
		root.fx_nodes.append(flame)
		get_tree_delay_node(flame, 13.0, func(): flame.emitting = false)
		# 細煙尾跡：黑色細煙，跟著斷片
		var smat := Explosion._smoke_mat.duplicate() as ShaderMaterial
		smat.set_shader_parameter("center", cen)
		smat.set_shader_parameter("radius", span * 0.5)
		if style == 1:
			smat.set_shader_parameter("fire_color", Vector3(0.62, 0.25, 1.0))
			smat.set_shader_parameter("smoke_color", Vector3(0.03, 0.02, 0.05))
		smat.set_shader_parameter("shift", 0.0)
		var trail := Explosion._quad_particles(smat, 12, 4.0, span * 0.1, box.size.length() * sc * 0.1, 0.0, span * 0.006, [Vector2(0, 0.3), Vector2(0.4, 1.0), Vector2(1, 1.4)])
		trail.one_shot = false
		trail.explosiveness = 0.0
		trail.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
		holder.add_child(trail)
		trail.emitting = true
		root.fx_nodes.append(trail)
	root.transform = xf
	# Build 56：內部火光——斷口之間的即時光源，隨燃燒閃爍、逐漸熄滅
	if cam != null and cam.global_position.distance_to(xf.origin) < 9000.0:
		var fl_ := OmniLight3D.new()
		fl_.light_color = Color(ember.r, ember.g + 0.15, ember.b)
		fl_.omni_range = span_w * 0.9 / maxf(sc, 1e-4) * sc
		fl_.omni_attenuation = 1.2
		fl_.position = ship_center
		root.add_child(fl_)
		var lt := root.create_tween()
		lt.tween_method(func(v: float): fl_.light_energy = v * v * 7.0 * (0.75 + 0.25 * sin(v * 260.0) * sin(v * 97.0)), 1.0, 0.0, 14.0)
		lt.tween_callback(fl_.queue_free)
	Lighting.mark_caster(root)   # 斷片投影（粒子不受影響）
	# 斷面燃燒餘燼：1 → 0（約 7 秒）
	var tw := root.create_tween()
	tw.tween_method(func(v: float): bmat.set_shader_parameter("burn_override", v), 1.0, 0.0, 21.0).set_trans(Tween.TRANS_SINE)
	return root

static func get_tree_delay_node(node: Node, sec: float, fn: Callable) -> void:
	# 用綁在節點上的 tween：節點先被釋放時回呼會一起取消（SceneTree 計時器會照樣呼叫，噴「Lambda capture was freed」）
	var tw := node.create_tween()
	tw.tween_interval(maxf(sec, 0.001))
	tw.tween_callback(fn)

func kill() -> void:   # 預算超限：1.2 秒內縮小消失
	if killed < 0.0:
		killed = age

func _exit_tree() -> void:
	dead = true
	active.erase(self)

func _process(dt: float) -> void:
	age += dt
	if dmg_v > 0.0 and age - dt < 2.0:   # 餘電閃幾下後全滅
		for m in hull:
			(m as MeshInstance3D).set_instance_shader_parameter("c_dmg", dmg_v + minf(age * 0.55, 0.99))
	var sc_fade := 1.0
	if killed >= 0.0:
		sc_fade = clampf(1.0 - (age - killed) / 1.2, 0.0, 1.0)
	elif age > LIFETIME - 6.0:
		sc_fade = clampf((LIFETIME - age) / 6.0, 0.0, 1.0)
	if sc_fade <= 0.0:
		queue_free()
		return
	# 距離略過特效（遠離鏡頭的斷裂組不放餘燼／火焰／煙）
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	if cam != null and chunks.size() > 0:
		var d := cam.global_position.distance_to(chunks[0].node.global_position)
		var want := d < FAR_NO_FX and age < 24.0
		if want != fx_on:
			fx_on = want
			for n in fx_nodes:
				if is_instance_valid(n) and not want:
					(n as GPUParticles3D).emitting = false
		if d > FAR_REMOVE:
			queue_free()
			return
	for c in chunks:
		c.node.position += c.vel * dt
		c.node.rotate(c.ang.normalized(), c.ang.length() * dt)
		c.node.scale = Vector3.ONE * sc_fade
