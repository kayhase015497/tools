class_name RiftMenu
extends Control
## 標題選單（R27）：主頁（場景、難度、最佳紀錄）、設定、按鍵。四語；設定存在 user://settings.cfg
const T := {
	"title": ["EMBERS OF GLAMOTH", "格拉默的餘燼", "グラモスの残り火", "글라모스의 잔불"],
	"sub": ["Iron Cavalry ground assault", "鐵騎陸戰", "鉄騎・地上戦", "철기 지상전"],
	"best": ["Best  %s   %d:%02d   chain %d", "最佳　%s　%d:%02d　連段 %d", "ベスト　%s　%d:%02d　連撃 %d", "최고  %s   %d:%02d   연격 %d"],
	"gallery": ["Motion gallery (200 clips)", "動作展示（200 段）", "モーション一覧（200）", "모션 갤러리(200)"],
	"settings": ["Settings", "設定", "設定", "설정"], "back": ["Back", "返回", "戻る", "뒤로"], "keybind": ["Controls", "操作與按鍵", "操作・キー", "조작·키"], "reset": ["Reset keys", "恢復預設按鍵", "初期設定に戻す", "키 초기화"],
	"auto_res": ["Auto resolution (60 FPS)", "自動解析度（守 60 FPS）", "自動解像度（60 FPS）", "자동 해상도(60 FPS)"], "res": ["Resolution scale", "解析度比例", "解像度スケール", "해상도 배율"],
	"qmode": ["Melee keys", "肉搏按鍵", "格闘キー", "격투 키"], "q0": ["Standard", "標準", "標準", "표준"], "q1": ["Simple (F only)", "簡易（只按 F）", "簡単（Fのみ）", "간단(F만)"],
	"lens": ["Impact lens", "衝擊鏡頭效果", "衝撃レンズ効果", "충격 렌즈 효과"],
	"inv": ["Invert Y", "上下反轉", "上下反転", "상하 반전"], "shake": ["Camera shake", "畫面晃動", "画面の揺れ", "화면 흔들림"], "voice": ["Voices", "語音", "ボイス", "음성"],
	"k_run": ["Boost", "推進", "ブースト", "추진"], "k_jump": ["Jump / jet", "跳／噴射", "跳躍／噴射", "점프/분사"], "k_dash": ["Dodge", "閃避", "回避", "회피"], "k_melee": ["Chain combo", "連段格鬥", "連撃", "연격"], "k_slam": ["Meteor slam", "天火墜擊", "メテオ", "메테오"], "k_code": ["Support (hold)", "支援（按住）", "支援（長押し）", "지원(길게)"],
	"plains": ["Scorched Plains", "焦土平原", "焦土の平原", "초토 평원"], "forest": ["Moonlit Forest", "森林草原・夜戰", "月夜の森", "달빛 숲"],
	"field_d": ["Three objectives in any order, then hold for extraction.", "三個目標順序任選，完成後守到撤離。", "3つの目標を達成し、脱出まで持ちこたえろ。", "세 가지 목표를 완료하고 탈출까지 버텨라."],
	"story": ["Story: Rift Valley", "劇情・裂谷", "ストーリー・リフトバレー", "스토리 · 리프트 밸리"],
	"diff": ["Difficulty", "難度", "難易度", "난이도"],
	"d0": ["Easy", "簡單", "易しい", "쉬움"], "d1": ["Normal", "一般", "普通", "보통"], "d2": ["Hard", "困難", "難しい", "어려움"],
	"skin": ["Your armour", "你的裝甲", "自機の装甲", "내 장갑"], "sk0": ["Type-IV", "Type-IV", "Type-IV", "Type-IV"], "sk1": ["Heavy", "重裝甲", "重装甲", "중장갑"], "sk2": ["Type-V", "Type-V", "Type-V", "Type-V"], "sk3": ["Shoulder cannon", "肩砲", "肩部砲", "견포"],
	"gfx": ["Graphics", "畫質", "画質", "그래픽"],
	"g0": ["High", "高", "高", "높음"], "g1": ["Balanced", "平衡", "標準", "균형"], "g2": ["Low", "低", "低", "낮음"],
	"sens": ["Mouse", "滑鼠靈敏度", "マウス感度", "마우스 감도"], "music": ["Music", "音樂", "音楽", "음악"], "sfx": ["Effects", "音效", "効果音", "효과음"],
	"quit": ["Quit", "離開", "終了", "종료"],
	"keys": ["WASD move · Shift boost · Space jump/jet · Q dodge · LMB cannon · RMB charge · F chain combo · E slam · hold Ctrl support\nDuring a combo, press the key shown (QWER / ASDF).", "WASD 移動・Shift 推進・空白鍵 跳／噴射・Q 閃避・左鍵 手砲・右鍵 集氣・F 連段格鬥・E 墜擊・按住 Ctrl 支援\n連段中照畫面按鍵（只會出現 QWER／ASDF）。", "WASD 移動・Shift ブースト・Space 跳躍／噴射・Q 回避・左クリック 砲・右クリック チャージ・F 連撃・E 墜撃・Ctrl 長押し 支援\n連撃中は表示されたキー（QWER／ASDF）を押す。", "WASD 이동 · Shift 추진 · Space 점프/분사 · Q 회피 · 좌클릭 포 · 우클릭 차지 · F 연격 · E 강하 타격 · Ctrl 길게 지원\n연격 중에는 표시된 키(QWER/ASDF)를 누른다."],
	"legal": ["Unofficial fan work, non-commercial. Human motion: Ajian Motion (MIT), CMU mocap (mocap.cs.cmu.edu).", "非官方同人作品，非營利。人體動作：Ajian Motion（MIT）、CMU 動作捕捉（mocap.cs.cmu.edu）。", "非公式ファン作品・非営利。モーション：Ajian Motion（MIT）、CMU モーションキャプチャ（mocap.cs.cmu.edu）。", "비공식 팬 작품, 비영리. 모션: Ajian Motion(MIT), CMU 모션 캡처(mocap.cs.cmu.edu)."],
}
const LANGS := ["en", "zh", "ja", "ko"]
const BUILD := 97
var cf := ConfigFile.new()
var lang := "zh"
var fn: SystemFont
var box: VBoxContainer

