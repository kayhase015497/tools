class_name RiftSam
extends Node3D
## 薩姆裝甲（17 個關節）：步態走 C++ 的 gait（與鐵騎部隊同一份），招式走 rift_moves.gd 的時間軸。原點＝腳底，前方 +Z
## 角度：x 負＝往前抬；肘 x 負＝彎、膝 x 正＝彎、腳掌 x 正＝腳尖向下。l_/r_ 開頭是左右（r＝角色右手＝−X 側）
const REST := {"hip": Vector3(0, 1.12, 0), "torso": Vector3(0, .08, 0), "head": Vector3(0, .43, 0), "wing": Vector3(.165, .37, -.02), "uarm": Vector3(.215, .32, 0), "farm": Vector3(0, -.30, 0), "hand": Vector3(0, -.225, 0), "thigh": Vector3(.12, -.03, 0), "shin": Vector3(0, -.40, 0), "foot": Vector3(0, -.585, 0)}
const JN := ["hip", "torso", "head", "l_uarm", "r_uarm", "l_farm", "r_farm", "l_hand", "r_hand", "l_thigh", "r_thigh", "l_shin", "r_shin", "l_foot", "r_foot", "drop", "lie", "turn", "wing"]
## 關節上限（度）[最小, 最大]：機甲比人稍寬，但不反折。手腕側偏 ±20、屈伸 ±60；肘 0～148；膝 0～142
const LIMIT := {
	"hip": [Vector3(-56, -40, -22), Vector3(40, 40, 22)], "torso": [Vector3(-42, -75, -38), Vector3(62, 75, 38)], "head": [Vector3(-60, -72, -28), Vector3(42, 72, 28)],
	"uarm": [Vector3(-182, -40, -14), Vector3(62, 40, 112)], "farm": [Vector3(-148, -25, -8), Vector3(0, 25, 8)], "hand": [Vector3(-60, -30, -20), Vector3(60, 30, 20)],
	"thigh": [Vector3(-128, -45, -28), Vector3(48, 45, 104)], "shin": [Vector3(0, -8, -6), Vector3(142, 8, 6)], "foot": [Vector3(-42, -31, -26), Vector3(58, 31, 26)]}
