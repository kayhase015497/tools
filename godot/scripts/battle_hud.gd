extends Control
@warning_ignore_start("shadowed_variable_base_class")   # 刻意的寫法，不必提醒（真正的錯誤才看得到）
## 戰場 HUD：準星、目標框、雷達、護盾／船體／能量／飛彈、通訊紀錄、暫停畫面。用 _draw 直接畫，沒有場景節點。

var battle   # battle.gd（untyped：避免循環載入）
var ch: CombatHud = null   # 飛行員與砲手的主體（build 88）
const COL_A := Color(0.35, 0.75, 1.0)
const COL_E := Color(1.0, 0.35, 0.45)
const COL_T := Color(1.0, 0.85, 0.3)
const HUD_G := Color(0.55, 1.0, 0.85)

func _font() -> Font:
	return ThemeDB.fallback_font

func _txt(pos: Vector2, text: String, size: int = 16, col: Color = HUD_G, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	draw_string(_font(), pos + Vector2(1, 1), text, align, width, size, Color(0, 0, 0, 0.8))
	draw_string(_font(), pos, text, align, width, size, col)

func _bar(pos: Vector2, size: Vector2, k: float, col: Color, label: String) -> void:
	draw_rect(Rect2(pos, size), Color(0, 0, 0, 0.45))
	draw_rect(Rect2(pos, Vector2(size.x * clampf(k, 0.0, 1.0), size.y)), col)
	draw_rect(Rect2(pos, size), Color(1, 1, 1, 0.35), false, 1.0)
	_txt(pos + Vector2(4, size.y - 3), label, 12, Color(1, 1, 1, 0.9))

func _project(p: Vector3) -> Variant:
	var cam: Camera3D = battle.cam
	if cam.is_position_behind(p):
		return null
	return cam.unproject_position(p)

func _draw() -> void:
	var _t0 := Time.get_ticks_usec()
	_draw_all()
	if battle != null:
		battle._pf("hud", _t0)

func _draw_all() -> void:
	if battle == null or not battle.started:
		return
	if ch == null:
		_fonts()
		ch = CombatHud.new(self, battle)
		ch.f1 = _mono
		ch.f2 = _mono_b
	ch.use(str(battle.opt.get("hud_style", "clean")), str(battle.opt.get("hud_lock", "auto")))
	if battle.role == "commander":
		if battle.hud_on:
			_draw_commander()
		return
	if battle.role == "gunner":
		if battle.hud_on:
			_draw_gunner()
		return
	if battle.pl.is_empty() or not battle.hud_on:
		return
	if battle.dying():
		return
	if battle.walking():
		battle.walk.draw_hud(self)
		ch.note_only(Vector2(size.x * .5, size.y * .5 + 140.0))
		_draw_feed(false)
		return
	if battle.launch.on:
		battle.launch.draw_hud(self)
		_draw_feed(false)
		return
	var vp := size
	var c := vp * 0.5
	var P: Dictionary = battle.pl
	# 受傷紅暈
	if battle.hurt_k > 0.01:
		var a: float = battle.hurt_k * 0.35
		draw_rect(Rect2(0, 0, vp.x, 40), Color(1, 0, 0, a))
		draw_rect(Rect2(0, vp.y - 40, vp.x, 40), Color(1, 0, 0, a))
		draw_rect(Rect2(0, 0, 40, vp.y), Color(1, 0, 0, a))
		draw_rect(Rect2(vp.x - 40, 0, 40, vp.y), Color(1, 0, 0, a))
	if not P["dead"]:
		ch.pilot()
	# 上方：任務目標與狀態
	var hss_alive := false
	for a in battle.bigs():
		if a.kind == "hss" and not a.dead:
			hss_alive = true
			if battle.obj_on:
				draw_rect(Rect2(c.x - 150, 40, 300, 8), Color(0, 0, 0, 0.5))
				draw_rect(Rect2(c.x - 150, 40, 300 * a.hp / a.hp_max, 8), Color(1.0, 0.85, 0.4))
				if a.sh_max > 0.0:
					draw_rect(Rect2(c.x - 150, 49, 300 * a.sh / a.sh_max, 4), COL_A)
	if battle.obj_on:
		pass
		if not hss_alive:
			draw_string(_font(), Vector2(0, 66), "HSS DESTROYED", HORIZONTAL_ALIGNMENT_CENTER, vp.x, 26, Color(1, 0.3, 0.3))
	if battle.game_mode == "script":   # 鐵墓血條（只降到 80%：鐵墓不會倒下）
		var bf: float = battle.iron_frac()
		draw_string(_font(), Vector2(vp.x - 330, 52), "IRONTOMB", HORIZONTAL_ALIGNMENT_RIGHT, 320.0, 13, Color(1.0, 0.45, 0.55))
		draw_rect(Rect2(vp.x - 330, 58, 320, 8), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(vp.x - 330, 58, 320.0 * bf, 8), Color(1.0, 0.3, 0.4))
	var fps := Engine.get_frames_per_second()
	_txt(Vector2(vp.x - 520, 22), ("GODOT build %d   FPS %d   " + UIText.t("ALLIES %d   LEGION %d   KILLS %d   WAVE %d" if battle.swarm == null else "ALLIES %d   SWARM %d   KILLS %d   WAVE %d", battle.lang)) % [battle.BUILD, fps, battle.allies.size(), _foes(), battle.kills, battle.wave], 14, Color(0.7, 0.95, 0.9, 0.9), HORIZONTAL_ALIGNMENT_RIGHT, 510.0)
	_draw_feed(false)
	# 按鍵提示
	_txt(Vector2(24, vp.y - 14), "Mouse steer  W/S throttle  Q/E roll  A/D/R/F strafe  Shift boost  X stop  LMB fire  RMB missile  T lock  Y next  U AWACS tgt  C focus  G charge  V cam  Z assist  N radar  Esc pause", 12, Color(0.6, 0.8, 0.8, 0.7))

# ───────────── 指揮官 HUD ─────────────
func _draw_commander() -> void:
	var vp := size
	var cam: Camera3D = battle.cam
	# 任務目標與血條（同飛行員模式）
	if battle.obj_on:
		pass
	if battle.game_mode == "script":
		var bf: float = battle.iron_frac()
		_txt(Vector2(vp.x - 330, 52), "IRONTOMB", 13, Color(1.0, 0.45, 0.55), HORIZONTAL_ALIGNMENT_RIGHT, 320.0)
		draw_rect(Rect2(vp.x - 330, 58, 320, 8), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(vp.x - 330, 58, 320.0 * bf, 8), Color(1.0, 0.3, 0.4))
	_txt(Vector2(vp.x - 520, 22), ("GODOT build %d   FPS %d   " + UIText.t("SHIPS %d   LEGION %d   KILLS %d   SELECTED %d" if battle.swarm == null else "SHIPS %d   SWARM %d   KILLS %d   SELECTED %d", battle.lang)) % [battle.BUILD, Engine.get_frames_per_second(), battle.allies.size(), _foes(), battle.kills, battle.selected.size()], 14, Color(0.7, 0.95, 0.9, 0.9), HORIZONTAL_ALIGNMENT_RIGHT, 510.0)
	_draw_cmd_3d(cam, vp)
	ch.note_only(Vector2(vp.x * .5, vp.y - 120.0))
	# 選取環
	for u in battle.selected:
		if u.dead or cam.is_position_behind(u.pos):
			continue
		var sp := cam.unproject_position(u.pos)
		var r: float = maxf(battle._screen_radius(u) * 1.15, 9.0)
		draw_arc(sp, r, 0, TAU, 28, Color(0.4, 1.0, 0.8, 0.9), 1.6)
	# 敵艦小標記（大艦＋近處的）
	var n := 0
	for e in battle.enemies:
		if e.dead or cam.is_position_behind(e.pos):
			continue
		var big: bool = e.d["hp"] > 1000.0
		var sp2 := cam.unproject_position(e.pos)
		if not Rect2(Vector2.ZERO, vp).has_point(sp2):
			continue
		n += 1
		if n > 120:
			break
		var rr := 5.0 if not big else 11.0
		draw_rect(Rect2(sp2 - Vector2(rr, rr), Vector2(rr, rr) * 2.0), Color(COL_E, 0.7), false, 1.0)
		if big:
			draw_rect(Rect2(sp2 + Vector2(-16, 14), Vector2(32.0 * e.hp / e.hp_max, 3)), Color(COL_E, 0.9))
	# 命令標記（擴散圓）
	for m in battle.cmd_marks:
		if cam.is_position_behind(m["pos"]):
			continue
		var t: float = m["t"] / 1.4
		var mp := cam.unproject_position(m["pos"])
		draw_arc(mp, 10.0 + t * 40.0, 0, TAU, 24, Color(m["col"], 1.0 - t), 2.0)
		draw_circle(mp, 3.0, Color(m["col"], 1.0 - t))
	# 框選框
	if battle.drag["on"] and not battle.drag["rot"] and battle.drag["moved"]:
		var r2 := Rect2(Vector2(minf(battle.drag["x0"], battle.drag["x1"]), minf(battle.drag["y0"], battle.drag["y1"])), Vector2(absf(battle.drag["x1"] - battle.drag["x0"]), absf(battle.drag["y1"] - battle.drag["y0"])))
		draw_rect(r2, Color(0.4, 1.0, 0.8, 0.12))
		draw_rect(r2, Color(0.4, 1.0, 0.8, 0.9), false, 1.5)
	# 小地圖（左下）：鐵墓＝紅圈，友軍藍點、敵軍紅點、鏡頭中心黃框；點擊可移動鏡頭
	var ms := 240.0
	var mr := Rect2(Vector2(20, vp.y - ms - 20), Vector2(ms, ms))
	battle.mini_rect = mr
	draw_rect(mr, Color(0.01, 0.04, 0.08, 0.7))
	draw_rect(mr, Color(0.56, 0.9, 1.0, 0.4), false, 1.0)
	var wx0: float = battle.MINI_X0
	var wx1: float = battle.MINI_X1
	var wz0: float = battle.MINI_Z0
	var wz1: float = battle.MINI_Z1
	if battle.tomb_on:
		_draw_tomb_mini(mr, ms)
	for list in [battle.allies, battle.enemies]:
		for u in list:
			if u.dead:
				continue
			var p := mr.position + Vector2((u.pos.x - wx0) / (wx1 - wx0) * ms, (u.pos.z - wz0) / (wz1 - wz0) * ms)
			if not mr.has_point(p):
				continue
			var bg: bool = u.d["hp"] > 1000.0
			var col := COL_A if u.side == 0 else COL_E
			if battle.selected.has(u):
				col = Color(0.4, 1.0, 0.8)
			draw_rect(Rect2(p - Vector2(1.5, 1.5) * (2.0 if bg else 1.0), Vector2(3, 3) * (2.0 if bg else 1.0)), col)
	var cpos := mr.position + Vector2((float(battle.cc["tx"]) - wx0) / (wx1 - wx0) * ms, (float(battle.cc["tz"]) - wz0) / (wz1 - wz0) * ms)
	draw_rect(Rect2(cpos - Vector2(6, 6), Vector2(12, 12)), Color(1.0, 0.85, 0.3), false, 1.5)
	_txt(Vector2(270, vp.y - 98), UIText.t("LMB select·box·dbl-click type   RMB click: move/focus   RMB drag: rotate   Wheel: zoom   WASD: pan   Q/E: plane height   F: focus   Ctrl+1-9: groups   Tab: pilot", battle.lang), 12, Color(0.6, 0.8, 0.8, 0.8), HORIZONTAL_ALIGNMENT_LEFT, vp.x - 290.0)
	_draw_feed(true)

# 砲手 HUD：主體在 combat_hud.gd
func _draw_gunner() -> void:
	if battle.gun_ship == null:
		return
	var vp := size
	ch.gunner()
	ch.note_only(Vector2(vp.x * .5, vp.y * .5 - 172.0 * ch.u))
	_txt(Vector2(vp.x - 520, 22), ("GODOT build %d   FPS %d   " + UIText.t("LEGION %d   KILLS %d" if battle.swarm == null else "SWARM %d   KILLS %d", battle.lang)) % [battle.BUILD, Engine.get_frames_per_second(), _foes(), battle.kills], 14, Color(0.7, 0.95, 0.9, 0.9), HORIZONTAL_ALIGNMENT_RIGHT, 510.0)
	_txt(Vector2(vp.x * 0.5 - 450, vp.y - 24), "Mouse: aim   LMB: beams + cannons   RMB: missiles   Wheel: zoom   Q/E: switch ship   Tab: pilot   Esc: pause", 12, Color(0.6, 0.8, 0.8, 0.8), HORIZONTAL_ALIGNMENT_CENTER, 900.0)
	_draw_feed(false)

func _draw_tomb_mini(mr: Rect2, ms: float) -> void:
	var wx0: float = battle.MINI_X0
	var wx1: float = battle.MINI_X1
	var wz0: float = battle.MINI_Z0
	var wz1: float = battle.MINI_Z1
	var tp := mr.position + Vector2((battle.TOMB_POS.x - wx0) / (wx1 - wx0) * ms, (battle.TOMB_POS.z - wz0) / (wz1 - wz0) * ms)
	draw_circle(tp, 7.0, Color(1.0, 0.3, 0.4, 0.8))
	draw_arc(tp, battle.TOMB_AURA / (wx1 - wx0) * ms, 0, TAU, 32, Color(1.0, 0.3, 0.4, 0.4), 1.0)

# 3D 指揮輔助：指令平面格線（Q/E 升降）、選取單位的垂直落線（看高低）、移動目標線、游標落點＋高度讀數、選取統計
func _draw_cmd_3d(cam: Camera3D, vp: Vector2) -> void:
	var cc: Dictionary = battle.cc
	var ty: float = cc["ty"]
	var dist: float = cc["dist"]
	var step := 500.0
	for st in [100.0, 200.0, 500.0, 1000.0, 2000.0, 5000.0]:
		step = st
		if st * 8.0 >= dist * 0.7:
			break
	var cx: float = roundf(float(cc["tx"]) / step) * step
	var cz: float = roundf(float(cc["tz"]) / step) * step
	var N := 8
	for i in range(-N, N + 1):
		var fade := 1.0 - absf(float(i)) / float(N + 1)
		var col := Color(0.4, 0.85, 1.0, 0.10 + 0.22 * fade)
		if i == 0:
			col.a = 0.4
		var a := Vector3(cx + i * step, ty, cz - N * step)
		var b := Vector3(cx + i * step, ty, cz + N * step)
		_line3(cam, a, b, col)
		var a2 := Vector3(cx - N * step, ty, cz + i * step)
		var b2 := Vector3(cx + N * step, ty, cz + i * step)
		_line3(cam, a2, b2, col)
	_txt(Vector2(vp.x * 0.5 - 150, 78), UIText.t("ORDER PLANE  ALT %+d   [Q/E]", battle.lang) % int(ty), 13, Color(0.5, 0.9, 1.0, 0.9), HORIZONTAL_ALIGNMENT_CENTER, 300.0)
	# 選取單位：垂直落線＋移動目標線
	var n := 0
	for u in battle.selected:
		if u.dead:
			continue
		n += 1
		if n > 160:
			break
		var up: bool = u.pos.y > ty
		if battle.selected.size() <= 60 or u.d["hp"] > 1000.0:   # 人多時只給大艦畫落線，避免畫面變蜘蛛網
			_line3(cam, u.pos, Vector3(u.pos.x, ty, u.pos.z), Color(0.35, 1.0, 0.75, 0.25) if up else Color(1.0, 0.7, 0.3, 0.25))
		if battle.selected.size() <= 20 and not u.order.is_empty() and u.order.get("type", "") == "move":
			_line3(cam, u.pos, u.order["pos"], Color(0.55, 0.9, 1.0, 0.35))
	var oc = battle.sel_centroid()
	if oc != null and battle.selected.size() > 20:   # 大編隊：只畫一條「編隊中心→目標」
		for u in battle.selected:
			if not u.dead and not u.order.is_empty() and u.order.get("type", "") == "move":
				_line3(cam, oc, u.order["pos"], Color(0.55, 0.9, 1.0, 0.6))
				break
	# 游標：落點環＋高度讀數；懸停敵艦時顯示集火括號
	var mp: Vector2 = battle.cmd_hover
	if mp.x >= 0.0 and not battle.selected.is_empty() and not battle.mini_rect.has_point(mp):
		var e = battle.pick_enemy(mp)
		if e != null:
			if not cam.is_position_behind(e.pos):
				var sp := cam.unproject_position(e.pos)
				var r: float = maxf(battle._screen_radius(e) * 1.25, 16.0)
				draw_arc(sp, r, 0, TAU, 28, Color(1.0, 0.35, 0.43, 0.9), 2.0)
				_txt(sp + Vector2(-60, -r - 6), "FOCUS FIRE", 11, Color(1.0, 0.5, 0.55), HORIZONTAL_ALIGNMENT_CENTER, 120.0)
		else:
			var g = battle.ground_point(mp)
			if g != null:
				var gv: Vector3 = g
				var pts := PackedVector2Array()
				var rr := maxf(step * 0.35, 120.0)
				var ok := true
				for k in range(25):
					var ang := k * TAU / 24.0
					var w := gv + Vector3(cos(ang) * rr, 0, sin(ang) * rr)
					if cam.is_position_behind(w):
						ok = false
						break
					pts.append(cam.unproject_position(w))
				if ok:
					draw_polyline(pts, Color(0.6, 1.0, 0.9, 0.9), 1.6)
				if not cam.is_position_behind(gv):
					var gp := cam.unproject_position(gv)
					draw_circle(gp, 2.5, Color(0.6, 1.0, 0.9))
					_txt(gp + Vector2(10, -8), "MOVE  ALT %+d" % int(gv.y), 11, Color(0.6, 1.0, 0.9), HORIZONTAL_ALIGNMENT_LEFT, 200.0)
	# 選取統計
	var cnt := {}
	for u in battle.selected:
		if not u.dead:
			var kk: String = u.kind
			cnt[kk] = int(cnt.get(kk, 0)) + 1
	var line := UIText.t("SELECTED %d", battle.lang) % battle.selected.size()
	for k in cnt.keys():
		line += "   %s×%d" % [str(k).to_upper(), cnt[k]]
	_txt(Vector2(20, vp.y - 290), line, 12, Color(0.4, 1.0, 0.8, 0.95), HORIZONTAL_ALIGNMENT_LEFT, 700.0)

func _line3(cam: Camera3D, a: Vector3, b: Vector3, col: Color) -> void:
	if cam.is_position_behind(a) or cam.is_position_behind(b):
		return
	draw_line(cam.unproject_position(a), cam.unproject_position(b), col, 1.0)

# ───────────── 左右資訊流（對照網頁版 #b-left / #b-radio：色條＋漸層底＋滑入／淡出）─────────────
const FEED_CYAN := Color("8fe6ff")
const FEED_GOLD := Color("ffd98a")
const FEED_RED := Color("ff4466")
const FEED_GREEN := Color("7dffb0")
const FEED_AMBER := Color("ffb04a")
func _foes() -> int:
	return battle.enemies.size() if battle.swarm == null else battle.swarm.count()

## 蟲群任務面板（Build 100）：剩餘數量與上限、下一波倒數、王蟲血條與繁殖倒數
func _swarm_panel() -> void:
	if battle.swarm == null:
		return
	_fonts()
	var sw: SwarmFx = battle.swarm
	var w := clampf(size.x * .2, 230.0, 320.0)
	var x := size.x - w - 10.0
	var f := clampf(float(sw.count()) / sw.cap, 0.0, 1.0)
	var hot := f > .6
	var c := Color(1.0, 0.32, 0.36) if hot else Color(0.95, 0.5, 0.75)
	draw_string(_mono_b, Vector2(x, 50), UIText.t("SWARM", battle.lang) + "  %d" % sw.count(), HORIZONTAL_ALIGNMENT_LEFT, w, 13, c)
	var nx := UIText.t("NEXT WAVE", battle.lang) + "  %02d" % maxi(0, int(battle.next_wave - battle.gt))
	draw_string(_mono, Vector2(x, 50), nx, HORIZONTAL_ALIGNMENT_RIGHT, w, 12, Color(0.75, 0.85, 0.95, 0.85))
	draw_rect(Rect2(x, 55, w, 5), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(x, 55, w * f, 5), c)
	var k = battle.king
	if k != null and not k.dead:
		var bw := minf(size.x * .33, 620.0)
		var bx := (size.x - bw) * .5
		var by := 74.0
		var ck := Color(0.25, 0.7, 1.0)
		draw_string(_mono_b, Vector2(bx, by), UIText.t("STARCRUSHER SWARM KING · SKARACABAZ", battle.lang), HORIZONTAL_ALIGNMENT_LEFT, bw, 13, ck)
		draw_string(_mono, Vector2(bx, by), UIText.t("BREEDING", battle.lang) + "  %d" % maxi(0, int(sw.breed_t)), HORIZONTAL_ALIGNMENT_RIGHT, bw, 11, Color(ck, 0.8))
		draw_rect(Rect2(bx, by + 6, bw, 9), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(bx, by + 6, bw * clampf(k.hp / k.hp_max, 0, 1), 9), ck)
		draw_rect(Rect2(bx, by + 16, bw * clampf(k.sh / maxf(k.sh_max, 1.0), 0, 1), 3), Color(0.8, 0.92, 1.0))
		if sw.act != "":
			draw_string(_mono_b, Vector2(bx, by + 36), {"beam": UIText.t("⚠ BEAM CHARGING", battle.lang), "spear": UIText.t("⚠ LIGHT SPEARS", battle.lang), "kami": UIText.t("⚠ SUICIDE SWARM", battle.lang), "bomb": UIText.t("⚠ CRYSTAL CORE", battle.lang)}[sw.act], HORIZONTAL_ALIGNMENT_CENTER, bw, 14, Color(1.0, 0.75, 0.3, 0.6 + 0.4 * sin(battle.gt * 12.0)))

var _mono: Font = null
var _mono_b: Font = null

func _fonts() -> void:
	if _mono != null:
		return
	var fb: Font = ThemeDB.fallback_font
	var f1: FontFile = load("res://assets/fonts/SpaceMono-Regular.ttf")
	var f2: FontFile = load("res://assets/fonts/SpaceMono-Bold.ttf")
	f1.fallbacks = [fb]
	f2.fallbacks = [fb]
	_mono = f1
	_mono_b = f2

# 橫向漸層底：from_left＝由左往右淡出，否則由右往左
func _grad(r: Rect2, c: Color, from_left: bool) -> void:
	var t := Color(c.r, c.g, c.b, 0.0)
	var cols := PackedColorArray([c, t, t, c]) if from_left else PackedColorArray([t, c, c, t])
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), cols)

