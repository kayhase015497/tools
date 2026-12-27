class_name AxMat
## 聯軍重建艦（Build 81；tools-src/blender/allied/）共用材質：模型檔只帶材質名稱與頂點色，貼圖全艦隊共用。對應網頁 legacy/sw-ax.js
## ax_hull 鋼板、ax_mech 同貼圖的裸金屬、ax_trim 細節圖集（窗、燈、通風口…）、ax_white 白陶瓷
const T := "res://assets/tex/ax_"
static var _m := {}

static func is_ax(n: String) -> bool:
	return n.begins_with("ax_")

static func of(n: String) -> StandardMaterial3D:
	if _m.has(n):
		return _m[n]
	var m := StandardMaterial3D.new()
	var t: String = T + ({"ax_trim": "trim_", "ax_white": "ceram_"}.get(n, "hull_") as String)
	m.resource_name = n
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.98, 0.98, 0.98).linear_to_srgb()   # 網頁是 .72：兩邊的曝光不同
	m.albedo_texture = load(t + "base.webp")
	m.normal_enabled = true
	m.normal_texture = load(t + "nrm.webp")
	m.roughness_texture = load(t + "orm.webp")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic_texture = m.roughness_texture
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.roughness = 1.0
	m.metallic = 1.0
	if n == "ax_white":
		m.roughness = 0.62
		m.metallic = 0.0
		m.clearcoat_enabled = true
		m.clearcoat = 0.35
	elif n == "ax_trim":
		m.emission_enabled = true
		m.emission = Color.WHITE
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.emission_texture = load(t + "emi.webp")
		m.emission_energy_multiplier = 1.6
	_m[n] = m
	return m
