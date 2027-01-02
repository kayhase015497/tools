class_name RiftMission
extends RefCounted
## 任務導演：空降 → 推進三段 → 母蟲現身 → 起爆器 → 限制解除 → 升空決戰 → 星球碎裂
enum { DROP, PUSH1, PUSH2, PUSH3, KING, CROSS, HAND, COVER, SIGNAL, LIMIT, BURN, FINAL, END }
var g: RiftGame
var ph := -1
var t := 0.0
var cine := true
var done := false
var front := Vector3(0, 0, 740)
var skill := 1.0
var dmg_k := 1.0              # 玩家受到的傷害倍率（難度）
var base := 0.0                  # 本段開始時的擊殺數
var need := 1
var alive := 0
var spawn_t := 0.0
var said := {}
var cam: Camera3D
var rig: Node3D
var a1: RiftSam
var a2: RiftSam
var spike: MeshInstance3D
var holo: MeshInstance3D
var visor: RiftSam
var beam_t := 6.0
var beam_ph := 0
var beam_a := Vector3.ZERO
var beam_b := Vector3.ZERO
var end: RiftEnd
var bgm: AudioStreamPlayer
var amb: AudioStreamPlayer
var qn := 0
var spot := Vector3.ZERO
var fly := 0.0
var elite_t := 0.0
var f0 := 740.0                # 本段開始時的戰線
var drop_t := 0.0
var fall_t := 0.0
const FRONT := {PUSH1: 520.0, PUSH2: 225.0, PUSH3: -70.0, CROSS: -330.0, COVER: -360.0, BURN: -330.0}
const CHECK := {DROP: DROP, PUSH1: PUSH1, PUSH2: PUSH2, PUSH3: PUSH3, KING: CROSS, CROSS: CROSS, HAND: COVER, COVER: COVER, SIGNAL: SIGNAL, LIMIT: BURN, BURN: BURN, FINAL: FINAL}

func setup(game) -> void:
	g = game
	rig = Node3D.new()
	g.add_child(rig)
	cam = Camera3D.new()
	cam.far = 3000
	cam.near = .08
	rig.add_child(cam)
	bgm = AudioStreamPlayer.new()
	bgm.bus = "Music"
	g.add_child(bgm)
	amb = AudioStreamPlayer.new()
	amb.bus = "SFX"
	g.add_child(amb)
	_loop(amb, "rift_amb", -8.0)
	enter(DROP)

func _loop(p: AudioStreamPlayer, n: String, db: float) -> void:
	var f := "res://assets/sfx/%s.mp3" % n
	if not ResourceLoader.exists(f):
		return
	var s: AudioStream = (load(f) as AudioStream).duplicate()
	if s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = true
	p.stream = s
	p.volume_db = db
	p.play()
# 平原戰才有的功能，這裡是空的
func hurt_nest(_p: Vector3, _r: float, _d: float) -> void:
	pass
func code(_k: String) -> bool:
	return false
func code_open(_on: bool) -> void:
	pass
func slow_() -> bool:
	return false
func cut_chain() -> bool:
	match ph:
		PUSH1, PUSH2, PUSH3:
			return g.boss_id < 0 and g.mine - base >= need
		COVER:
			return t > 42.0
	return false
func audio_pause(on: bool) -> void:
	bgm.stream_paused = on
	amb.stream_paused = on

func jump(p: int) -> void:
	_clear_cine()
	g.hud.fade = 0.0
	var z0: float = {PUSH1: 760.0, PUSH2: 545.0, PUSH3: 250.0, KING: -70.0, CROSS: -80.0, HAND: -290.0, COVER: -300.0, BURN: -290.0}.get(p, 200.0)
	g.pl.pos = Vector3(_cx(z0), 0, z0)
	g.pl.pos.y = g.core.ground(g.pl.pos.x, z0)
	f0 = z0
	front.z = z0
	if g.core.army_alive() == 0 and p < SIGNAL:
		_army(110 if p < CROSS else 46, z0 + 8.0, false)
	if p >= CROSS:
		g.world.king.visible = true
		g.world.king_y = 0.0
	enter(p)

func say(k: String, who := "", d := 4.2) -> void:
	if not said.has(k):
		said[k] = 1
		g.hud.say(k, who, d)
		g.sfx("rift_radio", -8.0)

func _army(n: int, z: float, drop: bool) -> void:
	for i in range(n):
		var s := (i / float(maxi(1, n - 1)) - .5) * 220.0
		var x: float = _cx(z) + s * _wd(z) / 2.6 + randf_range(-2, 2)
		var zz := z + randf_range(-10, 26)
		var y: float = g.core.ground(x, zz)
		g.core.army_add(Vector3(x, y + (randf_range(150, 620) if drop else 0.0), zz), s, drop)
static func _cx(z: float) -> float:   # 戰場中線（平原段回到 0）
	return (34.0 * sin(z / 150.0) + 14.0 * sin(z / 57.0 + 1.0)) * (1.0 - smoothstep(150.0, 330.0, z))
static func _wd(z: float) -> float:   # 寬度倍率：裂谷 1、平原 2.6
	return 1.0 + 1.6 * smoothstep(170.0, 270.0, z)