## 近端帶動遠端：骨盆→軀幹→肩→肘→腕（秒）
const LAG := {"hip": 0.0, "turn": 0.0, "lie": 0.0, "drop": 0.0, "wing": .05, "torso": .012, "head": .006, "uarm": .026, "farm": .044, "hand": .066, "thigh": .012, "shin": .036, "foot": .052}
static var core                # RiftCore（步態）
const POSE := {
	"give": {"torso": Vector3(6, 16, 0), "head": Vector3(4, -12, 0), "r_uarm": Vector3(-52, 0, -8), "r_farm": Vector3(-34, 0, 0), "r_hand": Vector3(-14, 0, 0), "l_uarm": Vector3(4, 0, 12), "l_farm": Vector3(-20, 0, 0), "l_thigh": Vector3(-10, 0, 5), "l_shin": Vector3(12, 0, 0), "r_thigh": Vector3(8, 0, -5), "r_shin": Vector3(6, 0, 0)},
	"take": {"torso": Vector3(4, -14, 0), "head": Vector3(14, 10, 0), "l_uarm": Vector3(-50, 0, 6), "l_farm": Vector3(-40, 0, 0), "r_uarm": Vector3(6, 0, -12), "r_farm": Vector3(-26, 0, 0), "l_thigh": Vector3(-6, 0, 5), "l_shin": Vector3(8, 0, 0), "r_thigh": Vector3(8, 0, -5), "r_shin": Vector3(8, 0, 0)},
	"chamber": {"drop": Vector3(0, .25, 0), "torso": Vector3(-10, -30, 0), "head": Vector3(0, 30, 0), "r_thigh": Vector3(-112, 0, -12), "r_shin": Vector3(132, 0, 0), "l_thigh": Vector3(12, 0, 6), "l_shin": Vector3(46, 0, 0), "l_uarm": Vector3(-50, 0, 34), "l_farm": Vector3(-96, 0, 0), "r_uarm": Vector3(26, 0, -26), "r_farm": Vector3(-80, 0, 0), "wing": Vector3(0, 0, 14)},
	"flykick": {"drop": Vector3(0, .45, .30), "lie": Vector3(-24, 0, 0), "torso": Vector3(16, -34, 0), "head": Vector3(6, 32, 0), "r_thigh": Vector3(-84, 0, -6), "r_shin": Vector3(2, 0, 0), "r_foot": Vector3(-28, 0, 0), "l_thigh": Vector3(-38, 0, 8), "l_shin": Vector3(124, 0, 0), "l_uarm": Vector3(36, 0, 48), "l_farm": Vector3(-44, 0, 0), "r_uarm": Vector3(28, 0, -54), "r_farm": Vector3(-60, 0, 0), "wing": Vector3(0, 0, 26)},
	"sidekick": {"drop": Vector3(0, .34, .26), "turn": Vector3(0, 82, 0), "torso": Vector3(6, 24, 34), "head": Vector3(0, -66, -10), "r_thigh": Vector3(-6, 0, -96), "r_shin": Vector3(2, 0, 0), "r_foot": Vector3(-24, 0, 0), "l_thigh": Vector3(-30, 0, 10), "l_shin": Vector3(96, 0, 0), "l_uarm": Vector3(-46, 0, 26), "l_farm": Vector3(-112, 0, 0), "r_uarm": Vector3(-10, 0, -40), "r_farm": Vector3(-70, 0, 0), "wing": Vector3(0, 0, 20)},
	"knee": {"drop": Vector3(0, .40, .34), "torso": Vector3(12, 20, 0), "head": Vector3(-10, -16, 0), "r_thigh": Vector3(-118, 0, -4), "r_shin": Vector3(136, 0, 0), "l_thigh": Vector3(26, 0, 6), "l_shin": Vector3(30, 0, 0), "l_foot": Vector3(46, 0, 0), "l_uarm": Vector3(-120, 0, 12), "l_farm": Vector3(-70, 0, 0), "r_uarm": Vector3(34, 0, -24), "r_farm": Vector3(-88, 0, 0), "wing": Vector3(0, 0, 18)},
	"axe_up": {"drop": Vector3(0, .9, 0), "lie": Vector3(-14, 0, 0), "torso": Vector3(22, 0, 0), "head": Vector3(6, 0, 0), "r_thigh": Vector3(-126, 0, -8), "r_shin": Vector3(8, 0, 0), "l_thigh": Vector3(8, 0, 6), "l_shin": Vector3(40, 0, 0), "l_uarm": Vector3(-20, 0, 78), "l_farm": Vector3(-30, 0, 0), "r_uarm": Vector3(-20, 0, -78), "r_farm": Vector3(-30, 0, 0), "wing": Vector3(0, 0, 28)},
	"axe": {"drop": Vector3(0, -.05, .3), "torso": Vector3(24, 10, 0), "head": Vector3(-14, -8, 0), "r_thigh": Vector3(-38, 0, -4), "r_shin": Vector3(6, 0, 0), "l_thigh": Vector3(-8, 0, 8), "l_shin": Vector3(50, 0, 0), "l_uarm": Vector3(20, 0, 48), "l_farm": Vector3(-60, 0, 0), "r_uarm": Vector3(30, 0, -46), "r_farm": Vector3(-50, 0, 0), "wing": Vector3(0, 0, -14)},
	"rider": {"drop": Vector3(0, .45, .30), "lie": Vector3(-34, 0, 0), "torso": Vector3(4, -14, 0), "head": Vector3(34, 12, 0), "r_thigh": Vector3(-72, 0, -4), "r_shin": Vector3(0, 0, 0), "r_foot": Vector3(-34, 0, 0), "l_thigh": Vector3(-112, 0, 10), "l_shin": Vector3(132, 0, 0), "l_foot": Vector3(-20, 0, 0), "l_uarm": Vector3(54, 0, 58), "l_farm": Vector3(-18, 0, 0), "r_uarm": Vector3(54, 0, -58), "r_farm": Vector3(-18, 0, 0), "wing": Vector3(0, 0, 46)},
	"rush": {"drop": Vector3(0, .10, .10), "lie": Vector3(30, 0, 0), "torso": Vector3(18, -16, 0), "head": Vector3(-34, 12, 0), "l_thigh": Vector3(-92, 0, 6), "l_shin": Vector3(84, 0, 0), "r_thigh": Vector3(18, 0, -4), "r_shin": Vector3(30, 0, 0), "r_foot": Vector3(34, 0, 0), "l_foot": Vector3(8, 0, 0), "l_uarm": Vector3(46, 0, 30), "l_farm": Vector3(-40, 0, 0), "r_uarm": Vector3(-30, 0, -26), "r_farm": Vector3(-96, 0, 0), "wing": Vector3(0, 0, 40)},
	"tuck": {"drop": Vector3(0, .8, 0), "torso": Vector3(44, 0, 0), "head": Vector3(24, 0, 0), "l_thigh": Vector3(-116, 0, 8), "r_thigh": Vector3(-116, 0, -8), "l_shin": Vector3(128, 0, 0), "r_shin": Vector3(128, 0, 0), "l_uarm": Vector3(-74, 0, 14), "r_uarm": Vector3(-74, 0, -14), "l_farm": Vector3(-96, 0, 0), "r_farm": Vector3(-96, 0, 0), "wing": Vector3(0, 0, -20)},
	"palms": {"drop": Vector3(0, -.16, .36), "torso": Vector3(18, 0, 0), "head": Vector3(-14, 0, 0), "l_uarm": Vector3(-96, 0, -4), "l_farm": Vector3(-6, 0, 0), "l_hand": Vector3(-56, 0, 0), "r_uarm": Vector3(-96, 0, 4), "r_farm": Vector3(-6, 0, 0), "r_hand": Vector3(-56, 0, 0), "l_thigh": Vector3(-66, 0, 10), "l_shin": Vector3(66, 0, 0), "r_thigh": Vector3(40, 0, -8), "r_shin": Vector3(18, 0, 0), "wing": Vector3(0, 0, 22)},
	"palms_wind": {"drop": Vector3(0, -.30, -.12), "torso": Vector3(24, 0, 0), "head": Vector3(-20, 0, 0), "l_uarm": Vector3(40, 0, 16), "l_farm": Vector3(-134, 0, 0), "r_uarm": Vector3(40, 0, -16), "r_farm": Vector3(-134, 0, 0), "l_thigh": Vector3(-58, 0, 12), "l_shin": Vector3(84, 0, 0), "r_thigh": Vector3(6, 0, -14), "r_shin": Vector3(66, 0, 0), "wing": Vector3(0, 0, -10)},
	"shoulder": {"drop": Vector3(0, -.24, .58), "turn": Vector3(0, 74, 0), "torso": Vector3(8, 10, -24), "head": Vector3(0, -58, 0), "r_uarm": Vector3(-26, 0, -22), "r_farm": Vector3(-126, 0, 0), "l_uarm": Vector3(-10, 0, 40), "l_farm": Vector3(-90, 0, 0), "l_thigh": Vector3(-18, 0, 34), "l_shin": Vector3(24, 0, 0), "r_thigh": Vector3(-40, 0, -40), "r_shin": Vector3(54, 0, 0), "wing": Vector3(0, 0, 10)},
	"sweep": {"drop": Vector3(0, -.62, .1), "torso": Vector3(38, 0, 16), "head": Vector3(-28, 0, 0), "r_thigh": Vector3(-60, 0, -62), "r_shin": Vector3(4, 0, 0), "l_thigh": Vector3(-108, 0, 14), "l_shin": Vector3(138, 0, 0), "l_uarm": Vector3(-40, 0, 40), "l_farm": Vector3(-30, 0, 0), "r_uarm": Vector3(-20, 0, -60), "r_farm": Vector3(-30, 0, 0), "wing": Vector3(0, 0, 8)},
	"flip_kick": {"drop": Vector3(0, .9, .2), "torso": Vector3(-34, 0, 0), "head": Vector3(-26, 0, 0), "r_thigh": Vector3(-96, 0, -4), "r_shin": Vector3(4, 0, 0), "r_foot": Vector3(40, 0, 0), "l_thigh": Vector3(-40, 0, 6), "l_shin": Vector3(60, 0, 0), "l_uarm": Vector3(-150, 0, 40), "l_farm": Vector3(-20, 0, 0), "r_uarm": Vector3(-150, 0, -40), "r_farm": Vector3(-20, 0, 0), "wing": Vector3(0, 0, 26)},
	"backfist": {"drop": Vector3(0, .05, .35), "torso": Vector3(4, 40, 6), "head": Vector3(0, 10, 0), "r_uarm": Vector3(-74, 0, -78), "r_farm": Vector3(-8, 0, 0), "l_uarm": Vector3(20, 0, 30), "l_farm": Vector3(-100, 0, 0), "l_thigh": Vector3(-30, 0, 14), "l_shin": Vector3(40, 0, 0), "r_thigh": Vector3(14, 0, -14), "r_shin": Vector3(30, 0, 0), "wing": Vector3(0, 0, 12)},
	"hammer_up": {"drop": Vector3(0, 1.0, -.1), "torso": Vector3(-32, 0, 0), "head": Vector3(26, 0, 0), "r_uarm": Vector3(-178, 0, -8), "r_farm": Vector3(-60, 0, 0), "l_uarm": Vector3(-60, 0, 40), "l_farm": Vector3(-30, 0, 0), "l_thigh": Vector3(-70, 0, 6), "l_shin": Vector3(96, 0, 0), "r_thigh": Vector3(24, 0, -6), "r_shin": Vector3(70, 0, 0), "wing": Vector3(0, 0, 28)},
	"hammer": {"drop": Vector3(0, -.42, .55), "torso": Vector3(56, 22, 0), "head": Vector3(-38, -14, 0), "r_uarm": Vector3(-58, 0, -4), "r_farm": Vector3(-4, 0, 0), "l_uarm": Vector3(44, 0, 44), "l_farm": Vector3(-50, 0, 0), "l_thigh": Vector3(-92, 0, 14), "l_shin": Vector3(104, 0, 0), "r_thigh": Vector3(6, 0, -14), "r_shin": Vector3(84, 0, 0), "wing": Vector3(0, 0, -20)},
	"cannon": {"drop": Vector3(0, -.14, .42), "torso": Vector3(10, 42, 0), "head": Vector3(-4, -38, 0), "r_uarm": Vector3(-92, 0, 2), "r_farm": Vector3(-2, 0, 0), "l_uarm": Vector3(-84, 0, -26), "l_farm": Vector3(-60, 0, 0), "l_thigh": Vector3(-56, 0, 8), "l_shin": Vector3(58, 0, 0), "r_thigh": Vector3(38, 0, -8), "r_shin": Vector3(14, 0, 0), "wing": Vector3(0, 0, -10)},
	"hurl": {"drop": Vector3(0, -.10, -.1), "torso": Vector3(44, -58, 0), "head": Vector3(-20, 20, 0), "l_uarm": Vector3(-70, 0, 6), "l_farm": Vector3(-20, 0, 0), "r_uarm": Vector3(-84, 0, -10), "r_farm": Vector3(-20, 0, 0), "l_thigh": Vector3(-60, 0, 14), "l_shin": Vector3(70, 0, 0), "r_thigh": Vector3(10, 0, -20), "r_shin": Vector3(50, 0, 0), "wing": Vector3(0, 0, -16)},
	"chamber_g": {"drop": Vector3(0, .0, -.05), "torso": Vector3(8, -24, 0), "head": Vector3(0, 22, 0), "r_thigh": Vector3(-112, 0, -6), "r_shin": Vector3(122, 0, 0), "l_thigh": Vector3(-8, 0, 6), "l_shin": Vector3(18, 0, 0), "l_uarm": Vector3(-62, 0, 20), "l_farm": Vector3(-98, 0, 0), "r_uarm": Vector3(-20, 0, -28), "r_farm": Vector3(-100, 0, 0), "wing": Vector3(0, 0, 12)},
	"push": {"drop": Vector3(0, .0, .34), "hip": Vector3(-16, 0, 0), "torso": Vector3(-12, -22, 0), "head": Vector3(20, 20, 0), "r_thigh": Vector3(-82, 0, -4), "r_shin": Vector3(4, 0, 0), "r_foot": Vector3(-30, 0, 0), "l_thigh": Vector3(30, 0, 6), "l_shin": Vector3(12, 0, 0), "l_uarm": Vector3(-48, 0, 34), "l_farm": Vector3(-92, 0, 0), "r_uarm": Vector3(32, 0, -40), "r_farm": Vector3(-64, 0, 0), "wing": Vector3(0, 0, 20)},
	"mule": {"drop": Vector3(0, -.02, -.1), "hip": Vector3(40, 0, 0), "torso": Vector3(34, 0, 0), "head": Vector3(-30, 40, 0), "r_thigh": Vector3(46, 0, -8), "r_shin": Vector3(4, 0, 0), "r_foot": Vector3(-34, 0, 0), "l_thigh": Vector3(-62, 0, 8), "l_shin": Vector3(34, 0, 0), "l_uarm": Vector3(-70, 0, 34), "l_farm": Vector3(-76, 0, 0), "r_uarm": Vector3(-60, 0, -34), "r_farm": Vector3(-84, 0, 0), "wing": Vector3(0, 0, -16)},
	"head_back": {"drop": Vector3(0, -.08, -.12), "torso": Vector3(-30, 0, 0), "head": Vector3(-34, 0, 0), "l_uarm": Vector3(-92, 0, 22), "l_farm": Vector3(-44, 0, 0), "r_uarm": Vector3(-92, 0, -22), "r_farm": Vector3(-44, 0, 0), "l_thigh": Vector3(-44, 0, 8), "l_shin": Vector3(54, 0, 0), "r_thigh": Vector3(18, 0, -10), "r_shin": Vector3(40, 0, 0), "wing": Vector3(0, 0, 22)},
	"headbutt": {"drop": Vector3(0, -.14, .58), "hip": Vector3(14, 0, 0), "torso": Vector3(44, 0, 0), "head": Vector3(14, 0, 0), "l_uarm": Vector3(-64, 0, 40), "l_farm": Vector3(-104, 0, 0), "r_uarm": Vector3(-64, 0, -40), "r_farm": Vector3(-104, 0, 0), "l_thigh": Vector3(-82, 0, 8), "l_shin": Vector3(66, 0, 0), "r_thigh": Vector3(24, 0, -10), "r_shin": Vector3(20, 0, 0), "wing": Vector3(0, 0, 4)},
	"stomp": {"drop": Vector3(0, .30, .1), "lie": Vector3(-20, 0, 0), "torso": Vector3(26, 0, 0), "head": Vector3(14, 0, 0), "r_thigh": Vector3(-34, 0, -6), "r_shin": Vector3(8, 0, 0), "r_foot": Vector3(-14, 0, 0), "l_thigh": Vector3(-34, 0, 6), "l_shin": Vector3(8, 0, 0), "l_foot": Vector3(-14, 0, 0), "l_uarm": Vector3(10, 0, 74), "l_farm": Vector3(-50, 0, 0), "r_uarm": Vector3(10, 0, -74), "r_farm": Vector3(-50, 0, 0), "wing": Vector3(0, 0, 30)},
	"dead_side": {"drop": Vector3(0, -.97, 0), "lie": Vector3(-8, 0, 84), "torso": Vector3(18, 20, 0), "head": Vector3(20, -20, 0), "l_uarm": Vector3(-70, 0, 40), "l_farm": Vector3(-40, 0, 0), "r_uarm": Vector3(-20, 0, -14), "r_farm": Vector3(-60, 0, 0), "l_thigh": Vector3(-46, 0, 10), "l_shin": Vector3(70, 0, 0), "r_thigh": Vector3(-10, 0, -4), "r_shin": Vector3(30, 0, 0)},
	"dead_kneel": {"drop": Vector3(0, -.58, 0), "hip": Vector3(10, 0, 0), "torso": Vector3(56, 0, 12), "head": Vector3(38, 10, 0), "l_uarm": Vector3(-44, 0, 10), "l_farm": Vector3(-6, 0, 0), "r_uarm": Vector3(-50, 0, -8), "r_farm": Vector3(-4, 0, 0), "l_thigh": Vector3(-14, 0, 12), "l_shin": Vector3(112, 0, 0), "r_thigh": Vector3(-10, 0, -14), "r_shin": Vector3(108, 0, 0), "l_foot": Vector3(50, 0, 0), "r_foot": Vector3(50, 0, 0), "wing": Vector3(0, 0, -30)},
	"reload": {"torso": Vector3(8, -14, 0), "head": Vector3(16, 22, 0), "r_uarm": Vector3(-38, 0, -16), "r_farm": Vector3(-112, 0, 0), "r_hand": Vector3(0, 0, 0), "l_uarm": Vector3(-52, 0, -14), "l_farm": Vector3(-96, 0, 0), "l_thigh": Vector3(-14, 0, 8), "l_shin": Vector3(22, 0, 0), "r_thigh": Vector3(4, 0, -8), "r_shin": Vector3(14, 0, 0), "wing": Vector3(0, 0, 8)},
	"help": {"drop": Vector3(0, -.50, .05), "hip": Vector3(8, 0, 0), "torso": Vector3(42, 0, 0), "head": Vector3(-6, 0, 0), "r_uarm": Vector3(-64, 0, 6), "r_farm": Vector3(-8, 0, 0), "l_uarm": Vector3(-20, 0, 16), "l_farm": Vector3(-50, 0, 0), "l_thigh": Vector3(-96, 0, 8), "l_shin": Vector3(100, 0, 0), "r_thigh": Vector3(-6, 0, -8), "r_shin": Vector3(98, 0, 0), "r_foot": Vector3(40, 0, 0)},
	"mount": {"drop": Vector3(0, -.46, 0), "hip": Vector3(24, 0, 0), "torso": Vector3(46, 0, 0), "head": Vector3(-30, 0, 0), "l_uarm": Vector3(-62, 0, 34), "l_farm": Vector3(-34, 0, 0), "r_uarm": Vector3(-62, 0, -34), "r_farm": Vector3(-34, 0, 0), "l_thigh": Vector3(-104, 0, 34), "l_shin": Vector3(104, 0, 0), "r_thigh": Vector3(-104, 0, -34), "r_shin": Vector3(104, 0, 0), "wing": Vector3(0, 0, 10)},
	"rip": {"drop": Vector3(0, -.14, 0), "hip": Vector3(-12, 0, 0), "torso": Vector3(-34, 0, 0), "head": Vector3(-26, 0, 0), "l_uarm": Vector3(-96, 0, 96), "l_farm": Vector3(-58, 0, 0), "r_uarm": Vector3(-96, 0, -96), "r_farm": Vector3(-58, 0, 0), "l_thigh": Vector3(-30, 0, 30), "l_shin": Vector3(52, 0, 0), "r_thigh": Vector3(-30, 0, -30), "r_shin": Vector3(52, 0, 0), "wing": Vector3(0, 0, 36)},
	"twist": {"drop": Vector3(0, -.30, .30), "torso": Vector3(28, 58, 16), "head": Vector3(-14, -40, 0), "l_uarm": Vector3(-84, 0, -6), "l_farm": Vector3(-60, 0, 0), "r_uarm": Vector3(-110, 0, -40), "r_farm": Vector3(-40, 0, 0), "l_thigh": Vector3(-74, 0, 14), "l_shin": Vector3(84, 0, 0), "r_thigh": Vector3(30, 0, -12), "r_shin": Vector3(40, 0, 0), "wing": Vector3(0, 0, 18)},
	"gouge": {"drop": Vector3(0, -.24, .62), "torso": Vector3(22, 46, 0), "head": Vector3(-12, -36, 0), "r_uarm": Vector3(-92, 0, 4), "r_farm": Vector3(0, 0, 0), "l_uarm": Vector3(-70, 0, 26), "l_farm": Vector3(-76, 0, 0), "l_thigh": Vector3(-78, 0, 8), "l_shin": Vector3(72, 0, 0), "r_thigh": Vector3(36, 0, -12), "r_shin": Vector3(18, 0, 0), "wing": Vector3(0, 0, 14)},
	"steal": {"drop": Vector3(0, -.95, .0), "hip": Vector3(-54, 0, 12), "torso": Vector3(-24, 14, 8), "head": Vector3(42, -12, -10), "r_thigh": Vector3(-42, 0, -6), "r_shin": Vector3(6, 0, 0), "r_foot": Vector3(-26, 0, 0), "l_thigh": Vector3(-120, 45, 70), "l_shin": Vector3(130, 0, 0), "l_foot": Vector3(40, 0, 0), "l_uarm": Vector3(50, 0, 62), "l_farm": Vector3(-10, 0, 0), "l_hand": Vector3(-50, 0, 0), "r_uarm": Vector3(-110, 0, -40), "r_farm": Vector3(-40, 0, 0), "wing": Vector3(0, 0, 30)},
	"steal_hand": {"drop": Vector3(0, -.74, .0), "turn": Vector3(0, 56, 0), "hip": Vector3(-10, 0, -22), "torso": Vector3(-6, -14, -34), "head": Vector3(6, -52, 26), "r_thigh": Vector3(-30, 0, -50), "r_shin": Vector3(6, 0, 0), "r_foot": Vector3(-6, 0, 14), "l_thigh": Vector3(-118, 0, 30), "l_shin": Vector3(138, 0, 0), "l_foot": Vector3(-10, 0, 0), "l_uarm": Vector3(18, 0, 58), "l_farm": Vector3(0, 0, 0), "l_hand": Vector3(-40, 0, 0), "r_uarm": Vector3(-60, 0, -70), "r_farm": Vector3(-34, 0, 0), "wing": Vector3(0, 0, 30)},
	"steal_squat": {"drop": Vector3(0, -.50, -.1), "hip": Vector3(-30, 0, 0), "torso": Vector3(8, 14, 0), "head": Vector3(14, -12, 0), "r_thigh": Vector3(-72, 0, -14), "r_shin": Vector3(36, 0, 0), "l_thigh": Vector3(-96, 0, 22), "l_shin": Vector3(126, 0, 0), "l_uarm": Vector3(40, 0, 70), "l_farm": Vector3(-30, 0, 0), "r_uarm": Vector3(-70, 0, -40), "r_farm": Vector3(-40, 0, 0), "wing": Vector3(0, 0, 34)},
	"steal_two": {"drop": Vector3(0, -.95, .0), "hip": Vector3(-54, 0, 0), "torso": Vector3(-24, 0, 0), "head": Vector3(42, 0, 0), "r_thigh": Vector3(-40, 0, -4), "r_shin": Vector3(6, 0, 0), "r_foot": Vector3(-26, 0, 0), "l_thigh": Vector3(-32, 0, 12), "l_shin": Vector3(12, 0, 0), "l_foot": Vector3(-20, 0, 0)},
	"slide": {"drop": Vector3(0, -.70, .3), "hip": Vector3(-34, 0, 0), "torso": Vector3(-6, 24, 0), "head": Vector3(34, -18, 0), "r_thigh": Vector3(-52, 0, -4), "r_shin": Vector3(4, 0, 0), "r_foot": Vector3(-20, 0, 0), "l_thigh": Vector3(-50, 0, 30), "l_shin": Vector3(128, 0, 0), "l_uarm": Vector3(40, 0, 44), "l_farm": Vector3(-30, 0, 0), "r_uarm": Vector3(-46, 0, -34), "r_farm": Vector3(-60, 0, 0), "wing": Vector3(0, 0, 24)},
	"idle": {"torso": Vector3(4, 0, 0), "l_uarm": Vector3(-6, 0, 12), "r_uarm": Vector3(-6, 0, -12), "l_farm": Vector3(-24, 0, 0), "r_farm": Vector3(-24, 0, 0), "l_thigh": Vector3(-6, 0, 5), "r_thigh": Vector3(8, 0, -5), "l_shin": Vector3(8, 0, 0), "r_shin": Vector3(8, 0, 0)},
	"guard": {"drop": Vector3(0, -.12, 0), "torso": Vector3(10, -22, 0), "head": Vector3(0, 18, 0), "l_uarm": Vector3(-62, 0, 16), "l_farm": Vector3(-88, 0, 0), "r_uarm": Vector3(-34, 0, -24), "r_farm": Vector3(-108, 0, 0), "l_thigh": Vector3(-38, 0, 8), "l_shin": Vector3(42, 0, 0), "r_thigh": Vector3(26, 0, -12), "r_shin": Vector3(34, 0, 0), "wing": Vector3(0, 0, 8)},
	"aim": {"torso": Vector3(4, 28, 0), "head": Vector3(0, -24, 0), "r_uarm": Vector3(-88, 0, -4), "r_farm": Vector3(-4, 0, 0), "l_uarm": Vector3(-20, 0, 24), "l_farm": Vector3(-40, 0, 0), "l_thigh": Vector3(-20, 0, 8), "l_shin": Vector3(22, 0, 0), "r_thigh": Vector3(18, 0, -8), "r_shin": Vector3(14, 0, 0), "drop": Vector3(0, -.05, 0)},
	"r_wind": {"drop": Vector3(0, -.2, -.1), "torso": Vector3(12, -58, 0), "head": Vector3(0, 48, 0), "r_uarm": Vector3(38, 0, -42), "r_farm": Vector3(-122, 0, 0), "l_uarm": Vector3(-78, 0, 10), "l_farm": Vector3(-50, 0, 0), "l_thigh": Vector3(-50, 0, 10), "l_shin": Vector3(58, 0, 0), "r_thigh": Vector3(30, 0, -14), "r_shin": Vector3(40, 0, 0), "wing": Vector3(0, 0, 14)},
	"r_punch": {"drop": Vector3(0, -.22, .55), "torso": Vector3(18, 52, -4), "head": Vector3(-6, -44, 0), "r_uarm": Vector3(-96, 0, 4), "r_farm": Vector3(-3, 0, 0), "l_uarm": Vector3(24, 0, 34), "l_farm": Vector3(-96, 0, 0), "l_thigh": Vector3(-64, 0, 8), "l_shin": Vector3(62, 0, 0), "r_thigh": Vector3(42, 0, -8), "r_shin": Vector3(16, 0, 0), "wing": Vector3(0, 0, -16)},
	"l_wind": {"drop": Vector3(0, -.2, -.05), "torso": Vector3(10, 56, 0), "head": Vector3(0, -46, 0), "l_uarm": Vector3(34, 0, 44), "l_farm": Vector3(-118, 0, 0), "r_uarm": Vector3(-74, 0, -12), "r_farm": Vector3(-70, 0, 0), "r_thigh": Vector3(-46, 0, -10), "r_shin": Vector3(56, 0, 0), "l_thigh": Vector3(28, 0, 12), "l_shin": Vector3(40, 0, 0)},
	"l_hook": {"drop": Vector3(0, -.2, .45), "torso": Vector3(8, -62, 8), "head": Vector3(0, 48, 0), "l_uarm": Vector3(-84, 0, 58), "l_farm": Vector3(-82, 0, 0), "r_uarm": Vector3(14, 0, -30), "r_farm": Vector3(-100, 0, 0), "r_thigh": Vector3(-52, 0, -8), "r_shin": Vector3(50, 0, 0), "l_thigh": Vector3(36, 0, 8), "l_shin": Vector3(20, 0, 0)},
	"elbow": {"drop": Vector3(0, -.24, .62), "torso": Vector3(20, 66, 0), "head": Vector3(-8, -52, 0), "r_uarm": Vector3(-88, 0, -34), "r_farm": Vector3(-146, 0, 0), "l_uarm": Vector3(10, 0, 30), "l_farm": Vector3(-80, 0, 0), "l_thigh": Vector3(-66, 0, 8), "l_shin": Vector3(66, 0, 0), "r_thigh": Vector3(44, 0, -6), "r_shin": Vector3(20, 0, 0)},
	"kick_wind": {"drop": Vector3(0, -.06, 0), "turn": Vector3(0, -70, 0), "torso": Vector3(14, -38, 10), "head": Vector3(0, 60, 0), "r_thigh": Vector3(-78, 0, -34), "r_shin": Vector3(112, 0, 0), "l_thigh": Vector3(-10, 0, 6), "l_shin": Vector3(24, 0, 0), "l_uarm": Vector3(-50, 0, 40), "l_farm": Vector3(-70, 0, 0), "r_uarm": Vector3(20, 0, -50), "r_farm": Vector3(-60, 0, 0)},
	"kick": {"drop": Vector3(0, .02, .30), "turn": Vector3(0, 64, 0), "torso": Vector3(-26, 20, -34), "head": Vector3(10, 10, 20), "r_thigh": Vector3(-14, 0, -98), "r_shin": Vector3(6, 0, 0), "l_thigh": Vector3(6, 0, 12), "l_shin": Vector3(10, 0, 0), "l_uarm": Vector3(-40, 0, 64), "l_farm": Vector3(-40, 0, 0), "r_uarm": Vector3(30, 0, -44), "r_farm": Vector3(-30, 0, 0), "wing": Vector3(0, 0, 18)},
	"duck": {"drop": Vector3(0, -.62, .1), "torso": Vector3(46, -24, 0), "head": Vector3(-34, 20, 0), "l_uarm": Vector3(-70, 0, 26), "l_farm": Vector3(-110, 0, 0), "r_uarm": Vector3(-20, 0, -30), "r_farm": Vector3(-120, 0, 0), "l_thigh": Vector3(-104, 0, 16), "l_shin": Vector3(118, 0, 0), "r_thigh": Vector3(-34, 0, -24), "r_shin": Vector3(112, 0, 0), "wing": Vector3(0, 0, -22)},
	"block": {"drop": Vector3(0, -.24, -.12), "torso": Vector3(14, 0, 0), "head": Vector3(12, 0, 0), "l_uarm": Vector3(-92, 0, -22), "l_farm": Vector3(-104, 0, 0), "r_uarm": Vector3(-92, 0, 22), "r_farm": Vector3(-104, 0, 0), "l_thigh": Vector3(-46, 0, 12), "l_shin": Vector3(60, 0, 0), "r_thigh": Vector3(26, 0, -12), "r_shin": Vector3(46, 0, 0), "wing": Vector3(0, 0, -26)},
	"upper": {"drop": Vector3(0, .34, .42), "torso": Vector3(-22, 34, 0), "head": Vector3(-20, -20, 0), "r_uarm": Vector3(-166, 0, 6), "r_farm": Vector3(-26, 0, 0), "l_uarm": Vector3(24, 0, 30), "l_farm": Vector3(-70, 0, 0), "l_thigh": Vector3(-70, 0, 6), "l_shin": Vector3(86, 0, 0), "r_thigh": Vector3(16, 0, -6), "r_shin": Vector3(24, 0, 0), "wing": Vector3(0, 0, 20)},
	"grab": {"drop": Vector3(0, -.12, .32), "torso": Vector3(14, 0, 0), "head": Vector3(-10, 0, 0), "l_uarm": Vector3(-104, 0, 14), "l_farm": Vector3(-26, 0, 0), "r_uarm": Vector3(-104, 0, -14), "r_farm": Vector3(-26, 0, 0), "l_thigh": Vector3(-50, 0, 8), "l_shin": Vector3(56, 0, 0), "r_thigh": Vector3(34, 0, -10), "r_shin": Vector3(26, 0, 0)},
	"slam_up": {"drop": Vector3(0, .9, .1), "torso": Vector3(-28, 0, 0), "head": Vector3(20, 0, 0), "l_uarm": Vector3(-172, 0, 10), "l_farm": Vector3(-50, 0, 0), "r_uarm": Vector3(-172, 0, -10), "r_farm": Vector3(-50, 0, 0), "l_thigh": Vector3(20, 0, 8), "l_shin": Vector3(80, 0, 0), "r_thigh": Vector3(10, 0, -8), "r_shin": Vector3(90, 0, 0), "wing": Vector3(0, 0, 26)},
	"slam": {"drop": Vector3(0, -.58, .5), "torso": Vector3(58, 0, 0), "head": Vector3(-40, 0, 0), "l_uarm": Vector3(-70, 0, 6), "l_farm": Vector3(-6, 0, 0), "r_uarm": Vector3(-70, 0, -6), "r_farm": Vector3(-6, 0, 0), "l_thigh": Vector3(-96, 0, 14), "l_shin": Vector3(112, 0, 0), "r_thigh": Vector3(-20, 0, -16), "r_shin": Vector3(104, 0, 0), "wing": Vector3(0, 0, -18)},
	"hurt": {"drop": Vector3(0, -.14, -.6), "torso": Vector3(-26, 26, 12), "head": Vector3(-24, 14, 0), "l_uarm": Vector3(-40, 0, 62), "l_farm": Vector3(-40, 0, 0), "r_uarm": Vector3(-20, 0, -70), "r_farm": Vector3(-30, 0, 0), "l_thigh": Vector3(-44, 0, 10), "l_shin": Vector3(30, 0, 0), "r_thigh": Vector3(14, 0, -14), "r_shin": Vector3(50, 0, 0)},
	"kneel": {"drop": Vector3(0, -.50, 0), "torso": Vector3(40, 0, 0), "head": Vector3(22, 0, 0), "l_uarm": Vector3(-30, 0, 16), "l_farm": Vector3(-20, 0, 0), "r_uarm": Vector3(-46, 0, -10), "r_farm": Vector3(-10, 0, 0), "l_thigh": Vector3(-88, 0, 8), "l_shin": Vector3(92, 0, 0), "r_thigh": Vector3(2, 0, -8), "r_shin": Vector3(96, 0, 0), "wing": Vector3(0, 0, -34)},
	"dead": {"drop": Vector3(0, -.93, 0), "lie": Vector3(-86, 0, 0), "torso": Vector3(-6, 18, 0), "head": Vector3(-20, 40, 0), "l_uarm": Vector3(-10, 0, 74), "l_farm": Vector3(-30, 0, 0), "r_uarm": Vector3(-20, 0, -48), "r_farm": Vector3(-50, 0, 0), "l_thigh": Vector3(-24, 0, 16), "l_shin": Vector3(40, 0, 0), "r_thigh": Vector3(4, 0, -20), "r_shin": Vector3(14, 0, 0), "wing": Vector3(0, 0, -20)},
	"fly": {"lie": Vector3(62, 0, 0), "torso": Vector3(-8, 0, 0), "head": Vector3(-52, 0, 0), "l_uarm": Vector3(22, 0, 26), "l_farm": Vector3(-16, 0, 0), "r_uarm": Vector3(22, 0, -26), "r_farm": Vector3(-16, 0, 0), "l_thigh": Vector3(8, 0, 6), "l_shin": Vector3(16, 0, 0), "r_thigh": Vector3(16, 0, -6), "r_shin": Vector3(10, 0, 0), "wing": Vector3(0, 0, 24)},
	"fly_punch": {"lie": Vector3(54, 0, 0), "torso": Vector3(6, 46, 0), "head": Vector3(-50, -38, 0), "r_uarm": Vector3(-150, 0, -4), "r_farm": Vector3(-6, 0, 0), "r_hand": Vector3(-8, 0, 0), "l_uarm": Vector3(48, 0, 62), "l_farm": Vector3(-78, 0, 0), "l_thigh": Vector3(-74, 0, 10), "l_shin": Vector3(104, 0, 0), "r_thigh": Vector3(22, 0, -10), "r_shin": Vector3(34, 0, 0), "wing": Vector3(0, 0, 34)},
	"hero": {"drop": Vector3(0, -.65, -.05), "hip": Vector3(8, 0, 0), "torso": Vector3(61, -10, -37), "head": Vector3(-58, 14, 20), "r_uarm": Vector3(-76, 0, -2), "r_farm": Vector3(0, 0, 0), "r_hand": Vector3(-50, 0, 0), "l_uarm": Vector3(60, 0, 44), "l_farm": Vector3(-18, 0, 0), "l_hand": Vector3(-20, 0, 0), "l_thigh": Vector3(-128, 0, 28), "l_shin": Vector3(92, 0, 0), "l_foot": Vector3(22, 0, 0), "r_thigh": Vector3(-8, 0, -30), "r_shin": Vector3(84, 0, 0), "r_foot": Vector3(44, 0, 0), "wing": Vector3(0, 0, 30)},
	"hero_in": {"drop": Vector3(0, .25, 0), "torso": Vector3(20, -10, -6), "head": Vector3(-20, 8, 0), "r_uarm": Vector3(-60, 0, -40), "r_farm": Vector3(-30, 0, 0), "l_uarm": Vector3(20, 0, 84), "l_farm": Vector3(-40, 0, 0), "l_thigh": Vector3(-70, 0, 14), "l_shin": Vector3(70, 0, 0), "r_thigh": Vector3(-10, 0, -16), "r_shin": Vector3(60, 0, 0), "wing": Vector3(0, 0, 36)},
	"hero_rise": {"drop": Vector3(0, -.30, .1), "hip": Vector3(14, 0, 0), "torso": Vector3(26, -6, -4), "head": Vector3(-30, 6, 0), "r_uarm": Vector3(-30, 0, -22), "r_farm": Vector3(-60, 0, 0), "l_uarm": Vector3(24, 0, 30), "l_farm": Vector3(-60, 0, 0), "l_thigh": Vector3(-84, 0, 14), "l_shin": Vector3(86, 0, 0), "r_thigh": Vector3(6, 0, -16), "r_shin": Vector3(70, 0, 0), "wing": Vector3(0, 0, 10)},
	"hover": {"torso": Vector3(-8, 0, 0), "head": Vector3(6, 0, 0), "l_uarm": Vector3(6, 0, 42), "l_farm": Vector3(-30, 0, 0), "r_uarm": Vector3(6, 0, -42), "r_farm": Vector3(-30, 0, 0), "l_thigh": Vector3(-14, 0, 6), "l_shin": Vector3(34, 0, 0), "r_thigh": Vector3(10, 0, -6), "r_shin": Vector3(26, 0, 0), "wing": Vector3(0, 0, 22)}}
