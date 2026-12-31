class_name CombatHud
extends RefCounted
@warning_ignore_start("shadowed_variable", "confusable_local_declaration")   # 刻意的寫法，不必提醒（真正的錯誤才看得到）
## 飛行員與砲手的抬頭顯示器（build 88，與網頁 v3/legacy/sw-hud.js 同造型同數值，要一起改）
## 兩套造型：星槎／仙舟＝玉色＋金、圓弧花瓣；公司＝琥珀＋米白、方角工業；黑塔空間站＝冰藍。敵方一律紅。
## 光暈＝同一批線粗淡＋細亮畫兩次；同色的線合成一批送出，減少繪製次數。

const JADE := {"m": Color(.549, .961, .886), "a": Color(1, .839, .510), "r": true, "n": "XIANZHOU FCS"}
const IPC := {"m": Color(1, .729, .408), "a": Color(1, .941, .839), "r": false, "n": "IPC FIRE CONTROL"}
const ICE := {"m": Color(.627, .855, 1), "a": Color(1, 1, 1), "r": true, "n": "HERTA STATION FCS"}
const GRN := Color(.376, 1, .588)
const GRN2 := Color(.745, 1, .804)
const MONO := {"m": GRN, "a": GRN2, "r": false, "n": "WEAPONS ONLINE"}
## 樣式：同一套繪製，各自決定留哪些（欄位意義與數值同網頁 sw-hud.js 的 STYLES）
const STYLES := {
	"full": {"glass": 1, "ladder": 1, "tape": 2, "arcs": 2, "ring": 1, "thr": 1800.0, "seek": 1, "mk": 26, "mkd": 5500.0, "panel": 2, "radar": 1, "vel": 1, "tag": 2, "orn": 1, "line": 1, "comp": 1, "bear": 1, "elev": 1, "lab": 1, "caps": 99, "ret": "theme", "boot": 1, "mono": 0},
	"clean": {"glass": 0, "ladder": 0, "tape": 1, "arcs": 1, "ring": 0, "thr": 1000.0, "seek": 0, "mk": 8, "mkd": 2600.0, "panel": 1, "radar": 1, "vel": 0, "tag": 1, "orn": 0, "line": 0, "comp": 1, "bear": 0, "elev": 0, "lab": 0, "caps": 5, "ret": "theme", "boot": 0, "mono": 0},
	"min": {"glass": 0, "ladder": 0, "tape": 0, "arcs": 1, "ring": 0, "thr": 700.0, "seek": 0, "mk": 3, "mkd": 1500.0, "panel": 0, "radar": 0, "vel": 0, "tag": 0, "orn": 0, "line": 0, "comp": 0, "bear": 0, "elev": 0, "lab": 0, "caps": 0, "ret": "dot", "boot": 0, "mono": 0},
	"jet": {"glass": 0, "ladder": 1, "tape": 2, "arcs": 1, "ring": 0, "thr": 900.0, "seek": 1, "mk": 8, "mkd": 3000.0, "panel": 1, "radar": 1, "vel": 1, "tag": 1, "orn": 0, "line": 1, "comp": 1, "bear": 0, "elev": 1, "lab": 1, "caps": 6, "ret": "jet", "boot": 0, "mono": 1},
}
const STYLE_KEYS := ["clean", "min", "full", "jet"]
const LOCKS := ["auto", "tri", "square", "diamond"]
var E := Color(1, .337, .408)
var LK := Color(1, .282, .282)
var OK := Color(.490, 1, .690)
var W := Color(.910, .953, 1)
var BL := Color(.376, .706, 1)
var OR := Color(1, .604, .290)
var ST: Dictionary = STYLES["clean"]
var lock := "auto"
var sq := 0.0                  # 可開火時鎖定框收緊的程度
var mock := false              # 設定頁的展示：用假的戰場資料
func use(style: String, shape: String) -> void:
	ST = STYLES.get(style, STYLES["clean"])
	lock = shape if LOCKS.has(shape) else "auto"
	var g: bool = ST["mono"] == 1
	E = GRN if g else Color(1, .337, .408)
	OK = GRN if g else Color(.490, 1, .690)
	BL = GRN if g else Color(.376, .706, 1)
	OR = GRN if g else Color(1, .604, .290)
	LK = GRN2 if g else Color(1, .282, .282)
	W = GRN2 if g else Color(.910, .953, 1)
const GUN_RANGE := 800.0
const ASSIST := .1734          # acos(.985)：和 _player_fire 的自動修正同一個角度
const SIL := {"fgt": [[0, -1], [.10, -.62], [.27, -.18], [.31, .32], [.22, .62], [.06, .78], [.03, 1], [-.03, 1], [-.06, .78], [-.22, .62], [-.31, .32], [-.27, -.18], [-.10, -.62]],
	"ifgt": [[0, -1], [.06, -.2], [.10, .28], [.22, .22], [.38, .56], [.98, .84], [.96, .92], [.42, .82], [.26, .94], [.10, .96], [-.10, .96], [-.26, .94], [-.42, .82], [-.96, .92], [-.98, .84], [-.38, .56], [-.22, .22], [-.10, .28], [-.06, -.2]]}

var cv: Control
var b
var f1: Font
var f2: Font
var u := 1.0
var th: Dictionary = JADE
var boot := -9.0
var was = null
var seen := -9.0
var tgt = null
var lt := -9.0
var gtgt = null
var glt := -9.0
var kick := 0.0
var fcd := 0.0
var bcd := 0.0
var prev_d := -1.0
var clo := 0.0
# 分層視差（同網頁 PLX）：慢半拍跟上、過衝再回正；越靠近眼睛的層偏得越多。準心、鎖定框、前置點不經過這裡
const PLX := {"ladder": .35, "tape": 1.0, "panel": 1.5, "glass": 2.2}
var px := Vector4.ZERO        # x、y、旋轉、縮放
var pv := Vector4.ZERO
var psp := 0.0
var phit := -9.0
var ph := 0.0
var pp := 0.0
var now := 0.0
var last := 0.0
var off := Vector2.ZERO

func _init(canvas: Control, battle) -> void:
	cv = canvas
	b = battle

func plx_step(dt: float, wx: float, wy: float, wz: float, sp: float, hit: float) -> void:
	if dt <= 0.0:
		return
	var K: float = b.cabin.pov.k if b.cabin != null else 1.0
	var S: float = b.cabin.pov.shake_k if b.cabin != null else 1.0
	var ac := clampf((sp - psp) / dt, -400, 400)
	psp = sp
	if hit > phit + .01:
		pv += Vector4(randf_range(-1, 1) * 190 * u, randf_range(-1, 1) * 150 * u, randf_range(-1, 1) * .22, 0) * S
	phit = hit
	var t := Vector4(clampf(wy, -1.7, 1.7) * 8 * u, -clampf(wx, -1.7, 1.7) * 7 * u, -clampf(wz, -2, 2) * .008, -ac / 400.0 * .016) * K
	var n := ceili(dt / .012)
	for i in range(n):
		pv += ((t - px) * 110.0 - pv * 12.0) * (dt / n)
		px += pv * (dt / n)
func layer(k: String) -> void:   # 之後畫的都在這一層；"" ＝回到貼準目標的層
	if k == "":
		cv.draw_set_transform(off)
		return
	var q: float = PLX[k]
	var c := cv.size * .5
	var s := 1.0 + px.w * q
	cv.draw_set_transform(off + c + Vector2(px.x, px.y) * q - (c * s).rotated(px.z * q), px.z * q, Vector2(s, s))
static func e3(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)
static func dm(m: float) -> String:
	return "%.1f km" % (m / 1000.0) if m >= 1000.0 else "%d m" % int(roundf(m))
static func arc(P: PackedVector2Array, c: Vector2, r: float, a0: float, a1: float) -> void:
	var n := maxi(2, int(absf(a1 - a0) * (3.0 + sqrt(r))))
	var p := c + Vector2(cos(a0), sin(a0)) * r
	for i in range(1, n + 1):
		var a := lerpf(a0, a1, float(i) / n)
		var q := c + Vector2(cos(a), sin(a)) * r
		P.append(p)
		P.append(q)
		p = q
static func seg(P: PackedVector2Array, a: Vector2, z: Vector2) -> void:
	P.append(a)
	P.append(z)
static func loop(P: PackedVector2Array, pts: Array) -> void:
	for i in range(pts.size()):
		P.append(pts[i])
		P.append(pts[(i + 1) % pts.size()])
func ln(P: PackedVector2Array, c: Color, a: float, w: float) -> void:
	if a <= .004 or P.is_empty():
		return
	cv.draw_multiline(P, Color(c, a * .20), w + 3.4 * u)
	cv.draw_multiline(P, Color(c, a), w, true)
func poly(pts: Array, c: Color, a: float) -> void:
	cv.draw_colored_polygon(PackedVector2Array(pts), Color(c, a))
func tx(s: String, x: float, y: float, px: float, c: Color, a: float, al := 0, bold := false) -> void:   # al：0 左、1 中、2 右；y＝文字中線
	if a <= .004:
		return
	var f := f2 if bold else f1
	var fs := int(roundf(px))
	var p := Vector2(x, y + px * .36)
	if al > 0:
		p.x -= f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * (.5 if al == 1 else 1.0)
	cv.draw_string(f, p + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, a * .55))
	cv.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(c, a))
## 分段量表弧
func garc(c: Vector2, r: float, a0: float, a1: float, n: int, v: float, w: float, col: Color, a: float) -> void:
	var st := (a1 - a0) / n
	var k := int(roundf(clampf(v, 0, 1) * n))
	var P := PackedVector2Array()
	var Q := PackedVector2Array()
	for i in range(n):
		arc(P if i < k else Q, c, r, a0 + st * (i + .13), a0 + st * (i + .87))
	ln(Q, col, a * .22, w)
	ln(P, col, a, w)
func bar(x: float, y: float, w: float, h: float, n: int, v: float, c: Color, a: float) -> void:
	var s := w / n
	var k := clampf(v, 0, 1) * n
	for i in range(n):
		cv.draw_rect(Rect2(x + s * i, y, s * .78, h), Color(c, a * .16))
		var f := clampf(k - i, 0, 1)
		if f > 0.0:
			cv.draw_rect(Rect2(x + s * i, y, s * .78 * f, h), Color(c, a))
## 四角框：圓弧（仙舟）或直角（公司）
func frame(P: PackedVector2Array, c: Vector2, r: float, rot: float, k: float) -> void:
	if th["r"]:
		for i in range(4):
			var q := rot + PI / 4 + i * PI / 2
			var d := Vector2(cos(q), sin(q))
			arc(P, c, r * 1.18, q - .36 * k, q + .36 * k)
			seg(P, c + d * r * 1.18, c + d * r * 1.36)
	else:
		var s := maxf(5.0 * u, r * .34) * k
		for q: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
			var o := c + (q * r).rotated(rot)
			seg(P, o, c + Vector2(q.x * (r - s), q.y * r).rotated(rot))
			seg(P, o, c + Vector2(q.x * r, q.y * (r - s)).rotated(rot))
func at(e) -> Vector3:   # Build 94：遠處小艦的位置推算到這一刻，標記才不會一格一格跳
	return e.pos if mock or e.t_ai < 0.0 else e.pos + e.vel * clampf(b.gt - e.t_ai, 0.0, 0.3)
