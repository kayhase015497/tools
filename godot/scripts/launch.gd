class_name Launch
extends RefCounted
## 從黑塔空間站彈射出擊、返航降落（Build 53，移植自網頁 sw-launch.js、sw-dock.js）。
## 戰機姿態一律存在「軌道座標」，每一步再換成世界座標：空間站會移動、轉向，軌道跟著走。軌道內玩家不在 allies 名單裡，AI 不會攻擊。
## 出擊：boot → lift → doors → ready → shoot →（離軌）；降落：arrest → turn → down → parked → 推油門再出擊。

const T := {"boot": 4.0, "lift": 5.0, "doors": 4.0, "ready": 5.0, "spool": 1.6, "shoot": 3.0}
const ACC := 2.0 * 300.0 / 9.0   # 300 m／3 s → 66.7 m/s²（6.8 G），離軌 200 m/s
const STR := {
	"en": {"boot": "SYSTEMS ONLINE", "lift": "LIFT TO LAUNCH RAIL", "doors": "BLAST DOORS OPENING", "ready": "PUSH THROTTLE TO LAUNCH [W]", "spool": "CATAPULT CHARGING", "shoot": "LAUNCH", "skip": "[Space] skip   [V] camera", "req": "LANDING REQUESTED · FOLLOW THE GATES  [L] AUTO-DOCK", "auto": "AUTO-DOCK ENGAGED  [L] CANCEL", "cancel": "LANDING CANCELLED", "arrest": "ARRESTED", "turn": "TURNTABLE", "down": "LOWERING TO BAY", "parked": "REFITTING", "again": "[W] LAUNCH AGAIN   [F] LEAVE SEAT", "lane": "LANDING LANE", "hint": "[L] LAND AND REFIT"},
	"zh": {"boot": "系統啟動", "lift": "升往發射軌道", "doors": "氣密門開啟", "ready": "推油門確認發射 [W]", "spool": "彈射器充能", "shoot": "出擊", "skip": "[Space] 跳過　[V] 視角", "req": "已要求降落・沿著光框飛入　[L] 自動降落", "auto": "自動降落中　[L] 取消", "cancel": "已取消降落", "arrest": "攔截成功", "turn": "轉盤掉頭", "down": "降至整備區", "parked": "整補中", "again": "[W] 再次出擊　[F] 離開座位", "lane": "進場航道", "hint": "[L] 降落整補"},
	"ja": {"boot": "システム起動", "lift": "発進レールへ上昇", "doors": "気密扉オープン", "ready": "スロットルを押して発進 [W]", "spool": "カタパルト充電中", "shoot": "発進", "skip": "[Space] スキップ　[V] 視点", "req": "着艦要請・光の枠に沿って進入　[L] 自動着艦", "auto": "自動着艦中　[L] 解除", "cancel": "着艦を中止", "arrest": "拘束完了", "turn": "ターンテーブル", "down": "整備区画へ降下", "parked": "整備中", "again": "[W] 再出撃　[F] 席を立つ", "lane": "進入レーン", "hint": "[L] 着艦して補給"},
	"ko": {"boot": "시스템 가동", "lift": "발사 레일로 상승", "doors": "기밀문 개방", "ready": "스로틀을 밀어 발진 [W]", "spool": "사출기 충전 중", "shoot": "발진", "skip": "[Space] 건너뛰기   [V] 시점", "req": "착함 요청 · 빛의 틀을 따라 진입  [L] 자동 착함", "auto": "자동 착함 중  [L] 취소", "cancel": "착함 취소", "arrest": "포획 완료", "turn": "턴테이블", "down": "정비 구역으로 하강", "parked": "정비 중", "again": "[W] 재출격   [F] 자리에서 일어나기", "lane": "진입 항로", "hint": "[L] 착함 및 정비"},
}
const RADIO := {
	"lift": ["HSS CONTROL", "Rail 01 is yours. Lifting you up.", "一號軌道歸你，正在送你上去。", "1番レールを使え。上げるぞ。", "1번 레일을 쓰게. 올려 보내지."],
	"ready": ["HSS CONTROL", "Doors open, lane is clear. Push the throttle when ready.", "閘門開啟，航道淨空。準備好就推油門。", "扉オープン、進路クリア。準備できたらスロットルを。", "문 개방, 항로 확보. 준비되면 스로틀을 밀어라."],
	"out": ["HSS CONTROL", "Good launch. Good hunting.", "順利離艦，祝你狩獵愉快。", "発進成功。健闘を祈る。", "발진 성공. 무운을 빈다."],
	"dock": ["HSS CONTROL", "Hook caught. Welcome back.", "攔截成功，歡迎回來。", "着艦確認。おかえり。", "착함 확인. 돌아온 걸 환영하네."],
	"parked": ["DECK CREW", "Refit under way. Missiles and hull, coming up.", "開始整補，飛彈和船體馬上好。", "整備開始。ミサイルと船体、すぐ終わる。", "정비 시작. 미사일과 선체 금방 끝난다."],
	"drone": ["RESUPPLY DRONE", "Hold steady. Loading missiles.", "請保持穩定，正在裝填飛彈。", "姿勢を保て。ミサイル装填中。", "자세 유지. 미사일 장전 중."],
}
var battle
var cab: Cabin
var hg: Hangar
var on := false
var st := ""
var t := 0.0
var full := false
var x := 0.0
var y := 0.0
var z := 0.0
var v := 0.0
var home_ = null
var charge := 0.0
var count := 0
var O := Vector3.ZERO
var Q := Basis.IDENTITY
var kicked := false
var lit := -400.0
var door := 0.0
var wave := -400.0
var yaw := 0.0
var ext := false
var armed := false
var ax := 0.0
var ay := 0.0
var za := 0.0
var cam_near := Transform3D.IDENTITY   # 外部視角的相機（近身座標）
var me := {}
var amb: AudioStreamPlayer
# 降落
var req := false
var auto := false
var rel := Vector3.ZERO
var lane_v := Vector3.ZERO
var _o0 := Vector3.ZERO
var _q0 := Basis.IDENTITY
var _hold := 0
var gates: Node3D
var g_mat: ShaderMaterial
var f_mat: ShaderMaterial
var gk := 0.0
var _cue: Array = []
var _ex := Vector3(12, 4, 12)

