extends Control
@warning_ignore_start("shadowed_variable_base_class", "int_as_enum_without_cast")   # 刻意的寫法，不必提醒（真正的錯誤才看得到）
## 戰場介面層（標題選單、字幕、遮幕、結尾字卡）。HUD 的準星／雷達／血條在 battle_hud.gd。
## 選單：模式（劇本 5 分鐘／自由無限）、角色（飛行員；指揮官尚未移植）、介面語言（英／中／日／韓）、配音（跟隨／英／中／日／韓／關）。
## 字幕：兩個框——center（畫面中央，來古士的大段台詞）、sub（下方，其他角色）；逐字浮現，時間依語音長度。

var battle   # battle.gd
var menu: Control
var veil: ColorRect
var veil_tw: Tween
var subs := {}
var end_box: VBoxContainer
var end_labels: Array = []
var sel_mode := "script"
var sel_role := "pilot"
var sel_lang := "en"
var sel_voice := "follow"
var lbl := {}
var groups := {}
var cmd_bar: Control
var tomb_btn: Button
var pause_menu: Control
var pause_rows := {}
var lbl_pause: Label
var pause_ok: Button
var pause_tabs: TabContainer
var _pause_busy := false
const CYAN := Color(0.56, 0.9, 1.0)
const LANGS := [["en", "English"], ["zh", "繁體中文"], ["ja", "日本語"], ["ko", "한국어"]]
const VOICES := [["follow", ""], ["en", "English"], ["zh", "中文"], ["ja", "日本語"], ["ko", "한국어"], ["off", ""]]

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil = ColorRect.new()   # 遮幕在最底層：字幕與結尾字卡要畫在黑幕／白幕之上
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.color = Color(0, 0, 0, 0)
	add_child(veil)
	_build_resp()
	var cf := ConfigFile.new()   # 語言：上次選的 → 系統語言 → 英文
	var sys := OS.get_locale_language()
	if cf.load(battle.SETTINGS_PATH) == OK and cf.has_section_key("ui", "lang"):
		sys = str(cf.get_value("ui", "lang"))
	for o in LANGS:
		if o[0] == sys:
			sel_lang = sys
	battle.lang = sel_lang
	_build_subs()
	_build_end()
	_build_menu()
	_build_pause()
	_build_cmd_bar()

func _process(_dt: float) -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	_resp_tick()
	if menu.visible and not battle.started and absf(size.y - menu_h) > 2.0:   # 視窗大小改變：依新高度重排選單
		var at := menu.get_index()
		menu.free()
		_build_menu()
		move_child(menu, at)
	if cmd_bar != null:
		cmd_bar.visible = battle != null and battle.started and battle.role == "commander" and battle.hud_on and not battle.bpaused
		_layout_cmd_bar()

func S(key: String) -> Variant:
	var d: Dictionary = battle.data["str"][sel_lang]
	return d.get(key, battle.data["str"]["en"].get(key, ""))

# ───────────── 選單 ─────────────
func _label(text: String, size: int, col: Color = Color.WHITE, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

## Build 63：左側標題＋模式＋角色＋出擊，語言列固定右上角（各用自己的文字），右側留給即時場景（menu_stage.gd，選哪個模式就換哪個景）
var menu_k := 1.0       # 介面倍率（依視窗高度）
var menu_h := 0.0
var keys_panel: PanelContainer
var keys_text: RichTextLabel
var keys_on := false
var lang_btns := {}

func _px(v: float) -> int:
	return roundi(v * menu_k)

func _box(bg: Color, border: Color = Color(0, 0, 0, 0), bw: Vector4 = Vector4.ZERO, pad: Vector2 = Vector2(14, 8), rad: float = 0.0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.border_width_left = ceili(bw.x * menu_k)
	b.border_width_top = ceili(bw.y * menu_k)
	b.border_width_right = ceili(bw.z * menu_k)
	b.border_width_bottom = ceili(bw.w * menu_k)
	b.content_margin_left = pad.x * menu_k
	b.content_margin_right = pad.x * menu_k
	b.content_margin_top = pad.y * menu_k
	b.content_margin_bottom = pad.y * menu_k
	b.set_corner_radius_all(_px(rad))
	return b

func _skin(b: Button, fs: float, normal: StyleBox, hover: StyleBox, on: StyleBox, fg: Color, fg_on: Color) -> void:
	b.add_theme_font_size_override("font_size", _px(fs))
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	b.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), Color(1.0, 0.85, 0.54, 0.9), Vector4(1.5, 1.5, 1.5, 1.5)))
	(b.get_theme_stylebox("focus") as StyleBoxFlat).draw_center = false
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", fg)
	b.add_theme_color_override("font_pressed_color", fg_on)
	b.add_theme_color_override("font_hover_pressed_color", fg_on)

## 粗體：Godot 內建字型沒有中日韓，改用系統字型的粗體（依語言排優先順序，避免漢字字形混用）
func _bold() -> Font:
	var f := SystemFont.new()
	var order := {"zh": ["Noto Sans TC", "Microsoft JhengHei UI", "Microsoft JhengHei", "PingFang TC", "Noto Sans CJK TC"], "ja": ["Noto Sans JP", "Yu Gothic UI", "Meiryo UI", "Hiragino Sans", "Noto Sans CJK JP"], "ko": ["Noto Sans KR", "Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR"], "en": ["Segoe UI", "Noto Sans", "Helvetica Neue"]}
	f.font_names = PackedStringArray((order[sel_lang] as Array) + ["sans-serif"])
	f.font_weight = 700
	f.multichannel_signed_distance_field = false
	return f

