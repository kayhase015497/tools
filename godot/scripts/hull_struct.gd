class_name HullStruct
extends RefCounted
@warning_ignore_start("integer_division")   # 刻意的寫法，不必提醒（真正的錯誤才看得到）
## 艦體結構破壞（Build 89；對應網頁 legacy/sw-struct.js，兩邊規則要一起改）
## 軍團航母、公司巡洋艦、仙舟巡洋艦各有一份 56×32×20 的結構格（tools-src/blender/space-war/build_struct.py）。
##   飛彈：沿來襲方向找到還在的結構，炸掉一個球形範圍；打在舊洞上就從洞底繼續往裡炸。
##   雷射、快砲：只磨外殼表層，永遠不會打穿。
##   承重：每格把自己的重量往艦體核心傳；缺口讓載重改道，超過設計值的格子接著垮掉，與核心斷開的部分整塊脫落漂走。
## 每艘受損艦佔遮罩貼圖一層：R＝缺口場（0.5 是邊界，±1.5 格線性）、G＝淺坑、B＝焦黑。求解在背景執行緒
const NZ := 56
const NX := 32
const NY := 20
const NC := NZ * NX * NY
const TW := 224
const TH := 160
const NL := 64
const KEY := {"whale": "whale", "cruis": "cruiser", "ipc": "ipc", "king": "king"}
const BULK := {"whale": 1.2, "ipc": 1.05, "cruis": 0.58, "king": 1.0}
const TOUGH := {"cruis": {"safe": 7.0, "chunk": 0.1}, "ipc": {"safe": 8.0, "chunk": 0.08}, "king": {"safe": 7.0, "chunk": 0.12}}   # 仙舟巡洋艦（競鋒級）船身纖瘦：承重餘裕加大、一次最多掉一成（使用者 2026-12-29 指定）
const SAFE := 3.4
const MAX_LOST := 0.42
const MAX_CHUNK := 0.3
const MAX_DEBRIS := 14
const CUT := 4096.0        # 損傷值加上這個＝改用可挖空的著色器

class Debris:
	var dead := false
	var is_debris := true
	var kind := ""
	var side := 0
	var k := 1.0
	var wslot := 0
	var st: Dictionary = {}
	var pos := Vector3.ZERO
	var bas := Basis.IDENTITY
	var cen := Vector3.ZERO     # 自己的重心（世界）
	var com := Vector3.ZERO     # 重心（模型座標，已扣掉艦體中心）
	var vel := Vector3.ZERO
	var ax := Vector3.UP
	var w := 0.1
	var t0 := 0.0
	var life := 16.0
	var size := 10.0
	var fire_t := 0.0

var b
var tex: RID
var tex_res: Texture2DArray
var layers: Array = []        # 每層的像素
var owner: Array = []
var dirty := {}
var up_t := PackedFloat32Array()
var D := {}
var live: Array = []
var debris: Array = []
var last := 0.0
var guts := {}                # 艦種 → {mesh, mm}
var guts_mat: ShaderMaterial
var ready_ := false
static var AT := PackedInt32Array()
var _next := 0
var _prep := -1
var _raw := {}
var _task := -1
var _job: Dictionary = {}
var _out: Dictionary = {}
var _blank := PackedByteArray()
var _full := PackedByteArray()

func _init(battle) -> void:
	b = battle
	_blank.resize(TW * TH * 4)
	_full.resize(TW * TH * 4)
	_full.fill(255)
	for i in range(3, _full.size(), 4):
		_full[i] = 0
	var img := Image.create_from_data(TW, TH, false, Image.FORMAT_RGBA8, _blank)
	var L: Array[Image] = []
	for i in range(NL):
		L.append(img)
		layers.append(PackedByteArray())
	tex_res = Texture2DArray.new()
	tex_res.create_from_images(L)
	owner.resize(NL)
	up_t.resize(NL)
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/hull_struct.json"))
	if j is Dictionary:
		_raw = j

