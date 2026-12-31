class_name VGeo
extends Node3D
@warning_ignore_start("integer_division", "shadowed_variable", "int_as_enum_without_cast")   # 刻意的寫法，不必提醒（真正的錯誤才看得到）
## 虛擬幾何（Build 51）：Nanite 式叢集 DAG，由顯示卡挑選每艘艦、每個叢集的細節。資料由 tools-src/vgeo/build_vgeo.mjs 產生。
## 用法：begin() → 每種艦 push(kind, transform, seed, damage) → finish(cam)。每個（艦種, 材質）一個間接繪製的 MultiMesh。

const MAXI := 16384           # 每幀最多艦數（含遠景艦隊）
const TRI := 128
const NEAR_K := {"moon": 0.5, "xzd": 0.6}   # 近距離裝甲細節強度（使用者 2026-12-26：黑塔空間站要乾淨陶瓷感、聯軍要乾淨的金屬拼接，不要髒污刮痕；軍團航母維持甲殼）
var ok := false
var head := {}
var rd: RenderingDevice
var kinds := {}               # 名稱 → {id, surfaces:[…], first, count}
var tau := 1.0                # 容許的螢幕誤差（像素）
var shadow_far := 3500.0
var data := PackedFloat32Array()
var n := 0
var order: Array = []
var _pipe: RID
var _shader: RID
var _cl: RID
var _in: RID
var _cam: RID
var _set0: RID
var _draws: Array = []        # {mm, set1, cmd, surf, kind, cap}
var mats: Array[ShaderMaterial] = []
var _vt: ImageTexture
var _det: Texture2D
var _ct: ImageTexture
var bg: Array = []            # 遠景艦隊：[{kind, count, mode, seed, spd, side, groups}]
var bg_area := Vector4(0, 1500, -9000, 9000)
var bg_t := 0.0
var _bg_shader: RID
var _bg_pipe: RID
var _bg_set: RID
var _sh2: Shader


var hdmg: RefCounted
var by_name := {}      # 艦種 → 材質名 → 材質
var _chunk := {}       # 艦種 → 材質名 → 斷片用材質（同一套外觀、一般頂點）

## 碎塊的材質：與完整艦同參數，炸開前後看起來一模一樣
func chunk_mats(kind: String, fallback: Dictionary, cut := false) -> Dictionary:
	if not by_name.has(kind):
		return fallback
	var key := kind + ("~" if cut else "")
	if not _chunk.has(key):
		var o := fallback.duplicate()
		var sh := load("res://shaders/ship_chunk.gdshader") as Shader
		if cut:
			sh = cut_shader(sh)
		for n in by_name[kind]:
			var a := by_name[kind][n] as ShaderMaterial
			var m := ShaderMaterial.new()
			m.shader = sh
			for u in sh.get_shader_uniform_list():
				var v: Variant = a.get_shader_parameter(u["name"])
				if v != null:
					m.set_shader_parameter(u["name"], v)
			m.resource_name = n
			if cut:
				m.set_shader_parameter("carve_tex", carve)
			hdmg.use(m)
			mats.append(m)
			o[n] = m
		_chunk[key] = o
	return _chunk[key]

var carve: Texture2DArray   # 結構破壞的遮罩（hull_struct.gd）
var _cut := {}
func cut_shader(sh: Shader, front := false) -> Shader:   # 同一份程式開啟挖空：雙面、會丟棄像素
	var key := [sh, front]
	if not _cut.has(key):
		var q := Shader.new()
		q.code = sh.code.replace("cull_back", "cull_back" if front else "cull_disabled").replace("shader_type spatial;", "shader_type spatial;\n#define CUT")
		_cut[key] = q
	return _cut[key]