func enter(p: int) -> void:
	ph = p
	t = 0.0
	base = g.mine
	g.goal_k = -1.0
	g.boss_id = -1
	cine = p in [DROP, KING, HAND, SIGNAL, LIMIT, FINAL, END]
	g.hud.clean = cine
	g.hud.bars = 1.0 if cine and p != DROP else 0.0
	f0 = front.z
	if FRONT.has(p):
		front = Vector3(_cx(FRONT[p]), 0, FRONT[p])
		g.goal = front
	g.diff = clampf(p / 9.0, 0, 1)
	g.core.set_aggr([.8, .8, 1.0, 1.15, 1.0, 1.15, 1, 1.2, 1, 1, 1.5, 1, 1][p])
	match p:
		DROP:
			g.hud.fade = 1.0
			g.pl.pos = Vector3(2, 1240, 790)
			g.hud.objective("ob_drop")
			_army(112, 752.0, true)
		PUSH1:
			_loop(bgm, "bgm", -9.0)
			g.hud.objective("ob_push")
			g.note("move", 7.0)
			need = 150
			alive = 165
		PUSH2:
			say("l_push2", "SQUAD 04")
			g.hud.objective("ob_push")
			g.note("melee", 8.0)
			need = 185
			alive = 200
		PUSH3:
			say("l_push3", "SQUAD 01")
			g.hud.objective("ob_push")
			need = 205
			alive = 180
			elite_t = 7.0
		KING:
			g.world.king.visible = true
			g.world.king_y = -330.0
			cam.make_current()
			say("l_king1", "SQUAD 01", 3.0)
			var n0: int = g.core.army_alive()   # 部隊站到鏡頭前，抬頭看著山脊升起來
			spot = _flat(int(clampf(g.pl.pos.z - 60, -240, 20)), int(clampf(g.pl.pos.z + 60, -180, 80)), g.pl.pos.z)
			var kz := spot.z - 6.0
			g.core.army_clear()
			g.core.clear()
			for i in range(maxi(n0, 40)):
				var ax := _cx(kz) + randf_range(-46, 46)
				var az := kz - randf_range(4, 70)
				if absf(ax - spot.x) < 2.4 and az > kz - 12.0 or g.world.lava(ax, az):
					continue
				g.core.army_add(Vector3(ax, g.core.ground(ax, az), az), ax - _cx(kz), false)
			front = Vector3(_cx(kz - 60), 0, kz - 60)
		CROSS:
			g.world.king_y = 0.0
			g.hud.objective("ob_king")
			alive = 120
			beam_t = 2.0
			beam_ph = 0
			if g.core.army_alive() < 34:
				_army(34 - g.core.army_alive(), g.pl.pos.z + 12.0, false)
		HAND:
			_hand_begin()
		COVER:
			g.hud.objective("ob_cover")
			alive = 165
			beam_t = 5.0
			beam_ph = 0
			_ally_fly()
		SIGNAL:
			_signal_begin()
		LIMIT:
			_limit_begin()
		BURN:
			if g.pl.over <= 0:
				g.pl.enter_final()
			g.pl.hp = 100.0
			g.world.king_y = -20.0
			g.hud.objective("ob_limit")
			g.note("final", 9.0)
			need = 430
			alive = 250
			beam_t = 7.0
			beam_ph = 0
			_loop(bgm, "bgm", -5.0)
		FINAL:
			_final_begin()
		END:
			done = true
			_clear_cine()
			g.core.clear()
			g.core.army_clear()
			bgm.volume_db = -14.0
			end = RiftEnd.new()
			g.add_child(end)
			end.setup(g)

func _clear_cine() -> void:
	cine = false
	g.hud.clean = false
	g.hud.bars = 0.0
	for n in [a1, a2, spike, holo, visor]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	a1 = null
	a2 = null
	spike = null
	holo = null
	visor = null
	g.pl.cam.make_current()

func key(k: String) -> void:   # 演出中的按鍵
	if done and end != null and end.t > 24.0:
		g._quit()
	elif k == "Space" and cine and ph in [DROP, KING, HAND] and t > .8:
		_skip()
func _skip() -> void:
	match ph:
		DROP:
			g.pl.pos.y = g.core.ground(g.pl.pos.x, g.pl.pos.z)
			_landed()
		KING:
			_clear_cine()
			enter(CROSS)
		HAND:
			_clear_cine()
			enter(COVER)

func on_down() -> void:   # 裝甲失效 → 兩秒後從本段開頭重來
	var p: int = CHECK.get(ph, ph)
	var prog: float = maxf(0.0, g.mine - base) * .85   # 保留八成五的進度
	var kf := f0
	if g.boss_id >= 0:
		said.erase("el%d" % ph)
	g.hud.dead = true
	g.fx.later(1.7, func() -> void:
		g.hud.dead = false
		g.pl.hp = 100.0
		g.pl.lunge = -1
		g.pl.vel = Vector3.ZERO
		g.qte.on = false
		var z: float = {PUSH1: 750.0, PUSH2: 540.0, PUSH3: 245.0, CROSS: -80.0, COVER: -300.0, BURN: -290.0}.get(p, 200.0)
		g.pl.pos = Vector3(_cx(z), 0, z)
		g.pl.pos.y = g.core.ground(g.pl.pos.x, z)
		g.pl.yaw = 0.0
		g.core.clear()
		g.venom.clear()
		_clear_cine()
		enter(p)
		if p == ph and FRONT.has(p):
			base = g.mine - prog
			f0 = kf)

func on_duel(win: bool, kind: int) -> void:
	if win and kind == 4 and ph == PUSH3:
		g.boss_id = -1

# ───────────── 蟲潮 ─────────────
func _spawn(dt: float) -> void:
	spawn_t -= dt
	if spawn_t > 0:
		return
	spawn_t = .22
	var n: int = g.core.count()
	if n * 3 >= alive:   # R96：蟲量縮到三分之一（使用者指定）
		return
	var P: Vector3 = g.pl.pos
	var c := randi_range(2, 4)
	var fz: float = minf(P.z, front.z + 60.0)
	var z := clampf(fz - randf_range(45, 120), -455, 800)
	if (ph >= CROSS or z > 230.0) and randf() < .3:
		z = clampf(P.z + randf_range(-60, 60), -440, 800)
	var x := _cx(z) + randf_range(-46, 46) * _wd(z)
	if absf(z - P.z) < 34.0 and absf(x - P.x) < 34.0:
		return
	var r := randf()
	var big := .05 + g.diff * .07
	for i in range(c):
		var k := 0 if r < .44 else (2 if r < .72 else 1)
		if r > 1.0 - big and i == 0:
			k = 3
		elif r > 1.0 - big:
			k = 0
		var q := Vector3(x + randf_range(-9, 9), 0, z + randf_range(-9, 9))
		var fly_ := k in [1, 3]
		q.y = g.core.ground(q.x, q.z) + (randf_range(24, 60) if fly_ else .6)
		g.core.spawn(k, q, Vector3(0, -2 if fly_ else 7, 12))
		if not fly_ and q.distance_to(P) < 140.0:   # 從地裡鑽出來
			for j in range(3):
				g.fx.emit(q, Vector3(randf_range(-3, 3), randf_range(4, 10), randf_range(-3, 3)), Color(.11, .05, .04), 1.4, 1.2, 1.2, 0, 2.0)