## 艦隊載好後呼叫：背景執行緒準備結構資料
func setup(parent: Node3D) -> void:
	guts_mat = ShaderMaterial.new()
	guts_mat.shader = load("res://shaders/hull_guts.gdshader")
	guts_mat.set_shader_parameter("detail_tex", Cabin.mip("res://assets/tex/detail.png"))
	guts_mat.set_shader_parameter("carve_tex", tex_res)
	b.hdmg.use(guts_mat)
	var ks := {}
	for kind in KEY:
		if not b.fleets.has(kind) or not _raw.has(KEY[kind]) or not (b.vg_kinds.has(kind) or DisplayServer.get_name() == "headless"):   # 無畫面測試照樣跑規則
			continue
		var f: Dictionary = b.fleets[kind]
		ks[kind] = float((f["size"] as Vector3).z) / float(_raw[KEY[kind]]["len"])
		var sc := load("res://assets/models/guts/%s_guts.glb" % KEY[kind]) as PackedScene
		if sc == null:
			continue
		var root := sc.instantiate()
		var ms := root.find_children("*", "MeshInstance3D", true, false)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _with_centers((ms[0] as MeshInstance3D).mesh)
		mm.custom_aabb = AABB(Vector3.ONE * -60000.0, Vector3.ONE * 120000.0)
		mm.instance_count = 72
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = guts_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		guts[kind] = {"mesh": mm.mesh, "mm": mm, "k": ks[kind]}
		root.free()
	_prep = WorkerThreadPool.add_task(func() -> void:
		var at := PackedInt32Array()
		at.resize(NC)
		for y in range(NY):
			for x in range(NX):
				for z in range(NZ):
					at[(y * NX + x) * NZ + z] = (((y >> 2) * NX + x) * TW + (y & 3) * NZ + z) * 4
		AT = at
		for kind in ks:
			D[kind] = _prepare(_raw[KEY[kind]], ks[kind], TOUGH.get(kind, {})))

## 骨架每一片的中心（同一片的頂點共用）放進 CUSTOM0，頂點著色器用它決定整片要不要畫
static func _with_centers(m: Mesh) -> ArrayMesh:
	var a := m.surface_get_arrays(0)
	var P: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var r := PackedInt32Array(range(P.size()))
	for t in range(0, I.size(), 3):
		var g := PackedInt32Array([I[t], I[t + 1], I[t + 2]])
		for k in range(3):
			while r[g[k]] != g[k]:
				g[k] = r[g[k]]
		r[g[1]] = g[0]
		r[g[2]] = g[0]
	var sum := PackedVector3Array()
	var cnt := PackedInt32Array()
	sum.resize(P.size())
	cnt.resize(P.size())
	for i in range(P.size()):
		while r[i] != r[r[i]]:
			r[i] = r[r[i]]
		sum[r[i]] += P[i]
		cnt[r[i]] += 1
	var c := PackedFloat32Array()
	for i in range(P.size()):
		var q := sum[r[i]] / cnt[r[i]]
		c.append_array([q.x, q.y, q.z])
	a[Mesh.ARRAY_CUSTOM0] = c
	var o := ArrayMesh.new()
	o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return o

func has(s) -> bool:
	return ready_ and D.has(s.kind)

static func _prepare(j: Dictionary, k: float, tough: Dictionary) -> Dictionary:
	var occ: String = j["occ"]
	var ix := PackedInt32Array()
	ix.resize(NC)
	ix.fill(-1)
	var cells := PackedInt32Array()
	var w := PackedFloat32Array()
	var mass := 0.0
	for i in range(NC):
		var v := occ.substr(i, 1).hex_to_int() / 15.0
		if v > 0.3:
			ix[i] = cells.size()
			cells.append(i)
			w.append(v)
			mass += v
	var n := cells.size()
	var nb := PackedInt32Array()
	nb.resize(n * 6)
	nb.fill(-1)
	var P := PackedVector3Array()
	P.resize(n)
	var mid := Vector3.ZERO
	for i in range(n):
		var c := cells[i]
		var z := c % NZ
		var x := (c / NZ) % NX
		var y := c / (NZ * NX)
		P[i] = Vector3(x + 0.5, y + 0.5, z + 0.5)
		mid += P[i]
		if x < NX - 1: nb[i * 6] = ix[c + NZ]
		if x > 0: nb[i * 6 + 1] = ix[c - NZ]
		if y < NY - 1: nb[i * 6 + 2] = ix[c + NZ * NX]
		if y > 0: nb[i * 6 + 3] = ix[c - NZ * NX]
		if z < NZ - 1: nb[i * 6 + 4] = ix[c + 1]
		if z > 0: nb[i * 6 + 5] = ix[c - 1]
	var none := PackedByteArray()
	none.resize(n)
	# 深度（離外殼幾格）→ 核心：最深、又靠近艦體中段的那一團
	var dep := PackedInt32Array()
	dep.resize(n)
	dep.fill(99)
	var q := PackedInt32Array()
	for i in range(n):
		for d in range(6):
			if nb[i * 6 + d] < 0:
				dep[i] = 0
				q.append(i)
				break
	var h := 0
	while h < q.size():
		var i := q[h]
		h += 1
		for d in range(6):
			var o := nb[i * 6 + d]
			if o >= 0 and dep[o] > dep[i] + 1:
				dep[o] = dep[i] + 1
				q.append(o)
	var lab := _label(n, nb, none)
	var ids: PackedInt32Array = lab[0]
	var big := _argmax(lab[1])
	var root := 0
	var bs := -1e9
	for i in range(n):
		if ids[i] == big:
			var v := dep[i] * 4.0 - absf(P[i].z - 0.5 - NZ / 2.0) * 0.35 - absf(P[i].x - 0.5 - NX / 2.0) * 0.3
			if v > bs:
				bs = v
				root = i
	var roots := PackedInt32Array()
	for i in range(n):
		var e := (P[i] - P[root]).abs()
		if e.x <= 1.01 and e.y <= 1.01 and e.z <= 3.01:
			roots.append(i)
	# 不在結構格裡的薄殼、天線：跟著最近的結構格一起掉
	var own := PackedInt32Array()
	own.resize(NC)
	own.fill(-1)
	var qq := cells.duplicate()
	var kids: Array = []
	for i in range(n):
		own[cells[i]] = i
		kids.append(PackedInt32Array())
	h = 0
	while h < qq.size():
		var c := qq[h]
		h += 1
		var z := c % NZ
		var x := (c / NZ) % NX
		var y := c / (NZ * NX)
		var me := own[c]
		(kids[me] as PackedInt32Array).append(c)
		for a in range(maxi(0, x - 1), mini(NX, x + 2)):
			for e in range(maxi(0, y - 1), mini(NY, y + 2)):
				for g in range(maxi(0, z - 1), mini(NZ, z + 2)):
					var o := (e * NX + a) * NZ + g
					if own[o] < 0:
						own[o] = me
						qq.append(o)
	var org: Array = j["org"]
	var K := {"org": Vector3(org[0], org[1], org[2]) * k, "cell": float(j["cell"]) * k, "n": n, "cells": cells, "ix": ix, "nb": nb, "P": P, "roots": roots, "w": w, "mass": mass, "kids": kids, "loose": ids, "main0": big, "mid": mid / n}
	var cap: PackedFloat32Array = _loads(K, none)[0]
	for i in range(n):
		cap[i] = cap[i] * float(tough.get("safe", SAFE)) + 5.0
	K["cap"] = cap
	K["chunk"] = float(tough.get("chunk", MAX_CHUNK))
	return K

