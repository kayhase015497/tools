class_name RiftMotion
extends RefCounted
## 人體動作庫（R33）：Ajian Motion 6.5 的 200 段動作（MIT，授權在 docs/rift/MOTION-CREDITS.md），由 tools-src/rift/motion/bake.py 轉到鐵騎骨架
## 取樣與混合都在 C++（rift.hpp 的 motion_*、loco_、act）。這裡只負責讀檔和「遊戲用哪幾段」的表
const ACTS := [   # 順序＝rift.hpp 的 A_*：[動作, 起幀, 迄幀, 淡入秒, 淡出秒, 高度補正]
	["move/HardBrake", 50, 94, .10, .30, 0.0],        # 急停
	["wallLand/StopSoft14", 73, 92, .06, .45, 0.0],   # 空降重落地
	["flight/RailDash", 44, 80, .12, .18, 0.0],       # 翻越 1
	["vault/QuickRail", 36, 72, .12, .18, 0.0],       # 翻越 2
	["flight/RailSwap", 38, 80, .12, .18, 0.0],       # 翻越 3
	["balance/TripWalk", 38, 84, .08, .25, 0.0],      # 跑動中踉蹌
	["balance/SaveLeft", 28, 80, .08, .30, 0.0],      # 原地被撞：側步站穩
	["balance/SaveHeels", 28, 76, .08, .30, 0.0],     # 原地被撞：後仰站穩
	["ways/ReverseFast", 44, 88, .12, .20, 0.0],      # 折返（往右轉）
	["ways/CutReturn", 44, 88, .12, .20, 0.0],        # 折返（往左轉）
	["move/StandingRush", 10, 50, .10, .15, 0.0],     # 起跑
	["balance/KneeObserve", 28, 140, .20, .30, 0.0],  # 單膝蹲下觀察
	["jump/DownHigh", 56, 84, .06, .22, 1.58],        # 噴射跳落地續跑
	["ways/CutLeft", 50, 84, .12, .22, 0.0],          # 慣性（R49）：踩外側腳、身體內傾，90 度切出去
	["bends/ArcRight14", 46, 80, .12, .22, 0.0],
	["ways/ReverseFast", 40, 92, .12, .22, 0.0],      # 180 度折返的第二種（節奏較長）
	["bends/LeaveRight14", 50, 92, .12, .22, 0.0],
	["regain/CatchFromRush14", 76, 112, .12, .35, 0.0],   # 急停、撐住重心
	["ways/BrakeWalkPass", 52, 100, .12, .35, 0.0],   # 急停、碎步收住
	["ways/HoldDashPass", 54, 108, .12, .20, 0.0],    # 煞住又衝出去
	["ways/WaitBurstPass", 74, 104, .14, .20, 0.0],   # 起步爆發
	["balance/RiseAngle", 82, 126, .22, .25, 0.0]]    # 被拉起來
static var H := {}
static var raw := PackedByteArray()
static var names: PackedStringArray = []
static func read() -> bool:
	if not H.is_empty():
		return true
	var f := FileAccess.open("res://data/rift/motion.bin", FileAccess.READ)
	if f == null:
		return false
	H = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	raw = f.get_buffer(int(H["z"])).decompress(int(H["frames"]) * 128, FileAccess.COMPRESSION_DEFLATE)
	for c in H["clips"]:
		names.append(c[0])
	return true