func _init(b) -> void:
	battle = b
	cab = b.cabin

func S(k: String) -> String:
	return (STR.get(battle.lang, STR["en"]) as Dictionary)[k]
func sm(a: float) -> float:
	return smoothstep(0.0, 1.0, clampf(a, 0.0, 1.0))
func play(nm: String, vol := 1.0) -> void:
	battle.sfx_play(nm, null, linear_to_db(maxf(vol, 0.01)))
func radio(k: String) -> void:
	var r: Array = RADIO[k]
	battle.radio_push(r[0], r[1 + maxi(["en", "zh", "ja", "ko"].find(battle.lang), 0)])
	battle.vox_control(k)
func cue(at: float, fn: Callable) -> void:
	_cue.append([at, fn])

func home():
	for s in battle.allies:
		if s.kind == "hss" and not s.dead:
			return s
	return null
func land_home():
	return home() if battle.doom == 0 and battle.result == "" and not (battle.game_mode == "script" and battle.gt > float(battle.data["T"]["FLASH"]) - 45.0) else null
func allowed() -> bool:
	return int(battle.opt.get("launch", 0)) != 2 and land_home() != null and not battle.big_step

func rail_frame(s) -> void:
	var f: Dictionary = battle.fleets["hss"]
	Q = battle.basis_of(s)
	var g: Vector3 = f["guide"] if f["guide"] != null else f["center"]
	O = s.pos + Q * ((g - (f["center"] as Vector3)) * float(f["sc"]) * s.k) + Q.y * 6.0

func _hangar() -> void:
	if hg == null:
		hg = Hangar.new()
		hg.setup(cab)
		amb = AudioStreamPlayer.new()
		var a := (load("res://assets/sfx/hangar_amb.mp3") as AudioStreamMP3).duplicate() as AudioStreamMP3
		a.loop = true
		amb.stream = a
		amb.bus = "SFX"
		cab.add_child(amb)
	hg.park()

## 開始出擊。full＝完整版（首次）；短版直接從軌道上充能
func begin(full_: bool, kind := "") -> bool:
	var h = land_home()
	if h == null:
		return false
	_hangar()
	if kind == "":
		kind = "fgt" if randf() < 0.5 else "ifgt"
	var s = battle.mk_ship(kind, h.pos)
	battle.allies.erase(s)
	battle._seize(s)
	battle.pl["orig"] = null
	battle.pl["thr"] = 0.0
	battle.pl["vel"] = Vector3.ZERO
	battle.fov_k = 0.0
	on = true
	full = full_
	home_ = h
	x = 0.0
	yaw = 0.0
	v = 0.0
	charge = 0.0
	kicked = false
	wave = -400.0
	ext = false
	count += 1
	if full:
		y = Hangar.BAY_Y
		z = Hangar.Z0
		lit = -400.0
		door = 0.0
	else:
		y = 0.0
		z = -Hangar.LEN
		lit = -200.0
		door = 1.0
	_enter()
	cab.pov.reset()
	pose()
	cab.pov.last_v = battle.pl["vel"]
	cab.pov.last_ship = s
	state("boot" if full else "ready")
	battle.ui.set_veil(Color.BLACK, 1.0, 0.0)
	battle.fxc.later(0.05, func(): battle.ui.set_veil(Color.BLACK, 0.0, 1.4 if full else 0.5))
	return true

