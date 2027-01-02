class_name RiftLand
extends Node3D
## 大型景物（第三輪 T3、T4）：tools-src/rift/sculpt 雕刻的模型走虛擬幾何。一組一組擺成「戰場島」，島與島之間留路；碰撞只放柱腳，人可以從底下、中間跑過去
## 順序：plan()（在高度圖定案之前：選位置、把腳下壓平）→ blocks()（碰撞）→ setup()（畫面）
const SINK := {"titanlow": 11.5, "ribs": 1.6, "hulk": 3.2}   # 半埋：往下沉幾公尺
const MODEL := {"titanlow": "titan"}
const FOOT := {"stones0": [], "stones1": [],    # 名稱: [[x, z, 半徑]…]（縮放 1）：碰撞圓柱
	"hive": [[0, 0, 5.0]], "tower0": [[4.4, 3.2, 5.0], [-4.4, 3.2, 5.0], [4.4, -3.2, 5.0], [-4.4, -3.2, 5.0]], "tower1": [[0, 0, 8.0]],
	"viaduct": [[4.6, -15, 1.8], [-4.6, -15, 1.8], [4.6, 9, 1.8], [-4.6, 9, 1.8], [2.6, 29, 3.4], [-2.6, 29, 3.4], [2.6, 34, 3.4], [-2.6, 34, 3.4]],
	"ring": [[27.5, 0, 4.4], [-27.5, 0, 4.4]], "arch": [[-18.5, 1, 6.2], [-19.0, 5.5, 4.8], [18.7, -1, 6.0], [19.5, -5.5, 4.8]], "karst": [[0, 0, 7.0], [-7.5, 4, 4.8], [6.5, 5.5, 4.4], [3.5, -7.5, 4.6], [-5.5, -6.5, 4.0]],
	"gtree0": [[0, 0, 3.7]], "gtree1": [[0, 0, 3.7]], "butte": [[0, 0, 11.6], [8, 5, 8.6], [-7, 6, 9.1], [4, -8, 8.6]], "mesa": [[-34, 3.3, 10.6], [-23, -3.5, 14.6], [-10, -5.3, 16.6], [4, 2.5, 14.6], [17, 5.7, 17.6], [31, -1.5, 12.6]], "titanlow": [[0, 0, 5.0], [0, 3, 4.6]], "ringfall": [], "viafall": [[4.6, -16, 1.2], [-4.6, -16, 1.2], [4.6, 8, 1.2], [-4.6, 8, 1.2]], "ruin0": [], "ruin1": [], "spire": [[0, 0, 4.0], [7, 3, 3.1], [-5.5, 5, 2.8], [3, -7, 2.6]], "hulk": [[0, -14, 8.0], [0, -4, 8.5], [0, -24, 8.0], [3, 6, 6.0], [-3, 6, 6.0]], "titan": [[0, 0, 7.6], [0, 3.5, 7.0], [-9, 1, 4.0], [9.5, 2, 4.0], [16.8, 15, 3.4], [-20, 15, 2.2]],
	"log": [[4.0, -17, 1.0], [-4.0, -17, 1.0], [4.0, -14.5, 1.0], [-4.0, -14.5, 1.0], [4.1, -12, 1.0], [-4.1, -12, 1.0], [4.2, -9.5, 1.0], [-4.1, -9.5, 1.0], [4.3, -7, 1.0], [-4.0, -7, 1.0], [4.4, -4.5, 1.0], [-3.9, -4.5, 1.0], [4.6, -2, 1.0], [-3.8, -2, 1.0], [4.7, .5, 1.0], [-3.7, .5, 1.0], [4.6, 3, 1.0], [-3.8, 3, 1.0], [4.6, 5.5, 1.0], [-4.0, 5.5, 1.0], [4.6, 8, 1.1], [-4.2, 8, 1.1], [4.7, 10.5, 1.2], [-4.4, 10.5, 1.2], [4.8, 13, 1.3], [-4.6, 13, 1.3], [5.0, 15.5, 1.5], [-4.9, 15.5, 1.5]]}