func S(k: String) -> String:
	return T[k][maxi(0, LANGS.find(lang))]
func opt(k: String, d: Variant) -> Variant:
	return cf.get_value("g", k, d)
func put(k: String, v: Variant, sec := "g") -> void:
	cf.set_value(sec, k, v)
	cf.save("user://settings.cfg")

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	cf.load("user://settings.cfg")
	lang = str(cf.get_value("ui", "lang", "zh"))
	fn = SystemFont.new()
	fn.font_names = PackedStringArray(["Noto Sans TC", "Noto Sans CJK TC", "Microsoft JhengHei UI", "Microsoft JhengHei", "Yu Gothic UI", "Malgun Gothic", "sans-serif"])
	var th := Theme.new()
	th.default_font = fn
	th.default_font_size = 20
	for q in [["normal", Color(.10, .09, .11)], ["hover", Color(.17, .15, .18)], ["pressed", Color(.05, .42, .36)], ["hover_pressed", Color(.06, .50, .43)], ["disabled", Color(.05, .42, .36)]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = q[1]
		sb.set_corner_radius_all(3)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.content_margin_top = 7
		sb.content_margin_bottom = 7
		th.set_stylebox(q[0], "Button", sb)
	th.set_color("font_disabled_color", "Button", Color.WHITE)
	theme = th
	_build()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rift-mode="):
			go(a.get_slice("=", 1))

var page := "main"             # main／set／keys
var bg: TextureRect
var bind := ""                 # 正在等新按鍵的動作
func _build() -> void:
	for c in get_children():
		c.queue_free()
	var b0 := ColorRect.new()
	b0.color = Color(.022, .018, .026)
	b0.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(b0)
	bg = TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)
	_pic(str(opt("last", "plains")))
	var sh := TextureRect.new()   # 左側壓暗，字才清楚
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(.01, .01, .015, .94), Color(.01, .01, .015, .72), Color(.01, .01, .015, .05)])
	gr.offsets = PackedFloat32Array([0, .42, .8])
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	sh.texture = gt
	sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sh.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(sh)
	box = VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	box.offset_left = 110
	box.offset_right = 900
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 11)
	add_child(box)
	if page == "main":
		_main()
	elif page == "set":
		_settings()
	else:
		_keys()

func _pic(l: String) -> void:
	var f := "res://assets/ui/%s.webp" % l
	if ResourceLoader.exists(f):
		bg.texture = load(f)
func _main() -> void:
	_label(S("title"), 58, Color(1, .96, .9))
	_label(S("sub"), 20, Color(.35, 1, .84))
	for l in ["plains", "forest"]:
		var b := _button(S(l), func() -> void: go("field", l), 27)
		b.mouse_entered.connect(_pic.bind(l))
		b.focus_entered.connect(_pic.bind(l))
		var r: Array = cf.get_value("best", "%s%d" % [l, int(opt("rift_diff", 1))], [])
		if r.size() == 3:
			_label(S("best") % [r[0], int(r[1] / 60.0), int(r[1]) % 60, r[2]], 16, Color(1, .82, .4))
	_label(S("field_d"), 17, Color(1, 1, 1, .6))
	_pick("diff", ["d0", "d1", "d2"], "rift_diff", 1, true)
	_pick("qmode", ["q0", "q1"], "qte_easy", 0)
	_pick("skin", ["sk0", "sk1", "sk2", "sk3"], "skin", 0)
	_button(S("story"), func() -> void: go("story"), 18)
	_button(S("gallery"), func() -> void: get_tree().change_scene_to_file.call_deferred("res://gallery.tscn"), 18)
	_button(S("settings"), func() -> void: _go_page("set"), 18)
	_lang()
	_button(S("quit"), func() -> void: get_tree().quit(), 18)
	_label(S("legal") + "   build R%d" % BUILD, 14, Color(1, 1, 1, .45))
