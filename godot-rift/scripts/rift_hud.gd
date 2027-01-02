class_name RiftHud
extends Control
## 薩姆面甲內的顯示：準心、量表、羅盤、任務、字幕、QTE 鍵帽
var g: RiftGame
var f1: Font
var fn: Font
var hits: Array = []            # 受擊方向 [世界座標, 時刻]
var mark_t := -9.0              # 命中標記
var mark_k := 0
var note_s := ""
var note_t := -9.0
var sub_s := ""
var sub_w := ""
var sub_t := -9.0
var sub_d := 4.0
var ob_s := ""
var ob_t := -9.0
var fade := 1.0                 # 全黑
var white := 0.0
var bars := 0.0                 # 電影黑邊
var clean := false              # 演出時收掉儀表
var qte = null                  # RiftQte
var dead := false
var big_s := ""
var big_a := 0.0
const TEAL := Color(.42, 1.0, .90)
const WARM := Color(1.0, .52, .24)

func setup(game) -> void:
	g = game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	f1 = load("res://assets/fonts/SpaceMono-Bold.ttf")
	var s := SystemFont.new()
	var od := {"en": ["Segoe UI", "Noto Sans"], "zh": ["Microsoft JhengHei UI", "Noto Sans TC", "Noto Sans CJK TC", "PingFang TC"], "ja": ["Yu Gothic UI", "Noto Sans JP", "Noto Sans CJK JP"], "ko": ["Malgun Gothic", "Noto Sans KR", "Noto Sans CJK KR"]}
	s.font_names = PackedStringArray((od.get(g.lang, od["en"]) as Array) + ["Noto Sans CJK TC", "sans-serif"])
	s.font_weight = 600
	fn = s
	hurt_r = ColorRect.new()
	hurt_r.show_behind_parent = true
	hurt_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hurt_r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var hm := ShaderMaterial.new()
	hm.shader = load("res://shaders/hurt.gdshader")
	hurt_r.material = hm
	add_child(hurt_r)

func T(k: String) -> String:
	return RiftText.t(k, g.lang)
func hit_from(p: Vector3, k := .8, armor := 0.0) -> void:
	hits.append([p, g.time, k, armor])
	if hits.size() > 6:
		hits.pop_front()
func hitmark(k: int) -> void:
	mark_t = g.time
	mark_k = k
func say(k: String, who := "", d := 4.2) -> void:
	sub_s = T(k)
	sub_w = who
	sub_t = g.rt
	sub_d = d
var warn_s := ""
var warn_t := -9.0
var report := {}
func warn(k: String) -> void:   # 中央警告：蟲洞、撤離
	warn_s = T("w_" + k)
	warn_t = g.time
