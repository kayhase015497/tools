class_name RiftBreak
extends Node3D
@warning_ignore_start("integer_division")
## 工事分階段碎裂（R32）。碎塊由 tools-src/rift/fracture.py 預先切好（data/rift/frag.bin），相鄰兩塊的斷面完全吻合。
## 流程：完好（批次模型）→ 換成同外觀的碎塊 → 受傷的塊裂開縫 → 鬆脫下沉、掉灰 → 掉落；底下沒有支撐的整片先傾斜，再一起垮下，落地撞碎。沒被打到的部分留在原地、露出鋼筋。
const CAP := 130               # 同時存在的碎塊剛體；超過時最舊的沉入地面
const STEEL := ["pylon", "girder", "barrier"]
static var K := {}             # 種類 → {p:[碎塊…], adj:[[…]]}；資料只讀一次
var g: RiftGame
var live := {}                 # 編號 → 工事狀態
var bodies: Array = []         # {b 剛體, t 時間, ids, s 工事, st 0 傾斜中 1 落下 2 靜止 3 下沉, v 上一步速度, tilt}
var work: Array = []           # 需要重建外觀的工事
var made := 0
var wait_b: Array = []
var hm: StaticBody3D
var hm_at := Vector2(1e9, 0)
var shape: HeightMapShape3D

static func load_data() -> void:
	if not K.is_empty():
		return
	var f := FileAccess.open("res://data/rift/frag.bin", FileAccess.READ)
	var J: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	var F := f.get_buffer(int(J["f"][0])).decompress(int(J["f"][1]), FileAccess.COMPRESSION_DEFLATE)
	var I := f.get_buffer(int(J["i"][0])).decompress(int(J["i"][1]), FileAccess.COMPRESSION_DEFLATE)
	for k in J["k"]:
		var P: Array = []
		var adj: Array = []
		for q in J["k"][k]["p"]:
			var o := int(q["f"]) * 4
			var n := int(q["v"])
			var h := int(q["h"])
			P.append({"V": F.slice(o, o + n * 12).to_vector3_array(), "N": F.slice(o + n * 12, o + n * 24).to_vector3_array(), "C": F.slice(o + n * 24, o + n * 40).to_float32_array(), "H": F.slice(o + n * 40, o + n * 40 + h * 12).to_vector3_array(), "I": I.slice(int(q["i"]) * 4, (int(q["i"]) + int(q["n"])) * 4).to_int32_array(), "c": Vector3(q["c"][0], q["c"][1], q["c"][2]), "vol": float(q["vol"]), "lo": float(q["lo"]), "hi": float(q["hi"]), "r": float(q["r"])})
			adj.append([])
		for b in J["k"][k]["b"]:
			adj[int(b[0])].append(int(b[1]))
			adj[int(b[1])].append(int(b[0]))
		K[k] = {"p": P, "adj": adj}

func setup(game) -> void:
	g = game
	load_data()
	shape = HeightMapShape3D.new()
	shape.map_width = 65
	shape.map_depth = 65
	hm = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	hm.add_child(cs)
	add_child(hm)

func _ground(p: Vector3) -> void:   # 附近 64 公尺的地面碰撞，需要時才更新
	var c := Vector2(roundf(p.x / 16.0) * 16.0, roundf(p.z / 16.0) * 16.0)
	if c == hm_at:
		return
	hm_at = c
	var d := PackedFloat32Array()
	d.resize(65 * 65)
	for j in range(65):
		for i in range(65):
			d[j * 65 + i] = g.core.ground(c.x + i - 32, c.y + j - 32)
	shape.map_data = d
	hm.position = Vector3(c.x, 0, c.y)

func sample() -> MeshInstance3D:   # 預熱用的一塊牆
	var m := MeshInstance3D.new()
	m.mesh = _mesh({"k": "wall", "hp": [], "max": [], "loose": {}, "sc": 1.0}, [0, 1], Transform3D.IDENTITY, false)
	m.material_override = g.world.prop_mat(0.0)
	return m

