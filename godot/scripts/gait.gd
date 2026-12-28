class_name Gait
extends RefCounted
## 第一人稱走路與跑步的步態（build 87，與網頁 v3/legacy/sw-gait.js 同公式，要一起改；對照測試 tools/gait_parity.gd）
## 一個週期＝左右各一步。腳、骨盆、軀幹、手臂、鏡頭起伏、腳步聲共用同一個相位 ph。
## 腳著地後釘在世界座標不動；膝蓋由踝與髖反推；手臂肩→肘→腕依序延遲，與同側腿反相。
## 座標：x 左、y 上、z 前（偏航 0 時）；偏航 a 的前方＝(sin a, cos a)，左方＝(cos a, -sin a)。

const HIP := .92
const THIGH := .42
const SHIN := .42
const ANK := .08
const HIPX := .095
const PZ := -.10
const BALL := .13
const HEEL := .07
const ARM_U := .31
const ARM_F := .27
const LIM_EL := [.09, 2.27]
const LIM_SH := [-.87, 1.05]
const LIM_WR := .35

class Foot:
	var g := 1.0
	var x := 0.0
	var z := 0.0
	var h := 0.0
	var pitch := 0.0
	var yaw := 0.0
	var down := true
	var s := 0.0
	var f0 := 0.0
	var fx := 0.0
	var fz := 0.0
	var fy := 0.0
	var fp := 0.0
	var lift := 0.0
	var knee := 0.0
	var gap := 0.0
	var toe := 0.0
	var a := Vector3.ZERO     # 踝
	var k := Vector3.ZERO     # 膝
	var hip := Vector3.ZERO

class Arm:
	var sh := 0.0
	var el := .3
	var wr := 0.0
	var out := .1
	var inn := .06
	var run := 0.0

var ph := 0.0
var amp := 0.0
var v := 0.0
var moving := false
var body := 0.0
var still := 9.0
var first := true
var L := Foot.new()
var R := Foot.new()
var arm := {"L": Arm.new(), "R": Arm.new()}
var strikes := 0
var soft := 0
var up := 0.0
var side := 0.0
var pitch := 0.0
var look := 0.0
var roll := 0.0
var pelvis_y := 0.0
var pelvis_yaw := 0.0
var torso_yaw := 0.0
var lean := 0.0
var t := 0.0

func _init() -> void:
	R.g = -1.0

static func sm(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)
static func wrp(a: float) -> float:
	return atan2(sin(a), cos(a))
static func frac(x: float) -> float:
	return x - floorf(x)
static func step_len(sp: float, run: float, back: bool) -> float:   # 一步的長度：走 2.1 m/s ≈ 0.87、跑 5.6 m/s ≈ 2.0
	return lerpf(.34 + .25 * sp, .35 + .295 * sp, run) * (.85 if back else 1.0)

func _place(F: Foot, x: float, z: float, yaw: float) -> void:
	var c := cos(yaw)
	var s := sin(yaw)
	var w := HIPX * F.g * 1.1
	F.x = x + c * w + s * PZ
	F.z = z - s * w + c * PZ
	F.yaw = yaw + F.g * .10
	F.h = 0.0
	F.pitch = 0.0
	F.down = true
	F.s = 0.0

func _hip(F: Foot, x: float, z: float) -> Vector2:
	var w := HIPX * F.g
	return Vector2(x + cos(body) * w + sin(body) * PZ, z - sin(body) * w + cos(body) * PZ)

