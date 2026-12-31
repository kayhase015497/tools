class_name SwarmFx
extends Node3D
@warning_ignore_start("integer_division")   # 刻意的寫法
## 蟲群（Build 100）：載入模型、三級細節批次繪製、把 C++ 核心（swarm.hpp）回報的事件變成畫面、聲音與傷害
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
	return m

# ───────────── 戰場上的蟲群 ─────────────
const NAMES := ["Juvenile Sting", "Lesser Sting", "Gnaw Sting", "True Sting", "True Sting (Complete)"]
const KINDS := ["frig", "cruis", "ipc", "cap", "hss", "xzd", "moon", "awacs", "fgt", "ifgt", "king"]   # 與 battle.gd 的 _core_fix 共用順序
const CAPS := [40, 40, 60, 260, 200, 420, 32000]   # 各組容量：近（幼次、蝕、真）、中（同）、遠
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
# 平衡參數（tools-src/godot/perf/swarm_war.gd 可用環境變數覆寫來試）
var t_n := 3.6        # 每波數量（build 104 加倍）
var t_breed := 10.0   # 真蟄蟲每幾秒分裂一次（使用者 2026-12-31 指定 10 秒）
var t_soft := .65      # 自然分裂到上限的這個比例就暫停；王蟲翻倍與增援可以超過
var t_c1 := .35       # 各艦隊規模的數量上限（4x＝1）
var t_c2 := .55
var t_c3 := .8
var t_kb := 45.0      # 王蟲每幾秒繁殖一次：場上活著的蟲直接翻倍（使用者指定）
var soft := 8000
const D_SC := [.64, .72, .84, 1.05]   # 各艦隊規模的蟲傷害（1x～4x）
const K_SC := [.55, .8, 1.0, 1.15]    # 各艦隊規模的王蟲血量
var t_grow := 150.0    # 每一波多幾隻（再乘 t_n 與艦隊規模）
var t_beam := 16       # 旗艦主砲一道光束最多打穿幾隻
var t_bug := 0.85      # 大艦挑目標時選蟲（不選王蟲）的機率
var t_king := 9.0     # 王蟲血量倍率
var t_gun := 3.5     # 艦艇快砲擊殺率
var t_hssd := 0.7     # 對空間站的傷害倍率（damage() 會先依艦隊規模打折）
var t_hss := 0.2     # 直撲黑塔空間站的比例
var t_blast := 65.0   # 艦載飛彈的爆炸半徑（玩家的飛彈固定 75）
var t_dmg := 1.0      # 蟲的傷害
var t_kami := 100.0    # 次蟄蟲撞空間站（還要乘 t_dmg 與 t_hssd）
var t_king_dmg := 1.0 # 王蟲武器的傷害
var us := 0           # C++ 這一步花的時間（量測用）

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
	var base: int = [32000, 24000, 12000, 24000][clampi(int(b.opt.get("preset", 1)), 0, 3)]
	cap = int(base * float([t_c1, t_c2, t_c3, 1.0][b.fsc() - 1]))
	soft = int(cap * t_soft)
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
	if OS.has_environment("SWT"):
		for kv in OS.get_environment("SWT").split(","):
			set(kv.get_slice("=", 0), str_to_var(kv.get_slice("=", 1)))
	b.core.swarm_setup(ext, guns, cap, t_dmg * float(D_SC[b.fsc() - 1]) * b.enemy_dmg * 32000.0 / base, randi() % 100000 + 1)
	b.core.swarm_set("guns", t_gun)
	b.core.swarm_set("hss", t_hss)
	b.core.swarm_set("kami", t_kami * base / 32000.0)
	b.core.swarm_set("soft", soft)
	b.core.swarm_set("breed", t_breed)