const FLAT := {"butte": [[0, 0, 25]], "mesa": [[-27, 0, 24], [0, -2, 27], [24, 2, 26]], "titanlow": [[0, 2, 15], [0, 16, 9]], "ringfall": [[0, 0, 30]], "viafall": [[0, -15, 11], [0, 0, 11], [0, 14, 11]], "ruin0": [[-6, 0, 12], [6, 0, 12]], "ruin1": [[0, 0, 12]], "spire": [[1, 0, 14]], "hulk": [[0, -22, 16], [0, 0, 16], [0, 16, 12]], "ribs": [[0, -36, 11], [0, -18, 16], [0, 2, 17], [0, 22, 13]], "hive": [[0, 0, 11]], "tower0": [[0, 0, 15]], "tower1": [[0, 0, 13]], "viaduct": [[0, -14, 10], [0, 4, 10], [0, 24, 11], [0, 35, 8]], "ring": [[-26, 0, 11], [0, 0, 14], [26, 0, 11]], "arch": [[-18, 2, 11], [0, 0, 12], [18, -2, 11]], "karst": [[0, 0, 15]], "titan": [[0, 2, 20], [-18, 12, 8], [16, 14, 8]], "gtree0": [[0, 0, 8]], "gtree1": [[0, 0, 8]], "log": [[0, -14, 8], [0, 0, 8], [0, 14, 9]]}
static var canopy := {}

static func ribs_feet() -> Array:   # 肋骨插地點（公式同 land.py 的 ribs()）
	var L := [[-3, -37, 5.0], [-3, -44, 4.2]]
	var i := 1.0
	while i < 17.5:
		var t := (i + .5) / 22.0
		var w := 12.8 * sin(PI * (.18 + .66 * i / 17.0)) + 1.5
		for s in [-1.0, 1.0]:
			L.append([2.2 * sin(t * 2.4) + s * w * .72, -30.0 + 62.0 * t + 1.6, .9])
		i += 1.75
	return L
static func _at(e: Array, x: float, z: float) -> Vector2:   # 模型座標 → 世界 xz
	var c := cos(float(e[2]))
	var s := sin(float(e[2]))
	var k: float = e[3]
	return Vector2(e[1].x + (x * c + z * s) * k, e[1].z + (-x * s + z * c) * k)

static func _free(w: RiftWorld, q: Vector2, r: float) -> bool:
	if absf(q.x) > 322.0 or q.y < w.zlo + 4.0 or q.y > 800.0:
		return false
	for s in w.spots + [w.start, w.exit_at]:
		if Vector2(s.x, s.z).distance_to(q) < r + 17.0:
			return false
	if not w.forest and absf(q.x - river(q.y)) < r + 9.0:   # 乾河床不擺東西：主要的視線與跑動路線
		return false
	for s in RiftScape._ships(w):
		if Vector2(s[0].x, s[0].z).distance_to(q) < r + 19.0:
			return false
	if w.forest and w.height(q.x, q.y) < float(w.J["water"]) + .9:
		return false
	return true
static func _fits(w: RiftWorld, e: Array, used: Array, gap: float) -> bool:
	for f in FLAT[e[0]]:
		var q := _at(e, f[0], f[1])
		var r := float(f[2]) * float(e[3])
		if not _free(w, q, r):
			return false
		for u in used:
			if Vector2(u[0], u[1]).distance_to(q) < r + float(u[2]) + gap:
				return false
	return true
static func _put(w: RiftWorld, e: Array, used: Array) -> void:
	for f in FLAT[e[0]]:
		var q := _at(e, f[0], f[1])
		used.append([q.x, q.y, float(f[2]) * float(e[3])])
	w.lands.append(e)

