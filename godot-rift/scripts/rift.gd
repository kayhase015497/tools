class_name RiftGame
extends Node3D
## 裂谷陸戰〈格拉默的餘燼〉：獨立場景。從標題選單進入，結束後回到 menu.tscn
const C_TEAL := Color(.12, 1.0, .82)
const C_FLAME := Color(1.0, .34, .07)
const C_OVER := Color(.16, 1.0, .62)
const DUEL_R := 40.0
static var level := "plains"   # plains 焦土平原、forest 森林草原夜戰
static var mode := "field"      # field 平原戰、story 舊的完整流程
var world: RiftWorld
var core                       # RiftCore（C++）
var fx: FxCore
var pl: RiftPlayer
var army: RiftArmy
var hud: RiftHud
var duel: RiftDuel
var qte: RiftQte
var mission: RiftMission
var opt := {}
var lang := "zh"
var time := 0.0                # 遊戲時間（受慢動作影響）
var rt := 0.0                  # 真實時間
var stop_t := 0.0              # 打擊停頓
var slow := 1.0
var paused := false
var diff := 0.0                # 0～1，隨任務推進
var god := false
var score := 0
var fallen := 0                # 陣亡的隊友
var mine := 0.0                # 玩家自己的戰果（隊友擊殺只算兩成）
var lost: Array = []
var stag: Array = []
var goal := Vector3(0, 0, 100)
var goal_k := -1.0
var boss_id := -1
var deb: RiftDebris
var brk: RiftBreak
var vox: RiftVox
var bench: RiftBench
var ear := 0.0                 # 近爆後的耳鳴
var zmin := -430.0
var bmm: Array = []
var venom: Array = []          # [位置, 速度, 剩餘時間]
var pool2: Array = []
var pool3: Array = []
var pi2 := 0
var pi3 := 0
var bank := {}
var gap := {}
var parry_cd := 6.0
var parry_id := -1
var menu: Control
var core_ms := 0.0
var auto_play := false         # 測試：自動操作
const CAPS := [44, 40, 24, 200, 160, 80, 1700]

func _ready() -> void:
	randomize()
	_settings()
	if not ClassDB.class_exists("RiftCore"):
		push_error("RiftCore 不存在：請重新開啟專案讓 GDExtension 載入")
		_quit()
		return
	core = ClassDB.instantiate("RiftCore")
	RiftSam.core = core
	world = RiftWorld.new()
	add_child(world)
	world.level = level if mode == "field" else "plains"
	world.scape = mode == "field"
	world.build(clampi(int(opt["preset"]), 0, 2))
	var bl := PackedVector3Array()
	for b in world.block:
		bl.append(Vector3(b[0], b[2], b[1]))
	core.setup(world.phys(), bl)
	RiftMotion.setup(core, self)
	core.set_vault(RiftMotion.vaults(world.J))
	world.add_flock(int([3800, 2600, 1300][clampi(int(opt["preset"]), 0, 2)] * (1.0 if world.level == "plains" else .35)))
	world.add_king()
	if mode == "field":   # 壓在撤離點的北方天邊
		world.king_at = Vector3(world.exit_at.x * .4, 236, world.exit_at.z - 1180.0)
	fx = FxCore.new()
	add_child(fx)
	fx.sun = Vector3(.45, .62, -1.0).normalized()
	(fx._mat["boom"] as ShaderMaterial).set_shader_parameter("smoke_tint", Vector3(.95, 1.15, 1.5) if world.forest else Vector3(1.7, 1.2, 1.0))
	(fx._mat["puff"] as ShaderMaterial).set_shader_parameter("key_c", Vector3(.45, .60, .85) if world.forest else Vector3(1.0, .62, .40))
	(fx._mat["puff"] as ShaderMaterial).set_shader_parameter("amb_c", Vector3(.22, .34, .55) if world.forest else Vector3(.52, .42, .42))
	for g in range(7):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = world.bugs["far"][0] if g == 6 else world.bugs[["juvenile", "gnaw", "true"][g % 3]][int(g / 3.0)]
		mm.instance_count = CAPS[g]
		mm.visible_instance_count = 0
		mm.custom_aabb = AABB(Vector3(-500, -100, -800), Vector3(1000, 900, 1800))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = world.bug_mat
		if g > 2:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		bmm.append(mm)
	army = RiftArmy.new()
	add_child(army)
	army.setup(world, core)
	_audio()
	if world.scape:
		scape = RiftScape.new()
		add_child(scape)
		scape.setup(self)
		land = RiftLand.new()
		add_child(land)
		land.setup(self)
	eye = RiftLens.new()
	add_child(eye)
	eye.setup(self)
	deb = RiftDebris.new()
	add_child(deb)
	deb.setup(self)
	brk = RiftBreak.new()
	add_child(brk)
	brk.setup(self)
	vox = RiftVox.new()
	add_child(vox)
	vox.setup(self)
	bench = RiftBench.new()
	add_child(bench)
	bench.setup(self)
	qte = RiftQte.new()
	qte.sfx = func(n: String) -> void: sfx(n)
	qte.easy = int(opt["qte_easy"]) == 1
	pl = RiftPlayer.new()
	add_child(pl)
	pl.setup(self)
	duel = RiftDuel.new()
	add_child(duel)
	duel.setup(self)
	var cl := CanvasLayer.new()
	cl.layer = 5
	add_child(cl)
	hud = RiftHud.new()
	cl.add_child(hud)
	hud.setup(self)
	hud.qte = qte
	mission = RiftField.new() if mode == "field" else RiftMission.new()
	mission.setup(self)
	_warm()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var a := OS.get_cmdline_user_args()
	auto_play = "--rift-auto" in a
	for s in a:
		if s.begins_with("--rift-phase="):
			mission.jump(int(s.get_slice("=", 1)))

const KEYS0 := {"run": KEY_SHIFT, "jump": KEY_SPACE, "dash": KEY_Q, "melee": KEY_F, "slam": KEY_E, "code": KEY_CTRL}
static var KEYS := KEYS0.duplicate()
static func load_keys(cf: ConfigFile) -> void:
	for k in KEYS0:
		KEYS[k] = int(cf.get_value("keys", k, KEYS0[k]))
static func keytext(s: String) -> String:   # 提示文字裡的預設按鍵換成玩家設定的
	for q in [["run", ["Shift"]], ["jump", ["Space", "空白鍵"]], ["dash", ["Q"]], ["melee", ["F"]], ["slam", ["E"]], ["code", ["Ctrl"]]]:
		if KEYS[q[0]] != KEYS0[q[0]]:
			for w in q[1]:
				s = s.replace("[%s]" % w, "[\u0001%s]" % OS.get_keycode_string(KEYS[q[0]]))
	return s.replace("\u0001", "")
# 預熱：第一次播的音效、第一次出現的特效都會卡一下（森林實機 1% 低點曾掉到 14）。進場就把音檔讀好、每種材質先畫幾幀
func _warm() -> void:
	for f in ResourceLoader.list_directory("res://assets/sfx"):
		if f.ends_with(".mp3"):
			var n := f.trim_suffix(".mp3")
			var k := n.rfind("_")
			_stream(n.left(k) if k > 0 and n.substr(k + 1).is_valid_int() else n)
	vox.preload_all()
	duel.warm()
	if DisplayServer.get_name() == "headless":
		return
	var c := Node3D.new()
	pl.cam.add_child(c)
	c.position = Vector3(0, 0, -6)
	c.scale = Vector3.ONE * .004
	for n in [world.make_ship(), world.make_pod(), world.make_turret(), RiftSam.make(world), brk.sample()]:
		c.add_child(n)
	for i in range(8):   # 粒子、火球、煙塵、水花、光束各種都畫過
		var p: Vector3 = pl.cam.global_transform * Vector3(0, 0, -6)
		for t in range(6):
			fx.emit(p, Vector3.ZERO, Color(1, .9, .8) * .02, .01, .4, 0.0, t, 0.0, i * .05)
			fx.puff(p, Vector3.ZERO, Color(.02, .02, .02), .01, .4, 0.0, 0.0, t % 3, i * .05)
		for t in range(3):
			fx.boom(p, Vector3.ZERO, .01, .4, t, i * .05, .01)
		fx.beam(p, p + Vector3(.01, 0, 0), Color(.02, .02, .02), .005, .4, 0.0, i * .05)
	deb.warm(pl.cam.global_transform * Vector3(0, 0, -8))
	get_tree().create_timer(1.0).timeout.connect(c.queue_free)