func _build_menu() -> void:
	menu_h = get_viewport_rect().size.y
	menu_k = clampf(minf(menu_h / 900.0, get_viewport_rect().size.x / 1500.0), 0.6, 2.6)
	lbl = {}
	groups = {}
	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(menu)
	for spec in [[Vector2(0, 0), Vector2(1, 0), [0.0, 0.34, 0.6, 0.8], [0.93, 0.78, 0.25, 0.0]], [Vector2(0, 1), Vector2(0, 0), [0.0, 0.2], [0.75, 0.0]]]:   # 左側與底部壓暗，讓字清楚
		var g := Gradient.new()
		g.offsets = PackedFloat32Array(spec[2])
		var cs := PackedColorArray()
		for a in spec[3]:
			cs.append(Color(0.02, 0.03, 0.062, a))
		g.colors = cs
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = spec[0]
		gt.fill_to = spec[1]
		var tr := TextureRect.new()
		tr.texture = gt
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		menu.add_child(tr)
	var mono: Font = load("res://assets/fonts/SpaceMono-Regular.ttf")
	# 左欄
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	mc.add_theme_constant_override("margin_left", _px(56))
	mc.add_theme_constant_override("margin_top", _px(70))
	mc.add_theme_constant_override("margin_bottom", _px(56))
	menu.add_child(mc)
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(_px(610), 0)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", _px(18))
	mc.add_child(vb)
	var tb := VBoxContainer.new()
	tb.add_theme_constant_override("separation", _px(4))
	vb.add_child(tb)
	lbl["title"] = _label("", _px(56), Color(0.955, 0.975, 1.0), HORIZONTAL_ALIGNMENT_LEFT)
	lbl["title"].add_theme_constant_override("line_spacing", _px(-10))
	tb.add_child(lbl["title"])
	lbl["title2"] = _label("", _px(18), Color(1.0, 0.85, 0.54), HORIZONTAL_ALIGNMENT_LEFT)
	lbl["title2"].add_theme_font_override("font", mono)
	tb.add_child(lbl["title2"])
	lbl["sub"] = _label("", _px(16), Color(0.72, 0.78, 0.85), HORIZONTAL_ALIGNMENT_LEFT)
	vb.add_child(lbl["sub"])
	# 模式：整列可點，說明直接寫在底下
	var ml := VBoxContainer.new()
	ml.add_theme_constant_override("separation", _px(4))
	vb.add_child(ml)
	var bgm := ButtonGroup.new()
	var mb := {}
	for id in ["script", "free", "clash", "swarm", "rift"]:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = bgm
		b.button_pressed = id == sel_mode
		b.custom_minimum_size = Vector2(0, _px(66))
		_skin(b, 16, _box(Color(0.035, 0.063, 0.12, 0.45), Color(0.56, 0.9, 1.0, 0.18), Vector4(3, 0, 0, 0)), _box(Color(0.09, 0.18, 0.31, 0.65), Color(0.56, 0.9, 1.0, 0.4), Vector4(3, 0, 0, 0)), _box(Color(0.13, 0.33, 0.49, 0.62), CYAN, Vector4(3, 0, 0, 0)), Color.WHITE, Color.WHITE)
		var iv := VBoxContainer.new()
		iv.set_anchors_preset(Control.PRESET_FULL_RECT)
		iv.offset_left = _px(18)
		iv.offset_right = _px(-12)
		iv.alignment = BoxContainer.ALIGNMENT_CENTER
		iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		iv.add_theme_constant_override("separation", _px(1))
		b.add_child(iv)
		var l1 := _label("", _px(19), Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
		var l2 := _label("", _px(13.5), Color(0.66, 0.74, 0.83), HORIZONTAL_ALIGNMENT_LEFT)
		for l in [l1, l2]:
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			iv.add_child(l)
		var id_: String = id
		b.pressed.connect(func(): _pick("mode", id_))
		ml.add_child(b)
		mb[id] = [b, l1, l2]
	groups["mode"] = mb
	_group(vb, "role", [["pilot", ""], ["commander", ""], ["gunner", ""]], sel_role)
	_group(vb, "voice", VOICES, sel_voice)
	var two := HBoxContainer.new()
	two.add_theme_constant_override("separation", _px(26))
	vb.add_child(two)
	_group(two, "gfx", [["0", ""], ["1", ""], ["2", ""]], str(clampi(int(battle.opt.get("preset", 1)), 0, 3)))
	_group(two, "fleet", [["1", "×1"], ["2", "×2"], ["3", "×3"], ["4", "×4"]], str(int(battle.opt.get("fleet_scale", 2))))
	var act := HBoxContainer.new()
	act.add_theme_constant_override("separation", _px(10))
	vb.add_child(act)
	var go := Button.new()
	_skin(go, 21, _box(CYAN, Color(0, 0, 0, 0), Vector4.ZERO, Vector2(46, 13), 4), _box(Color(0.78, 0.95, 1.0), Color(0, 0, 0, 0), Vector4.ZERO, Vector2(46, 13), 4), _box(Color(0.4, 0.75, 0.88), Color(0, 0, 0, 0), Vector4.ZERO, Vector2(46, 13), 4), Color(0.02, 0.06, 0.12), Color(0.02, 0.06, 0.12))
	go.add_theme_color_override("font_hover_color", Color(0.02, 0.06, 0.12))
	go.pressed.connect(_on_go)
	lbl["go"] = go
	act.add_child(go)
	for spec in [["set", func(): show_pause(true)], ["keys", func(): keys_on = not keys_on; keys_panel.visible = keys_on]]:
		var b2 := Button.new()
		var n := _box(Color(0.035, 0.063, 0.12, 0.65), Color(0.56, 0.9, 1.0, 0.28), Vector4(1, 1, 1, 1), Vector2(18, 10), 4)
		var h := _box(Color(0.11, 0.21, 0.36, 0.85), Color(0.56, 0.9, 1.0, 0.5), Vector4(1, 1, 1, 1), Vector2(18, 10), 4)
		_skin(b2, 15, n, h, h, Color(0.84, 0.88, 0.93), Color.WHITE)
		b2.pressed.connect(spec[1])
		b2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		act.add_child(b2)
		lbl[spec[0]] = b2
	# 右上角：語言
	var lp := PanelContainer.new()
	lp.add_theme_stylebox_override("panel", _box(Color(0.027, 0.047, 0.094, 0.82), Color(0.56, 0.9, 1.0, 0.28), Vector4(1, 1, 1, 1), Vector2(5, 4), 6))
	lp.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	lp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	lp.offset_right = _px(-56)
	lp.offset_left = lp.offset_right
	lp.offset_top = _px(24)
	menu.add_child(lp)
	var lh := HBoxContainer.new()
	lh.add_theme_constant_override("separation", _px(2))
	lp.add_child(lh)
	var globe := Globe.new()
	globe.custom_minimum_size = Vector2(_px(38), _px(20))
	lh.add_child(globe)
	var bgl := ButtonGroup.new()
	for o in LANGS:
		var lb := Button.new()
		lb.toggle_mode = true
		lb.button_group = bgl
		lb.button_pressed = o[0] == sel_lang
		lb.text = o[1]
		_skin(lb, 15.5, _box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), Vector4.ZERO, Vector2(13, 6), 4), _box(Color(0.56, 0.9, 1.0, 0.14), Color(0, 0, 0, 0), Vector4.ZERO, Vector2(13, 6), 4), _box(CYAN, Color(0, 0, 0, 0), Vector4.ZERO, Vector2(13, 6), 4), Color(0.78, 0.83, 0.89), Color(0.02, 0.06, 0.12))
		var lid: String = o[0]
		lang_btns[lid] = lb
		lb.pressed.connect(func(): _pick("lang", lid))
		lh.add_child(lb)
	# 右側：操作說明
	keys_panel = PanelContainer.new()
	keys_panel.add_theme_stylebox_override("panel", _box(Color(0.03, 0.055, 0.105, 0.94), Color(0.56, 0.9, 1.0, 0.28), Vector4(1, 1, 1, 1), Vector2(26, 22), 8))
	keys_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	keys_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	keys_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	keys_panel.offset_right = _px(-56)
	keys_panel.offset_left = keys_panel.offset_right
	keys_panel.visible = keys_on
	menu.add_child(keys_panel)
	keys_text = RichTextLabel.new()
	keys_text.bbcode_enabled = true
	keys_text.fit_content = true
	keys_text.custom_minimum_size = Vector2(_px(560), 0)
	keys_text.add_theme_font_size_override("normal_font_size", _px(16))
	keys_text.add_theme_constant_override("line_separation", _px(8))
	keys_panel.add_child(keys_text)
	# 底部：版權與版號
	lbl["legal"] = _label("", _px(12), Color(0.56, 0.62, 0.7), HORIZONTAL_ALIGNMENT_LEFT)
	lbl["legal"].set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	lbl["legal"].grow_vertical = Control.GROW_DIRECTION_BEGIN
	lbl["legal"].offset_left = _px(56)
	lbl["legal"].offset_right = _px(-56)
	lbl["legal"].offset_bottom = _px(-16)
	lbl["legal"].offset_top = lbl["legal"].offset_bottom
	menu.add_child(lbl["legal"])
	_refresh_text()