static func plan(w: RiftWorld) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 20270102
	w.lands.clear()
	var used: Array = []
	var tryput := func(n: String, c: Vector2, spread: float, s: float, gap: float, tries := 14) -> bool:
		for i in range(tries):
			var e := [n, Vector3(c.x + r.randf_range(-spread, spread), 0, c.y + r.randf_range(-spread, spread)), r.randf() * TAU, s * r.randf_range(.92, 1.12)]
			if _fits(w, e, used, gap):
				_put(w, e, used)
				return true
		return false
	if not w.forest:
		_canyon(w)
		# 空曠＋大地標（使用者 2027-01-02 指定：平原空曠一點，豐富感靠大峽谷的岩層、方山與遠景；墜毀戰艦保留）
		for q in [["hulk", Vector2(-45, 600), 1.25], ["mesa", Vector2(-235, 600), 1.45], ["mesa", Vector2(235, 585), 1.4], ["ribs", Vector2(120, 470), 1.0], ["butte", Vector2(-120, 400), 1.45], ["arch", Vector2(-205, 480), 1.1], ["titanlow", Vector2(215, 420), 1.0], ["butte", Vector2(120, 320), 1.35], ["ringfall", Vector2(95, 590), .9], ["viafall", Vector2(-120, 660), 1.0], ["viafall", Vector2(20, 330), 1.0], ["mesa", Vector2(-250, 310), 1.3]]:
			tryput.call(q[0], q[1], 30.0, q[2], 16.0, 70)
		for q in [Vector2(160, 690), Vector2(-290, 430), Vector2(285, 330)]:
			tryput.call("spire", q, 26.0, r.randf_range(.8, 1.2), 9.0, 30)
		for q in [Vector2(-175, 545), Vector2(70, 390)]:   # 蟲巢只留兩窩，每窩兩三根
			for k in range(3):
				tryput.call("hive", q + Vector2(r.randf_range(-16, 16), r.randf_range(-16, 16)), 9.0, r.randf_range(.45, .8), 2.0, 14)
		# 廢墟（使用者 2027-01-02 指定：平原是森林那顆星球的末期，壞滅到連廢墟都不高）：只剩地基與及胸斷牆，不可再放高樓
		for i in range(13):
			var q := Vector2(r.randf_range(-280, 280), r.randf_range(265, 760))
			for k in range(1 + i % 2):
				tryput.call("ruin%d" % ((i + k) % 2), q + Vector2(k * 24.0, k * 9.0), 10.0, r.randf_range(.85, 1.1), 2.5, 8)
		var stone: Array = []   # 貼地石堆（T20）：一百公尺內總有幾處，河床與主路淨空；不擋路所以不放碰撞
		for i in range(150):
			var q := Vector2(r.randf_range(-310, 310), r.randf_range(250, 790))
			if absf(q.x - river(q.y)) > 14.0 and _free(w, q, 3.0):
				stone.append(["stones%d" % (i % 2), Vector3(q.x, 0, q.y), r.randf() * TAU, r.randf_range(.11, .19)])
		for e in w.lands:   # 崖腳落石：一到四公尺的大塊
			if e[0] in ["butte", "mesa"]:
				for f in FOOT[e[0]]:
					for k in range(3):
						var a := r.randf() * TAU
						var d := float(f[2]) * float(e[3]) + r.randf_range(4.0, 11.0)
						var c := _at(e, f[0], f[1]) + Vector2(cos(a), sin(a)) * d
						if _free(w, c, 1.0) and not FOOT[e[0]].any(func(z: Array) -> bool: return _at(e, z[0], z[1]).distance_to(c) < float(z[2]) * float(e[3]) + 3.0):
							stone.append(["stones1", Vector3(c.x, 0, c.y), r.randf() * TAU, r.randf_range(.26, .55)])
		w.stones = stone
		# 遠景：一層一層的桌山與方山，越遠越大越淡；正前方留給裂谷與一艘更大的殘骸
		w.fars.append(["hulk", Vector3(-95, 0, 175), .8, 3.0])
		for l in [[560.0, 9, 2.6, 3.6], [900.0, 11, 4.0, 5.6], [1450.0, 13, 6.5, 9.0]]:
			for i in range(int(l[1])):
				var a := TAU * (i + r.randf_range(-.28, .28)) / float(l[1])
				var R: float = float(l[0]) * r.randf_range(.9, 1.15)
				w.fars.append([["mesa", "mesa", "butte", "spire"][r.randi() % 4], Vector3(sin(a) * R, -1000, 480.0 - cos(a) * R), r.randf() * TAU, r.randf_range(l[2], l[3])])
	else:
		for q in [["ring", Vector2(-25, 600), .8], ["log", Vector2(30, 640), 1.0], ["titan", Vector2(85, 560), .9], ["arch", Vector2(-90, 600), .85], ["log", Vector2(-120, 540), 1.1], ["arch", Vector2(60, 440), 1.0], ["ring", Vector2(-120, 420), 1.0], ["viaduct", Vector2(150, 640), 1.0], ["log", Vector2(110, 400), 1.0], ["arch", Vector2(-60, 400), .9], ["karst", Vector2(190, 620), .8], ["karst", Vector2(-180, 600), .8], ["viaduct", Vector2(-20, 400), .9], ["titan", Vector2(-170, 360), 1.0], ["karst", Vector2(130, 480), .7], ["log", Vector2(-10, 470), 1.0]]:
			tryput.call(q[0], q[1], 46.0, q[2], 5.0, 90)
		var lanes: Array = []   # 出生點 → 每個目標 → 撤離：留 12 公尺寬的主路不種樹
		for s in w.spots:
			lanes.append([Vector2(w.start.x, w.start.z), Vector2(s.x, s.z)])
			lanes.append([Vector2(w.exit_at.x, w.exit_at.z), Vector2(s.x, s.z)])
		var cnt := 0
		for k in range(5200):
			if cnt >= [230, 190, 120][w.quality]:
				break
			var p := Vector2(r.randf_range(-315, 315), r.randf_range(w.zlo + 8.0, 795))
			var near := 1e9
			for l in lanes:
				near = minf(near, p.distance_to(Geometry2D.get_closest_point_to_segment(p, l[0], l[1])))
			if near < 7.5 or (near > 55.0 and r.randf() < .55):   # 樹沿著路兩側最密，頭頂才有樹冠
				continue
			var e := ["gtree%d" % (k % 2), Vector3(p.x, 0, p.y), r.randf() * TAU, r.randf_range(.62, 1.12)]
			if _fits(w, e, used, 3.2):
				_put(w, e, used)
				cnt += 1
		for i in range(20):   # 四周的岩柱群與遠處的巨環
			var a := PI * (1.0 + i / 19.0)
			w.fars.append(["karst", Vector3(cos(a) * r.randf_range(300, 372), 0, clampf(430.0 + sin(a) * r.randf_range(250, 420), 60, 860)), r.randf() * TAU, r.randf_range(1.5, 3.4)])
		w.fars.append(["ring", Vector3(20, 0, 120), .15, 4.2])
		w.fars.append(["titan", Vector3(-230, 0, 150), .5, 2.8])
	for e in w.lands:
		_flatten(w, e)
	for e in w.lands:
		var lo := 1e9
		for f in FLAT[e[0]]:
			var q := _at(e, f[0], f[1])
			lo = minf(lo, w.height(q.x, q.y))
		e[1].y = lo - .15 - float(SINK.get(e[0], 0.0))
	for e in w.lands:
		if e[0] in SKIRT:
			_skirt(w, e)
		elif e[0] == "hulk":
			_plough(w, e)
	for e in w.stones:
		e[1].y = w.height(e[1].x, e[1].z) - .5 * float(e[3])
		w.lands.append(e)
	for e in w.fars:
		e[1].y = -34.0 - 7.0 * float(e[3]) if e[1].y < -900.0 else w.height(e[1].x, e[1].z) - 4.0 * float(e[3])
