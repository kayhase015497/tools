class_name RiftArmy
extends Node3D
## 鐵騎部隊：行為與姿勢都在 C++（rift.hpp 的 army_*），這裡只把 17 個關節的批次交給 MultiMesh
const PART := ["s_hip", "s_torso", "s_head", "s_wing", "s_wing", "s_uarm", "s_uarm", "s_farm", "s_farm", "s_hand", "s_hand", "s_thigh", "s_thigh", "s_shin", "s_shin", "s_foot", "s_foot"]
const POSES := ["idle", "aim", "r_wind", "r_punch", "l_hook", "kick_wind", "kick", "dead", "kneel", "hover", "upper", "fly", "fly_punch", "steal", "steal_hand", "steal_squat", "dead_side", "dead_kneel", "reload", "help"]
const CAP := 160
var mms: Array = []
var mis: Array = []
var ims: Array = []            # 骨架貼圖
var txs: Array = []
var rows: Array = []           # 兩幀輪流的列號
var mat: ShaderMaterial

static func flip(m: ArrayMesh) -> ArrayMesh:   # 左右鏡射（MultiMesh 不能用負縮放）
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in range(v.size()):
		v[i].x = -v[i].x
		n[i].x = -n[i].x
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in range(0, ix.size(), 3):
		var t := ix[i]
		ix[i] = ix[i + 1]
		ix[i + 1] = t
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_INDEX] = ix
	var o := ArrayMesh.new()
	o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, m.surface_get_format(0))
	return o

func setup(w: RiftWorld, core) -> void:
	for u in range(8):   # 款式×2＋細節級。每批一個合併網格（R51：以前每個零件一批，共 136 批）
		var g := u % 2
		var skin := int(u / 2.0)
		var ma := w.prop_mat()
		ma.shader = load("res://shaders/rift_army.gdshader")
		ma.set_shader_parameter("glow_k", 4.0)
		RiftSam.skin_mat(ma, skin)
		if u == 0:
			mat = ma
		var V := PackedVector3Array()
		var N := PackedVector3Array()
		var U := PackedVector2Array()
		var C0 := PackedFloat32Array()
		var I := PackedInt32Array()
		for q in range(17):
			var nm := RiftSam.skin_mesh(PART[q], skin) if skin != 3 or q != 3 else "sc_cannon"
			var me: ArrayMesh = w.models[nm][g + 1]
			if q >= 4 and q % 2 == 0:
				me = flip(me)
			var a := me.surface_get_arrays(0)
			var at := V.size()
			V.append_array(a[Mesh.ARRAY_VERTEX])
			N.append_array(a[Mesh.ARRAY_NORMAL])
			C0.append_array(a[Mesh.ARRAY_CUSTOM0])
			for k in range(V.size() - at):
				U.append(Vector2(q, 0))
			for k in (a[Mesh.ARRAY_INDEX] as PackedInt32Array):
				I.append(k + at)
		var A := []
		A.resize(Mesh.ARRAY_MAX)
		A[Mesh.ARRAY_VERTEX] = V
		A[Mesh.ARRAY_NORMAL] = N
		A[Mesh.ARRAY_TEX_UV] = U
		A[Mesh.ARRAY_CUSTOM0] = C0
		A[Mesh.ARRAY_INDEX] = I
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		var cap: int = [CAP, 40, 40, 64][skin]   # 和 rift.hpp 的 CP 一致
		var im := Image.create(68, cap * 2, false, Image.FORMAT_RGBAF)
		var tx := ImageTexture.create_from_image(im)
		ma.set_shader_parameter("bones", tx)
		ims.append(im)
		txs.append(tx)
		var two: Array = []
		for h in range(2):
			var b := PackedFloat32Array()
			for k in range(cap):
				b.append_array([1, 0, 0, k + h * cap, 0, 1, 0, 0, 0, 0, 1, 0])
			two.append(b)
		rows.append(two)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = cap
		mm.visible_instance_count = 0
		mm.custom_aabb = AABB(Vector3(-500, -100, -800), Vector3(1000, 900, 1800))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = ma
		if g == 1:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mms.append(mm)
		mis.append(mi)
	shade = MultiMesh.new()   # 腳底接觸陰影
	shade.transform_format = MultiMesh.TRANSFORM_3D
	shade.use_custom_data = true
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	shade.mesh = pm
	shade.instance_count = SHADE
	shade.visible_instance_count = 0
	shade.custom_aabb = AABB(Vector3(-500, -100, -800), Vector3(1000, 900, 1800))
	var si := MultiMeshInstance3D.new()
	si.multimesh = shade
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/rift_contact.gdshader")
	sm.render_priority = -10
	si.material_override = sm
	si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(si)
	var P := PackedFloat32Array()
	for p in POSES:
		var d: Dictionary = RiftSam.full(p)
		for j in RiftSam.JN:
			var v: Vector3 = d.get(j, Vector3.ZERO)
			P.append_array([v.x, v.y, v.z])
	core.army_setup(P)

const SHADE := 400
var shade: MultiMesh
var solo: RiftSam              # 連段中的主角
func draw(core, cam: Vector3, pl: PackedFloat32Array) -> void:
	var r: Array = core.army_draw(cam, pl, CAP, 26.0)
	if r.is_empty():
		return
	var c: PackedInt32Array = r[8]
	for u in range(8):
		var n: int = c[u]
		(mms[u] as MultiMesh).visible_instance_count = n
		(mis[u] as MultiMeshInstance3D).visible = n > 0
		if n > 0:
			var im: Image = ims[u]
			im.set_data(68, im.get_height(), false, Image.FORMAT_RGBAF, r[u])
			(txs[u] as ImageTexture).update(im)
			(mms[u] as MultiMesh).buffer = rows[u][int(r[9])]
	var s: PackedFloat32Array = r[10]
	if solo != null and solo.is_visible_in_tree():
		s.append_array(core.blobs(PackedVector3Array([(solo.j["l_foot"] as Node3D).global_position, (solo.j["r_foot"] as Node3D).global_position, (solo.j["hip"] as Node3D).global_position])))
	var k := mini(int(s.size() / 16.0), SHADE)
	s.resize(SHADE * 16)
	shade.visible_instance_count = k
	if k > 0:
		shade.buffer = s