class Globe extends Control:
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.3 
		var col := Color(0.56, 0.9, 1.0)
		var w := maxf(1.2, size.y * 0.07)
		draw_arc(c, r, 0.0, TAU, 40, col, w, true)
		draw_line(c - Vector2(r, 0), c + Vector2(r, 0), col, w, true)
		var pts := PackedVector2Array()
		for i in range(33):
			var a := TAU * i / 32.0
			pts.append(c + Vector2(cos(a) * r * 0.44, sin(a) * r))
		draw_polyline(pts, col, w, true)

func _group(parent: Control, key: String, opts: Array, cur: String) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", _px(12))
	var title := _label("", _px(13.5), Color(0.58, 0.64, 0.72), HORIZONTAL_ALIGNMENT_LEFT)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", _px(-1))
	hb.add_child(row)
	var bg := ButtonGroup.new()
	var btns := {}
	for o in opts:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = bg
		var ln := Vector4(1, 1, 1, 1)
		_skin(b, 14, _box(Color(0.035, 0.063, 0.12, 0.65), Color(0.56, 0.9, 1.0, 0.24), ln, Vector2(12, 6)), _box(Color(0.09, 0.18, 0.31, 0.8), Color(0.56, 0.9, 1.0, 0.4), ln, Vector2(12, 6)), _box(Color(0.15, 0.32, 0.42, 0.85), CYAN, ln, Vector2(12, 6)), Color(0.78, 0.83, 0.89), Color.WHITE)
		b.button_pressed = (o[0] == cur)
		b.text = str(o[1])
		var id: String = o[0]
		b.pressed.connect(func(): _pick(key, id))
		row.add_child(b)
		btns[id] = b
	parent.add_child(hb)
	groups[key] = {"title": title, "btns": btns}

func _pick(key: String, id: String) -> void:
	match key:
		"mode":
			sel_mode = id
			battle.menu_scene(id)
		"role":
			sel_role = id
		"lang":
			sel_lang = id
			battle.lang = id
			battle.save_settings()
		"voice":
			sel_voice = id
			battle.voice_sel = id
		"gfx":
			var fs: Variant = battle.opt["fleet_scale"]
			battle.apply_quality(int(id))
			battle.opt["fleet_scale"] = fs
			battle.save_settings()
		"fleet":
			battle.opt["fleet_scale"] = int(id)
			battle.save_settings()
	_refresh_text()

