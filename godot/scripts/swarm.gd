class_name SwarmFx
extends Node3D
## 蟲群（Build 100）：載入模型、三級細節批次繪製、把 C++ 核心（swarm.hpp）回報的事件變成畫面、聲音與傷害
static var PALS: Array = []
static func load_models(path := "res://data/swarm/bugs.bin") -> Dictionary:   # 名稱 → [各級 ArrayMesh]；格式見 tools-src/swarm/kit.py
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
			var b := int(q["i0"]) * 2
			for i in range(0, I.size(), 3):   # Godot 的正面是順時針
				I[i] = ib.decode_u16(b + i * 2)
				I[i + 1] = ib.decode_u16(b + i * 2 + 4)
				I[i + 2] = ib.decode_u16(b + i * 2 + 2)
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
	return m

# ───────────── 戰場上的蟲群 ─────────────
const NAMES := ["Juvenile Sting", "Lesser Sting", "Gnaw Sting", "True Sting", "True Sting (Complete)"]
const KINDS := ["frig", "cruis", "ipc", "cap", "hss", "xzd", "moon", "awacs", "fgt", "ifgt", "king"]   # 與 battle.gd 的 _core_fix 共用順序
const CAPS := [40, 40, 60, 260, 200, 420, 8000]   # 各組容量：近（幼次、蝕、真）、中（同）、遠
var b                       # battle
var mms: Array = []
var refs := {}              # 蟲編號 → 當作目標用的 BShip 替身
var used := {}              # 編號 → 最後使用時刻
var stats := PackedInt32Array([0, 0, 0, 0, 0, 0, 0])
var hurt := {}              # 艦序號 → [累積傷害, 位置]
var pops := 0
var my_kills := 0
var birth_t := 0.0
var lod := Vector2(170, 760)
var cap := 5000

func setup(battle) -> void:
	b = battle
	var M := load_models()
	var mat := material()
	for g in range(7):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = M["far"][0] if g == 6 else M[["juvenile", "gnaw", "true"][g % 3]][g / 3]
		mm.instance_count = CAPS[g]
		mm.visible_instance_count = 0
		mm.custom_aabb = AABB(Vector3.ONE * -60000.0, Vector3.ONE * 120000.0)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mms.append(mm)
	cap = [8000, 6000, 4000, 6000][clampi(int(b.opt.get("preset", 1)), 0, 3)]
	var ext := PackedVector3Array()
	var guns := PackedFloat32Array()
	for k in KINDS:
		var e := Vector3.ONE * 8.0
		if b.DEF.has(k):
			var s = b.BShip.new()
			s.kind = k
			s.rad = float(b.DEF[k]["rad"])
			e = b.hull_ext(s)
		ext.append(Vector3(maxf(e.x, 4.0), maxf(e.y, 4.0), maxf(e.z, 4.0)))
		guns.append_array([float(Flak.N.get(k, 0)), float(Flak.R.get(k, 1500.0)), 1500.0, 1.0])
	b.core.swarm_setup(ext, guns, cap, 1.0, randi() % 100000 + 1)

func count() -> int:
	return stats[0]

func spawn(kind: int, pos: Vector3, spread: float, vel: Vector3, n: int) -> void:
	b.core.swarm_spawn(kind, pos, spread, vel, n)

## 一團蟲雲：依波次混合品種
func cloud(pos: Vector3, vel: Vector3, n: int, elite: int, spread: float) -> void:
	for q in [[0, .46], [2, .18], [3, .26], [1, .10]]:
		spawn(q[0], pos, spread, vel, roundi(n * q[1]))
	if elite > 0:
		spawn(4, pos, spread * .6, vel, elite)

## 把一隻蟲當成目標（鎖定、AI、飛彈都用同一個替身）
func ref_of(id: int):
	if id < 0:
		return null
	used[id] = b.gt
	if refs.has(id):
		return refs[id]
	var s = b.BShip.new()
	s.kind = "bug"
	s.id = id
	s.bug = true
	s.side = 1
	s.d = b.DEF["bug"].duplicate()
	s.hp_max = float(s.d["hp"])
	refs[id] = s
	_sync(PackedInt32Array([id]))
	return s if not s.dead else null

func _sync(ids: PackedInt32Array) -> void:
	var D: PackedFloat32Array = b.core.swarm_sync(ids)
	for i in range(ids.size()):
		var s = refs[ids[i]]
		var o := i * 8
		if D[o] < 0.0:
			s.dead = true
			refs.erase(ids[i])
			used.erase(ids[i])
			continue
		var k := int(D[o])
		s.d["name"] = NAMES[k]
		s.rad = [6.0, 6.0, 7.0, 10.0, 17.0][k]
		s.pos = Vector3(D[o + 1], D[o + 2], D[o + 3])
		s.vel = Vector3(D[o + 4], D[o + 5], D[o + 6])
		s.hp = s.hp_max * D[o + 7]

func near(p: Vector3, r: float):
	var L: PackedInt32Array = b.core.swarm_near(p, r, 1)
	return ref_of(L[0]) if L.size() > 0 else null