var buzz: AudioStreamPlayer
var buzz_k := 0.0
func _buzz(dt: float) -> void:   # 振翅聲群：鏡頭周圍的蟲越多越大聲
	if buzz == null:
		if not b.sfx.has("swarm_loop"):
			return
		buzz = AudioStreamPlayer.new()
		var st: AudioStreamMP3 = b.sfx["swarm_loop"][0]
		st.loop = true
		buzz.stream = st
		buzz.bus = "SFX"
		buzz.volume_db = -60.0
		add_child(buzz)
		buzz.play()
	if b.tick_n % 8 == 0:
		buzz_k = b.core.swarm_near(b.cam.global_position, 900.0, 140).size() / 140.0
	buzz.volume_db = lerpf(buzz.volume_db, -60.0 if buzz_k < .02 or b.result != "" else lerpf(-30.0, -9.0, sqrt(buzz_k)), minf(1.0, dt * 2.5))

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
	_buzz(dt)
	var ids := PackedInt32Array()
	for id in refs.keys():
		if b.gt - float(used[id]) > 6.0 and refs[id] != b.pl.get("target"):
			refs[id].dead = true
			refs.erase(id)
			used.erase(id)
		else:
			ids.append(id)
	var us0 := Time.get_ticks_usec()
	var E: PackedFloat32Array = b.core.swarm_step(dt, b.cam.global_position)
	us = Time.get_ticks_usec() - us0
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
	king_step(dt)
	if b.tick_n % 6 == 0:   # 傷害每 6 幀結算一次：護盾與毀損效果不必每幀觸發
		for sl in hurt:
			var s = b.core_ships[sl]
			if s != null and not s.dead:
				b.damage(s, hurt[sl][0] * (t_hssd if s.kind == "hss" else 1.0), hurt[sl][1], null)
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
	_king_draw()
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

# ───────────── 碎星王蟲 ─────────────
## 攻擊輪替，每招都先蓄力（頰縫、口腔變亮，嘴張開）：光束、光矛、水晶球、放出次蟄蟲；每 2 分鐘直接生出 10 隻真蟄蟲
const ACTS := ["beam", "spear", "kami", "beam", "bomb", "spear", "kami"]
const CHG := {"beam": 2.2, "spear": 1.6, "kami": 1.8, "bomb": 4.0}
const C_KING := Color(0.12, 0.62, 1.0)
var king = null
var rig: Array = []      # [節點, 種類, 支點, 左右]
var rig_mat: ShaderMaterial
var act := ""
var act_i := 0
var act_t := 6.0
var glow := 0.0          # 蓄力亮度 0～1
var jaw := 0.0
var born_t := 0.0
var breed_t := 30.0
var orb = null
var orb_node: Node3D
var orb_to := Vector3.ZERO
var hurt_t := 0.0
var hp_last := 0.0
var kmats: Array = []

func king_begin(k) -> void:
	king = k
	born_t = b.gt
	hp_last = k.hp
	var M := load_models()
	rig_mat = material()
	rig_mat.set_shader_parameter("view_kind", 5.0)
	rig_mat.set_shader_parameter("rate", 0.11)
	for q in RIG:
		for sx in ([1, -1] if (q[0] as String).begins_with("king_man") else [1]):
			var mi := MeshInstance3D.new()
			mi.mesh = M[q[0]][0]
			mi.material_override = rig_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.extra_cull_margin = 200.0
			add_child(mi)
			rig.append([mi, q[0], q[1], sx])
	for m in b.vg.mats:
		if m.resource_name in ["king_glow", "king_cheek"]:
			kmats.append(m)

func king_pt(l: Vector3) -> Vector3:   # 模型座標 → 世界
	var f: Dictionary = b.fleets["king"]
	return king.pos + b.basis_of(king) * ((l - (f["center"] as Vector3)) * float(f["sc"]) * king.k)