func _field(W: float, H: float, u: float, C: Color, t: float) -> void:   # 目標標記、支援面板、警告
	var M: RiftField = g.mission
	var P: RiftPlayer = g.pl
	if M.boss.king and M.boss.leave <= 0.0:   # 母蟲：剩餘次數；蓄力時標出嘴巴
		_tx(fn, Vector2(W * .5 - 200 * u, 124 * u), T("bnk"), 18 * u, Color(.6, .9, 1, .95), HORIZONTAL_ALIGNMENT_CENTER, 400 * u)
		for k in range(3):
			draw_rect(Rect2(W * .5 + (-40 + k * 30) * u, 134 * u, 20 * u, 9 * u), Color(.3, .85, 1, .95), k >= M.boss.cuts)
		var mo := M.boss.mouth()
		if M.boss.open() and not P.cam.is_position_behind(mo):
			var v := P.cam.unproject_position(mo)
			var r := (64.0 - 26.0 * (1.0 - clampf(M.beam_t / 2.3, 0, 1)) + 4.0 * sin(t * 22.0)) * u
			draw_arc(v, r, 0, TAU, 48, Color(.35, .95, 1, .95), 4 * u, true)
			_tx(fn, v + Vector2(-150 * u, r + 28 * u), T("mouth"), 20 * u, Color(1, 1, 1, .95), HORIZONTAL_ALIGNMENT_CENTER, 300 * u)
	var ka := .15 if g.duel.on else 1.0   # 肉搏時目標標記淡掉，不要疊在接觸點上
	for i in range(M.obj.size()):
		var o: Dictionary = M.obj[i]
		var w: Vector3 = (o["pos"] as Vector3) + Vector3(0, 6.0, 0)
		var col := Color(.5, .5, .5, .5) if o["done"] else ([Color(1, .42, .3), Color(.35, .9, 1), Color(1, .8, .35), Color(.45, 1, .6)][int(o["kind"])] as Color)
		if not o["done"]:
			var v := P.cam.unproject_position(w) if not P.cam.is_position_behind(w) else Vector2(-1, -1)
			v.x = clampf(v.x, 70 * u, W - 70 * u) if v.x >= 0 else (60 * u if (w - P.pos).dot(Vector3(cos(P.yaw), 0, -sin(P.yaw))) < 0 else W - 60 * u)
			v.y = clampf(v.y, H * .27, H * .62)
			var z := 11 * u
			draw_colored_polygon(PackedVector2Array([v + Vector2(0, -z), v + Vector2(z, 0), v + Vector2(0, z), v + Vector2(-z, 0)]), Color(col, .9 * ka))
			_tx(fn, v + Vector2(-100 * u, -18 * u), T("o%d" % int(o["kind"])), 17 * u, Color(1, 1, 1, .85 * ka), HORIZONTAL_ALIGNMENT_CENTER, 200 * u)
			_tx(f1, v + Vector2(-60 * u, 30 * u), "%d m" % int(P.pos.distance_to(o["pos"])), 14 * u, Color(col, .9 * ka), HORIZONTAL_ALIGNMENT_CENTER, 120 * u)
		var y := (126 + i * 27) * u
		draw_rect(Rect2(74 * u, y - 12 * u, 12 * u, 12 * u), Color(col, .9), o["done"])
		_tx(fn, Vector2(96 * u, y), T("o%d" % int(o["kind"])), 18 * u, Color(1, 1, 1, .45 if o["done"] else .9))
		if not o["done"] and float(o["k"]) > 0.0:
			_bar(Vector2(210 * u, y - 9 * u), 90 * u, 5 * u, float(o["k"]), col)
	_tx(fn, Vector2(74 * u, (134 + M.obj.size() * 27) * u), T("lives") % maxi(0, M.lives), 16 * u, Color(1, 1, 1, .6))
	# 支援：平時縮成一列小圖示，按住 Ctrl 展開
	var S := M.support
	var n := 0
	for k in RiftSupport.L:
		var c: Color = RiftSupport.L[k][2]
		var rdy: bool = float(S.cd[k]) <= 0.0
		if S.open:
			var y := H * .36 + n * 62 * u
			draw_rect(Rect2(W * .5 + 110 * u, y - 24 * u, 430 * u, 52 * u), Color(.02, .03, .04, .72))
			draw_rect(Rect2(W * .5 + 110 * u, y - 24 * u, 5 * u, 52 * u), Color(c, 1.0 if rdy else .3))
			_tx(fn, Vector2(W * .5 + 130 * u, y + 8 * u), T("s_" + k), 21 * u, Color(1, 1, 1, 1.0 if rdy else .4))
			if rdy:
				var code := str(RiftSupport.L[k][0])
				var ok := code.begins_with(S.buf)
				for q in range(4):
					_cap(Vector2(W * .5 + (340 + q * 46) * u, y + 2 * u), code[q], 34 * u, 1.0 if ok else .25, c, ok and q < S.buf.length())
			else:
				_tx(f1, Vector2(W * .5 + 420 * u, y + 8 * u), "%d s" % ceili(S.cd[k]), 19 * u, Color(1, 1, 1, .5))
		else:
			var x := W - 512 * u + n * 77 * u
			var q := 1.0 - float(S.cd[k]) / float(RiftSupport.L[k][1])
			_bar(Vector2(x, H - 72 * u), 66 * u, 6 * u, q, c if rdy else Color(c, .45))
			_tx(fn, Vector2(x, H - 46 * u), T("s_" + k), 13 * u, Color(1, 1, 1, .85 if rdy else .4))
		n += 1
	if not S.open:
		_keys(Vector2(W - 210 * u, H - 24 * u), T("h_code"), 14 * u, .7, C)
	var wa := clampf(3.2 - (t - warn_t), 0, 1)
	if wa > 0.0:
		var b := .5 + .5 * sin(t * 16.0)
		draw_rect(Rect2(0, H * .20, W, 54 * u), Color(.55, .05, .02, .35 * wa))
		_tx(fn, Vector2(0, H * .20 + 38 * u), warn_s, 32 * u, Color(1, .75 + .25 * b, .6 + .3 * b, wa), HORIZONTAL_ALIGNMENT_CENTER, W)
