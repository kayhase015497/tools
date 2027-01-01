class_name RiftKit
extends RefCounted
## 模型與材質讀取（2027-01-01 從太空戰專案獨立出來；模型格式見 tools-src/swarm/kit.py）
static var PALS: Array = []
const RIG := [["king_jaw", Vector3(0, -.085, .30)], ["king_man0", Vector3(.105, -.06, .43)], ["king_man1", Vector3(.27, -.10, .37)], ["king_wing", Vector3.ZERO]]   # 王蟲的活動零件與支點（tools-src/swarm/king.py 的 RIG）
static var _km := {}
static func king_mat(n: String) -> StandardMaterial3D:   # 王蟲船體材質：顏色在頂點
	if _km.has(n):
		return _km[n]
	var m := StandardMaterial3D.new()
	m.resource_name = n
	m.vertex_color_use_as_albedo = true
	if n == "king_shell":
		m.metallic = 0.05
		m.roughness = 0.40
		m.clearcoat_enabled = true
		m.clearcoat = 0.4
	else:
		m.roughness = 0.3
		m.emission_enabled = true
		m.emission = Color(0.03, 0.5, 1.0)
		m.emission_energy_multiplier = 1.5 if n == "king_glow" else 0.7
	_km[n] = m
	return m
static func load_models(path := "res://data/rift/bugs.bin") -> Dictionary:   # 名稱 → [各級 ArrayMesh]；格式見 tools-src/swarm/kit.py
	var f := FileAccess.open(path, FileAccess.READ)
	f.seek(4)
	var hl := f.get_32()
	var vl := f.get_32()
	var il := f.get_32()
	var J: Dictionary = JSON.parse_string(f.get_buffer(hl).get_string_from_utf8())
	var vb := f.get_buffer(vl)
	var ib := f.get_buffer(il)
	PALS = J["pals"]
	var out := {}
	var sc := float(J["scale"]) / 32767.0
	for m in J["models"]:
		var L: Array = []
		for q in m["lods"]:
			var n := int(q["v"])
			var o := int(q["v0"]) * 16
			var P := PackedVector3Array()
			var N := PackedVector3Array()
			var A := PackedFloat32Array()
			var W := PackedFloat32Array()
			P.resize(n)
			N.resize(n)
			A.resize(n * 4)
			W.resize(n)
			for i in range(n):
				P[i] = Vector3(vb.decode_s16(o), vb.decode_s16(o + 2), vb.decode_s16(o + 4)) * sc
				N[i] = Vector3(vb.decode_s8(o + 6), vb.decode_s8(o + 7), vb.decode_s8(o + 8)) / 127.0
				A[i * 4] = vb[o + 10]
				A[i * 4 + 1] = vb[o + 11] / 255.0
				A[i * 4 + 2] = vb[o + 12] / 255.0
				A[i * 4 + 3] = vb[o + 13]
				W[i] = vb[o + 14] / 255.0
				o += 16
			var I := PackedInt32Array()
			I.resize(int(q["i"]))
			var ib0 := int(q["i0"]) * 2
			for i in range(0, I.size(), 3):   # Godot 的正面是順時針
				I[i] = ib.decode_u16(ib0 + i * 2)
				I[i + 1] = ib.decode_u16(ib0 + i * 2 + 4)
				I[i + 2] = ib.decode_u16(ib0 + i * 2 + 2)
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = P
			a[Mesh.ARRAY_NORMAL] = N
			a[Mesh.ARRAY_CUSTOM0] = A
			a[Mesh.ARRAY_CUSTOM1] = W
			a[Mesh.ARRAY_INDEX] = I
			var me := ArrayMesh.new()
			me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_R_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
			L.append(me)
		out[m["name"]] = L
	return out

static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/bug.gdshader")
	var p := PackedVector3Array()
	for k in PALS:
		for c in k:
			p.append(Vector3(c[0], c[1], c[2]))
	m.set_shader_parameter("pal", p)
	bind(m)
	return m

static func mip(path: String) -> Texture2D:   # 專案的貼圖匯入預設不含 mipmap；這裡補上，斜看才不會閃
	var im := (load(path) as Texture2D).get_image()
	if im.is_compressed():
		im.decompress()
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

static var _pbr: Array = []
static func pbr() -> Array:   # 掃描材質陣列（來源見 docs/rift/TEX-CREDITS.md）；整個遊戲只建一次
	if _pbr.is_empty():
		for k in ["a", "b"]:
			var L: Array[Image] = []
			for i in range(10):
				var im := Image.new()
				im.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://assets/pbr/%d_%s.webp" % [i, k]))
				im.convert(Image.FORMAT_RGBA8)
				im.generate_mipmaps()
				L.append(im)
			var t := Texture2DArray.new()
			t.create_from_images(L)
			_pbr.append(t)
	return _pbr
static func bind(m: ShaderMaterial) -> void:
	m.set_shader_parameter("pbr_a", pbr()[0])
	m.set_shader_parameter("pbr_b", pbr()[1])
