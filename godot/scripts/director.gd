class_name Director
extends Node
@warning_ignore_start("confusable_local_declaration", "incompatible_ternary", "int_as_enum_without_cast")   # 刻意的寫法，不必提醒（真正的錯誤才看得到）
## 電影鏡頭、重點演出、拍照模式（Build 57，移植自網頁 sw-director.js）。
## play([鏡頭…], 選項)：orbit 環繞、flyby 掠過、dolly 推軌、crane 升降。不穿進艦體、手持微晃、黑邊、真景深；[Space] 跳過。

const STR := {"en": "[Space] skip", "zh": "[Space] 跳過", "ja": "[Space] スキップ", "ko": "[Space] 건너뛰기"}
const PSTR := {"en": "PHOTO · WASD move · R/F up/down · Shift fast · Q/E roll · Wheel zoom · Z/X aperture · [Enter] save PNG · [H] hide help · [F2] exit", "zh": "拍照模式・WASD 移動・R/F 升降・Shift 加速・Q/E 傾斜・滾輪變焦・Z/X 光圈・[Enter] 存 PNG・[H] 隱藏說明・[F2] 離開", "ja": "撮影モード · WASD 移動 · R/F 上下 · Shift 高速 · Q/E 傾き · ホイール ズーム · Z/X 絞り · [Enter] PNG保存 · [H] 説明を隠す · [F2] 終了", "ko": "촬영 모드 · WASD 이동 · R/F 상하 · Shift 빠르게 · Q/E 기울기 · 휠 줌 · Z/X 조리개 · [Enter] PNG 저장 · [H] 도움말 숨기기 · [F2] 종료"}
var b
var on := false
var q: Array = []
var s = null
var t := 0.0
var opt := {}
var last := -99.0
var p := Vector3.ZERO
var l := Vector3.ZERO
var first := true
var hud_was := true
var slow := 1.0
var slow_t := 0.0
var n_t := 0.0
var attr: CameraAttributesPractical
var mb: MotionBlur
var bars: Array = []
var cap: Label
var skip_l: Label
var help: Label
var layer: CanvasLayer
# 拍照
var photo := false
var ph := Vector3.ZERO     # 俯仰、偏航、傾斜
var pp := Vector3.ZERO
var pv := Vector3.ZERO
var pfov := 50.0
var ap := 0.35
var scale_was := 1.0
var msaa_was := 0

func setup(battle) -> void:
	b = battle
	attr = CameraAttributesPractical.new()
	b.cam.attributes = attr
	if RenderingServer.get_rendering_device() != null:
		mb = MotionBlur.new()
		var c: Compositor = b.cam.compositor if b.cam.compositor != null else Compositor.new()   # 接觸陰影也掛在這裡，不能整個換掉
		var es: Array[CompositorEffect] = c.compositor_effects
		es.append(mb)
		c.compositor_effects = es
		b.cam.compositor = c
	layer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	for i in range(2):
		var r := ColorRect.new()
		r.color = Color.BLACK
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.visible = false
		layer.add_child(r)
		bars.append(r)
	cap = _label(26, Color.WHITE)
	skip_l = _label(14, Color(.86, .92, .98, .6))
	help = _label(15, Color(.9, .94, .98, .85))

func _label(fs: int, col: Color) -> Label:
	var x := Label.new()
	x.add_theme_font_size_override("font_size", fs)
	x.add_theme_color_override("font_color", col)
	x.add_theme_color_override("font_outline_color", Color(0, 0, 0, .8))
	x.add_theme_constant_override("outline_size", 6)
	x.visible = false
	layer.add_child(x)
	return x

func enabled() -> bool:
	return bool(b.opt.get("cinematics", true))

func play(shots: Array, o := {}) -> bool:
	if shots.is_empty():
		return false
	opt = o
	q = shots.duplicate()
	if not on:
		hud_was = b.hud_on
	on = true
	b.hud_on = false
	skip_l.text = STR.get(b.lang, STR["en"])
	next()
	return true