func _far_war(dt: float) -> void:   # 遠處的炮火、爆炸與曳光（整片戰場都在打）
	if randf() < dt * 1.7:
		var z: float = g.pl.pos.z - randf_range(90, 330)
		var x := _cx(z) + randf_range(-100, 100) * _wd(z)
		var p := Vector3(x, g.core.ground(x, z) + randf_range(0, 26) * (1.0 if randf() < .5 else 0.0), z)
		g.boom(p, randf_range(5, 11), -8.0)
	if randf() < dt * 5.0:
		var z2: float = g.pl.pos.z - randf_range(40, 260)
		var a := Vector3(_cx(z2) + randf_range(-70, 70) * _wd(z2), 0, z2)
		a.y = g.core.ground(a.x, z2) + 1.5
		var b := a + Vector3(randf_range(-60, 60), randf_range(20, 90), randf_range(-140, -20))
		for i in range(4):
			g.fx.beam(a, b, Color(2.2, .8, .25), .07, .5, 9.0, i * .09, 2.0)

# ───────────── 母蟲光束：先沿路徑冒藍光預告，再掃過去 ─────────────
func _king_beam(dt: float) -> void:
	var W: RiftWorld = g.world
	beam_t -= dt
	match beam_ph:
		0:
			W.king_charge = maxf(0.0, W.king_charge - dt * 1.5)
			W.king_jaw = maxf(0.0, W.king_jaw - dt)
			if beam_t <= 0:
				beam_ph = 1
				beam_t = 2.3
				var P: Vector3 = g.pl.pos
				var s := 1.0 if randf() < .5 else -1.0
				beam_a = P + Vector3(-58 * s, 0, randf_range(-26, -6))
				beam_b = P + Vector3(58 * s, 0, randf_range(0, 18)) + g.pl.vel * .4
				g.sfx("king_charge", 0.0)
		1:
			var k := 1.0 - beam_t / 2.3
			W.king_charge = k * k
			W.king_jaw = k
			for i in range(3):
				var q := beam_a.lerp(beam_b, randf())
				q.y = g.core.ground(q.x, q.z) + .2
				g.fx.emit(q, Vector3(0, randf_range(2, 9), 0), Color(.1, .75, 1.6) * (.6 + k), .28, .6, .5)
				var m := W.king_pt(Vector3(0, -.05, .5))
				var o := FxCore.rdir() * randf_range(40, 130)
				g.fx.emit(m + o, -o * 1.4, Color(.2, 1.0, 2.2), randf_range(2, 6), .7, 0.0, 1)
			if beam_t <= 0:
				beam_ph = 2
				beam_t = 1.9
				g.sfx("king_roar", 2.0)
		2:
			var k := 1.0 - beam_t / 1.9
			var q := beam_a.lerp(beam_b, k)
			q.y = g.core.ground(q.x, q.z)
			_beam_to(q)
			g.core.army_blast(q, 9.0, 130.0)
			g.core.blast(q, 7.0, 30.0, 20.0, 30.0)
			var d := Vector2(q.x - g.pl.pos.x, q.z - g.pl.pos.z).length()
			if d < 5.5 and g.pl.pos.y < q.y + 9.0:
				g.pl.hurt(dt * 160.0, q)
			if beam_t <= 0:
				beam_ph = 0
				beam_t = randf_range(5.0, 8.5)
func _beam_to(q: Vector3) -> void:
	var m: Vector3 = g.world.king_pt(Vector3(0, -.05, .5))
	g.fx.beam(m, q, Color(.35, 1.5, 3.2), 3.2, .07)
	g.fx.beam(m, q, Color(.10, .35, 1.4), 9.0, .10)
	g.fx.emit(q, Vector3.ZERO, Color(1.4, 2.6, 4.0), 9.0, .08, 0.0, 1)
	if randf() < .55:
		g.fb(q + FxCore.rdir() * 3.0, Vector3.UP * 9.0, randf_range(4, 8), .8, 0, 0.0, 1.3)
	for i in range(6):
		g.fx.emit(q, FxCore.half(Vector3.UP) * randf_range(8, 34), Color(.4, 1.4, 2.6) if i % 2 else Color(2.2, .7, .15), .16, .9, .8, 3)
	g.sfx3("explosion_med", q, 0.0, .11, 30.0)
	g.pl.shake = maxf(g.pl.shake, .35)

# ───────────── 每幀 ─────────────
func step(dt: float, rdt: float) -> void:
	t += rdt if cine else dt
	if g.hud.dead:
		return
	if not cine and ph < END:
		_spawn(dt)
		_far_war(dt)
	match ph:
		DROP:
			_drop(rdt)
		PUSH1, PUSH2, PUSH3:
			_push(dt)
		KING:
			_king_rise(rdt)
		CROSS:
			_king_beam(dt)
			if t > 2.0:
				say("l_king3", "SQUAD 01")
			if t > 13.0:
				say("l_king4", "AR-26710")
			var d: float = g.pl.pos.distance_to(Vector3(front.x, g.pl.pos.y, front.z))
			g.goal_k = clampf(1.0 - d / 170.0, 0, 1)
			_collapse(dt, lerpf(62.0, 13.0, clampf(t / 62.0, 0, 1)))
			if t > 36.0:
				say("l_king5", "SQUAD 01")
			if t > 58.0 and d < 60.0 or t > 110.0:
				enter(HAND)
		HAND:
			_hand(rdt)
		COVER:
			_king_beam(dt)
			g.goal_k = clampf(t / 42.0, 0, 1)
			_collapse(dt, lerpf(13.0, 6.0, clampf(t / 42.0, 0, 1)))
			if t > 14.0:
				say("l_cover1", "AR-41195")
			_ally_step(dt)
			if t > 42.0 and not g.duel.on:
				enter(SIGNAL)
		SIGNAL:
			_signal(rdt)
		LIMIT:
			_limit(rdt)
		BURN:
			_king_beam(dt)
			g.pl.hp = maxf(18.0, g.pl.hp - dt * .9)   # 生命一點一點燒掉
			g.goal_k = clampf((g.mine - base) / float(need), 0, 1)
			if t > 6.0:
				say("l_limit2", "AR-26710")
			if g.goal_k >= 1.0 and t > 20.0:
				enter(FINAL)
		FINAL:
			_final(rdt)
		END:
			_end_step(rdt)