var j := {}
var mats: Array = []
var ang := {}                  # 目前各關節角度（度），之後的補間都從這裡出發
var from := {}
var to := {}
var bt := 1.0
var bd := .001
var speed := 0.0               # > 0：用步態跑
var gait_f := 0.0
var idle_t := 0.0
var mv := {}                   # 播放中的招式
var mt := 0.0
var hold := -1.0               # 招式停在這個時刻（等 QTE）
var hold_t := 0.0
var plant := {}                # 踩定的腳：名稱 → [前掌世界座標, 起始時刻]
var tips := {}                 # 上一幀四肢末端（算噴口方向）
var tv := {}
var base_y := 0.0
static var _full := {}

## 裝甲款式（R47）：0 Type-IV（原本的薩姆）、1 重裝甲型、2 Type-V（最新型）、3 肩砲型。零件在 tools-src/rift/sam2.py，骨架與動作完全共用
const SKIN := ["s_", "sh_", "sr_", "sc_"]
const SKIN_PAL := [{}, 
	{0: Vector3(.66, .69, .72), 2: Vector3(.58, .40, .10), 5: Vector3(.46, .49, .53), 6: Vector3(1.0, .10, .05)},
	{0: Vector3(.165, .172, .20), 2: Vector3(.58, .37, .08), 3: Vector3(.065, .07, .085), 5: Vector3(.105, .11, .135), 6: Vector3(.95, .02, .03)},
	{0: Vector3(.34, .37, .41), 2: Vector3(.20, .21, .23), 3: Vector3(.085, .093, .11), 5: Vector3(.165, .185, .215), 6: Vector3(1.0, .09, .05)}]