func next() -> void:
	t = 0.0
	n_t = 0.0
	first = true
	s = q.pop_front() if not q.is_empty() else null
	if mb != null:
		mb.skip = true
	if s == null:
		end()
	else:
		cap.text = String(s.get("name", ""))

func end() -> void:
	if not on:
		return
	on = false
	s = null
	q.clear()
	last = b.gt
	attr.dof_blur_far_enabled = false
	attr.dof_blur_near_enabled = false
	if b.launch.on and b.launch.home_ != null:
		b.launch.home_.hidden = true
		b.ui.set_veil(Color.BLACK, 1.0, 0.0)
		b.fxc.later(.06, func(): b.ui.set_veil(Color.BLACK, 0.0, 1.1))
	if opt.get("hud", true):
		b.hud_on = hud_was
	var f = opt.get("done")
	opt = {}
	if f is Callable and f.is_valid():
		f.call()

func _frame(T) -> Transform3D:   # 目標的座標系（固定點用世界座標）
	if T is Dictionary:
		return T["xf"]
	return Transform3D(b.basis_of(T), T.pos)

## 回傳 true＝這一幀由導演控制鏡頭
func camera(dt: float) -> bool:
	if photo:
		_photo_cam(dt)
		return true
	if not on or s == null:
		return false
	t += dt
	var c: Camera3D = b.cam
	if b.launch.on and b.launch.home_ != null:   # 機庫開場前空間站原本是藏起來的
		b.launch.home_.hidden = false
	var u := clampf(t / float(s["dur"]), 0.0, 1.0)
	var e := u * u * (3.0 - 2.0 * u) * .55 + u * .45
	var F := _frame(s["at"])
	var np: Vector3
	var nl: Vector3
	if s["type"] == "orbit":
		var az: float = s.get("az", 0.0) + s.get("sweep", .4) * e
		var d := lerpf(s["d0"], s.get("d1", s["d0"]), e)
		var el := lerpf(s.get("el0", .25), s.get("el1", s.get("el0", .25)), e)
		np = F.origin + Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * d
		nl = F * (s["look"] as Vector3) if s.has("look") else F.origin
	else:
		np = F * (s["from"] as Vector3).lerp(s.get("to", s["from"]), e)
		var la: Vector3 = s.get("look", Vector3.ZERO)
		nl = F * la.lerp(s.get("look1", la), e)
	for list in [b.allies, b.enemies]:   # 安全：離開任何大艦的艦體
		for o in list:
			if o.dead or o.hidden or float(o.d["hp"]) <= 1000.0:
				continue
			var dv: Vector3 = np - o.pos
			if dv.length_squared() > o.rad * o.rad * 1.7:
				continue
			if o.kind == "moon":
				if dv.length() < o.rad * 1.04:
					np = o.pos + dv.normalized() * o.rad * 1.04
			else:
				var ex: Vector3 = b.hull_ext(o) + Vector3.ONE * 22.0
				for i in range(6):
					var lp: Vector3 = b.basis_of(o).inverse() * (np - o.pos)
					if absf(lp.x) < ex.x and absf(lp.y) < ex.y and absf(lp.z) < ex.z and s["type"] != "flyby":
						np.y += o.rad * .12 + 12.0
	var k := 1.0 if first else 1.0 - exp(-dt * float(s.get("stiff", 9.0)))
	first = false
	p = p.lerp(np, k)
	l = l.lerp(nl, k)
	n_t += dt
	var P: Pov = b.cabin.pov
	var hh: float = s.get("hand", .6) * P.shake_k
	var sh := minf(1.5, b.cam_shake) * P.shake_k
	var D := p.distance_to(l)
	c.global_position = p
	var roll: float = s.get("roll", 0.0)
	c.look_at(l + Vector3(Pov.noise(n_t * 1.1, 1) * .0045 * hh + Pov.noise(n_t * 19.0, 2) * .012 * sh, Pov.noise(n_t * 1.4, 4) * .0045 * hh + Pov.noise(n_t * 21.0, 5) * .012 * sh, 0) * D, Vector3(sin(roll), cos(roll), 0))
	var f = s.get("fov", 46.0)
	c.fov = lerpf(f[0], f[1], e) if f is Array else f
	c.near = 1.0
	var fd := D   # 對焦在主角艦身上，不是注視點
	if not s["at"] is Dictionary and s["at"].kind != "moon":
		var tv: Vector3 = F.origin - p
		if tv.angle_to(l - p) < .7:
			fd = minf(D, maxf(tv.length() - s["at"].rad * .35, 20.0))
	_dof(fd, float(s.get("dof", .5)) * .16)
	b.cam_shake *= exp(-dt * 2.0)
	if u >= 1.0:
		next()
	return true