func _settings() -> void:
	opt = {"preset": 1, "mouse_sens": 1.0, "invert_y": false, "pov_shake": 1.0, "pov_head": 1.0, "pov_fov": 1.0, "sfx": 1.0, "music": 1.0, "voice": 1.0, "aa": 1, "res_scale": 1.0, "vsync": false, "bloom": true, "rift_diff": 1, "skin": 0, "auto_res": true, "lens_fx": 1.0, "qte_easy": 0}
	var cf := ConfigFile.new()
	if cf.load("user://settings.cfg") == OK:
		for k in opt.keys():
			if cf.has_section_key("g", k):
				opt[k] = cf.get_value("g", k)
		lang = str(cf.get_value("ui", "lang", "zh"))
		load_keys(cf)
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--lang="):
			lang = s.substr(7)
		if s.begins_with("--rift-q="):
			opt["preset"] = int(s.get_slice("=", 1))
	opt["preset"] = 1 if int(opt["preset"]) > 2 else int(opt["preset"])
	var vp := get_viewport()   # 陸戰場景細碎的東西多，預設用 TAA；使用者選了 MSAA 就照用
	var aa := int(opt["aa"])
	vp.use_taa = aa in [1, 2] and int(opt["preset"]) < 2
	vp.msaa_3d = Viewport.MSAA_2X if aa == 3 else (Viewport.MSAA_4X if aa == 4 else Viewport.MSAA_DISABLED)
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if aa >= 3 or (aa == 1 and int(opt["preset"]) == 2) else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_scale = clampf(float(opt["res_scale"]), .5, 1.0)
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	vp.use_occlusion_culling = not "--no-occ" in OS.get_cmdline_user_args()

# 自動解析度（R26）：顯示卡跑不到 60 就一格一格降，行有餘力再升回來；至少隔 3 秒才動，避免忽大忽小
var gpu_ms := 0.0
var res_t := 6.0
func _auto_res(d: float) -> void:
	var vp := get_viewport()
	gpu_ms = lerpf(gpu_ms, RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid()), .05)
	res_t -= d
	if not bool(opt["auto_res"]) or res_t > 0.0 or gpu_ms <= .01:
		return
	var s := vp.scaling_3d_scale
	var top := clampf(float(opt["res_scale"]), .5, 1.0)
	if gpu_ms > 15.0 and s > .6:
		vp.scaling_3d_scale = maxf(.6, s - .1)
		res_t = 3.0
	elif gpu_ms < 9.5 and s < top:
		vp.scaling_3d_scale = minf(top, s + .1)
		res_t = 8.0

# ───────────── 聲音 ─────────────
func _audio() -> void:
	for nm in ["Music", "SFX", "Voice", "SlowFX"]:
		if AudioServer.get_bus_index(nm) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, nm)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
		if nm == "SFX" and AudioServer.get_bus_effect_count(AudioServer.get_bus_index(nm)) == 0:
			_sfx_bus(AudioServer.get_bus_index(nm))
		elif nm == "SFX":
			lp_ = AudioServer.get_bus_effect(AudioServer.get_bus_index(nm), 0)
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(nm), linear_to_db(maxf(.0001, float(opt[{"Music": "music", "SFX": "sfx", "Voice": "voice", "SlowFX": "sfx"}[nm]]))))
	for i in range(20):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		pool2.append(p)
	for i in range(40):
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 14.0
		p.max_distance = 700.0
		p.attenuation_filter_cutoff_hz = 9000
		add_child(p)
		pool3.append(p)
	slowmo = RiftSlowmo.new()
	slowmo.setup(self)
	wings = RiftWings.new()
	wings.setup(self)

func _sfx_bus(i: int) -> void:   # 音效匯流排：悶耳濾波 → 戶外殘響 → 壓縮 → 限幅；音樂另外用音效當側鏈自動讓路
	lp_ = AudioEffectLowPassFilter.new()
	lp_.cutoff_hz = 20000
	AudioServer.add_bus_effect(i, lp_)
	var rv := AudioEffectReverb.new()
	rv.room_size = .82 if not world.forest else .66
	rv.damping = .62 if not world.forest else .85
	rv.wet = .10
	rv.dry = .95
	rv.hipass = .18
	rv.predelay_msec = 90
	AudioServer.add_bus_effect(i, rv)
	var co := AudioEffectCompressor.new()
	co.threshold = -10   # 重砲與重擊要衝得出來
	co.ratio = 3.0
	co.attack_us = 4000
	co.release_ms = 180
	co.gain = 2.0
	AudioServer.add_bus_effect(i, co)
	var li := AudioEffectHardLimiter.new()
	li.ceiling_db = -1.0
	AudioServer.add_bus_effect(i, li)
	var mu := AudioServer.get_bus_index("Music")
	if AudioServer.get_bus_effect_count(mu) == 0:
		var sc := AudioEffectCompressor.new()
		sc.sidechain = "SFX"
		sc.threshold = -20
		sc.ratio = 2.6
		sc.release_ms = 420
		AudioServer.add_bus_effect(mu, sc)

func _stream(n: String) -> AudioStream:
	if not bank.has(n):
		var L: Array = []
		if ResourceLoader.exists("res://assets/sfx/%s.mp3" % n):
			L.append(load("res://assets/sfx/%s.mp3" % n))
		for i in range(1, 11):
			if ResourceLoader.exists("res://assets/sfx/%s_%d.mp3" % [n, i]):
				L.append(load("res://assets/sfx/%s_%d.mp3" % [n, i]))
			if ResourceLoader.exists("res://assets/sfx/%s_%d.ogg" % [n, i]):   # 循環聲用 ogg：頭尾接得起來
				L.append(load("res://assets/sfx/%s_%d.ogg" % [n, i]))
		if ResourceLoader.exists("res://assets/sfx/%s.ogg" % n):
			L.append(load("res://assets/sfx/%s.ogg" % n))
		for a_ in L:
			if a_ is AudioStreamOggVorbis:
				(a_ as AudioStreamOggVorbis).loop = true
		bank[n] = L
	var a: Array = bank[n]
	return null if a.is_empty() else a[randi() % a.size()]

func sfx(n: String, db := 0.0, pitch := 1.0) -> void:
	var s := _stream(n)
	if s == null:
		return
	var p: AudioStreamPlayer = pool2[pi2]
	pi2 = (pi2 + 1) % pool2.size()
	p.stream = s
	p.volume_db = db
	var b := pitch * randf_range(.95, 1.05)
	base2[p] = 0.0 if n.begins_with("rift_qte") or n == "rift_tick" else b   # 按鍵提示不受慢動作變音影響
	last_p = p
	p.pitch_scale = b * (slowmo.bend if base2[p] > 0.0 and slowmo != null else 1.0)
	p.play()
var last_p: AudioStreamPlayer
var slowmo: RiftSlowmo
var wings: RiftWings
var base2 := {}
var base3 := {}
var raws: Array = []
var ri := 0
func sfx_raw(n: String, db := 0.0) -> void:   # 已經做成慢動作版的聲音：不再變調，走自己的匯流排（不被悶掉）
	var s := _stream(n)
	if s == null:
		return
	if raws.is_empty():
		for i in 5:
			var q := AudioStreamPlayer.new()
			q.bus = "SlowFX"
			add_child(q)
			raws.append(q)
	var p: AudioStreamPlayer = raws[ri]
	ri = (ri + 1) % raws.size()
	p.stream = s
	p.volume_db = db
	p.play()
func rebend(k: float) -> void:   # 正在響的全部跟著慢下來
	for p in base2:
		if (p as AudioStreamPlayer).playing and base2[p] > 0.0:
			(p as AudioStreamPlayer).pitch_scale = maxf(.05, base2[p] * k)
	for p in base3:
		if (p as AudioStreamPlayer3D).playing:
			(p as AudioStreamPlayer3D).pitch_scale = maxf(.05, base3[p] * k)
	for q in hz:
		(q[0] as AudioStreamPlayer).pitch_scale = lerpf(1.0, k, .9)

func sfx3(n: String, at: Vector3, db := 0.0, every := .05, unit := 14.0) -> void:
	if rt < float(gap.get(n, 0.0)):
		return
	gap[n] = rt + every
	var s := _stream(n)
	if s == null:
		return
	var far := at.distance_to(pl.pos) if pl != null else 0.0
	if db >= 0.0 and pl != null:   # 大聲的事件：遠的晚到（音速 343 公尺／秒），再從附近的山壁彈一次回來
		_echo(s, at, db, unit)
		if far > 40.0:
			wait_s.append([rt + far / 343.0, s, at, db, unit, 9000.0])
			return
	_play3(s, at, db, unit, 9000.0)
