class_name ContactAO
extends CompositorEffect
@warning_ignore_start("integer_division")   # 刻意的寫法，不必提醒（真正的錯誤才看得到）
## 接觸陰影（Build 77）：縫隙、轉角、零件交接處的自然暗部。在「不透明物件畫完、透明特效還沒畫」時計算，再由一張全螢幕方片乘上去。
## 退回方式：設定選單「接觸陰影」關閉（不計算、方片隱藏，畫面同 Build 76）。

var rd: RenderingDevice
var sh: RID
var pipe: RID
signal checked(ok: bool)   # 自我檢查：這張顯示卡讀不讀得到深度（只有座艙用：畫面裡一定有近物）
var check_n := -1
var smp: RID
var texs: Array[RID] = []
var tsize := Vector2i.ZERO
var out_tex := Texture2DRD.new()
var quad: MeshInstance3D
var sigma := 2.9
var rk := Vector4(0.075, 42.0, 0.0, 0.0)          # 近距比例、上限、遠距比例、上限（公尺）
var rq := Vector4(3200.0, 2.4e-7, 0.012, 0.02)   # 淡出距離、深度誤差、模糊容差（相對、絕對）

func _init() -> void:
	effect_callback_type = CompositorEffect.EFFECT_CALLBACK_TYPE_PRE_TRANSPARENT
	access_resolved_depth = true
	rd = RenderingServer.get_rendering_device()
	RenderingServer.call_on_render_thread(_setup)

## 掛到相機與場景；座艙用 near=true（公分級的儀表板＋公尺級的機庫）
static func attach(cam: Camera3D, world: Node, near: bool, env: WorldEnvironment = null) -> ContactAO:
	var fx := ContactAO.new()
	if near:
		fx.rk = Vector4(0.13, 0.16, 0.055, 3.0)
		fx.rq = Vector4(420.0, 1.0e-7, 0.03, 0.002)
		fx.sigma = 1.7
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/contact_ao_apply.gdshader")
	m.render_priority = -128
	m.set_shader_parameter("ao_tex", fx.out_tex)
	fx.quad = MeshInstance3D.new()
	fx.quad.mesh = QuadMesh.new()
	fx.quad.material_override = m
	fx.quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.quad.extra_cull_margin = 16384.0
	fx.quad.custom_aabb = AABB(Vector3.ONE * -1e6, Vector3.ONE * 2e6)
	fx.quad.visible = false
	world.add_child(fx.quad)
	var c: Compositor = env.compositor if env != null else cam.compositor
	if c == null:
		c = Compositor.new()
	var es := c.compositor_effects
	es.push_front(fx)
	c.compositor_effects = es
	if env != null:
		env.compositor = c
	else:
		cam.compositor = c
	return fx

func set_on(on: bool) -> void:
	enabled = on
	if not on:
		quad.visible = false

func _setup() -> void:
	if rd == null:
		return
	var sp := (load("res://shaders/contact_ao.glsl") as RDShaderFile).get_spirv()
	if sp.compile_error_compute != "":
		push_error(sp.compile_error_compute)
		return
	sh = rd.shader_create_from_spirv(sp)
	pipe = rd.compute_pipeline_create(sh)
	var st := RDSamplerState.new()   # 深度不可內插：用最近點
	smp = rd.sampler_create(st)

func _notification(w: int) -> void:
	if w == NOTIFICATION_PREDELETE and rd != null:
		out_tex.texture_rd_rid = RID()
		for t in texs:
			if t.is_valid():
				rd.free_rid(t)
		if smp.is_valid():
			rd.free_rid(smp)
		if sh.is_valid():
			rd.free_rid(sh)

func _publish(t: RID) -> void:   # 主執行緒：換上新尺寸的貼圖後才顯示
	out_tex.texture_rd_rid = t
	quad.visible = enabled

func _resize(size: Vector2i) -> void:
	var old := texs.duplicate()
	texs.clear()
	tsize = size
	var f := RDTextureFormat.new()
	f.width = size.x
	f.height = size.y
	f.format = RenderingDevice.DATA_FORMAT_R16G16_SFLOAT
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	for i in range(2):
		texs.append(rd.texture_create(f, RDTextureView.new()))
	_swap.call_deferred(texs[1], old)

func _swap(t: RID, old: Array) -> void:
	_publish(t)
	RenderingServer.call_on_render_thread(func():
		for o in old:
			if o.is_valid():
				rd.free_rid(o))

func _render_callback(_type: int, data: RenderData) -> void:
	if rd == null or not pipe.is_valid():
		return
	var b := data.get_render_scene_buffers() as RenderSceneBuffersRD
	var sd := data.get_render_scene_data() as RenderSceneDataRD
	if b == null or sd == null:
		return
	var full := b.get_internal_size()
	var size := Vector2i(maxi(full.x / 2, 2), maxi(full.y / 2, 2))
	if full.x < 4 or full.y < 4:
		return
	if size != tsize:
		_resize(size)
	elif not quad.visible:
		_publish.call_deferred(texs[1])
	var P := sd.get_cam_projection()   # 反轉深度，距離由矩陣元素還原（同 motion_blur.gd）
	var pc := PackedFloat32Array([P.x.x, absf(P.y.y), P.w.z, P.z.z, size.x, size.y, 0.0, sigma, rk.x, rk.y, rk.z, rk.w, rq.x, rq.y, rq.z, rq.w]).to_byte_array()
	var l := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(l, pipe)   # 深度由引擎先解析好（access_resolved_depth），開 MSAA 也一樣
	for k in range(2):
		if k == 1:
			rd.compute_list_add_barrier(l)
			pc.encode_float(6 * 4, 1.0)
		rd.compute_list_bind_uniform_set(l, _set_of(b.get_depth_layer(0) if k == 0 else texs[0], texs[k]), 0)
		rd.compute_list_set_push_constant(l, pc, pc.size())
		rd.compute_list_dispatch(l, ceili(size.x / 8.0), ceili(size.y / 8.0), 1)
	rd.compute_list_end()
	if check_n > 0:
		check_n -= 1
		if check_n == 0:
			rd.texture_get_data_async(texs[1], 0, _on_check)   # 非同步，不會卡住畫面

func _on_check(d: PackedByteArray) -> void:
	var lo := 1e9
	for i in range(2, d.size() - 2, 404):
		lo = minf(lo, d.decode_half(i))
	checked.emit.call_deferred(lo < 50000.0)

func _set_of(src: RID, dst: RID) -> RID:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u.binding = 0
	u.add_id(smp)
	u.add_id(src)
	var ud := RDUniform.new()
	ud.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	ud.binding = 1
	ud.add_id(dst)
	return UniformSetCacheRD.get_cache(sh, 0, [u, ud] as Array[RDUniform])