const SKIRT := {"butte": 7.0, "mesa": 8.0, "spire": 3.0}   # 崖腳的碎石坡有多高（做在高度圖裡，走得上去、滑得下來）
static func _skirt(w: RiftWorld, e: Array) -> void:
	var C: Array = []
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for f in FOOT[e[0]]:
		var q := _at(e, f[0], f[1])
		var R := float(f[2]) * float(e[3])
		C.append([q, R])
		lo = lo.min(q - Vector2.ONE * (R + 16.0))
		hi = hi.max(q + Vector2.ONE * (R + 16.0))
	var H: float = SKIRT[e[0]]
	var wd := H * 1.75
	for z in range(maxi(floori(lo.y), 0), ceili(hi.y)):
		for x in range(maxi(floori(lo.x), -383), mini(ceili(hi.x), 383)):
			var d := 1e9
			for c in C:
				d = minf(d, Vector2(x + .5, z + .5).distance_to(c[0]) - float(c[1]))
			if d < wd:
				var k := 1.0 - maxf(0.0, d + 1.0 + sin(x * .45 + z * .2) * .9 + sin(z * .7 - x * .3) * .6) / (wd + 1.0)
				if k > 0.0:
					w.hf[(z - int(RiftWorld.Z0)) * RiftWorld.W + x - int(RiftWorld.X0)] += H * minf(k, 1.0) * (.55 + .45 * minf(k, 1.0))