func _dof(d: float, amount: float) -> void:
	var v: bool = amount > .005 and b.quality < 2
	attr.dof_blur_far_enabled = v
	attr.dof_blur_near_enabled = v
	attr.dof_blur_far_distance = d * 1.25
	attr.dof_blur_far_transition = d * 2.2
	attr.dof_blur_near_distance = d * .72
	attr.dof_blur_near_transition = d * .55
	attr.dof_blur_amount = amount

func _process(dt: float) -> void:
	if b == null:
		return
	var H := get_viewport().get_visible_rect().size
	var k := 0.0 if bars[0].size.y <= 0.0 else float(bars[0].get_meta("k", 0.0))
	k = move_toward(k, 1.0 if on and opt.get("bars", true) else 0.0, dt * 1.8)
	var h := H.y * .11 * smoothstep(0.0, 1.0, k)
	for i in range(2):
		var r: ColorRect = bars[i]
		r.set_meta("k", k)
		r.visible = k > 0.0
		r.size = Vector2(H.x, maxf(h, 1.0))
		r.position = Vector2(0, 0 if i == 0 else H.y - h)
	cap.visible = on and cap.text != "" and t > .35
	cap.modulate.a = clampf((t - .35) * 2.0, 0.0, 1.0)
	cap.position = Vector2(H.x * .05, H.y * .80)
	skip_l.visible = on
	skip_l.position = Vector2(H.x * .97 - skip_l.size.x, H.y * .94)
	help.position = Vector2((H.x - help.size.x) * .5, H.y - 40.0)
	if mb != null:
		mb.strength = 0.0 if photo or b.bpaused or not b.started else maxf(float(b.opt.get("motion_blur", 0.0)), 0.3 if on else 0.0) * clampf(1.0 / maxf(dt * 60.0, .5), .3, 1.6)

## 遊戲時間：親手擊沉大艦時短暫慢動作
func time(dt: float, real: float) -> float:
	if slow_t > 0.0:
		slow_t -= real
		return dt * (lerpf(1.0, slow, clampf(slow_t / .35, 0.0, 1.0)) if slow_t < .35 else slow)
	return dt

# ───────────── 重點演出 ─────────────
func clash_opening(done: Callable) -> void:   # 艦身掠過 → 陣線 → 螺絲星 → 推向艦首
	var h = b.launch.home()
	if h == null:
		done.call()
		return
	var m = b.moon_ship
	var c = null
	var L: Array = []
	for x in b.allies:
		if x.kind in ["cruis", "ipc"] and not x.dead:
			L.append(x)
	L.sort_custom(func(a, z): return a.pos.distance_squared_to(h.pos) < z.pos.distance_squared_to(h.pos))
	if L.size() > 2:
		c = L[2]
	var list: Array = [{"type": "flyby", "at": h, "dur": 3.6, "from": Vector3(-430, 230, -900), "to": Vector3(-250, 120, 260), "look": Vector3(60, 20, 500), "look1": Vector3(30, -10, 1500), "fov": [38.0, 46.0], "roll": .05, "name": "HERTA SPACE STATION", "dof": .3}]
	if c != null:
		list.append({"type": "dolly", "at": c, "dur": 2.9, "from": Vector3(150, 46, -330), "to": Vector3(118, 34, -150), "look": Vector3(0, 6, 900), "fov": 40.0, "roll": -.04, "name": "IPC BATTLE LINE" if c.kind == "ipc" else "XIANZHOU BATTLE LINE", "dof": .8})
	if m != null and not m.dead:
		list.append({"type": "orbit", "at": m, "dur": 2.8, "d0": m.rad * 2.5, "d1": m.rad * 2.25, "az": 2.2, "sweep": .16, "el0": .10, "fov": 42.0, "name": "SCREWLLUM STAR", "dof": 0.0})
	list.append({"type": "dolly", "at": h, "dur": 2.3, "from": Vector3(-60, 120, 2300), "to": Vector3(0, 30, 1180), "look": Vector3(0, 0, 600), "fov": [36.0, 30.0], "dof": .2, "stiff": 14.0})
	play(list, {"done": done})

