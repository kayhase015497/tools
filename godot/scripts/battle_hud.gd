extends Control
## 戰場 HUD：準星、目標框、雷達、護盾／船體／能量／飛彈、通訊紀錄、暫停畫面。用 _draw 直接畫，沒有場景節點。

var battle   # battle.gd（untyped：避免循環載入）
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
	battle._pf("hud", _t0) if battle != null else null

func _draw_all() -> void:
	if battle == null or not battle.started:
		return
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
		_draw_feed(false)
		return
	if battle.launch.on:
		battle.launch.draw_hud(self)
		_draw_feed(false)
		return
	var vp := size
	var c := vp * 0.5
	var P: Dictionary = battle.pl
	var ship = P["ship"]
	# 受傷紅暈
	if battle.hurt_k > 0.01:
		var a: float = battle.hurt_k * 0.35
		draw_rect(Rect2(0, 0, vp.x, 40), Color(1, 0, 0, a))
		draw_rect(Rect2(0, vp.y - 40, vp.x, 40), Color(1, 0, 0, a))
		draw_rect(Rect2(0, 0, 40, vp.y), Color(1, 0, 0, a))
		draw_rect(Rect2(vp.x - 40, 0, 40, vp.y), Color(1, 0, 0, a))
	if not P["dead"]:
		# 準星（駕駛艙視角跟著機頭，不跟著頭）
		var sc_ := c
		if battle.nose_c != Vector2.ZERO:
			c = battle.nose_c
		draw_arc(c, 18.0, 0, TAU, 32, Color(HUD_G, 0.6), 1.5)
		draw_line(c + Vector2(-30, 0), c + Vector2(-10, 0), Color(HUD_G, 0.7), 1.5)
		draw_line(c + Vector2(30, 0), c + Vector2(10, 0), Color(HUD_G, 0.7), 1.5)
		draw_line(c + Vector2(0, -30), c + Vector2(0, -10), Color(HUD_G, 0.7), 1.5)
		draw_line(c + Vector2(0, 30), c + Vector2(0, 10), Color(HUD_G, 0.7), 1.5)
		c = sc_
		battle.launch.draw_land(self)
		# 附近敵機／敵艦小標記
		var n := 0
		for e in battle.enemies:
			if e.dead:
				continue
			var dist: float = ship.pos.distance_to(e.pos)
			var big: bool = e.d["hp"] > 1000.0
			if dist > (6000.0 if big else 2200.0):
				continue
			var sp = _project(e.pos)
			if sp == null:
				continue
			n += 1
			if n > 60:
				break
			var r := 6.0 if not big else 12.0
			draw_rect(Rect2(sp - Vector2(r, r), Vector2(r, r) * 2.0), Color(COL_E, 0.6), false, 1.0)
		# 目標框
		var tg = P["target"]
		if tg != null and not tg.dead:
			var sp2 = _project(tg.pos)
			var dist2: float = ship.pos.distance_to(tg.pos)
			if sp2 != null:
				var r2 := clampf(tg.rad * 700.0 / maxf(dist2, 1.0), 14.0, 120.0)
				var rc := Rect2(sp2 - Vector2(r2, r2), Vector2(r2, r2) * 2.0)
				var k := r2 * 0.4
				for corner in [[rc.position, 1, 1], [rc.position + Vector2(rc.size.x, 0), -1, 1], [rc.position + Vector2(0, rc.size.y), 1, -1], [rc.end, -1, -1]]:
					var cp: Vector2 = corner[0]
					draw_line(cp, cp + Vector2(k * corner[1], 0), COL_T, 2.0)
					draw_line(cp, cp + Vector2(0, k * corner[2]), COL_T, 2.0)
				var lead: Vector3 = battle.lead_point(ship.pos, tg, 1900.0)
				var lp = _project(lead)
				if lp != null:
					draw_arc(lp, 7.0, 0, TAU, 16, COL_T, 1.5)
				_txt(sp2 + Vector2(r2 + 8, -r2), "%s  %.0fm" % [tg.d["name"], dist2], 14, COL_T)
				var hk: float = tg.hp / tg.hp_max
				draw_rect(Rect2(sp2 + Vector2(r2 + 8, -r2 + 4), Vector2(80, 6)), Color(0, 0, 0, 0.5))
				draw_rect(Rect2(sp2 + Vector2(r2 + 8, -r2 + 4), Vector2(80 * hk, 6)), COL_E)
				if tg.sh_max > 0.0:
					draw_rect(Rect2(sp2 + Vector2(r2 + 8, -r2 + 11), Vector2(80 * tg.sh / tg.sh_max, 4)), COL_A)
			else:
				var dir: Vector3 = battle.cam.global_transform.basis.inverse() * (tg.pos - battle.cam.global_position)
				var a2 := Vector2(dir.x, -dir.y).normalized()
				var ep := c + a2 * minf(vp.x, vp.y) * 0.42
				draw_line(ep, ep - a2 * 22.0 + a2.orthogonal() * 8.0, COL_T, 2.0)
				draw_line(ep, ep - a2 * 22.0 - a2.orthogonal() * 8.0, COL_T, 2.0)
		# 預警機建議目標
		var sg = P["suggest"]
		if sg != null and not sg.dead and sg != tg:
			var sp3 = _project(sg.pos)
			if sp3 != null:
				draw_colored_polygon(PackedVector2Array([sp3 + Vector2(0, -9), sp3 + Vector2(9, 0), sp3 + Vector2(0, 9), sp3 + Vector2(-9, 0)]), Color(COL_T, 0.35))
		if not (battle.cabin != null and battle.cabin.on):   # 座艙螢幕已經有這些數字
			# 左下：護盾／船體／能量
			var bx := 24.0
			var by := vp.y - 150.0
			_bar(Vector2(bx, by), Vector2(220, 16), P["shield"] / P["shield_max"], Color(0.3, 0.65, 1.0, 0.85), "SHIELD")
			_bar(Vector2(bx, by + 22), Vector2(220, 16), P["hull"] / P["hull_max"], Color(0.4, 1.0, 0.5, 0.85) if P["hull"] > P["hull_max"] * 0.35 else Color(1.0, 0.3, 0.3, 0.9), "HULL")
			_bar(Vector2(bx, by + 44), Vector2(220, 10), P["energy"] / 100.0, Color(1.0, 0.8, 0.3, 0.8), "")
			_bar(Vector2(bx, by + 58), Vector2(220, 10), P["heat"] / 100.0, Color(1.0, 0.5, 0.3, 0.8), "")
			var spd: float = (P["vel"] as Vector3).length()
			_txt(Vector2(bx, by + 92), "SPD %3.0f m/s   THR %3.0f%%%s" % [spd, P["thr"] * 100.0, "  BOOST" if P["boost"] else ""], 15)
			var mcol := Color(1.0, 0.7, 0.2) if (P["need_supply"] and int(battle.gt * 3.0) % 2 == 0) else HUD_G
			_txt(Vector2(bx, by + 110), "MSL %d" % P["missiles"], 15, mcol)
			if P["need_supply"]:
				var st = P.get("supply_tgt")
				var extra := ""
				if st != null:
					extra = "  → %s %.0fm" % [st.d["name"], ship.pos.distance_to(st.pos)]
				_txt(Vector2(bx + 80, by + 110), "RESUPPLY%s" % extra, 14, Color(1.0, 0.75, 0.3))
		elif P["need_supply"]:
			var st2 = P.get("supply_tgt")
			_txt(Vector2(0, vp.y * 0.70), "RESUPPLY" + ("" if st2 == null else "  → %s %.0fm" % [st2.d["name"], ship.pos.distance_to(st2.pos)]), 16, Color(1.0, 0.75, 0.3), HORIZONTAL_ALIGNMENT_CENTER, vp.x)
		# 雷達（右下）
		if battle.radar_on:
			_draw_radar(Vector2(vp.x - 110, vp.y - 120), 90.0, ship)
	else:
		if float(P["respawn"]) < 60.0:   # 結局時不再部署，不顯示倒數。只畫一次：以前同一行用兩種對齊各畫一遍，疊成一團
			draw_rect(Rect2(c.x - 260, c.y - 44, 520, 48), Color(0.02, 0.03, 0.05, 0.62))   # 底條：爆炸火球前也讀得清楚
			_txt(Vector2(0, c.y - 10), UIText.t("PILOT LOST · REDEPLOY IN %.0f", battle.lang) % ceilf(maxf(P["respawn"], 0.0)), 28, Color(1, 0.55, 0.5), HORIZONTAL_ALIGNMENT_CENTER, vp.x)
	# 上方：任務目標與狀態
	var hss_alive := false
	for a in battle.allies:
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
	_txt(Vector2(vp.x - 520, 22), ("GODOT build %d   FPS %d   " + UIText.t("ALLIES %d   LEGION %d   KILLS %d   WAVE %d", battle.lang)) % [battle.BUILD, fps, battle.allies.size(), battle.enemies.size(), battle.kills, battle.wave], 14, Color(0.7, 0.95, 0.9, 0.9), HORIZONTAL_ALIGNMENT_RIGHT, 510.0)
	if not P.is_empty() and P.get("msg", "") != "":
		draw_string(_font(), Vector2(0, c.y - 150), P["msg"], HORIZONTAL_ALIGNMENT_CENTER, vp.x, 22, Color(1, 0.4, 0.3))
	if battle.gt - battle.hud_note_t < 3.0:
		var al := clampf(3.0 - (battle.gt - battle.hud_note_t), 0.0, 1.0)
		draw_string(_font(), Vector2(0, c.y + 110), battle.hud_note_text, HORIZONTAL_ALIGNMENT_CENTER, vp.x, 22, Color(0.5, 1.0, 0.7, al))
	_draw_feed(false)
	# 按鍵提示
	_txt(Vector2(24, vp.y - 14), "Mouse steer  W/S throttle  Q/E roll  A/D/R/F strafe  Shift boost  X stop  LMB fire  RMB missile  T lock  Y next  U AWACS tgt  C focus  G charge  V cam  Z assist  N radar  Esc pause", 12, Color(0.6, 0.8, 0.8, 0.7))

