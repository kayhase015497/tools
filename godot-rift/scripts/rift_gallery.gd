class_name RiftGallery
extends Node3D
## 動作展示（R33）：在機甲身上逐段播放 200 段動作。點清單或按 ←→ 換段、空白鍵暫停、拖曳轉視角、滾輪縮放、Esc 返回
const T := {"title": ["Motion gallery", "動作展示", "モーション一覧", "모션 갤러리"], "keys": ["←→ clip · Space pause · drag to orbit · wheel zoom · Esc back", "←→ 換段・空白鍵 暫停・拖曳 轉視角・滾輪 縮放・Esc 返回", "←→ 切替・Space 一時停止・ドラッグ 回転・ホイール 拡大・Esc 戻る", "←→ 전환 · Space 일시정지 · 드래그 회전 · 휠 확대 · Esc 뒤로"], "speed": ["Speed", "速度", "速度", "속도"]}
var core: RefCounted
var sam: RiftSam
var cam: Camera3D
var list: ItemList
var info: Label
var id := 0
var t := 0.0
var rate := 1.0
var paused := false
var yaw := .7
var pitch := .22
var dist := 4.6
var li := 1
var org := Vector3.ZERO
func _ready() -> void:
	var cf := ConfigFile.new()
	cf.load("user://settings.cfg")
	li = maxi(0, ["en", "zh", "ja", "ko"].find(str(cf.get_value("ui", "lang", "zh"))))
	RiftMotion.read()
	core = ClassDB.instantiate("RiftCore")
	RiftMotion.setup(core, self)
	RiftSam.core = core
	var w := RiftWorld.new()
	w.models = RiftKit.load_models("res://data/rift/rift.bin")
	w.pals = RiftKit.PALS.duplicate(true)
	sam = RiftSam.make(w)
	w.free()
	add_child(sam)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(.045, .05, .065)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.55, .62, .75)
	env.ambient_light_energy = .7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color(.045, .05, .065)
	env.fog_density = .025
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	for q in [[Vector3(-42, 38, 0), Color(1, .93, .84), 1.7, true], [Vector3(-12, -140, 0), Color(.45, .65, 1), .9, false]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = q[0]
		l.light_color = q[1]
		l.light_energy = q[2]
		l.shadow_enabled = q[3]
		l.directional_shadow_max_distance = 30.0
		add_child(l)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	fl.mesh = pm
	var sh := Shader.new()
	sh.code = "shader_type spatial; varying vec3 w; void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; } void fragment() { vec2 g = abs(fract(w.xz - 0.5) - 0.5) / fwidth(w.xz), b = abs(fract(w.xz / 5.0 - 0.5) - 0.5) / fwidth(w.xz / 5.0); float l = (1.0 - min(min(g.x, g.y), 1.0)) * 0.05 + (1.0 - min(min(b.x, b.y), 1.0)) * 0.12; ALBEDO = vec3(0.10, 0.11, 0.13) + l; ROUGHNESS = 0.85; }"
	var sm := ShaderMaterial.new()
	sm.shader = sh
	fl.material_override = sm
	add_child(fl)
	cam = Camera3D.new()
	cam.fov = 48
	add_child(cam)
	cam.make_current()
	var ui := CanvasLayer.new()
	add_child(ui)
	var fn := SystemFont.new()
	fn.font_names = PackedStringArray(["Noto Sans TC", "Noto Sans CJK TC", "Microsoft JhengHei UI", "Microsoft JhengHei", "Yu Gothic UI", "Malgun Gothic", "sans-serif"])
	var th := Theme.new()
	th.default_font = fn
	th.default_font_size = 18
	var box := VBoxContainer.new()
	box.theme = th
	box.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	box.offset_left = 40
	box.offset_top = 36
	box.offset_bottom = -36
	box.offset_right = 400
	ui.add_child(box)
	var tl := Label.new()
	tl.text = T["title"][li]
	tl.add_theme_font_size_override("font_size", 34)
	box.add_child(tl)
	list = ItemList.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.focus_mode = Control.FOCUS_NONE
	for n in RiftMotion.names:
		list.add_item(n)
	list.item_selected.connect(play)
	box.add_child(list)
	var hb := HBoxContainer.new()
	box.add_child(hb)
	var lb := Label.new()
	lb.text = T["speed"][li]
	hb.add_child(lb)
	var sl := HSlider.new()
	sl.min_value = .1
	sl.max_value = 2.0
	sl.step = .05
	sl.value = 1.0
	sl.focus_mode = Control.FOCUS_NONE
	sl.custom_minimum_size = Vector2(240, 30)
	sl.value_changed.connect(func(v: float) -> void: rate = v)
	hb.add_child(sl)
	info = Label.new()
	info.theme = th
	info.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	info.offset_left = 430
	info.offset_top = -84
	ui.add_child(info)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	play(maxi(0, RiftMotion.names.find("vault/QuickRail")))
func play(i: int) -> void:
	id = posmod(i, RiftMotion.names.size())
	t = 0.0
	list.select(id)
	list.ensure_current_is_visible()
func _process(dt: float) -> void:
	var n: float = (float(RiftMotion.H["clips"][id][2]) - 1.0) / 30.0
	if not paused:
		t += dt * rate
		if t > n + .4:
			t = 0.0
	var p := sam.play_clip(id, minf(t, n))
	info.text = "%d / %d   %s   %.1f / %.1f s\n%s" % [id + 1, RiftMotion.names.size(), RiftMotion.names[id], minf(t, n), n, T["keys"][li]]
	org = org.lerp(p, 1.0 - exp(-dt * 7.0)) if org.distance_to(p) < 3.0 else p
	var c := org + Vector3(0, 1.0, 0)
	cam.position = c + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
	cam.look_at(c)
	cam.position -= cam.basis.x * .7
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and (e as InputEventMouseMotion).button_mask != 0:
		yaw -= (e as InputEventMouseMotion).relative.x * .006
		pitch = clampf(pitch + (e as InputEventMouseMotion).relative.y * .005, -.1, 1.3)
	elif e is InputEventMouseButton and e.pressed:
		var b := (e as InputEventMouseButton).button_index
		dist = clampf(dist * (.9 if b == MOUSE_BUTTON_WHEEL_UP else 1.1 if b == MOUSE_BUTTON_WHEEL_DOWN else 1.0), 1.6, 14.0)
	elif e is InputEventKey and e.pressed:
		match (e as InputEventKey).keycode:
			KEY_LEFT:
				play(id - 1)
			KEY_RIGHT:
				play(id + 1)
			KEY_SPACE:
				paused = not paused
			KEY_ESCAPE:
				get_tree().change_scene_to_file("res://menu.tscn")