func _push(_dt: float) -> void:
	var k := (g.mine - base) / float(need)
	g.goal_k = clampf(k, 0, 1)
	var fz := lerpf(f0, FRONT[ph], clampf(k * 1.15, 0, 1))   # 戰線跟著戰果往前推
	front = Vector3(_cx(fz), 0, fz)
	g.goal = front
	drop_t -= _dt
	if drop_t <= 0.0 and g.core.army_alive() < (92 if ph < PUSH3 else 70):   # 補充兵不斷空降
		drop_t = .7
		var dz := clampf(g.pl.pos.z + randf_range(4, 40), -400, 800)
		var dx := randf_range(-44, 44) * _wd(dz)
		g.core.army_add(Vector3(_cx(dz) + dx, g.core.ground(_cx(dz) + dx, dz) + 260.0, dz), dx, true)
	if ph == PUSH1 and k > .42 and not said.has("dive"):   # 中途事件：次蟄蟲群俯衝
		said["dive"] = 1
		say("l_push1b", "SQUAD 04")
		g.sfx("rift_screech", 2.0)
		for i in range(26):
			var a := g.pl.pos + Vector3(randf_range(-30, 30), randf_range(40, 75), -randf_range(20, 70))
			g.core.spawn(1, a, Vector3(0, -14, 10))
	if ph == PUSH1 and k > .72:
		say("l_push1c", "RIFT COMMAND")
	if ph == PUSH2 and k > .72:
		say("l_push2b", "SQUAD 01")
	if ph == PUSH3 and k > .72 and g.boss_id < 0 and not said.has("el2"):   # 第二隻完整體＋兩隻真蟄蟲護衛
		said["el2"] = 1
		say("l_push3b", "SQUAD 04")
		_elite(4)
		for i in range(2):
			_elite(3)
	if ph == PUSH1:
		if t > 1.0:
			say("l_push1", "SQUAD 01")
		if t > 9.0 and not said.has("hf"):
			said["hf"] = 1
			g.note("fire", 8.0)
		if t > 19.0 and not said.has("hm"):
			said["hm"] = 1
			g.note("melee", 8.0)
	if g.pl.burn >= 1.0 and not said.has("hs"):
		said["hs"] = 1
		g.note("slam", 7.0)
	if ph in [PUSH2, PUSH3] and not said.has("el%d" % ph) and k > .35:   # 完整體真蟄蟲：破防後格鬥處決
		said["el%d" % ph] = 1
		_elite(4)
		say("l_elite", "SQUAD 04")
	if g.boss_id >= 0:
		var i: PackedFloat32Array = g.core.info(g.boss_id)
		if i.is_empty() or i[4] == 9:
			g.boss_id = -1
			g.hud.objective("ob_push")
	if k >= 1.0 and g.boss_id < 0 and not g.duel.on:
		enter(ph + 1)

func _elite(k: int) -> void:   # 從地底炸出來
	var z := clampf(g.pl.pos.z - randf_range(30, 44), -430, 790)
	var p := Vector3(_cx(z) + randf_range(-18, 18), 0, z)
	p.y = g.core.ground(p.x, z) + 1.0
	var id: int = g.core.spawn(k, p, Vector3(0, 9, 6))
	g.big_boom(p, 9.0 if k == 4 else 6.0)
	g.sfx("rift_screech", 3.0, .7 if k == 4 else 1.0)
	if k == 4:
		g.boss_id = id
		g.hud.objective("ob_elite")

func _collapse(dt: float, keep: float) -> void:   # 防線崩潰：隊友一個接一個倒下，編號熄滅
	fall_t -= dt
	var n: int = g.core.army_alive()
	if fall_t > 0.0 or n <= int(keep):
		return
	fall_t = randf_range(.25, .7)
	var P: PackedVector3Array = g.core.army_pos()
	var i := randi() % maxi(1, P.size())
	for k in range(P.size()):
		var q := P[(i + k) % P.size()]
		if q.y > -999.0:
			g.boom(q + Vector3(0, .8, 0), randf_range(3.5, 7.5))
			g.core.army_hurt((i + k) % P.size(), 999.0)
			return

func _drop(dt: float) -> void:
	var P: RiftPlayer = g.pl
	g.hud.fade = clampf(1.0 - (t - 7.6) * 1.4, 0, 1)
	if t > .6:
		say("l_drop1", "RIFT COMMAND", 3.2)
	if t > 3.9:
		say("l_drop2", "SQUAD 04", 3.4)
	if t > 7.6:
		say("l_drop3", "AR-26710", 2.6)
	if t < 7.4:
		return
	var gy: float = g.core.ground(P.pos.x, P.pos.z)
	var h := P.pos.y - gy
	var v := 105.0 if h > 90.0 else maxf(16.0, h * 1.15)
	P.pos.y = maxf(gy, P.pos.y - v * dt)
	P.pos.x = lerpf(P.pos.x, 2.0, dt)
	P.yaw = sin(t * .4) * .10
	P.pitch = lerpf(-1.15, -.06, smoothstep(200.0, 8.0, h))
	P.shake = maxf(P.shake, .30 + .25 * (1.0 if h > 90 else 0.0))
	P.vel = Vector3.ZERO
	P._view(dt, false, 0.0)
	for i in range(5):
		var o := FxCore.rdir() * 2.6
		g.fx.beam(P.eye() + o + Vector3(0, -14, 0), P.eye() + o + Vector3(0, 9, 0), Color(1.3, .5, .3) * .5, .02, .12)
		if h < 90:
			g.fx.emit(P.pos + Vector3(randf_range(-.4, .4), .2, randf_range(-.4, .4)), Vector3(0, -22, 0), C_F * 1.5, .6, .35, 1.0, 4)
	if h > 330.0:   # 穿過濃煙雲層
		for i in range(3):
			g.fx.emit(P.eye() + Vector3(randf_range(-60, 60), -randf_range(90, 170), randf_range(-90, 40)), Vector3.ZERO, Color(.055, .020, .017) * smoothstep(330.0, 600.0, h), randf_range(50, 100), 1.6, 0.0, 0, 1.2)
	if randf() < dt * 16.0:
		g.boom(Vector3(randf_range(-150, 150), gy + randf_range(0, 40), P.pos.z - randf_range(10, 200)), randf_range(4, 9), -6.0)
	if h <= .05:
		_landed()