func _draw_radar(ctr: Vector2, r: float, ship) -> void:
	draw_circle(ctr, r, Color(0, 0.05, 0.08, 0.55))
	draw_arc(ctr, r, 0, TAU, 48, Color(HUD_G, 0.5), 1.5)
	draw_arc(ctr, r * 0.5, 0, TAU, 32, Color(HUD_G, 0.2), 1.0)
	var inv: Basis = Basis(ship.q).inverse()
	var range_ := 6000.0
	var bk := {}   # Build 68：同色同大小的點合成一次畫（原本每艘艦一次）
	for list in [battle.allies, battle.enemies]:
		for e in list:
			if e.dead or e == ship:
				continue
			var rel: Vector3 = inv * (e.pos - ship.pos)
			var d2 := Vector2(-rel.x, -rel.z)   # 前方在上；本地 +X 是左
			var l := d2.length()
			if l > range_:
				d2 = d2 / l * range_
			var up := rel.y > 0.0
			var pt := ctr + Vector2(d2.x, d2.y) / range_ * r
			var big: bool = e.d["hp"] > 1000.0
			var col := COL_A if e.side == 0 else COL_E
			var hw := 3.0 if big else 1.5
			var bkey := (1 if e.side == 0 else 0) + (2 if big else 0) + (4 if up else 0)
			if not bk.has(bkey):
				bk[bkey] = [PackedVector2Array(), Color(col, 0.9 if up else 0.55), hw * 2.0]
			bk[bkey][0].append(pt - Vector2(hw, 0))
			bk[bkey][0].append(pt + Vector2(hw, 0))
	for q in bk.values():
		draw_multiline(q[0], q[1], q[2])
	var tg = battle.pl["target"]
	if tg != null and not tg.dead:
		var rel2: Vector3 = inv * (tg.pos - ship.pos)
		var dd := Vector2(-rel2.x, -rel2.z)
		if dd.length() > range_:
			dd = dd.normalized() * range_
		draw_arc(ctr + dd / range_ * r, 5.0, 0, TAU, 12, COL_T, 1.5)
	draw_line(ctr + Vector2(0, -6), ctr + Vector2(0, 6), HUD_G, 1.5)
	draw_line(ctr + Vector2(-4, 0), ctr + Vector2(4, 0), HUD_G, 1.5)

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
	_txt(Vector2(vp.x - 520, 22), ("GODOT build %d   FPS %d   " + UIText.t("SHIPS %d   LEGION %d   KILLS %d   SELECTED %d", battle.lang)) % [battle.BUILD, Engine.get_frames_per_second(), battle.allies.size(), battle.enemies.size(), battle.kills, battle.selected.size()], 14, Color(0.7, 0.95, 0.9, 0.9), HORIZONTAL_ALIGNMENT_RIGHT, 510.0)
	_draw_cmd_3d(cam, vp)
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