# 蟲群的聲音（R62）：近處與遠方兩層底噪，依真實數量；每隔一下挑一隻真的蟲在牠的位置叫
var hz: Array = []
var call_t := 1.0
func _horde(dt: float) -> void:
	if hz.is_empty():
		for q in ["w_near", "w_far"]:
			var p := AudioStreamPlayer.new()
			p.stream = _stream(q)
			p.bus = "SFX"
			p.volume_db = -60.0
			add_child(p)
			p.play()
			hz.append([p, 0.0])
	var n: int = (core.near_ids(pl.pos, 24.0, 40) as Array).size() if hz_t <= 0.0 else hz_n
	if hz_t <= 0.0:
		hz_t = .25
		hz_n = n
	hz_t -= dt
	var w := [smoothstep(1.0, 9.0, n), smoothstep(8.0, 130.0, core.count())]
	for i in range(2):
		hz[i][1] = lerpf(float(hz[i][1]), float(w[i]), minf(1.0, dt * 1.6))
		(hz[i][0] as AudioStreamPlayer).volume_db = linear_to_db(maxf(.001, float(hz[i][1]))) + [-2.0, -2.0][i]
	call_t -= dt
	if call_t <= 0.0:
		call_t = randf_range(.25, .9) / (.6 + float(hz[0][1]))
		var L: Array = core.near_ids(pl.pos, 60.0, 40)
		if not L.is_empty():
			var I: PackedFloat32Array = core.info(L[randi() % L.size()])
			if I.size() > 4 and I[4] != 9.0:
				sfx3(["call_0", "call_0", "call_2", "call_3", "call_3"][int(I[3])], Vector3(I[0], I[1], I[2]), -2.0, .1)
var hz_t := 0.0
var hz_n := 0
var wait_s: Array = []         # 還在路上的聲音 [時間, 音檔, 位置, 音量, 單位距離, 高頻上限]
func _echo(s: AudioStream, at: Vector3, db: float, unit: float) -> void:
	var best := 1e9
	var hit := Vector3.ZERO
	var a0 := randf() * TAU
	var o := at + Vector3(0, 1.5, 0)
	for k in range(5):
		var d := Vector3(cos(a0 + k * 1.257), .03, sin(a0 + k * 1.257))
		var l: float = core.march(o, d, 130.0)
		if l < 12.0 or l > 128.0:
			continue
		var q := o + d * (l - 1.0)
		var way := l + q.distance_to(pl.pos)
		if way < best:
			best = way
			hit = q
	if best < 260.0 and wait_s.size() < 24:
		wait_s.append([rt + best / 343.0, s, hit, db - 8.0 - best * .04, unit, 2200.0])
func _play3(s: AudioStream, at: Vector3, db: float, unit: float, top: float) -> void:
	var p: AudioStreamPlayer3D = pool3[pi3]
	pi3 = (pi3 + 1) % pool3.size()
	p.global_position = at
	p.stream = s
	p.volume_db = db
	p.unit_size = unit
	var e := pl.eye() if pl != null else at   # 遮蔽：隔著山丘或岩石，聲音變悶、變小
	var dv := at - e
	var l := dv.length()
	var hid: bool = l > 6.0 and core.march(e, dv / l, l) < l - 3.0
	p.attenuation_filter_cutoff_hz = 1500.0 if hid else top
	if hid:
		p.volume_db = db - 5.0
	base3[p] = randf_range(.92, 1.08)
	p.pitch_scale = base3[p] * (slowmo.bend if slowmo != null else 1.0)
	p.play()

# ───────────── 主迴圈 ─────────────
func can_act() -> bool:
	return not paused and not duel.on and not hud.dead and not mission.cine and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
func phase_safe() -> bool:
	return duel.on or mission.cine or hud.dead

func _process(delta: float) -> void:
	if core == null or paused:
		return
	_auto_res(delta)
	tick(minf(delta, .05))

func tick(rdt: float) -> void:
	rt += rdt
	stop_t = maxf(0.0, stop_t - rdt)
	var want := 1.0
	if duel.on:
		want = .09 if duel.waiting() else .85   # 等按鍵時周圍幾乎凝住，按下去恢復正常速度（R96，使用者指定）
	elif parry_id >= 0:
		want = .22
	elif mission.slow_():
		want = .35
	slow = lerpf(slow, want, 1.0 - exp(-rdt * (34.0 if want > slow else 15.0)))
	var dt := rdt * slow * (.04 if stop_t > 0 else 1.0)
	time += dt
	if auto_play:
		_auto(rdt)
	qte.step(rdt)
	duel.step(rdt)   # 停格由 rift_duel.gd 自己管（打的人和被打的停住，鏡頭與火星繼續動）
	duel.back(rdt)
	_parry()
	if not duel.on and not mission.cine and not hud.dead:
		pl.step(dt)
	var t0 := Time.get_ticks_usec()
	var ev: PackedFloat32Array = core.step(dt, pl.pos, pl.vel, not hud.dead and not mission.cine, core.army_pos())
	core.army_step(dt, mission.front, mission.skill, pl.pos)
	core_ms = lerpf(core_ms, (Time.get_ticks_usec() - t0) / 1000.0, .05)
	_events(ev)
	_gore_step()
	_flash_step(dt)
	_splash_step(dt)
	_horde(rdt)
	_venom(dt)
	mission.step(dt, rdt)
	world.king_step(dt, time)
	world.detail_step(pl.pos)
	if scape != null:
		scape.step(dt)
	eye.step(rdt)
	if not mission.cine:   # 電影黑邊只給大隻的格鬥
		hud.bars = move_toward(hud.bars, .55 if duel.on and not duel.small and duel.ph != 5 else 0.0, rdt * 5.0)
	core.set_near(2.7 if duel.on else .25)
	pl.lamp.visible = not duel.on   # 第三人稱時槍口的綠光會把主角和蟲染成青綠
	fx.update(rdt * duel.slk if duel.on else (rdt if mission.cine else dt))
	var fpv: bool = get_viewport().get_camera_3d() == pl.cam and not duel.on   # 第三人稱演出時，第一人稱的手臂要收起來，不然會浮在半空
	pl.arm_r.visible = fpv
	pl.arm_l.visible = fpv
	deb.step(dt)
	brk.step(dt)
	vox.step(rdt)
	_hearing(rdt)
	_draw_all()
	var i := 0
	while i < stag.size():
		var q: PackedFloat32Array = core.info(stag[i])
		if q.is_empty() or q[4] != 4:
			stag.remove_at(i)
		else:
			i += 1

func _draw_all() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var f := cam.get_frustum()
	var P := PackedFloat32Array()
	for q in f:
		P.append_array([q.normal.x, q.normal.y, q.normal.z, q.d])
	var r: Array = core.draw(cam.global_position, P, PackedInt32Array(CAPS), Vector2(34, 120))
	var c: PackedInt32Array = r[7]
	for g in range(7):
		(bmm[g] as MultiMesh).visible_instance_count = c[g]
		if c[g] > 0:
			(bmm[g] as MultiMesh).buffer = r[g]
	army.draw(core, cam.global_position, P)
	if world.vg != null:
		world.vg.step(cam, get_viewport().get_visible_rect().size.y * get_viewport().scaling_3d_scale)
	if land != null:
		land.step(cam, get_viewport().get_visible_rect().size.y * get_viewport().scaling_3d_scale)
	world.flock_step(cam, get_viewport().get_visible_rect().size.y * get_viewport().scaling_3d_scale, minf(get_process_delta_time(), .1) if not paused else 0.0)