func _enter() -> void:
	battle.cam_mode = 1
	home_.hidden = true
	hg.visible = true
	amb.play()
	cab.env.background_energy_multiplier = 0.25
	cab.env.volumetric_fog_enabled = cab.preset < 2
	cab.env.volumetric_fog_density = 0.011
	cab.env.volumetric_fog_albedo = Color(0.85, 0.92, 1.0)
	cab.env.volumetric_fog_length = 110.0
	cab.env.volumetric_fog_anisotropy = 0.35
	cab.env.volumetric_fog_ambient_inject = 0.0
	cab.env.ssr_enabled = cab.preset == 0
	cab.env.ssr_max_steps = 48
	for c in hg.cones:
		c.visible = cab.preset >= 2
	cab.dust_on = false

func _leave() -> void:
	on = false
	if home_ != null:
		home_.hidden = false
	hg.visible = false
	amb.stop()
	_cue.clear()
	ext = false
	cab.root.visible = true
	for k in me:
		me[k].visible = false
	cab.env.background_energy_multiplier = 1.0
	cab.env.ambient_light_energy = 0.20
	cab.env.volumetric_fog_enabled = false
	cab.env.ssr_enabled = false
	cab.sun_k = 1.0
	cab.power = 1.0
	cab.dust_on = true
	cab.mfd.launch = {}
	cab.pov.ext_a = Vector3.ZERO
	cab.pov.rumble = 0.0

func state(s: String) -> void:
	st = s
	t = 0.0
	_cue.clear()
	var hd := cab.hands
	match s:
		"boot":
			hd.acts.clear()
			hd.act("restR")
			hd.act("restL")
			play("harness", .7)
			cue(.55, func(): hd.act("flip"))
			cue(1.15, func():
				play("switch", .8)
				play("boot", .8))
		"lift":
			play("lift", .8)
			radio("lift")
			for q in [.1, 1.5, 2.9]:
				cue(q, func(): play("klaxon", .45))
			cue(.05, func(): steam2(-6, 4))
		"doors":
			play("blastdoor", .9)
			cue(.1, func():
				for q in [1.0, -1.0]:
					steam(Vector3(q * 6, 2, -286), 10))
			for i in range(7):
				cue(1.0 + i * .3, func(): play("switch", .5))
			cue(2.9, func():
				play("clamp", .9)
				cab.pov.kick(Vector3(0, .05, -.5), Vector3(.3, 0, 0))
				battle.cam_shake = .4
				sparks(26))
		"ready":
			if full:
				radio("ready")
		"shoot":
			play("catapult")
			sparks(60)
			battle.cam_shake = .9
			cab.pov.kick(Vector3(0, 0, -.9), Vector3(-.5, 0, 0))
		"arrest":
			radio("dock")
			play("dock")
			cue(1.5, func(): play("lift", .6))
		"turn":
			play("lift", .6)
			play("blastdoor", .6)
		"down":
			play("lift", .8)
			for q in [.1, 1.5]:
				cue(q, func(): play("klaxon", .4))
		"parked":
			radio("parked")
			play("tool", .6)

## 軌道座標 → 近身座標
func near(p: Vector3) -> Vector3:
	var a := cab.anchor()
	var c := cos(yaw)
	var s := sin(yaw)
	var dx := p.x - x
	var dz := p.z - z
	return Vector3(dx * c - dz * s - a.x, p.y - y - a.y, dx * s + dz * c - a.z)
func steam(p: Vector3, n: int) -> void:
	var q := near(p)
	for i in range(n):
		cab.nfx.emit(q + Vector3(randf_range(-.5, .5), randf_range(-1, 1), 0), Vector3(randf_range(-1.6, 1.6), randf_range(-.4, 1.6), randf_range(-2.4, .6)), Color(.10, .115, .13), randf_range(1.4, 2.6), randf_range(1.4, 2.6), .9, 0, 1.6)
	play("steam", .6)
func steam2(dy: float, n: int) -> void:
	for s in [1.0, -1.0]:
		steam(Vector3(s * 9, y + dy + 2, z + s * 6), n)
func sparks(n: int) -> void:   # 滑車與導軌磨出的火花：從機腹兩側往後噴
	var a := cab.anchor()
	for i in range(n):
		var s := 1.0 if randf() < .5 else -1.0
		cab.nfx.emit(Vector3(s * 2.6 - a.x, -4.0 - a.y, randf_range(-2, 7) - a.z), Vector3(s * randf_range(1, 9), randf_range(1, 9), -absf(v) * randf_range(.55, .95) + randf_range(-3, 3)), Color(randf_range(1.6, 2.8), randf_range(1.1, 1.9), randf_range(.5, 1.6)), randf_range(.03, .08), randf_range(.25, .7), .6, 3)