# ───────────── 受擊 ─────────────
func blast(p: Vector3, r: float, dmg := -1.0) -> void:
	if dmg < 0.0:
		dmg = r * 7.0
	for q in g.world.breaks:   # [種類, 位置, 批次, 格, 編號, 變換]
		var reach: float = {"pylon": 10.5, "wall": 3.6, "girder": 3.3}.get(q[0], 2.6)
		if (q[1] as Vector3).distance_squared_to(p) > pow(r + reach, 2):
			continue
		_hurt(q, p, r, dmg)

func _wake(q: Array) -> Dictionary:
	(q[2] as MultiMesh).set_instance_transform(q[3], Transform3D(Basis.from_scale(Vector3.ONE * .0001), Vector3(0, -900, 0)))
	var P: Array = K[q[0]]["p"]
	var T: Transform3D = q[5]
	var m := g.world.prop_mat(0.0)
	var cu: Color = q[6]
	m.set_shader_parameter("fixed_i", Vector4(cu.r, cu.g, 0, 0))
	var mi := MeshInstance3D.new()
	mi.material_override = m
	mi.transform = T
	add_child(mi)
	var s := {"q": q, "k": q[0], "T": T, "sc": T.basis.x.length(), "mi": mi, "m": m, "hp": [], "max": [], "on": [], "loose": {}, "steel": q[0] in STEEL, "blk": []}
	for i in range(P.size()):
		var h: float = 26.0 + P[i]["vol"] * 160.0 if s["steel"] else 10.0 + P[i]["vol"] * 130.0
		s["hp"].append(h)
		s["max"].append(h)
		s["on"].append(true)
	for b in g.world.block:   # 這座工事擋路的圓
		var l := T.affine_inverse() * Vector3(b[0], T.origin.y, b[1]) * float(s["sc"])
		if absf(l.z) < 1.3 and absf(l.x) < 3.4 and not (float(b[2]) > 2.0):
			s["blk"].append(Vector2(b[0], b[1]))
	live[q[4]] = s
	return s

func _hurt(q: Array, p: Vector3, r: float, dmg: float) -> void:
	var s: Dictionary = live.get(q[4], {})
	var P: Array = K[q[0]]["p"]
	var T: Transform3D = q[5]
	var sc := T.basis.x.length()
	var lp := T.affine_inverse() * p
	var hit := false
	for i in range(P.size()):
		if not s.is_empty() and not s["on"][i]:
			continue
		var d: float = maxf(0.0, lp.distance_to(P[i]["c"]) * sc - float(P[i]["r"]) * .7)
		if d > r:
			continue
		if s.is_empty():
			s = _wake(q)
		hit = true
		s["hp"][i] = float(s["hp"][i]) - dmg * (1.0 - .75 * d / maxf(r, .1))
		var hp: float = s["hp"][i]
		if hp <= -.35 * float(s["max"][i]):   # 直接炸飛
			var o: Vector3 = T * (P[i]["c"] as Vector3) - p
			_drop(s, [i], (o.normalized() + Vector3(0, .3, 0)) * clampf(dmg / 7.0, 2.0, 15.0) * randf_range(.6, 1.1), FxCore.rdir() * 6.0, 0.0)
		elif hp <= 0.0 and not (s["loose"] as Dictionary).has(i):
			s["loose"][i] = randf_range(.25, 1.1)
	if hit:
		_sound(s, p, dmg)
		_settle(s)

func _sound(s: Dictionary, p: Vector3, dmg: float) -> void:
	g.sfx3("rift_hit" if s["steel"] else "rift_land", p, clampf(-12.0 + dmg * .25, -12.0, 1.0), .08)