func scr(p: Vector3) -> Vector2:   # 在背後回傳 INF
	if mock:
		return Vector2.INF if p.z < 1.0 else cv.size * .5 - Vector2(p.x, p.y) / p.z * cv.size.y * .86
	var cam: Camera3D = b.cam
	return Vector2.INF if cam.is_position_behind(p) else cam.unproject_position(p)
func ppr() -> float:
	if mock:
		return cv.size.y * .86
	return cv.size.y / (2.0 * tan(deg_to_rad(b.cam.fov * .5)))
func inside(p: Vector2, m := 0.0) -> bool:
	return p != Vector2.INF and p.x > -m and p.y > -m and p.x < cv.size.x + m and p.y < cv.size.y + m

## 鎖定框造型（設定頁可選，和樣式各自獨立，同網頁 hshape）：auto 跟著機型｜tri 三角：三個角各自從外圍搜尋、抖動，咬住後收成三角形，可開火時再收緊合攏｜square 方形｜diamond 菱形
func shape(s: Vector2, r: float, q: float, k: float, sol: bool, c: Color, a: float, w: float) -> void:
	var P := PackedVector2Array()
	var kind: String = "square" if lock == "auto" and ST["ret"] == "jet" else lock
	if kind == "auto":
		frame(P, s, r * lerpf(3.4, 1, k), (1 - k) * (2.4 if th["r"] else .9), lerpf(1.5, 1, k))
		ln(P, c, a, w)
		return
	sq += ((1.0 if sol and q > 1 else 0.0) - sq) * .16
	var tri := kind == "tri"
	var n := 3 if tri else 4
	var R := r * (1.72 if tri else (1.5 if kind == "diamond" else 1.42)) * (1 - .14 * sq)
	var base := PI / 4 if kind == "square" else -PI / 2
	var v: Array = []
	var an: Array = []
	for i in range(n):
		var g := base + i * TAU / n
		var d := R
		var o := Vector2.ZERO
		if q < 1:
			var e := e3(q * 1.25 - i * .12) if tri else (floorf(k * 6.99) / 6.0 if kind == "square" else k)
			d = R * lerpf(4.2 + i * .7 if tri else 3.2, 1, e)
			if tri:
				g += (1 - e) * (i - 1) * 2.1 + (1 - e) * 1.2
				o = Vector2(sin(now * 47 + i * 9), sin(now * 39 + i * 5)) * (1 - e) * 16 * u
			elif kind == "diamond":
				g += (1 - e) * PI
		elif tri and not sol:
			g += sin(now * 1.3) * .05
		v.append(s + Vector2.from_angle(g) * d + o)
		an.append(g)
	for i in range(n):
		var p: Vector2 = v[i]
		for j in [i + 1, i + n - 1]:
			var z: Vector2 = v[j % n]
			var f := r * (.75 if tri else .5) / maxf(p.distance_to(z), 1.0) if q < 1 else lerpf(.26 if tri else .22, .5, sq)
			seg(P, p, p.lerp(z, f))
	ln(P, c, a, w * (1 + .25 * sq))
	if tri:   # 三個光點；咬住的瞬間整個三角形閃一下
		for i in range(3):
			cv.draw_circle(v[i] + Vector2.from_angle(an[i]) * 7 * u, (2 + 1.2 * sq) * u, Color(c, a * clampf(q * 2, 0, 1)))
		if q > 1 and q < 1.5:
			poly(v, c, (1.5 - q) * .5)
func pip(P: PackedVector2Array, c: Vector2, q: float) -> void:   # 前置點：造型跟鎖定框一致
	var kind: String = ("round" if th["r"] else "diamond") if lock == "auto" else lock
	if kind == "round":
		arc(P, c, q, 0, TAU)
		return
	var n := 3 if kind == "tri" else 4
	var v: Array = []
	for i in range(n):
		v.append(c + Vector2.from_angle((PI / 4 if kind == "square" else -PI / 2) + i * TAU / n) * q * (1.0 if kind == "diamond" else 1.2))
	loop(P, v)

## 目標鎖定：由外往內收、旋轉到位，鎖上瞬間一圈脈衝；血量與護盾是外圈弧
func lock_box(e, s: Vector2, r: float, d: float, t_0: float, sol: bool, info: String, tomb := false) -> void:
	var m: Color = th["m"]
	var q := (now - t_0) / (.75 if lock == "tri" else .42)
	var k := e3(q)
	var c: Color = LK if sol else th["a"]
	var P := PackedVector2Array()
	shape(s, r, q, k, sol, c, clampf(q * 2, 0, 1) * (.82 + .18 * sin(now * 16) if q > 1 and sol else 1.0), (2.0 if ST["orn"] else 1.6) * u)
	if ST["orn"] and q < 1.1:
		P = PackedVector2Array()
		var g := r * lerpf(3.4, 1, k) * 1.6
		for v: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			seg(P, s + v * g, s + v * (g + 260 * u * (1 - k) + 18 * u))
		ln(P, c, (1 - q / 1.1) * .5, u)
	if q > 1 and q < 2.1:
		P = PackedVector2Array()
		arc(P, s, r * (1.2 + (q - 1) * 1.1), 0, TAU)
		ln(P, c, (2.1 - q) * .8, 1.6 * u)
	if q < .6:
		return
	var a := clampf((q - .6) * 2.5, 0, 1)
	var ro := r * (1.72 if lock == "tri" else (1.5 if lock == "diamond" or not th["r"] else 1.36)) + (14 if lock == "tri" else 8) * u
	P = PackedVector2Array()
	if not ST["orn"]:
		pass
	elif th["r"]:
		for i in range(3):
			arc(P, s, ro + 7 * u, now * .5 + i * TAU / 3, now * .5 + i * TAU / 3 + .7)
	else:
		for i in range(12):
			var v := Vector2.from_angle(i * TAU / 12)
			seg(P, s + v * (ro + 5 * u), s + v * (ro + (8.0 if (i + int(now * 3)) % 4 else 12.0) * u))
	ln(P, m, a * .47, u)
	if not tomb:
		garc(s, ro, PI * .86, PI * .14, 16, e.hp / e.hp_max, 2.6 * u, E, a)
		if e.sh_max > 0.0:
			garc(s, ro + 5 * u, PI * .80, PI * .20, 16, e.sh / e.sh_max, 1.6 * u, BL, a * .9)
	if ST["tag"] < 2:
		var y := s.y + ro + 13 * u
		if ST["tag"] == 1:
			tx("IRONTOMB" if tomb else str(e.d["name"]).to_upper(), s.x, y, 10 * u, c, a * .95, 1, true)
		if ST["tag"] == 0 or ST["tape"] < 1:
			tx(dm(d), s.x, y + (13 * u if ST["tag"] else 0.0), 10 * u, W, a * .85, 1)
		return
	var flip := s.x + ro * .74 + 150 * u > cv.size.x
	var g_ := -1.0 if flip else 1.0
	var p0 := s + Vector2(g_, -1) * ro * .74
	var p1 := p0 + Vector2(g_ * 16, -14) * u
	P = PackedVector2Array()
	seg(P, p0, p1)
	seg(P, p1, p1 + Vector2(g_ * 104 * u, 0))
	ln(P, c, a * .8, u)
	var nm: String = "IRONTOMB" if tomb else str(e.d["name"]).to_upper()
	var n := int(clampf((q - .6) / 1.1, 0, 1) * nm.length() + .001)
	var out := nm.substr(0, n)
	for i in range(n, nm.length()):   # 鎖定瞬間文字解碼
		out += "#%/=+<>*"[(i * 7 + int(now * 30)) % 8]
	tx(out, p1.x + g_ * 4 * u, p1.y - 8 * u, 11 * u, c, a, 2 if flip else 0, true)
	tx(dm(d) + ("  " + info if info != "" else ""), p1.x + g_ * 4 * u, p1.y + 9 * u, 10 * u, W, a * .85, 2 if flip else 0)

func edge(c: Vector2, rad: float, d: Vector2, col: Color, a: float, s: String) -> void:   # 畫面外目標
	d = d.normalized()
	var x := c + d * rad
	var o := d.orthogonal()
	var P := PackedVector2Array()
	for z in [0.0, 8.0]:
		var q: float = (14.0 - z) * u * (1 + .12 * sin(now * 9))
		seg(P, x + d * q, x + d * (q - 10 * u) + o * 11 * u)
		seg(P, x + d * q, x + d * (q - 10 * u) - o * 11 * u)
	ln(P, col, a, 2 * u)
	tx(s, x.x - d.x * 22 * u, x.y - d.y * 22 * u, 10 * u, col, a, 1)

func glass(a: float) -> void:   # 面罩內緣：上下兩道投影弧線
	var z := cv.size
	var P := PackedVector2Array()
	for q in [[Vector2(.10, .16), Vector2(.5, .045), Vector2(.90, .16)], [Vector2(.16, .90), Vector2(.5, .985), Vector2(.84, .90)]]:
		var p: Vector2 = q[0]
		for i in range(1, 29):
			var t := i / 28.0
			var n: Vector2 = (q[0] as Vector2) * (1 - t) * (1 - t) + (q[1] as Vector2) * 2 * t * (1 - t) + (q[2] as Vector2) * t * t
			seg(P, p * z, n * z)
			p = n
	ln(P, th["m"], a * .16, u)

func compass(cx: float, y: float, w: float, head: float, a: float) -> void:
	var ppd := w / 90.0
	var d0 := rad_to_deg(head)
	var P := PackedVector2Array()
	for i in range(int(ceilf((d0 - 45) / 5)) * 5, int(d0 + 45) + 1, 5):
		var x := cx + (i - d0) * ppd
		seg(P, Vector2(x, y), Vector2(x, y + (7 if posmod(i, 10) == 0 else 4) * u))
	ln(P, th["m"], a * .5, u)
	for i in range(int(ceilf((d0 - 42) / 30)) * 30, int(d0 + 42) + 1, 30):
		tx("%03d" % posmod(i, 360), cx + (i - d0) * ppd, y + 15 * u, 9 * u, th["m"], a * .7, 1)
	poly([Vector2(cx, y - 2 * u), Vector2(cx - 4 * u, y - 8 * u), Vector2(cx + 4 * u, y - 8 * u)], th["a"], a)
	var cp := Vector3.ZERO if mock else b.cam.global_position as Vector3
	var mk := func(p: Vector3, c: Color, n: String):
		var q := fposmod(-rad_to_deg(atan2(p.x - cp.x, p.z - cp.z)) - d0 + 180.0, 360.0) - 180.0
		var X := cx + clampf(q, -45, 45) * ppd
		poly([Vector2(X, y - u), Vector2(X + 4 * u, y - 6 * u), Vector2(X, y - 11 * u), Vector2(X - 4 * u, y - 6 * u)], c, a * (.45 if absf(q) > 45 else .95))
		if absf(q) < 40:
			tx(n, X, y - 17 * u, 8.5 * u, c, a * .8, 1)
	for s in b.allies:
		if s.kind == "hss" and not s.dead:
			mk.call(s.pos, Color(1, .851, .541), "HSS")
	if b.tomb_on:
		mk.call(b.TOMB_POS, E, "IRONTOMB")

