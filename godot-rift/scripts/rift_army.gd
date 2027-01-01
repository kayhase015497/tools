class_name RiftArmy
extends Node3D
## 鐵騎部隊：行為與姿勢都在 C++（rift.hpp 的 army_*），這裡只把 17 個關節的批次交給 MultiMesh
const PART := ["s_hip", "s_torso", "s_head", "s_wing", "s_wing", "s_uarm", "s_uarm", "s_farm", "s_farm", "s_hand", "s_hand", "s_thigh", "s_thigh", "s_shin", "s_shin", "s_foot", "s_foot"]
const POSES := ["idle", "aim", "r_wind", "r_punch", "l_hook", "kick_wind", "kick", "dead", "kneel", "hover", "upper", "fly"]
const CAP := 160
var mms: Array = []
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
	for g in range(2):
		for q in range(17):
			var me: ArrayMesh = w.models[PART[q]][g + 1]
			if q >= 4 and q % 2 == 0:
				me = flip(me)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = me
			mm.instance_count = CAP
			mm.visible_instance_count = 0
			mm.custom_aabb = AABB(Vector3(-500, -100, -800), Vector3(1000, 900, 1800))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = mat
			if g == 1:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			mms.append(mm)
	var P := PackedFloat32Array()
	for p in POSES:
		var d: Dictionary = RiftSam.full(p)
		for j in RiftSam.JN:
			var v: Vector3 = d.get(j, Vector3.ZERO)
			P.append_array([v.x, v.y, v.z])
	core.army_setup(P)

func draw(core, cam: Vector3, pl: PackedFloat32Array) -> void:
	var r: Array = core.army_draw(cam, pl, CAP, 26.0)
	if r.is_empty():
		return
	var c: PackedInt32Array = r[34]
	for i in range(34):
		var n: int = c[int(i / 17.0)]
		(mms[i] as MultiMesh).visible_instance_count = n
		if n > 0:
			(mms[i] as MultiMesh).buffer = r[i]