static func _argmax(a: PackedInt32Array) -> int:
	var m := 0
	for i in range(a.size()):
		if a[i] > a[m]:
			m = i
	return m

static func _label(n: int, nb: PackedInt32Array, gone: PackedByteArray) -> Array:
	var L := PackedInt32Array()
	L.resize(n)
	L.fill(-1)
	var size := PackedInt32Array()
	for i in range(n):
		if L[i] >= 0 or gone[i]:
			continue
		var q := PackedInt32Array([i])
		var c := size.size()
		L[i] = c
		var h := 0
		while h < q.size():
			var e := q[h] * 6
			h += 1
			for d in range(e, e + 6):
				var o := nb[d]
				if o >= 0 and L[o] < 0 and not gone[o]:
					L[o] = c
					q.append(o)
		size.append(q.size())
	return [L, size]

## 載重：由核心往外量距離，再由外往內把重量平均分給更靠近核心的鄰格
static func _loads(K: Dictionary, gone: PackedByteArray) -> Array:
	var n: int = K["n"]
	var nb: PackedInt32Array = K["nb"]
	var w: PackedFloat32Array = K["w"]
	var dist := PackedInt32Array()
	dist.resize(n)
	dist.fill(-1)
	var q := PackedInt32Array()
	for r in K["roots"]:
		if not gone[r]:
			dist[r] = 0
			q.append(r)
	var h := 0
	while h < q.size():
		var i := q[h]
		h += 1
		for d in range(i * 6, i * 6 + 6):
			var o := nb[d]
			if o >= 0 and dist[o] < 0 and not gone[o]:
				dist[o] = dist[i] + 1
				q.append(o)
	var load_ := PackedFloat32Array()
	load_.resize(n)
	for hh in range(q.size() - 1, -1, -1):
		var i := q[hh]
		load_[i] += w[i]
		if dist[i] == 0:
			continue
		var c := 0
		for d in range(i * 6, i * 6 + 6):
			var o := nb[d]
			if o >= 0 and dist[o] == dist[i] - 1:
				c += 1
		var v := load_[i] / maxi(c, 1)
		for d in range(i * 6, i * 6 + 6):
			var o := nb[d]
			if o >= 0 and dist[o] == dist[i] - 1:
				load_[o] += v
	return [load_, dist]

func _layer(o) -> int:
	for i in range(NL):
		var l := (_next + i) % NL
		var w = owner[l]
		if w == null or not is_instance_valid(w) or w.dead:
			_next = l + 1
			owner[l] = o
			return l
	return -1