func hit_mark(c: Vector2) -> void:
	var k: float = b.gt - b.kill_t
	var kill := k >= 0 and k < .75
	var p: float = k / .75 if kill else (b.gt - b.hit_t) / .2
	if p < 0 or p >= 1:
		return
	var col := LK if kill else Color.WHITE
	var r0 := (15 + e3(p) * 16 if kill else 10 + p * 4) * u
	var P := PackedVector2Array()
	for q: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		seg(P, c + q * r0 * .707, c + q * (r0 + (17 if kill else 8) * u) * .707)
	ln(P, col, 1 - p * p, (3 if kill else 2) * u)
	if kill:
		P = PackedVector2Array()
		arc(P, c, (24 + e3(p) * 52) * u, 0, TAU)
		ln(P, col, (1 - p) * .7, 1.5 * u)
		tx("TARGET DESTROYED", c.x, c.y + 88 * u, 11 * u, LK, 1 - p * p, 1, true)

# ───── 飛控電腦的提示（build 90；網頁 sw-hud.js 的同名段落，兩邊一起改） ─────
# 訊息不是跳出來的字，是儀表：提示卡（線從中央展開、逐字解碼、鍵帽、收線）、進場儀表、補給儀表（八枚飛彈掛架）、警告。
# 數字都是真的：補給距離＝離補給範圍邊緣多遠，到達時間＝用現在的接近速度算
const PS := {
	"en": {"man": "MANUAL APPROACH", "align": "AUTO · ALIGNING", "appr": "AUTO · APPROACH", "fin": "AUTO · FINAL", "toAuto": "[L] HAND OVER TO AUTO", "toMan": "[L] TAKE BACK CONTROL", "low": "MISSILES LOW", "load": "LOADING", "full": "RACK FULL", "zone": "TO ZONE", "land": "[L] LAND AND REFIT"},
	"zh": {"man": "手動進場", "align": "自動導航・對準航道", "appr": "自動導航・進場", "fin": "自動導航・最後進場", "toAuto": "[L] 交給自動導航", "toMan": "[L] 取回操控", "low": "飛彈不足", "load": "裝填中", "full": "掛架滿載", "zone": "到補給範圍", "land": "[L] 降落整補"},
	"ja": {"man": "手動進入", "align": "自動航法・軸線合わせ", "appr": "自動航法・進入", "fin": "自動航法・最終進入", "toAuto": "[L] 自動航法に任せる", "toMan": "[L] 操縦を戻す", "low": "ミサイル残少", "load": "装填中", "full": "全弾装填", "zone": "補給圏まで", "land": "[L] 着艦して補給"},
	"ko": {"man": "수동 진입", "align": "자동 항법 · 정렬", "appr": "자동 항법 · 진입", "fin": "자동 항법 · 최종 진입", "toAuto": "[L] 자동 항법에 맡기기", "toMan": "[L] 조종 되찾기", "low": "미사일 부족", "load": "장전 중", "full": "장전 완료", "zone": "보급 범위까지", "land": "[L] 착함 및 정비"}
}
const HAMB := Color(1, .784, .353)
const NOTE_D := 3.2
var pr := {"land": 0.0, "sup": 0.0, "hint": 0.0, "hint_t": -9.0, "d": -1.0, "cl": 0.0, "who": "", "st": "", "st_t": -9.0, "full": -9.0, "was": false, "n": 0, "wk": "", "wt": -9.0, "y": 120.0, "L": {}, "S": {}}

func ps(k: String) -> String:
	return (PS.get(b.lang, PS["en"]) as Dictionary)[k]
func tw(s: String, px: float, bold := true) -> float:
	return (f2 if bold else f1).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(roundf(px))).x
static func toks(s: String) -> Array:
	var o: Array = []
	for p in s.split("["):
		var q := p.split("]")
		if q.size() > 1:
			o.append([true, q[0]])
			if q[1].strip_edges() != "":
				o.append([false, q[1].strip_edges()])
		elif p.strip_edges() != "":
			o.append([false, p.strip_edges()])
	return o
func lw(T: Array, px: float) -> float:
	var s := 9 * u * (T.size() - 1)
	for t in T:
		s += maxf(px * 1.5, tw(t[1], px) + px * .9) if t[0] else tw(t[1], px)
	return s
## 一行文字＋鍵帽。n＝已解碼的字數
func line(x: float, y: float, T: Array, px: float, c: Color, a: float, n := 1 << 20, pulse := false) -> void:
	if a <= .004:
		return
	var X := x - lw(T, px) / 2
	var i := 0
	for t in T:
		var s: String = t[1]
		if t[0]:
			var w := maxf(px * 1.5, tw(s, px) + px * .9)
			if i <= n:
				var r := Rect2(X, y - px * .78, w, px * 1.55)
				cv.draw_rect(r, Color(c, a * (.12 + (.16 * (.5 + .5 * sin(now * 5)) if pulse else 0.0))))
				var P := PackedVector2Array()
				loop(P, [r.position, r.position + Vector2(w, 0), r.end, r.position + Vector2(0, r.size.y)])
				ln(P, c, a * .9, 1.2 * u)
				cv.draw_rect(Rect2(X + 3 * u, r.end.y - 2.6 * u, w - 6 * u, 1.4 * u), Color(c, a * .55))
				tx(s, X + w / 2, y - .5 * u, px * .92, W, a, 1, true)
			i += 1
			X += w + 9 * u
		else:
			var m := clampi(n - i, 0, s.length())
			tx(s.substr(0, m) + ("" if m >= s.length() or n - i < -1 else ("/" if int(now * 24) % 2 else "_")), X, y, px, c, a, 0, true)
			i += s.length()
			X += tw(s, px) + 9 * u
func plate(x: float, y: float, hw: float, h: float, a: float) -> void:
	for s: float in [-1.0, 1.0]:
		var k := PackedColorArray([Color(.012, .03, .055, a), Color(.012, .03, .055, 0), Color(.012, .03, .055, 0), Color(.012, .03, .055, a)])
		cv.draw_polygon(PackedVector2Array([Vector2(x, y - h), Vector2(x + s * hw, y - h), Vector2(x + s * hw, y + h), Vector2(x, y + h)]), k)
## 提示卡：age＝出現多久、left＝還剩多久
func card(x: float, y: float, s: String, age: float, left: float, c: Color, px: float, a: float) -> void:
	var T := toks(s)
	var q := e3(left / .3)
	if a * q < .01:
		return
	var hw := (lw(T, px) / 2 + 22 * u) * e3(age / .26) * q
	var h := px * 1.15
	a *= clampf(q * 1.6, 0, 1)
	if hw > 1.0 and ST["ret"] != "dot":
		plate(x, y, hw * 1.15, h, .62 * a)
		var P := PackedVector2Array()
		if ST["mono"]:
			loop(P, [Vector2(x - hw, y - h), Vector2(x + hw, y - h), Vector2(x + hw, y + h), Vector2(x - hw, y + h)])
		else:
			seg(P, Vector2(x - hw, y + h), Vector2(x + hw, y + h))
			if ST["orn"]:
				seg(P, Vector2(x - hw * .8, y - h), Vector2(x + hw * .8, y - h))
			for i: float in [-1.0, 1.0]:
				seg(P, Vector2(x + i * hw, y + h), Vector2(x + i * (hw + 7 * u), y + h - 7 * u) if th["r"] else Vector2(x + i * hw, y + h - 8 * u))
			var z := 1.0 - clampf(age / .9, 0, 1)
			if z > 0:
				for i: float in [-1.0, 1.0]:
					cv.draw_rect(Rect2(x + i * hw * (1 - z) - 9 * u, y + h - 1.2 * u, 18 * u, 2.4 * u), Color(c, a * z))
		ln(P, c, a * .75, 1.2 * u)
	var n := 0
	for t in T:
		n += 1 if t[0] else (t[1] as String).length()
	line(x, y, T, px, c, a, int(n * clampf((age - .08) / .42, 0, 1) + .001), age < 6)

## 進場儀表：四層光框往深處縮，遠的框偏向航道中心；全部套在一起＝對準了
func land_gauge(x: float, y: float, L: Dictionary, a: float) -> void:
	var l: Vector3 = L["p"]
	var au: bool = L["auto"]
	var m: Color = th["m"]
	var dz := maxf(0, l.z)
	var o := Vector2(-clampf(l.x / maxf(30, dz * .3), -1, 1), clampf(l.y / maxf(20, dz * .2), -1, 1))
	var good := o.length() < .22
	var c: Color = OK if good else (m if au else th["a"])
	var k := lerpf(1.5, 1, e3(pr["land"]))
	for i in range(4):
		var f := i / 3.0
		var z := (1 - f * .72) * u * k
		var q := Vector2(48, 27) * z
		var C := Vector2(x + o.x * 30 * u * f, y + o.y * 16 * u * f)
		var lit := clampf(1 - absf(fmod(now * 1.6, 1.4) / 1.4 * 4 - i) * .9, 0, 1) if au or good else 0.0
		var s := 1.0 if i == 3 else .42
		var P := PackedVector2Array()
		for v: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
			seg(P, C + v * q, C + Vector2(v.x * (1 - s), v.y) * q)
			seg(P, C + v * q, C + Vector2(v.x, v.y * (1 - s)) * q)
		ln(P, c, a * (.38 + .5 * lit + (.15 if i == 3 else 0.0)), (1.2 + lit) * u)
	var N := Vector2(x, y)
	var D := PackedVector2Array()
	seg(D, N + Vector2(-9, 0) * u, N + Vector2(-3, 0) * u)
	seg(D, N + Vector2(3, 0) * u, N + Vector2(9, 0) * u)
	seg(D, N + Vector2(0, 3) * u, N + Vector2(0, 7) * u)
	ln(D, W, a * .9, 1.4 * u)
	if not good and not au:   # 往這邊修
		var g := o.angle()
		var X := N + Vector2(cos(g) * 60, sin(g) * 37) * u * (1 + .12 * sin(now * 8))
		poly([X + Vector2.from_angle(g) * 8 * u, X + Vector2.from_angle(g + 2.3) * 7 * u, X + Vector2.from_angle(g - 2.3) * 7 * u], c, a)
	var st := ps(L["stage"]) if au else ps("man")
	if st != pr["st"]:
		pr["st"] = st
		pr["st_t"] = now
	var q_ := now - float(pr["st_t"])
	if au:
		var w := tw(st, 11.5 * u)
		cv.draw_rect(Rect2(x - 79 * u - w, y - 16 * u, w + 10 * u, 18 * u), Color(c, a * .35 * (1 - clampf(q_ / 1.4, 0, 1))))
	tx(st.substr(0, ceili(st.length() * clampf(q_ / .5, 0, 1))), x - 74 * u, y - 7 * u, 11.5 * u, c, a, 2, true)
	tx("%d / %d m" % [int(absf(l.x)), int(absf(l.y))], x - 74 * u, y + 9 * u, 9 * u, m, a * .7, 2)
	var cl: float = pr["cl"]
	tx(dm(l.length()), x + 74 * u, y - 7 * u, 16 * u, W, a, 0, true)
	tx("%d m/s" % int(maxf(0, cl)) + ("  %d s" % ceili(l.length() / cl) if cl > 15 and l.length() / cl < 600 else ""), x + 74 * u, y + 9 * u, 9 * u, m, a * .75)
	line(x, y + 46 * u, toks(ps("toMan" if au else "toAuto")), 10.5 * u, m, a * .9, 1 << 20, not au)