func pose() -> void:
	rail_frame(home_)
	var P: Dictionary = battle.pl
	var s = P["ship"]
	s.q = Quaternion((Q * Basis(Vector3.UP, yaw)).orthonormalized())
	s.pos = O + Q * Vector3(x, y, z)
	s.vel = Q * Vector3(0, 0, v) + home_.vel
	P["vel"] = s.vel
	P["w"] = Vector3.ZERO

## 結束：正式進入飛行。skip＝直接放到離軌的位置與速度
func release(skip: bool) -> void:
	if not on:
		return
	battle.walk.end()
	var P: Dictionary = battle.pl
	var s = P["ship"]
	if skip:
		x = 0.0
		y = 0.0
		yaw = 0.0
		z = 12.0
		v = ACC * T["shoot"]
		if home_ != null:
			pose()
	_leave()
	if not skip:
		play("railout")
		radio("out")
		battle.cam_shake = .8
		for i in range(26):
			battle.fxc.emit(s.pos + Vector3(randf_range(-14, 14), randf_range(-8, 8), randf_range(-14, 14)), Q.z * randf_range(40, 170), Color(.10, .13, .16), randf_range(10, 26), randf_range(1, 2.2), 1.2, 0, 1.6)
	if home_ != null and not home_.dead and (full or not skip):   # 兩架僚機從兩側航道同時離艦
		for q in [-29.0, 29.0]:
			rail_fighter(home_, q, -30.0, "fgt" if randf() < .5 else "ifgt")
	battle.allies.append(s)
	if P["orig"] == null or P["orig"].dead:
		P["orig"] = s
		s.is_orig = true
	P["thr"] = 1.0
	if skip:
		cab.pov.reset()
		cab.pov.last_v = P["vel"]
	else:
		cab.pov.kick(Vector3(0, 0, .9), Vector3(.35, 0, 0))
	battle.ui.set_veil(Color.BLACK, 0.0, 0.2)

## AI 戰機從艦首航道飛出
func rail_fighter(h, x_: float, z_: float, kind: String) -> void:
	rail_frame(h)
	var f = battle.mk_fighter(kind, O + Q * Vector3(x_, 0, z_))
	f.h = h.h
	f.p = h.p
	f.vel = Q.z * 200.0
	f.spd = 200.0
	f.mode = 1
	f.mt = 3.0
	f.bpos = f.pos + Q.z * 1500.0

func step(dt: float) -> void:
	var P: Dictionary = battle.pl
	if not battle.walking():
		battle.mouse_dx = 0.0
		battle.mouse_dy = 0.0
	if home_ == null or home_.dead or battle.result != "" or battle.doom > 0:
		release(true)
		return
	t += dt
	for i in range(_cue.size() - 1, -1, -1):
		if t >= float(_cue[i][0]):
			var fn: Callable = _cue[i][1]
			_cue.remove_at(i)
			fn.call()
	amb.volume_db = linear_to_db(0.12 if st == "shoot" else 0.5)
	if not st in ["arrest", "turn", "down", "parked"]:
		P["shield"] = P["shield_max"]
		P["hull"] = P["hull_max"]
	battle.cam_shake *= exp(-dt * 5.0)
	if dock_step(dt):
		return
	match st:
		"boot":
			if t > T["boot"]:
				state("lift")
		"lift":
			var u := clampf(t / (T["lift"] - 0.8), 0.0, 1.0)
			y = Hangar.BAY_Y * (1.0 - sm(u))
			cab.pov.rumble = 0.35 if u < 1.0 else 0.0
			if u >= 1.0 and not kicked:
				kicked = true
				cab.pov.kick(Vector3(0, -0.55, 0.12), Vector3(0.5, 0, 0.1))
				battle.cam_shake = 0.5
				play("clamp")
				sparks(18)
				steam2(-5, 5)
			if t > T["lift"]:
				state("doors")
		"doors":
			door = sm(t / 2.6)
			lit = lerpf(-300.0, 20.0, clampf((t - 1.0) / 2.6, 0.0, 1.0))
			z = lerpf(Hangar.Z0, -Hangar.LEN, sm((t - 0.6) / 3.0))
			if t > T["doors"]:
				state("ready")
		"ready":   # 等玩家推油門；短版自動
			lit = maxf(lit, lerpf(-200.0, 20.0, clampf(t / 0.6, 0.0, 1.0)))
			var go: bool = not full or battle._k(KEY_W) or battle._k(KEY_SHIFT) or battle._mb(MOUSE_BUTTON_LEFT) or t > T["ready"] or charge > 0.0
			if go:
				if charge <= 0.0:
					play("charge", .9)
				charge = minf(1.0, charge + dt / (T["spool"] if full else 0.8))
				P["thr"] = charge
				cab.pov.rumble = charge * 0.9
				wave = -300.0 + fmod(t * 420.0, 340.0)
				if charge >= 1.0:
					state("shoot")
		"shoot":
			v += ACC * dt
			z += v * dt
			cab.pov.ext_a.z = 190.0 * minf(1.0, t * 5.0)
			cab.pov.rumble = 1.2
			battle.cam_shake = maxf(battle.cam_shake, 0.22 + 0.2 * clampf(t / 3.0, 0.0, 1.0))
			wave = z + 30.0
			if randf() < dt * 40.0:
				sparks(7)
	pose()
	if st == "shoot" and z >= 0.0:
		release(false)