func _wrap_h(text: String, font: Font, fs: int, w: float) -> float:
	return font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, w, fs).y

func _draw_feed(commander: bool) -> void:
	_fonts()
	_swarm_panel()
	var vp := size
	var k := clampf(minf(vp.x, vp.y) / 720.0, 0.8, 1.4)
	var lw: float = minf(vp.x * 0.4, 400.0 * k)
	var x := 16.0
	var y := 70.0 * k
	var now: float = battle.gt
	# 任務目標（金色左色條）
	if battle.obj_on:
		var otxt: String = battle.obj_text()
		var oh := 11.0 * k + 6.0 + _wrap_h(otxt, _mono_b, int(17 * k), lw - 14.0) + 8.0
		_grad(Rect2(x, y, lw, oh), Color(0.16, 0.12, 0.03, 0.75), true)
		draw_rect(Rect2(x, y, 3, oh), FEED_GOLD)
		draw_string(_mono, Vector2(x + 11, y + 14 * k), str(battle.tr_("objLabel")).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, lw, int(10 * k), Color(FEED_GOLD, 0.8))
		draw_multiline_string(_mono_b, Vector2(x + 11 + 1, y + 34 * k + 1), otxt, HORIZONTAL_ALIGNMENT_LEFT, lw - 14.0, int(17 * k), -1, Color(0, 0, 0, 0.7))
		draw_multiline_string(_mono_b, Vector2(x + 11, y + 34 * k), otxt, HORIZONTAL_ALIGNMENT_LEFT, lw - 14.0, int(17 * k), -1, Color(1.0, 0.953, 0.81))
		y += oh + 10.0
	# 通訊紀錄（青色／警告紅色左色條，滑入、最後 1 秒淡出）
	var fs := int(12 * k)
	for l in battle.log_lines:
		var age: float = now - float(l["t"])
		if age > 12.0:
			continue
		var txt: String = str(l.get("zh", l["text"])) if battle.lang == "zh" else str(l.get("en", l["text"]))
		var warn: bool = l["warn"]
		var a := clampf((12.0 - age) / 1.0, 0.0, 1.0) * clampf(age / 0.25, 0.0, 1.0)
		var slide := (1.0 - clampf(age / 0.4, 0.0, 1.0)) * -18.0
		var th := _wrap_h(txt, _mono, fs, lw - 14.0) + 6.0
		var rc := Rect2(x + slide, y, lw, th)
		_grad(rc, Color(0.2, 0.08, 0.1, 0.7 * a) if warn else Color(0.04, 0.08, 0.16, 0.7 * a), true)
		draw_rect(Rect2(rc.position.x, rc.position.y, 2, th), Color(FEED_RED if warn else FEED_CYAN, a))
		draw_multiline_string(_mono, rc.position + Vector2(10, fs + 2), txt, HORIZONTAL_ALIGNMENT_LEFT, lw - 14.0, fs, -1, Color(1.0, 0.82, 0.855, a) if warn else Color(0.9, 0.95, 1.0, a))
		y += th + 6.0
	if commander:
		return
	# 無線電（右側，右色條，依類別著色）
	var rw := minf(vp.x * 0.34, 310.0 * k)
	var rx := vp.x - 16.0
	var ry := 86.0 * k
	var tnow := Time.get_ticks_msec() / 1000.0
	for rl in battle.radio_lines:
		var age2: float = tnow - float(rl["t"])
		var life := float(rl["life"])
		if age2 > life:
			continue
		var a2 := clampf((life - age2) / 1.0, 0.0, 1.0) * clampf(age2 / 0.2, 0.0, 1.0)
		var slide2 := (1.0 - clampf(age2 / 0.35, 0.0, 1.0)) * 18.0
		var cat: String = str(rl["cat"])
		var bc: Color = FEED_CYAN
		if cat == "hit":
			bc = FEED_AMBER
		elif cat == "final":
			bc = FEED_RED
		elif cat == "kill":
			bc = FEED_GREEN
		var rtxt: String = str(rl["text"])
		var rfs := int(12 * k)
		var th2 := 14.0 * k + _wrap_h(rtxt, _mono, rfs, rw - 12.0) + 8.0
		var rr := Rect2(rx - rw + slide2, ry, rw, th2)
		_grad(rr, Color(0.04, 0.08, 0.16, 0.72 * a2), false)
		draw_rect(Rect2(rr.end.x - 2, rr.position.y, 2, th2), Color(bc, a2))
		draw_string(_mono_b, Vector2(rr.position.x, rr.position.y + 11 * k), str(rl["cs"]), HORIZONTAL_ALIGNMENT_RIGHT, rw - 10.0, int(10 * k), Color(bc, a2))
		draw_multiline_string(_mono, Vector2(rr.position.x, rr.position.y + 11 * k + rfs + 3), rtxt, HORIZONTAL_ALIGNMENT_RIGHT, rw - 10.0, rfs, -1, Color(0.81, 0.89, 0.96, a2) if cat != "final" else Color(1.0, 0.82, 0.855, a2))
		ry += th2 + 5.0