## 補給儀表：八枚飛彈掛架，裝填時一枚一枚推上架
func supply_gauge(x: float, y: float, s: Dictionary, a: float) -> void:
	var fin := clampf((now - float(pr["full"])) / 1.6, 0, 1)
	var done := fin < 1
	var f: float = s["f"]
	var sh: float = 8.0 if done else s["n"] + (8 - s["n"]) * f
	var busy := f > .005
	var c: Color = OK if done else (GRN if ST["mono"] else HAMB)
	var w := 14 * u
	var x0 := x - w * 3.5
	var bl := 1.0 if busy or done else .72 + .28 * sin(now * 6)
	var P := PackedVector2Array()
	seg(P, Vector2(x0 - 13 * u, y + 13 * u), Vector2(x0 + w * 7 + 13 * u, y + 13 * u))
	for i: float in [-1.0, 1.0]:
		seg(P, Vector2(x + i * (w * 3.5 + 13 * u), y + 13 * u), Vector2(x + i * (w * 3.5 + 13 * u), y + 6 * u))
	ln(P, c, a * .55, 1.2 * u)
	P = PackedVector2Array()
	for i in range(8):
		var v := clampf(sh - i, 0, 1)
		var X := x0 + i * w
		var C := Vector2(X, y + (1 - e3(v)) * 16 * u)
		if v < 1:
			for k: float in [-1.0, 1.0]:
				seg(P, Vector2(X, y - 12 * u), Vector2(X + k * 3 * u, y - 6 * u))
				seg(P, Vector2(X + k * 3 * u, y - 6 * u), Vector2(X + k * 3 * u, y + 6 * u))
		if v > 0:
			var sw := clampf(1 - absf(fin * 11 - i) * .6, 0, 1) if done else 0.0
			poly([Vector2(0, -12), Vector2(3, -6), Vector2(3, 6), Vector2(5.4, 10), Vector2(-5.4, 10), Vector2(-3, 6), Vector2(-3, -6)].map(func(p): return C + p * u), W if sw > 0 else c, a * (.35 + .5 * v if v < 1 else .92))
	ln(P, c, a * .28 * bl, u)
	tx(ps("full" if done else ("load" if busy else "low")), x0 - 24 * u, y - 5 * u, 11.5 * u, c, a * bl, 2, true)
	tx("%d / 8" % (8 if done else int(sh)), x0 - 24 * u, y + 10 * u, 9.5 * u, W, a * .85, 2)
	var X1 := x0 + w * 7 + 24 * u
	if done:
		return
	if busy:
		tx("%d%%" % int(f * 100), X1, y - 5 * u, 15 * u, W, a, 0, true)
		return
	var dz: float = maxf(0, s["dz"])
	var cl: float = pr["cl"]
	tx("%s  %s" % [s["name"], dm(dz)], X1, y - 5 * u, 11.5 * u, W, a, 0, true)
	tx(ps("zone") + ("  %d s" % ceili(dz / cl) if cl > 25 and dz / cl < 300 else ""), X1, y + 10 * u, 9.5 * u, c, a * .85)

func warn(x: float, y: float, s: String, age: float, a: float) -> void:   # 離開戰區、鐵墓禁區
	card(x, y, s, age, 9, LK, 14 * u, a)
	var w := tw(s, 14 * u) / 2 + 34 * u
	var P := PackedVector2Array()
	for k: float in [-1.0, 1.0]:
		for i in range(3):
			if int(now * 5 + i) % 3 == 0:
				continue
			var X := Vector2(x + k * (w + (2 - i) * 9 * u), y)
			seg(P, X + Vector2(k * 5, -7) * u, X)
			seg(P, X, X + Vector2(k * 5, 7) * u)
	ln(P, LK, a, 2.2 * u)

func note_col() -> Color:
	var k: int = b.hud_note_k
	return GRN2 if ST["mono"] else (OK if k == 1 else (HAMB if k == 2 else th["m"]))

func _prompts(dt: float, A: float, c0: Vector2, P: Dictionary, inv: Quaternion) -> void:
	var R := pr
	var land := {}
	var sup := {}
	var home := false
	var T2 = null
	if not mock:
		var la = b.launch
		if la.req:
			var l: Vector3 = la.rel
			var on := l.z > -40 and Vector2(l.x, l.y).length() < 45 + maxf(0, l.z) * .30
			land = {"p": l, "auto": la.auto, "stage": "align" if not on else ("fin" if l.z < 600 else "appr")}
		T2 = P.get("supply_tgt")
		if P["need_supply"] and T2 != null and not T2.dead:
			sup = {"n": P["missiles"], "f": clampf(P["res_t"] / 2.0, 0, 1), "name": "HSS" if T2.kind == "hss" else "XIANZHOU", "dz": P["ship"].pos.distance_to(T2.pos) - T2.rad - 450.0}
		if R["was"] and not P["need_supply"] and P["missiles"] >= 8:
			R["full"] = now
		R["was"] = P["need_supply"]
		var h = la.land_home() if land.is_empty() and (P["hull"] < P["hull_max"] * .6 or P["missiles"] <= 2) else null
		home = h != null and P["ship"].pos.distance_to(h.pos) < 5000.0
	else:
		var t := fmod(now, 11.0)
		if t < 6:
			var k := pow(1 - clampf(t / 5.5, 0, 1), 2)
			land = {"p": Vector3(90 * k, -40 * k, 900 - 640 * clampf(t / 5.5, 0, 1)), "auto": t > 1.8, "stage": "align" if t < 3 else "appr"}
		else:
			sup = {"n": 2, "f": clampf((t - 7.4) / 2.2, 0, 1), "name": "HSS", "dz": maxf(0, 420 - (t - 6) * 300)}
		if R["was"] and sup.is_empty():
			R["full"] = now
		R["was"] = not sup.is_empty()
	if not land.is_empty():
		R["L"] = land
	if not sup.is_empty():
		R["S"] = sup
	var done := now - float(R["full"]) < 1.6
	R["land"] = move_toward(R["land"], 0.0 if land.is_empty() else 1.0, dt * 3.5)
	R["sup"] = move_toward(R["sup"], 1.0 if (not sup.is_empty() or done) and land.is_empty() else 0.0, dt * 3.5)
	if home and R["hint"] < .01:
		R["hint_t"] = now
	R["hint"] = move_toward(R["hint"], 1.0 if home else 0.0, dt * 3)
	var who := "L" if not land.is_empty() else ("S" if not sup.is_empty() else "")
	if who != R["who"]:
		R["who"] = who
		R["d"] = -1.0
		R["cl"] = 0.0
	if who != "":
		var d: float = (land["p"] as Vector3).length() if who == "L" else sup["dz"]
		if R["d"] != -1.0 and dt > 0:
			R["cl"] += (clampf((R["d"] - d) / dt, -900, 900) - R["cl"]) * minf(1, dt * 4)
		R["d"] = d
	if not mock and not sup.is_empty() and not done:   # 一枚一枚推上架
		var n := int(sup["n"] + (8 - sup["n"]) * sup["f"])
		if n > R["n"] and sup["f"] > .01:
			b.sfx_play("clamp", null, -17.0, .05)
		R["n"] = n
	if not mock and not sup.is_empty() and land.is_empty() and (b.walk == null or b.walk.du <= .5):
		var s := scr(T2.pos)
		var c: Color = GRN if ST["mono"] else HAMB
		var a := A * (.75 + .25 * sin(now * 6))
		if inside(s):
			var r := clampf(T2.rad / maxf(sup["dz"] + T2.rad + 450, 1) * ppr() * .5, 14 * u, 120 * u)
			var D := PackedVector2Array()
			for i in range(2):
				var Y := s.y - r - (8 + i * 7) * u + 3 * u * sin(now * 5)
				var q := (9 - i * 2) * u
				seg(D, Vector2(s.x - q, Y - q * .7), Vector2(s.x, Y))
				seg(D, Vector2(s.x, Y), Vector2(s.x + q, Y - q * .7))
			ln(D, c, a, 2 * u)
			tx(dm(maxf(0, sup["dz"])), s.x, s.y - r - 30 * u, 10 * u, c, a, 1, true)
		else:
			var v: Vector3 = inv * (T2.pos - P["ship"].pos)
			edge(c0, minf(cv.size.x, cv.size.y) * .37, Vector2(-v.x, -v.y), c, a, dm(maxf(0, sup["dz"])))
	var tg = P.get("target")
	R["y"] += ((124.0 if mock else (200.0 if b.cam_mode != 1 else (142.0 if tg != null and not tg.dead else 120.0))) - R["y"]) * minf(1, dt * 6)   # 有鎖定目標時讓開飛彈導引頭的字；追尾視角讓開自己的戰機
	layer("panel")   # 下方＝儀表，上方＝電腦短訊與警告（位置固定，眼睛知道去哪裡找）
	var y: float = c0.y + R["y"] * u
	var slot := maxf(R["land"], R["sup"])
	if slot > .01 and ST["ret"] != "dot":
		var o := Vector2(c0.x, y + 8 * u)
		var e0 := Color(.012, .03, .055, .62 * A * slot)
		for i in range(20):   # 橢圓淡底，邊緣全透明
			var p0 := o + Vector2(cos(i * TAU / 20) * 290, sin(i * TAU / 20) * 62) * u
			var p1 := o + Vector2(cos((i + 1) * TAU / 20) * 290, sin((i + 1) * TAU / 20) * 62) * u
			cv.draw_primitive(PackedVector2Array([o, p0, p1]), PackedColorArray([e0, Color(e0, 0), Color(e0, 0)]), PackedVector2Array())
	var u0 := u
	u *= 1.2
	if R["land"] > .01 and not R["L"].is_empty():
		land_gauge(c0.x, y, R["L"], A * R["land"])
	if R["sup"] > .01 and not R["S"].is_empty():
		supply_gauge(c0.x, y, R["S"], A * R["sup"])
	if R["hint"] > .01:
		var old: bool = now - float(R["hint_t"]) > 8
		line(c0.x, y + (36 if R["sup"] > .3 else 6) * u, toks(ps("land")), 11.5 * u, th["m"], A * R["hint"] * (.6 if old else .95), 1 << 20, not old)
	if mock:
		var t := fmod(now, 11.0)
		if t < 3.4:
			var i := 0 if t < 1.8 else 1
			card(c0.x, c0.y - 104 * u0, UIText.t(["CLEARED TO LAND · FOLLOW THE GATES", "AUTOPILOT HAS CONTROL"][i], b.lang), t - i * 1.8, (1.8 if i == 0 else 3.4) - t, OK if i else th["m"], 11.5 * u, A)
	else:
		var w: String = P.get("msg", "")
		if w != R["wk"]:
			R["wk"] = w
			R["wt"] = now
		if w != "":
			warn(c0.x, c0.y - 136 * u0, UIText.t(w, b.lang), now - float(R["wt"]), A)
		note_card(c0.x, c0.y - (178 if w != "" or (ST["boot"] and now - boot < 2) else 136) * u0, 12.5 * u, A)
	u = u0
	layer("")

func note_card(x: float, y: float, px: float, a: float) -> void:
	var age: float = b.gt - b.hud_note_t
	if age >= 0 and age < NOTE_D:
		card(x, y, b.hud_note_text, age, NOTE_D - age, note_col(), px, a)
