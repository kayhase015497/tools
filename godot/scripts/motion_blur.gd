class_name MotionBlur
extends CompositorEffect

var strength := 0.0
var skip := false      # 切鏡頭的那一幀不模糊
var rd: RenderingDevice
var sh: RID
var pipe: RID
var smp: RID
var prev := Transform3D.IDENTITY
var has_prev := false
var t := 0.0

func _init() -> void:
	effect_callback_type = CompositorEffect.EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color = true
	access_resolved_depth = true
	rd = RenderingServer.get_rendering_device()
	RenderingServer.call_on_render_thread(_setup)

func _setup() -> void:
	if rd == null:
		return
	var sp := (load("res://shaders/motion_blur.glsl") as RDShaderFile).get_spirv()
	if sp.compile_error_compute != "":
		push_error(sp.compile_error_compute)
		return
	sh = rd.shader_create_from_spirv(sp)
	pipe = rd.compute_pipeline_create(sh)
	var st := RDSamplerState.new()
	st.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	st.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	smp = rd.sampler_create(st)

func _notification(w: int) -> void:
	if w == NOTIFICATION_PREDELETE and rd != null:
		if sh.is_valid():
			rd.free_rid(sh)
		if smp.is_valid():
			rd.free_rid(smp)

func _render_callback(_type: int, data: RenderData) -> void:
	if rd == null or not pipe.is_valid():
		return
	var b := data.get_render_scene_buffers() as RenderSceneBuffersRD
	var sd := data.get_render_scene_data() as RenderSceneDataRD
	if b == null or sd == null:
		return
	var cur := sd.get_cam_transform()
	var old := prev
	prev = cur
	var ok := has_prev and not skip and cur.origin.distance_to(old.origin) < 400.0
	has_prev = true
	skip = false
	if not ok or strength <= 0.01:
		return
	var size := b.get_internal_size()
	if size.x == 0 or size.y == 0:
		return
	var P := sd.get_cam_projection()
	# 引擎傳來的是反轉深度的投影矩陣，get_z_near／get_z_far 會得到 -1 與 1（整個畫面被當成貼在鏡頭前，一前進就全糊）；深度改由矩陣元素直接還原
	var bt := old.basis.transposed()
	var B := bt * cur.basis
	var o := bt * (cur.origin - old.origin)   # 先相減再旋轉：公里級座標也不失準
	t = fmod(t + 0.618, 1.0)
	var pc := PackedFloat32Array([B.x.x, B.y.x, B.z.x, o.x, B.x.y, B.y.y, B.z.y, o.y, B.x.z, B.y.z, B.z.z, o.z, P.x.x, absf(P.y.y), P.w.z, P.z.z, size.x, size.y, strength, t]).to_byte_array()
	if not b.has_texture("mblur", "tmp"):
		b.create_texture("mblur", "tmp", RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT, RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
	var tmp := b.get_texture("mblur", "tmp")
	var col := b.get_color_layer(0)
	var dep := b.get_depth_layer(0)
	var l := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(l, pipe)
	for k in range(2):   # 先模糊到暫存、再寫回
		if k == 1:
			rd.compute_list_add_barrier(l)
			pc.encode_float(18 * 4, -1.0)
		rd.compute_list_bind_uniform_set(l, _set_of(col if k == 0 else tmp, dep, tmp if k == 0 else col), 0)
		rd.compute_list_set_push_constant(l, pc, pc.size())
		rd.compute_list_dispatch(l, ceili(size.x / 8.0), ceili(size.y / 8.0), 1)
	rd.compute_list_end()

func _set_of(src: RID, dep: RID, dst: RID) -> RID:
	var us: Array[RDUniform] = []
	for q in [[0, src], [1, dep]]:
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		u.binding = q[0]
		u.add_id(smp)
		u.add_id(q[1])
		us.append(u)
	var ud := RDUniform.new()
	ud.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	ud.binding = 2
	ud.add_id(dst)
	us.append(ud)
	return UniformSetCacheRD.get_cache(sh, 0, us)