const C_F := Color(1.0, .34, .07)
func _landed() -> void:
	_clear_cine()
	g.hud.fade = 0.0
	g.pl.vel = Vector3.ZERO
	g.quake(g.pl.pos, 13.0, 30.0, true)
	enter(PUSH1)

func _king_rise(dt: float) -> void:
	var W: RiftWorld = g.world
	W.king_y = lerpf(-330.0, 0.0, smoothstep(.8, 8.2, t))
	W.flock.set_shader_parameter("gather", smoothstep(1.0, 9.0, t))
	W.king_jaw = smoothstep(7.4, 8.4, t) * (1.0 - smoothstep(10.2, 11.0, t))
	W.king_charge = .25 * smoothstep(3.0, 8.0, t)
	var o := spot + Vector3(-t * .12, 1.5 + t * .10, -t * .3)
	o.y = maxf(o.y, g.core.ground(o.x, o.z) + 1.2)
	var sh := .05 + .25 * W.king_jaw
	cam.position = o + Vector3(sin(t * 51), sin(t * 63), 0) * sh * .12
	cam.look_at(RiftWorld.KING_AT + Vector3(0, lerpf(-120.0, -46.0, smoothstep(0, 8, t)), 0))
	cam.fov = lerpf(58.0, 44.0, smoothstep(0, 9, t))
	if t < 8.0 and randf() < dt * 5.0:   # 山脊崩落
		var q := Vector3(randf_range(-120, 130), randf_range(70, 130), -520 + randf_range(-30, 30))
		for i in range(14):
			g.fx.emit(q, Vector3(randf_range(-9, 9), randf_range(-4, 12), randf_range(2, 14)), Color(.10, .04, .035), randf_range(8, 20), 3.0, .5, 0, 3.0)
	if t > 3.6:
		say("l_king2", "SQUAD 04", 4.0)
	if t > 7.6 and not said.has("roar"):
		said["roar"] = 1
		g.sfx("king_roar", 5.0, .85)
		for i in range(3):
			g.fx.emit(W.king_pt(Vector3(0, 0, .5)), Vector3.ZERO, Color(.25, .8, 1.4) * .5, 30, 2.2, 0.0, 2, 260.0, i * .25)
	if t > 11.2:
		_clear_cine()
		enter(CROSS)

# 演出用的站位：在一段範圍裡找最平、不在裂縫裡、沒被石頭擋住的地方
func _flat(z0: int, z1: int, near: float) -> Vector3:
	var c := Vector3.ZERO
	var best := 1e9
	for zz in range(z0, z1 + 1, 5):
		for xx in range(-25, 26, 5):
			var p := Vector3(_cx(zz) + xx, 0, zz)
			var lo := 1e9
			var hi := -1e9
			var dip := 0.0
			for q in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 3), Vector2(2, 1), Vector2(-2, 1), Vector2(0, -2)]:
				var h: float = g.core.ground(p.x + q.x, p.z + q.y)
				lo = minf(lo, h)
				hi = maxf(hi, h)
			var h0: float = g.core.ground(p.x, p.z)
			for q in [Vector2(-8, 0), Vector2(8, 0), Vector2(0, -8), Vector2(0, -16), Vector2(0, 8), Vector2(6, -12), Vector2(-6, -12)]:   # 前方不能有土坡擋鏡頭
				dip = maxf(dip, g.core.ground(p.x + q.x, p.z + q.y) - h0 - 1.0)
			var e: float = hi - lo + dip * 2.0 + (g.core.solid(p, 3.5) as Vector3).distance_to(p) * 5.0 + absf(p.z - near) * .004 + (100.0 if g.world.lava(p.x, p.z) else 0.0)
			if e < best:
				best = e
				c = p
	c.y = g.core.ground(c.x, c.z)
	return c

# 兩具鐵騎面對面：交付起爆器
func _hand_begin() -> void:
	var c := _flat(-345, -250, g.pl.pos.z)
	g.core.blast(c, 34.0, 200.0, 30.0, 99.0)
	a1 = RiftSam.make(g.world)
	a1.terrain = true
	a2 = RiftSam.make(g.world)
	a2.terrain = true
	rig.add_child(a1)
	rig.add_child(a2)
	a1.position = c + Vector3(.85, 0, 0)
	a2.position = c + Vector3(-.85, 0, 0)
	a1.rotation.y = -PI / 2 - .15
	a2.rotation.y = PI / 2 - .1
	a1.set_burnt(.30)
	a1.pose("idle", 0.0)
	a2.pose("idle", 0.0)
	holo = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(.40, .28)
	holo.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(.12, .75, .85, .55)
	m.albedo_texture = _holo_tex()
	holo.material_override = m
	rig.add_child(holo)
	holo.visible = false
	cam.make_current()

static func _holo_tex() -> ImageTexture:   # 起爆器的全息面板
	var im := Image.create(256, 180, false, Image.FORMAT_RGBA8)
	for y in range(180):
		for x in range(256):
			var v := .10
			var d := Vector2(x - 150, y - 80).length()
			for r in [28.0, 46.0, 50.0, 62.0]:
				v += .8 * smoothstep(1.8, .3, absf(d - r)) * (1.0 if r != 62.0 else float(int(atan2(y - 80.0, x - 150.0) * 9.0) % 2 == 0))
			var d2 := Vector2(x - 48, y - 126).length()
			v += .7 * smoothstep(1.8, .3, absf(d2 - 24)) + .7 * smoothstep(1.8, .3, absf(d2 - 14))
			if x < 3 or y < 3 or x > 252 or y > 176:
				v = 1.0
			if x > 14 and x < 78 and y > 18 and y < 84 and y % 9 < 3 and x < 30 + (y * 37) % 48:
				v += .55
			im.set_pixel(x, y, Color(1, 1, 1, clampf(v, 0, 1)))
	return ImageTexture.create_from_image(im)