## 指揮官畫面的短訊
func note_only(p: Vector2) -> void:
	_base()
	note_card(p.x, p.y, 13 * u, 1)
func _base() -> void:
	now = b.gt
	u = clampf(minf(cv.size.x, cv.size.y) / 720.0, .72, 2.4)
	var s = b.pl.get("ship") if not b.pl.is_empty() else null
	th = MONO if ST["mono"] else (IPC if s != null and s.kind == "ifgt" else JADE)
## 出擊與整備
func launch_card(p: Vector2, s: String, age: float, wait: bool, up: bool, bar_v: float, spd: float) -> void:
	_base()
	var g: Color = GRN2 if ST["mono"] else Color(1, .851, .541)
	var c: Color = g if wait else th["m"]
	card(p.x, p.y, s, age, 9, c, 15 * u, 1)
	if up:   # 油門往前推
		var P := PackedVector2Array()
		for i in range(3):
			var k := fmod(now * 1.3 + i / 3.0, 1.0)
			var Y := p.y - (24 + k * 26) * u
			var q := 9 * u * (1 - k * .5)
			if k < .85:
				seg(P, Vector2(p.x - q, Y + q * .6), Vector2(p.x, Y))
				seg(P, Vector2(p.x, Y), Vector2(p.x + q, Y + q * .6))
		ln(P, c, .9, 2 * u)
	if bar_v >= 0:
		bar(p.x - 120 * u, p.y + 28 * u, 240 * u, 6 * u, 30, bar_v, g if spd >= 0 else c, 1)
		if spd >= 0:
			tx(str(int(roundf(spd))), p.x - 4 * u, p.y + 56 * u, 26 * u, W, 1, 2, true)
			tx("m/s", p.x + 4 * u, p.y + 60 * u, 11 * u, th["m"], .8)

func _tick() -> float:
	now = b.gt
	var dt := clampf(now - last, 0.0, .1)
	last = now
	u = clampf(minf(cv.size.x, cv.size.y) / 720.0, .72, 2.4)
	return dt

func pilot() -> void:
	var dt := _tick()
	var P: Dictionary = b.pl
	var ship = P["ship"]
	var z := cv.size
	var c0 := z * .5
	th = MONO if ST["mono"] else (IPC if ship.kind == "ifgt" else JADE)
	if was != ship or now - seen > (5.0 if mock else .6):
		was = ship
		boot = now
		tgt = null
	seen = now
	var m: Color = th["m"]
	var ac: Color = th["a"]
	var rd: bool = th["r"]
	var bt := (now - boot) / 1.25
	var on := clampf(bt * 1.6, 0, 1)
	var hp: float = P["hull"] / P["hull_max"]
	var low := 1.0 - clampf(hp / .35, 0, 1)
	var hurt := clampf(1.0 - (now - float(P["last_hit"])) / .38, 0, 1)
	var gl := maxf(hurt, low * .7 if low > 0 and sin(now * 1.7) + sin(now * 4.1) > 1.55 else 0.0)
	var A := on * (1.0 - gl * .45 * randf())
	var pxr := ppr()
	if float(P["fire_cd"]) > fcd + .03:
		kick = 1.0
	fcd = P["fire_cd"]
	kick *= exp(-dt * 11.0)
	off = Vector2(randf_range(-7, 7), randf_range(-3, 3)) * gl * u if gl > .05 else Vector2.ZERO
	var pw: Vector3 = P["w"]
	plx_step(dt, pw.x, pw.y, pw.z, (P["vel"] as Vector3).length(), float(P["last_hit"]))
	if ST["glass"]:
		layer("glass")
		glass(on)
	layer("")
	var inv: Quaternion = (ship.q as Quaternion).inverse()
	var fwd: Vector3 = ship.q * Vector3(0, 0, 1)
	var pos: Vector3 = ship.pos
	var vel: Vector3 = P["vel"]
	var T = P["target"] if P["target"] != null and not P["target"].dead else null
	if T != tgt:
		tgt = T
		lt = now
		prev_d = -1.0
	var td := 0.0
	var sol := false
	var ls := Vector2.INF
	if T != null:
		td = pos.distance_to(T.pos)
		clo = lerpf(clo, clampf((prev_d - td) / dt, -900, 900), minf(1, dt * 5)) if prev_d >= 0 and dt > 0 else (0.0 if prev_d < 0 else clo)
		prev_d = td
		var lead: Vector3 = b.lead_point(pos, T, 1900.0)
		sol = (lead - pos).normalized().dot(fwd) > .985 and lead.distance_to(pos) < GUN_RANGE + vel.length() * .13 + T.rad
		ls = scr(lead)
	# 敵機標記、威脅
	var cand: Array = []
	var thr: Array = []
	var pool: Array = b.enemies
	if not mock and b.core != null and b.core_n > 0:   # Build 94：先由原生核心挑出範圍內的
		pool = []
		for i in b.core.around(pos, 1, maxf(float(ST["mkd"]) * 1.6, float(ST["thr"]))):
			pool.append(b.core_ships[i])
		if b.swarm != null:   # 蟲群：只標眼前最近的幾隻，其餘看雷達
			for id in b.core.swarm_near(pos + fwd * 260.0, 1500.0, 9):
				var bg = b.swarm.ref_of(id)
				if bg != null:
					pool.append(bg)
		if P["suggest"] != null and not P["suggest"].dead and not pool.has(P["suggest"]):
			pool.append(P["suggest"])
	for e in pool:
		if e.dead:
			continue
		var d := pos.distance_to(at(e))
		if d < ST["mkd"] or e == P["suggest"] or (e.d["hp"] > 1000.0 and d < ST["mkd"] * 1.6):
			cand.append([d, e])
		if e.tgt == ship and d < ST["thr"] and e.d["cls"] == "fgt":
			thr.append([d, e])
	cand.sort_custom(func(p, q): return p[0] < q[0])
	thr.sort_custom(func(p, q): return p[0] < q[0])
	var n := 0
	var far := PackedVector2Array()
	var near := PackedVector2Array()
	var bigs := PackedVector2Array()
	for q in cand:
		var e = q[1]
		var d: float = q[0]
		if e == T:
			continue
		var s := scr(at(e))
		if not inside(s, 40):
			continue
		var sg: bool = e == P["suggest"]
		n += 1
		if n > ST["mk"] and not sg:
			continue
		var r := clampf(e.rad / d * pxr, 6 * u, 150 * u)
		var fa := clampf(1.15 - d / 6000.0, .25, .95) * A
		if e.d["hp"] > 1000.0:
			frame(bigs, s, r, 0, .7)
			if (r > 26 * u or d < 2500) and not (s.x < 250 * u and s.y > z.y - 170 * u):
				tx(str(e.d["name"]).to_upper() + "  " + dm(d), s.x, s.y + r * 1.25 + 12 * u, 9.5 * u, E, fa, 1)
				bar(s.x - 30 * u, s.y + r * 1.25 + 20 * u, 60 * u, 3 * u, 12, e.hp / e.hp_max, E, fa)
		else:
			var hot: bool = e.tgt == ship and d < 1800.0
			var k := clampf(1.3 - d / 4500.0, .5, 1) * 6 * u
			for i in range(2 if hot else 1):
				var o := s + Vector2(0, -r - (5 + 6 * i) * u)
				seg(near if hot else far, o + Vector2(-k, -k), o)
				seg(near if hot else far, o, o + Vector2(k, -k))
		if sg:
			var o := s + Vector2(0, -r - 16 * u)
			var D := PackedVector2Array()
			loop(D, [o + Vector2(0, -7) * u, o + Vector2(7, 0) * u, o + Vector2(0, 7) * u, o + Vector2(-7, 0) * u])
			ln(D, OK, A, 1.6 * u)
			tx("AWACS", o.x, o.y - 16 * u, 9.5 * u, OK, A, 1)
	ln(bigs, E, A * .65, 1.2 * u)
	ln(far, E, A * .75, 1.4 * u)
	ln(near, LK, A * (.75 + .25 * sin(now * 14)), 2.4 * u)
	for a in (b.allies if mock or not ST["radar"] else b.bigs()):   # 友軍旗艦
		if a.dead or a.side != 0 or not ST["radar"] or (not ST["orn"] and a.kind != "hss") or not a.kind in ["hss", "moon", "xzd", "awacs"]:
			continue
		var s := scr(a.pos)
		var d := pos.distance_to(a.pos)
		if s == Vector2.INF or d < a.rad * 1.2 or (not ST["orn"] and s.distance_to(c0) < 120 * u):
			continue
		tx({"hss": "HSS", "moon": "SCREWLLUM", "xzd": "XIANZHOU", "awacs": "IPC SID"}[a.kind], s.x, s.y - 14 * u, 10 * u, Color(.561, .902, 1) if a.kind == "awacs" else Color(1, .851, .541), A * .85, 1, true)
		tx(dm(d), s.x, s.y - 2 * u, 9 * u, W, A * .55, 1)
	if b.tomb_on:
		var s := scr(b.TOMB_POS + Vector3(0, 800, 0))
		if s != Vector2.INF:
			tx("IRONTOMB · " + dm(pos.distance_to(b.TOMB_POS)), s.x, s.y - 6, 11 * u, Color(1, .353, .471), A * .9, 1, true)
	var N: Vector2 = b.nose_c if b.nose_c != Vector2.ZERO else c0
	if inside(N, 200):
		_nose(N, dt, P, T, td, sol, thr, inv, fwd, vel, bt, A, pxr, m, ac, rd)
	if ST["vel"] and vel.length() > 8.0:   # 速度向量
		var v := scr((Vector3.ZERO if mock else b.cam.global_position) + vel.normalized() * 500.0)
		if v != Vector2.INF:
			var D := PackedVector2Array()
			arc(D, v, 5 * u, 0, TAU)
			seg(D, v + Vector2(-15, 0) * u, v + Vector2(-5, 0) * u)
			seg(D, v + Vector2(5, 0) * u, v + Vector2(15, 0) * u)
			seg(D, v + Vector2(0, -5) * u, v + Vector2(0, -11) * u)
			ln(D, ac, A * .8, 1.4 * u)
	if T != null:
		var s := scr(T.pos)
		if inside(s):
			lock_box(T, s, clampf(T.rad / maxf(td, 1) * pxr, 15 * u, 170 * u), td, lt, sol, "%+d" % int(clo))
			if ls != Vector2.INF and now - lt > .4:
				var c := LK if sol else ac
				var D := PackedVector2Array()
				var L := s.distance_to(ls)
				var dr := (ls - s) / maxf(L, 1)
				for i in range(int(L / (8 * u)) if ST["line"] else 0):
					seg(D, s + dr * i * 8 * u, s + dr * (i * 8 + 4) * u)
				ln(D, c, A * .55, u)
				D = PackedVector2Array()
				pip(D, ls, 8 * u)
				ln(D, c, A, 1.8 * u)
				cv.draw_circle(ls, 1.8 * u, Color(c, A))
		else:
			var d: Vector3 = inv * (T.pos - pos)
			edge(c0, minf(z.x, z.y) * .37, Vector2(-d.x, -d.y), ac, A, dm(td))
	if ST["boot"] and bt < 1.5:
		var fa := clampf(bt * 3, 0, 1) * clampf((1.5 - bt) * 3, 0, 1)
		tx(th["n"], N.x, N.y - 128 * u, 12 * u, m, fa, 1, true)
		tx("CALIBRATING %d%%" % int(bt / .8 * 100) if bt < .8 else "ONLINE", N.x, N.y - 112 * u, 9.5 * u, ac if bt < .8 else OK, fa, 1)
	hit_mark(N)
	_prompts(dt, A, c0, P, inv)
	layer("panel")
	# 左下：機體狀態
	var sh: float = P["shield"] / P["shield_max"]
	if ST["panel"] == 2:
		_panel(P, ship, hp, sh, low, on, m, ac)
	else:   # 精簡：兩條細條＋飛彈格；極簡款平常不顯示，受傷、開火、缺彈才出現
		var a := on * (.92 if ST["panel"] == 1 else clampf(maxf(maxf(1.0 - (now - float(P["last_hit"]) - 3.0), 1.0 - (now - float(b.msl_t) - 2.5)), 1.0 if hp < .5 or P["need_supply"] else 0.0), 0, 1))
		if a > .01:
			var w := 116 * u
			var X := 24.0
			var Y := z.y - 44 * u
			var c := LK if hp < .35 else m
			cv.draw_rect(Rect2(X, Y - 9 * u, w, 3 * u), Color(BL, a * .18))
			cv.draw_rect(Rect2(X, Y - 9 * u, w * clampf(sh, 0, 1), 3 * u), Color(BL, a))
			cv.draw_rect(Rect2(X, Y - 3 * u, w, 5 * u), Color(c, a * .18))
			cv.draw_rect(Rect2(X, Y - 3 * u, w * clampf(hp, 0, 1), 5 * u), Color(c, a * (.7 + .3 * sin(now * 12) if hp < .35 else 1.0)))
			tx(str(int(roundf(hp * 100))), X + w + 9 * u, Y - 3 * u, 13 * u, LK if hp < .35 else W, a, 0, true)
			var mc := LK if P["need_supply"] and sin(now * 8) > 0 else ac
			for i in range(8):
				cv.draw_rect(Rect2(X + i * 9 * u, Y - 23 * u, 4 * u, 8 * u), Color(mc, a * (.95 if i < P["missiles"] else .18)))
	if b.radar_on and ST["radar"]:
		_radar(Vector2(z.x - 88 * u, z.y - 100 * u), (64 if ST["panel"] == 2 else 54) * u, ship, T, inv, on, m, ac, rd)
	layer("")
	if gl > .05:
		for i in range(5):
			cv.draw_rect(Rect2(0, z.y * (sin(now * 37 + i * 91) * .5 + .5), z.x, (1 + 5 * randf()) * u), Color(m, .10 * gl))
	off = Vector2.ZERO
	cv.draw_set_transform(Vector2.ZERO)