const SKIN_K := [1.0, 1.16, 1.03, 1.06]   # 身高倍率
static func skin_mesh(part: String, k_: int) -> String:
	return str(SKIN[k_]) + part.trim_prefix("s_")
static func skin_mat(m: ShaderMaterial, k_: int) -> void:
	if k_ == 0:
		return
	var p: PackedVector3Array = m.get_shader_parameter("pal")
	for k in SKIN_PAL[k_]:
		p[k] = SKIN_PAL[k_][k]
		if k != 6:
			p[8 + k] = (SKIN_PAL[k_][k] as Vector3) * .13
	m.set_shader_parameter("pal", p)
var skin := 0
var gun: MeshInstance3D
var waist: MeshInstance3D
const GUN_STOW := Vector3(108, 0, -14)
func aim_gun(k: float) -> void:
	if gun != null:
		gun.rotation_degrees = GUN_STOW * (1.0 - smoothstep(0.0, 1.0, k))
static func make(w: RiftWorld, lod := 0, skin_ := 0) -> RiftSam:
	var s := RiftSam.new()
	s.skin = skin_
	s._build(w, lod)
	return s

func _build(w: RiftWorld, lod: int) -> void:
	var m := w.prop_mat(0.0)
	m.set_shader_parameter("fixed_i", Vector4(.05, randf(), 0, 0))
	m.set_shader_parameter("wear_k", .6)
	skin_mat(m, skin)
	mats = [m]
	var pv := Node3D.new()
	add_child(pv)
	j["root"] = pv
	var mk := func(nm: String, mesh: String, par: Node3D, at: Vector3, flip: bool) -> void:
		var n := Node3D.new()
		n.position = at
		par.add_child(n)
		if not w.models.is_empty():
			var mi := MeshInstance3D.new()
			var mn := skin_mesh(mesh, skin) if nm != "l_wing" or skin != 3 else "sc_cannon"
			mi.mesh = w.models[mn][mini(lod, w.models[mn].size() - 1)]
			if mn == "sc_cannon":   # 肩砲：平時往後收起，開火時才轉到前方
				gun = mi
				aim_gun(0.0)
			mi.material_override = m
			if nm == "torso":
				waist = mi
			if flip:
				mi.scale.x = -1.0
			n.add_child(mi)
		j[nm] = n
	mk.call("hip", "s_hip", pv, REST["hip"], false)
	mk.call("torso", "s_torso", j["hip"], REST["torso"], false)
	mk.call("head", "s_head", j["torso"], REST["head"], false)
	for q in [["l_", 1.0], ["r_", -1.0]]:
		var sx := Vector3(q[1], 1, 1)
		var f: bool = q[1] < 0
		for c in [["wing", "torso"], ["uarm", "torso"], ["farm", q[0] + "uarm"], ["hand", q[0] + "farm"], ["thigh", "hip"], ["shin", q[0] + "thigh"], ["foot", q[0] + "shin"]]:
			mk.call(q[0] + c[0], "s_" + c[0], j[c[1]], (REST[c[0]] as Vector3) * sx, f)
	to = full("idle")
	from = to
	_apply(to.duplicate(), 0.0)

