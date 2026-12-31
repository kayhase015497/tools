class_name Pov
extends RefCounted
@warning_ignore_start("shadowed_variable_base_class")   # 刻意的寫法，不必提醒（真正的錯誤才看得到）
## 駕駛員的「頭」（Build 52，移植自網頁 sw-pov.js）：頭是掛在彈簧上的質量。加速被壓向椅背、急停往前傾、轉彎略落後於機身。
## pos＝公尺（機身座標：+X 左、+Y 上、+Z 前），rot＝俯仰／偏航／滾轉。主相機與座艙相機共用。

const FLIP := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1))
var k := 1.0
var shake_k := 1.0
var fov_k := 1.0
var p := Vector3.ZERO
var pv := Vector3.ZERO
var r := Vector3.ZERO
var rv := Vector3.ZERO
var a := Vector3.ZERO
var last_v := Vector3.ZERO
var last_ship = null
var pos := Vector3.ZERO
var rot := Vector3.ZERO
var look := Vector2.ZERO       # x＝偏航、y＝俯仰
var look_t := Vector2.ZERO
var gaze := Vector2.ZERO
var free := false
var mx := 0.0
var my := 0.0
var lean := 0.0
var lean_t := 0.0
var roll := 0.0
var ext := Vector3.ZERO
var ext_a := Vector3.ZERO
var g := 0.0
var t := 0.0
var rumble := 0.0

static func noise(x: float, s: float) -> float:
	return (sin(x + s * 12.9) + sin(x * 2.13 + s * 4.1) * 0.6 + sin(x * 3.71 + s * 7.7) * 0.35) / 1.95
static func soft(v: float, m: float) -> float:
	return m * tanh(v / m)

func reset() -> void:
	p = Vector3.ZERO
	pv = Vector3.ZERO
	r = Vector3.ZERO
	rv = Vector3.ZERO
	a = Vector3.ZERO
	ext_a = Vector3.ZERO
	g = 0.0

## 外力衝擊（中彈、夾具鎖定、離軌）
func kick(v: Vector3, w := Vector3.ZERO) -> void:
	pv += v
	rv += w

## 按住中鍵轉頭、滾輪前傾、視線微微偏向鎖定目標。to＝目標在機身座標的方向（沒有就 ZERO）
func look_step(dt: float, to: Vector3) -> void:
	if free:
		look_t = Vector2(clampf(look_t.x - mx * 0.0032, -2.2, 2.2), clampf(look_t.y + my * 0.0032, -1.05, 1.0))
	else:
		look_t = Vector2.ZERO
	mx = 0.0
	my = 0.0
	look += (look_t - look) * (1.0 - exp(-dt * (18.0 if free else 7.0)))
	lean += (lean_t * 0.15 - lean) * (1.0 - exp(-dt * 8.0))
	var gt := Vector2.ZERO
	if to != Vector3.ZERO and not free and to.z > 0.0:
		gt = Vector2(soft(atan2(to.x, to.z), 0.10) * 0.45, -soft(asin(clampf(to.normalized().y, -1.0, 1.0)), 0.08) * 0.45)
	gaze += (gt * k - gaze) * (1.0 - exp(-dt * 2.5))

func update(dt: float, q: Quaternion, vel: Vector3, w: Vector3, ship, shake: float) -> void:
	dt = clampf(dt, 0.001, 0.05)
	t += dt
	if last_ship != ship:
		last_ship = ship
		last_v = vel
		reset()
	var v := (vel - last_v) / dt
	last_v = vel
	if v.length() > 900.0:   # 瞬移不算
		v = Vector3.ZERO
	a = a.lerp(q.inverse() * v, 1.0 - exp(-dt * 14.0))
	var A := a + ext_a
	g += (A.length() / 9.8 + Vector2(w.x, w.y).length() * vel.length() / 9.8 * 0.3 - g) * minf(1.0, dt * 3.0)
	var tp := Vector3(-A.x * 0.00030, -A.y * 0.00026, -A.z * 0.00036)
	var tr := Vector3(w.x * 0.030 + A.z * 0.00012, w.y * 0.036, w.z * 0.022 - w.y * 0.018)
	var n := maxi(1, ceili(dt / 0.012))
	var h := dt / n
	for i in range(n):
		pv += ((tp - p) * 90.0 - pv * 13.0) * h
		p += pv * h
		rv += ((-tr - r) * 110.0 - rv * 15.0) * h
		r += rv * h
	var tm := minf(1.0, shake)
	var sh := (tm * tm * 0.7 + tm * 0.3) * shake_k
	var rb := rumble * shake_k
	pos = Vector3(soft(p.x, 0.07) * k + noise(t * 34.0, 1) * sh * 0.022 + noise(t * 71.0, 4) * rb * 0.0028,
		soft(p.y, 0.06) * k + noise(t * 31.0, 2) * sh * 0.022 + noise(t * 77.0, 5) * rb * 0.0034 + sin(t * (1.5 + minf(2.0, g * 0.2))) * (0.0016 + minf(0.004, g * 0.0004)) * k,
		soft(p.z, 0.10) * k + noise(t * 29.0, 3) * sh * 0.015 + lean) + ext
	rot = Vector3(soft(r.x, 0.075) * k + noise(t * 27.0, 6) * sh * 0.018 + noise(t * 63.0, 8) * rb * 0.0011 + look.y + gaze.y,
		soft(r.y, 0.085) * k + noise(t * 25.0, 7) * sh * 0.018 + look.x + gaze.x,
		soft(r.z, 0.09) * k + noise(t * 23.0, 9) * sh * 0.022 + roll)

func basis() -> Basis:   # 機身座標 → 頭（three 的 YXZ 順序）
	return Basis.from_euler(rot, EULER_ORDER_YXZ)