func _refresh_text() -> void:
	var tp := str(S("title")).replace("・", "·").split("·")
	lbl["title"].text = tp[0].strip_edges()
	var bf := _bold()
	for c in [lbl["title"], lbl["go"], groups["mode"]["script"][1], groups["mode"]["free"][1], groups["mode"]["clash"][1], groups["mode"]["swarm"][1], groups["mode"]["rift"][1]]:
		(c as Control).add_theme_font_override("font", bf)
	(groups["mode"][sel_mode][0] as Button).button_pressed = true
	(lang_btns[sel_lang] as Button).button_pressed = true
	lbl["title2"].text = tp[1].strip_edges() if tp.size() > 1 else ""
	lbl["sub"].text = S("sub")
	for m in [["script", "hintScript"], ["free", "hintFree"], ["clash", "hintClash"], ["swarm", "hintSwarm"], ["rift", "hintRift"]]:
		var a: Array = groups["mode"][m[0]]
		(a[1] as Label).text = str(S(m[0]))
		(a[2] as Label).text = str(S(m[1]))
	(lbl["go"] as Button).text = S("go")
	(lbl["set"] as Button).text = str(S("menuSettings"))
	(lbl["keys"] as Button).text = str(S("menuControls"))
	lbl["legal"].text = str(S("legal")).replace("<br/>", " ") + "   Godot build %d" % battle.BUILD
	keys_text.text = "\n".join(PackedStringArray(S({"pilot": "keysPilot", "commander": "keysCmd", "gunner": "keysGunner"}[sel_role])))
	var g: Dictionary = groups
	for t in [["role", "role"], ["voice", "voiceLabel"], ["gfx", "menuGfx"], ["fleet", "menuFleet"]]:
		g[t[0]]["title"].text = str(S(t[1]))
	for id in ["pilot", "commander", "gunner"]:
		g["role"]["btns"][id].text = str(S(id))
	for i in range(3):
		g["gfx"]["btns"][str(i)].text = str((S("menuGfxOpt") as Array)[i])
	g["voice"]["btns"]["follow"].text = str(S("voiceFollow"))
	g["voice"]["btns"]["off"].text = str(S("voiceOff"))

func _on_go() -> void:
	if sel_mode == "rift":   # 陸戰是獨立場景（scripts/rift/）
		battle.save_settings()
		get_tree().change_scene_to_file("res://rift.tscn")
		return
	menu.visible = false
	battle.start_game(sel_mode, sel_lang, sel_voice, sel_role)
	refresh_role()

# ───────────── 字幕 ─────────────
func _build_subs() -> void:
	for k in ["center", "sub"]:
		var box := VBoxContainer.new()
		box.visible = false
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation", 4)
		var who := _label("", 15 if k == "sub" else 17, Color.WHITE)
		var txt := _label("", 22 if k == "sub" else 30, Color(0.95, 0.97, 1.0))
		box.add_child(who)
		box.add_child(txt)
		add_child(box)
		subs[k] = {"box": box, "who": who, "txt": txt, "tw": null}

func show_cue(k: String, who_text: String, who_col: Color, text: String, type_secs: float) -> void:
	var S_: Dictionary = subs[k]
	var box: Control = S_["box"]
	var vp := get_viewport_rect().size
	var w := vp.x * 0.7
	box.custom_minimum_size = Vector2(w, 0)
	box.size = Vector2(w, 10)
	box.position = Vector2(vp.x * 0.15, vp.y * (0.42 if k == "center" else 0.8))
	box.visible = true
	box.modulate = Color(1, 1, 1, 1)
	(S_["who"] as Label).text = who_text
	(S_["who"] as Label).add_theme_color_override("font_color", who_col)
	var t: Label = S_["txt"]
	t.text = text
	t.visible_ratio = 0.0
	if S_["tw"] != null:
		(S_["tw"] as Tween).kill()
	var tw := create_tween()
	tw.tween_property(t, "visible_ratio", 1.0, maxf(type_secs, 0.3))
	S_["tw"] = tw

func hide_cue(k: String) -> void:
	var S_: Dictionary = subs[k]
	var box: Control = S_["box"]
	if not box.visible:
		return
	var tw := create_tween()
	tw.tween_property(box, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func(): box.visible = false)

func set_whiteout(on: bool) -> void:   # 全白時字幕改深色
	for k in subs.keys():
		(subs[k]["txt"] as Label).add_theme_color_override("font_color", Color(0.08, 0.08, 0.12) if on else Color(0.95, 0.97, 1.0))
		(subs[k]["txt"] as Label).add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.6) if on else Color(0, 0, 0, 0.8))

# ───────────── 遮幕 ─────────────
func set_veil(color: Color, alpha: float, secs: float) -> void:
	if veil_tw != null:
		veil_tw.kill()
	var c := Color(color.r, color.g, color.b, veil.color.a)
	veil.color = c
	veil_tw = create_tween()
	veil_tw.tween_property(veil, "color:a", alpha, maxf(secs, 0.001))

func flash_veil(color: Color, alpha: float, secs: float) -> void:
	if veil_tw != null:
		veil_tw.kill()
	veil.color = Color(color.r, color.g, color.b, alpha)
	veil_tw = create_tween()
	veil_tw.tween_property(veil, "color:a", 0.0, secs).set_ease(Tween.EASE_OUT)

