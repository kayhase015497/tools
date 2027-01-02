class_name RiftVGeo
extends Node3D
@warning_ignore_start("integer_division")
## 岩石的虛擬幾何（R26，移植自太空戰 godot/scripts/vgeo.gd）：每顆 8.2 萬三角形切成叢集，由顯示卡依螢幕誤差挑細節、剔除看不到的叢集。
## 岩石不動，所以實例資料只上傳一次；每幀只更新鏡頭。沒有 RenderingDevice（無畫面、相容模式）時 ok＝false，由呼叫端用一般模型。
const TRI := 128
var ok := false
var rd: RenderingDevice
var head := {}
var tau := 1.2                # 容許的螢幕誤差（像素）
var shadow_far := 60.0
var _shader: RID
var _pipe: RID
var _cl: RID
var _in: RID
var _cam: RID
var _set0: RID
var _draws: Array = []
var _vt: ImageTexture
var _ct: ImageTexture

var cull := "res://shaders/vg_cull.glsl"   # 會動的（天上的蟲）換成自己的版本，實例直接給十六個數
var extra := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0])
func setup(path: String, inst: Dictionary, mat: ShaderMaterial) -> bool:   # inst：名稱 → [Transform3D…]（等比縮放）
	rd = RenderingServer.get_rendering_device()
	if rd == null or not FileAccess.file_exists(path) or "--no-vg" in OS.get_cmdline_user_args():
		return false
	var sp := (load(cull) as RDShaderFile).get_spirv()
	if sp.compile_error_compute != "":
		push_error(sp.compile_error_compute)
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	var hl := f.get_32()
	head = JSON.parse_string(f.get_buffer(hl).get_string_from_utf8())
	var nv := int(head["verts"])
	var nk := int(head["corners"])
	var nc := int(head["clusters"])
	var z: Array = head["z"]
	var vb := f.get_buffer(int(z[0])).decompress(nv * 32, FileAccess.COMPRESSION_ZSTD)
	var kb := f.get_buffer(int(z[1])).decompress(nk * 4, FileAccess.COMPRESSION_ZSTD)
	var cb := f.get_buffer(int(z[2])).decompress(nc * 80, FileAccess.COMPRESSION_ZSTD)
	var vh := int(ceil(nv / 2048.0))
	vb.resize(vh * 4096 * 16)
	_vt = ImageTexture.create_from_image(Image.create_from_data(4096, vh, false, Image.FORMAT_RGBAF, vb))
	var kh := int(ceil(nk / 4096.0))
	kb.resize(kh * 4096 * 4)
	_ct = ImageTexture.create_from_image(Image.create_from_data(4096, kh, false, Image.FORMAT_RF, kb))
	mat.set_shader_parameter("vg_verts", _vt)
	mat.set_shader_parameter("vg_corners", _ct)
	_shader = rd.shader_create_from_spirv(sp)
	_pipe = rd.compute_pipeline_create(_shader)
	_cl = rd.storage_buffer_create(cb.size(), cb)
	var D := PackedFloat32Array()
	var first := {}
	for k in inst:
		first[k] = D.size() / 16
		for t in inst[k]:
			if t is PackedFloat32Array:
				D.append_array(t)
				continue
			var b: Basis = (t as Transform3D).basis
			var o: Vector3 = (t as Transform3D).origin
			D.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, b.x.length(), fposmod(o.x * .37 + o.z * .71, 1.0), 0.0, 0.0])
	var ib := D.to_byte_array()
	_in = rd.storage_buffer_create(ib.size(), ib)
	var zero := PackedByteArray()
	zero.resize(160)
	_cam = rd.uniform_buffer_create(160, zero)
	_set0 = rd.uniform_set_create([_u(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 0, _cl), _u(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 1, _in), _u(RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, 2, _cam)], _shader, 0)
	var big := AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
	for k in inst:
		var s: Dictionary = head["models"][k]["surfaces"][0]
		var mesh := _dummy()
		mesh.surface_set_material(0, mat)
		var cap := 12000
		var mmr := RenderingServer.multimesh_create()
		RenderingServer.multimesh_allocate_data(mmr, cap, RenderingServer.MULTIMESH_TRANSFORM_3D, false, true, true)
		RenderingServer.multimesh_set_mesh(mmr, mesh.get_rid())
		RenderingServer.multimesh_set_custom_aabb(mmr, big)
		var ins := RenderingServer.instance_create2(mmr, get_world_3d().scenario)
		RenderingServer.instance_set_custom_aabb(ins, big)
		RenderingServer.instance_set_ignore_culling(ins, true)
		var cmd := RenderingServer.multimesh_get_command_buffer_rd_rid(mmr)
		var st := rd.uniform_set_create([_u(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 0, RenderingServer.multimesh_get_buffer_rd_rid(mmr)), _u(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 1, cmd)], _shader, 1)
		_draws.append({"mm": mmr, "inst": ins, "mesh": mesh, "set": st, "cmd": cmd, "pc": PackedInt32Array([int(s["first"]), int(s["count"]), first[k], (inst[k] as Array).size(), cap, 0, 0, 0]).to_byte_array(), "n": int(s["count"]) * (inst[k] as Array).size()})
	ok = true
	return true