func _events(e: PackedFloat32Array) -> void:
	for i in range(0, e.size(), 9):
		var p := Vector3(e[i + 3], e[i + 4], e[i + 5])
		var q := Vector3(e[i + 6], e[i + 7], e[i + 8])
		var a := int(e[i + 1])
		match int(e[i]):
			1:
				_gore(p, q, a, int(e[i + 2]))
			2:   # 次蟄蟲自爆
				boom(p, 4.5)
				if p.distance_to(pl.eye()) < 4.2:
					pl.blast_hurt(13.0 * (1.0 - p.distance_to(pl.eye()) / 8.0), p)
				core.army_blast(p, 3.4, 20.0)
				mine += core.blast(p, 4.6, 3.0, 15.0, 4.0) * .5   # 也會炸到其他蟲：在蟲堆裡打爆牠最划算
			3:
				if a >= 0 and parry_id < 0:
					pl.hurt(e[i + 1] * lerpf(.8, 1.15, diff) * mission.dmg_k, p)
					sfx("rift_claw", -4.0)
			4:
				var d := (q - p).normalized()
				venom.append([p, d * 38.0, 2.4])
				sfx3("rift_spit", p, -2.0)
			5:
				core.army_hurt(a, e[i + 2] * .66)
			6:
				if not stag.has(a):
					stag.append(a)
				fx.emit(p, Vector3.ZERO, Color(1.6, 1.0, .3), 1.2, .45, 0.0, 2, 7.0)
				sfx3("rift_stagger", p, 2.0)
			7:
				if a >= 3:
					sfx3("rift_screech", p, -2.0, .3)
					if q.distance_to(pl.eye()) < 2.5 and parry_cd <= 0.0 and p.distance_to(pl.pos) < 17.0 and not qte.on and pl.over <= 0 and pl.lunge < 0 and not duel.on and not mission.cine:
						var inf: PackedFloat32Array = core.info(int(e[i + 2]))
						if inf.size() > 0 and pl.aim().dot((p - pl.eye()).normalized()) > .55:
							parry_id = int(e[i + 2])
							qte.start("tap", lerpf(1.1, .8, diff), 1, "parry")
			8:
				fx.emit(p, Vector3.UP * 2.0, Color(.11, .05, .04), 2.2, 1.1, 1.5, 0, 3.0)
				if a == 4:
					sfx3("rift_land", p, 2.0)
					brk.blast(p, 3.0, 24.0)   # 完整體落地會撞垮工事
			10:   # 鐵騎開火：橘黃曳光（官方動畫的彈道）
				var d2 := q - p
				fx.beam(p, q, Color(2.4, .95, .28), .045, clampf(d2.length() / 260.0, .04, .3), 7.0, 0.0, 2.0)
				if p.distance_squared_to(pl.pos) < 3600.0:
					fx.emit(p, Vector3.ZERO, Color(3, 1.3, .5), .45, .06, 0.0, 1)
				if p.distance_squared_to(pl.pos) < 6400.0:
					sfx3("a_rapid", p, -4.0, .045)
				else:   # 遠方的槍聲另一種錄音（R60）
					sfx3("rift_ally_far", p, -5.0, .12, 40.0)
			11:
				fallen += 1
				if p.distance_squared_to(pl.pos) < 1600.0:
					vox.say("loss")
				lost.append([a, time])
				if lost.size() > 9:
					lost.pop_front()
				boom(p + Vector3(0, 1, 0), 2.6)
			14:   # 重砲：粗曳光＋爆破
				sfx3("a_cfire", p, -3.0, .2, 30.0)
				fx.beam(p, q, Color(3.2, 1.5, .5), .14, clampf(p.distance_to(q) / 300.0, .05, .25), 12.0, 0.0, 3.0)
				boom(q, 3.6, -5.0)
			20:   # 隊友連段衝刺的推進火焰
				fx.emit(p + Vector3(0, 1.0, 0) - q * .5, -q * 5.0 + FxCore.rdir() * 1.5, C_FLAME * 1.7, .34, .30, 2.0, 4)
				if p.distance_squared_to(pl.pos) < 2500.0:
					fx.beam(p + Vector3(0, 1.1, 0) - q * 2.2, p + Vector3(0, 1.1, 0), C_FLAME * 1.2, .10, .14)
			17:   # 隊友翻越障礙：背後噴口推一把
				for k in range(5):
					fx.emit(p + Vector3(0, 1.3, 0) - q * .3, -q * randf_range(4, 9) + FxCore.rdir() * 2.0, C_FLAME * 1.5, .16, .25, 2.0)
			18:   # 隊友急停：腳下揚塵
				for k in range(6):
					fx.puff(p + FxCore.rdir() * Vector3(.5, 0, .5), q * randf_range(2, 5) + Vector3(0, 1, 0), world.dust_c, randf_range(.4, .8), randf_range(.6, 1.1), 1.8, 1.8)
			21:   # 屍體撞上岩石、工事：先黏住再彈開
				if p.distance_squared_to(pl.pos) < 6400.0:
					for k in range(9):
						fx.puff(p, FxCore.half(q) * randf_range(3, 9), world.dust_c, randf_range(.3, .7), randf_range(.5, .9), 2.2, 1.6)
					deb.gibs(p, q * 6.0, int(e[i + 1]), 3, .6)
					sfx3("rift_slam", p, -2.0, .06)
					sfx3("rift_hit", p, 2.0, .04)
				brk.blast(p, 2.2, 10.0)
			16:   # 斷肢
				if p.distance_squared_to(pl.pos) < 4900.0:
					deb.gibs(p, q * .5, int(e[i + 2]), 2, [.5, .5, .6, 1.1, 1.7][int(e[i + 2])])
					for k in range(9):
						fx.puff(p, FxCore.rdir() * randf_range(3, 9) + q * .25, Color(.20, .010, .016), randf_range(.06, .15), randf_range(.5, .9), .6, 0.0, 1)
			15:   # 噴射：閃避、起跳
				for k in range(7):
					fx.emit(p + Vector3(0, .7, 0) + FxCore.rdir() * .3, -q * .25 + FxCore.rdir() * 1.5, C_FLAME * 1.5, .24, .3, 2.0, 4)
				if q.length() > 18.0 and p.distance_squared_to(pl.pos) < 1200.0 and randf() < .25:
					vox.say("charge")
				sfx3("rift_dash", p, -11.0, .12)
			12:
				fb(p, q * 4.0, 2.0, .5, 0, 0.0, 1.2)
				fx.emit(p, Vector3.ZERO, C_FLAME * 1.3, .5, .28, 0.0, 2, 7.0)
				for k in range(8):
					fx.emit(p, q * 8.0 + FxCore.rdir() * 7.0, C_FLAME * 1.8, .07, .4, 2.0, 3)
				sfx3("m_mid", p, -5.0, .08)
			25:   # 隊友倒下（還救得起來）：紅色信號光
				fx.beam(p, p + Vector3(0, 9, 0), Color(2.2, .25, .15), .05, 2.5)
				fx.puff(p + Vector3(0, .5, 0), Vector3(0, 1.5, 0), Color(.12, .11, .11), .6, 1.4, 1.0)
			26:   # 被拉起來
				fx.emit(p + Vector3(0, 1, 0), Vector3.ZERO, C_TEAL * 1.4, .3, .4, 0.0, 2, 2.4)
				sfx3("rift_ready", p, -8.0, .2)
			27:   # 手砲過熱排氣
				for k in range(5):
					fx.puff(p + Vector3(0, 1.45, 0) + q * .35, Vector3(randf_range(-1, 1), randf_range(1.5, 3.5), randf_range(-1, 1)), Color(.55, .58, .6), .16, .7, .5)
				fx.emit(p + Vector3(0, 1.45, 0) + q * .35, Vector3.ZERO, C_FLAME * 1.5, .22, .5)
			24:   # 部位破壞：翅膀斷裂墜地、毒腺爆開
				var pt := int(e[i + 2])
				deb.gibs(p + Vector3(0, 1, 0), q * -4.0 + Vector3(0, 6, 0), 3, 5, 1.3)
				for k in range(30):
					fx.emit(p + Vector3(0, 1.2, 0), FxCore.half(Vector3.UP) * randf_range(4, 14), Color(.55, .02, .06) if pt == 0 else Color(.9, .25, 1.0) * 1.2, randf_range(.1, .3), randf_range(.5, 1.0), 1.0)
				stop_t = maxf(stop_t, .05)
				sfx("rift_claw", 2.0, .8)
				sfx("rift_screech", -2.0, 1.2)
				hud.hitmark(2)
				hud.part_s = RiftText.t("part0" if pt == 0 else "part1", lang)
				hud.part_t = 1.6
				pl.armor = minf(100.0, pl.armor + 12.0)
				pl.burn = minf(1.0, pl.burn + .10)
			22:   # 隊友陡坡滑行：揚塵
				if p.distance_squared_to(pl.pos) < 8100.0:
					slide_dust(p, q)
			23:   # 隊友噴射上坡：背後與腳底的火焰
				fx.emit(p + Vector3(0, 1.0, 0), -q * .4 + Vector3(0, -7, 0) + FxCore.rdir(), C_FLAME * 1.7, .36, .30, 2.0, 4)
				if p.distance_squared_to(pl.pos) < 3600.0:
					for k in [-.12, .12]:
						fx.beam(p + Vector3(k, .1, 0), p + Vector3(k, -1.0, 0) - q * .03, C_FLAME * 1.3, .08, .06)
					if randf() < .3:
						fx.puff(Vector3(p.x, core.ground(p.x, p.z) + .2, p.z), FxCore.rdir() * Vector3(4, 1, 4), world.dust_c, .6, .9, 2.0, 2.0)
			13:
				fx.emit(p, Vector3.UP * 3.0, Color(.14, .06, .05), 3.0, 1.4, 1.5, 0, 4.0)
				sfx3("rift_land", p, 0.0, .1)

# 陡坡滑行的揚塵（隊友與主角共用）：身後的大團沙塵、兩側噴濺的砂石
func slide_dust(p: Vector3, v: Vector3, keep := .25) -> void:   # keep：沙塵跟著跑的程度（第一人稱要高，不然一噴就被甩在身後看不到）
	var k := clampf(v.length() / 12.0, .35, 1.3)
	var sd := Vector3(-v.z, 0, v.x).normalized()
	var c: Color = world.dust_c
	var rise_ := 1.0 if keep < .5 else .45
	fx.puff(p + Vector3(0, .25, 0) - v * .04 + FxCore.rdir() * .3, -v * .10 + Vector3(0, randf_range(.8, 2.0), 0) + FxCore.rdir() * .8, c, randf_range(.45, .8) * k, randf_range(1.1, 2.0), 1.6, 2.4)
	for s in [-1.0, 1.0]:
		fx.puff(p + sd * s * .35 + Vector3(0, .1, 0), sd * s * randf_range(1.5, 4.0) * k + v * keep + Vector3(0, randf_range(1.0, 2.6) * rise_, 0), c, randf_range(.18, .38) * k, randf_range(.5, .9), 2.0, 1.8)
		for i in range(3):   # 砂石
			fx.puff(p + sd * s * .3, sd * s * randf_range(2, 6) + v * maxf(.6, keep) + Vector3(0, randf_range(1.0, 3.2), 0), c * .55, randf_range(.025, .05), randf_range(.35, .7), .3, 0.0)
	sfx3("step", p, -8.0, .10)