func ensure(s) -> Dictionary:
	if not s.st.is_empty():
		return s.st
	if not has(s) or s.dead:
		return {}
	var row: int = b.hdmg.row(s)
	if row == 0:
		return {}
	var l := _layer(s)
	if l < 0:
		return {}
	var K: Dictionary = D[s.kind]
	layers[l] = _blank.duplicate()
	var gone := PackedByteArray()
	gone.resize(K["n"])
	s.st = {"l": l, "K": K, "lost": 0.0, "gone": gone, "sites": [], "solve": -1.0, "pass": 0, "arc_t": 0.0, "fire_t": 0.0, "gz_t": 0.0, "gz": 0.0}
	b.hdmg.meta(row, Color(l + 1, randf(), b.gt, 0.0), K)
	dirty[l] = true
	live.append(s)
	return s.st

func _unit(s) -> float:
	return float(D[s.kind]["cell"]) * float(b.fleets[s.kind]["sc"]) * s.k

func _basis(s) -> Basis:
	return s.bas if s is Debris else b.basis_of(s)

func to_cell(s, p: Vector3) -> Vector3:
	var f: Dictionary = b.fleets[s.kind]
	var K: Dictionary = D[s.kind]
	return (_basis(s).transposed() * (p - s.pos) / (float(f["sc"]) * s.k) + (f["center"] as Vector3) - (K["org"] as Vector3)) / float(K["cell"])

func to_world(s, c: Vector3) -> Vector3:
	var f: Dictionary = b.fleets[s.kind]
	var K: Dictionary = D[s.kind]
	return s.pos + _basis(s) * (((K["org"] as Vector3) + c * float(K["cell"]) - (f["center"] as Vector3)) * (float(f["sc"]) * s.k))

## 沿 dir 從 p 往前找第一格還在的結構；找不到就取離彈道最近的一格
func _probe(s, p: Vector3, dir: Vector3) -> Vector3:
	var K: Dictionary = D[s.kind]
	var ix: PackedInt32Array = K["ix"]
	var gone: PackedByteArray = s.st["gone"] if not s.st.is_empty() else PackedByteArray()
	var t := -3.0
	while t < 40.0:
		var q := p + dir * t
		t += 0.4
		if q.x < 0.0 or q.y < 0.0 or q.z < 0.0 or q.x >= NX or q.y >= NY or q.z >= NZ:
			continue
		var i := ix[(int(q.y) * NX + int(q.x)) * NZ + int(q.z)]
		if i >= 0 and (gone.is_empty() or not gone[i]):
			return q
	var P: PackedVector3Array = K["P"]
	var best := Vector3(-1, 0, 0)
	var bd := INF
	for i in range(0, P.size(), 3):
		if not gone.is_empty() and gone[i]:
			continue
		var e := P[i] - p
		var a := e.dot(dir)
		var d := e.length_squared() - a * a + maxf(0.0, a) * 0.1
		if d < bd:
			bd = d
			best = P[i]
	return best

## 缺損不能跑在生命值前面
static func budget(s) -> float:
	return (0.46 if s.doomed else minf(MAX_LOST, 0.05 + 0.42 * (1.0 - s.hp / s.hp_max))) * (0.6 if TOUGH.has(s.kind) else 1.0)

static func radius(s, dmg: float) -> float:
	return clampf(12.5 * pow(dmg / 700.0, 1.0 / 3.0) * float(BULK[s.kind]), 5.0, 32.0)

## ch 0＝缺口（場取大）、1＝淺坑（累加）；兩者都加焦黑
func _stamp(st: Dictionary, c: Vector3, r: float, ch: int, k: float) -> void:
	var M: PackedByteArray = layers[st["l"]]
	layers[st["l"]] = null
	var R := r + (6.5 if ch == 0 else 0.9)
	var K: Dictionary = st["K"]
	var ix: PackedInt32Array = K["ix"]
	var gone: PackedByteArray = st["gone"]
	var lost := 0.0
	for y in range(maxi(0, floori(c.y - R)), mini(NY - 1, ceili(c.y + R)) + 1):
		for x in range(maxi(0, floori(c.x - R)), mini(NX - 1, ceili(c.x + R)) + 1):
			for z in range(maxi(0, floori(c.z - R)), mini(NZ - 1, ceili(c.z + R)) + 1):
				var d := (Vector3(x + 0.5, y + 0.5, z + 0.5) - c).length()
				if d > R:
					continue
				var ci := (y * NX + x) * NZ + z
				var o := AT[ci]
				if ch == 0:
					M[o + 3] = 255
					if d > r + 3.0:
						continue
					M[o] = maxi(M[o], int(clampf(0.5 + (r - d) / 3.0, 0.0, 1.0) * 255.0))
					var c1 := ix[ci]
					if M[o] > 127 and c1 >= 0 and not gone[c1]:   # 這格沒了
						gone[c1] = 1
						lost += (K["w"] as PackedFloat32Array)[c1]
					M[o + 2] = maxi(M[o + 2], int(maxf(0.0, 1.0 - maxf(0.0, d - r) / 2.6) * 255.0))
				else:
					M[o + 1] = mini(204, M[o + 1] + int(maxf(0.0, 1.0 - d / r) * k * 255.0))
					M[o + 2] = maxi(M[o + 2], mini(56, M[o + 2] + int(maxf(0.0, 1.0 - maxf(0.0, d - r) / 0.8) * k * 76.0)))
	st["gone"] = gone
	st["lost"] += lost / float(K["mass"])
	layers[st["l"]] = M
	dirty[st["l"]] = true