func step(dt: float) -> void:
	pops = 0
	var ids := PackedInt32Array()
	for id in refs.keys():
		if b.gt - float(used[id]) > 6.0 and refs[id] != b.pl.get("target"):
			refs[id].dead = true
			refs.erase(id)
			used.erase(id)
		else:
			ids.append(id)
	var E: PackedFloat32Array = b.core.swarm_step(dt, b.cam.global_position)
	if ids.size() > 0:
		_sync(ids)
	var fx: FxCore = b.fxc
	var cp: Vector3 = b.cam.global_position
	for i in range(0, E.size(), 9):
		var p := Vector3(E[i + 3], E[i + 4], E[i + 5])
		var q := Vector3(E[i + 6], E[i + 7], E[i + 8])
		var a := E[i + 1]
		match int(E[i]):
			1:
				var h: Array = hurt.get_or_add(int(a), [0.0, p])
				h[0] += E[i + 2]
				h[1] = p
			2:
				_pop(p, Vector3.ZERO, 1, cp, true)
			3:   # 噴射：毒液束
				var c := Color(2.4, .25, .5) if a > 2.5 else Color(1.9, .5, .35)
				fx.beam(p, q, c, 2.6 if a > 2.5 else 1.4, .22, p.distance_to(q) * .6)
				fx.emit(q, Vector3.ZERO, c, 9.0 if a > 2.5 else 5.0, .22, 0.0, 1)
			4:
				if p.distance_squared_to(cp) < 1.6e7:
					fx.emit(p, q, Color(1.6, .3, 1.0), 26.0, .5, 0.0, 1)
					if a < .5 and b.gt > birth_t:
						birth_t = b.gt + 1.2
						b.sfx_play("swarm_hatch" if b.sfx.has("swarm_hatch") else "shield_hit", p, -8.0, .4, 260.0)
			5:
				if E[i + 2] > .5:
					my_kills += 1
					b.pl["kills"] += 1
					b.kill_t = b.gt
				b.kills += 1
				_pop(p, q, int(a), cp, false)
			6:
				var kd: String = KINDS[int(a)]
				var col: Color = b.DEF[kd]["flak"]["col"]
				var d := p.distance_to(q)
				fx.beam(p, q, col * 1.6, 1.5, d / 1500.0, 34.0, E[i + 2], .8)
			7:
				if p.distance_squared_to(cp) < 6.0e6:
					for z in range(3):
						fx.emit(q, FxCore.rdir() * randf_range(15, 50), Color(2.4, 1.3, .6), randf_range(.8, 1.6), randf_range(.3, .8), 1.2, 3)
	if b.tick_n % 6 == 0:   # 傷害每 6 幀結算一次：護盾與毀損效果不必每幀觸發
		for sl in hurt:
			var s = b.core_ships[sl]
			if s != null and not s.dead:
				b.damage(s, hurt[sl][0], hurt[sl][1], null)
		hurt.clear()
		stats = b.core.swarm_stats()

func _pop(p: Vector3, v: Vector3, k: int, cp: Vector3, big: bool) -> void:
	var d := p.distance_to(cp)
	if d > 9000.0:
		return
	pops += 1
	var fx: FxCore = b.fxc
	if big:
		if pops < 22:
			fx.boom(p, Vector3.ZERO, 30.0, .8, 0)
			fx.emit(p, Vector3.ZERO, Color(3.2, 1.5, .4), 90.0, .25, 0.0, 1)
		if d < 2500.0:
			b.sfx_play("explosion_small", p, -4.0, .05, 420.0)
			b.hfx.light(p, Color(1, .55, .2), 260.0, 6.0, .3)
		return
	var s: float = [5.0, 7.0, 6.0, 9.0, 18.0][k]
	var c: Color = [Color(1.6, .3, .25), Color(2.4, 1.0, .25), Color(1.5, .35, 1.7), Color(1.9, .2, .4), Color(2.4, .3, .3)][k]
	if pops < 40:
		fx.emit(p, v * .3, c * 1.2, s * 2.6, .22, 0.0, 1)
	if pops < 26 and d < 4500.0:   # 汁液與碎殼
		fx.boom(p, v * .35, s * 1.1, .55, 1, 0.0, .55)
		for i in range(5 if d < 1200.0 else 2):
			fx.emit(p, v * .4 + FxCore.rdir() * randf_range(12, 60), c, s * randf_range(.1, .24), randf_range(.4, 1.2), .9, 3)
	if d < 1100.0:
		b.sfx_play("swarm_die" if b.sfx.has("swarm_die") else "hit_hull", p, -6.0, .05, 160.0)

func draw() -> void:
	var c: Camera3D = b.cam
	var pl := PackedFloat32Array()
	for q in c.get_frustum():
		pl.append_array([q.normal.x, q.normal.y, q.normal.z, q.d])
	var z: float = tan(deg_to_rad(35.0)) / tan(deg_to_rad(c.fov * .5))
	var r: Array = b.core.swarm_draw(c.global_position, pl, lod * z, PackedInt32Array(CAPS))
	var n: PackedInt32Array = r[7]
	for g in range(7):
		if n[g] > 0:
			(mms[g] as MultiMesh).buffer = r[g]
		(mms[g] as MultiMesh).visible_instance_count = n[g]

func blast(p: Vector3, r: float, mine: bool) -> int:
	return b.core.swarm_blast(p, r, mine)