# ───────────── 支撐 ─────────────
func _settle(s: Dictionary) -> void:   # 從著地的塊往上走一遍，走不到的就是懸空
	var P: Array = K[s["k"]]["p"]
	var adj: Array = K[s["k"]]["adj"]
	var on: Array = s["on"]
	var seen := {}
	var st: Array = []
	for i in range(P.size()):
		if on[i] and float(P[i]["lo"]) < .3:
			seen[i] = true
			st.append(i)
	var feet := st.size()
	while not st.is_empty():
		for j in adj[st.pop_back()]:
			if on[j] and not seen.has(j):
				seen[j] = true
				st.append(j)
	var fall: Array = []
	for i in range(P.size()):
		if on[i] and not seen.has(i):
			fall.append(i)
	if s["k"] == "pylon" and feet < 3 and fall.size() < P.size() * .6:   # 哨塔剩兩隻腳：站不住，整座倒向缺腳的那邊
		fall.clear()
		for i in range(P.size()):
			if on[i] and float(P[i]["lo"]) >= .3:
				fall.append(i)
	while not fall.is_empty():   # 一片一片分開處理
		var grp: Array = [fall.pop_back()]
		var n := 0
		while n < grp.size():
			for j in adj[grp[n]]:
				if fall.has(j):
					fall.erase(j)
					grp.append(j)
			n += 1
		_drop(s, grp, Vector3.ZERO, Vector3.ZERO, randf_range(.35, .6) if grp.size() < 8 else randf_range(.8, 1.2))
	if not work.has(s):
		work.append(s)
	var T: Transform3D = s["T"]
	for k in range((s["blk"] as Array).size() - 1, -1, -1):   # 缺口夠低就能通過
		var b: Vector2 = s["blk"][k]
		var keep := false
		for i in range(P.size()):
			if on[i] and float(P[i]["hi"]) > .95:
				var c: Vector3 = T * (P[i]["c"] as Vector3)
				if Vector2(c.x, c.z).distance_to(b) < (2.2 if s["k"] == "pylon" else .8):
					keep = true
					break
		if not keep:
			g.core.unblock(b.x, b.y, .15)
			s["blk"].remove_at(k)

func _drop(s: Dictionary, ids: Array, v: Vector3, w: Vector3, creak: float) -> void:
	var P: Array = K[s["k"]]["p"]
	var T: Transform3D = s["T"]
	var c := Vector3.ZERO
	var m := 0.0
	for i in ids:
		s["on"][i] = false
		(s["loose"] as Dictionary).erase(i)
		c += (P[i]["c"] as Vector3) * float(P[i]["vol"])
		m += float(P[i]["vol"])
		for j in K[s["k"]]["adj"][i]:   # 裂縫往鄰塊擴散
			if s["on"][j]:
				s["hp"][j] = maxf(float(s["hp"][j]) - float(s["max"][j]) * .12, minf(float(s["hp"][j]), float(s["max"][j]) * .15))
	_body(s, ids, Transform3D(T.basis.orthonormalized(), T * (c / maxf(m, 1e-5))), c / maxf(m, 1e-5), m, v, w, creak)
	if not work.has(s):
		work.append(s)