# ───────────── 降落 ─────────────
func toggle_land() -> void:
	if land_home() == null or on or battle.pl["dead"] or battle.dying():
		return
	if not req:
		req = true
		auto = false
		battle.note(S("req"))
	elif not auto:
		auto = true
		battle.note(S("auto"))
	else:
		req = false
		auto = false
		battle.note(S("cancel"))
	battle.sfx_play("lock_acquired" if req else "lock_tick", null, -4.0)

## 由 _step_player 呼叫；回傳 true 代表這一步已進入攔截
func land_step(dt: float) -> bool:
	var h = land_home() if req else null
	if h == null:
		req = false
		auto = false
		_hold = 0
		return false
	var P: Dictionary = battle.pl
	var s = P["ship"]
	rail_frame(h)
	var inv := Q.inverse()
	rel = inv * (s.pos - O)
	var l := rel
	# 空間站轉向時整條航道會橫掃：算出「航道上這一點」的世界速度當前饋
	var now_p := O + Q * l
	lane_v = lane_v.lerp(((now_p - (_o0 + _q0 * l)) / maxf(dt, 0.001)).limit_length(90.0), minf(1.0, dt * 6.0)) if _hold > 0 else Vector3.ZERO
	_hold = 1
	_o0 = O
	_q0 = Q
	if auto:
		var lat := Vector2(l.x, l.y).length()
		var axis := l.z > -40.0 and lat < 45.0 + maxf(0.0, l.z) * .30
		var goal := Vector3(0, 0, 1050)
		if axis:
			goal = Vector3(l.x * .6, l.y * .6, l.z - 400.0)
		elif l.z < 420.0 and lat < 420.0:
			goal = Vector3((-1.0 if l.x < 0.0 else 1.0) * 760.0, l.y * .4 + 160.0, maxf(l.z + 200.0, 300.0))
		var to: Vector3 = (O + Q * goal - s.pos).normalized()
		var f: Vector3 = s.q * Vector3.BACK
		var ang := f.angle_to(to)
		if ang > 1e-4:
			var c := f.cross(to)
			if c.length_squared() < 1e-8:
				c = Vector3.UP
			s.q = (Quaternion(c.normalized(), minf(ang, dt * (.7 if l.z < 500.0 and axis else 1.1))) * s.q).normalized()
		if axis:
			var up: Vector3 = s.q.inverse() * Q.y
			P["w"].z += clampf(atan2(up.x, up.y) * -1.6, -1.0, 1.0) * dt * 5.0
			var sp := 150.0 if l.z > 600.0 else 105.0
			var w := clampf((lat - 12.0) / 40.0, 0.0, 1.0) * clampf(1.0 - l.z / 420.0, 0.0, 1.0)
			P["vel"] = (P["vel"] as Vector3).lerp(Q * Vector3(clampf(-l.x * 1.0, -85.0, 85.0), clampf(-l.y * 1.0, -85.0, 85.0), -sp * (1.0 - w)) + lane_v, minf(1.0, dt * 3.2))
		P["thr"] += ((.35 if ang > .6 else (.56 if axis and l.z < 700.0 else 1.0)) - P["thr"]) * minf(1.0, dt * 1.6)
		battle.mouse_dx = 0.0
		battle.mouse_dy = 0.0
	if l.z < 34.0 and l.z > -70.0 and absf(l.x) < 16.0 and absf(l.y) < 10.5:
		var vl: Vector3 = inv * (P["vel"] as Vector3)
		if vl.z < -20.0 and (inv * (s.q * Vector3.BACK)).z < -.75:
			_dock(h, l, -vl.z)
			return true
	return false