func clash_ending(win: bool, at: Vector3, done: Callable) -> void:
	var h = b.launch.home()
	if win and h != null:
		var L: Array = [{"type": "orbit", "at": h, "dur": 4.6, "d0": 2500.0, "d1": 2900.0, "az": 2.4, "sweep": .55, "el0": .12, "el1": .30, "fov": [44.0, 50.0], "name": "HERTA SPACE STATION", "dof": .2}]
		for x in b.allies:
			if x.kind in ["cruis", "ipc"] and not x.dead:
				L.append({"type": "flyby", "at": x, "dur": 3.2, "from": Vector3(120, 40, 420), "to": Vector3(170, 60, -160), "look": Vector3(0, 0, 60), "look1": Vector3(0, 10, -20), "fov": 42.0, "dof": .8})
				break
		L.append({"type": "crane", "at": h, "dur": 4.4, "from": Vector3(900, 260, 2100), "to": Vector3(1500, 1200, 3600), "look": Vector3(0, 0, 300), "fov": [46.0, 54.0], "dof": 0.0})
		play(L, {"done": done, "hud": false})
		return
	var T := {"xf": Transform3D(Basis.IDENTITY, at)}
	play([{"type": "orbit", "at": T, "dur": 4.2, "d0": 1700.0, "d1": 2300.0, "az": .8, "sweep": .35, "el0": .16, "fov": 46.0, "hand": 1.6, "dof": .2}, {"type": "orbit", "at": T, "dur": 5.0, "d0": 2700.0, "d1": 5200.0, "az": 2.6, "sweep": .30, "el0": .30, "el1": .52, "fov": [48.0, 56.0], "hand": 1.0, "dof": 0.0}], {"done": done, "hud": false})

## 大艦擊沉：指揮官給 3 秒特寫（冷卻 45 秒）；飛行員與砲手親手擊沉時改為短暫慢動作，不動鏡頭
func kill(x, mine: bool) -> void:
	if not enabled() or b.doom > 0 or b.result != "" or on or photo or b.game_mode == "script" and b.role != "commander" and not mine:
		return
	if mine and b.role != "commander":
		slow = .32
		slow_t = 1.15
		return
	if b.role != "commander" or b.gt - last < 45.0 or b.gt < 25.0 or x.rad < 160.0:
		return
	if Vector2(x.pos.x - float(b.cc["tx"]), x.pos.z - float(b.cc["tz"])).length() > 9000.0 and not x.kind in ["hss", "cap", "xzd"]:
		return
	play([{"type": "orbit", "at": {"xf": Transform3D(b.basis_of(x), x.pos)}, "dur": 3.1, "d0": x.rad * 4.2 + 160.0, "d1": x.rad * 5.4 + 200.0, "az": randf() * TAU, "sweep": .5, "el0": .12, "el1": .24, "fov": [36.0, 42.0], "hand": 1.4, "dof": .6}])