# 擊殺的血霧、碎塊、音效分幾幀做：軌道砲一次炸死六十隻時，全擠在同一幀會卡 15 毫秒以上（平原實機 1% 低點的主因）
const GORE_TICK := 7
var gq: Array = []
var lens := 0.0                  # 面甲邊緣的血滴
var lens_i := 0
var heat := 0.0
var splash := 0.0                # 裝甲上的血（R53）：貼身擊殺累積，慢慢乾掉
func _splash_step(dt: float) -> void:
	splash = maxf(0.0, splash - dt * .018)
	lens = maxf(0.0, lens - dt * .28)
	for m in [pl.mat] + pl.legs.mats + (duel.sam.mats if duel.sam != null else []):
		(m as ShaderMaterial).set_shader_parameter("gore", splash)
	heat = move_toward(heat, clampf(duel.chain / 9.0, 0, 1) if duel.on else 0.0, dt * (.5 if duel.on else .25))
	for m in [pl.mat] + (duel.sam.mats if duel.sam != null else []):   # 連段越長，關節越燙
		(m as ShaderMaterial).set_shader_parameter("heat", heat)
func _gore(p: Vector3, v: Vector3, k: int, how: int) -> void:
	score += 1
	mine += .12
	if how != 3 and p.distance_to(pl.pos) < 60.0:
		pl.burn = minf(1.0, pl.burn + .012 * float([1.0, .8, 1.2, 2.2, 3.4][k]))
	if gq.size() < 90:
		gq.append([p, v, k, how])
func _gore_step() -> void:
	for i in range(mini(gq.size(), GORE_TICK)):
		var q: Array = gq.pop_front()
		_gore_fx(q[0], q[1], q[2], q[3])
func _gore_fx(p: Vector3, v: Vector3, k: int, how: int) -> void:
	var s: float = [1.0, .8, 1.2, 2.2, 3.4][k]
	var near := p.distance_squared_to(pl.pos) < 8100.0
	var n := int((14 if near else 4) * s)
	for i in range(n):
		var d := FxCore.rdir() * randf_range(2, 9) * sqrt(s) + v * .5 + Vector3(0, 3, 0)
		fx.puff(p, d, Color(.34, .010, .022) if i % 2 else Color(.11, .006, .014), randf_range(.05, .20) * s, randf_range(.6, 1.2), .8, 0.0, 1)
	if p.distance_squared_to(pl.pos) < 30.0:   # 貼身打爆：濺到自己的裝甲與鏡頭邊
		splash = minf(1.0, splash + .10 * s)
		if lens < .1:
			lens_i = randi() % 97
		lens = minf(1.0, lens + .22 * s)
	fx.emit(p, v * .2, Color(.30, .02, .03), 1.3 * s, .5, 1.0, 0, 2.0)
	if near:
		if how != 0 or v.length() > 9.0 or k >= 3:   # 被重擊打爆：碎塊＋血霧
			deb.gibs(p, v, k, 3 if k < 3 else 7, [.5, .5, .6, 1.1, 1.7][k])
			fx.puff(p, v * .15 + Vector3(0, 1, 0), Color(.10, .008, .010), .55 * s, .6, 1.4, 1.6)
		deb.mark(p, .9 * s + randf() * .5, true)
	sfx3("swarm_die", p, -4.0 if k < 3 else 2.0, .07)

func burst(p: Vector3, d: Vector3, s: float, delay := 0.0) -> void:   # 命中的火與煙（T19）：沿打擊方向噴的火舌＋拉長的碎煙，不是一顆圓球
	d = d.normalized()
	for i in range(int(7 + s * 5)):
		var v := FxCore.cone(d, 32.0) * randf_range(5, 15) * (.6 + s * .5)
		fx.emit(p + v * .02, v, C_FLAME * randf_range(1.6, 2.8), randf_range(.16, .40) * s, randf_range(.14, .30), 3.2, 4, 0.0, delay)
	for i in range(int(6 + s * 3)):
		var v := FxCore.cone(d, 26.0) * randf_range(3, 9) * (.6 + s * .4) + Vector3(0, .8, 0)
		fx.puff(p + d * .5 * s + v * .03, v, Color(.085, .070, .064) * randf_range(.7, 1.4), randf_range(.28, .5) * s, randf_range(.26, .42), 2.6, 1.3, 3, delay + randf_range(.02, .07))
	for i in range(int(5 + s * 5)):
		fx.emit(p, FxCore.cone(d, 40.0) * randf_range(8, 22), C_FLAME * 2.4, randf_range(.02, .05), randf_range(.3, .7), 1.6, 3, 0.0, delay)
	flash(p, 1.7 + s)
func fb(p: Vector3, v: Vector3, r: float, life: float, style := 0, delay := 0.0, amp := 1.0) -> void:   # 火球：離鏡頭太近就縮小變短，免得糊滿畫面
	var c := get_viewport().get_camera_3d()
	if c != null and not mission.cine:
		var d := c.global_position.distance_to(p)
		var m := maxf(.25, d * (.30 if not duel.on else (.16 if duel.small or duel.ph == 5 else .34)))
		if r > m:
			life *= .42
			amp *= .8
			r = m
	if r < 2.6 and style == 0 and c != null and c.global_position.distance_to(p) < 40.0:   # 小火團拆成三片錯開，輪廓才不會是一個圓
		for i in range(3):
			fx.boom(p + FxCore.rdir() * r * .5 + v.limit_length(1.0) * r * .3 * i, v * randf_range(.7, 1.3), r * randf_range(.45, .75), life * randf_range(.75, 1.1), style, delay + i * .025, amp)
		return
	fx.boom(p, v, r, life, style, delay, amp)

# 爆炸的光（R52）：六盞燈輪流用，照亮地面、蟲與隊友；離鏡頭太遠或太小就不用燈
var scape: RiftScape
var land: RiftLand
var eye: RiftLens
var fl: Array = []
var fli := 0
func flash(p: Vector3, r: float, col := Color(1.0, .55, .22)) -> void:
	var d := get_viewport().get_camera_3d().global_position.distance_to(p)
	if d > 90.0 or r < 1.6:
		return
	if fl.size() < 6:
		var o := OmniLight3D.new()
		o.light_specular = .6
		o.light_cull_mask = 0xFFFFF ^ 2   # 不照主角：命中點離白甲不到一公尺，會整個過曝
		o.omni_attenuation = 1.3
		add_child(o)
		fl.append([o, 0.0, 1.0, 1.0])
		fli = fl.size() - 1
	else:
		fli = (fli + 1) % 6
	var q: Array = fl[fli]
	(q[0] as OmniLight3D).position = p + Vector3(0, r * .35, 0)
	(q[0] as OmniLight3D).omni_range = clampf(r * 4.5, 8.0, 42.0)
	(q[0] as OmniLight3D).light_color = col
	q[1] = 0.0
	q[2] = .35 + r * .05
	q[3] = clampf(3.0 + r * .9, 3.0, 11.0)
func _flash_step(dt: float) -> void:
	for q in fl:
		q[1] = float(q[1]) + dt
		var k := clampf(1.0 - float(q[1]) / float(q[2]), 0, 1)
		var o := q[0] as OmniLight3D
		o.visible = k > 0.0
		o.light_energy = float(q[3]) * k * k * (.85 + .15 * sin(rt * 90.0 + o.position.x))