# ───────────── 結尾字卡 ─────────────
func _build_end() -> void:
	end_box = VBoxContainer.new()
	end_box.add_theme_constant_override("separation", 26)
	end_box.visible = false
	end_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(end_box)

func show_end() -> void:
	for c in end_box.get_children():
		c.queue_free()
	end_labels.clear()
	var vp := get_viewport_rect().size
	end_box.custom_minimum_size = Vector2(vp.x * 0.7, 0)
	end_box.size = Vector2(vp.x * 0.7, 10)
	end_box.position = Vector2(vp.x * 0.15, vp.y * 0.3)
	end_box.visible = true
	var lines: Array = S("endA")
	for i in range(lines.size()):
		var l := _label(str(lines[i]), 26 if i < lines.size() - 1 else 22, Color(0.95, 0.97, 1.0) if i < lines.size() - 1 else Color(1.0, 0.85, 0.5))
		l.modulate.a = 0.0
		end_box.add_child(l)
		end_labels.append(l)
		var tw := create_tween()
		tw.tween_interval(1.2 + i * 3.3)
		tw.tween_property(l, "modulate:a", 1.0, 1.6)
	var btn := Button.new()
	btn.text = "↺  " + str(S("go"))
	btn.custom_minimum_size = Vector2(240, 44)
	btn.modulate.a = 0.0
	btn.pressed.connect(func(): get_tree().reload_current_scene())
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(btn)
	end_box.add_child(hb)
	var tw2 := create_tween()
	tw2.tween_interval(1.2 + lines.size() * 3.3 + 2.0)
	tw2.tween_property(btn, "modulate:a", 1.0, 1.0)
	tw2.tween_callback(func(): Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)

# 會戰模式結算（勝／敗）：大字＋重新開始按鈕
func show_result(text: String, win: bool) -> void:
	for c in end_box.get_children():
		c.queue_free()
	var vp := get_viewport_rect().size
	end_box.custom_minimum_size = Vector2(vp.x * 0.7, 0)
	end_box.size = Vector2(vp.x * 0.7, 10)
	end_box.position = Vector2(vp.x * 0.15, vp.y * 0.3)
	end_box.visible = true
	var l := _label(text, 34, Color(0.55, 1.0, 0.8) if win else Color(1.0, 0.4, 0.45))
	end_box.add_child(l)
	var info := _label(_t("KILLS %d") % battle.kills, 18, Color(0.85, 0.92, 1.0))
	end_box.add_child(info)
	var btn := Button.new()
	btn.text = "↺  " + str(S("go"))
	btn.custom_minimum_size = Vector2(240, 44)
	btn.pressed.connect(func(): get_tree().reload_current_scene())
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(btn)
	end_box.add_child(hb)
	end_box.mouse_filter = Control.MOUSE_FILTER_PASS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# ───────────── ESC 選單（暫停＋設定）─────────────
# 每列：[設定鍵, 顯示名稱, 類型, 參數]；類型 enum＝下拉選單（參數＝選項）、bool＝開關、slider＝滑桿（參數＝[最小, 最大, 間距, 顯示格式]）
const PAUSE_SPEC := {
	"GRAPHICS": [
		["preset", "Preset", "enum", ["High", "Balanced", "Low", "Custom"]],
		["res_scale", "Render scale", "slider", [0.55, 1.0, 0.05, "%d%%", 100.0]],
		["dyn_res", "Dynamic resolution", "bool", null],
		["aa", "Anti-aliasing", "enum", ["Off", "FXAA", "TAA", "MSAA 2x", "MSAA 4x"]],
		["vsync", "VSync", "bool", null],
		["fps_cap", "FPS limit", "enum", ["Unlimited", "30", "60", "120", "144", "240"]],
		["shadows", "Shadows", "enum", ["Off", "Medium", "High"]],
		["lighting_v1", "Sky reflections + fill light", "bool", null],
		["vol_fog", "Volumetric light (High preset)", "bool", null],
		["near_detail", "Close-up armour detail", "bool", null],
		["contact_ao", "Contact shadows", "bool", null],
		["soft_fx", "Soft explosion edges", "bool", null],
		["bloom", "Bloom", "bool", null],
		["bloom_strength", "Bloom strength", "slider", [0.2, 1.6, 0.05, "%d%%", 100.0]],
		["fleet_scale", "Fleet size x (initial fleet: next battle; waves: immediate)", "slider", [1, 4, 1, "x%d", 1.0]],
		["backdrop", "Backdrop armada (Fleet Clash)", "slider", [0, 3, 1, "%d", 1.0]],
		["vgeo", "Virtual geometry (restart game; turn off if ships are missing)", "bool", null],
		["vg_tau", "Virtual geometry error (px)", "slider", [0.5, 4.0, 0.1, "%.1f", 1.0]],
	],
	"POST-FX": [
		["post_grade", "Color grading (cool shadows / warm highlights)", "slider", [0.0, 1.0, 0.05, "%d%%", 100.0]],
		["post_ca", "Chromatic aberration", "slider", [0.0, 1.0, 0.05, "%d%%", 100.0]],
		["post_streak", "Anamorphic lens streak", "slider", [0.0, 1.0, 0.05, "%d%%", 100.0]],
		["motion_blur", "Motion blur while flying", "slider", [0.0, 1.0, 0.05, "%d%%", 100.0]],
		["post_vignette", "Vignette", "slider", [0.0, 1.0, 0.05, "%d%%", 100.0]],
	],
	"EFFECTS": [
		["explosion_budget", "Explosion budget (limit simultaneous)", "bool", null],
		["explosion_max", "Max simultaneous full explosions", "slider", [3, 24, 1, "%d", 1.0]],
		["particle_density", "Particle density", "slider", [0.25, 1.0, 0.05, "%d%%", 100.0]],
		["engine_glow", "Engine glow", "bool", null],
		["wreck_max", "Wreck groups", "slider", [0, 20, 1, "%d", 1.0]],
		["wreck_life", "Wreck lifetime (s)", "slider", [5, 90, 5, "%d s", 1.0]],
	],
	"AUDIO": [
		["music", "Music", "slider", [0.0, 1.0, 0.05, "%d%%", 100.0]],
		["sfx", "Sound effects", "slider", [0.0, 1.0, 0.05, "%d%%", 100.0]],
		["voice", "Voice", "slider", [0.0, 1.0, 0.05, "%d%%", 100.0]],
		["pilot_voice", "Pilot voice", "enum", ["Male", "Female", "Off"]],
	],
	"CONTROLS": [
		["mouse_sens", "Mouse sensitivity", "slider", [0.3, 3.0, 0.1, "x%.1f", 1.0]],
		["invert_y", "Invert pitch", "bool", null],
		["radar", "Radar", "bool", null],
		["cockpit_start", "Start in cockpit view [V]", "bool", null],
		["launch", "Launch sequence", "enum", ["Full, then short", "Short", "Off"]],
		["cinematics", "Cinematic cameras", "bool", null],
		["death_fx", "First-person death scenes", "bool", null],
		["pov_head", "Head motion", "slider", [0.0, 1.5, 0.05, "%d%%", 100.0]],
		["pov_shake", "Camera shake", "slider", [0.0, 1.5, 0.05, "%d%%", 100.0]],
		["pov_fov", "FOV stretch", "slider", [0.0, 1.5, 0.05, "%d%%", 100.0]],
	],
}