func _go_page(p: String) -> void:
	page = p
	bind = ""
	_build()
func _lang() -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	box.add_child(r)
	for i in range(4):
		var b := Button.new()
		b.text = ["English", "繁體中文", "日本語", "한국어"][i]
		b.disabled = LANGS[i] == lang
		b.pressed.connect(func() -> void:
			lang = LANGS[i]
			put("lang", lang, "ui")
			_build())
		r.add_child(b)
func _settings() -> void:
	_label(S("settings"), 40, Color(1, .96, .9))
	_pick("gfx", ["g0", "g1", "g2"], "preset", 1)
	_check("auto_res", "auto_res", true)
	_slide("res", "res_scale", .5, 1.0, 1.0)
	_slide("sens", "mouse_sens", .2, 3.0, 1.0)
	_check("inv", "invert_y", false)
	_slide("shake", "pov_shake", 0.0, 1.5, 1.0)
	_slide("lens", "lens_fx", 0.0, 1.5, 1.0)
	_slide("music", "music", 0.0, 1.5, 1.0)
	_slide("sfx", "sfx", 0.0, 1.5, 1.0)
	_slide("voice", "voice", 0.0, 1.5, 1.0)
	_button(S("keybind"), func() -> void: _go_page("keys"), 18)
	_button(S("back"), func() -> void: _go_page("main"), 20)
func _keys() -> void:
	_label(S("keybind"), 40, Color(1, .96, .9))
	_label(S("keys"), 16, Color(1, 1, 1, .72))
	RiftGame.load_keys(cf)
	for a in RiftGame.KEYS0:
		var h := _row("k_" + a)
		var b := Button.new()
		b.text = "…" if bind == a else OS.get_keycode_string(RiftGame.KEYS[a])
		b.custom_minimum_size = Vector2(190, 40)
		b.pressed.connect(func() -> void:
			bind = a
			_build())
		h.add_child(b)
	_button(S("reset"), func() -> void:
		for a in RiftGame.KEYS0:
			put(a, RiftGame.KEYS0[a], "keys")
		_go_page("keys"), 18)
	_button(S("back"), func() -> void: _go_page("set"), 20)
func _input(e: InputEvent) -> void:
	if bind == "" or not e is InputEventKey or not (e as InputEventKey).pressed:
		return
	get_viewport().set_input_as_handled()
	var k := e as InputEventKey
	var c := k.physical_keycode if k.physical_keycode != 0 else k.keycode
	var a := bind
	bind = ""
	if c != KEY_ESCAPE and not c in [KEY_W, KEY_A, KEY_S, KEY_D]:   # 移動鍵固定；撞鍵就互換
		for o in RiftGame.KEYS0:
			if RiftGame.KEYS[o] == c:
				put(o, RiftGame.KEYS[a], "keys")
		put(a, c, "keys")
	_build()
func _check(k: String, key: String, d: bool) -> void:
	var b := CheckButton.new()
	b.button_pressed = bool(opt(key, d))
	b.toggled.connect(func(v: bool) -> void: put(key, v))
	_row(k).add_child(b)

func _label(s: String, sz: int, c: Color) -> void:
	var l := Label.new()
	l.text = s
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	box.add_child(l)
func _button(s: String, f: Callable, sz: int) -> Button:
	var b := Button.new()
	b.text = s
	b.custom_minimum_size = Vector2(420, 42)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override("font_size", sz)
	b.pressed.connect(f)
	box.add_child(b)
	return b
func _row(k: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var l := Label.new()
	l.text = S(k)
	l.custom_minimum_size = Vector2(250, 0)
	h.add_child(l)
	box.add_child(h)
	return h
func _pick(k: String, L: Array, key: String, d: int, redo := false) -> void:
	var h := _row(k)
	var g := ButtonGroup.new()
	for i in range(L.size()):
		var b := Button.new()
		b.text = S(L[i])
		b.toggle_mode = true
		b.button_group = g
		b.button_pressed = int(opt(key, d)) == i
		b.custom_minimum_size = Vector2(110, 40)
		b.pressed.connect(func() -> void:
			put(key, i)
			if redo:
				_build.call_deferred())
		h.add_child(b)
func _slide(k: String, key: String, a: float, z: float, d: float) -> void:
	var s := HSlider.new()
	s.min_value = a
	s.max_value = z
	s.step = .05
	s.value = float(opt(key, d))
	s.custom_minimum_size = Vector2(340, 30)
	s.value_changed.connect(func(v: float) -> void: put(key, v))
	_row(k).add_child(s)

func go(m: String, lv := "plains") -> void:
	RiftGame.mode = m
	RiftGame.level = lv
	if m == "field":
		put("last", lv)
	RiftGame.load_keys(cf)
	get_tree().change_scene_to_file.call_deferred("res://rift.tscn")
