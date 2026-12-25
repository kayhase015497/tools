extends Control
## 座艙三螢幕（Build 52，移植自網頁 sw-mfd.js）：左＝AWACS 指派目標（含方向箭頭）、中＝目前鎖定、右＝下一個目標。三塊畫在同一張 1152×286 的貼圖上。

var battle
var launch := {}   # 發射／降落時由機庫系統填入 {st, charge, v}
const W := 384.0
const H := 286.0

func _t(p: Vector2, s: String, size_: int, col: Color, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(ThemeDB.fallback_font, p, s, al, w, size_, col)

func _bar(r: Rect2, v: float, col: Color) -> void:
	draw_rect(r, Color(0.55, 0.78, 0.9, 0.14))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0.0, 1.0), r.size.y)), col)

static func fmt_d(d: float) -> String:
	return "%.1f km" % (d / 1000.0) if d >= 1000.0 else "%d m" % int(d)

func _shape(kind: String, c: Vector2, s: float, col: Color) -> void:
	var pts: PackedVector2Array
	if kind == "whale":
		pts = [Vector2(0, -1), Vector2(.3, -.6), Vector2(.36, 0), Vector2(.16, .8), Vector2(.4, 1), Vector2(-.4, 1), Vector2(-.16, .8), Vector2(-.36, 0), Vector2(-.3, -.6), Vector2(0, -1)]
	else:
		pts = [Vector2(0, -.9), Vector2(.14, -.1), Vector2(.85, .5), Vector2(.18, .4), Vector2(.12, .8), Vector2(-.12, .8), Vector2(-.18, .4), Vector2(-.85, .5), Vector2(-.14, -.1), Vector2(0, -.9)]
	for i in range(pts.size()):
		pts[i] = c + pts[i] * s
	draw_polyline(pts, col, 2.0, true)

func _draw() -> void:
	draw_rect(Rect2(0, 0, W * 3, H), Color(0.008, 0.031, 0.047))
	if battle == null or battle.pl.is_empty():
		return
	for i in range(3):
		draw_set_transform(Vector2(W * i, 0))
		_panel(["l", "c", "r"][i])

func _panel(k: String) -> void:
	var P: Dictionary = battle.pl
	var s = P["ship"]
	var tgt = P["target"] if P["target"] != null and not P["target"].dead else null
	var e = null
	var col: Color
	var title: String
	var empty: String
	if k == "l":
		var aw: bool = battle.awacs_alive()
		e = P["suggest"] if aw and P["suggest"] != null and not P["suggest"].dead else null
		col = Color("7dffb0")
		title = "AWACS"
		empty = "NO ASSIGNMENT" if aw else "DATALINK DOWN"
	elif k == "c":
		e = tgt
		col = Color("ffd24a")
		title = "LOCK"
		empty = "NO LOCK"
	else:
		e = battle.next_target_preview()
		if e == tgt:
			e = null
		col = Color("8fe6ff")
		title = "NEXT [Y]"
		empty = "NO OTHER TARGET"
	draw_rect(Rect2(0, 0, W, 40), Color(col, 0.16))
	_t(Vector2(14, 30), title, 24, col)
	draw_rect(Rect2(2, 2, W - 4, H - 4), Color(col, 0.5), false, 2.0)
	draw_line(Vector2(2, 40), Vector2(W - 2, 40), Color(col, 0.5), 2.0)
	draw_line(Vector2(2, H - 52), Vector2(W - 2, H - 52), Color(col, 0.5), 2.0)
	if not launch.is_empty():
		_t(Vector2(0, H * 0.53), (launch["st"] if k == "c" else ("RAIL 01" if k == "l" else "%d m/s" % int(launch["v"]))) as String, 46, col, HORIZONTAL_ALIGNMENT_CENTER, W)
		if k == "c":
			_bar(Rect2(50, H * 0.66, W - 100, 14), float(launch["charge"]), col)
	elif e == null:
		_t(Vector2(0, H * 0.5), empty, 26, Color(0.67, 0.8, 0.88, 0.45), HORIZONTAL_ALIGNMENT_CENTER, W)
	else:
		var nm := (e.d["name"] as String).split(" ", true, 1)
		_t(Vector2(16, 78), nm[0], 27, Color("eaf6ff"))
		if nm.size() > 1:
			_t(Vector2(16, 108), nm[1], 27, Color("eaf6ff"))
		_t(Vector2(16, 154), fmt_d(e.pos.distance_to(s.pos)), 34, col)
		var hk: float = e.hp / maxf(e.hp_max, 1.0)
		_bar(Rect2(16, 196, 210, 16), hk, Color("ff5a6e"))
		_t(Vector2(16, 188), "%d%%" % int(round(hk * 100.0)), 18, Color(0.78, 0.88, 0.94, 0.7))
		if k == "l":
			var v: Vector3 = s.q.inverse() * (e.pos - s.pos)
			var m := maxf(Vector2(v.x, v.y).length(), 0.001)
			var c := Vector2(302, 136)
			draw_arc(c, 58, 0, TAU, 48, Color(col, 0.4), 2.0, true)
			if v.z > 0.0 and m < 0.12 * v.length():
				draw_circle(c, 12, col)
			else:
				var a := Vector2(-v.x, -v.y) / m
				var o := a.orthogonal()
				draw_colored_polygon(PackedVector2Array([c + a * 58, c + a * 18 + o * 24, c + a * 18 - o * 24]), col if v.z > 0.0 else Color("ffb04a"))
		else:
			_shape(e.kind, Vector2(304, 134), 66, col)
	if k == "l":
		_t(Vector2(12, H - 32), "SHD", 18, Color("9fc4d8"))
		_bar(Rect2(60, H - 45, 306, 12), P["shield"] / P["shield_max"], Color("4aa8ff"))
		_t(Vector2(12, H - 10), "HUL", 18, Color("9fc4d8"))
		_bar(Rect2(60, H - 23, 306, 12), P["hull"] / P["hull_max"], Color("ff4466") if P["hull"] < P["hull_max"] * 0.35 else Color("7dffb0"))
	elif k == "c":
		_t(Vector2(14, H - 17), "%d m/s" % int((P["vel"] as Vector3).length()), 26, Color("eaf6ff"))
		_t(Vector2(W - 174, H - 17), "THR %d" % int(round(P["thr"] * 100.0)), 26, Color("eaf6ff"), HORIZONTAL_ALIGNMENT_RIGHT, 160)
	else:
		for i in range(8):
			draw_rect(Rect2(14 + i * 25, H - 44, 16, 32), Color(1, 0.82, 0.29, 1.0 if i < int(P["missiles"]) else 0.16))
		_bar(Rect2(230, H - 45, 138, 12), P["energy"] / 100.0, Color("ff9a4a"))
		_bar(Rect2(230, H - 23, 138, 12), P["heat"] / 100.0, Color("ffd24a"))