func load_data(path: String) -> bool:
	rd = RenderingServer.get_rendering_device()
	if rd == null or not FileAccess.file_exists(path):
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
	f.close()
	var vh := int(ceil(nv / 2048.0))
	vb.resize(vh * 4096 * 16)
	_vt = ImageTexture.create_from_image(Image.create_from_data(4096, vh, false, Image.FORMAT_RGBAF, vb))
	var kh := int(ceil(nk / 4096.0))
	kb.resize(kh * 4096 * 4)
	_ct = ImageTexture.create_from_image(Image.create_from_data(4096, kh, false, Image.FORMAT_RF, kb))
	var sf := load("res://shaders/vg_cull.glsl") as RDShaderFile
	var sp := sf.get_spirv()
	if sp.compile_error_compute != "":
		push_error(sp.compile_error_compute)
		return false
	_shader = rd.shader_create_from_spirv(sp)
	_pipe = rd.compute_pipeline_create(_shader)
	_cl = rd.storage_buffer_create(cb.size(), cb)
	var zero := PackedByteArray()
	zero.resize(MAXI * 64)
	_in = rd.storage_buffer_create(zero.size(), zero)
	zero.resize(128)
	_cam = rd.uniform_buffer_create(128, zero)
	_set0 = rd.uniform_set_create([_u(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 0, _cl), _u(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 1, _in), _u(RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, 2, _cam)], _shader, 0)
	data.resize(MAXI * 16)
	var bs := (load("res://shaders/bg_fleet.glsl") as RDShaderFile).get_spirv()
	if bs.compile_error_compute == "":
		_bg_shader = rd.shader_create_from_spirv(bs)
		_bg_pipe = rd.compute_pipeline_create(_bg_shader)
		_bg_set = rd.uniform_set_create([_u(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 0, _in)], _bg_shader, 0)
	else:
		push_error(bs.compile_error_compute)
	ok = true
	return true