var perf := false
func _perf(H: float, u: float) -> void:   # F3
	var R := RenderingServer
	var s := "FPS %d   GPU %.1f ms   %d%%   sim %.2f ms   draw %d   hidden %d   bugs %d" % [Engine.get_frames_per_second(), g.gpu_ms, roundi(get_viewport().scaling_3d_scale * 100.0), g.core_ms, R.get_rendering_info(R.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), g.core.get_occ(), g.core.count()]
	_tx(f1, Vector2(20 * u, H - 12 * u), "R%d  " % RiftMenu.BUILD + s, 15 * u, Color(.7, 1, .8, .95))
func _report(W: float, H: float, u: float) -> void:   # 戰報
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, .68))
	_tx(fn, Vector2(0, H * .25), T("r_win" if report["win"] else "r_lose"), 58 * u, Color(.45, 1, .75) if report["win"] else Color(1, .4, .3), HORIZONTAL_ALIGNMENT_CENTER, W)
	_tx(f1, Vector2(W * .69, H * .50), report["grade"], 150 * u, Color(1, .82, .35))
	if report.get("best", false):
		_tx(fn, Vector2(W * .69, H * .55), T("r_best"), 24 * u, Color(1, .82, .35))
	var y := H * .37
	for k in [["r_time", "%d:%02d" % [int(report["time"] / 60.0), int(report["time"]) % 60]], ["r_kills", str(report["kills"])], ["r_chain", str(report["chain"])], ["r_big", str(report["big"])], ["r_deaths", str(report["deaths"])], ["r_fallen", str(report["fallen"])]]:
		_tx(fn, Vector2(W * .36, y), T(k[0]), 25 * u, Color(1, 1, 1, .7))
		_tx(f1, Vector2(W * .36, y), k[1], 27 * u, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_RIGHT, W * .28)
		y += 48 * u
	_keys(Vector2(W * .5, H * .80), T("r_keys"), 22 * u, 1.0, TEAL)
func _chain(W: float, H: float, u: float) -> void:   # 連段數：越打越大，剛增加時彈一下
	var d: RiftDuel = g.duel
	var k := clampf(1.0 - (g.rt - d.chain_t) * 4.0, 0, 1)
	var c := Color(1, .62, .22).lerp(Color(1, .25, .12), clampf(d.chain / 25.0, 0, 1))
	var z := (70.0 + minf(d.chain, 30) * 1.6 + 46.0 * k) * u
	_tx(f1, Vector2(W * .88, H * .30), "%d" % d.chain, z, Color(c, .95))
	_tx(fn, Vector2(W * .88, H * .30 + 38 * u), T("chain"), 24 * u, Color(1, 1, 1, .85))
	if counter_t > 0.0:   # 反擊：蟲正要出手時被搶先
		var a := clampf(counter_t / .5, 0, 1)
		_tx(f1, Vector2(W * .88, H * .30 - 84 * u), T("counter"), (40 + 34 * clampf((counter_t - .7) * 5.0, 0, 1)) * u, Color(1, .88, .45, a))
	_keys(Vector2(W * .70 + 40 * u, H * .30 + 74 * u), T("leave"), 17 * u, .4 if d.leave else .85, TEAL)