## 天空沉下來（Build 102）：蟲群任務一開始就偏暗，王蟲登場後再壓一層，牠死了才亮回來。只動背景能量，艦隊的主光不變
var gloom := 1.0
var env: Environment
func _gloom_step(dt: float) -> void:
	if env == null:
		for c in b.get_children():
			if c is WorldEnvironment:
				env = (c as WorldEnvironment).environment
		if env == null:
			return
	var to := .72
	if king != null:
		to = 1.0 if king.dead else .52
	elif b.void_q.size() > 0 and b.wave >= b.SWARM_KING_WAVE:
		to = .46
	gloom = move_toward(gloom, to, dt * .14)
	env.background_energy_multiplier = gloom

func _exit_tree() -> void:
	if env != null:
		env.background_energy_multiplier = 1.0

func king_step(dt: float) -> void:
	_gloom_step(dt)
	_orb_step(dt)
	if king == null or king.dead:
		if not rig.is_empty():   # 死亡：大顎與膜翅隨爆炸碎散
			for q in rig:
				_shards((q[0] as Node3D).global_position, 14)
				(q[0] as Node3D).queue_free()
			rig.clear()
			b.sfx_play("king_roar", b.cam.global_position, 0.0, 0.0, 9000.0)
		return
	var age: float = b.gt - born_t
	act_t -= dt
	breed_t -= dt
	if king.hp < hp_last - king.hp_max * 0.05:
		hp_last = king.hp
		if b.gt > hurt_t:
			hurt_t = b.gt + 7.0
			b.sfx_play("king_hurt", king.pos, 0.0, 0.0, 5000.0)
			jaw = 1.0
	if breed_t <= 0.0:
		breed_t = t_kb
		b.core.swarm_twice()
		b._flash(king.pos, 1500.0, 1.2, C_KING)
		for i in range(3):
			(b.fxc as FxCore).emit(king.pos, king.vel, C_KING * .8, 60.0, 2.4, 0.0, 2, 1500.0 + i * 700.0, i * .25)
		b.sfx_play("swarm_hatch", king.pos, 0.0, 0.0, 3000.0)
		b.say("The Swarm King is breeding — the entire Swarm doubles!", "碎星王蟲繁殖——全場蟲群數量翻倍！", true)
	if act == "" and act_t <= 0.0 and age > 5.0:
		act = ACTS[act_i % ACTS.size()]
		act_i += 1
		if act == "bomb" and orb != null and not orb.dead:
			act = "beam"
		act_t = CHG[act]
		b.sfx_play("king_charge", king.pos, 0.0, 0.0, 4500.0)
		if act == "bomb":
			b.say("Crystal core forming above the King — shoot it down!", "王蟲頭頂凝聚水晶球——擊落它！", true)
			_orb_make()
	elif act != "":
		var k := 1.0 - clampf(act_t / float(CHG[act]), 0.0, 1.0)
		glow = k * k
		jaw = maxf(jaw, k)
		if randf() < dt * 60.0:   # 蓄力時光點往嘴裡吸
			var m := king_pt(Vector3(0, -.05, .55) if act != "bomb" else Vector3(0, .62, .1))
			var o: Vector3 = FxCore.rdir() * randf_range(90, 220)
			(b.fxc as FxCore).emit(m + o, king.vel - o * 1.4, C_KING * 2.4, randf_range(5, 11), .7, 0.0, 1)
		if act_t <= 0.0:
			_king_fire(act)
			act = ""
			act_t = randf_range(3.2, 5.2) * (0.72 if king.hp < king.hp_max * 0.4 else 1.0)
	else:
		glow = maxf(0.0, glow - dt * 1.4)
	jaw = maxf(glow, jaw - dt * 0.8)

