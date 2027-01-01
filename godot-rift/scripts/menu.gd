class_name RiftMenu
extends Control
## 標題選單（R1：獨立專案）。R27 會重做外觀；現在只求清楚、四語、設定存得住
const T := {
	"title": ["EMBERS OF GLAMOTH", "格拉默的餘燼", "グラモスの残り火", "글라모스의 잔불"],
	"sub": ["Ground assault · mechanics test", "陸戰・機制驗證版", "陸戦・メカニクス検証版", "지상전 · 메커니즘 검증판"],
	"plains": ["Scorched Plains", "焦土平原", "焦土の平原", "초토 평원"], "forest": ["Moonlit Forest", "森林草原・夜戰", "月夜の森", "달빛 숲"],
	"field_d": ["Three objectives in any order, then hold for extraction.", "三個目標順序任選，完成後守到撤離。", "3つの目標を達成し、脱出まで持ちこたえろ。", "세 가지 목표를 완료하고 탈출까지 버텨라."],
	"story": ["Full mission (old)", "完整流程（舊版）", "フルミッション（旧版）", "전체 임무(구버전)"],
	"diff": ["Difficulty", "難度", "難易度", "난이도"],
	"d0": ["Easy", "簡單", "易しい", "쉬움"], "d1": ["Normal", "一般", "普通", "보통"], "d2": ["Hard", "困難", "難しい", "어려움"],
	"gfx": ["Graphics", "畫質", "画質", "그래픽"],
	"g0": ["High", "高", "高", "높음"], "g1": ["Balanced", "平衡", "標準", "균형"], "g2": ["Low", "低", "低", "낮음"],
	"sens": ["Mouse", "滑鼠靈敏度", "マウス感度", "마우스 감도"], "music": ["Music", "音樂", "音楽", "음악"], "sfx": ["Effects", "音效", "効果音", "효과음"],
	"quit": ["Quit", "離開", "終了", "종료"],
	"keys": ["WASD move · Shift boost · Space jump/jet · Q dodge · LMB cannon · RMB charge · F chain combo · E slam · hold Ctrl support\nDuring a combo, press the key shown (QWER / ASDF).", "WASD 移動・Shift 推進・空白鍵 跳／噴射・Q 閃避・左鍵 手砲・右鍵 集氣・F 連段格鬥・E 墜擊・按住 Ctrl 支援\n連段中照畫面按鍵（只會出現 QWER／ASDF）。", "WASD 移動・Shift ブースト・Space 跳躍／噴射・Q 回避・左クリック 砲・右クリック チャージ・F 連撃・E 墜撃・Ctrl 長押し 支援\n連撃中は表示されたキー（QWER／ASDF）を押す。", "WASD 이동 · Shift 추진 · Space 점프/분사 · Q 회피 · 좌클릭 포 · 우클릭 차지 · F 연격 · E 강하 타격 · Ctrl 길게 지원\n연격 중에는 표시된 키(QWER/ASDF)를 누른다."],
	"legal": ["Unofficial fan work, non-commercial.", "非官方同人作品，非營利。", "非公式ファン作品・非営利。", "비공식 팬 작품, 비영리."],
}
const LANGS := ["en", "zh", "ja", "ko"]
const BUILD := 4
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

func _build() -> void:
	for c in get_children():
		c.queue_free()
	var bg := ColorRect.new()
	bg.color = Color(.022, .018, .026)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	box = VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	box.offset_left = 110
	box.offset_right = 860
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 11)
	add_child(box)
	_label(S("title"), 54, Color(1, .96, .9))
	_label(S("sub"), 20, Color(.35, 1, .84))
	_button(S("plains"), func() -> void: go("field", "plains"), 26)
	_button(S("forest"), func() -> void: go("field", "forest"), 26)
	_label(S("field_d"), 17, Color(1, 1, 1, .6))
	_button(S("story"), func() -> void: go("story"), 20)
	_pick("diff", ["d0", "d1", "d2"], "rift_diff", 1)
	_pick("gfx", ["g0", "g1", "g2"], "preset", 1)
	_slide("sens", "mouse_sens", .2, 3.0, 1.0)
	_slide("music", "music", 0.0, 1.5, 1.0)
	_slide("sfx", "sfx", 0.0, 1.5, 1.0)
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
	_label(S("keys"), 16, Color(1, 1, 1, .72))
	_button(S("quit"), func() -> void: get_tree().quit(), 18)
	_label(S("legal") + "   build R%d" % BUILD, 14, Color(1, 1, 1, .45))

func _label(s: String, sz: int, c: Color) -> void:
	var l := Label.new()
	l.text = s
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	box.add_child(l)
func _button(s: String, f: Callable, sz: int) -> void:
	var b := Button.new()
	b.text = s
	b.custom_minimum_size = Vector2(420, 52)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override("font_size", sz)
	b.pressed.connect(f)
	box.add_child(b)
func _row(k: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var l := Label.new()
	l.text = S(k)
	l.custom_minimum_size = Vector2(160, 0)
	h.add_child(l)
	box.add_child(h)
	return h
func _pick(k: String, L: Array, key: String, d: int) -> void:
	var h := _row(k)
	var g := ButtonGroup.new()
	for i in range(L.size()):
		var b := Button.new()
		b.text = S(L[i])
		b.toggle_mode = true
		b.button_group = g
		b.button_pressed = int(opt(key, d)) == i
		b.custom_minimum_size = Vector2(110, 40)
		b.pressed.connect(func() -> void: put(key, i))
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
	get_tree().change_scene_to_file.call_deferred("res://rift.tscn")