func say_raw(s: String, who: String, d: float) -> void:
	sub_s = s
	sub_w = who
	sub_t = g.rt
	sub_d = d
func objective_raw(s: String) -> void:
	ob_s = s
	ob_t = g.time
func objective(k: String) -> void:
	ob_s = T(k)
	ob_t = g.time

var counter_t := 0.0
var part_s := ""
var part_t := 0.0
func _process(_dt: float) -> void:
	counter_t = maxf(0.0, counter_t - _dt)
	part_t = maxf(0.0, part_t - _dt)
	_hurt()
	queue_redraw()

func _tx(f: Font, p: Vector2, s: String, sz: float, c: Color, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	var z := maxi(8, int(sz))
	draw_string_outline(f, p, s, al, w, z, maxi(2, int(sz * .16)), Color(0, 0, 0, .55 * c.a))
	draw_string(f, p, s, al, w, z, c)
func _bar(p: Vector2, w: float, h: float, k: float, c: Color, seg := 0) -> void:
	var sk := h * .9
	var q := func(a: float, b: float) -> PackedVector2Array: return PackedVector2Array([p + Vector2(a + sk, 0), p + Vector2(b + sk, 0), p + Vector2(b, h), p + Vector2(a, h)])
	draw_colored_polygon(q.call(0.0, w), Color(0, 0, 0, .38))
	if k > .004:
		draw_colored_polygon(q.call(0.0, w * clampf(k, 0, 1)), c)
	draw_polyline(PackedVector2Array([p + Vector2(sk, 0), p + Vector2(w + sk, 0), p + Vector2(w, h), p + Vector2(0, h), p + Vector2(sk, 0)]), Color(c.r, c.g, c.b, .45), 1.2, true)
	for i in range(1, seg):
		var x := w * i / seg
		draw_line(p + Vector2(x + sk, 0), p + Vector2(x, h), Color(0, 0, 0, .5), 2)

func _draw() -> void:
	var W := size.x
	var H := size.y
	if H < 100.0:
		return
	var u := H / 1080.0
	if perf:
		_perf(H, u)
	var t: float = g.time
	var P: RiftPlayer = g.pl
	var over: bool = P.over > 0
	var C := Color(.45, 1.0, .72) if over else TEAL
	var low := clampf(1.0 - P.hp / 38.0, 0, 1)
	if not clean and not dead:
		_vignette(W, H, low, t)
		_cross(W, H, u, P, C, t)
		# 左下：裝甲、推進、焚燒
		var o := Vector2(56 * u, H - 118 * u)
		_tx(f1, o + Vector2(0, -50 * u), "SAM · AR-26710", 17 * u, Color(C, .9))
		_bar(o - Vector2(0, 0), 330 * u, 15 * u, P.hp / 100.0, C.lerp(Color(1, .25, .18), low), 10)
		_bar(o - Vector2(0, 40 * u), 330 * u, 9 * u, P.armor / 100.0, Color(.55, .78, 1.0), 10)
		_bar(o + Vector2(0, 24 * u), 220 * u, 7 * u, P.fuel, Color(C, .75))
		_bar(o + Vector2(0, 40 * u), 330 * u, 9 * u, P.burn, Color(1, .62, .22) if P.burn >= 1.0 and fmod(t, .5) < .3 else WARM)
		# 右下：手砲集氣
		var r := Vector2(W - 366 * u, H - 118 * u)
		_tx(f1, r + Vector2(0, -10 * u), "TWIN BLADES" if over else "%d  %s" % [P.mode + 1, T("mode%d" % P.mode)], 17 * u, Color(C, .9), HORIZONTAL_ALIGNMENT_RIGHT, 320 * u)
		_bar(r, 310 * u, 15 * u, 1.0 if over else P.charge / 1.35, Color(1, 1, 1) if P.charge >= 1.35 and fmod(t, .16) < .08 else C)
		# 右上：部隊
		var n: int = g.core.army_alive()
		_tx(fn, Vector2(W - 376 * u, 62 * u), T("alive"), 17 * u, Color(1, 1, 1, .7), HORIZONTAL_ALIGNMENT_RIGHT, 320 * u)
		_tx(f1, Vector2(W - 376 * u, 100 * u), "%d" % (n + 1), 36 * u, Color(C if n > 12 else Color(1, .42, .3), .95), HORIZONTAL_ALIGNMENT_RIGHT, 320 * u)
		_tx(f1, Vector2(W - 376 * u, 126 * u), T("kills") + " %d" % g.score, 16 * u, Color(1, 1, 1, .6), HORIZONTAL_ALIGNMENT_RIGHT, 320 * u)
		var y := 150.0
		for k in g.lost:   # 熄滅的編號
			var a := clampf(5.0 - (t - float(k[1])), 0, 1)
			if a > 0:
				_tx(f1, Vector2(W - 376 * u, y * u), "AR-%05d  ✕" % int(k[0]), 14 * u, Color(1, .4, .32, a * .85), HORIZONTAL_ALIGNMENT_RIGHT, 320 * u)
				y += 19
		# 左上：任務
		var q := clampf((t - ob_t) * 2.0, 0, 1)
		var big := 1.0 - smoothstep(2.4, 3.0, t - ob_t)
		draw_rect(Rect2(56 * u, 44 * u, 4 * u, 40 * u * q), Color(C, .9))
		_tx(fn, Vector2(74 * u, 73 * u), ob_s.substr(0, int(ob_s.length() * q) + 1) if q < 1 else ob_s, (24 + 5 * big) * u, Color(1, 1, 1, .95))
		if g.goal_k >= 0:
			_bar(Vector2(74 * u, 92 * u), 260 * u, 6 * u, g.goal_k, Color(C, .8))
		if g.boss_id >= 0:
			var inf: PackedFloat32Array = g.core.info(g.boss_id)
			if inf.size() > 0:
				_bar(Vector2(W * .5 - 260 * u, 70 * u), 520 * u, 10 * u, inf[5], Color(1, .3, .2))
				_bar(Vector2(W * .5 - 260 * u, 86 * u), 520 * u, 5 * u, inf[11], Color(1, .8, .35))
				if g.mission is RiftField:
					_tx(fn, Vector2(W * .5 - 260 * u, 60 * u), T("bn4"), 18 * u, Color(1, 1, 1, .9))
					for k in range(3):
						draw_rect(Rect2(W * .5 + (196 + k * 24) * u, 48 * u, 16 * u, 9 * u), Color(1, .3, .2, .95), k >= (g.mission as RiftField).boss.ph)
		if part_t > 0.0:   # 部位破壞
			_tx(fn, Vector2(W * .5 - 300 * u, H * .36), part_s, (26 + 10 * clampf((part_t - 1.4) * 5, 0, 1)) * u, Color(1, .82, .4, clampf(part_t * 2.0, 0, 1)), HORIZONTAL_ALIGNMENT_CENTER, 600 * u)
		_compass(W, u, P, C)
		_lock(P, u, C, t)
		if g.mission is RiftField:
			_field(W, H, u, C, t)
		var na := clampf(1.0 - (t - note_t - 6.0), 0, 1) * clampf((t - note_t) * 4, 0, 1)
		if na > 0:
			_keys(Vector2(W * .5, H * .745), note_s, 22 * u, na, C)
	if bars > .001:
		draw_rect(Rect2(0, 0, W, H * .11 * bars), Color.BLACK)
		draw_rect(Rect2(0, H - H * .11 * bars, W, H * .11 * bars), Color.BLACK)
	if qte != null and qte.on:
		_qte(W, H, u, t)
	if g.duel.on and g.duel.chain > 0:
		_chain(W, H, u)
	if not report.is_empty():
		_report(W, H, u)
	if white > .001:
		draw_rect(Rect2(0, 0, W, H), Color(1, 1, .97, white))
	if fade > .001:
		draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, fade))
	if big_a > .001:
		_tx(fn, Vector2(0, H * .52), big_s, 46 * u, Color(1, 1, 1, big_a), HORIZONTAL_ALIGNMENT_CENTER, W)
	if dead:
		_tx(fn, Vector2(0, H * .5), T("down"), 34 * u, Color(1, 1, 1, .95), HORIZONTAL_ALIGNMENT_CENTER, W)
	var sa := clampf((g.rt - sub_t) * 5, 0, 1) * clampf(sub_d - (g.rt - sub_t), 0, 1)
	if sa > 0:
		var y2 := H * (.86 if clean else .83)
		if sub_w != "":
			_tx(f1, Vector2(0, y2 - 34 * u), sub_w, 17 * u, Color(TEAL if sub_w.contains("26710") else WARM, sa), HORIZONTAL_ALIGNMENT_CENTER, W)
		_tx(fn, Vector2(0, y2), sub_s, 29 * u, Color(1, 1, 1, sa), HORIZONTAL_ALIGNMENT_CENTER, W)