func _dock(h, l: Vector3, sp: float) -> void:
	_hangar()
	var P: Dictionary = battle.pl
	var s = P["ship"]
	battle.allies.erase(s)
	s.is_orig = false
	P["orig"] = null
	P["boost"] = false
	P["target"] = null
	req = false
	auto = false
	on = true
	full = true
	home_ = h
	x = l.x
	y = l.y
	z = minf(l.z, 0.0)
	v = -minf(260.0, sp)
	charge = 0.0
	kicked = false
	wave = -400.0
	lit = 20.0
	door = 1.0
	yaw = PI
	ax = l.x
	ay = l.y
	za = 0.0
	armed = false
	_enter()
	battle.ui.flash_veil(Color("9fe8ff"), .9, .55)
	battle.cam_shake = 1.1
	cab.pov.kick(Vector3(0, -.1, .9), Vector3(.5, 0, 0))
	pose()
	state("arrest")
	sparks(70)

func dock_step(dt: float) -> bool:
	var P: Dictionary = battle.pl
	match st:
		"arrest":
			if t < 1.5:
				v = minf(v + dt * maxf(60.0, -v * 2.1), -8.0)
				z += v * dt
				cab.pov.ext_a.z = -210.0 * clampf(-v / 90.0, 0.0, 1.0)
				battle.cam_shake = maxf(battle.cam_shake, .35)
				if randf() < dt * 40.0:
					sparks(8)
				za = z
			else:
				cab.pov.ext_a.z = 0.0
				var u := clampf((t - 1.5) / 3.8, 0.0, 1.0)
				z = lerpf(za, Hangar.Z0, sm(u))
				cab.pov.rumble = .3 * (1.0 - u)
				v = -60.0 * sin(u * PI)
			var k := sm(t / 1.2)
			x = ax * (1.0 - k)
			y = ay * (1.0 - k)
			P["thr"] = maxf(0.0, P["thr"] - dt)
			wave = z - 25.0
			if t > 5.4:
				v = 0.0
				state("turn")
		"turn":
			yaw = PI * (1.0 + sm(t / 2.6))
			door = 1.0 - sm((t - .3) / 2.0)
			lit = lerpf(20.0, -400.0, clampf((t - 1.0) / 2.0, 0.0, 1.0))
			if t > 2.9:
				yaw = 0.0
				state("down")
		"down":
			var u := clampf(t / 4.0, 0.0, 1.0)
			y = Hangar.BAY_Y * sm(u)
			cab.pov.rumble = .3 if u < 1.0 else 0.0
			if u >= 1.0 and not kicked:
				kicked = true
				cab.pov.kick(Vector3(0, -.4, 0), Vector3(.3, 0, 0))
				battle.cam_shake = .35
				play("clamp", .9)
				steam2(-5, 5)
			if t > 4.5:
				state("parked")
		"parked":
			var k := clampf(t / 3.0, 0.0, 1.0)
			P["hull"] = maxf(P["hull"], P["hull_max"] * k)
			P["shield"] = maxf(P["shield"], P["shield_max"] * k)
			P["missiles"] = maxi(P["missiles"], int(8.0 * k))
			P["energy"] = 100.0
			P["heat"] = 100.0
			if k >= 1.0 and charge == 0.0:
				charge = -1.0
				P["need_supply"] = false
				P["supply_tgt"] = null
				battle.sfx_play("lock_acquired", null, -4.0)
			if randf() < dt * (5.0 if k < 1.0 else .4):
				cab.sparks(Vector3(randf_range(-3, 3), randf_range(-2.5, -1), randf_range(1.5, 6)), 9, 1.4)
				if k < 1.0:
					play("tool", .5)
			var push: bool = battle._k(KEY_W) or battle._k(KEY_SHIFT)
			if battle.walking():
				battle.walk.step(dt)
				armed = false
			elif not push:
				armed = true
			elif armed and t > 1.0:   # 要先放開再推，避免坐下時誤觸
				relaunch()
		_:
			return false
	pose()
	return true

func relaunch() -> void:
	full = true
	charge = 0.0
	kicked = false
	lit = -400.0
	door = 0.0
	wave = -400.0
	yaw = 0.0
	y = Hangar.BAY_Y
	z = Hangar.Z0
	x = 0.0
	v = 0.0
	state("lift")