func _panel(P: Dictionary, ship, hp: float, sh: float, low: float, on: float, m: Color, ac: Color) -> void:
	var z := cv.size
	var q := 40 * u
	var o := Vector2(22 + q, z.y - 44 - q)
	var x := o.x + q + 16 * u
	cv.draw_polygon(PackedVector2Array([Vector2(0, o.y - q - 26 * u), Vector2(230 * u, o.y - q - 26 * u), Vector2(230 * u, o.y + q + 14 * u), Vector2(0, o.y + q + 14 * u)]), PackedColorArray([Color(.01, .03, .055, .66 * on), Color(.01, .03, .055, 0), Color(.01, .03, .055, 0), Color(.01, .03, .055, .66 * on)]))
	var hc := LK if hp < .35 else (Color(1, .784, .353) if hp < .65 else m)
	var pts: Array = (SIL[ship.kind] if SIL.has(ship.kind) else SIL["fgt"]).map(func(v): return o + Vector2(v[0], v[1]) * q * .72)
	var S := PackedVector2Array()
	loop(S, pts)
	ln(S, hc, on * .9, 1.3 * u)
	var hk := clampf(1.0 - (now - float(P["last_hit"])) / .5, 0, 1)
	garc(o, q, -PI / 2, PI * 1.5, 24, sh, (2.6 + hk * 3) * u, Color(.784, .902, 1) if hk > 0 and sh > 0 else BL, on)
	tx("SHD", x, o.y - 26 * u, 9 * u, BL, on * .8)
	tx(str(int(roundf(sh * 100))), x + 30 * u, o.y - 26 * u, 14 * u, W, on, 0, true)
	tx("HUL", x, o.y - 7 * u, 9 * u, LK if hp < .35 else m, on * .8)
	tx(str(int(roundf(hp * 100))), x + 30 * u, o.y - 7 * u, 14 * u, LK if hp < .35 else W, on, 0, true)
	var mc := LK if P["need_supply"] and sin(now * 8) > 0 else ac
	for i in range(8):
		var X := x + i * 9 * u
		var Y := o.y + 14 * u
		poly([Vector2(X + 2.5 * u, Y - 7 * u), Vector2(X + 5 * u, Y - 3 * u), Vector2(X + 5 * u, Y + 6 * u), Vector2(X, Y + 6 * u), Vector2(X, Y - 3 * u)], mc, on * (.95 if i < P["missiles"] else .18))
	tx("MSL", x + 76 * u, o.y + 14 * u, 9 * u, ac, on * .8)
	if low > 0:
		tx("HULL CRITICAL", x, o.y + 32 * u, 10.5 * u, LK, on * (.55 + .45 * sin(now * 12)), 0, true)

func _nose(N: Vector2, _dt: float, P: Dictionary, T, td: float, sol: bool, thr: Array, inv: Quaternion, fwd: Vector3, vel: Vector3, bt: float, A: float, pxr: float, m: Color, ac: Color, rd: bool) -> void:
	var o := e3(bt)
	var rc := LK if sol else m
	var D := PackedVector2Array()
	# 姿態梯：以戰場水平面為準
	layer("ladder")
	if ST["ladder"] and absf(fwd.y) < .96 and bt > .5:
		var pit := rad_to_deg(asin(fwd.y))
		var fw := Vector3(fwd.x, 0, fwd.z).normalized()
		var rt := Vector3(-fw.z, 0, fw.x)
		var cp := Vector3.ZERO if mock else b.cam.global_position as Vector3
		for p in range(int(ceilf((pit - 24) / 10)) * 10, int(pit + 24) + 1, 10):
			if absi(p) > 80:
				continue
			var fa := A * .42 * clampf(1.25 - absf(p - pit) / 22.0, 0, 1)
			var L: Array = []
			for s in [-13.0, -8.5, 8.5, 13.0]:
				L.append(scr(cp + (fw * cos(deg_to_rad(p)) + rt * tan(deg_to_rad(s)) + Vector3(0, sin(deg_to_rad(p)), 0)) * 3000.0))
			if L.has(Vector2.INF):
				continue
			D = PackedVector2Array()
			for k in [0, 2]:
				if p < 0:
					for i in range(3):
						seg(D, (L[k] as Vector2).lerp(L[k + 1], i / 3.0), (L[k] as Vector2).lerp(L[k + 1], i / 3.0 + .19))
				else:
					seg(D, L[k], L[k + 1])
			ln(D, m, fa, u)
			if p != 0:
				tx(str(absi(p)), L[3].x + 10 * u, L[3].y, 9 * u, m, fa * 1.5)
	layer("")
	# 機砲準心
	cv.draw_circle(N, 1.9 * u, Color(rc, A))
	var r1 := (19 + kick * 7) * u * lerpf(2.2, 1, o)
	D = PackedVector2Array()
	if ST["ret"] == "dot":
		for v: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1)]:
			seg(D, N + v * r1 * .62, N + v * (r1 * .62 + 6 * u))
	elif ST["ret"] == "jet":
		arc(D, N, r1 * 1.25, 0, TAU)
		for i in range(4):
			var v := Vector2.from_angle(i * PI / 2)
			seg(D, N + v * r1 * 1.25, N + v * (r1 * 1.25 + 9 * u))
		if T != null:   # 粗弧＝目標距離，縮到底就是貼近了
			var Q := PackedVector2Array()
			arc(Q, N, r1 * 1.25 - 4 * u, -PI / 2, -PI / 2 + TAU * clampf(td / 2400.0, .02, 1))
			ln(Q, rc, A, 3.4 * u)
	elif rd:
		for i in range(4):
			var c := i * PI / 2 + PI / 4
			arc(D, N, r1, c - .5, c + .5)
			if not ST["orn"]:
				continue
			var X := N + Vector2.from_angle(i * PI / 2) * (r1 + 9 * u)
			poly([X + Vector2(0, -3) * u, X + Vector2(3, 0) * u, X + Vector2(0, 3) * u, X + Vector2(-3, 0) * u], ac, A * .95)
	else:
		var Q := PackedVector2Array()
		for v: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
			var c: Vector2 = N + v * r1 * .82
			seg(D, c, c - Vector2(v.x * 7 * u, 0))
			seg(D, c, c - Vector2(0, v.y * 7 * u))
		for i in range(4 if ST["orn"] else 0):
			var h := (2.5 if i % 2 else 5.0) * u
			for s in [-1, 1]:
				var X: float = N.x + s * (r1 + (6 + i * 6) * u)
				seg(Q, Vector2(X, N.y - h), Vector2(X, N.y + h))
		ln(Q, ac, A * .8, 1.4 * u)
	ln(D, rc, A * (.55 if ST["ret"] == "dot" and not sol else 1.0), (1.5 if ST["ret"] != "theme" else 2.0) * u)
	var full: bool = ST["arcs"] > 1
	garc(N, 50 * u, PI * .80, PI * 1.20, 14, P["heat"] / 100.0, (3.0 if full else 2.2) * u, LK if P["heat"] < 20.0 else ac, A * o * (.95 if full else clampf((92.0 - P["heat"]) / 14.0, 0, .9)))
	garc(N, 50 * u, PI * .20, -PI * .20, 14, P["energy"] / 100.0, (3.0 if full else 2.2) * u, Color.WHITE if P["boost"] else OR, A * o * (.95 if full else (.9 if P["boost"] else clampf((92.0 - P["energy"]) / 14.0, 0, .9))))
	if P["heat"] < 20.0:
		tx("CAP LOW", N.x - 60 * u, N.y, 9 * u, LK, A * (.6 + .4 * sin(now * 18)), 2, true)
	if T != null and ST["ring"]:   # 自動修正圈：前置點在圈內、距離夠近就會中
		D = PackedVector2Array()
		var k := 24 if rd else 36
		for i in range(k):
			var c := i * TAU / k + (now * .06 if rd else 0.0)
			arc(D, N, ASSIST * pxr, c, c + TAU / k * (.55 if rd else .18))
		ln(D, rc, A * (.5 if sol else .2), u)
	if sol and ST["tag"] == 0:
		D = PackedVector2Array()
		arc(D, N, r1 * .62 + 12 * u, 0, TAU)
		ln(D, LK, A * .9, 2 * u)
	elif sol:
		D = PackedVector2Array()
		var q := (66 + 5 * sin(now * 15)) * u
		for s in [-1.0, 1.0]:
			seg(D, N + Vector2(s * (q + 9 * u), -9 * u), N + Vector2(s * q, 0))
			seg(D, N + Vector2(s * q, 0), N + Vector2(s * (q + 9 * u), 9 * u))
		ln(D, LK, A, 2.6 * u)
		tx("SHOOT", N.x, N.y + 74 * u, 13 * u, LK, A * (.7 + .3 * sin(now * 15)), 1, true)
	# 威脅環：正在咬你的敵機方位
	var six := false
	for i in range(mini(6, thr.size())):
		var d: float = thr[i][0]
		var v: Vector3 = inv * (at(thr[i][1]) - P["ship"].pos)
		six = six or (v.z < 0 and d < minf(900.0, ST["thr"]))
		var a := atan2(-v.y, -v.x)
		var w := lerpf(.26, .10, clampf(d / 1800.0, 0, 1))
		D = PackedVector2Array()
		arc(D, N, 84 * u, a - w, a + w)
		ln(D, LK, A * (1.1 - d / float(ST["thr"])) * (.75 + .25 * sin(now * 20) if d < 800 else .8), 4 * u)
	if six:
		tx("CHECK SIX", N.x, N.y - 98 * u, 11 * u, LK, A * (.65 + .35 * sin(now * 14)), 1, true)
	# 速度帶（左）、目標距離帶（右）
	layer("tape")
	var sp := vel.length()
	if ST["tape"] < 2:
		if ST["tape"] == 1:
			var fa := A * clampf(bt * 2 - .8, 0, 1)
			tx(str(int(roundf(sp))), N.x - 128 * u, N.y, 15 * u, W, fa * .95, 2, true)
			tx("AFTERBURN" if P["boost"] else ("M/S" if P["assist"] else "FA-OFF"), N.x - 128 * u, N.y + 14 * u, 8.5 * u, OR if P["boost"] else m, fa * .75, 2)
			if T != null:
				tx(dm(td), N.x + 128 * u, N.y, 15 * u, LK if sol else W, fa * .95, 0, true)
				tx("%+d" % int(clo), N.x + 128 * u, N.y + 14 * u, 8.5 * u, m, fa * .75)
		layer("")
		_seeker(N, P, T, A, m, ac)
		return
	var bx := N.x - 210 * u
	var by := N.y
	var X2 := N.x + 210 * u
	var hh := 74 * u
	var ta := A * clampf(bt * 2 - .8, 0, 1)
	D = PackedVector2Array()
	for v in range(maxi(0, int(ceilf((sp - 74) / 10)) * 10), int(sp + 74) + 1, 10):
		var Y := by - (v - sp) * u
		seg(D, Vector2(bx, Y), Vector2(bx - (11 if v % 50 == 0 else 5) * u, Y))
		if v % 50 == 0 and absf(v - sp) > 13:
			tx(str(v), bx - 15 * u, Y, 9 * u, m, ta * .7, 2)
	seg(D, Vector2(bx, by - hh), Vector2(bx, by + hh))
	ln(D, m, ta * .6, u)
	cv.draw_rect(Rect2(bx - 56 * u, by - 10 * u, 50 * u, 20 * u), Color(.016, .04, .063, .62 * ta))
	D = PackedVector2Array()
	loop(D, [Vector2(bx, by), Vector2(bx - 6 * u, by - 10 * u), Vector2(bx - 56 * u, by - 10 * u), Vector2(bx - 56 * u, by + 10 * u), Vector2(bx - 6 * u, by + 10 * u)])
	ln(D, m, ta, 1.2 * u)
	tx(str(int(roundf(sp))), bx - 12 * u, by, 13 * u, W, ta, 2, true)
	tx("M/S", bx - 34 * u, by + hh + 11 * u, 8.5 * u, m, ta * .7, 1)
	tx("AFTERBURN" if P["boost"] else ("THR %d" % int(P["thr"] * 100) if P["assist"] else "FA-OFF"), bx - 34 * u, by - hh - 11 * u, 9 * u, OR if P["boost"] else (m if P["assist"] else LK), ta * .9, 1)
	var ty: float = by + hh - float(P["thr"]) * hh * 2
	poly([Vector2(bx + 3 * u, ty), Vector2(bx + 10 * u, ty - 4 * u), Vector2(bx + 10 * u, ty + 4 * u)], ac, ta)
	var ry := func(d: float) -> float: return by + hh - clampf(d / 2400.0, 0, 1) * hh * 2
	D = PackedVector2Array()
	seg(D, Vector2(X2, by - hh), Vector2(X2, by + hh))
	for d in range(0, 2401, 200):
		seg(D, Vector2(X2, ry.call(d)), Vector2(X2 + (11 if d % 800 == 0 else 5) * u, ry.call(d)))
	ln(D, m, ta * (.6 if T != null else .25), u)
	cv.draw_rect(Rect2(X2 - 5 * u, ry.call(GUN_RANGE), 3 * u, ry.call(0) - ry.call(GUN_RANGE)), Color(LK if sol else ac, ta * (.38 if T != null else .12)))
	tx("GUN", X2 - 9 * u, ry.call(GUN_RANGE / 2), 8 * u, ac, ta * (.8 if T != null else .3), 2)
	if T == null:
		tx("NO LOCK", X2 + 14 * u, by, 9.5 * u, m, ta * .5)
		layer("")
		return
	var Y: float = ry.call(td)
	D = PackedVector2Array()
	for s in [-6.0, 6.0]:
		seg(D, Vector2(X2 + 2 * u, Y), Vector2(X2 + 11 * u, Y + s * u))
		seg(D, Vector2(X2 + 11 * u, Y + s * u), Vector2(X2 + 66 * u, Y + s * u))
	ln(D, LK if sol else ac, ta, 1.6 * u)
	tx(dm(td), X2 + 14 * u, Y, 10.5 * u, W, ta, 0, true)
	tx("%s %d" % ["+" if clo >= 0 else "-", absi(int(clo))], X2 + 14 * u, by + hh + 11 * u, 9.5 * u, OK if clo >= 0 else OR, ta)
	layer("")
	_seeker(N, P, T, A, m, ac)