func _u(t: int, b: int, r: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = t as RenderingDevice.UniformType
	u.binding = b
	u.add_id(r)
	return u
static func _dummy() -> ArrayMesh:   # 384 個頂點；真正的位置由著色器抓
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	for i in range(TRI * 3):
		v.append(Vector3(i % 3, (i / 3) % 5, i % 7) * .01)
		nn.append(Vector3.UP)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nn
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

func show_all(on: bool) -> void:
	for d in _draws:
		RenderingServer.instance_set_visible(d["inst"], on)
func step(cam: Camera3D, height: float) -> void:
	if not ok or cam == null:
		return
	var cb := PackedFloat32Array()
	for p in cam.get_frustum():
		cb.append_array([p.normal.x, p.normal.y, p.normal.z, p.d])
	var e := cam.global_position
	cb.append_array([e.x, e.y, e.z, 0.0, height * .5 / tan(deg_to_rad(cam.fov) * .5), tau, shadow_far, 1.0])
	cb.append_array(extra)
	RenderingServer.call_on_render_thread(_dispatch.bind(cb.to_byte_array()))
func _dispatch(cb: PackedByteArray) -> void:
	rd.buffer_update(_cam, 0, cb.size(), cb)
	var z := PackedInt32Array([0]).to_byte_array()
	for d in _draws:
		rd.buffer_update(d["cmd"], 4, 4, z)
	var l := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(l, _pipe)
	rd.compute_list_bind_uniform_set(l, _set0, 0)
	for d in _draws:
		rd.compute_list_bind_uniform_set(l, d["set"], 1)
		rd.compute_list_set_push_constant(l, d["pc"], 32)
		rd.compute_list_dispatch(l, int(ceil(int(d["n"]) / 64.0)), 1, 1)
	rd.compute_list_end()
func stats() -> int:   # 測試用：這一幀畫了幾個叢集
	var c := 0
	for d in _draws:
		c += rd.buffer_get_data(d["cmd"], 0, 20).to_int32_array()[1]
	return c
func _exit_tree() -> void:
	for d in _draws:
		RenderingServer.free_rid(d["inst"])
		RenderingServer.free_rid(d["mm"])
		if int(Engine.get_version_info()["hex"]) < 0x040800:   # 4.7 釋放批次時不會一起釋放間接指令緩衝；4.8 起會，再放一次就報錯
			RenderingServer.call_on_render_thread(rd.free_rid.bind(d["cmd"]))
	_draws.clear()
	ok = false
	if rd != null:
		for r in [_set0, _cl, _in, _cam, _pipe, _shader]:
			if (r as RID).is_valid():
				RenderingServer.call_on_render_thread(_free.bind(r))
func _free(r: RID) -> void:
	if rd.uniform_set_is_valid(r) or not r == _set0:
		rd.free_rid(r)