var hurt_r: ColorRect          # 受傷提示（R95）：邊緣亮起，介面本身不動
func _hurt() -> void:
	var A: Array = []
	for h in hits:
		var s := 1.0 - (g.time - float(h[1])) / .75
		if s <= 0.0:
			continue
		var d: Vector3 = (h[0] as Vector3) - g.pl.pos
		var an := atan2(d.x, d.z) - atan2(-sin(g.pl.yaw), -cos(g.pl.yaw))
		A.append(Vector4(cos(-PI / 2 - an), sin(-PI / 2 - an), s * s * float(h[2]), float(h[3])))
	A = A.slice(-4)
	hurt_r.visible = not A.is_empty() and not clean and not dead
	while A.size() < 4:
		A.append(Vector4.ZERO)
	(hurt_r.material as ShaderMaterial).set_shader_parameter("a", A)
	(hurt_r.material as ShaderMaterial).set_shader_parameter("aspect", size.x / maxf(1.0, size.y))
func _vignette(W: float, H: float, low: float, t: float) -> void:   # 面甲內緣＋重傷時的紅邊
	var a := .30 + low * (.35 + .12 * sin(t * 7.0))
	var c := Color(.02, .0, .0).lerp(Color(.55, .02, .0), low)
	var z := Color(c, 0)
	var e := H * .20
	for q in [[Vector2(0, 0), Vector2(W, 0), Vector2(W, e), Vector2(0, e)], [Vector2(0, H), Vector2(W, H), Vector2(W, H - e), Vector2(0, H - e)], [Vector2(0, 0), Vector2(0, H), Vector2(e, H), Vector2(e, 0)], [Vector2(W, 0), Vector2(W, H), Vector2(W - e, H), Vector2(W - e, 0)]]:
		draw_polygon(PackedVector2Array(q), PackedColorArray([Color(c, a), Color(c, a), z, z]))