func boom(p: Vector3, r: float, db := 0.0) -> void:   # 官方動畫那種黃白火球＋黑煙＋碎石
	if duel.rider != null and duel.rider.k in [2, 6, 7] and p.distance_to(duel.rider.C) > 4.0:   # 飛踢的剪影與安靜段：不讓別處的爆炸搶戲
		sfx3("explosion_far", p, db - 8.0, .08, 60.0)
		return
	fb(p, Vector3.UP * 2.0, r, .55 + r * .06, 0, 0.0, 1.35)
	var cd := get_viewport().get_camera_3d().global_position.distance_to(p)
	fx.emit(p, Vector3.ZERO, Color(3, 2.1, 1.0), minf(r * 1.1, cd * .35), .09, 0.0, 1)
	for i in range(int(10 + r * 3)):
		fx.emit(p, FxCore.half(Vector3.UP) * randf_range(4, 9 + r * 2.4), C_FLAME * randf_range(1.2, 2.6), randf_range(.05, .13), randf_range(.4, 1.0), 1.0, 3)
	flash(p, r)
	if r >= 5.0 and cd < 70.0:
		eye.wave(p, r * 3.2, clampf(r / 9.0, .5, 1.6))
	for i in range((3 if r > 3.0 else 1) if cd > 7.0 else 0):   # 第二波：火球邊緣再冒出來的小火團（R52）
		var q := p + FxCore.half(Vector3.UP) * r * randf_range(.45, .9)
		fb(q, (q - p) * 1.6, r * randf_range(.35, .55), randf_range(.5, .85), 0, randf_range(.04, .16), 1.1)
	if cd > 15.0:   # 煙柱：慢慢往上翻、往旁邊飄，留個幾秒
		for i in range(int(2 + r * .6)):
			fx.puff(p + Vector3(randf_range(-.5, .5), randf_range(.2, 1.0), randf_range(-.5, .5)) * r, Vector3(randf_range(.4, 1.8), randf_range(1.6, 3.6) + r * .25, randf_range(-.8, .8)), Color(.05, .042, .040) * randf_range(.8, 1.5), r * randf_range(.45, .8), randf_range(2.4, 4.6), .55, 2.4, 0, randf_range(.1, .45))
	for i in range(int(8 + r * 2.5)):   # 餘燼：慢速上升，飄得久
		fx.emit(p + FxCore.rdir() * r * .5, Vector3(randf_range(-1.5, 2.5), randf_range(1.0, 5.5), randf_range(-2, 2)), Color(3.2, 1.1, .25) * randf_range(.6, 1.3), randf_range(.03, .075), randf_range(1.2, 3.0), .9, 3)
	if cd > 130.0:   # 遠爆：悶、尾巴長（R60）
		sfx3("explosion_far", p, clampf(db + 2.0 + r * .6, -6.0, 8.0), .08, 60.0)
	else:
		sfx3("explosion_small" if r < 4 else ("explosion_med" if r < 10 else "explosion_big"), p, db, .06, 30.0 if r > 6 else 16.0)
	var d := p.distance_to(pl.pos)
	pl.shake = maxf(pl.shake, clampf(r / 9.0 * (1.0 - d / (r * 8.0)), 0, 1))
	if r >= 2.5:
		brk.blast(p, r * .8)
	var gy: float = core.ground(p.x, p.z)
	if p.y - gy < r * .8 and d < 160.0:   # 貼地的爆炸：塵環、噴起的土柱、焦痕、震垮工事
		var wet: bool = world.forest and gy < 0.0
		var rr := minf(r, cd * .30)   # 離鏡頭近：塵環縮小，不遮視線
		for i in range(int(4 + r) if not duel.on else 3):
			var a := randf() * TAU
			if wet:
				fx.puff(Vector3(p.x, gy + .8, p.z), Vector3(cos(a) * r * .5, randf_range(6, 9 + r), sin(a) * r * .5), Color(.35, .8, .95), randf_range(.15, .4), randf_range(.8, 1.6), .2, 0.0, 2)
			else:
				fx.puff(Vector3(p.x, gy + .4, p.z), Vector3(cos(a), .12, sin(a)) * r * randf_range(1.6, 2.8), world.dust_c, rr * randf_range(.35, .6), randf_range(.8, 1.7), 2.2, 1.8)
		deb.mark(p, r * .75, false)
	if d < r * 1.6 and r > 3.0:
		ear = maxf(ear, clampf(1.3 - d / (r * 1.6), 0, 1))
# ───────────── 聽覺（R23）：近爆後耳朵悶住、音樂讓路 ─────────────
func _hearing(rdt: float) -> void:
	ear = maxf(0.0, ear - rdt * .45)
	for i in range(wait_s.size() - 1, -1, -1):
		var w: Array = wait_s[i]
		if rt >= float(w[0]):
			_play3(w[1], w[2], w[3], w[4], w[5])
			wait_s.remove_at(i)
	if lp_ != null:
		var c := lerpf(20000.0, 900.0, pow(ear, .6)) if ear > .02 else 20000.0
		if slowmo != null:
			slowmo.step(rdt)
			wings.step(rdt)
			c = minf(c, lerpf(20000.0, 1500.0, pow(slowmo.k, .5)))
		lp_.cutoff_hz = lerpf(lp_.cutoff_hz, c, minf(1.0, rdt * 9.0))
var lp_: AudioEffectLowPassFilter
func big_boom(p: Vector3, r: float) -> void:
	boom(p, r, 3.0)
	fx.emit(p, Vector3.ZERO, C_FLAME * 1.2, 1.0, .5, 0.0, 2, r * 1.6)
	mine += core.blast(p, r, 20.0, 22.0, 20.0)

func quake(p: Vector3, r: float, dmg: float, by_me: bool) -> void:   # 墜擊／飛踢落地
	var over := pl.over > 0
	var c := C_OVER if over else C_FLAME
	p.y = core.ground(p.x, p.z) + .4
	mine += core.blast(p, r, dmg, 26.0, 40.0)
	mission.hurt_nest(p, r * .8, 110.0)
	boom(p, r * .55, 4.0)
	stop_t = .07
	for k in range(3):
		fx.emit(p + Vector3(0, .3 + k * .4, 0), Vector3.ZERO, c * 1.4, .6, .45 + k * .1, 0.0, 2, r * (1.4 + k * .5))
	for i in range(16):
		var a := TAU * i / 16.0
		var q := p + Vector3(cos(a), 0, sin(a)) * r * .75
		q.y = core.ground(q.x, q.z) + .5
		fb(q, Vector3.UP * 7.0, r * .16, .45, 0, .05 + randf() * .08, 1.1)
		for j in range(3):
			fx.emit(q, Vector3(cos(a) * 5, randf_range(8, 20), sin(a) * 5), c * 1.7, .3, .6, 1.5, 0, 0.0, .05)
	sfx("rift_slam", 2.0)
	if by_me:
		hud.hitmark(1)

func slash(o: Vector3, d: Vector3, k: int, heavy: bool) -> void:   # 最終形態：砍、劈都會引發爆炸
	var rt_ := d.cross(Vector3.UP).normalized()
	var up := rt_.cross(d)
	var n := 22
	var pr := Vector3.ZERO
	for i in range(n + 1):   # 弧形劍光
		var a := lerpf(-1.25, 1.25, i / float(n))
		var ax := up if k == 2 else (rt_ * (1.0 if k == 0 else -1.0) + up * .28).normalized()
		var q := o + (d * cos(a) + ax * sin(-a)) * (5.2 if heavy else 4.2)
		if i > 0:
			fx.beam(pr, q, C_OVER * (3.2 * (1.0 - absf(a) / 1.6)), .16 if heavy else .10, .20, 0.0, i * .003)
		pr = q
	var hits := punch(o + d * 2.0, d, 6.5 if heavy else 5.2, 14.0 if heavy else 7.0)
	var m := 5 if heavy else 2
	for i in range(m):
		var q := o + d * (4.0 + i * (6.0 if heavy else 4.5))
		var g := core.ground(q.x, q.z) as float
		q.y = maxf(q.y, g + .8)
		var dl := .03 + i * .05
		fx.later(dl, func() -> void:
			fb(q, d * 6.0, 3.6 if heavy else 2.4, .55, 0, 0.0, 1.4)
			fx.emit(q, Vector3.ZERO, C_OVER * 2.0, 2.6, .12, 0.0, 1)
			for j in range(12):
				fx.emit(q, FxCore.rdir() * randf_range(5, 18), C_OVER * 1.8, .09, .5, 1.5, 3)
			mine += core.blast(q, 5.5 if heavy else 3.8, 16.0 if heavy else 7.0, 16.0, 14.0)
			sfx3("explosion_med" if heavy else "explosion_small", q, -2.0, .04))
	if hits > 0:
		stop_t = .05 if not heavy else .08
		hud.hitmark(1)