# ───────────── 每幀畫面 ─────────────
func view(dt: float) -> void:   # 由 battle._update_cam 在 cabin.update 之前呼叫
	_gates(dt)
	if not on:
		return
	var low := y < -.01 or st == "boot" or st == "lift"
	hg.position = near(Vector3.ZERO)
	hg.rotation.y = -yaw
	RenderingServer.global_shader_parameter_set("hg_root", Vector4(hg.position.x, hg.position.y, hg.position.z, 0))
	hg.set_state(lit, wave, door, y if low else 0.0, sm((y + 24.0) / 14.0) if low else 1.0, clampf(0.25 + t * 0.3, 0.0, 1.0) if st == "boot" else 1.0, 1.0 if st in ["lift", "down", "turn"] or (st == "arrest" and t < 2.5) or (st == "doors" and t < 2.8) else 0.0, yaw)
	hg.animate(dt)
	hg.bay.visible = low
	hg.rail.visible = y > -16.0
	var cr: Node3D = hg.N["Carriage"]
	cr.position.z = z
	cr.visible = not low
	cr.rotation.y = yaw
	var on_rail := y > -4.0
	for i in range(2):   # 依位置在前後燈架之間循環
		var gz := (floorf(z / 20.0) + i) * 20.0
		var L: SpotLight3D = hg.sweep[i]
		L.position = Vector3(0, y + (12.0 if on_rail else 8.0), gz)
		L.light_energy = (5.5 if on_rail else 2.5) * (1.0 if lit > gz or not on_rail else 0.03) * (1.0 - minf(1.0, absf(gz - z) / 26.0))
	var boot := clampf(t / 3.0, 0.08, 1.0) if st == "boot" else 1.0
	cab.power = 1.0 if st != "boot" or t > 3.0 else (0.0 if t < 0.8 else (1.0 if sin(t * 40.0) > 0.0 else 0.25) * clampf((t - 0.6) / 2.0, 0.0, 1.0))
	cab.sun_k = clampf((z + 60.0) / 60.0, 0.0, 1.0)
	cab.env.ambient_light_energy = lerpf(0.11 * boot, 0.20, cab.sun_k)
	cab.mfd.launch = {"st": {"boot": "BOOT", "lift": "LIFT", "doors": "DOORS", "ready": "CHARGE" if charge > 0.0 else "READY", "shoot": "LAUNCH", "arrest": "ARREST", "turn": "TURN", "down": "LOWER", "parked": "REFIT"}[st], "charge": 1.0 + z / 300.0 if st == "shoot" else maxf(charge, 0.0), "v": absf(v)}
	_engines(dt)
	if ext:
		_ext_cam(dt)
	var outs: bool = battle.walk.outside()
	cab.root.visible = not outs and (not ext or battle.walking())
	_me(outs or (ext and not battle.walking()))

func _me(v_: bool) -> void:
	for k in me:
		me[k].visible = false
	if not v_:
		return
	var k: String = battle.pl["ship"].kind
	if not me.has(k):
		me[k] = cab.ship_node(k)
		cab.vp.add_child(me[k])
	me[k].position = -cab.anchor()
	me[k].visible = true

func _ext_cam(dt: float) -> void:
	var a := cab.anchor()
	var look := -a
	var g: Vector3
	match st:
		"boot": g = Vector3(13.0 - t * .8, 2.5, 13.0 - t * .6)
		"lift": g = Vector3(10.0 - t, 4.5 - t * .5, 14)
		"doors": g = Vector3(-9.0 + t * 1.6, 4.5, -17)
		"ready": g = Vector3(-3.2, 2.0, -15.0 + maxf(charge, 0.0) * 2.0)
		"arrest", "turn", "down", "parked": g = Vector3(11, 4.0, 12)
		_: g = Vector3(-3.2 + t * 1.2, 1.6 + t * .3, -13.0 - minf(16.0, t * t * 2.2))
	_ex = _ex.lerp(g, 1.0 - exp(-dt * (5.0 if st == "shoot" else 1.8)))
	look.z += 9.0 if st == "shoot" else (5.0 if st == "ready" else 0.0)
	var sh: float = battle.cam_shake * cab.pov.shake_k * .25
	var p := _ex + Vector3(Pov.noise(cab.pov.t * 31.0, 1), Pov.noise(cab.pov.t * 37.0, 2), 0) * sh
	cam_near = Transform3D(Basis.IDENTITY, p).looking_at(look, Vector3.UP)

func _engines(dt: float) -> void:   # 近身場景裡的引擎光
	if dt <= 0.0 or not (ext or battle.walk.outside()):
		return
	var kd: String = battle.pl["ship"].kind
	var f: Dictionary = battle.fleets[kd]
	var a := cab.anchor()
	var k := 1.0 if st == "shoot" else maxf(charge, 0.0) * .8 + (0.0 if st == "boot" else .12)
	var c := (Color(.95, .38, .12) if kd == "ifgt" else Color(.18, .55, 1.05)) * k
	for e in f["engines"]:
		var p: Vector3 = ((e as Vector3) - (f["center"] as Vector3)) * float(f["sc"]) - a
		cab.nfx.emit(p, Vector3.ZERO, c, .9 + k * .8, .06)
		if randf() < dt * 60.0:
			cab.nfx.emit(p, Vector3(randf_range(-.4, .4), randf_range(-.4, .4), -randf_range(18, 40) * k), c * .6, randf_range(.5, 1.0) * (.4 + k), .22)