func _body(s: Dictionary, ids: Array, X: Transform3D, c: Vector3, vol: float, v: Vector3, w: Vector3, creak: float) -> void:
	if creak <= 0.0 and made >= 14:   # 一幀最多生成 14 塊，其餘排到後面幾幀，避免頓一下
		wait_b.append([s, ids, X, c, vol, v, w])
		return
	made += 1
	_ground(X.origin)
	var P: Array = K[s["k"]]["p"]
	var sc: float = s["sc"]
	var b := RigidBody3D.new()
	b.mass = clampf(vol * (700.0 if s["steel"] else 2300.0), 15.0, 9000.0)
	b.can_sleep = true
	for i in ids:
		var q := PackedVector3Array()
		var pc: Vector3 = P[i]["c"]
		for h in P[i]["H"]:
			q.append((pc + (h - pc) * .94 - c) * sc)
		var cv := ConvexPolygonShape3D.new()
		cv.points = q
		var cs := CollisionShape3D.new()
		cs.shape = cv
		b.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(s, ids, Transform3D(Basis.from_scale(Vector3.ONE * sc), -c * sc), false)
	mi.material_override = s["m"]
	mi.set_instance_shader_parameter("o_i", Vector4(c.x, c.y, c.z, 1.0 / sc))   # 貼圖座標維持在原本的位置，鬆脫時不會跳
	b.add_child(mi)
	add_child(b)
	b.global_transform = X
	b.linear_velocity = v
	b.angular_velocity = w
	var tilt := Vector3.ZERO
	if creak > 0.0:
		b.freeze = true
		var P2 := Vector3.ZERO   # 往沒有支撐的方向倒
		var n := 0
		for i in range(P.size()):
			if s["on"][i]:
				P2 += P[i]["c"]
				n += 1
		var dir := (X.basis * (c - P2 / maxf(n, 1))) * Vector3(1, 0, 1)
		if dir.length() < .05 or n == 0:
			dir = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		tilt = Vector3.UP.cross(dir.normalized())
		if ids.size() > 7:
			g.sfx3("rift_stagger", X.origin, -2.0, .2)
	if ids.size() > 1:
		b.contact_monitor = true
		b.max_contacts_reported = 3
	bodies.append({"b": b, "t": 0.0, "ids": ids, "s": s, "st": 0 if creak > 0.0 else 1, "v": v, "w": tilt, "k": creak, "c": c, "X": X, "hit": false, "big": vol})