func shot_hit(id: int, p: Vector3, d: Vector3, lv: int, mul := 1.0, how := 0) -> void:   # how：0 速射 1 霰射 2 貫穿 4、5 集氣
	var inf: PackedFloat32Array = core.info(id)
	var k := mul
	var mk := 0
	if inf.size() > 0:
		var face := Vector3(inf[8], inf[9], inf[10])
		var c := Vector3(inf[0], inf[1], inf[2])
		var head := c + face * (float([2.0, 1.9, 2.4, 4.6, 7.0][int(inf[3])]) * .40)
		if int(inf[3]) == 2 and lv == 0 and d.dot(face) < -.55:   # 蝕蟲正面甲殼硬：小子彈會彈開，要打側面、集氣或近戰
			k = .3 * mul if how == 0 else mul   # 霰射與貫穿打得穿
			mk = 3 if how == 0 else 0
			for i in range(4):
				fx.emit(p, FxCore.half(-d) * randf_range(6, 15), Color(2.4, 1.9, 1.0), .05, .3, 1.0, 3)
			sfx3("rift_claw", p, -14.0, .08)
		elif int(inf[3]) >= 3 and p.distance_to(head) < inf[6] * .75:   # 大隻的弱點在頭
			k = 2.5 * mul
			mk = 4
			core.part(id, 1, [1.0, 7.0, 16.0][lv] * mul)   # 打頭：毒腺與角會碎
		elif int(inf[3]) >= 3 and p.y > inf[1] + inf[6] * .1:   # 打背部上方：翅膀會斷
			core.part(id, 0, [1.0, 6.0, 14.0][lv] * mul)
	var r: int = core.hit(id, [1.0, 9.0, 26.0][lv] * k, d * [2.5, 14.0, 20.0][lv], [.8, 9.0, 22.0][lv] * k)
	mine += (1.0 if r == 2 else 0.0)
	hud.hitmark(1 if r == 2 else (2 if r == 3 else mk))
	if r == 2:
		sfx("rift_tick", -9.0, .8)
		if mk == 4:   # 打爆弱點：回裝甲、推進與焚燒（R64，逼玩家瞄頭往前衝）
			pl.armor = minf(100.0, pl.armor + 10.0)
			pl.fuel = 1.0
			pl.burn = minf(1.0, pl.burn + .06)
	if lv > 0:
		stop_t = maxf(stop_t, [0.0, .03, .06][lv])
	_shot_fx(p, d, how, r, mk)
	for i in range([3, 14, 26][lv]):
		fx.emit(p, FxCore.half(-d) * randf_range(3, 12), C_TEAL * 1.7 if i % 2 else Color(.5, .02, .05), [.05, .08, .1][lv], .35, 2.0, 3 if i % 2 else 0)
	sfx3("rift_hit", p, -6.0, .04)
	if lv == 2:
		_burst(p)
func _shot_fx(p: Vector3, d: Vector3, how: int, r: int, mk: int) -> void:   # 三種模式打中要一眼分得出來（R95）
	var bl := Color(.34, .011, .018)
	if mk == 3:   # 彈開：火花往回噴、沒有血
		fx.hit(p, -d, 0, .34, .06, Color(1.0, .85, .5))
		return
	match how:
		0:   # 速射：小而脆的亮點，密集
			fx.hit(p, -d, 0, .30 if r != 2 else .5, .06, C_TEAL)
			fx.puff(p, -d * 3.0 + FxCore.rdir() * 2.0, bl, .05, .4, .8, 0.0, 1)
		1:   # 霰射：殼片炸開、整片往後掀
			fx.hit(p, d, 0, .5, .08, Color(.5, 1.0, .9))
			for i in range(3):
				fx.emit(p, FxCore.half(-d) * randf_range(5, 13), Color(.16, .11, .10), randf_range(.05, .11), randf_range(.4, .8), .8, 3)
			fx.puff(p, d * randf_range(5, 10) + Vector3(0, 2, 0), bl, .11, .6, .8, 0.0, 1)
			if r == 2:
				stop_t = maxf(stop_t, .022)
				burst(p, d, .5)
		2:   # 貫穿：進去一個洞、背後噴出一道
			fx.hit(p, d, 1, .62, .12, C_TEAL)
			for i in range(9):
				fx.puff(p + d * 1.0, FxCore.cone(d, 13.0) * randf_range(7, 20), bl, randf_range(.06, .15), randf_range(.4, .8), .7, 0.0, 1)
			fx.beam(p - d * 1.5, p + d * 7.0, C_TEAL * 1.2, .03, .22)
			stop_t = maxf(stop_t, .030)
			pl.shake = maxf(pl.shake, .16)
		_:
			fx.hit(p, d, 1 if how == 4 else 2, 1.0 if how == 4 else 1.7, .14 if how == 4 else .22, C_TEAL)
			burst(p, d, .8 if how == 4 else 1.4)
	if r == 2:
		sfx3("hit_shell", p, -6.0, .05)
func shot_wall(p: Vector3, d: Vector3, lv: int) -> void:
	for i in range([4, 12, 20][lv]):
		fx.emit(p - d * .1, FxCore.half(-d) * randf_range(2, 9), Color(.13, .06, .05) if i % 2 else C_TEAL * 1.3, [.12, .3, .5][lv], .5, 2.0)
	brk.blast(p, [.35, .8, 1.8][lv], [3.0, 16.0, 30.0][lv])
	if lv == 2:
		_burst(p)
func _burst(p: Vector3) -> void:
	mission.hurt_nest(p, 4.5, 55.0)
	fb(p, Vector3.UP, 4.2, .6, 0, 0.0, 1.3)
	fx.emit(p, Vector3.ZERO, C_TEAL * 2.0, .8, .4, 0.0, 2, 9.0)
	mine += core.blast(p, 5.5, 8.0, 15.0, 9.0)
	sfx3("explosion_small", p, 1.0, .05)
	pl.shake = maxf(pl.shake, .3)

func punch(o: Vector3, d: Vector3, r: float, dmg := 6.0) -> int:
	var n := 0
	brk.blast(o + d * 1.5, 1.0, dmg * 2.0)
	mission.hurt_nest(o + d * r * .6, r * .5, 22.0)
	for id in core.near_ids(o, r + 2.6, 24):
		var i: PackedFloat32Array = core.info(id)
		var to := Vector3(i[0], i[1], i[2]) - pl.eye()
		if i[4] == 5 or to.length() > r + 2.2 + i[6] or to.normalized().dot(d) < .25:
			continue
		var k: int = core.hit(id, dmg, (d + Vector3(0, .45, 0)) * 21.0, 8.0)
		if k == 2:
			mine += 1.0
			pl.dash_n = minf(3.0, pl.dash_n + .5)   # 擊殺回充：可以一路連打
			pl.fuel = minf(1.0, pl.fuel + .12)
			pl.hp = minf(100.0, pl.hp + 1.5)
		hud.hitmark(1 if k == 2 else (2 if k == 3 else 0))
		n += 1
	return n

func near_any(p: Vector3, r: float) -> bool:
	return core.near_ids(p, r, 1).size() > 0
func lunge_target(r: float) -> int:   # 準心附近、距離越近越優先
	var best := -1
	var bs := 1e9
	var e := pl.eye()
	var d := pl.aim()
	for id in core.near_ids(e, r, 60):
		var i: PackedFloat32Array = core.info(id)
		var to := Vector3(i[0], i[1], i[2]) - e
		var l := to.length()
		var c := to.dot(d) / maxf(l, .01)
		if c < (.55 if l < 9 else .86) or i[4] == 5:
			continue
		var s := l * .5 + (1.0 - c) * 170.0
		if s < bs and core.march(e, to / maxf(l, .01), l) > l - 2.5:
			bs = s
			best = id
	return best
func near_front(r: float) -> Vector3:
	var id := lunge_target(r)
	if id < 0:
		return Vector3.ZERO
	var i: PackedFloat32Array = core.info(id)
	return Vector3(i[0], i[1], i[2])
func duel_target() -> int:
	if pl.over > 0 or duel.on:
		return -1
	var best := -1
	var bs := DUEL_R
	for id in stag:
		var i: PackedFloat32Array = core.info(id)
		if i.is_empty():
			continue
		var to := Vector3(i[0], i[1], i[2]) - pl.eye()
		if to.length() < bs and to.normalized().dot(pl.aim()) > .4:
			bs = to.length()
			best = id
	return best
func duel_begin(id: int) -> void:
	pl.charge = 0.0
	parry_id = -1
	qte.on = false
	hud.clean = true
	duel.start(id)
	if not duel.on:
		hud.clean = false
func on_chain(n: int, kind: int) -> void:   # 連段每打倒一隻：回血、回燃料、量表，越長越多
	mine += 1.0
	var k := 1.0 + minf(n, 20) * .06
	var heal := (3.5 if kind < 3 else 22.0) * k
	pl.armor = minf(100.0, pl.armor + maxf(0.0, pl.hp + heal - 100.0) + (1.5 if kind < 3 else 18.0) * k)   # 貼身處決＝護甲來源；滿血後溢出也轉成護甲
	pl.hp = minf(100.0, pl.hp + heal)
	pl.burn = minf(1.0, pl.burn + (.035 if kind < 3 else .30) * k)
	pl.dash_n = 3.0
	pl.fuel = 1.0
	hud.hitmark(1)
	mission.hurt_nest(duel.P, 13.0, 16.0)   # 在蟲巢邊連段也會傷到卵巢
	if n in [8, 18, 30]:
		vox.say("chain")
	if n % 10 == 0:   # 每十隻：震開周圍，氣勢也換口氣
		big_boom(duel.P + Vector3(0, 1, 0), 12.0)
func duel_end(win: bool, kind: int) -> void:
	hud.clean = false
	hud.bars = 0.0
	hud.white = .35
	parry_cd = 4.0
	core.blast(pl.pos, 9.0, 3.0, 24.0, 4.0)
	pl.shake = .8
	mission.on_duel(win, kind)