var _tx: Array = []   # Build 71：要跟著語言換字的元件 [元件, 英文, 選項清單]
func _reg(c: Control, en: String, items: Array = []) -> void:
	_tx.append([c, en, items])

func _t(en: String) -> String:
	return UIText.t(en, sel_lang)

func _retext_pause() -> void:
	for e in _tx:
		if not is_instance_valid(e[0]):
			continue
		if e[0] is OptionButton:
			for i in range((e[2] as Array).size()):
				(e[0] as OptionButton).set_item_text(i, _t(str(e[2][i])))
		else:
			e[0].text = _t(e[1])
	for i in range(pause_tabs.get_tab_count()):
		pause_tabs.set_tab_title(i, _t(str(pause_tabs.get_tab_control(i).name)))
	lbl_pause.text = _t("PAUSED · SETTINGS" if battle.started else "SETTINGS")
	pause_ok.text = _t("Resume  [Esc]" if battle.started else "Back  [Esc]")

func _build_pause() -> void:
	pause_menu = Control.new()
	pause_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_menu.visible = false
	add_child(pause_menu)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.01, 0.02, 0.04, 0.82)
	pause_menu.add_child(bg)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_menu.add_child(cc)
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(820, 0)
	vb.add_theme_constant_override("separation", 12)
	cc.add_child(vb)
	var ttl := _label("PAUSED · SETTINGS", 28, CYAN)
	lbl_pause = ttl
	vb.add_child(ttl)
	pause_tabs = TabContainer.new()
	pause_tabs.custom_minimum_size = Vector2(820, 430)
	vb.add_child(pause_tabs)
	for tab in PAUSE_SPEC.keys():
		var sc := ScrollContainer.new()
		sc.name = tab
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(col)
		pause_tabs.add_child(sc)
		for spec in PAUSE_SPEC[tab]:
			col.add_child(_pause_row(spec))
	pause_tabs.add_child(_hud_tab())
	# GAME 頁：語言／配音／回標題／結束
	var gsc := ScrollContainer.new()
	gsc.name = "GAME"
	var gcol := VBoxContainer.new()
	gcol.add_theme_constant_override("separation", 10)
	gcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gsc.add_child(gcol)
	pause_tabs.add_child(gsc)
	gcol.add_child(_game_option("Language", ["English", "繁體中文", "日本語", "한국어"], ["en", "zh", "ja", "ko"], func(): return battle.lang, func(v): battle.lang = v; sel_lang = v; battle.save_settings(); _refresh_text(); _retext_pause()))
	gcol.add_child(_game_option("Voice", ["Same as UI", "English", "中文", "日本語", "한국어", "Off"], ["follow", "en", "zh", "ja", "ko", "off"], func(): return battle.voice_sel, func(v): battle.voice_sel = v))
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	for spec in [["Resume", func(): _resume()], ["Benchmark [F8]", func(): _resume(); menu.visible = false; battle.bench.run()], ["Back to title", func(): battle.save_settings(); get_tree().reload_current_scene()], ["Quit game", func(): battle.save_settings(); get_tree().quit()]]:
		var b := Button.new()
		b.text = spec[0]
		_reg(b, spec[0])
		b.custom_minimum_size = Vector2(180, 44)
		b.add_theme_font_size_override("font_size", 17)
		b.pressed.connect(spec[1])
		btns.add_child(b)
	gcol.add_child(btns)
	var note := _label("Settings are saved automatically (user://settings.cfg).   Esc = resume.", 12, Color(0.6, 0.72, 0.78))
	_reg(note, note.text)
	vb.add_child(note)
	pause_ok = Button.new()
	pause_ok.custom_minimum_size = Vector2(240, 48)
	pause_ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pause_ok.add_theme_font_size_override("font_size", 18)
	pause_ok.pressed.connect(_resume)
	vb.add_child(pause_ok)

