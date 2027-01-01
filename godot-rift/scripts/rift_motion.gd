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
	["jump/DownHigh", 56, 84, .06, .22, 1.58]]        # 噴射跳落地續跑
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
static func setup(core: RefCounted) -> void:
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
	core.motion_load(raw, C, A, Y)
	core.set_idle(names.find("move/shift"))
static func vaults(J: Dictionary) -> PackedVector2Array:   # 翻得過的障礙：路障、矮石頭
	var L := PackedVector2Array()
	for q in J["place"]:
		if q[0] == "barrier" or (str(q[0]).begins_with("rock") and float(q[7]) > .7 and float(q[7]) < 1.5):
			for b in J["block"]:
				if absf(float(b[0]) - float(q[1])) < 1.6 and absf(float(b[1]) - float(q[2])) < 1.6 and float(b[2]) < 1.7:
					L.append(Vector2(b[0], b[1]))
	return L