## 飛彈會炸在哪裡（世界座標）
func preview(s, p: Vector3, dir: Vector3) -> Vector3:
	var a := to_cell(s, p)
	var c := _probe(s, a, (to_cell(s, p + dir * 10.0) - a).normalized())
	return p if c.x < 0.0 else to_world(s, c)

## 飛彈（或艦內殉爆）：r＝炸掉的半徑（公尺）
func blast(s, p: Vector3, dir: Vector3, r: float) -> Variant:
	var st := ensure(s)
	if st.is_empty():
		return null
	var a := to_cell(s, p)
	var dv := (to_cell(s, p + dir * 10.0) - a).normalized()
	var c := _probe(s, a, dv)
	if c.x < 0.0:
		return null
	var R := r / _unit(s)
	if float(st["lost"]) > budget(s):
		R = minf(R, 0.6)
	c += dv * R * 0.35
	_stamp(st, c, R, 0, 1.0)
	st["solve"] = b.gt + 0.12
	st["pass"] = 0
	b.hdmg.meta(s.wslot, Color(int(st["l"]) + 1, randf(), b.gt, 0.0), st["K"])
	var S: Array = st["sites"]
	S.append({"c": c, "r": R, "n": -dv, "t": b.gt})
	if S.size() > 10:
		S.pop_front()
	return to_world(s, c)

## 雷射、快砲：很淺的坑，鄰近的自動累加在同一格；每艘每 0.08 秒最多算一次，傷害先累積
func graze(s, dmg: float, p: Vector3) -> bool:
	var st := ensure(s)
	if st.is_empty():
		return false
	st["gz"] += dmg
	if b.gt < float(st["gz_t"]) and b.gt > float(st["gz_t"]) - 1.0:
		return true
	st["gz_t"] = b.gt + 0.08
	var a := to_cell(s, p)
	var m: Vector3 = st["K"]["mid"]
	var c := _probe(s, a, Vector3(m.x - a.x, m.y - a.y, 0.0).normalized())   # 往艦體中軸找外殼
	if c.x >= 0.0:
		_stamp(st, c + Vector3(randf_range(-.4, .4), randf_range(-.4, .4), randf_range(-.4, .4)), 1.5, 1, minf(0.5, 0.10 + 9.0 * float(st["gz"]) / s.hp_max))
	st["gz"] = 0.0
	return true

## 把一群結構格挖空；l2 ≥ 0＝同時做出脫落塊的那一層（只留這些格）
func _remove(st: Dictionary, list: PackedInt32Array, l2: int) -> void:
	var K: Dictionary = st["K"]
	var M: PackedByteArray = layers[st["l"]]
	layers[st["l"]] = null
	var Q := _full.duplicate() if l2 >= 0 else PackedByteArray()
	var gone: PackedByteArray = st["gone"]
	var lost := 0.0
	for i in list:
		if not gone[i]:
			lost += (K["w"] as PackedFloat32Array)[i]
		gone[i] = 1
		for c in K["kids"][i]:
			var o := AT[c]
			if l2 >= 0:
				Q[o] = M[o]
				Q[o + 1] = M[o + 1]
				Q[o + 2] = maxi(150, M[o + 2])
				Q[o + 3] = 255
			M[o] = 255
			M[o + 2] = 255
			M[o + 3] = 255
	st["gone"] = gone
	st["lost"] += lost / float(K["mass"])
	layers[st["l"]] = M
	dirty[st["l"]] = true
	if l2 >= 0:
		layers[l2] = Q
		dirty[l2] = true

func _mid(K: Dictionary, list: PackedInt32Array) -> Vector3:
	var c := Vector3.ZERO
	for i in list:
		c += (K["P"] as PackedVector3Array)[i]
	return c / list.size()