func _king_fire(a: String) -> void:
	var fx: FxCore = b.fxc
	var mouth := king_pt(Vector3(0, -.06, .55))
	match a:
		"beam":
			for i in range(3):
				var t = b.rand_big(king.pos, 0, 5200.0)
				if t != null:
					b._fire_beam(king, t, {"dmg": 1500.0 * t_king_dmg * b.enemy_dmg, "w": 26.0, "col": Color(0.1, 0.6, 1.0)})
		"spear":
			for i in range(12):   # 光矛：先在身側浮現一圈，再一齊射出（只打大艦）
				var an := TAU * i / 12.0
				var tg = b.rand_big(king.pos, 0, 5600.0)
				if tg == null:
					continue
				var bs: Basis = b.basis_of(king)
				var m = b.BShot.new()
				var dir := (bs.x * cos(an) + bs.y * sin(an)).normalized()
				m.pos = king.pos + dir * 260.0 + bs.z * 60.0
				m.fwd = (bs.z + dir * .5).normalized()
				m.vel = m.fwd * 60.0
				m.spd = 60.0
				m.life = 18.0
				m.big = true
				m.homing = true
				m.vls = true
				m.stage = 0
				m.t1 = 0.5 + i * 0.05
				m.cold = 40.0
				m.up = dir
				m.dv = king.vel
				m.dmg = 420.0 * t_king_dmg * b.enemy_dmg
				m.side = 1
				m.src = king
				m.tgt = tg
				m.w = 7.0
				m.len = 90.0
				m.col = Color(0.35, 1.5, 3.2)
				b.add_missile(m)
				fx.emit(m.pos, king.vel, C_KING * 3.0, 40.0, .6, 0.0, 1)
			b.sfx_play("missile_launch", king.pos, 0.0, 0.0, 3000.0)
		"kami":
			for sx in [-1, 1]:
				spawn(1, king_pt(Vector3(.5 * sx, .1, -.3)), 70.0, b.basis_of(king) * Vector3(90 * sx, 30, 40), 32)
			b.sfx_play("swarm_hatch", king.pos, 0.0, 0.0, 3000.0)
			b.say("Lesser Stings released — they're suicide drones!", "王蟲放出大批次蟄蟲——會自爆，快擊落！", true)
		"bomb":
			_orb_launch()
	b._flash(mouth, 420.0, .35, C_KING)

func _orb_make() -> void:
	orb = b.mk_ship("orb", king_pt(Vector3(0, .62, .08)))
	orb_node = Node3D.new()
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()   # 低面數＝多面體水晶
	m.radius = 46.0
	m.height = 92.0
	m.radial_segments = 9
	m.rings = 4
	mi.mesh = m
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/crystal_orb.gdshader")
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	orb_node.add_child(mi)
	add_child(orb_node)
	orb_node.scale = Vector3.ONE * .02
	orb_node.position = orb.pos
	orb.mt = 0.0
	orb.mode = 0

func _orb_launch() -> void:
	if orb == null or orb.dead:
		return
	orb.mode = 1
	var t = b.rand_big(orb.pos, 0, 9000.0)
	for a in b.bigs():   # 三分之一機率直取空間站
		if a.kind == "hss" and not a.dead and randf() < 0.34:
			t = a
	orb.tgt = t
	orb_to = t.pos if t != null else orb.pos + b.basis_of(king) * Vector3(0, 0, 4000)
	b.sfx_play("beam_fire", orb.pos, 0.0, 0.0, 4000.0)

func _orb_step(dt: float) -> void:
	if orb == null:
		return
	if orb.dead:   # 被擊落：原地炸開，波及周圍的蟲
		var n: int = b.core.swarm_blast(orb.pos, 420.0, false)
		if n > 0:
			b.kills += n
		_shards(orb.pos, 26)
		b.say("Crystal core destroyed", "水晶球已擊落", false)
		_orb_end()
		return
	orb.mt += dt
	orb_node.scale = Vector3.ONE * clampf(orb.mt / 4.0, .02, 1.0)
	orb_node.rotation = Vector3(orb.mt * .5, orb.mt * .8, 0)
	if orb.mode == 0:
		if king == null or king.dead:
			orb.dead = true
			return
		orb.pos = king_pt(Vector3(0, .62, .08))
		orb.vel = king.vel
	else:
		if orb.tgt != null and not orb.tgt.dead:
			orb_to = orb.tgt.pos
		var d: Vector3 = orb_to - orb.pos
		var near_: float = 60.0 + (orb.tgt.rad * .55 if orb.tgt != null else 0.0)
		if d.length() < near_ or orb.mt > 45.0:
			_orb_boom()
			return
		orb.vel = d.normalized() * 230.0
		orb.pos += orb.vel * dt
		if randf() < dt * 40.0:
			(b.fxc as FxCore).emit(orb.pos + FxCore.rdir() * 40.0, FxCore.rdir() * 12.0, C_KING * 2.0, randf_range(5, 12), 1.4, .5, 1)
	orb_node.position = orb.pos