func _hand(dt: float) -> void:
	a1.step(dt)
	a2.step(dt)
	var c := (a1.position + a2.position) * .5
	if t > .5:
		say("l_det1", "AR-41195", 2.6)
	if t > 1.0 and not said.has("h1"):
		said["h1"] = 1
		a1.pose("give", .55)
	if t > 2.0 and not said.has("h2"):
		said["h2"] = 1
		a2.pose("take", .55)
		holo.visible = true
		g.sfx("rift_radio", 0.0)
	holo.position = c + Vector3(0, 1.36, .02)
	holo.rotation = Vector3(-.35, .25 + sin(t) * .05, .12)
	if t > 3.5:
		say("l_det2", "AR-26710", 2.4)
	if t > 6.2:
		say("l_det3", "AR-41195", 3.0)
	var s := 0 if t < 3.3 else (1 if t < 6.1 else 2)
	match s:
		0:
			cam.position = c + Vector3(.35 - t * .05, 1.35, 3.1)
			cam.look_at(c + Vector3(0, 1.38, 0))
			cam.fov = 40
		1:
			cam.position = c + Vector3(1.25, 1.72, 1.05 - (t - 3.3) * .04)
			cam.look_at(a2.position + Vector3(0, 1.62, 0))
			cam.fov = 38
		2:
			cam.position = c + Vector3(-1.35, 1.55, 1.15 - (t - 6.1) * .04)
			cam.look_at(a1.position + Vector3(0, 1.66, 0))
			cam.fov = 36
	if randf() < dt * 6.0:
		g.boom(c + Vector3(randf_range(-40, 40), randf_range(0, 14), -randf_range(25, 90)), randf_range(4, 9), -10.0)
	if t > 9.4:
		g.pl.pos = a2.position
		g.pl.yaw = 0.0
		g.pl.pitch = .1
		_clear_cine()
		enter(COVER)

func _ally_fly() -> void:
	a1 = RiftSam.make(g.world)
	a1.terrain = true
	rig.add_child(a1)
	a1.pose("fly", 0.0)
	fly = 0.0
func _ally_step(dt: float) -> void:
	if a1 == null:
		return
	fly = clampf(t / 41.0, 0, 1)
	var s: Vector3 = Vector3(_cx(-345) + 1.7, g.core.ground(_cx(-345), -345) + 2, -345)
	var e: Vector3 = g.world.king_pt(Vector3(.05, -.12, .62))
	var p := s.lerp(e, fly * fly * .92) + Vector3(sin(t * 1.7) * 14 * fly, sin(fly * PI) * 40 + sin(t * 2.3) * 7, 0)
	a1.position = p
	a1.look_at(e, Vector3.UP, true)
	a1.step(dt)
	for i in range(4):
		g.fx.emit(p + FxCore.rdir() * .4, Vector3(0, -6, 14) + FxCore.rdir() * 2.0, Color(2.6, .8, .15), .5 + fly * 2.2, .5, 1.0, 4)
	if randf() < dt * 5.0:
		g.boom(p + FxCore.rdir() * (10 + 30 * fly), randf_range(3, 7), -12.0)
	g.goal = p

# 被貫穿、面甲掉落、最後的信號 → 引爆
func _signal_begin() -> void:
	if a1 != null:
		a1.queue_free()
	g.qte.on = false
	a1 = RiftSam.make(g.world)
	a1.terrain = true
	rig.add_child(a1)
	a1.position = Vector3(46, 236, -470)
	a1.rotation = Vector3(0, .8, 0)
	a1.pose("fly", 0.0)
	spike = MeshInstance3D.new()
	spike.mesh = g.world.models["spire"][0]
	var m: ShaderMaterial = g.world.prop_mat(0.0)
	var p: PackedVector3Array = m.get_shader_parameter("pal")
	p[7] = Vector3(.02, .012, .016)
	m.set_shader_parameter("pal", p)
	m.set_shader_parameter("fixed_i", Vector4(0, .2, 0, 0))
	spike.material_override = m
	rig.add_child(spike)
	g.core.clear()
	cam.make_current()
	qn = 0