func _seeker(N: Vector2, P: Dictionary, T, A: float, m: Color, ac: Color) -> void:   # 飛彈導引頭
	if T == null:
		return
	var D := PackedVector2Array()
	var my := N.y + 100 * u
	if P["missiles"] > 0 and not ST["seek"]:
		pass
	elif P["missiles"] > 0:
		var ok: bool = P["msl_cd"] <= 0.0
		var g := Vector2(N.x - 46 * u, my)
		D = PackedVector2Array()
		loop(D, [g + Vector2(0, -5) * u, g + Vector2(5, 0) * u, g + Vector2(0, 5) * u, g + Vector2(-5, 0) * u])
		ln(D, ac if ok else m, A * .9, 1.4 * u)
		if ok:
			cv.draw_circle(g, 2 * u, Color(ac, A))
		tx("SEEKER LOCKED" if ok else "CYCLING", N.x - 35 * u, my, 9.5 * u, ac if ok else m, A * .85)
	else:
		tx("NO MISSILES", N.x, my, 9.5 * u, LK, A * .8, 1)
	if now - float(b.msl_t) < 10.0:
		var eta := 1e9
		for q in b.shots:
			if q.homing and q.src == P["ship"] and q.tgt == T:
				eta = minf(eta, q.pos.distance_to(T.pos) / maxf(200.0, q.spd))
		if eta < 20.0:
			tx("IMPACT %.1f" % eta, N.x, my + 15 * u, 10 * u, LK, A, 1, true)

func _radar(c: Vector2, r: float, ship, T, inv: Quaternion, on: float, m: Color, ac: Color, rd: bool) -> void:
	var rg := 6000.0
	var rim: Array = []
	for i in range(40 if rd else 8):
		rim.append(c + Vector2.from_angle((i + .5) * TAU / (40 if rd else 8)) * r * (1.0 if rd else 1.06))
	poly(rim, Color(.016, .04, .07), .58 * on)
	var sw := fmod(now * 1.6, TAU)
	for i in range(10 if ST["orn"] else 0):
		poly([c, c + Vector2.from_angle(sw - i * .07) * r * .98, c + Vector2.from_angle(sw - (i + 1) * .07) * r * .98], m, on * .11 * (1 - i / 10.0))
	var P := PackedVector2Array()
	if rd:
		for i in range(4):
			arc(P, c, r, i * TAU / 4 + .12, (i + 1) * TAU / 4 - .12)
	else:
		loop(P, rim)
	ln(P, m, on * .65, 1.4 * u)
	P = PackedVector2Array()
	arc(P, c, r * .5, 0, TAU)
	seg(P, c, c + Vector2.from_angle(-PI / 2 - .55) * r)
	seg(P, c, c + Vector2.from_angle(-PI / 2 + .55) * r)
	ln(P, m, on * .22, u)
	var bk := {}   # 同色同大小的點合成一次畫
	var nat: bool = not mock and b.core != null and b.core_n > 0
	if nat:   # Build 94：雷達點由原生核心計算（算式同下）
		var R: Array = b.core.radar(ship.pos, Basis(inv), rg, c, r, u, ship.slot)
		for k in range(4):
			if (R[k] as PackedVector2Array).size() > 0:
				var big := k > 1
				cv.draw_multiline(R[k], (Color(GRN, .45 * on) if ST["mono"] else Color(.471, .863, 1, .9 * on)) if k % 2 == 0 else Color(E if not ST["mono"] else GRN2, on), (4.0 if big else 2.0) * u)
	for list in ([[T] if T != null else []] if nat else [b.allies, b.enemies]):
		for e in list:
			if e.dead or e == ship:
				continue
			var v: Vector3 = inv * (e.pos - ship.pos)
			var d := v.length()
			if d > rg:
				continue
			var p := c - Vector2(v.x, v.z) * (sqrt(d / rg) / maxf(d, 1.0) * r)
			var big: bool = e.d["hp"] > 1000.0
			var hw := (2.0 if big else 1.0) * u
			var k: int = e.side + (2 if big else 0)
			if not bk.has(k):
				bk[k] = [PackedVector2Array(), (Color(GRN, .45 * on) if ST["mono"] else Color(.471, .863, 1, .9 * on)) if e.side == 0 else Color(E if not ST["mono"] else GRN2, on), hw * 2]
			if not nat:
				bk[k][0].append(p - Vector2(hw, 0))
				bk[k][0].append(p + Vector2(hw, 0))
			if e == T:
				P = PackedVector2Array()
				arc(P, p, 6 * u, 0, TAU)
				ln(P, ac, on, 1.3)
	for q in (bk.values() if not nat else []):
		cv.draw_multiline(q[0], q[1], q[2])
	poly([c + Vector2(0, -5) * u, c + Vector2(3.5, 4) * u, c + Vector2(-3.5, 4) * u], Color.WHITE, on)
	tx("6 KM", c.x, c.y + r + 10 * u, 8.5 * u, m, on * .6, 1)