func _parry() -> void:   # 真蟄蟲撲上來的瞬間：按對就反擊
	parry_cd -= get_process_delta_time()
	hud.white = maxf(0.0, hud.white - get_process_delta_time() * 1.6) if not mission.cine else hud.white
	if parry_id < 0:
		return
	if qte.state == 1:
		return
	var i: PackedFloat32Array = core.info(parry_id)
	if qte.state == 2 and i.size() > 0:
		var p := Vector3(i[0], i[1], i[2])
		var d := (p - pl.eye()).normalized()
		core.hit(parry_id, 6.0, d * 16.0, 99.0)
		pl.yaw = atan2(-d.x, -d.z)
		pl.melee_t = 0.0
		pl.melee_hit = true
		pl.shake = .7
		stop_t = .1
		fb(pl.eye() + d * 2.4, d * 5.0, 3.0, .5, 0, 0.0, 1.5)
		for k in range(40):
			fx.emit(pl.eye() + d * 1.6, FxCore.cone(d, 45.0) * randf_range(6, 22), C_FLAME * 1.8, .09, .5, 1.5, 3)
		sfx("m_heavy")
	parry_id = -1
	parry_cd = lerpf(9.0, 5.5, diff)

func _venom(dt: float) -> void:
	var i := 0
	while i < venom.size():
		var v: Array = venom[i]
		v[1] = (v[1] as Vector3) + Vector3(0, -3.0, 0) * dt
		v[0] = (v[0] as Vector3) + (v[1] as Vector3) * dt
		v[2] = float(v[2]) - dt
		var p: Vector3 = v[0]
		fx.emit(p, FxCore.rdir() * .6, Color(1.5, .10, .22), .42, .22, 1.0)
		fx.emit(p, Vector3.ZERO, Color(3, .8, .6), .2, .05)
		var hit := p.distance_to(pl.eye() - Vector3(0, .5, 0)) < 1.25
		if hit:
			pl.hurt(11.0 if world.forest else 8.8, p)
		if hit or p.y < core.ground(p.x, p.z) or float(v[2]) <= 0:
			for k in range(12):
				fx.emit(p, FxCore.rdir() * 6.0, Color(1.2, .06, .15), .16, .4, 2.0)
			core.army_blast(p, 2.5, 22.0)
			venom.remove_at(i)
		else:
			i += 1

func restart() -> void:
	get_tree().reload_current_scene()
func player_down() -> void:
	if hud.dead:
		return
	hud.dead = true
	qte.on = false
	parry_id = -1
	sfx("rift_down")
	mission.on_down()
func note(k: String, d := 6.0) -> void:
	hud.note_s = RiftText.t("h_" + k, lang)
	hud.note_t = time + d - 6.0

# ───────────── 輸入 ─────────────
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and can_act():
		pl.look((e as InputEventMouseMotion).relative)
	elif e is InputEventMouseButton and e.pressed and not paused and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventMouseButton and e.pressed and can_act() and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		pl.set_mode(pl.mode + (1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1))
	elif e is InputEventKey:
		var k := e as InputEventKey
		var c := k.physical_keycode if k.physical_keycode != 0 else k.keycode
		if c == KEY_ESCAPE and k.pressed and not k.echo:
			pause(not paused)
			return
		if paused or k.echo:
			return
		var nm := OS.get_keycode_string(c)
		if not k.pressed:
			qte.release(nm)
			if c == KEYS["code"]:
				mission.code_open(false)
			return
		if c == KEY_F4:   # 不用 F8：那是 Godot 編輯器的「停止執行」
			bench.toggle()
			return
		if c == KEY_F3:
			hud.perf = not hud.perf
			return
		if c == KEYS["code"]:
			mission.code_open(true)
			return
		if c >= KEY_1 and c <= KEY_3 and not duel.on:
			pl.set_mode(c - KEY_1)
			return
		if duel.on and duel.rider != null:
			if c == KEYS["jump"]:
				duel.rider_skip()
			return
		if duel.on and c == KEYS["jump"]:   # 連段中按跳躍鍵：打完這隻就收招
			duel.leave = true
			sfx("rift_tick", -4.0)
			return
		if qte.press(nm):
			return
		if mission.code(nm):
			return
		if mission.cine or mission.done:
			mission.key(nm)
			return
		if can_act():
			for a in ["dash", "melee", "slam"]:
				if c == KEYS[a]:
					pl.press(a)

func pause(on: bool) -> void:
	paused = on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	for p in pool2 + pool3:
		p.stream_paused = on
	mission.audio_pause(on)
	if menu != null:
		menu.queue_free()
		menu = null
	if not on:
		return
	var cl := CanvasLayer.new()
	cl.layer = 9
	add_child(cl)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, .62)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	cl.add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.add_theme_constant_override("separation", 16)
	bg.add_child(v)
	var l := Label.new()
	l.text = RiftText.t("p_title", lang)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", hud.fn)
	l.add_theme_font_size_override("font_size", 40)
	v.add_child(l)
	for q in [["p_sens", "mouse_sens", .2, 3.0], ["p_music", "music", 0.0, 1.5], ["p_sfx", "sfx", 0.0, 1.5], ["p_voice", "voice", 0.0, 1.5]]:
		var h := HBoxContainer.new()
		v.add_child(h)
		var lb := Label.new()
		lb.text = RiftText.t(q[0], lang)
		lb.custom_minimum_size = Vector2(130, 0)
		lb.add_theme_font_override("font", hud.fn)
		lb.add_theme_font_size_override("font_size", 19)
		h.add_child(lb)
		var sl := HSlider.new()
		sl.min_value = q[2]
		sl.max_value = q[3]
		sl.step = .05
		sl.value = float(opt[q[1]])
		sl.custom_minimum_size = Vector2(230, 30)
		sl.value_changed.connect(func(x: float) -> void: _set_opt(q[1], x))
		h.add_child(sl)
	for q in [["p_resume", func() -> void: pause(false)], ["p_bench", func() -> void: pause(false); bench.toggle()], ["p_retry", func() -> void: pause(false); mission.on_down()], ["p_quit", _quit]]:
		var b := Button.new()
		b.text = RiftText.t(q[0], lang)
		b.custom_minimum_size = Vector2(340, 54)
		b.add_theme_font_override("font", hud.fn)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(q[1])
		v.add_child(b)
	menu = bg
	menu.tree_exited.connect(cl.queue_free)

func _set_opt(k: String, x: float) -> void:
	opt[k] = x
	var b := AudioServer.get_bus_index({"music": "Music", "sfx": "SFX", "voice": "Voice"}.get(k, ""))
	if b >= 0:
		AudioServer.set_bus_volume_db(b, linear_to_db(maxf(.0001, x)))
	var cf := ConfigFile.new()
	cf.load("user://settings.cfg")
	cf.set_value("g", k, x)
	cf.save("user://settings.cfg")
func _quit() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://menu.tscn")

# ───────────── 自動試玩（測試用）：往目標跑、射擊、格鬥、QTE 自動按 ─────────────
var _at := 0.0
func _auto(dt: float) -> void:
	_at += dt
	god = not "--rift-mortal" in OS.get_cmdline_user_args()
	if "--rift-human" in OS.get_cmdline_user_args():
		qte.human = .45
	else:
		qte.auto = .5
	if duel.on and duel.chain >= 12:
		duel.leave = true
	if mission.cine or duel.on:
		pl.cast = {"fire": false, "charge": false, "run": false, "jump": false, "move": Vector2.ZERO}
		return
	var far := Vector2(goal.x - pl.pos.x, goal.z - pl.pos.z).length()
	var id := lunge_target(60.0) if far < 12.0 or fmod(_at, 20.0) > 13.0 else -1   # 一段時間趕路、一段時間打
	var to := goal - pl.pos
	if mission is RiftField:
		(mission as RiftField).bot(dt)
	if id >= 0:
		var i: PackedFloat32Array = core.info(id)
		to = Vector3(i[0], i[1], i[2]) - pl.eye()
	pl.yaw = lerp_angle(pl.yaw, atan2(-to.x, -to.z), minf(1.0, dt * 8.0))
	pl.pitch = lerpf(pl.pitch, clampf(atan2(to.y, Vector2(to.x, to.z).length()), -.6, .8) if id >= 0 else 0.0, minf(1.0, dt * 8.0))
	pl.cast = {"fire": fmod(_at, 6.0) < 3.0, "charge": fmod(_at, 6.0) > 4.2, "run": id < 0, "jump": fmod(_at, 9.0) > 8.2, "move": Vector2(sin(_at * .8) * .5, 1.0 if id < 0 or to.length() > 12 else -.3)}
	if fmod(_at, .55) < dt and not (mission is RiftField and (mission as RiftField).cur >= 0 and int((mission as RiftField).obj[(mission as RiftField).cur]["kind"]) >= 2) and (qte.human < 0.0 or fmod(_at, 16.0) > 9.0):
		pl.press("melee")
	if fmod(_at, 3.1) < dt:
		pl.press("dash")
	pl.press("slam")