func _signal(dt: float) -> void:
	if a1 == null:
		return
	a1.step(dt)
	var p := a1.position
	var W: RiftWorld = g.world
	W.king_charge = .3
	if qn == 0:
		cam.position = p + Vector3(3.4 - t * .3, -.9, 4.4)
		cam.look_at(p + Vector3(0, .9, 0))
		cam.fov = 48
		spike.visible = t > .9
		for i in range(4):
			g.fx.emit(p + FxCore.rdir() * .4 + Vector3(0, .8, 0), Vector3(-9, -2, -6), Color(2.4, .7, .1), .5, .4, 1.0, 4)
		var u := clampf((t - .9) / .10, 0, 1)
		var bb: AABB = spike.mesh.get_aabb()   # 母蟲的肢刺：從下方貫穿胸口
		var ax := Vector3(.40, .88, .24).normalized()
		var sx := ax.cross(Vector3.BACK).normalized()
		var len_ := 34.0
		var tip_ := p + Vector3(0, 1.36, 0) + ax * lerpf(-14.0, 1.5, u)
		spike.global_transform = Transform3D(Basis(sx * (1.1 / bb.size.x), ax * (len_ / bb.end.y), sx.cross(ax) * (1.1 / bb.size.z)), tip_ - ax * len_)
		if t > .98:
			qn = 1
			a1.pose("hurt", .06)
			g.sfx("rift_claw", 6.0, .7)
			g.sfx("rift_hurt", 4.0)
			g.stop_t = .2
			for i in range(60):
				g.fx.emit(p + Vector3(0, 1.1, 0), FxCore.cone(Vector3(.4, .9, .2), 50) * randf_range(3, 16), Color(.2, 1.6, .9) if i % 2 else Color(2, .8, .3), .06, 1.0, .8, 3)
			visor = RiftSam.make(W)   # 只留頭的零件當掉落的面甲
			rig.add_child(visor)
			for n in visor.j:
				if n != "root":
					for c in (visor.j[n] as Node3D).get_children():
						if c is MeshInstance3D:
							(c as MeshInstance3D).visible = n == "head"
			visor.visible = false
	elif qn == 1:
		var k := t - 1.0
		cam.position = p + Vector3(2.0 + k * .08, .5, 3.0 - k * .10)
		cam.look_at(p + Vector3(0, 1.1, 0))
		cam.fov = 44
		if t > 2.2:
			say("l_det5", "AR-26710", 3.0)
		if t > 3.0 and not visor.visible:
			visor.visible = true
			(a1.j["head"] as Node3D).visible = false
			g.sfx("glass_crack", 4.0)
		if visor.visible:
			var q := t - 3.0
			visor.position = p + Vector3(.35 * q, -1.2 * q * q, .5 * q)
			visor.rotation = Vector3(q * 1.7, .8 + q * .9, q)
			cam.look_at(p + Vector3(0, 1.1, 0).lerp(visor.position - p + Vector3(0, 1.6, 0), smoothstep(.1, .7, q)))
		if t > 4.8:
			qn = 2
			say("l_det4", "AR-41195", 4.0)
	elif qn == 2:   # 遠景：王蟲前的一點青光
		cam.position = Vector3(_cx(-330), g.core.ground(_cx(-330), -330) + 2.2, -326)
		cam.look_at(Vector3(24, 215, -640))
		cam.fov = 46
		var s := absf(sin(t * 5.0))
		g.fx.emit(p + Vector3(0, 1, 0), Vector3.ZERO, Color(.4, 3.0, 2.4) * s, 16, .10, 0.0, 1)
		g.fx.emit(p + Vector3(0, 1, 0), Vector3.ZERO, Color(.2, 1.6, 1.3), 1.0, .5, 0.0, 2, 60.0)
		if t > 6.6:
			qn = 3
			g.qte.start("tap", 9.0, 1, "signal")
	elif qn == 3:
		var s := absf(sin(t * 7.0))
		g.fx.emit(p + Vector3(0, 1, 0), Vector3.ZERO, Color(.4, 3.0, 2.4) * s, 18, .10, 0.0, 1)
		if g.qte.state >= 2 or not g.qte.on:
			qn = 4
			fly = t
			g.sfx("explosion_big", 8.0, .55)
			g.sfx("rift_slam", 6.0, .6)
			g.hud.white = 1.0
			g.core.army_blast(Vector3(0, 0, -330), 4000.0, 900.0)
			for i in range(46):
				g.fb(p + FxCore.rdir() * randf_range(10, 120), FxCore.rdir() * 14.0, randf_range(30, 75), randf_range(2.0, 4.2), 0, randf() * 1.4, 1.6)
			for i in range(4):
				g.fx.emit(p, Vector3.ZERO, Color(2.6, 1.0, .3), 20, 3.5, 0.0, 2, 160.0 + i * 70, i * .2)
			a1.visible = false
			spike.visible = false
			visor.visible = false
	elif qn == 4:
		var k := t - fly
		g.hud.white = maxf(0.0, 1.0 - k * .45)
		W.king_y = lerpf(0.0, -60.0, smoothstep(.5, 5.0, k))
		W.king_jaw = 1.0 - smoothstep(2, 4, k)
		W.king_charge = maxf(0.0, .6 - k * .1)
		cam.position += Vector3(sin(t * 60), sin(t * 71), 0) * .05 * maxf(0, 1 - k * .4)
		if k > 4.6:
			say("l_after1", "AR-26710", 2.4)
		if k > 7.4:
			say("l_after2", "AR-26710", 4.0)
			bgm.stop()
		if k > 11.5:
			_clear_cine()
			enter(LIMIT)

func _limit_begin() -> void:
	var z := -318.0
	var c := Vector3(_cx(z), 0, z)
	c.y = g.core.ground(c.x, z)
	a1 = RiftSam.make(g.world)
	a1.terrain = true
	rig.add_child(a1)
	a1.position = c
	a1.rotation.y = PI + .25
	a1.set_burnt(.35)
	a1.pose("kneel", 0.0)
	g.pl.pos = c
	g.pl.yaw = 0.0
	g.pl.pitch = .15
	cam.make_current()
	qn = 0
func _limit(dt: float) -> void:
	a1.step(dt)
	var c := a1.position
	var back := t if qn < 2 else fly
	cam.position = c + Vector3(1.2 + back * .06, .9 + back * .05, 3.0 + back * .12) if qn < 2 else c + Vector3(-1.6, .55, -3.4 - (t - fly) * .25)
	cam.look_at(c + Vector3(0, 1.15, 0) + (Vector3(0, 1.2, -4) if qn < 2 else Vector3.ZERO))
	cam.fov = 50
	if qn == 0 and t > 1.6:
		say("l_limit1", "AR-26710", 4.0)
		if t > 4.4:
			qn = 1
			g.qte.start("hold", 1.9, 1, "release")
	elif qn == 1:
		var k: float = g.qte.fill
		a1.set_power(0.0, k * 8.0)
		g.pl.shake = k
		cam.position += Vector3(sin(t * 63), sin(t * 57), 0) * .03 * k
		for i in range(int(8 * k) + 1):
			var o := FxCore.rdir() * randf_range(1, 3)
			g.fx.emit(c + Vector3(0, 1, 0) + o, -o * 1.6, Color(.3, 1.6, 1.0), .07, .5, 0.0, 3)
		if g.qte.state >= 2 or not g.qte.on:
			qn = 2
			fly = t
			a1.set_burnt(0.0)
			a1.final_form(g.world)
			a1.set_power(0.0, 3.0)
			a1.pose("hover", .5)
			g.sfx("rift_slam", 5.0)
			g.sfx("rift_limit", 4.0)
			g.hud.white = .9
			for i in range(5):
				g.fx.emit(c + Vector3(0, .5, 0), Vector3.ZERO, Color(.3, 2.0, 1.2), .8, 1.0, 0.0, 2, 14.0 + i * 9, i * .08)
			for i in range(160):
				var a := randf() * TAU
				g.fx.emit(c + Vector3(cos(a), 0, sin(a)) * randf_range(.5, 3), Vector3(cos(a) * 3, randf_range(6, 26), sin(a) * 3), Color(.4, 1.8, .9) if i % 2 else Color(1.2, 1.8, .3), randf_range(.2, .7), randf_range(.5, 1.6), 1.0, 4)
	else:
		var k := t - fly
		g.hud.white = maxf(0.0, .9 - k * 1.2)
		a1.blow(Vector3(0, .15, -.12))
		a1.position.y = g.core.ground(c.x, c.z) + minf(k * .5, .9)
		for i in range(3):
			g.fx.emit(c + FxCore.rdir() * .8, Vector3(0, 5, 0), Color(.2, 1.2, .8), .22, .7, 1.0, 4)
		if k > 3.4:
			_clear_cine()
			enter(BURN)