# ───────────── 拍照模式（F2）：時間停住，自由移動鏡頭 ─────────────
func toggle_photo() -> void:
	if not b.started or b.bpaused or b.dying():
		return
	if on:
		end()
	photo = not photo
	help.visible = photo
	var c: Camera3D = b.cam
	var vp := get_viewport()
	if photo:
		help.text = PSTR.get(b.lang, PSTR["en"])
		pp = c.global_position
		var e := c.global_transform.basis.get_euler(EULER_ORDER_YXZ)
		ph = Vector3(e.x, e.y, 0)
		pfov = c.fov
		pv = Vector3.ZERO
		hud_was = b.hud_on
		b.hud_on = false
		b.cabin_hide()
		scale_was = vp.scaling_3d_scale
		msaa_was = vp.msaa_3d
		vp.scaling_3d_scale = 1.0   # 停格拍照：用最高畫質
		vp.msaa_3d = Viewport.MSAA_4X
		b._render_ships()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		b.hud_on = hud_was
		vp.scaling_3d_scale = scale_was
		vp.msaa_3d = msaa_was
		attr.dof_blur_far_enabled = false
		attr.dof_blur_near_enabled = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if b.role == "commander" else Input.MOUSE_MODE_CAPTURED
	for nm in ["SFX", "Voice"]:
		var i := AudioServer.get_bus_index(nm)
		if i >= 0:
			AudioServer.set_bus_mute(i, photo)

func _photo_cam(dt: float) -> void:
	var k := func(c: int) -> float: return 1.0 if Input.is_key_pressed(c) else 0.0
	ph.z += (k.call(KEY_Q) - k.call(KEY_E)) * dt * .5
	ap = clampf(ap + (k.call(KEY_X) - k.call(KEY_Z)) * dt * .5, 0.0, 1.0)
	var bs := Basis.from_euler(ph, EULER_ORDER_YXZ)
	pv = pv.lerp(bs * Vector3(k.call(KEY_D) - k.call(KEY_A), k.call(KEY_R) - k.call(KEY_F), k.call(KEY_S) - k.call(KEY_W)) * (1400.0 if Input.is_key_pressed(KEY_SHIFT) else 130.0), minf(1.0, dt * 6.0))
	pp += pv * dt
	var c: Camera3D = b.cam
	c.global_transform = Transform3D(bs, pp)
	c.fov = pfov
	# 自動對焦：畫面中央附近最近的艦
	var best := 1.0
	var d := 3000.0
	for list in [b.allies, b.enemies]:
		for x in list:
			if x.dead or x.hidden:
				continue
			var v: Vector3 = x.pos - pp
			var L := v.length()
			var a := v.angle_to(-bs.z) - atan2(x.rad * .6, maxf(L, 1.0))
			if a < .10 and a + L * 2e-6 < best:
				best = a + L * 2e-6
				d = maxf(L - x.rad * .5, 8.0)
	_dof(d, ap * .3)

func input(e: InputEvent) -> bool:   # 回傳 true＝吃掉
	if e is InputEventKey and e.pressed and not e.echo:
		var kc := (e as InputEventKey).keycode
		if kc == KEY_F2:
			toggle_photo()
			return true
		if photo:
			if kc == KEY_ENTER:
				_save()
			elif kc == KEY_H:
				help.visible = not help.visible
			elif kc == KEY_ESCAPE:
				toggle_photo()
			return true
		if on:
			if kc == KEY_SPACE or kc == KEY_ENTER:
				q.clear()
				end()
				return true
			return kc != KEY_ESCAPE
	if photo:
		if e is InputEventMouseMotion:
			var f := .0022 * pfov / 60.0
			ph.y -= e.relative.x * f
			ph.x = clampf(ph.x - e.relative.y * f, -1.55, 1.55)
		elif e is InputEventMouseButton and e.pressed:
			if e.button_index == MOUSE_BUTTON_WHEEL_UP:
				pfov = clampf(pfov / 1.08, 8.0, 100.0)
			elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				pfov = clampf(pfov * 1.08, 8.0, 100.0)
		return true
	return on and e is InputEventMouse

func _save() -> void:
	var hv := help.visible
	help.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	help.visible = hv
	var dir := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if dir == "":
		dir = OS.get_user_data_dir()
	var f := dir.path_join("space-war-%s.png" % Time.get_datetime_string_from_system().replace(":", "-"))
	var ok := im.save_png(f) == OK
	help.text = ("✓ " if ok else "✗ ") + f
	b.sfx_play("lock_acquired", null, -4.0)