func play_clip(id: int, t: float) -> Vector3:   # 直接套動作庫的一段（動作展示用），回傳骨盆的水平位置
	var d: PackedFloat32Array = core.motion_pose(id, t)
	if d.is_empty():
		return Vector3.ZERO
	(j["root"] as Node3D).transform = Transform3D(Basis(Vector3.UP, d[3]), Vector3(d[1], d[0], d[2]))
	for i in range(15):
		(j[JN[i]] as Node3D).quaternion = Quaternion(d[4 + i * 4], d[5 + i * 4], d[6 + i * 4], d[7 + i * 4])
	return Vector3(d[1], 0, d[2])
# 補齊姿勢：腳掌自動放平或下壓；踩地的姿勢把骨盆高度調到腳底剛好貼地
const AIR := ["steal", "steal_hand", "steal_two", "fly", "fly_punch", "hover", "dead", "dead_side", "dead_kneel", "reload", "help", "slam_up", "chamber", "flykick", "rider", "rush", "sidekick", "knee", "axe_up", "tuck", "stomp", "flip_kick", "hammer_up", "kick_wind", "kick", "upper"]
static func full(p: String) -> Dictionary:
	if _full.has(p):
		return _full[p]
	var o := {}
	for n in JN:
		o[n] = (POSE[p] as Dictionary).get(n, Vector3.ZERO)
	for s in ["l_", "r_"]:
		if not (POSE[p] as Dictionary).has(s + "foot"):
			var x: float = -((o[s + "thigh"] as Vector3).x + (o[s + "shin"] as Vector3).x)
			o[s + "foot"] = Vector3(clampf(x, -36, 50) if not p in AIR else 34.0, 0, 0)
	if not p in AIR:
		var lo := 9.0
		var hb := _e(o["hip"])
		for s in [["l_", 1.0], ["r_", -1.0]]:
			var a := hb * (Vector3(.12 * s[1], -.03, 0) + _e(o[s[0] + "thigh"]) * (Vector3(0, -.4, 0) + _e(o[s[0] + "shin"]) * (Vector3(0, -.585, 0))))
			var fb := hb * _e(o[s[0] + "thigh"]) * _e(o[s[0] + "shin"]) * _e(o[s[0] + "foot"])
			for q in [Vector3(0, -.105, .13), Vector3(0, -.105, -.06)]:
				lo = minf(lo, 1.12 + (a + fb * q).y)
		o["drop"] = Vector3((o["drop"] as Vector3).x, -lo, (o["drop"] as Vector3).z)
	_full[p] = o
	return o
static func _e(d: Vector3) -> Basis:
	return Basis.from_euler(d * (PI / 180.0))

var qb := false                # 正從真人動作的姿勢融合回來
func pose(p: String, dur := .18) -> void:
	var mv_clip: bool = mv.has("clip") or mv.has("lib")
	mv = {}
	from = ang.duplicate() if not ang.is_empty() else full(p)
	to = full(p)
	qb = qb and bt < 1.0 or mv_clip
	bd = maxf(dur, .001)
	bt = 1.0 if dur <= .001 else 0.0
	plant.clear()
	if bt >= 1.0:
		_apply(to.duplicate(), 0.0)

# ───────────── 招式時間軸：保形三次插值（不過衝），子關節依 LAG 延後，形成由骨盆到拳頭的鞭打 ─────────────
var e0 := 0.0                   # 從片段的第幾秒切入（連段銜接用）
var bl := .11                   # 和前一個姿勢融合幾秒
func play(m: Dictionary, entry := 0.0, blend := .11) -> void:
	mv = m
	mt = entry
	e0 = entry
	bl = blend
	hold = maxf(float(m.get("w", -1.0)), entry + .001)
	hold_t = 0.0
	from = ang.duplicate()
	if qb and m.has("k"):   # 前一招是真人動作、這一招是手排的：角度換成最接近的寫法
		_near_all(from, full(m["k"][0][1]))
	qb = false
	plant.clear()
func release() -> void:
	hold = -1.0
func playing() -> bool:
	return not mv.is_empty() and mt < float(mv["end"])

static func _curve(k: Array, t: float) -> Vector3:   # k：[[時刻, Vector3], …]
	var n := k.size()
	if t <= float(k[0][0]):
		return k[0][1]
	if t >= float(k[n - 1][0]):
		return k[n - 1][1]
	var i := 0
	while float(k[i + 1][0]) < t:
		i += 1
	var h := float(k[i + 1][0]) - float(k[i][0])
	var u := (t - float(k[i][0])) / h
	var a: Vector3 = k[i][1]
	var b: Vector3 = k[i + 1][1]
	var d := (b - a) / h
	var m0 := _slope(k, i, d)
	var m1 := _slope(k, i + 1, d)
	var u2 := u * u
	var u3 := u2 * u
	return a * (2 * u3 - 3 * u2 + 1) + m0 * (h * (u3 - 2 * u2 + u)) + b * (3 * u2 - 2 * u3) + m1 * (h * (u3 - u2))
static func _slope(k: Array, i: int, _d: Vector3) -> Vector3:   # Fritsch–Carlson：反向就歸零
	if i == 0 or i == k.size() - 1:
		return Vector3.ZERO
	var h0 := float(k[i][0]) - float(k[i - 1][0])
	var h1 := float(k[i + 1][0]) - float(k[i][0])
	var a := ((k[i][1] as Vector3) - (k[i - 1][1] as Vector3)) / h0
	var b := ((k[i + 1][1] as Vector3) - (k[i][1] as Vector3)) / h1
	var o := Vector3.ZERO
	for c in range(3):
		if a[c] * b[c] > 0.0:
			var w1 := 2 * h1 + h0
			var w2 := h1 + 2 * h0
			o[c] = (w1 + w2) / (w1 / a[c] + w2 / b[c])
	return o

static func _lag(n: String) -> float:
	return float(LAG.get(n.trim_prefix("l_").trim_prefix("r_"), 0.0))

static func _near(e: Vector3, r: Vector3) -> Vector3:   # 同一個旋轉有兩種角度寫法，取離 r 最近的，銜接時才不會亂甩
	var a := _wrap(e - r)
	var b := _wrap(Vector3(180.0 - e.x, e.y + 180.0, e.z + 180.0) - r)
	return r + (a if a.length_squared() <= b.length_squared() else b)