# ───────────── 升空決戰：一連串亂數 QTE，雙劍斬開母蟲 ─────────────
var beats := ["tap", "tap", "chain", "tap", "chain", "tap", "hold"]
var hitk := 0.0
func _final_begin() -> void:
	g.core.clear()
	g.hud.objective("ob_final")
	a1 = RiftSam.make(g.world)
	a1.terrain = true
	a1.final_form(g.world)
	a1.set_power(0.0, 3.0)
	rig.add_child(a1)
	a1.pose("fly", 0.0)
	cam.make_current()
	qn = -1
	fly = 0.0
	hitk = 0.0
	said.erase("l_fin1")
func _final(dt: float) -> void:
	if a1 == null:
		return
	a1.step(dt)
	hitk = maxf(0.0, hitk - dt * 1.6)
	var W: RiftWorld = g.world
	W.king_y = lerpf(W.king_y, 0.0, dt * .5)
	var s := Vector3(_cx(-330), g.core.ground(_cx(-330), -330) + 3, -330)
	var e := W.king_pt(Vector3(.0, .02, .66))
	var n := beats.size()
	var want := clampf((qn + 1.0) / n, 0, 1)
	fly = lerpf(fly, want, minf(1.0, dt * 1.7))
	var p := s.lerp(e, fly) + Vector3(sin(fly * 9.0) * 34.0, sin(fly * PI) * 56.0, 0) * (1.0 - fly)
	var v := (p - a1.position) / maxf(dt, .001)
	a1.position = p
	a1.look_at(e, Vector3.UP, true)
	a1.blow(Vector3(0, .1, -.35))
	for i in range(3):
		g.fx.emit(p - (e - p).normalized() * 1.2 + FxCore.rdir() * .5, -v * .10 + FxCore.rdir() * 2.0, Color(.12, .8, .5) if i % 2 else Color(.5, .8, .12), randf_range(.2, .55), .42, 1.0, 4)
	var d := (e - p).normalized()
	var sd := d.cross(Vector3.UP).normalized()
	var o: Vector3
	match posmod(qn, 4):
		0:
			o = -d * 6.5 + sd * 2.4 + Vector3(0, 1.6, 0)
		1:
			o = d * 5.5 + sd * 3.2 - Vector3(0, .9, 0)
		2:
			o = -d * 9.0 - sd * 4.0 - Vector3(0, 2.0, 0)
		_:
			o = sd * 6.5 + d * 1.0 + Vector3(0, .6, 0)
	cam.position = p + o + Vector3(sin(t * 61), sin(t * 67), sin(t * 59)) * .10 * hitk
	cam.look_at(p + d * (3.0 if posmod(qn, 4) in [0, 2] else .0) + Vector3(0, .6, 0))
	cam.fov = 58.0 - hitk * 8.0
	if t > .8:
		say("l_fin1", "AR-26710", 3.6)
	var q: RiftQte = g.qte
	W.king_charge = .4 + .4 * absf(sin(t * 1.7))
	W.king_jaw = .5 + .5 * sin(t * 2.0)
	if qn < 0:
		if t > 1.8:
			qn = 0
			q.start("tap", 1.2, 1)
	elif q.state >= 2 and hitk <= 0.0 and q.t < .05:
		hitk = 1.0
		if q.state == 2:
			a1.pose(["r_punch", "l_hook", "kick", "slam"][randi() % 4], .10)
			g.sfx("rift_blade", 3.0)
			g.sfx("rift_punch_big", 2.0)
			var c := p + d * 5.0
			for i in range(24):
				var a := lerpf(-1.3, 1.3, i / 23.0)
				var u := (sd * sin(a) + d * cos(a) + Vector3(0, sin(a) * .5, 0)) * 7.0
				g.fx.beam(p + u, p + u * 1.18 + d, Color(.6, 3.0, 1.9), .35, .35, 0.0, i * .004)
			for i in range(5):
				g.boom(c + FxCore.rdir() * 9.0, randf_range(5, 11), -4.0)
			g.fx.emit(c, Vector3.ZERO, Color(.6, 3.0, 2.0), 2.0, .6, 0.0, 2, 40.0)
			W.king_sway += 1.0
			g.sfx("king_hurt", 0.0)
		else:
			a1.pose("hurt", .08)
			g.sfx("rift_hurt")
			_beam_to(p)
	elif not q.on:
		qn += 1
		if qn >= n:
			_climax()
			return
		a1.pose("fly" if qn % 2 else "fly_punch", .25)
		var k: String = beats[qn]
		q.start(k, {"tap": .95, "chain": .85, "hold": 1.1}[k], 3 if k == "chain" else 1, "finish" if k == "hold" else "")

func _climax() -> void:
	g.sfx("explosion_big", 8.0, .5)
	g.sfx("king_roar", 6.0, .7)
	g.hud.white = 1.0
	enter(END)

func _end_step(dt: float) -> void:
	end.step(dt)
	g.hud.clean = true
	if end.t < 1.6:
		g.hud.white = clampf(1.0 - end.t / 1.6, 0, 1)
	var i := 0
	for k in ["end1", "end2", "end3", "end4"]:
		if end.t > 3.0 + i * 5.2:
			say(k, "", 4.8)
		i += 1
	if end.t > 24.0:
		g.hud.big_s = RiftText.t("end5", g.lang)
		g.hud.big_a = clampf((end.t - 24.0) * .5, 0, 1)
		g.hud.fade = clampf((end.t - 24.0) * .25, 0, .72)
		if end.t > 28.0:
			g.hud.say("any", "", 2.0)
	if end.t > 60.0:
		g._quit()
