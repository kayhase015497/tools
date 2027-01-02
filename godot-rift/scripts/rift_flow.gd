class_name RiftFlow
extends RefCounted
## 連段的接招（R95，第四輪研究）：依離線比對好的銜接表（links.json）挑「關節最接近、轉身角度最省」的下一招，附收尾幀、起手幀與節奏
## 表由 tools-src/rift/motion/links.py 產生；換了 kungfu.bin 要重跑
static var T := {}
const AIRY := ["k_fly", "k_crescent", "k_crescent2", "k_butterfly", "k_butterfly2", "k_flash"]      # 騰空招：鏡頭壓低仰拍
const FISTS := ["k_cross", "k_lunge", "k_hook", "k_oiduki", "k_shuto", "k_onetwo", "k_smash"]
const BIG := ["k_fly", "k_crescent", "k_crescent2", "k_butterfly2", "k_flash", "k_punt", "axe_fall", "hammer_drop", "rocket_kick"]   # 可以當重招
const BEAT := [[0, 0, 1, 0, 0, 1, 0, 2], [1, 0, 0, 1, 0, 0, 0, 2], [0, 0, 2, 0, 1, 0, 0, 2], [0, 1, 0, 0, 2, 0, 0, 2]]   # 節奏：0 快 1 中 2 重；每八隻一輪，最後一隻是收尾
const SEC := [.17, .24, .37]                # 換招到命中的秒數
## 這些招打中後蟲怎麼倒：fold 彎折、spin 側旋、launch 挑飛、slam 砸地彈起
const FALL := {"k_mae": "fold", "k_yoko": "fold", "k_bassai": "spin", "k_mawashi": "spin", "k_high": "spin", "k_low": "spin", "k_punt": "launch", "k_punt2": "launch", "k_fly": "fold", "k_crescent": "spin", "k_crescent2": "spin", "k_butterfly": "spin", "k_butterfly2": "spin", "k_flash": "launch", "k_smash": "slam", "axe_fall": "slam", "hammer_drop": "slam", "double_stomp": "slam", "k_shuto": "spin", "k_hook": "spin"}
static func table() -> Dictionary:
	if T.is_empty():
		T = JSON.parse_string(FileAccess.get_file_as_string("res://data/rift/links.json"))
	return T
## a＝正在收的招、am＝它是不是鏡像、th＝下一個目標相對目前面向轉幾度、d＝距離、lv＝節奏、used＝最近用過的「上一招>下一招」與招名
static func pick(a: String, am: bool, th: float, d: float, high: bool, lv: int, used: Array) -> Dictionary:
	var L: Array = table().get(a, [])
	var best := {}
	var bs := 1e9
	for q in L:
		var k: String = q[0]
		var s := float(q[4]) * 3.0 + randf() * .16
		var m: bool = (int(q[1]) == 1) != am
		var sg := -1.0 if am else 1.0
		var dy := wrapf(sg * (float(q[5]) - float(q[6])) - th, -180.0, 180.0)   # 剩下要自己轉的角度
		s += absf(dy) / 180.0 * 1.3
		if used.has(a + ">" + k):
			s += .9
		if used.slice(-5).has(k):
			s += .8
		if k in FISTS:   # 拳頭不可佔多數
			s += .22
		if high:
			s += -.5 if k in AIRY else .35
		if lv == 2:
			s += -.45 if k in BIG else .25
		elif k in ["k_fly", "k_flash", "k_butterfly2"]:
			s += .35
		if k in ["k_combo", "k_kicks"] and lv != 1:
			s += .5
		if d > 6.0 and k in ["k_fly", "k_lunge", "k_punt", "k_punt2"]:
			s -= .25
		if s < bs:
			bs = s
			best = {"k": k, "mir": m, "exit": float(q[2]) / 60.0, "entry": float(q[3]) / 60.0, "dy": dy}
	return best
