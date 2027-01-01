class_name RiftArmy
extends Node3D
## 鐵騎部隊：行為與姿勢都在 C++（rift.hpp 的 army_*），這裡只把 17 個關節的批次交給 MultiMesh
const PART := ["s_hip", "s_torso", "s_head", "s_wing", "s_wing", "s_uarm", "s_uarm", "s_farm", "s_farm", "s_hand", "s_hand", "s_thigh", "s_thigh", "s_shin", "s_shin", "s_foot", "s_foot"]
const POSES := ["idle", "aim", "r_wind", "r_punch", "l_hook", "kick_wind", "kick", "dead", "kneel", "hover", "upper", "fly", "fly_punch", "steal", "steal_hand", "steal_squat", "dead_side", "dead_kneel", "reload", "help"]
const CAP := 160
var mms: Array = []
var mis: Array = []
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
	mat = w.prop_mat()
	mat.set_shader_parameter("glow_k", 4.0)
	for u in range(8):   # 款式×2＋細節級
		var g := u % 2
		var skin := int(u / 2.0)
		var ma := mat
		if skin > 0:
			ma = w.prop_mat()
			ma.set_shader_parameter("glow_k", 4.0)
			RiftSam.skin_mat(ma, skin)
		for q in range(17):
			var nm := RiftSam.skin_mesh(PART[q], skin) if skin != 3 or q != 3 else "sc_cannon"
			var me: ArrayMesh = w.models[nm][g + 1]
			if q >= 4 and q % 2 == 0:
				me = flip(me)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = me
			mm.instance_count = [CAP, 40, 40, 64][skin]   # 和 rift.hpp 的 CP 一致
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
	var c: PackedInt32Array = r[136]
	for i in range(136):
		var n: int = c[int(i / 17.0)]
		(mms[i] as MultiMesh).visible_instance_count = n
		(mis[i] as MultiMeshInstance3D).visible = n > 0   # 沒有人用的批次整個關掉，不然每批仍要送一次繪製
		if n > 0:
			(mms[i] as MultiMesh).buffer = r[i]
	var s: PackedFloat32Array = r[137]
	if solo != null and solo.is_visible_in_tree():
		s.append_array(core.blobs(PackedVector3Array([(solo.j["l_foot"] as Node3D).global_position, (solo.j["r_foot"] as Node3D).global_position, (solo.j["hip"] as Node3D).global_position])))
	var k := mini(int(s.size() / 16.0), SHADE)
	s.resize(SHADE * 16)
	shade.visible_instance_count = k
	if k > 0:
		shade.buffer = s