func _puff(s, c: Vector3, k: float) -> void:
	var w := to_world(s, c)
	if w.distance_to(b.cam.global_position) > 9000.0:
		return
	var u := _unit(s)
	b.fxc.boom(w, s.vel, u * (1.1 + k * 0.12), 1.0, s.side)
	for i in range(8):
		b.fxc.emit(w, FxCore.rdir() * u * randf_range(1.0, 5.0) + s.vel, Color(1.7, .7, 3) if s.side == 1 else Color(3, 1.6, .5), u * .12, randf_range(.6, 1.6), .8, 3)

func _detach(s, st: Dictionary, list: PackedInt32Array) -> void:
	var K: Dictionary = st["K"]
	var c := _mid(K, list)
	var o: Debris = null
	var l := -1
	var r2 := 0
	if debris.size() < MAX_DEBRIS and not s.doomed:
		o = Debris.new()
		l = _layer(o)
		if l >= 0:
			r2 = b.hdmg.copy_row(s, o)
			if r2 == 0:
				owner[l] = null
	_remove(st, list, l if r2 > 0 else -1)
	_puff(s, c, minf(6.0, list.size() / 4.0))
	if r2 == 0:
		return
	var f: Dictionary = b.fleets[s.kind]
	var u := _unit(s)
	o.kind = s.kind
	o.side = s.side
	o.k = s.k
	o.wslot = r2
	o.st = {"l": l, "K": K}
	b.hdmg.meta(r2, Color(l + 1, randf(), b.gt, 1.0), K)
	o.bas = b.basis_of(s)
	o.com = (K["org"] as Vector3) + c * float(K["cell"]) - (f["center"] as Vector3)
	o.cen = to_world(s, c)
	var out: Vector3 = (o.cen - s.pos).normalized() if o.cen.distance_to(s.pos) > 1.0 else Vector3.UP
	o.vel = s.vel + out * u * randf_range(.5, 1.1) + FxCore.rdir()
	o.ax = FxCore.rdir()
	o.w = randf_range(.08, .3) / (1.0 + list.size() * .01)
	o.t0 = b.gt
	o.life = randf_range(14.0, 20.0)
	o.size = pow(list.size(), 1.0 / 3.0) * u
	_place(o)
	debris.append(o)

func _place(o: Debris) -> void:
	o.pos = o.cen - o.bas * (o.com * (float(b.fleets[o.kind]["sc"]) * o.k))

## 結構求解一次（背景執行緒，只讀不寫）：回傳斷開的群與超載的格
static func _solve(K: Dictionary, gone: PackedByteArray) -> Dictionary:
	var n: int = K["n"]
	var lab := _label(n, K["nb"], gone)
	var id: PackedInt32Array = lab[0]
	var size: PackedInt32Array = lab[1]
	if size.is_empty():
		return {}
	var cnt := {}
	for r in K["roots"]:
		if not gone[r]:
			cnt[id[r]] = int(cnt.get(id[r], 0)) + 1
	var main := -1
	var best := 0
	for c in cnt:
		if cnt[c] > best:
			best = cnt[c]
			main = c
	if main < 0 or size[main] < n * 0.2:
		main = _argmax(size)
	var loose: PackedInt32Array = K["loose"]
	var parts := {}
	var g2 := gone.duplicate()
	for i in range(n):
		if id[i] < 0 or id[i] == main:
			continue
		g2[i] = 1
		if loose[i] != K["main0"]:
			continue
		if not parts.has(id[i]):
			parts[id[i]] = []
		parts[id[i]].append(i)
	var lo := _loads(K, g2)
	var ld: PackedFloat32Array = lo[0]
	var dist: PackedInt32Array = lo[1]
	var cap: PackedFloat32Array = K["cap"]
	var over: Array = []
	for i in range(n):
		if dist[i] > 0 and ld[i] > cap[i]:
			over.append([ld[i] / cap[i], i])
	over.sort_custom(func(a, c): return a[0] > c[0])
	var cut := PackedInt32Array()
	for q in over.slice(0, 6):
		cut.append(q[1])
	var L: Array = []
	for c in parts:
		L.append(PackedInt32Array(parts[c]))
	L.sort_custom(func(a, c): return a.size() > c.size())
	return {"parts": L, "over": cut}

func _apply(s, R: Dictionary) -> bool:
	var st: Dictionary = s.st
	if R.is_empty() or st.is_empty():
		return false
	var K: Dictionary = st["K"]
	var n: int = K["n"]
	var any := false
	for p in R["parts"]:
		if p.size() > n * float(K["chunk"]) or float(st["lost"]) + p.size() / float(n) > budget(s) + 0.1:
			continue
		if p.size() >= 4:
			_detach(s, st, p)
		else:
			_remove(st, p, -1)
			_puff(s, _mid(K, p), 1.0)
		any = true
	if float(st["lost"]) < budget(s) and not (R["over"] as PackedInt32Array).is_empty():
		_remove(st, R["over"], -1)
		_puff(s, _mid(K, R["over"]), R["over"].size())
		any = true
	return any