## x,z＝眼睛正下方；yaw＝視線偏航；vx,vz＝速度；run 0..1
func step(dt: float, x: float, z: float, yaw: float, vx: float, vz: float, run: float) -> void:
	v = Vector2(vx, vz).length()
	var mv := v > (.16 if moving else .24)
	t += dt
	strikes = 0
	soft = 0
	if first:
		first = false
		body = yaw
		_place(L, x, z, yaw)
		_place(R, x, z, yaw)
	body += wrp(yaw - body) * (1.0 - exp(-dt * 11.0))
	var l2 := wrp(yaw - body)
	if absf(l2) > .3:
		body += l2 - .3 * signf(l2)
	var b := body
	var sb := sin(b)
	var cb := cos(b)
	amp += (clampf(v / 1.5, 0.0, 1.0) - amp) * (1.0 - exp(-dt * 7.0))
	var ux := vx / v if v > .01 else sb
	var uz := vz / v if v > .01 else cb
	var fw := ux * sb + uz * cb
	var B := lerpf(.60, .28, run)
	var rate := maxf(1.2, v / step_len(v, run, fw < -.3))
	var T := 2.0 / rate
	var ahead := minf(v * B * T * lerpf(.50, .42, clampf(fw, 0.0, 1.0)), lerpf(.42, .37, run))
	if mv and not moving:
		var sw := L if not L.down else (R if not R.down else (R if (L.x - R.x) * ux + (L.z - R.z) * uz > .02 else L))
		var f1 := B + (1.0 - B) * (0.0 if sw.down else sw.s)
		ph = frac(f1 + (0.0 if sw == L else .5))
	moving = mv
	if mv:
		ph = frac(ph + dt / T)
		still = 0.0
	else:
		still += dt
	for F: Foot in [L, R]:
		var o := R if F.g > 0.0 else L
		var f := frac(ph + (0.0 if F.g > 0.0 else .5))
		var hp := _hip(F, x, z)
		var p_off := lerpf(.50, 1.08, fw) if fw > 0.0 else lerpf(.50, -.50, -fw)
		var p_on := -.28 * fw * (1.0 - run * .8) if fw > 0.0 else -.26 * fw
		if F.down:
			var off := Vector2(F.x - (hp.x + cb * F.g * .012), F.z - (hp.y - sb * F.g * .012)).length()
			var tw := absf(wrp(F.yaw - F.g * .10 - b))
			var go := false
			if mv:
				go = (f >= B and f < B + .22) or (f < B and f > .06 and (F.x - hp.x) * ux + (F.z - hp.y) * uz < -lerpf(.40, .62, maxf(fw, 0.0)) - run * .04 and (o.down or run > .3)) or (f > .06 and f < B and F.gap > .035)
				if f < B:
					var q := clampf(f / B, 0.0, 1.0)
					if q < .5:
						F.pitch *= exp(-dt * 22.0)
					else:
						var tgt := p_off * pow((q - .5) / .5, 1.6)
						F.pitch = tgt + (F.pitch - tgt) * exp(-dt * 40.0)
			else:
				var oh := _hip(o, x, z)
				go = o.down and still > .05 and (off > .10 or tw > .5) and off + tw >= Vector2(o.x - (oh.x + cb * o.g * .012), o.z - (oh.y - sb * o.g * .012)).length() + absf(wrp(o.yaw - o.g * .10 - b)) - 1e-6
				F.pitch *= exp(-dt * 14.0)
			if go:
				F.down = false
				F.s = 0.0
				F.f0 = f if mv else -1.0
				F.fx = F.x - hp.x
				F.fz = F.z - hp.y
				F.fy = F.yaw
				F.fp = F.pitch
				F.lift = lerpf(.055, .26, run) * amp + .02 if mv else .05
		if not F.down:
			F.s = minf(1.0, F.s + (dt / T / maxf(.05, 1.0 - F.f0 if F.f0 >= 0.0 else 1.0 - B) if mv else dt / .30))
			var s := F.s
			var w := F.g * (-run * .045 if mv else .012)
			var tx := (ux * ahead if mv else 0.0) + cb * w
			var tz := (uz * ahead if mv else 0.0) - sb * w
			var m := -minf(.30 * v * (1.0 - B) * T, .22) if mv else 0.0
			var h1 := 3.0 * s * s - 2.0 * s * s * s
			var hm := 2.0 * s * s * s - 3.0 * s * s + s
			F.x = hp.x + lerpf(F.fx, tx, h1) + ux * m * hm
			F.z = hp.y + lerpf(F.fz, tz, h1) + uz * m * hm
			F.yaw = F.fy + wrp(b + F.g * .10 - F.fy) * sm(s)
			F.h = F.lift * sin(PI * pow(s, lerpf(.85, .72, run)))
			F.pitch = lerpf(F.fp, p_on if mv else 0.0, sm(s * 1.08)) + run * .55 * sin(PI * clampf(s * 1.6, 0.0, 1.0)) * maxf(fw, 0.0)
			if s >= 1.0:
				F.down = true
				F.h = 0.0
				F.f0 = 0.0
				if mv:
					strikes += 1
				else:
					soft += 1
	# 鏡頭：走路時兩腳著地最低、單腳站立最高；跑步相反。視線微幅反向補償，讓遠處的東西保持穩定
	up = -cos(2.0 * TAU * (ph - lerpf(.03, .10, run))) * lerpf(.013, .024, run) * amp
	side = sin(TAU * (ph - .02)) * lerpf(.011, .008, run) * amp
	pitch = up * .16
	look = -side * .16
	roll = -side * .22
	pelvis_yaw = -cos(TAU * ph) * lerpf(.085, .12, run) * amp * maxf(0.0, fw)
	torso_yaw = cos(TAU * (ph - .03)) * lerpf(.07, .13, run) * amp * maxf(.3, fw)
	lean += (lerpf(.03, .15, run) * amp * fw - lean) * (1.0 - exp(-dt * 8.0))
	# 骨盆高度：兩腳都搆得到地為止
	var pc := cos(b + pelvis_yaw)
	var ps := sin(b + pelvis_yaw)
	var leg := THIGH + SHIN - .012
	var hy := HIP - lerpf(.012, .045, run) * amp + up
	for F: Foot in [L, R]:
		var w := HIPX * F.g
		F.hip.x = x + sb * PZ + pc * w
		F.hip.z = z + cb * PZ - ps * w
		var piv := BALL if F.pitch > 0.0 else -HEEL
		var c := cos(F.pitch)
		var s := sin(F.pitch)
		var r := piv - piv * c + ANK * s
		F.a = Vector3(F.x + sin(F.yaw) * r, F.h + ANK * c + piv * s, F.z + cos(F.yaw) * r)
		F.toe = F.pitch
		if F.down:
			var d := Vector2(F.a.x - F.hip.x, F.a.z - F.hip.z).length()
			hy = minf(hy, F.a.y + sqrt(maxf(.16, leg * leg - d * d)))
	hy = maxf(hy, HIP - .12)
	pelvis_y = hy if t < .05 else pelvis_y + (hy - pelvis_y) * (1.0 - exp(-dt * 30.0))
	for F: Foot in [L, R]:
		F.hip.y = pelvis_y
		_leg(F, b)
	var sd := 1.0 - .55 * absf(ux * cb - uz * sb)
	var br := sin(t * 1.5) * .010
	for k: String in ["L", "R"]:
		var q: Arm = arm[k]
		var m := -(1.0 if k == "L" else -1.0) * amp * sd * (.6 if fw < -.3 else 1.0)
		var cs := cos(TAU * (ph - .02)) * m
		var ce := cos(TAU * (ph - .02 - .04)) * m
		var cw := cos(TAU * (ph - .02 - .08)) * m
		q.sh = clampf(lerpf(.04 + br, lerpf(-.03, -.12, run), amp) + cs * lerpf(.30, .58, run), LIM_SH[0], LIM_SH[1])
		q.el = clampf(lerpf(.30, lerpf(.42, 1.62, run), amp) + ce * lerpf(.17, .24, run), LIM_EL[0], LIM_EL[1])
		q.wr = clampf(-cw * lerpf(.12, .08, run) + .06, -LIM_WR, LIM_WR)
		q.out = lerpf(.10, .16, run)
		q.inn = lerpf(.06, .30 + .14 * ce, run)
		q.run = run * amp

## 髖、踝 → 膝（往前彎）；腿長不夠時只把踝往髖拉，不拉長骨頭
func _leg(F: Foot, b: float) -> void:
	var dv := F.a - F.hip
	var d := dv.length()
	var M := THIGH + SHIN - .002
	F.gap = maxf(0.0, d - M)
	var m := M - .02 * exp(-(d - M + .02) / .02) if d > M - .02 else d
	var n := dv / d
	if m < d:
		F.a = F.hip + n * m
	d = m
	var a := clampf((THIGH * THIGH + d * d - SHIN * SHIN) / (2.0 * THIGH * d), -1.0, 1.0)
	var y := b + wrp(F.yaw - b) * .5
	var f := Vector3(sin(y), 0, cos(y))
	var p := f - n * f.dot(n)
	p /= maxf(p.length(), 1e-6)
	F.k = F.hip + n * (THIGH * a) + p * (THIGH * sqrt(1.0 - a * a))
	F.knee = PI - acos(clampf((THIGH * THIGH + SHIN * SHIN - d * d) / (2.0 * THIGH * SHIN), -1.0, 1.0))