func _cross(W: float, H: float, u: float, P: RiftPlayer, C: Color, t: float) -> void:
	var c := Vector2(W, H) * .5
	var k := clampf(P.charge / 1.35, 0, 1)
	var sp := (15.0 + P.rec * 16.0 + clampf(Vector2(P.vel.x, P.vel.z).length() * .5, 0, 7) - k * 6.0) * u
	draw_circle(c, 1.9 * u, Color(1, 1, 1, .95))
	for i in range(3):
		var a := -PI / 2 + i * TAU / 3
		draw_arc(c, sp, a - .34, a + .34, 10, Color(C, .9), 2.4 * u, true)
	if k > .02:
		draw_arc(c, 34 * u, -PI / 2, -PI / 2 + TAU * k, 48, Color(1, 1, 1, .95) if k >= 1 and fmod(t, .14) < .07 else Color(C, .95), 4 * u, true)
		draw_arc(c, 34 * u, 0, TAU, 48, Color(C, .22), 1.5 * u, true)
	var m := 1.0 - (t - mark_t) / (.22 if mark_k != 1 else .32)
	if m > 0:
		var mc: Color = [Color(1, 1, 1), Color(1, .35, .2), Color(1, .8, .3), Color(.55, .6, .7), Color(1, .9, .2)][mark_k]
		if mark_k == 1:   # 擊殺：外圈一圈收縮，和一般命中分得開
			draw_arc(c, (34 - 12 * m) * u, 0, TAU, 32, Color(mc, m * .8), 2.5 * u, true)
		for q in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c + q * (9 + 5 * m) * u, c + q * (20 + 6 * m) * u, Color(mc, m), 3 * u, true)