static func _plough(w: RiftWorld, e: Array) -> void:   # 戰艦撞地：斷口前堆起土堤，後方拖一條犁溝。逐格反算模型座標，不可用旋轉座標掃格子（會漏格長出尖刺）
	var c := cos(float(e[2]))
	var s := sin(float(e[2]))
	var o: Vector3 = e[1]
	for z in range(maxi(floori(o.z) - 155, int(RiftWorld.Z0) + 1), mini(ceili(o.z) + 155, 748)):
		for x in range(maxi(floori(o.x) - 155, -383), mini(ceili(o.x) + 155, 383)):
			var dx := x + .5 - o.x
			var dz := z + .5 - o.z
			var k := -(dx * s + dz * c) - 20.0   # 沿艦身往後幾公尺
			if k < 0.0 or k > 130.0:
				continue
			var u := dx * c - dz * s
			var wd := 15.0 - 5.0 * k / 130.0
			if absf(u) > 30.0:
				continue
			var q := Vector2(x + .5, z + .5)
			var free := smoothstep(14.0, 20.0, absf(q.x - river(q.y)))   # 河床、任務點旁邊順順收掉
			for p in w.spots + [w.start, w.exit_at]:
				free *= smoothstep(20.0, 32.0, Vector2(p.x, p.z).distance_to(q))
			if free <= 0.0:
				continue
			var a := absf(u) / wd
			var d := (-2.4 * (1.0 - smoothstep(.35, 1.0, a)) + 1.5 * exp(-pow((a - 1.15) / .28, 2.0))) * smoothstep(130.0, 70.0, k) * smoothstep(0.0, 14.0, k)
			d += 3.4 * exp(-pow((k - 8.0) / 6.0, 2.0)) * smoothstep(1.5, .5, a)
			w.hf[(z - int(RiftWorld.Z0)) * RiftWorld.W + x - int(RiftWorld.X0)] += d * free
static func river(z: float) -> float:   # 公式同 strata.gdshaderinc 的 river_x
	return 14.0 + 46.0 * sin((690.0 - z) * .0135) + 16.0 * sin(z * .037)