static func _near_all(o: Dictionary, r: Dictionary) -> void:
	for n in o:
		if not n in ["drop", "wing", "lie", "turn"]:
			o[n] = _near(o[n], r.get(n, Vector3.ZERO))
	var l: Vector3 = r.get("lie", Vector3.ZERO)
	var v := _near(Vector3(o["lie"].x, o["turn"].y, o["lie"].z), Vector3(l.x, (r.get("turn", Vector3.ZERO) as Vector3).y, l.z))
	o["lie"] = Vector3(v.x, 0, v.z)
	o["turn"] = Vector3(0, v.y, 0)
static func _mix(a: Dictionary, b: Dictionary, w: float) -> Dictionary:   # 兩個姿勢用四元數融合（真人動作的角度範圍大，直接內插角度會亂甩）
	var o := {"wing": (a.get("wing", Vector3.ZERO) as Vector3).lerp(b["wing"], w), "drop": (a.get("drop", Vector3.ZERO) as Vector3).lerp(b["drop"], w)}
	for n in b:
		if not n in ["drop", "wing", "lie", "turn"]:
			o[n] = _e(a.get(n, Vector3.ZERO)).get_rotation_quaternion().slerp(_e(b[n]).get_rotation_quaternion(), w).get_euler() * (180.0 / PI)
	var q: Array = []
	for p in [a, b]:
		q.append(_e(Vector3((p["lie"] as Vector3).x, (p["turn"] as Vector3).y, (p["lie"] as Vector3).z)).get_rotation_quaternion())
	var v := (q[0] as Quaternion).slerp(q[1], w).get_euler() * (180.0 / PI)
	o["lie"] = Vector3(v.x, 0, v.z)
	o["turn"] = Vector3(0, v.y, 0)
	return o
func _clip(t: float) -> Dictionary:   # 真人武術片段：取樣、鏡像、和前一個姿勢銜接
	if not mv.has("_c"):
		mv = mv.duplicate()
		mv["_c"] = {"_r": (mv["root"] as Array).map(func(q: Array) -> Array: return [q[0], Vector3(q[1], q[2], q[3])])}
	var C: Array = mv["clip"]
	var x := clampf(t * 60.0, 0.0, float(C[1]) - 1.001)
	var a := (int(C[0]) + int(x)) * 128
	var u := x - int(x)
	var mir: bool = mv.has("mir")
	var D := RiftMoves.clip
	var o := {"wing": Vector3(0, 0, 14), "drop": Vector3(0, lerpf(D.decode_s16(a), D.decode_s16(a + 128), u) * .001, 0)}
	for i in range(15):
		var k := a + 8 + i * 8
		var q := Quaternion(D.decode_s16(k), D.decode_s16(k + 2), D.decode_s16(k + 4), D.decode_s16(k + 6)).normalized()
		k += 128
		q = q.slerp(Quaternion(D.decode_s16(k), D.decode_s16(k + 2), D.decode_s16(k + 4), D.decode_s16(k + 6)).normalized(), u)
		var n: String = JN[i]
		if mir:
			q = Quaternion(q.x, -q.y, -q.z, q.w)
			n = RiftMoves.flip(n)
		var e := q.get_euler() * (180.0 / PI)
		if i == 0:   # 骨盆的朝向走「旋身、翻滾」，才會繞著骨盆轉
			o["hip"] = Vector3.ZERO
			o["turn"] = Vector3(0, e.y, 0)
			o["lie"] = Vector3(e.x, 0, e.z)
		else:
			o[n] = e
	if verve > 0.0:
		_verve(o, t)
	var w := smoothstep(0.0, bl, t - e0)
	return o if w >= 1.0 else _mix(from, o, w)

# 上半身的勁（R97，使用者：腰部以上太直太僵）：動捕片段的軀幹動得保守，這裡依命中時刻疊一層——蓄勢先反向擰、命中時腰胸肩甩出去、踢腿時上身往反方向倒、沒出招的手拉回或甩開、頭盯著目標
# [命中扭轉, 側傾（遠離出腿側）, 前後傾（正＝往前）, 蓄勢反擰, 蓄勢沉身]，單位度
const VERVE := {"k_mawashi": [22, 24, -10, 28, 12], "k_mae": [21, 8, -20, 24, 12], "k_yoko": [11, 18, -6, 24, 12], "k_bassai": [25, 18, -14, 20, 12], "k_high": [26, 14, -20, 24, 10], "k_low": [30, 16, 8, 24, 14], "k_punt": [15, 6, -22, 16, 16], "k_punt2": [24, 6, -22, 20, 16], "k_fly": [21, 16, -18, 20, 16], "k_crescent": [21, 16, -10, 9, 10], "k_crescent2": [24, 16, -10, 11, 10], "k_butterfly": [6, 0, 0, 6, 4], "k_butterfly2": [6, 0, 0, 6, 4], "k_flash": [0, 0, -8, 0, 14], "k_kicks": [20, 16, -12, 20, 8], "k_combo": [25, 10, -14, 18, 8], "k_cross": [14, -8, 4, 27, 6], "k_lunge": [17, -6, 6, 32, 10], "k_hook": [30, -12, 4, 34, 8], "k_oiduki": [28, -6, 8, 22, 8], "k_onetwo": [24, -6, 8, 22, 6], "k_shuto": [-31, -6, 6, -18, 6], "k_smash": [0, 0, -6, 0, -36]}
const SPIN := ["k_crescent", "k_crescent2", "k_butterfly", "k_butterfly2", "k_flash", "k_fly"]
var verve := 1.0
var vw := .12                   # 反擰窗口（片段秒）：播放快時由 RiftDuel 加長，畫面上才看得到
# 支撐腳踩定的時段（60 fps 幀號，未鏡像）；由動捕量出
const STAND := {"k_mawashi": {"l_": [[0, 12], [17, 38]]}, "k_mae": {"l_": [[0, 35]]}, "k_bassai": {"l_": [[0, 37]]}, "k_yoko": {"l_": [[17, 35]]}, "k_low": {"l_": [[2, 32]]}, "k_punt": {"l_": [[10, 20]]}, "k_punt2": {"l_": [[10, 34]]}, "k_cross": {"l_": [[8, 30]]}, "k_hook": {"l_": [[4, 33]]}, "k_oiduki": {"l_": [[15, 36]]}, "k_high": {"r_": [[0, 36]]}, "k_shuto": {"r_": [[0, 26]]}, "k_smash": {"l_": [[0, 37]], "r_": [[0, 37]]}}
func stands(s: String, hf: float) -> bool:   # 這隻腳現在該不該釘住
	var nm := str(mv.get("name", ""))
	if not STAND.has(nm):
		return hf < .15
	var D: Dictionary = STAND[nm]
	var s0 := RiftMoves.flip(s) if mv.has("mir") else s
	if not D.has(s0):
		return hf < .12
	for q in D[s0]:
		if mt * 60.0 >= float(q[0]) and mt * 60.0 <= float(q[1]):
			return true
	return false
# 滑步靠近＝真的踏一步：支撐腳抬起、跨到預定點；另一腳先留在原地再跟上
var gl_u := 1.0
var gl_rem := Vector3.ZERO
var gl_s := {}
func glide() -> void:
	gl_u = 0.0
	gl_s = {"l_": (j["l_foot"] as Node3D).global_position, "r_": (j["r_foot"] as Node3D).global_position}
	lock_p.clear()
	lock_o.clear()
static func _ax(d: Vector3) -> Quaternion:   # 依序：側傾、前後傾，最外層是扭轉（都在骨盆座標）
	return Quaternion(Vector3.UP, deg_to_rad(d.y)) * Quaternion(Vector3(0, 0, 1), deg_to_rad(d.z)) * Quaternion(Vector3.RIGHT, deg_to_rad(d.x))
func _verve(o: Dictionary, t: float) -> void:
	var V: Array = VERVE.get(str(mv.get("name", "")), [22, 10, -4, 18, 8])
	var H: Array = mv["hit"]
	var tw := Vector3.ZERO      # 胸的附加角（x 前後、y 扭、z 側）
	var arm := {"l_": Vector3.ZERO, "r_": Vector3.ZERO}   # x＝往後甩、y＝往外張、z＝護臉
	for i in range(H.size()):
		var h := float(H[i][0])
		var a := 0.0 if i == 0 else float(H[i - 1][0]) + .03
		var c := maxf(a + .02, h - vw)
		var wd := smoothstep(a, c, t) * (1.0 - smoothstep(c, h - .01, t))
		var sk := smoothstep(maxf(a, h - .10), h, t) * (1.0 + .12 * smoothstep(h, h + .05, t)) * (1.0 - smoothstep(h + .07, h + .30, t))
		if i < H.size() - 1:   # 下一擊開始蓄勢：前一擊的餘勢馬上讓開，不然兩下會互相抵消
			var h2 := float(H[i + 1][0])
			sk *= 1.0 - smoothstep(maxf(h + .01, h2 - .11), maxf(h + .04, h2 - .05), t)
		var nm: String = H[i][1]
		var sd := 1.0 if nm.begins_with("l_") else -1.0
		var ot := "r_" if sd > 0.0 else "l_"
		var me := "l_" if sd > 0.0 else "r_"
		if nm.ends_with("farm"):   # 拳：出拳側的肩往前送，另一手收到腰際
			tw += Vector3(float(V[2]) * sk + float(V[4]) * wd, -sd * (float(V[0]) * sk - float(V[3]) * wd), sd * float(V[1]) * sk)
			arm[ot] += Vector3(34.0 * sk, 10.0 * sk, .35 * wd)
			arm[me] += Vector3(26.0 * wd, 12.0 * wd, 0)
		else:   # 腿：上身往反方向倒、胸和髖反著擰，同側手往後甩開，另一手護臉
			tw += Vector3(float(V[2]) * sk + float(V[4]) * wd, sd * (float(V[0]) * sk - float(V[3]) * wd), sd * float(V[1]) * sk)
			arm[me] += Vector3(42.0 * sk - 16.0 * wd, 30.0 * sk, 0)
			arm[ot] += Vector3(0, 8.0 * sk, .65 * sk + .45 * wd)
	tw *= verve
	o["drop"] = (o["drop"] as Vector3) - Vector3(0, minf(.10, tw.length() * .0032), 0)   # 重心壓低：支撐腿由 feet() 自動彎
	var q := _ax(tw)
	var T0 := _e(o["torso"]).get_rotation_quaternion()
	var T1 := q * T0
	var x0 := T1 * Vector3.RIGHT   # 肩髖差封頂 48 度：動捕招不走關節上限，這裡自己擋
	var a_ := atan2(-x0.z, x0.x)
	var mx := deg_to_rad(48.0)
	if absf(a_) > mx:
		T1 = Quaternion(Vector3.UP, (signf(a_) * mx - a_)) * T1
	o["torso"] = T1.get_euler() * (180.0 / PI)
	# 頭：直接瞄準對手（移動方向的正前方、略低），不跟著胸轉；旋身招等打中後才甩回來
	var near_ := 0.0
	for h_ in H:
		near_ = maxf(near_, smoothstep(float(h_[0]) + .01, float(h_[0]) + .17, t))
	var hw := (near_ if str(mv.get("name", "")) in SPIN else 1.0) * .85 * verve
	var B := _e(Vector3((o["lie"] as Vector3).x, (o["turn"] as Vector3).y, (o["lie"] as Vector3).z)).get_rotation_quaternion() * T1
	var want := B.inverse() * Quaternion(Vector3.RIGHT, .12)
	var an := want.get_angle()
	if an > PI:
		an = TAU - an
	if mv.get("name", "") in ["k_butterfly", "k_butterfly2", "k_flash"]:   # 整個人翻轉的招：頭跟著身體
		hw *= .3
	hw *= 1.0 - smoothstep(1.3, 2.3, an)   # 背對時放掉瞄準，頭跟著身體轉過去，不會從左邊瞬間翻到右邊
	if an > 1.15:   # 脖子最多轉 66 度
		want = Quaternion.IDENTITY.slerp(want, 1.15 / an)
	o["head"] = _e(o["head"]).get_rotation_quaternion().slerp(want, hw).get_euler() * (180.0 / PI)
	for s in ["l_", "r_"]:
		var v: Vector3 = arm[s] * verve * (.4 if mv.get("name", "") in ["k_butterfly", "k_butterfly2"] else 1.0)   # 蝶旋兩腳只隔四幀，手臂來不及大甩
		var x := 1.0 if s == "l_" else -1.0
		var u := Quaternion(Vector3.RIGHT, deg_to_rad(v.x)) * Quaternion(Vector3(0, 0, 1), deg_to_rad(x * v.y)) * _e(o[s + "uarm"]).get_rotation_quaternion()
		var f := _e(o[s + "farm"]).get_rotation_quaternion()
		if v.z > .01:
			u = u.slerp(_e(Vector3(-46, 0, x * 16)).get_rotation_quaternion(), minf(.8, v.z))
			f = f.slerp(_e(Vector3(-118, 0, 0)).get_rotation_quaternion(), minf(.8, v.z))
		o[s + "uarm"] = u.get_euler() * (180.0 / PI)
		o[s + "farm"] = f.get_euler() * (180.0 / PI)