func _compass(W: float, u: float, P: RiftPlayer, C: Color) -> void:
	var c := Vector2(W * .5, 34 * u)
	var w := 300 * u
	for i in range(-6, 7):
		var a := snappedf(P.yaw, PI / 12) + i * PI / 12
		var d := wrapf(P.yaw - a, -PI, PI)
		if absf(d) < 1.1:
			var x := d / 1.1 * w
			draw_line(c + Vector2(x, 0), c + Vector2(x, (9 if i % 2 else 5) * u), Color(C, .55 * (1 - absf(d) / 1.1)), 1.6 * u)
	var g2: Vector3 = g.goal - P.pos
	var ga := clampf(wrapf(P.yaw - atan2(-g2.x, -g2.z), -PI, PI) / 1.1, -1, 1) * w
	draw_colored_polygon(PackedVector2Array([c + Vector2(ga, -3 * u), c + Vector2(ga - 7 * u, -14 * u), c + Vector2(ga + 7 * u, -14 * u)]), Color(1, .75, .3, .95))
	_tx(f1, c + Vector2(-60 * u, 27 * u), "%d m" % int(Vector2(g2.x, g2.z).length()), 13 * u, Color(1, 1, 1, .6), HORIZONTAL_ALIGNMENT_CENTER, 120 * u)

func _lock(P: RiftPlayer, u: float, C: Color, t: float) -> void:   # 可處決的敵人
	if g.stag.is_empty() or P.over > 0:
		return
	for id in g.stag:
		var i: PackedFloat32Array = g.core.info(id)
		if i.is_empty() or i[4] != 4:
			continue
		var w := Vector3(i[0], i[1] + 1.0, i[2])
		if P.cam.is_position_behind(w):
			continue
		var p := P.cam.unproject_position(w)
		var near: bool = w.distance_to(P.pos) < g.DUEL_R
		var r := (30 + 5 * sin(t * 8)) * u
		var c := Color(1, .72, .25, .95) if near else Color(1, .72, .25, .45)
		draw_polyline(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0), p + Vector2(0, -r)]), c, 3 * u, true)
		if near:
			_cap(p, "F", 34 * u, 1.0, C)
			_tx(fn, p + Vector2(-100 * u, 62 * u), T("finish"), 19 * u, c, HORIZONTAL_ALIGNMENT_CENTER, 200 * u)

func _cap(p: Vector2, k: String, s: float, a: float, c: Color, press := false) -> void:   # 鍵帽
	var w := maxf(s, fn.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, int(s * .56)).x + s * .4) if k.length() > 1 else s
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(c, .92 * a) if press else Color(.02, .03, .04, .82 * a)
	sb.border_color = Color(c, a)
	sb.set_border_width_all(maxi(1, int(s * .05)))
	sb.set_corner_radius_all(int(s * .18))
	draw_style_box(sb, Rect2(p - Vector2(w, s) * .5, Vector2(w, s)))
	var z := int(s * .56)
	draw_string(f1 if k.length() == 1 else fn, p + Vector2(-w * .5, z * .36), k, HORIZONTAL_ALIGNMENT_CENTER, w, z, Color(0, 0, 0, a) if press else Color(1, 1, 1, a))