# 砲手 HUD：準星、目標括號、艦體／護盾、武器冷卻
func _draw_gunner() -> void:
	var vp := size
	var c := vp * 0.5
	var cam: Camera3D = battle.cam
	var sh = battle.gun_ship
	if sh == null:
		return
	var cy := Color(0.45, 0.95, 1.0)
	var zoom: float = 62.0 / battle.gun_fov
	draw_arc(c, 26.0, 0, TAU, 36, Color(cy, 0.7), 1.5)
	for sgn in [-1.0, 1.0]:
		draw_line(c + Vector2(sgn * 44.0, 0), c + Vector2(sgn * 14.0, 0), Color(cy, 0.8), 1.5)
		draw_line(c + Vector2(0, sgn * 44.0), c + Vector2(0, sgn * 14.0), Color(cy, 0.8), 1.5)
	draw_circle(c, 1.8, cy)
	_txt(c + Vector2(34, 40), "x%.1f" % zoom, 11, Color(cy, 0.7), HORIZONTAL_ALIGNMENT_LEFT, 80.0)
	_txt(Vector2(vp.x - 520, 22), ("GODOT build %d   FPS %d   " + UIText.t("LEGION %d   KILLS %d", battle.lang)) % [battle.BUILD, Engine.get_frames_per_second(), battle.enemies.size(), battle.kills], 14, Color(0.7, 0.95, 0.9, 0.9), HORIZONTAL_ALIGNMENT_RIGHT, 510.0)
	# 其他敵艦小標記
	var n := 0
	for e in battle.enemies:
		if e.dead or cam.is_position_behind(e.pos) or e == battle.gun_tgt:
			continue
		var sp := cam.unproject_position(e.pos)
		if not Rect2(Vector2.ZERO, vp).has_point(sp):
			continue
		n += 1
		if n > 90:
			break
		var big: bool = e.d["hp"] > 1000.0
		var r := 9.0 if big else 4.0
		draw_rect(Rect2(sp - Vector2(r, r), Vector2(r, r) * 2.0), Color(COL_E, 0.55), false, 1.0)
	# 鎖定目標
	var t = battle.gun_tgt
	if t != null and not t.dead and not cam.is_position_behind(t.pos):
		var tp := cam.unproject_position(t.pos)
		var dist := cam.global_position.distance_to(t.pos)
		var rad := clampf(t.rad / maxf(dist, 1.0) * vp.y * 0.5 / tan(deg_to_rad(cam.fov * 0.5)), 18.0, 200.0)
		var L := rad * 0.35
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var corner := tp + Vector2(sx * rad, sy * rad)
				draw_line(corner, corner - Vector2(sx * L, 0), Color(1.0, 0.4, 0.45), 2.0)
				draw_line(corner, corner - Vector2(0, sy * L), Color(1.0, 0.4, 0.45), 2.0)
		_txt(tp + Vector2(-100, -rad - 22), "%s   %.1f km" % [str(t.d["name"]).to_upper(), dist / 1000.0], 12, Color(1.0, 0.55, 0.6), HORIZONTAL_ALIGNMENT_CENTER, 200.0)
		draw_rect(Rect2(tp + Vector2(-40, -rad - 8), Vector2(80, 4)), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(tp + Vector2(-40, -rad - 8), Vector2(80.0 * clampf(t.hp / t.hp_max, 0.0, 1.0), 4)), Color(1.0, 0.35, 0.4))
	# 本艦狀態與武器（左下）
	var x := 28.0
	var y := vp.y - 190.0
	_txt(Vector2(x, y), "%s   [Q/E] SWITCH SHIP" % str(sh.d["name"]).to_upper(), 15, Color(cy, 0.95), HORIZONTAL_ALIGNMENT_LEFT, 500.0)
	y += 12.0
	draw_rect(Rect2(x, y, 320, 9), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(x, y, 320.0 * clampf(sh.hp / sh.hp_max, 0.0, 1.0), 9), Color(0.4, 1.0, 0.55))
	if sh.sh_max > 0.0:
		draw_rect(Rect2(x, y + 12, 320, 6), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(x, y + 12, 320.0 * clampf(sh.sh / sh.sh_max, 0.0, 1.0), 6), COL_A)
	y += 36.0
	var d: Dictionary = sh.d
	var bcd_max: float = float(d["beam"]["cd"]) * 0.7 if d.has("beam") else 1.0
	var mcd_max: float = float(d["msl"].get("cd", 5.0)) * 0.8 if d.has("msl") else 4.8
	var rows := [["BEAM  [LMB]", 1.0 - clampf(battle.gun_bcd / bcd_max, 0.0, 1.0) if d.has("beam") else 0.0, Color(1.0, 0.8, 0.4)],
		["CANNON [LMB]", 1.0 - clampf(battle.gun_pcd / 0.1, 0.0, 1.0), Color(0.5, 0.9, 1.0)],
		["MISSILE [RMB]", 1.0 - clampf(battle.gun_mcd / mcd_max, 0.0, 1.0), Color(1.0, 0.55, 0.45)]]
	for r in rows:
		_txt(Vector2(x, y), str(r[0]), 12, Color(0.75, 0.9, 0.95, 0.9), HORIZONTAL_ALIGNMENT_LEFT, 150.0)
		draw_rect(Rect2(x + 130, y - 10, 190, 8), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(x + 130, y - 10, 190.0 * float(r[1]), 8), r[2])
		y += 22.0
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