func _gates(dt: float) -> void:   # 進場航道：八個發光框＋力場門（畫在戰場裡）
	var h = land_home() if req and not on else null
	gk += ((1.0 if h != null else 0.0) - gk) * minf(1.0, dt * 3.0)
	if gates == null:
		if h == null:
			return
		gates = Node3D.new()
		battle.add_child(gates)
		g_mat = ShaderMaterial.new()
		g_mat.shader = load("res://shaders/gate.gdshader")
		f_mat = ShaderMaterial.new()
		f_mat.shader = load("res://shaders/field.gdshader")
		var bm := BoxMesh.new()
		bm.material = g_mat
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = bm
		mm.instance_count = 96
		var i := 0
		for g in range(8):
			var gz := 110.0 + g * 118.0
			var w := 25.0 + g * 1.9
			var hh := 15.0 + g * 1.3
			for q in [[1, 1], [-1, 1], [1, -1], [-1, -1]]:
				for b in [[Vector3(q[0] * (w - 4), q[1] * hh, gz), Vector3(8, .7, .7)], [Vector3(q[0] * w, q[1] * (hh - 3), gz), Vector3(.7, 6, .7)], [Vector3(q[0] * w, q[1] * hh, gz + 9), Vector3(.35, .35, 17)]]:
					mm.set_instance_transform(i, Transform3D(Basis.from_scale(b[1]), b[0]))
					mm.set_instance_custom_data(i, Color(b[0].z, 0, 0, 0))
					i += 1
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gates.add_child(mi)
		var pm := QuadMesh.new()
		pm.size = Vector2(34, 22)
		pm.material = f_mat
		var fm := MeshInstance3D.new()
		fm.mesh = pm
		fm.position.z = 26
		fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gates.add_child(fm)
	gates.visible = gk > .01
	if gates.visible:
		var s = h if h != null else home()
		if s != null:
			rail_frame(s)
			gates.global_transform = Transform3D(Q, O)
		g_mat.set_shader_parameter("k", gk)
		g_mat.set_shader_parameter("ok", 1.0 if auto else 0.0)
		f_mat.set_shader_parameter("k", gk)

func draw_hud(hud: Control) -> void:
	var c := hud.size * 0.5
	var y_ := hud.size.y * 0.24
	var key := "spool" if st == "ready" and charge > 0.0 else st
	var done := st == "parked" and t > 3.0
	var tx := S("again") if done else S(key)
	var col := Color(1, 0.85, 0.54, 0.65 + 0.35 * sin(t * 6.0)) if (st == "ready" and charge == 0.0) or done else Color("bfeaff")
	var bar := charge > 0.0 or st == "shoot"
	hud.draw_rect(Rect2(c.x - 230, y_ - 20, 460, 66 if st == "shoot" else (44 if bar else 30)), Color(0.016, 0.03, 0.06, 0.62))
	hud._txt(Vector2(0, y_), tx, 18, col, HORIZONTAL_ALIGNMENT_CENTER, hud.size.x)
	if bar:
		var p := clampf(1.0 + z / 300.0, 0.0, 1.0) if st == "shoot" else charge
		hud.draw_rect(Rect2(c.x - 110, y_ + 12, 220, 5), Color(0.56, 0.9, 1, 0.18))
		hud.draw_rect(Rect2(c.x - 110, y_ + 12, 220 * p, 5), Color("ffd98a") if st == "shoot" else Color("8fe6ff"))
		if st == "shoot":
			hud._txt(Vector2(0, y_ + 38), "%d m/s" % int(v), 18, col, HORIZONTAL_ALIGNMENT_CENTER, hud.size.x)
	if not st in ["arrest", "turn", "down", "parked"]:
		hud._txt(Vector2(0, hud.size.y - 24), S("skip"), 13, Color(0.78, 0.86, 0.94, 0.6), HORIZONTAL_ALIGNMENT_CENTER, hud.size.x)

func draw_land(hud: Control) -> void:   # 飛行中：進場引導
	if req:
		hud._txt(Vector2(0, hud.size.y * 0.20), "%s   %s   Δ %d m" % [S("lane"), preload("res://scripts/mfd.gd").fmt_d(rel.length()), int(Vector2(rel.x, rel.y).length())], 17, Color("7dffb0") if auto else Color("8fe6ff"), HORIZONTAL_ALIGNMENT_CENTER, hud.size.x)
		var p = hud._project(O + Q * Vector3(0, 0, 60))
		if p != null:
			hud.draw_arc(p, 16, 0, TAU, 32, Color("7dffb0") if auto else Color("8fe6ff"), 2.0, true)
	else:
		var h = land_home()
		if h != null and battle.pl["ship"].pos.distance_to(h.pos) < 2600.0:
			hud._txt(Vector2(0, hud.size.y * 0.84), S("hint"), 14, Color(0.56, 0.9, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER, hud.size.x)