func _mesh(s: Dictionary, ids: Array, X: Transform3D, crack: bool) -> ArrayMesh:
	var P: Array = K[s["k"]]["p"]
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedFloat32Array()
	var I := PackedInt32Array()
	for i in ids:
		var q: Dictionary = P[i]
		var t := X
		if crack:
			var k := 1.0 - float(s["hp"][i]) / float(s["max"][i])
			if k > .2:   # 裂開：往內縮一點、微微錯位；快掉的再往下沉
				var h := Vector3(sin(i * 12.9 + 1.0), sin(i * 78.2), sin(i * 37.7 + 2.0))
				var lo: float = 1.0 if (s["loose"] as Dictionary).has(i) else 0.0
				var e: float = clampf(k, 0, 1)
				var pc: Vector3 = q["c"]
				var bs := Basis(h.normalized(), (.006 + .03 * lo) * e).scaled(Vector3.ONE * (1.0 - .028 * e))
				t = X * Transform3D(bs, pc - bs * pc + (h * .008 * e - Vector3(0, .035 * lo, 0)) / float(s["sc"]))
		I.append_array(g.core.shift(q["I"], V.size()))
		V.append_array(t * (q["V"] as PackedVector3Array))
		N.append_array(q["N"])
		C.append_array(q["C"])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = V
	a[Mesh.ARRAY_NORMAL] = N
	a[Mesh.ARRAY_CUSTOM0] = C
	a[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new()
	if not ids.is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m

func _dust(p: Vector3, r: float, steel: bool) -> void:
	for i in range(3 if steel else 6):
		g.fx.puff(p + FxCore.rdir() * r * .6, FxCore.rdir() * 1.6 + Vector3(0, .8, 0), g.world.dust_c.lerp(Color(.34, .32, .30), .3 if steel else .7), r * randf_range(.7, 1.2), randf_range(1.0, 2.2), 1.4, 2.0)
	if steel:
		for i in range(8):
			g.fx.emit(p, FxCore.half(Vector3.UP) * randf_range(2, 7), Color(2.6, 1.5, .6), .035, randf_range(.3, .7), .5, 3)

# ───────────── 每幀 ─────────────
func step(dt: float) -> void:
	made = 0
	if not wait_b.is_empty():
		var L: Array = wait_b.slice(0, 14)
		wait_b = wait_b.slice(14)
		for q in L:
			_body(q[0], q[1], q[2], q[3], q[4], q[5], q[6], 0.0)
	if not work.is_empty():   # 一幀最多重建一座
		var s: Dictionary = work.pop_front()
		var ids: Array = []
		for i in range((s["on"] as Array).size()):
			if s["on"][i]:
				ids.append(i)
		(s["mi"] as MeshInstance3D).mesh = _mesh(s, ids, Transform3D.IDENTITY, true)
	for id in live:
		var s: Dictionary = live[id]
		var L: Dictionary = s["loose"]
		if L.is_empty():
			continue
		var gone := false
		for i in L.keys():
			if not L.has(i):
				continue
			L[i] = float(L[i]) - dt
			var p: Vector3 = (s["T"] as Transform3D) * (K[s["k"]]["p"][i]["c"] as Vector3)
			if randf() < dt * 14.0:   # 掉灰
				g.fx.puff(p + FxCore.rdir() * .2, Vector3(0, -1.5, 0), Color(.34, .31, .28), randf_range(.08, .22), .7, .8, 1.2)
			if float(L[i]) <= 0.0:
				_drop(s, [i], FxCore.rdir() * Vector3(.5, 0, .5), FxCore.rdir() * 1.2, 0.0)
				gone = true
		if gone:
			_settle(s)
	var n := 0
	for e in bodies:
		n += 1 if e["st"] < 3 else 0
	var i := 0
	while i < bodies.size():
		var e: Dictionary = bodies[i]
		var b: RigidBody3D = e["b"]
		e["t"] = float(e["t"]) + dt
		var t: float = e["t"]
		match int(e["st"]):
			0:   # 先慢慢傾斜，再放手
				var k := clampf(t / float(e["k"]), 0, 1)
				var X: Transform3D = e["X"]
				b.global_transform = Transform3D(Basis(e["w"], k * k * .07) * X.basis, X.origin - Vector3(0, .05 * k * k, 0))
				if randf() < dt * 20.0:
					g.fx.puff(X.origin + FxCore.rdir() * .8, Vector3(0, -1.5, 0), Color(.34, .31, .28), randf_range(.12, .3), .8, .8, 1.2)
				if k >= 1.0:
					b.freeze = false
					b.angular_velocity = (e["w"] as Vector3) * .7
					e["st"] = 1
					e["t"] = 0.0
			1:
				var v0: Vector3 = e["v"]
				var v1 := b.linear_velocity
				var jolt := (v0 - v1).length()
				e["v"] = v1
				if jolt > 2.5 and t > .05 and not e["hit"]:
					e["hit"] = true
					var vol: float = e["big"]
					_dust(b.global_position, clampf(pow(vol, .34) * 1.6, .35, 2.4), e["s"]["steel"])
					g.sfx3("rift_hit" if e["s"]["steel"] else "rift_land", b.global_position, clampf(-14.0 + 20.0 * pow(vol, .5), -14.0, 5.0), .06)
					if vol > .6 and b.global_position.distance_to(g.pl.pos) < 25.0:
						g.pl.shake = maxf(g.pl.shake, .22)
				if (e["ids"] as Array).size() > 1 and jolt > 2.5 and t > .05:   # 整片落地：撞碎成單塊
					var P: Array = K[e["s"]["k"]]["p"]
					var sc: float = e["s"]["sc"]
					var X := b.global_transform
					for q in e["ids"]:
						var o: Vector3 = X.basis * (((P[q]["c"] as Vector3) - (e["c"] as Vector3)) * sc)
						_body(e["s"], [q], Transform3D(X.basis, X.origin + o), P[q]["c"], P[q]["vol"], v1.lerp(v0, .35) + b.angular_velocity.cross(o) * .6 + FxCore.rdir() * .8, b.angular_velocity * .5 + FxCore.rdir() * 1.5, 0.0)
					b.queue_free()
					bodies.remove_at(i)
					continue
				if t > 12.0 or (t > 1.0 and b.sleeping) or b.global_position.y < -80.0:
					b.freeze = true   # 靜止後固定，不再耗物理
					e["st"] = 2
			2:
				if n > CAP or b.global_position.distance_squared_to(g.pl.pos) > 32400.0:
					n -= 1
					e["st"] = 3
					e["t"] = 0.0
			3:
				b.global_position.y -= dt * .6
				if t > 2.0:
					b.queue_free()
					bodies.remove_at(i)
					continue
		i += 1