## ───── 砲手：戰艦火控 ─────
func gunner() -> void:
	var dt := _tick()
	var sh = b.gun_ship
	var z := cv.size
	var c := z * .5
	var T = b.gun_tgt if b.gun_tgt != null and not b.gun_tgt.dead else null
	th = MONO if ST["mono"] else (ICE if sh.kind == "hss" else (IPC if sh.kind == "ipc" else JADE))
	var m: Color = th["m"]
	var ac: Color = th["a"]
	var zoom: float = 62.0 / b.gun_fov
	var pxr := ppr()
	if was != sh or now - seen > (5.0 if mock else .6):
		was = sh
		boot = now
		gtgt = null
	seen = now
	if T != gtgt:
		gtgt = T
		glt = now
	var bt := (now - boot) / 1.25
	var on := clampf(bt * 1.6, 0, 1)
	var o := e3(bt)
	var dist: float = sh.pos.distance_to(T.pos) if T != null else 0.0
	var tomb: bool = T != null and T.is_tomb
	var rng: float = b.gun_reach(sh, T) if T != null else 1.0
	var sol: bool = T != null and dist < rng
	var rc: Color = LK if sol else (Color(1, .69, .29) if T != null else m)
	if b.gun_bcd > bcd + .2:
		kick = 1.0
	bcd = b.gun_bcd
	kick *= exp(-dt * 4.5)
	var vg := clampf((zoom - 1.15) / 1.6, 0, 1)   # 拉近時變成瞄準鏡
	var P := PackedVector2Array()
	if vg > .02:
		var R := minf(z.x, z.y) * .5
		var far := z.length() * .56
		for k in range(3):
			var ra: float = [R * .82, R * .98, R * 1.2][k]
			var rb: float = [R * .98, R * 1.2, far][k]
			var a0: float = [0.0, .55, .70][k] * vg
			var a1: float = [.55, .70, .86][k] * vg
			for i in range(48):
				var d0 := Vector2.from_angle(i * TAU / 48)
				var d1 := Vector2.from_angle((i + 1) * TAU / 48)
				cv.draw_polygon(PackedVector2Array([c + d0 * ra, c + d1 * ra, c + d1 * rb, c + d0 * rb]), PackedColorArray([Color(0, 0, 0, a0), Color(0, 0, 0, a0), Color(0, 0, 0, a1), Color(0, 0, 0, a1)]))
		arc(P, c, R * .90, 0, TAU)
		ln(P, m, vg * .3, 1.4 * u)
	var pf := 1.1 / dt if dt > 0.0 else 0.0
	plx_step(dt, -(b.gun_p - pp) * pf, angle_difference(ph, b.gun_h) * pf, 0, 0, now if kick > .97 else phit)
	ph = b.gun_h
	pp = b.gun_p
	layer("glass")
	if ST["glass"]:
		glass(on)
	layer("tape")
	if ST["comp"]:
		compass(c.x, 104 * u, 330 * u, -b.gun_h, on)
	layer("")
	# 方位環：跟著砲口轉
	var R1 := 132 * u * lerpf(1.7, 1, o)
	P = PackedVector2Array()
	for i in range(72 if ST["bear"] else 0):
		var d := Vector2.from_angle(i * TAU / 72 + b.gun_h)
		seg(P, c + d * (R1 + 12 * u), c + d * (R1 + (12 + (13 if i % 9 == 0 else (7 if i % 3 == 0 else 4))) * u))
	ln(P, m, on * .38, u)
	# 主砲（左弧）、飛彈（右弧）的裝填
	var D: Dictionary = sh.d
	var beam: bool = D.has("beam")
	var rb := 1.0 - clampf(b.gun_bcd / (float(D["beam"]["cd"]) * .7), 0, 1) if beam else 0.0
	var rm := 1.0 - clampf(b.gun_mcd / (float(D["msl"].get("cd", 5.0)) * .8 if D.has("msl") else 4.8), 0, 1)
	var rr := R1 + kick * 10 * u
	if beam:
		garc(c, rr, PI * .70, PI * 1.30, 26, rb, (5 if ST["orn"] else 3) * u, ac if rb >= 1 else m, on * (.85 + .15 * sin(now * 6) if rb >= 1 else .8))
	if beam and ST["lab"]:
		tx(UIText.t("MAIN CANNON", b.lang), c.x - R1 - 34 * u, c.y - 8 * u, 11 * u, ac, on * .9, 2, true)
		tx("READY" if rb >= 1 else "%.1fs" % maxf(0, b.gun_bcd), c.x - R1 - 34 * u, c.y + 8 * u, 10 * u, OK if rb >= 1 else W, on * .85, 2)
	garc(c, rr, PI * .30, -PI * .30, 26, rm, (5 if ST["orn"] else 3) * u, OR if rm >= 1 else m, on * .85)
	if ST["lab"]:
		tx(UIText.t("MISSILES", b.lang), c.x + R1 + 34 * u, c.y - 8 * u, 11 * u, OR, on * .9, 0, true)
		tx("READY" if rm >= 1 else "%.1fs" % maxf(0, b.gun_mcd), c.x + R1 + 34 * u, c.y + 8 * u, 10 * u, OK if rm >= 1 else W, on * .85)
	# 準心：中心點、內環、密位刻度（跟倍率縮放）
	cv.draw_circle(c, 2 * u, Color(rc, on))
	var r2 := (24 + kick * 16) * u * lerpf(2, 1, o)
	P = PackedVector2Array()
	if th["r"]:
		for i in range(4):
			arc(P, c, r2, i * PI / 2 + PI / 4 - .55, i * PI / 2 + PI / 4 + .55)
	else:
		frame(P, c, r2 * .86, 0, 1)
	ln(P, rc, on, 2 * u)
	P = PackedVector2Array()
	for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		seg(P, c + d * (r2 + 8 * u), c + d * (R1 * .86 if ST["orn"] or ST["mono"] else r2 + 24 * u))
	ln(P, rc, on * .85, 1.4 * u)
	P = PackedVector2Array()
	for i in range(1, 14 if ST["orn"] or ST["mono"] else 1):
		var q := .01 * pxr * i
		if q < r2 + 10 * u or q > R1 * .84:
			continue
		var l := (6 if i % 5 == 0 else 3) * u
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			seg(P, c + d * q + d.orthogonal() * l, c + d * q - d.orthogonal() * l)
	ln(P, rc, on * .6, u)
	tx("x%.1f" % zoom, c.x + R1 * .5, c.y + R1 * .62, 10 * u, m, on * .8)
	if ST["elev"]:   # 俯仰帶（右側）
		layer("tape")
		var x := c.x + 268 * u
		var p0 := rad_to_deg(b.gun_p)
		P = PackedVector2Array()
		seg(P, Vector2(x, c.y - 84 * u), Vector2(x, c.y + 84 * u))
		for p in range(int(ceilf((p0 - 28) / 5)) * 5, int(p0 + 28) + 1, 5):
			var Y := c.y - (p - p0) * 3 * u
			seg(P, Vector2(x, Y), Vector2(x + (10 if p % 10 == 0 else 5) * u, Y))
			if p % 10 == 0 and absf(p - p0) < 26:
				tx("%+d" % p if p != 0 else "0", x + 15 * u, Y, 9 * u, m, on * .7)
		ln(P, m, on * .5, u)
		poly([Vector2(x - 2 * u, c.y), Vector2(x - 9 * u, c.y - 5 * u), Vector2(x - 9 * u, c.y + 5 * u)], ac, on)
	layer("")
	# 敵方大艦：畫面內加框，畫面外給邊緣箭頭（最近的 4 艘）；敵機只標小角
	var caps: Array = []
	var fl := PackedVector2Array()
	var nf := 0
	for e in b.enemies:
		if e.dead:
			continue
		if e.d["hp"] > 1000.0:
			caps.append([sh.pos.distance_to(e.pos), e])
		elif nf < ST["mk"]:
			var s := scr(e.pos)
			if inside(s):
				nf += 1
				seg(fl, s + Vector2(-4, -9.6) * u, s + Vector2(0, -5.6) * u)
				seg(fl, s + Vector2(0, -5.6) * u, s + Vector2(4, -9.6) * u)
	ln(fl, E, on * .5, 1.2 * u)
	caps.sort_custom(func(p, q): return p[0] < q[0])
	P = PackedVector2Array()
	var n := 0
	var nc := 0
	var ib := Basis.IDENTITY if mock else (b.cam.global_transform.basis as Basis).inverse()
	for q in caps:
		var e = q[1]
		var s := scr(e.pos)
		if inside(s):
			if e != T and nc < ST["caps"]:
				nc += 1
				var r := clampf(e.rad / q[0] * pxr, 9 * u, 90 * u)
				frame(P, s, r, 0, .7)
				tx(dm(q[0]), s.x, s.y + r * 1.2 + 11 * u, 9 * u, E, on * .6, 1)
		elif n < (4 if ST["orn"] else 2) and not mock:
			n += 1
			var d: Vector3 = ib * (e.pos - b.cam.global_position)
			edge(c, minf(z.x, z.y) * .40, Vector2(d.x, -d.y), E, on * .8, dm(q[0]))
	ln(P, E, on * .65, 1.2 * u)
	# 目標與射擊解
	if T != null:
		var s := scr(T.pos)
		if s != Vector2.INF:
			lock_box(T, s, clampf(T.rad / maxf(dist, 1) * pxr, 20 * u, 150 * u), dist, glt, sol, "", tomb)
		if ST["tag"]:
			var w := 190 * u
			var y := c.y + R1 + 46 * u
			P = PackedVector2Array()
			seg(P, Vector2(c.x - w / 2, y), Vector2(c.x + w / 2, y))
			for i in range(13):
				seg(P, Vector2(c.x - w / 2 + w * i / 12, y), Vector2(c.x - w / 2 + w * i / 12, y - (6 if i % 4 == 0 else 3) * u))
			ln(P, m, on * .5, u)
			cv.draw_rect(Rect2(c.x - w / 2, y + 2 * u, w / 1.5, 3 * u), Color(LK if sol else ac, on * .4))
			var X := c.x - w / 2 + clampf(dist / (rng * 1.5), 0, 1) * w
			poly([Vector2(X, y - u), Vector2(X - 5 * u, y - 10 * u), Vector2(X + 5 * u, y - 10 * u)], rc, on)
			tx(("FIRING SOLUTION" if rb >= 1 or not beam else "SOLUTION HELD · CHARGING") if sol else "OUT OF RANGE", c.x, y + 18 * u, 11.5 * u, rc, on * (.7 + .3 * sin(now * 14) if sol and rb >= 1 else .9), 1, true)
	if ST["boot"] and bt < 1.5:
		tx(th["n"], c.x, c.y - R1 - 60 * u, 12 * u, m, clampf(bt * 3, 0, 1) * clampf((1.5 - bt) * 3, 0, 1), 1, true)
	hit_mark(c)
	layer("panel")
	# 左下：本艦
	var y0 := z.y - 110 * u
	var hp: float = sh.hp / sh.hp_max
	if ST["panel"] == 0 and hp > .6 and bt > 3.5:
		cv.draw_set_transform(Vector2.ZERO)
		return
	tx(str(sh.d["name"]).to_upper() + "   [Q/E]", 22, y0 - 20 * u, 13 * u, W, on, 0, true)
	if sh.sh_max > 0.0:
		tx("SHD", 22, y0 + 3 * u, 9 * u, BL, on * .85)
		bar(54 * u, y0 - 2 * u, 210 * u, 9 * u, 24, sh.sh / sh.sh_max, BL, on)
	tx("HUL", 22, y0 + 22 * u, 9 * u, LK if hp < .35 else m, on * .85)
	bar(54 * u, y0 + 17 * u, 210 * u, 9 * u, 24, hp, LK if hp < .35 else m, on)
	if hp < .35:
		tx("HULL CRITICAL", 22, y0 + 42 * u, 10.5 * u, LK, on * (.55 + .45 * sin(now * 12)), 0, true)
	cv.draw_set_transform(Vector2.ZERO)