func _orb_boom() -> void:
	var p: Vector3 = orb.pos
	b._flash(p, 1700.0, .8, C_KING)
	Explosion.spawn(b, p, 240.0, 1, 0, false)
	b.fxe.heat_ring(p, 700.0)
	_shards(p, 40)
	b.boom_sfx(p, 12.0)
	for a in b.allies:
		var dd: float = a.pos.distance_to(p)
		var R: float = 780.0 + a.rad
		if not a.dead and dd < R:
			var pw := 1.0 - dd / R
			b.damage(a, ((60.0 * pw + 10.0) if a.is_player else 200.0 if a.rad < 20.0 else (7000.0 * pw + 600.0) * t_king_dmg) * b.enemy_dmg, a.pos + (p - a.pos).normalized() * a.rad * .7, king)
	b.core.swarm_blast(p, 500.0, false)
	orb.dead = true
	_orb_end()

func _orb_end() -> void:
	orb_node.queue_free()
	orb = null

func _shards(p: Vector3, n: int) -> void:
	for i in range(n):
		(b.fxc as FxCore).emit(p, FxCore.rdir() * randf_range(60, 320), C_KING * randf_range(1.2, 3.0), randf_range(4, 14), randf_range(.7, 2.0), .7, 3)

func _king_draw() -> void:
	if king == null or king.dead or rig.is_empty():
		return
	var f: Dictionary = b.fleets["king"]
	var bs: Basis = b.basis_of(king) * (float(f["sc"]) * king.k)
	var o: Vector3 = king.pos - bs * (f["center"] as Vector3)
	var t: float = b.gt
	var broken: float = 1.0 - king.hp / king.hp_max
	for q in rig:
		var n: MeshInstance3D = q[0]
		var r := Basis.IDENTITY
		var sx: float = q[3]
		match q[1]:
			"king_jaw":
				r = Basis(Vector3.RIGHT, .06 + jaw * .55 + sin(t * 1.3) * .03)
			"king_man0":
				r = Basis(Vector3.BACK, sx * (.05 + jaw * .34 + sin(t * 1.7) * .05)) * Basis(Vector3.RIGHT, -jaw * .2)
			"king_man1":
				r = Basis(Vector3.BACK, sx * (.03 + jaw * .24 + sin(t * 1.4 + 1.0) * .06)) * Basis(Vector3.RIGHT, -jaw * .12)
		var gone: bool = q[1] == "king_man1" and (broken > .5 if sx > 0 else broken > .75) or q[1] == "king_man0" and sx < 0 and broken > .88   # 重傷時大顎一支支斷掉
		if gone and n.visible:
			_shards(n.global_position, 30)
			b.sfx_play("explosion_med", n.global_position, 0.0, 0.0, 2000.0)
		n.visible = not gone
		n.global_transform = Transform3D(bs * r * Basis.from_scale(Vector3(sx, 1, 1)), o + bs * ((q[2] as Vector3) * Vector3(sx, 1, 1)))
	var wake := clampf((b.gt - born_t - .8) / 3.0, 0.0, 1.0)   # 登場：先暗後亮
	rig_mat.set_shader_parameter("charge", glow - (1.0 - wake) * .38)
	for m in kmats:
		m.set_shader_parameter("emission_energy", ((.75 + glow * 1.9) if m.resource_name == "king_glow" else (.14 + glow * 6.0)) * (.04 + .96 * wake))