func stop() -> void:   # 離開場景前呼叫：等背景計算結束
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if _prep >= 0 and not ready_:
		WorkerThreadPool.wait_for_task_completion(_prep)
		_prep = -1

func _run_solver() -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		var s = _job["s"]
		if is_instance_valid(s) and not s.dead:
			if _apply(s, _out) and int(s.st["pass"]) < 14:
				s.st["pass"] += 1
				s.st["solve"] = b.gt + 0.22
	for s in live:
		if s.dead or s.st.is_empty():
			continue
		if float(s.st["solve"]) >= 0.0 and b.gt >= float(s.st["solve"]):
			s.st["solve"] = -1.0
			var K: Dictionary = s.st["K"]
			var g: PackedByteArray = (s.st["gone"] as PackedByteArray).duplicate()
			_job = {"s": s}
			_task = WorkerThreadPool.add_task(func(): _out = _solve(K, g))
			return

## 電弧：在缺口邊緣兩點之間跳
func _arc(s, p: Vector3, q: Vector3, w: float) -> void:
	var u := _unit(s)
	var a := to_world(s, p)
	var e := to_world(s, q)
	var col := Color(3.2, 1.6, 6.5) if s.side == 1 else Color(1.8, 3.4, 6.5)
	var prev := a
	for i in range(1, 6):
		var r := e if i == 5 else a.lerp(e, i / 5.0) + Vector3(randf_range(-.32, .32), randf_range(-.32, .32), randf_range(-.32, .32)) * u
		b.fxc.beam(prev, r, col, w, randf_range(.05, .11))
		prev = r
	b.fxc.emit(a, s.vel, col, w * 14.0, .07)
	b.fxc.emit(e, s.vel, col, w * 9.0, .06)

static func _rim(q: Dictionary) -> Vector3:
	var d := FxCore.rdir()
	if d.dot(q["n"]) > 0.5:
		d = -d
	return (q["c"] as Vector3) + d * float(q["r"]) * 0.95

func _effects(dt: float) -> void:
	var cp: Vector3 = b.cam.global_position
	var near: Array = []
	for s in live:
		if s.dead or s.hidden or (s.st["sites"] as Array).is_empty():
			continue
		var d: float = s.pos.distance_to(cp)
		if d < 6500.0:
			near.append([d, s])
	near.sort_custom(func(a, c): return a[0] < c[0])
	var fx: FxCore = b.fxc
	var rank := -1
	for z in near.slice(0, 8):
		rank += 1
		var s = z[1]
		var st: Dictionary = s.st
		var S: Array = st["sites"]
		var u := _unit(s)
		var f := .45 if z[0] > 3500.0 else 1.0
		var foe: bool = s.side == 1
		st["fire_t"] -= dt
		st["arc_t"] -= dt
		if float(st["fire_t"]) <= 0.0:
			st["fire_t"] = (.12 if rank < 2 else .2) / f   # 最近的兩艘全量，其餘減半
			for i in range(mini(3, S.size())):
				var q: Dictionary = S[randi() % S.size()]
				var h := .4 + .6 * exp(-(b.gt - float(q["t"])) / 14.0)
				var p := to_world(s, _rim(q))
				var nw := (to_world(s, (q["c"] as Vector3) + (q["n"] as Vector3)) - to_world(s, q["c"])) / u
				var r := maxf(4.0, float(q["r"]) * u)
				var v: Vector3 = s.vel + nw * randf_range(4, 14)
				if randf() < h:
					fx.boom(p, v, r * randf_range(.35, .65), randf_range(.7, 1.2), s.side, 0.0, .85)
				if randf() < .08 * h:
					fx.boom(p, s.vel * .4 + nw * 8.0, r * randf_range(.2, .36), randf_range(1.8, 3.0), s.side, 0.0, .10)
				if randf() < .5:
					fx.emit(p, nw * randf_range(10, 45) + FxCore.rdir() * 12.0 + s.vel, Color(1.7, .7, 3) if foe else Color(3, 1.6, .5), randf_range(.9, 1.8), randf_range(.5, 1.2), 1.2, 3)
		if float(st["arc_t"]) <= 0.0:
			st["arc_t"] = randf_range(.04, .3) / f / minf(1.6, .7 + S.size() * .15)
			var q: Dictionary = S[randi() % S.size()]
			for i in range(2 if randf() < .3 else 1):
				_arc(s, _rim(q), _rim(q), maxf(.35, u * .05))
			if z[0] < 2500.0 and randf() < .35:
				b.hfx.light(to_world(s, (q["c"] as Vector3) + (q["n"] as Vector3)), Color(.7, .4, 1) if foe else Color(.5, .75, 1), u * 9.0, 5.0, .12)

