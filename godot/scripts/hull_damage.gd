extends RefCounted
## 艦體損傷紀錄（Build 79；對應網頁 legacy/sw-damage.js，兩邊規則要一起改）
## 每艘受損的大艦佔貼圖一列：最多 8 個彈孔，位置吸附到模型表面；炸開後碎塊接手同一列並加上斷口。著色在 damage.gdshaderinc
const W := 26              # 24、25 欄＝結構破壞：（遮罩層號＋1, 亂數, 最近被飛彈炸的時刻, 是否脫落塊）（格子原點 xyz, 1／格長）
const H := 256
const NW := 8
var b                         # battle
var tex: ImageTexture
var mats: Array = []          # 要更新 dmg_now 的材質
var data := PackedFloat32Array()
var owner: Array = []         # 每列目前屬於誰（BShip 或 Breakup）
var samples := {}             # 艦種 → [表面點, 法線]（模型座標）
var cuts := {}
var dirty := false
var last_gt := 0.0
var _next := 1

func _init(battle) -> void:
	b = battle
	data.resize(W * H * 4)
	owner.resize(H)
	tex = ImageTexture.create_from_image(Image.create_from_data(W, H, false, Image.FORMAT_RGBAF, data.to_byte_array()))
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/frag_cuts.json"))
	if j is Dictionary:
		cuts = j

func use(m: ShaderMaterial) -> void:
	m.set_shader_parameter("dmg_tex", tex)
	mats.append(m)