func lib(id: int, a: float, b: float, blend := .16) -> void:   # 播動作庫（Ajian）的一段，從目前姿勢融合進去；位移由呼叫端處理
	mv = {"lib": id, "end": b, "root": [[0.0, 0, 0, 0]], "jet": [], "out": "guard"}
	mt = a
	e0 = a
	bl = blend
	hold = -1.0
	from = ang.duplicate()
	plant.clear()
func _lib(t: float) -> Dictionary:
	var d: PackedFloat32Array = core.motion_pose(int(mv["lib"]), t)
	var o := {"wing": Vector3(0, 0, 14), "drop": Vector3(0, d[0], 0)}
	if not mv.has("_y"):
		mv["_y"] = d[3]
	for i in range(15):
		var e := Quaternion(d[4 + i * 4], d[5 + i * 4], d[6 + i * 4], d[7 + i * 4]).normalized().get_euler() * (180.0 / PI)
		if i == 0:
			o["hip"] = Vector3.ZERO
			o["turn"] = Vector3(0, e.y + rad_to_deg(d[3] - float(mv["_y"])), 0)
			o["lie"] = Vector3(e.x, 0, e.z)
		else:
			o[JN[i]] = e
	var w := smoothstep(0.0, bl, t - e0)
	return o if w >= 1.0 else _mix(from, o, w)
func clip_turn(m: Dictionary, t: float) -> float:   # 這一招在 t 秒時身體朝向幾度
	if not m.has("clip"):
		return 0.0
	var a := (int(m["clip"][0]) + clampi(int(t * 60.0), 0, int(m["clip"][1]) - 1)) * 128 + 8
	var D := RiftMoves.clip
	var q := Quaternion(D.decode_s16(a), D.decode_s16(a + 2), D.decode_s16(a + 4), D.decode_s16(a + 6)).normalized()
	if m.has("mir"):
		q = Quaternion(q.x, -q.y, -q.z, q.w)
	return rad_to_deg(q.get_euler().y)
func _sample(t: float) -> Dictionary:
	if mv.has("lib"):
		return _lib(t)
	if mv.has("clip"):
		return _clip(t)
	if not mv.has("_c") or int(mv["_f"]) != from.hash():   # 每個關節一條曲線；第一格＝目前姿勢
		var c := {}
		for n in JN:
			var k: Array = [[0.0, from.get(n, Vector3.ZERO)]]
			for q in mv["k"]:
				if float(q[0]) > .001:
					k.append([float(q[0]), _flip(full(q[1]), n) if mv.has("mir") else full(q[1])[n]])
			if n == "turn" and mv.has("turn"):
				k = [[0.0, _wrap(from.get(n, Vector3.ZERO))]] + (mv["turn"] as Array).map(func(q: Array) -> Array: return [q[0], Vector3(0, q[1], 0)])
			if n == "lie" and mv.has("lie"):
				k = [[0.0, _wrap(from.get(n, Vector3.ZERO))]] + (mv["lie"] as Array).map(func(q: Array) -> Array: return [q[0], Vector3(q[1], 0, q[2])])
			if n == "drop" and mv.has("up"):
				for q in k:
					q[1] = Vector3((q[1] as Vector3).x, (q[1] as Vector3).y, 0)
			c[n] = k
		c["_r"] = [[0.0, Vector3(float(mv.get("r0", -.3)), 0, 0)]] + (mv["root"] as Array).map(func(q: Array) -> Array: return [q[0], Vector3(q[1], q[2], q[3])])
		mv = mv.duplicate()
		mv["_c"] = c
		mv["_f"] = from.hash()
	var o := {}
	var c2: Dictionary = mv["_c"]
	for n in JN:
		o[n] = _curve(c2[n], maxf(0.0, t - _lag(n)))
	return o
static func _flip(p: Dictionary, n: String) -> Vector3:   # 鏡像姿勢的某個關節
	var v: Vector3 = p[RiftMoves.flip(n)]
	return Vector3(-v.x, v.y, v.z) if n == "drop" else (v if n == "wing" else Vector3(v.x, -v.y, -v.z))
static func _wrap(v: Vector3) -> Vector3:
	return Vector3(wrapf(v.x, -180, 180), wrapf(v.y, -180, 180), wrapf(v.z, -180, 180))
func root_at() -> Vector3:   # 招式的位移：x＝前進、y＝側移、z＝離地
	if mv.has("lib"):
		return Vector3.ZERO
	return _curve(mv["_c"]["_r"], mt) if mv.has("_c") else Vector3.ZERO

func step(dt: float) -> void:
	idle_t += dt
	var P := {}
	if not mv.is_empty():
		var n := mt + dt
		if hold >= 0.0 and n > hold:   # 蓄勢：停在預備姿勢，推進器怠速抖動
			n = hold
			hold_t += dt
		mt = n
		P = _sample(mt)
		if hold >= 0.0 and hold_t > 0.0:
			var a := minf(1.0, hold_t * 6.0)
			P["torso"] += Vector3(sin(idle_t * 5.0) * 1.0, sin(idle_t * 3.1) * 1.4, 0) * a
			for q in ["l_farm", "r_farm", "l_hand", "r_hand"]:
				P[q] += Vector3(sin(idle_t * 47.0 + q.hash() % 7) * .8, 0, 0) * a
		if mt >= float(mv["end"]) and hold < 0.0:
			from = ang.duplicate()
			from["lie"] = _wrap(from["lie"])
			from["turn"] = _wrap(from["turn"])
			to = full(str(mv.get("out", "guard")))
			qb = mv.has("clip") or mv.has("lib")
			bt = 0.0
			bd = .22
			mv = {}
	else:
		bt = minf(1.0, bt + dt / bd)
		var k := bt * bt * (3.0 - 2.0 * bt)
		if qb and k < 1.0:
			P = _mix(from, to, k)
		else:
			qb = false
			for n in JN:
				P[n] = (from.get(n, Vector3.ZERO) as Vector3).lerp(to[n], k)
		P["torso"] += Vector3(sin(idle_t * 1.8) * 1.1, 0, 0)
		if speed > .05 and core != null:
			var g: PackedFloat32Array = core.loco(maxf(speed, .6), gait_f)
			gait_f = fposmod(gait_f + dt * speed / g[57 + 4], 1.0)
			var w := clampf(speed / 1.2, 0, 1)
			for i in range(JN.size()):
				P[JN[i]] = (P[JN[i]] as Vector3).lerp(Vector3(g[i * 3], g[i * 3 + 1], g[i * 3 + 2]), w)
	_apply(P, dt)

const SPR := ["torso", "head", "wing", "l_uarm", "r_uarm", "l_farm", "r_farm", "l_hand", "r_hand"]
var spx := {}
var spv := {}
func _spring(P: Dictionary, dt: float) -> void:   # 慣性：關節不會瞬間停住，會略微過衝再回來；越末端越軟
	if dt <= 0.0 or not spring:
		return
	for n in SPR:
		var t_: Vector3 = P[n]
		if not spx.has(n) or (spx[n] as Vector3).distance_to(t_) > 170.0:
			spx[n] = t_
			spv[n] = Vector3.ZERO
			continue
		var w := 62.0 if n == "torso" else (40.0 if n in ["head", "wing"] else (70.0 if n.ends_with("uarm") else 58.0))
		var x: Vector3 = spx[n]
		var v: Vector3 = spv[n]
		for k in 2:
			v += ((t_ - x) * w * w - v * 2.0 * .58 * w) * dt * .5
			x += v * dt * .5
		spx[n] = x
		spv[n] = v
		P[n] = x