static func _canyon(w: RiftWorld) -> void:   # 平原：沙丘壓低（視線拉長），邊緣岩壁切成一階一階，兩側開缺口看得到遠方的桌山
	for z in range(120, 862):
		var o := (z - int(RiftWorld.Z0)) * RiftWorld.W
		var kz := smoothstep(215.0, 270.0, z)
		var rx := river(z)
		var rk := smoothstep(222.0, 250.0, z) * smoothstep(735.0, 700.0, z)
		for i in range(RiftWorld.W):
			var h: float = w.hf[o + i]
			var x := i - 384.0
			if rk > 0.0 and absf(x - rx) < 24.0:   # 河床：寬約二十公尺，比兩岸低一公尺半，底部平順
				var k := smoothstep(21.0, 8.0, absf(x - rx)) * rk
				h = lerpf(h, clampf(h, -2.2, 3.0) * .35 - 1.5, k)
				w.hf[o + i] = h
			if h <= 0.5:
				continue
			if h < 11.0:
				h = lerpf(h, .5 + (h - .5) * .52 + maxf(0.0, h - 7.0) * .48 * 1.2, kz)
			else:
				var gap := 1.0 - kz * .72 * smoothstep(.15, .75, sin(z * .021 + signf(x) * 1.3) * .6 + sin(z * .047 + x * .002) * .4) * smoothstep(200.0, 280.0, absf(x))
				h = 11.0 + (h - 11.0) * gap
				var t := (h + 1.6 * sin(x * .05 + z * .037)) / 12.5
				var f := t - floorf(t)
				h = lerpf(h, (floorf(t) + .18 * f + .82 * smoothstep(.40, .94, f)) * 12.5, .88)
			w.hf[o + i] = h
static func _flatten(w: RiftWorld, e: Array) -> void:   # 腳下壓平：整件取同一個高度，邊緣順順接回原地形
	var S := 0.0
	for f in FLAT[e[0]]:
		var q := _at(e, f[0], f[1])
		S += w.height(q.x, q.y)
	var y: float = S / float((FLAT[e[0]] as Array).size())
	for f in FLAT[e[0]]:
		var q := _at(e, f[0], f[1])
		var R := float(f[2]) * float(e[3])
		var n := int(R * 1.9) + 1
		for z in range(floori(q.y) - n, floori(q.y) + n + 1):
			for x in range(floori(q.x) - n, floori(q.x) + n + 1):
				var i := x - int(RiftWorld.X0)
				var j := z - int(RiftWorld.Z0)
				if i < 0 or j < 0 or i >= RiftWorld.W or j >= RiftWorld.L:
					continue
				var k := smoothstep(R * 1.9, R * .75, Vector2(x + .5 - q.x, z + .5 - q.y).length())
				var o := j * RiftWorld.W + i
				w.hf[o] = lerpf(w.hf[o], y, k * .94)

static func blocks(w: RiftWorld) -> void:
	for e in w.lands:
		if e[0] == "stones1" and float(e[3]) > .24:   # 落石大到不能踩過去
			w.block.append([e[1].x, e[1].z, 3.4 * float(e[3])])
		for f in (ribs_feet() if e[0] == "ribs" else FOOT[e[0]]):
			var q := _at(e, f[0], f[1])
			w.block.append([q.x, q.y, float(f[2]) * float(e[3])])