func step(dt: float) -> void:
	if not ready_:
		if _prep >= 0 and WorkerThreadPool.is_task_completed(_prep):
			WorkerThreadPool.wait_for_task_completion(_prep)
			ready_ = true
		return
	if b.gt < last - 0.5:   # 重新開局
		owner.fill(null)
		live.clear()
		debris.clear()
	last = b.gt
	for i in range(live.size() - 1, -1, -1):
		if live[i].dead:
			live.remove_at(i)
	_run_solver()
	for i in range(debris.size() - 1, -1, -1):
		var o: Debris = debris[i]
		var age: float = b.gt - o.t0
		if age > o.life:
			o.dead = true
			debris.remove_at(i)
			continue
		o.cen += o.vel * dt
		o.bas = (Basis(o.ax, o.w * dt) * o.bas).orthonormalized()
		_place(o)
		o.fire_t -= dt
		if o.fire_t <= 0.0 and age < 9.0 and o.cen.distance_to(b.cam.global_position) < 5000.0:
			o.fire_t = .22
			b.fxc.boom(o.cen + FxCore.rdir() * o.size * .3, o.vel, o.size * randf_range(.15, .28), randf_range(.7, 1.2), o.side, 0.0, .7)
	_effects(dt)

func _dval(o: Debris) -> float:
	return 4.0 * (o.wslot + (256 if o.side == 1 else 0)) + 2.0 + clampf((b.gt - o.t0 - o.life + 5.0) / 5.0, 0.0, .99)

## 每幀畫圖前：上傳改過的遮罩、把脫落塊與內部骨架排進繪製
func render(vg: VGeo) -> void:
	if not ready_:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var c := 0
	for l in dirty.keys():
		if now - up_t[l] < 0.09:
			continue
		up_t[l] = now
		dirty.erase(l)
		tex_res.update_layer(Image.create_from_data(TW, TH, false, Image.FORMAT_RGBA8, layers[l]), l)
		c += 1
		if c >= 6:
			break
	var cp: Vector3 = b.cam.global_position
	var fr: Array = b.cam.get_frustum()
	for kind in guts:
		var f: Dictionary = b.fleets[kind]
		var cen: Vector3 = f["center"]
		var sc: float = f["sc"]
		vg.start_kind(kind + "~")
		var mm: MultiMesh = guts[kind]["mm"]
		var gk: float = guts[kind]["k"]
		var n := 0
		for o in debris:
			if o.kind != kind:
				continue
			var bs: Basis = o.bas * (sc * o.k)
			var xf := Transform3D(bs, o.pos - bs * cen)
			vg.push(kind + "~", xf, sc * o.k, 0.0, _dval(o) + CUT, 0.0)
			if n < mm.instance_count and o.cen.distance_to(cp) < 4000.0 and _seen(fr, o.cen, o.size):
				mm.set_instance_transform(n, xf.scaled_local(Vector3.ONE * gk))
				mm.set_instance_custom_data(n, Color(_dval(o), 0, 0, 0))
				n += 1
		for s in live:
			if s.kind != kind or s.dead or s.hidden or n >= mm.instance_count or (s.st["sites"] as Array).is_empty() or s.pos.distance_to(cp) > 4000.0 or not _seen(fr, s.pos, float((f["size"] as Vector3).z) * sc * s.k * .65):   # build 92：沒有破口、太遠、不在畫面裡的都不畫骨架
				continue
			var bs: Basis = b.basis_of(s) * (sc * s.k)
			mm.set_instance_transform(n, Transform3D(bs, s.pos - bs * cen).scaled_local(Vector3.ONE * gk))
			mm.set_instance_custom_data(n, Color(b.hdmg.pack(s) - CUT, 0, 0, 0))
			n += 1
		mm.visible_instance_count = n

## 視野剔除（MultiMesh 整批共用一個外框，引擎不會替個別實例剔除）
static func _seen(fr: Array, p: Vector3, r: float) -> bool:
	for q: Plane in fr:
		if q.distance_to(p) > r:
			return false
	return true

## 挖空版著色器只給看得出差別的船：只被磨到表面的，1.6 公里外用一般版
func cut_flag(s) -> float:
	return 0.0 if (s.st["sites"] as Array).is_empty() and s.pos.distance_squared_to(b.cam.global_position) > 2.6e6 else CUT

## 炸開：碎塊接手這一層
func to_wreck(s, g) -> void:
	if s.st.is_empty():
		return
	owner[s.st["l"]] = g
	g.st = s.st
	live.erase(s)