func _keys(c: Vector2, s: String, sz: float, a: float, col: Color) -> void:   # 提示列：[X] 畫成鍵帽
	var parts: Array = []
	var w := 0.0
	var rest := s
	while rest != "":
		var i := rest.find("[")
		var tx := rest if i < 0 else rest.substr(0, i)
		if tx != "":
			var tw := fn.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz)).x
			parts.append([0, tx, tw])
			w += tw
		if i < 0:
			break
		var e := rest.find("]", i)
		var k := rest.substr(i + 1, e - i - 1)
		var kw := maxf(sz * 1.5, fn.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz * .84)).x + sz * .9)
		parts.append([1, k, kw])
		w += kw
		rest = rest.substr(e + 1)
	var x := c.x - w * .5
	draw_rect(Rect2(x - sz, c.y - sz * 1.25, w + sz * 2, sz * 2.1), Color(0, 0, 0, .32 * a))
	for p in parts:
		if p[0] == 0:
			_tx(fn, Vector2(x, c.y + sz * .15), p[1], sz, Color(1, 1, 1, a))
		else:
			_cap(Vector2(x + p[2] * .5, c.y - sz * .18), p[1], sz * 1.42, a, col)
		x += p[2]

func _qte(W: float, H: float, u: float, _t: float) -> void:
	var q: RiftQte = qte
	var c := Vector2(W * q.at.x, H * q.at.y)
	c = Vector2(W * (.15 + .035 * (q.keys.size() - 1)), H * .50)   # 所有按鍵提示固定在畫面左手邊（R96，使用者指定）
	u *= .80
	var st := q.state
	var col := Color(1, .62, .22) if g.pl.over <= 0 else Color(.45, 1.0, .72)
	if st == 1:
		var k := q.left()
		match q.kind:
			"tap", "chain":
				var n := q.keys.size()
				for i in range(n):
					var p := c + Vector2((i - (n - 1) * .5) * 128 * u, 0)
					var done: bool = i < q.idx
					_cap(p, q.keys[i], 88 * u, .35 if done else 1.0, col, done)
				var pc := c + Vector2((q.idx - (n - 1) * .5) * 128 * u, 0)
				draw_arc(pc, (58 + 92 * k) * u, 0, TAU, 64, Color(1, 1, 1, .95) if k < q.sweet else Color(col, .95), 5 * u, true)   # 縮圈：縮到白色按下＝完美
				draw_arc(pc, (58 + 92 * q.sweet) * u, 0, TAU, 64, Color(1, 1, 1, .25), 2 * u, true)
			"hold":
				_cap(c, q.keys[0], 100 * u, 1.0, col, q.held)
				draw_arc(c, 92 * u, 0, TAU, 64, Color(1, 1, 1, .2), 10 * u, true)
				draw_arc(c, 92 * u, -PI / 2, -PI / 2 + TAU * q.fill, 64, col.lerp(Color(1, 1, 1), q.fill * .7), (10 + 8 * q.fill) * u, true)
				_tx(fn, c + Vector2(-150 * u, 140 * u), T("hold"), 26 * u, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, 300 * u)
		if q.label != "":
			_tx(fn, c + Vector2(-300 * u, -170 * u), T(q.label), 34 * u, col, HORIZONTAL_ALIGNMENT_CENTER, 600 * u)
	elif st >= 2:
		var a := clampf(1.0 - q.t / .45, 0, 1)
		var s: String = ["miss", "good", "perfect"][q.grade]
		var cc: Color = [Color(1, .25, .18), Color(1, 1, 1), Color(1, .85, .35)][q.grade]
		_tx(fn, c + Vector2(-300 * u, 14 * u - 50 * u * (1 - a)), T(s), (42 + 20 * a) * u, Color(cc, a), HORIZONTAL_ALIGNMENT_CENTER, 600 * u)
		if q.grade > 0:
			draw_arc(c, (60 + 160 * (1 - a)) * u, 0, TAU, 64, Color(cc, a), 8 * u * a, true)