## 模型表面取樣點（彈孔要貼在船殼上，不能浮在命中橢球上）
func add_kind(kind: String, parts: Array) -> void:
	var P := PackedVector3Array()
	var N := PackedVector3Array()
	var g := RandomNumberGenerator.new()
	g.seed = 11
	var srcs: Array = []
	var tot := 0
	for p in parts:
		for si in range((p["mesh"] as Mesh).get_surface_count()):
			var ar: Array = (p["mesh"] as Mesh).surface_get_arrays(si)
			srcs.append([ar[Mesh.ARRAY_VERTEX], ar[Mesh.ARRAY_NORMAL], p["local"]])
			tot += (ar[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for q in srcs:
		var V: PackedVector3Array = q[0]
		var X: Transform3D = q[2]
		for i in range(ceili(900.0 * V.size() / maxf(tot, 1.0))):
			var k := g.randi() % V.size()
			P.append(X * V[k])
			N.append((X.basis * (q[1] as PackedVector3Array)[k]).normalized())
	samples[kind] = [P, N]

func _slot(o) -> int:
	for i in range(H - 1):
		var k := 1 + (_next - 1 + i) % (H - 1)
		var w = owner[k]
		if w == null or not is_instance_valid(w) or w.dead:
			_next = k % (H - 1) + 1
			owner[k] = o
			for j in range(W * 4):
				data[k * W * 4 + j] = 0.0
			dirty = true
			return k
	return 0

func row(s) -> int:
	if s.wslot == 0:
		s.wslot = _slot(s)
	return s.wslot

func meta(sl: int, a: Color, K: Dictionary) -> void:
	var g: Vector3 = K["org"]
	_put(sl, 12, Vector3(a.r, a.g, a.b), a.a, Color(g.x, g.y, g.z, 1.0 / float(K["cell"])))

func copy_row(s, o) -> int:
	var k := _slot(o)
	if k > 0:
		for j in range(W * 4):
			data[k * W * 4 + j] = data[s.wslot * W * 4 + j]
		dirty = true
	return k

func _put(slot: int, i: int, a: Vector3, r: float, c: Color) -> void:
	var o := (slot * W + i * 2) * 4
	data[o] = a.x
	data[o + 1] = a.y
	data[o + 2] = a.z
	data[o + 3] = r
	data[o + 4] = c.r
	data[o + 5] = c.g
	data[o + 6] = c.b
	data[o + 7] = c.a
	dirty = true

## 模型座標 → 世界
func world(s, w: Dictionary) -> Array:
	var f: Dictionary = b.fleets[s.kind]
	var bs: Basis = b.basis_of(s)
	return [s.pos + bs * (((w["p"] as Vector3) - (f["center"] as Vector3)) * float(f["sc"]) * s.k), bs * (w["n"] as Vector3)]

## 在世界座標 pos 附近留下一個彈孔；r＝焦黑範圍（公尺，破口約為它的三分之一）
func add(s, pos: Vector3, r: float) -> void:
	if not samples.has(s.kind):
		return
	var f: Dictionary = b.fleets[s.kind]
	var u: float = float(f["sc"]) * s.k
	var c: Vector3 = f["center"]
	var L: Vector3 = b.basis_of(s).transposed() * (pos - s.pos) / u
	var P: PackedVector3Array = samples[s.kind][0]
	var N: PackedVector3Array = samples[s.kind][1]
	var dir := L.normalized()
	var best := -1
	var bd := INF
	for i in range(P.size()):
		var d := (P[i] - c).distance_squared_to(L) * (1.0 if N[i].dot(dir) > 0.1 else 3.0)
		if d < bd:
			bd = d
			best = i
	r /= u
	if not s.st.is_empty() and s.wounds.size() >= NW:   # 結構破壞的艦：洞留在遮罩裡，傷口紀錄只保留最近的
		var od: Dictionary = s.wounds[0]
		for w in s.wounds:
			if float(w["h"]) < float(od["h"]):
				od = w
		od.merge({"p": P[best], "n": N[best], "r": r, "r0": r, "t": b.gt, "h": b.gt}, true)
		_write(s, od)
		return
	for w in s.wounds:
		if (w["p"] as Vector3).distance_to(P[best]) < (float(w["r"]) + r) * 0.45 or s.wounds.size() >= NW:   # 打在舊傷上：傷口擴大、重新燒紅
			if s.wounds.size() >= NW and (w["p"] as Vector3).distance_to(P[best]) > (float(w["r"]) + r) * 0.45 and w != s.wounds[-1]:
				continue
			w["r"] = minf(float(w["r"]) * 1.12, float(w["r0"]) * 1.7)
			w["h"] = b.gt
			_write(s, w)
			return
	if s.wslot == 0:
		s.wslot = _slot(s)
		if s.wslot == 0:
			return
	var w := {"i": s.wounds.size(), "p": P[best], "n": N[best], "r": r, "r0": r, "t": b.gt, "h": b.gt, "s": randf()}
	s.wounds.append(w)
	_write(s, w)

func _write(s, w: Dictionary) -> void:
	_put(s.wslot, w["i"], w["p"], w["r"], Color(w["t"], w["s"], w["h"], 0.0))

func size_of(s) -> float:
	return clampf(b.hull_ext(s).z * randf_range(0.16, 0.27), 7.0, 110.0)

## 受到傷害：每累積約 7% 生命就多一個彈孔
func hit(s, dmg: float, pos: Vector3, msl := Vector3.ZERO) -> void:   # msl＝打中的飛彈的方向
	if s.hp_max <= 1000.0 or s.kind == "moon":
		return
	if b.hst != null and b.hst.has(s):
		if msl != Vector3.ZERO:
			var r := HullStruct.radius(s, dmg)
			var w: Variant = b.hst.blast(s, pos, msl, r)
			if w != null:
				add(s, w, r * 1.7)
				return
		elif b.hst.graze(s, dmg, pos):
			return
	s.wacc += dmg / s.hp_max
	if s.wacc >= 0.07:
		s.wacc = fmod(s.wacc, 0.07)
		add(s, pos, size_of(s))

## 給著色器的損傷值：損傷 ＋ 4×列號（軍團 +256）
func pack(s) -> float:
	if s.wslot == 0 and not s.doomed:
		return 0.0
	return minf(HullFx.dmg_of(s, b.gt), 1.999) + 4.0 * (s.wslot + (256 if s.side == 1 else 0)) + (0.0 if s.st.is_empty() else b.hst.cut_flag(s))

## 炸開：碎塊接手這一列，並記下斷口
func to_wreck(s, g, frag: String) -> float:
	if b.hst != null:
		b.hst.to_wreck(s, g)
	if s.wslot == 0:
		s.wslot = _slot(g)
	owner[s.wslot] = g
	var i := NW
	for c in cuts.get(frag, []):
		_put(s.wslot, i, Vector3(c[0], c[1], c[2]), -float(c[6]), Color(b.gt, c[3], c[4], c[5]))
		i += 1
	return 4.0 * (s.wslot + (256 if s.side == 1 else 0)) + 2.0

func flush() -> void:
	if b.gt < last_gt - 0.5:   # 重新開局
		owner.fill(null)
	last_gt = b.gt
	if dirty:
		dirty = false
		tex.update(Image.create_from_data(W, H, false, Image.FORMAT_RGBAF, data.to_byte_array()))
	for m in mats:
		(m as ShaderMaterial).set_shader_parameter("dmg_now", b.gt)