func _u(t: int, b: int, r: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = t
	u.binding = b
	u.add_id(r)
	return u

static func _dummy() -> ArrayMesh:   # 384 個沒有索引的頂點；真正的位置由著色器抓
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	v.resize(TRI * 3)
	for i in range(v.size()):
		v[i] = Vector3(i % 3, (i / 3) % 5, i % 7) * 0.01
	var nn := PackedVector3Array()
	nn.resize(TRI * 3)
	nn.fill(Vector3.UP)
	var uv := PackedVector2Array()
	uv.resize(TRI * 3)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nn
	a[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## kind＝艦種鍵、model＝.vg 內的名稱、src＝材質名 → 既有 Godot 材質、cap＝同時艦數上限
func add_kind(kind: String, model: String, src: Dictionary, cap: int, shadow_mask: int, cut := false) -> bool:   # cut＝另外準備一套可挖空的繪製（只給受損艦）
	if not ok or not (head["models"] as Dictionary).has(model):
		return false
	var surfs: Array = head["models"][model]["surfaces"]
	var any := false
	for s in surfs:
		if src.get(s["mat"]) is BaseMaterial3D:
			any = true
	if not any:
		return false
	kinds[kind] = {"first": 0, "count": 0}
	order.append(kind)
	if cut:
		kinds[kind + "~"] = {"first": 0, "count": 0}   # 脫落塊
	for s in surfs:
		if not (src.get(s["mat"]) is BaseMaterial3D):   # 玻璃等特殊材質由呼叫端用一般方式畫
			continue
		var mat := _material(src[s["mat"]])
		mat.set_shader_parameter("near_style", 1.0 if kind in ["whale", "fly", "king"] else (2.0 if kind == "hss" else 0.0))
		mat.set_shader_parameter("near_k", 0.0 if AxMat.is_ax(s["mat"]) else float(NEAR_K.get(kind, 1.0)))   # 重建艦的貼圖本身就到公分級，不再疊程序細節
		mat.set_shader_parameter("bio", 1.0 if kind == "king" else 0.0)
		if hdmg != null:
			hdmg.use(mat)
		if not by_name.has(kind):
			by_name[kind] = {}
		by_name[kind][s["mat"]] = mat
		for ver in range(2 if cut else 1):
			_add_draw(kind, s, src, _cut_mat(mat, kind == "whale") if ver == 1 else mat, cap, shadow_mask, (2 if ver == 1 else 1) if cut else 0)
	return true

func _cut_mat(a: ShaderMaterial, front := false) -> ShaderMaterial:   # front：只畫正面（航母的翼膜是正反兩面重疊）
	var m := a.duplicate() as ShaderMaterial
	m.shader = cut_shader(load("res://shaders/vg_ship.gdshader"), front)
	m.set_shader_parameter("carve_tex", carve)
	hdmg.use(m)
	mats.append(m)
	return m

func _add_draw(kind: String, s: Dictionary, src: Dictionary, mat: ShaderMaterial, cap: int, shadow_mask: int, mode: int) -> void:
		var mesh := _dummy()
		mesh.surface_set_material(0, mat)
		var c := clampi(int(s["count"]) * 5 + cap * 6 + 6000, 256, 90000)
		var mmr := RenderingServer.multimesh_create()
		RenderingServer.multimesh_allocate_data(mmr, c, RenderingServer.MULTIMESH_TRANSFORM_3D, false, true, true)
		RenderingServer.multimesh_set_mesh(mmr, mesh.get_rid())
		RenderingServer.multimesh_set_custom_aabb(mmr, AABB(Vector3.ONE * -60000.0, Vector3.ONE * 120000.0))
		var inst := RenderingServer.instance_create2(mmr, get_world_3d().scenario)
		RenderingServer.instance_set_custom_aabb(inst, AABB(Vector3.ONE * -60000.0, Vector3.ONE * 120000.0))
		if shadow_mask != 0:
			RenderingServer.instance_set_layer_mask(inst, 1 | shadow_mask)
		RenderingServer.instance_geometry_set_cast_shadows_setting(inst, RenderingServer.SHADOW_CASTING_SETTING_ON if shadow_mask != 0 else RenderingServer.SHADOW_CASTING_SETTING_OFF)
		var buf := RenderingServer.multimesh_get_buffer_rd_rid(mmr)
		var cmd := RenderingServer.multimesh_get_command_buffer_rd_rid(mmr)
		var st := rd.uniform_set_create([_u(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 0, buf), _u(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 1, cmd)], _shader, 1)
		_draws.append({"mm": mmr, "inst": inst, "mesh": mesh, "set": st, "cmd": cmd, "first": int(s["first"]), "count": int(s["count"]), "kind": kind, "cap": c, "two": 1 if (src[s["mat"]] as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED or (mode == 2 and kind != "whale") else 0, "mode": mode})

func _ch(c: int) -> Vector4:
	return [Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0), Vector4(0, 0, 0, 1), Vector4(0.333, 0.333, 0.333, 0)][clampi(c, 0, 4)]

func _material(b: BaseMaterial3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/vg_ship.gdshader")
	if b.cull_mode == BaseMaterial3D.CULL_DISABLED:
		if _sh2 == null:
			_sh2 = Shader.new()
			_sh2.code = (m.shader as Shader).code.replace("cull_back", "cull_disabled")
		m.shader = _sh2
	m.set_shader_parameter("vg_verts", _vt)
	m.set_shader_parameter("vg_corners", _ct)
	if _det == null:
		_det = Cabin.mip("res://assets/tex/detail.png")
	m.set_shader_parameter("detail_tex", _det)
	m.set_shader_parameter("albedo_color", b.albedo_color)
	m.set_shader_parameter("vcol", 1.0 if b.vertex_color_use_as_albedo else 0.0)
	m.set_shader_parameter("roughness", b.roughness)
	m.set_shader_parameter("metallic", b.metallic)
	m.set_shader_parameter("clearcoat", b.clearcoat if b.clearcoat_enabled else 0.0)
	if b.albedo_texture != null:
		m.set_shader_parameter("albedo_tex", b.albedo_texture)
	if b.normal_enabled and b.normal_texture != null:
		m.set_shader_parameter("normal_tex", b.normal_texture)
		m.set_shader_parameter("normal_k", b.normal_scale)
	if b.roughness_texture != null:
		m.set_shader_parameter("rough_tex", b.roughness_texture)
		m.set_shader_parameter("rough_ch", _ch(b.roughness_texture_channel))
	else:
		m.set_shader_parameter("rough_ch", Vector4(1, 0, 0, 0))
	if b.metallic_texture != null:
		m.set_shader_parameter("metal_tex", b.metallic_texture)
		m.set_shader_parameter("metal_ch", _ch(b.metallic_texture_channel))
	else:
		m.set_shader_parameter("metal_ch", Vector4(1, 0, 0, 0))
	if b.emission_enabled:
		if b.emission_texture != null:
			m.set_shader_parameter("emission_tex", b.emission_texture)
			m.set_shader_parameter("emission_color", Color.WHITE if b.emission_operator == BaseMaterial3D.EMISSION_OP_ADD and b.emission.get_luminance() < 0.01 else b.emission)
		else:
			m.set_shader_parameter("emission_color", b.emission)
		m.set_shader_parameter("emission_energy", b.emission_energy_multiplier)
	m.resource_name = b.resource_name
	mats.append(m)
	return m

func begin() -> void:
	n = 0
	for k in kinds:
		kinds[k]["count"] = 0

func start_kind(k: String) -> void:
	kinds[k]["first"] = n
	kinds[k]["count"] = 0

func push(k: String, t: Transform3D, scale_: float, seed_: float, dmg: float, thr: float = 0.0) -> void:
	if n >= MAXI:
		return
	var i := n * 16
	var b := t.basis
	var o := t.origin
	data[i] = b.x.x
	data[i + 1] = b.y.x
	data[i + 2] = b.z.x
	data[i + 3] = o.x
	data[i + 4] = b.x.y
	data[i + 5] = b.y.y
	data[i + 6] = b.z.y
	data[i + 7] = o.y
	data[i + 8] = b.x.z
	data[i + 9] = b.y.z
	data[i + 10] = b.z.z
	data[i + 11] = o.z
	data[i + 12] = scale_
	data[i + 13] = seed_
	data[i + 14] = dmg
	data[i + 15] = thr   # 推力：引擎光點與尾焰（engine_fx.gd）用
	n += 1
	kinds[k]["count"] += 1

## Build 72：姿態由原生核心打包好，整份接過來
func take(r: Array, order) -> void:
	begin()
	data = r[0]
	n = r[3]
	var i := 0
	for k in order:
		kinds[k]["first"] = r[1][i]
		kinds[k]["count"] = r[2][i]
		i += 1

func finish(cam: Camera3D, height: float) -> void:
	if not ok:
		return
	var cb := PackedFloat32Array()
	for p in cam.get_frustum():
		cb.append_array([p.normal.x, p.normal.y, p.normal.z, p.d])
	var e := cam.global_position
	cb.append_array([e.x, e.y, e.z, 0.0, height * 0.5 / tan(deg_to_rad(cam.fov) * 0.5), tau, shadow_far, 1.0])
	var jobs: Array = []
	var bgk := {}
	for g in bg:
		bgk[g["kind"]] = true
	for d in _draws:
		var kd: Dictionary = kinds[d["kind"]]
		var idle: bool = int(kd["count"]) == 0 and not bgk.has(d["kind"]) and (d["mode"] != 2 or int(kinds[d["kind"] + "~"]["count"]) == 0)
		if idle and d.get("idle", false):   # Build 94：場上沒有這種艦，而且上一幀已經清成零：不必再排工作
			continue
		d["idle"] = idle
		jobs.append([d["cmd"], d["set"], d["first"], d["count"], kd["first"], kd["count"], d["cap"], d["two"], true, d["mode"]])
		if d["mode"] == 2:
			var kx: Dictionary = kinds[d["kind"] + "~"]
			jobs.append([d["cmd"], d["set"], d["first"], d["count"], kx["first"], kx["count"], d["cap"], d["two"], false, 2])
	var bj: Array = []
	var at := (n + 63) / 64 * 64
	for g in bg:
		if not kinds.has(g["kind"]) or at + int(g["count"]) > MAXI:
			continue
		var m: Vector4 = g["mdl"]
		var pb := PackedInt32Array([at, int(g["count"])]).to_byte_array()
		pb.append_array(PackedFloat32Array([bg_t]).to_byte_array())
		pb.append_array(PackedInt32Array([int(g["mode"])]).to_byte_array())
		pb.append_array(PackedFloat32Array([m.x, m.y, m.z, m.w, bg_area.x, bg_area.y, bg_area.z, bg_area.w, float(g["seed"]), float(g["spd"]), float(g["side"]), float(g["groups"])]).to_byte_array())
		bj.append([pb, int(g["count"])])
		for d in _draws:
			if d["kind"] == g["kind"] and d["mode"] != 2:
				jobs.append([d["cmd"], d["set"], d["first"], d["count"], at, int(g["count"]), d["cap"], d["two"], false, 0])
		at += int(g["count"])
	RenderingServer.call_on_render_thread(_dispatch.bind(cb.to_byte_array(), data.slice(0, maxi(n, 1) * 16).to_byte_array(), jobs, bj))

func _dispatch(cb: PackedByteArray, ib: PackedByteArray, jobs: Array, bj: Array) -> void:
	rd.buffer_update(_cam, 0, cb.size(), cb)
	rd.buffer_update(_in, 0, ib.size(), ib)
	var z := PackedInt32Array([0]).to_byte_array()
	for j in jobs:
		if j[8]:
			rd.buffer_update(j[0], 4, 4, z)
	var l := rd.compute_list_begin()
	if not bj.is_empty():
		rd.compute_list_bind_compute_pipeline(l, _bg_pipe)
		rd.compute_list_bind_uniform_set(l, _bg_set, 0)
		for b in bj:
			rd.compute_list_set_push_constant(l, b[0], (b[0] as PackedByteArray).size())
			rd.compute_list_dispatch(l, int(ceil(int(b[1]) / 64.0)), 1, 1)
		rd.compute_list_add_barrier(l)
	rd.compute_list_bind_compute_pipeline(l, _pipe)
	rd.compute_list_bind_uniform_set(l, _set0, 0)
	for j in jobs:
		var pairs: int = int(j[3]) * int(j[5])
		if pairs == 0:
			continue
		rd.compute_list_bind_uniform_set(l, j[1], 1)
		var pc := PackedInt32Array([j[2], j[3], j[4], j[5], j[6], j[7], j[9], 0]).to_byte_array()
		rd.compute_list_set_push_constant(l, pc, pc.size())
		rd.compute_list_dispatch(l, int(ceil(pairs / 64.0)), 1, 1)
	rd.compute_list_end()

## 測試用：讀回目前畫了幾個叢集／三角形
func stats() -> Dictionary:
	var c := 0
	var by := {}
	for d in _draws:
		var b := rd.buffer_get_data(d["cmd"], 0, 20).to_int32_array()
		c += b[1]
		by[d["kind"]] = int(by.get(d["kind"], 0)) + b[1]
	return {"clusters": c, "ships": n, "by": by}

func set_near(on: bool) -> void:   # 近距離裝甲細節開關
	for m in mats:
		if not m.has_meta("nk"):
			m.set_meta("nk", m.get_shader_parameter("near_k"))
		m.set_shader_parameter("near_k", m.get_meta("nk") if on else 0.0)

func set_view(on: bool) -> void:
	for m in mats:
		m.set_shader_parameter("lod_view", 1.0 if on else 0.0)

func _exit_tree() -> void:
	for d in _draws:
		RenderingServer.free_rid(d["inst"])
		RenderingServer.free_rid(d["mm"])