var spring := true
func _apply(P: Dictionary, dt: float) -> void:
	var free: bool = mv.has("clip") or mv.has("lib") or qb   # 真人動作：不套彈簧、不夾角度
	if free:
		spx.clear()
	else:
		_spring(P, minf(dt, .02))
	for n in JN:
		if n in ["drop", "lie", "turn", "wing"]:
			continue
		if free:
			(j[n] as Node3D).rotation_degrees = P[n]
			continue
		var l: Array = LIMIT[(n as String).trim_prefix("l_").trim_prefix("r_")]
		var a: Vector3 = l[0]
		var b: Vector3 = l[1]
		var v: Vector3 = P[n]
		if (n as String).begins_with("r_"):   # 右側的外展是 −z
			v = Vector3(clampf(v.x, a.x, b.x), clampf(v.y, -b.y, -a.y), clampf(v.z, -b.z, -a.z))
		else:
			v = v.clamp(a, b)
		P[n] = v
		(j[n] as Node3D).rotation_degrees = v
	var w: Vector3 = P["wing"]
	(j["l_wing"] as Node3D).rotation_degrees = w
	(j["r_wing"] as Node3D).rotation_degrees = Vector3(w.x, 0, -w.z)
	var r := j["root"] as Node3D
	var piv := Vector3(0, 1.12, 0)   # 翻滾、旋身繞著骨盆轉
	var b2 := Basis.from_euler(Vector3((P["lie"] as Vector3).x, (P["turn"] as Vector3).y, (P["lie"] as Vector3).z) * (PI / 180.0))
	var flat := absf((P["lie"] as Vector3).x) < .5 and absf((P["lie"] as Vector3).z) < .5
	r.transform = Transform3D(b2, (P["drop"] as Vector3) + (Vector3.ZERO if flat else piv - b2 * piv))
	ang = P
	if waist != null:   # 腰分段彎：腰帶跟骨盆、胸甲跟胸，中間漸變（著色器依高度分配）
		var wq := (j["torso"] as Node3D).quaternion.inverse()
		waist.set_instance_shader_parameter("waist", Vector4(wq.x, wq.y, wq.z, wq.w))
	_plant()
	if terrain:
		feet(dt)
	if dt > 0.0:
		for n in ["l_farm", "r_farm", "l_shin", "r_shin"]:
			var q := tip(n)
			tv[n] = (q - (tips.get(n, q) as Vector3)) / dt
			tips[n] = q

# 配合地形（R42，和 rift.hpp 的 feet_ 同一套）：骨盆下沉、兩腳各自踩到坡面、腳掌貼坡；騰空時只保證腳不插進地裡
var terrain := false           # 站在戰場上的才開（替身、展示頁不開）
var sink := 0.0
var lock_on := false
var lock_p := {}
var lock_o := {}
func feet(dt: float) -> void:
	if core == null:
		return
	var o := global_position
	var g0: float = core.ground(o.x, o.z)
	var air := o.y - g0 > .30
	var need := 0.0
	var T := {}
	for s in ["l_", "r_"]:
		var f := j[s + "foot"] as Node3D
		var A := f.global_position
		var gy: float = core.ground(A.x, A.z)
		var n := Vector3(core.ground(A.x - .5, A.z) - core.ground(A.x + .5, A.z), 1.0, core.ground(A.x, A.z - .5) - core.ground(A.x, A.z + .5)).normalized()
		var hf := maxf(.10, A.y - o.y)
		# 出招時著地的腳釘在原地，離地才放開（換腳只在騰空時）；滑步靠近的那一小段不釘
		var lo: Vector3 = lock_o.get(s, Vector3.ZERO)
		if gl_u < 1.0 and gl_s.has(s) and not air:
			var S0: Vector3 = gl_s[s]
			if stands(s, hf):
				var k := smoothstep(.05, .80, gl_u)
				A = Vector3(lerpf(S0.x, A.x + gl_rem.x, k), A.y, lerpf(S0.z, A.z + gl_rem.z, k))
				hf += sin(PI * k) * .11
			else:
				var k := smoothstep(.0, .55, gl_u)
				A = Vector3(lerpf(S0.x, A.x, k), A.y, lerpf(S0.z, A.z, k))
		if lock_on and not air and stands(s, hf) and dt > 0.0:
			if not lock_p.has(s):
				lock_p[s] = A + lo
			lo = ((lock_p[s] as Vector3) - A) * Vector3(1, 0, 1)
			if lo.length() > .32:
				lo = lo.limit_length(.32)
				lock_p[s] = A + lo
		elif dt > 0.0:
			lock_p.erase(s)
			lo *= exp(-dt * 15.0)
		lock_o[s] = lo
		A += lo
		gy = core.ground(A.x, A.z)
		var cw := 1.0 - smoothstep(.16, .40, hf if not air else A.y - gy)
		var y := maxf(A.y, gy + .10) if air else gy + (o.y - g0) + hf + .105 * (1.0 / n.y - 1.0) * cw
		var d := Vector3(A.x, y, A.z) - (j[s + "thigh"] as Node3D).global_position
		if not air and cw > .3:
			need = minf(need, d.y + sqrt(maxf(.01, .945 - d.x * d.x - d.z * d.z)))
		T[s] = [Vector3(A.x, y, A.z), n, cw]
	var gn := Vector2(core.ground(o.x + 1, o.z) - core.ground(o.x - 1, o.z), core.ground(o.x, o.z + 1) - core.ground(o.x, o.z - 1)).length() * .5
	need = maxf(-.6, need - (0.0 if air else .15 * smoothstep(.15, .85, gn)))   # 坡越陡膝蓋越彎
	sink = lerpf(sink, need, minf(1.0, dt * 16.0)) if dt > 0.0 and not air else (0.0 if air else sink)
	(j["root"] as Node3D).global_position.y += sink
	for s in T:
		var f := j[s + "foot"] as Node3D
		var c := Vector3.UP.cross(T[s][1])
		if c.length() > .001:
			f.global_basis = Basis(c.normalized(), asin(minf(1.0, c.length())) * (.3 + .7 * float(T[s][2]))) * f.global_basis
		_leg_ik(s, (T[s][0] as Vector3) + f.global_basis * Vector3(0, -.105, .13))

func ball(s: String) -> Vector3:
	return (j[s + "foot"] as Node3D).global_transform * Vector3(0, -.105, .13)
# 腳掌踩定：招式表寫明哪段時間哪隻腳不准滑，骨盆再怎麼動都用 IK 把腳留在原地
func _plant() -> void:
	if mv.is_empty() or not mv.has("plant"):
		plant.clear()
		return
	for q in mv["plant"]:
		var s: String = q[0]
		if mt < float(q[1]) or mt > float(q[2]):
			plant.erase(s)
			continue
		if not plant.has(s):
			var b := ball(s)
			b.y = global_position.y
			plant[s] = [b, mt]
		var k := smoothstep(0.0, .05, mt - float(plant[s][1])) if float(q[1]) > 0.0 else 1.0
		k *= 1.0 - smoothstep(float(q[2]) - .06, float(q[2]), mt)
		_leg_ik(s, ball(s).lerp(plant[s][0], k))
func _leg_ik(s: String, b: Vector3) -> void:
	var hp := j["hip"] as Node3D
	var th := j[s + "thigh"] as Node3D
	var sh := j[s + "shin"] as Node3D
	var ft := j[s + "foot"] as Node3D
	var fb := ft.global_transform.basis
	var d := hp.global_transform.basis.inverse() * (b - fb * Vector3(0, -.105, .13) - th.global_position)
	var L := clampf(d.length(), .25, .983)
	var kn := PI - acos(clampf((.16 + .342225 - L * L) / (2 * .4 * .585), -1, 1))
	var wy := -(.4 + .585 * cos(kn))
	var wz := -.585 * sin(kn)
	var z := asin(clampf(d.x / -wy, -.95, .95))
	th.rotation = Vector3(wrapf(atan2(d.z, d.y) - atan2(wz, wy * cos(z)), -PI, PI), 0, z)
	sh.rotation = Vector3(kn, 0, 0)
	ft.rotation = (sh.global_transform.basis.inverse() * fb).get_euler()

func tip(n: String) -> Vector3:   # 拳頭／腳跟的世界座標
	var o := Vector3(0, -.33, .0) if n.ends_with("farm") else Vector3(0, -.64, .02) if n.ends_with("shin") else Vector3.ZERO
	return (j[n] as Node3D).global_transform * o
func nozzle(n: String) -> Vector3:   # 噴口：手肘後、小腿後、背、肩
	match n:
		"back":
			return (j["torso"] as Node3D).global_transform * Vector3(0, .30, -.18)
		"l_wing", "r_wing":
			return (j[n] as Node3D).global_transform * Vector3(0, .02, -.10)
	var o := Vector3(.0, .06, -.05) if n.ends_with("farm") else Vector3(0, -.14, -.10)
	return (j[n] as Node3D).global_transform * o

func set_sil(k: float) -> void:   # 剪影：身體壓黑、只留一圈金邊
	for m in mats:
		m.set_shader_parameter("sil", k)
func set_power(over: float, glow := 0.0) -> void:
	for m in mats:
		m.set_shader_parameter("overdrive", over)
		m.set_shader_parameter("glow_k", 3.2 + glow)
func set_burnt(k: float) -> void:
	for m in mats:
		m.set_shader_parameter("fixed_i", Vector4(k, .4, 0, 0))

# ───────────── 最終形態：銀紫裝甲、金冠、火焰披風、雙手水晶劍 ─────────────
const FINAL_PAL := {0: Vector3(.36, .37, .47), 3: Vector3(.13, .135, .17), 5: Vector3(.24, .25, .32), 2: Vector3(.62, .38, .09)}
var capes: Array = []
var fin := false
func final_form(w: RiftWorld) -> void:
	if fin:
		return
	fin = true
	var m: ShaderMaterial = mats[0]
	var p: PackedVector3Array = m.get_shader_parameter("pal")
	for k in FINAL_PAL:
		p[k] = FINAL_PAL[k]
	m.set_shader_parameter("pal", p)
	var cm := ShaderMaterial.new()
	cm.shader = load("res://shaders/rift_cape.gdshader")
	capes.append(cm)
	for q in [["head", "s_crown", m, false], ["head", "tail", cm, false], ["l_wing", "cape", cm, false], ["r_wing", "cape", cm, true], ["l_hand", "blade_sword", m, false], ["r_hand", "blade_sword", m, true]]:
		var mi := MeshInstance3D.new()
		mi.mesh = w.models[q[1]][0]
		mi.material_override = q[2]
		if q[3]:
			mi.scale.x = -1
		if q[1] == "blade_sword":
			mi.scale = Vector3.ONE
			mi.position = Vector3(0, -.105, .01)
			mi.rotation_degrees = Vector3(12, 0, 0)
		if q[1] == "cape":
			mi.position = Vector3(0, .04, -.05)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(j[q[0]] as Node3D).add_child(mi)
func blow(v: Vector3) -> void:
	for c in capes:
		(c as ShaderMaterial).set_shader_parameter("wind", v)