static func setup(core: RefCounted, host: Node) -> void:   # host：已在場景裡的節點，取樣招式時機甲要暫時放進去（腳踩定的 IK 要讀世界座標）
	if not read():
		return
	var C := PackedInt32Array()
	for c in H["clips"]:
		C.append_array([int(c[1]), int(c[2])])
	var A := PackedFloat32Array()
	for a in ACTS:
		A.append_array([float(names.find(a[0])), a[1], a[2], a[3], a[4], a[5]])
	var Y := PackedFloat32Array()
	for k in ["walk", "run", "sprint"]:
		var c: Array = H["cyc"][k]
		Y.append_array([float(names.find(c[0])), c[1], c[2], c[3], c[4]])
	var mv := moves(host)
	for c in mv[1]:
		C.append_array(c)
	A.append_array([float(names.size() + (mv[1] as Array).size() - 1), 1.0, float(mv[1][-1][1]) - 2.0, .04, .22, 0.0])   # A_HERO：單手撐地落地（moves() 放在最後一段）
	core.motion_load(raw + (mv[0] as PackedByteArray), C, A, Y)
	core.set_moves(mv[2], 6)
	core.set_idle(names.find("move/shift"))
static func vaults(J: Dictionary) -> PackedVector2Array:   # 翻得過的障礙：路障、矮石頭
	var L := PackedVector2Array()
	for q in J["place"]:
		if q[0] == "barrier" or (str(q[0]).begins_with("rock") and float(q[7]) > .7 and float(q[7]) < 1.5):
			for b in J["block"]:
				if absf(float(b[0]) - float(q[1])) < 1.6 and absf(float(b[1]) - float(q[2])) < 1.6 and float(b[2]) < 1.7:
					L.append(Vector2(b[0], b[1]))
	return L

## 功夫招式（rift_moves.gd）取樣成同一種格式，接在動作庫後面給隊友連段用。回傳 [資料, [[起點, 幀數]…], [動作編號, 命中秒, 結束秒]…]
static var _mv: Array = []
static func moves(host: Node) -> Array:
	if not _mv.is_empty():
		return _mv
	var w := RiftWorld.new()
	w.pals = [[]]
	var s := RiftSam.make(w)
	w.free()
	host.add_child(s)
	s.visible = false
	s.spring = false
	var D := PackedByteArray()
	var C: Array = []
	var T := PackedFloat32Array()
	var at := int(H["frames"])
	for k in RiftMoves.M.keys().filter(func(x: String) -> bool: return x != "x_hero") + ["x_hero"]:
		if (k as String).begins_with("f_") or k != "x_hero" and not ((RiftMoves.M[k] as Dictionary).has("clip") or k in RiftDuel.HIGH or k in RiftDuel.DASH or k in RiftDuel.NEAR):
			continue
		var m: Dictionary = RiftMoves.M[k]
		s.pose("guard", 0.0)
		s.ang = RiftSam.full("guard").duplicate()
		s.play(m)
		s.release()
		var n := int(ceil(float(m["end"]) * 30.0)) + 1
		var B := PackedInt32Array()
		for i in range(n):
			if i > 0:
				s.step(1.0 / 30.0)
			else:
				s.step(0.0)
			var r := s.root_at()
			var X := (s.j["root"] as Node3D).transform
			var hp := X * Vector3(0, 1.12, 0) - Vector3(0, 1.12, 0)   # 骨盆的偏移；翻滾、旋身併進骨盆旋轉
			for v in [(hp.y + r.z) * 1000.0, (hp.x + r.y) * 1000.0 / 3.0, (hp.z + r.x) * 1000.0 / 3.0, 0.0]:
				B.append(clampi(roundi(v), -32767, 32767))
			for q in range(15):
				var u := (s.j[RiftSam.JN[q]] as Node3D).quaternion
				if q == 0:
					u = X.basis.get_rotation_quaternion() * u
				for v in [u.x, u.y, u.z, u.w]:
					B.append(roundi(v * 32767.0))
		var b := PackedByteArray()
		b.resize(B.size() * 2)
		for i in range(B.size()):
			b.encode_s16(i * 2, B[i])
		D.append_array(b)
		if k != "x_hero":
			T.append_array([float(names.size() + C.size()), float(m["hit"][0][0] if float(m["hit"][0][2]) >= .7 else m["hit"][-1][0]), float(m["end"])])
		C.append([at, n])
		at += n
	host.remove_child(s)
	s.free()
	_mv = [D, C, T]
	return _mv