const FALL := [60, 90, 150, 270, 300]   # karst 哪幾面夠直，掛得住水簾
func _falls(w: RiftWorld) -> void:   # 岩柱上的瀑布：三四股細水簾，從四十公尺以上掛到水面
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fall.gdshader")
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for e in w.lands + w.fars:
		if e[0] != "karst" or (float(e[3]) > 1.4 and r.randf() < .35):
			continue
		var T := Transform3D(Basis(Vector3.UP, float(e[2])).scaled(Vector3.ONE * float(e[3])), e[1])
		var to := (Vector3(0, 0, 520) - T.origin) * Vector3(1, 0, 1)
		var best := 0.0
		var bd := -2.0
		for a in FALL:
			var d := (T.basis * Vector3(sin(deg_to_rad(a)), 0, cos(deg_to_rad(a)))).normalized().dot(to.normalized())
			if d > bd:
				bd = d
				best = deg_to_rad(a)
		var F := Vector3(sin(best), 0, cos(best))
		var S := Vector3(F.z, 0, -F.x)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var b := 0
		for i in range(4):   # 一股一股，寬窄高低不同
			var x := (i - 1.5) * 2.3 + r.randf_range(-.6, .6)
			var hw := r.randf_range(.35, 1.15)
			var top := r.randf_range(25.0, 29.5)
			for k in range(13):
				var v := k / 12.0
				var out := lerpf(9.5, 14.6, smoothstep(0.0, .28, v)) - absf(x) * .25
				for u in [0.0, 1.0]:
					st.set_uv(Vector2(u, 1.0 - v))
					st.add_vertex(F * out + S * (x + (u - .5) * 2.0 * hw * (1.0 + v * .5)) + Vector3(0, top * (1.0 - v) - .5, 0))
			for k in range(12):
				var a := b + k * 2
				for q in [a, a + 1, a + 2, a + 1, a + 3, a + 2]:
					st.add_index(q)
			b += 26
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.transform = T
		if e in w.lands and w.quality < 2:   # 瀑布底下的水霧
			var fv := FogVolume.new()
			fv.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
			fv.size = Vector3(22, 11, 22)
			var fm := FogMaterial.new()
			fm.density = .16
			fm.albedo = Color(.55, .78, .90)
			fm.edge_fade = .6
			fv.material = fm
			add_child(fv)
			fv.position = T * (F * 15.0 + Vector3(0, 2.0, 0))
var vg: RiftVGeo
var far: RiftVGeo
func setup(g) -> void:
	var w: RiftWorld = g.world
	if w.forest:
		_green(w)
		_falls(w)
	if RenderingServer.get_rendering_device() == null or "--no-vg" in OS.get_cmdline_user_args():
		return
	var path := "res://data/forest/land.vg" if w.forest else "res://data/rift/land.vg"
	for k in range(2):
		var G := {}
		for e in (w.fars if k else w.lands):
			(G.get_or_add(MODEL.get(e[0], e[0]), []) as Array).append(Transform3D(Basis(Vector3.UP, float(e[2])).scaled(Vector3.ONE * float(e[3])), e[1]))
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/vg_land_far.gdshader" if k else "res://shaders/vg_land.gdshader")
		if w.forest:
			for q in [["moss", 1.0], ["t_rock", Vector3(.19, .22, .27)], ["dust", Vector3(.05, .075, .07)], ["glow_c", Vector3(.12, .85, 1.0)], ["sac_c", Vector3(.75, .18, 1.0)]]:
				m.set_shader_parameter(q[0], q[1])
		if k:
			if w.forest:
				m.set_shader_parameter("haze2", Vector3(.030, .046, .125))
			m.set_shader_parameter("haze", Vector4(.030, .046, .125, .0024) if w.forest else Vector4(.185, .062, .046, .00125))
		if not w.forest:
			m.set_shader_parameter("strata_p", 4.0 if k else 1.0)
		RiftKit.bind(m)
		var v := RiftVGeo.new()
		add_child(v)
		v.shadow_far = 90.0 if k == 0 else 0.0
		if v.setup(path, G, m):
			if k:
				far = v
			else:
				vg = v
func step(c: Camera3D, h: float) -> void:
	if vg != null:
		vg.step(c, h)
	if far != null:
		far.step(c, h)