func _game_option(title: String, labels: Array, ids: Array, getter: Callable, setter: Callable) -> Control:
	var hb := HBoxContainer.new()
	var l := _label(title, 16, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	l.custom_minimum_size = Vector2(300, 0)
	_reg(l, title)
	hb.add_child(l)
	var ob := OptionButton.new()
	ob.custom_minimum_size = Vector2(220, 36)
	for i in range(labels.size()):
		ob.add_item(labels[i], i)
	if title != "Language":
		_reg(ob, "", labels)
	ob.item_selected.connect(func(i): setter.call(ids[i]))
	pause_rows["game_" + title] = {"ctrl": ob, "get": getter, "ids": ids}
	hb.add_child(ob)
	return hb

func _pause_row(spec: Array) -> Control:
	var key: String = spec[0]
	var kind: String = spec[2]
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	var l := _label(str(spec[1]), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	l.custom_minimum_size = Vector2(380, 0)
	_reg(l, str(spec[1]))
	hb.add_child(l)
	if kind == "enum":
		var ob := OptionButton.new()
		ob.custom_minimum_size = Vector2(240, 34)
		var items: Array = spec[3]
		for i in range(items.size()):
			ob.add_item(str(items[i]), i)
		_reg(ob, "", items)
		ob.item_selected.connect(func(i): _opt_changed(key, i))
		pause_rows[key] = {"ctrl": ob, "kind": kind}
		hb.add_child(ob)
	elif kind == "bool":
		var cb := CheckButton.new()
		cb.toggled.connect(func(v): _opt_changed(key, v))
		pause_rows[key] = {"ctrl": cb, "kind": kind}
		hb.add_child(cb)
	else:
		var pr: Array = spec[3]
		var sl := HSlider.new()
		sl.custom_minimum_size = Vector2(260, 30)
		sl.min_value = float(pr[0])
		sl.max_value = float(pr[1])
		sl.step = float(pr[2])
		var vl := _label("", 15, CYAN, HORIZONTAL_ALIGNMENT_LEFT)
		vl.custom_minimum_size = Vector2(80, 0)
		sl.value_changed.connect(func(v):
			vl.text = str(pr[3]) % (v * float(pr[4]))
			_opt_changed(key, v))
		pause_rows[key] = {"ctrl": sl, "kind": kind, "vl": vl, "fmt": pr}
		hb.add_child(sl)
		hb.add_child(vl)
	return hb

func _opt_changed(key: String, v: Variant) -> void:
	if _pause_busy:
		return
	if key == "preset":
		if int(v) < 3:
			battle.apply_quality(int(v))
			refresh_pause()
		else:
			battle.opt["preset"] = 3
		return
	battle.opt[key] = v
	if key == "preset" or battle.opt["preset"] != 3:
		battle.opt["preset"] = 3   # 任何單項調整都變成「自訂」
		_set_ctrl("preset", 3)
	battle.apply_settings()

func _set_ctrl(key: String, v: Variant) -> void:
	_pause_busy = true
	var r: Dictionary = pause_rows[key]
	var c: Control = r["ctrl"]
	if c is OptionButton:
		(c as OptionButton).select(int(v))
	elif c is CheckButton:
		(c as CheckButton).button_pressed = bool(v)
	elif c is HSlider:
		(c as HSlider).value = float(v)
		var pr: Array = r["fmt"]
		(r["vl"] as Label).text = str(pr[3]) % (float(v) * float(pr[4]))
	_pause_busy = false

func refresh_pause() -> void:
	for key in battle.opt.keys():
		if pause_rows.has(key):
			_set_ctrl(key, battle.opt[key])
	for k in pause_rows.keys():
		if str(k).begins_with("game_"):
			var r: Dictionary = pause_rows[k]
			(r["ctrl"] as OptionButton).select((r["ids"] as Array).find((r["get"] as Callable).call()))

func _resume() -> void:
	if battle.started:
		battle.resume_game()
	else:   # 從標題畫面開的設定
		show_pause(false)
		battle.save_settings()

func show_pause(on: bool) -> void:
	pause_menu.visible = on
	if on:
		_retext_pause()
		refresh_pause()

# ───────────── 指揮官命令列（畫面下方；只有指揮官模式顯示）─────────────
func _build_cmd_bar() -> void:
	cmd_bar = PanelContainer.new()
	cmd_bar.visible = false
	cmd_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.05, 0.1, 0.78)
	sb.border_color = Color(0.56, 0.9, 1.0, 0.35)
	sb.set_border_width_all(1)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	(cmd_bar as PanelContainer).add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	cmd_bar.add_child(hb)
	var specs := [["Select all [1]", func(): battle.select_group(1)], ["Fighters [2]", func(): battle.select_group(2)], ["Capital ships [3]", func(): battle.select_group(3)],
		["Charge [C]", func(): battle.order_charge()], ["Hold [X]", func(): battle.order_hold()], ["Focus Irontomb [T]", func(): battle.order_tomb()], ["Focus sel [F]", func(): battle.focus_selection()], ["Flagship [Home]", func(): battle.focus_flagship()], ["Pilot [Tab]", func(): battle.set_role("pilot"); refresh_role()]]
	for sp in specs:
		var b := Button.new()
		b.text = sp[0]
		_reg(b, sp[0])
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect(sp[1])
		hb.add_child(b)
		if str(sp[0]).begins_with("Focus Irontomb"):
			tomb_btn = b
	add_child(cmd_bar)

func refresh_role() -> void:
	cmd_bar.visible = battle.role == "commander" and battle.hud_on
	_retext_pause()

func _layout_cmd_bar() -> void:
	if tomb_btn != null:
		tomb_btn.visible = battle.tomb_on
	var vp := get_viewport_rect().size
	var sz := cmd_bar.get_combined_minimum_size()
	cmd_bar.size = sz
	cmd_bar.position = Vector2((vp.x - sz.x) * 0.5, vp.y - sz.y - 14.0)

# ───────────── 黑幕倒數：畫面順順淡到全黑，白字倒數，重生後淡入（build 88） ─────────────
var resp: VBoxContainer
var resp_n: Label
var resp_on := false
var resp_black := false
var resp_k := -1
func _build_resp() -> void:
	resp = VBoxContainer.new()
	resp.set_anchors_preset(Control.PRESET_FULL_RECT)
	resp.alignment = BoxContainer.ALIGNMENT_CENTER
	resp.add_theme_constant_override("separation", 6)
	resp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resp.modulate.a = 0.0
	var a := Label.new()
	a.text = "R E S P A W N   I N"
	resp_n = Label.new()
	for q in [[a, "Regular", 16], [resp_n, "Regular", 76]]:
		(q[0] as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		(q[0] as Label).add_theme_font_override("font", load("res://assets/fonts/SpaceMono-%s.ttf" % q[1]))
		(q[0] as Label).add_theme_font_size_override("font_size", q[2])
		(q[0] as Label).add_theme_color_override("font_color", Color.WHITE)
		resp.add_child(q[0])
	a.modulate.a = .72
	add_child(resp)

func _resp_tick() -> void:
	var P: Dictionary = battle.pl
	var wait: bool = battle.started and battle.role == "pilot" and not P.is_empty() and P["dead"] and not battle.fp_done and battle.doom == 0 and battle.result == "" and float(P["respawn"]) < 60.0
	resp.modulate.a = move_toward(resp.modulate.a, 1.0 if wait and resp_on and float(P["respawn"]) <= 3.0 else 0.0, get_process_delta_time() * 2.6)
	if not wait:
		if resp_on:
			resp_on = false
			resp_k = -1
			if not battle.launch.on and battle.doom == 0:
				set_veil(Color.BLACK, 0.0, .9)
		resp_black = false
		return
	var k := float(P["respawn"])
	if not resp_on and k <= 3.75:
		resp_on = true
		if not resp_black:
			set_veil(Color.BLACK, 1.0, .75)
	resp_n.text = str(clampi(ceili(k), 1, 3))
	resp_n.modulate.a = lerpf(.25, 1.0, clampf(k - floorf(k), 0.0, 1.0)) if k <= 3.0 else 0.0

# ───────────── HUD 分頁：樣式、鎖定框，附即時展示（build 88） ─────────────
const HUD_NAMES := {"clean": ["Clean", "Reticle, lock and the numbers you need"], "min": ["Minimal", "Almost nothing. Details appear only when they matter"], "full": ["Holographic", "Everything: tapes, attitude ladder, radar sweep"], "jet": ["Phosphor Jet", "Single green, fighter-jet style"]}
var hud_cards := {}
func _hud_tab() -> Control:
	var sc := ScrollContainer.new()
	sc.name = "HUD"
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	sc.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	var big := HudPreview.new(str(battle.opt.get("hud_style", "clean")))
	big.lang = battle.lang
	big.custom_minimum_size = Vector2(470, 264)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 6)
	row.add_child(big)
	row.add_child(side)
	var all := func() -> Array: return hud_cards.values() + [big]
	var sync := func():
		for k in hud_cards:
			hud_cards[k].picked = k == battle.opt.get("hud_style", "clean")
		big.style = str(battle.opt.get("hud_style", "clean"))
		for c in all.call():
			c.shape = str(battle.opt.get("hud_lock", "auto"))
	var ro := _label("Role", 13, CYAN)
	_reg(ro, "Role")
	side.add_child(ro)
	var g1 := ButtonGroup.new()
	for q in [["Pilot", false], ["Gunner", true]]:
		var b := Button.new()
		b.text = q[0]
		_reg(b, q[0])
		b.toggle_mode = true
		b.button_group = g1
		b.button_pressed = not q[1]
		b.pressed.connect(func():
			for c in all.call():
				c.gunner = q[1])
		side.add_child(b)
	var lo := _label("Lock-on shape", 13, CYAN)
	_reg(lo, "Lock-on shape")
	side.add_child(lo)
	var g2 := ButtonGroup.new()
	for q in [["Match ship", "auto"], ["Triangle", "tri"], ["Square", "square"], ["Diamond", "diamond"]]:
		var b := Button.new()
		b.text = q[0]
		_reg(b, q[0])
		b.toggle_mode = true
		b.button_group = g2
		b.button_pressed = battle.opt.get("hud_lock", "auto") == q[1]
		b.pressed.connect(func():
			battle.opt["hud_lock"] = q[1]
			battle.save_settings()
			sync.call())
		side.add_child(b)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	col.add_child(grid)
	for k in CombatHud.STYLE_KEYS:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		var pv := HudPreview.new(k)
		pv.lang = battle.lang
		pv.custom_minimum_size = Vector2(384, 216)
		pv.mouse_filter = Control.MOUSE_FILTER_STOP
		pv.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		pv.mouse_entered.connect(func(): big.style = k)
		pv.mouse_exited.connect(func(): big.style = str(battle.opt.get("hud_style", "clean")))
		pv.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				battle.opt["hud_style"] = k
				battle.save_settings()
				sync.call())
		hud_cards[k] = pv
		v.add_child(pv)
		var a := _label(HUD_NAMES[k][0], 16, Color(1, .85, .54))
		_reg(a, HUD_NAMES[k][0])
		var d := _label(HUD_NAMES[k][1], 12, Color(.7, .8, .88))
		_reg(d, HUD_NAMES[k][1])
		v.add_child(a)
		v.add_child(d)
		grid.add_child(v)
	sync.call()
	return sc