func _green(w: RiftWorld) -> void:   # 樹冠、垂藤、大葉、巨菇
	canopy = JSON.parse_string(FileAccess.get_file_as_string("res://data/forest/canopy.json"))
	var sc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/forest/veg_scale.json"))
	var r := RandomNumberGenerator.new()
	r.seed = 99
	var C := {}
	var tone := [0.0]             # 這棵樹的色調：多數藍綠，一部分偏紫、偏金
	var put := func(n: String, t: Transform3D) -> void:
		var k := "%s|%d|%d" % [n, floori(t.origin.x / 80.0), floori(t.origin.z / 80.0)]
		var e: Array = C.get_or_add(k, [[], []])
		e[0].append(Transform3D(t.basis * float(sc[n]), t.origin))
		e[1].append(Color(tone[0], r.randf(), 0, 0))
	for e in w.lands:
		var h := r.randf()
		tone[0] = 0.0 if h < .62 else (1.0 if h < .86 else 2.0)
		var B := Basis(Vector3.UP, float(e[2])).scaled(Vector3.ONE * float(e[3]))
		var T := Transform3D(B, e[1])
		if (e[0] as String).begins_with("gtree"):
			for q in canopy[e[0]]:
				var p: Vector3 = T * Vector3(q[0], q[1], q[2])
				put.call("crown", Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(1.05, 1.65) * float(e[3])), p - Vector3(0, 1.2, 0)))
				if r.randf() < .6:
					put.call("crown", Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(.8, 1.25) * float(e[3])), p.lerp(T * Vector3(0, q[1], 0), .42) + Vector3(0, r.randf_range(-2, 2.5), 0)))
				if r.randf() < .55:
					put.call("vine", Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(1.3, r.randf_range(.9, 2.0), 1.3)), p - Vector3(0, .8, 0)))
			for i in range(5):
				var a := r.randf() * TAU
				var d := r.randf_range(4.5, 10.0) * float(e[3])
				var x: float = e[1].x + cos(a) * d
				var z: float = e[1].z + sin(a) * d
				put.call("broad" if r.randf() < .8 else "shroom", Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * (r.randf_range(.9, 1.7))), Vector3(x, w.height(x, z) - .04, z)))
			if r.randf() < .30:   # 巨菇：樹腳邊，三到五公尺高
				var a := r.randf() * TAU
				var x: float = e[1].x + cos(a) * 5.4 * float(e[3])
				var z: float = e[1].z + sin(a) * 5.4 * float(e[3])
				put.call("shroom", Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(6.0, 11.0)), Vector3(x, w.height(x, z) - .1, z)))
		elif e[0] in ["arch", "ring", "viaduct"]:
			for i in range(13):
				var u := r.randf_range(-.8, .8)
				var q := Vector3(u * 15.0, 15.2 - 6.0 * u * u, r.randf_range(-1.5, 1.5)) if e[0] == "arch" else (Vector3(sin(u * 1.3) * 27.0, 15.0 + cos(u * 1.3) * 27.0, r.randf_range(-2, 2)) if e[0] == "ring" else Vector3(5.2 * signf(u), 13.2, r.randf_range(-22, 12)))
				put.call("vine", Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(1.2, r.randf_range(.6, 1.25), 1.2)), T * q))
	tone[0] = 0.0
	for i in range([900, 600, 250][w.quality]):   # 路邊的大葉
		var x := r.randf_range(-300, 300)
		var z := r.randf_range(w.zlo + 5.0, 795)
		if w.height(x, z) > float(w.J["water"]) + .25:
			put.call("broad", Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(.6, 1.35)), Vector3(x, w.height(x, z) - .04, z)))
	for k in C:
		var n: String = (k as String).get_slice("|", 0)
		match n:
			"crown":
				w._lod(w.veg[n][0], C[k], 0.0, 120.0, true)
				w._lod(w.veg[n][1], C[k], 120.0, 0.0, false)
			"vine":
				w._lod(w.veg[n][0], C[k], 0.0, 60.0, false)
				w._lod(w.veg[n][1], C[k], 60.0, 190.0, false)
			_:
				w._lod(w.veg[n][0], C[k], 0.0, 46.0, n == "shroom")
				w._lod(w.veg[n][1], C[k], 46.0, 200.0, false)
