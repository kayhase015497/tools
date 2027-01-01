class_name RiftBoss
extends Node
## 大型敵人戰（R28）。完整體：三階段，每階段打到破防後要用連段處決才會往下走。王蟲：撤離時壓陣，蓄力時用集氣砲打嘴打斷，三次後退走
var g: RiftGame
var F: RiftField
var id := -1
var ph := 0                    # 完整體階段 0～2
var t := 0.0
var rain_t := 5.0
var slam_t := 7.0
var rain: Array = []           # [落點, 倒數]
var ring: Array = []           # [圓心, 半徑, 打過了]
var beaten := 0
# 王蟲
var king := false
var cuts := 0                  # 被打斷幾次
var rise := 0.0
var leave := 0.0
var hurt_t := 9.0

func setup(game, field) -> void:
	g = game
	F = field

func begin() -> void:
	var a := atan2(g.pl.vel.x, g.pl.vel.z) + randf_range(-.6, .6) if g.pl.vel.length() > 3.0 else randf() * TAU
	var p := Vector3(g.pl.pos.x + sin(a) * 34.0, 0, g.pl.pos.z + cos(a) * 34.0)
	p = g.core.solid(Vector3(clampf(p.x, -320, 320), 0, clampf(p.z, g.world.zlo + 20.0, 780)), 3.0)
	p.y = g.core.ground(p.x, p.z) + 1.0
	id = g.core.spawn(4, p, Vector3(0, 9, 0))
	ph = 0
	t = 0.0
	_arm()
	g.boss_id = id
	g.big_boom(p, 10.0)
	g.sfx("rift_screech", 4.0, .6)
	g.hud.warn("boss")
	g.vox.say("boss")
func _arm() -> void:
	g.core.boss(id, [.42, .36, .30][ph] / (1.0 + .25 * F.lv))

func alive() -> bool:
	return id >= 0
func finish(at: Vector3) -> bool:   # 連段處決成功：還有下一階段就回 true，蟲不死
	if ph >= 2:
		id = -1
		g.boss_id = -1
		beaten += 1
		rain.clear()
		ring.clear()
		g.pl.hp = 100.0
		g.pl.armor = 100.0
		g.pl.burn = 1.0
		for k in F.support.cd:
			F.support.cd[k] = 0.0
		g.vox.say("done")
		return false
	ph += 1
	t = 0.0
	rain_t = 3.5
	slam_t = 5.0
	_arm()
	g.core.place(id, at, (g.pl.pos - at).normalized())
	g.core.set_state(id, 3)
	g.deb.gibs(at, Vector3(0, 6, 0), 4, 6, 1.6)
	g.big_boom(at, 11.0)
	g.sfx("rift_screech", 5.0, .62 - .06 * ph)
	g.hud.warn("rage%d" % ph)
	for i in range(8 + 4 * F.lv):   # 吼叫：叫來援軍
		var a := randf() * TAU
		var q := at + Vector3(cos(a), 0, sin(a)) * randf_range(16, 30)
		q.y = g.core.ground(q.x, q.z) + .5
		g.core.spawn(0 if i % 3 else 2, q, Vector3(0, 9, 0))
	return true

func step(dt: float) -> void:
	_king(dt)
	_hazard(dt)
	if id < 0:
		return
	var i: PackedFloat32Array = g.core.info(id)
	if i.is_empty() or i[4] == 9:
		id = -1
		return
	t += dt
	if i[4] in [4.0, 5.0] or g.duel.on:   # 破防或格鬥中不出招
		return
	var p := Vector3(i[0], i[1], i[2])
	if ph >= 1:
		rain_t -= dt
		if rain_t <= 0.0:   # 毒液彈雨：先在地上亮紅圈，再落下
			rain_t = [0.0, 7.5, 6.0][ph]
			g.sfx3("rift_spit", p, 3.0)
			for k in range(7 + 3 * ph):
				var q: Vector3 = g.pl.pos + g.pl.vel * .5 + (Vector3.ZERO if k == 0 else Vector3(randf_range(-15, 15), 0, randf_range(-15, 15)))
				q.y = g.core.ground(q.x, q.z)
				rain.append([q, 1.5 + k * .13, p])
				g.fx.emit(p + Vector3(0, 3, 0), Vector3(randf_range(-6, 6), 34, randf_range(-6, 6)), Color(1.8, .15, .3), .8, .9, .6, 1)
	if ph >= 2:
		slam_t -= dt
		if slam_t <= 0.0 and p.distance_to(g.pl.pos) < 46.0:   # 震地：環狀衝擊波，要跳起來躲
			slam_t = 6.5
			ring.append([Vector3(p.x, g.core.ground(p.x, p.z), p.z), 2.0, false])
			g.boom(p, 8.0, 3.0)
			g.sfx3("rift_land", p, 6.0)
			g.pl.shake = maxf(g.pl.shake, .5)

func _hazard(dt: float) -> void:
	for k in range(rain.size() - 1, -1, -1):
		var r: Array = rain[k]
		r[1] = float(r[1]) - dt
		var q: Vector3 = r[0]
		var w: float = clampf(1.0 - float(r[1]) / 1.5, 0, 1)
		_circle(q, 3.4, Color(2.2, .25, .15) * (.35 + w), 14)
		if float(r[1]) < .35:
			g.fx.emit(q + Vector3(0, float(r[1]) * 90.0, 0), Vector3(0, -60, 0), Color(2.4, .2, .35), 1.0, .08, 0.0, 1)
		if float(r[1]) <= 0.0:
			g.fb(q + Vector3(0, 1, 0), Vector3(0, 5, 0), 3.2, .6, 0, 0.0, 1.0)
			for n in range(10):
				g.fx.puff(q, FxCore.half(Vector3.UP) * randf_range(5, 13), Color(.35, .01, .04), randf_range(.12, .3), .8, .5, 0.0, 1)
			g.sfx3("explosion_small", q, 1.0, .06)
			g.core.army_blast(q, 3.5, 40.0)
			if Vector2(q.x - g.pl.pos.x, q.z - g.pl.pos.z).length() < 3.4 and g.pl.pos.y < q.y + 4.0:
				g.pl.blast_hurt(20.0 * F.dmg_k, q)
			rain.remove_at(k)
	for k in range(ring.size() - 1, -1, -1):
		var r: Array = ring[k]
		r[1] = float(r[1]) + dt * 24.0
		var c: Vector3 = r[0]
		_circle(c, r[1], Color(3.0, 1.0, .3), 26)
		for n in range(5):
			var a := randf() * TAU
			var q := c + Vector3(cos(a), 0, sin(a)) * float(r[1])
			q.y = g.core.ground(q.x, q.z)
			g.fx.puff(q, Vector3(cos(a) * 6.0, 7.0, sin(a) * 6.0), g.world.dust_c, 1.3, .8, 1.5, 1.4)
		var d := Vector2(c.x - g.pl.pos.x, c.z - g.pl.pos.z).length()
		if not r[2] and float(r[1]) >= d:
			r[2] = true
			if g.pl.pos.y < g.core.ground(g.pl.pos.x, g.pl.pos.z) + 1.0 and not g.duel.on:
				g.pl.blast_hurt(26.0 * F.dmg_k, c)
				g.pl.vel += (g.pl.pos - c).normalized() * 10.0 + Vector3(0, 6, 0)
		if float(r[1]) > 44.0:
			ring.remove_at(k)
func _circle(c: Vector3, r: float, col: Color, n: int) -> void:   # 貼地光環（每幀重畫）
	var o := Vector3.ZERO
	for k in range(n + 1):
		var a := TAU * k / n
		var q := c + Vector3(cos(a), 0, sin(a)) * r
		q.y = g.core.ground(q.x, q.z) + .15
		if k > 0:
			g.fx.beam(o, q, col, .09, .03)
		o = q

# ───────────── 王蟲 ─────────────
func king_begin() -> void:
	if king or g.world.king == null:
		return
	king = true
	cuts = 0
	rise = 0.0
	leave = 0.0
	F.beam_ph = 0
	F.beam_t = 12.0
	g.world.king.visible = true
	g.world.king_y = -330.0
	g.hud.warn("king")
	g.vox.say("boss")
func mouth() -> Vector3:
	return g.world.king_pt(Vector3(0, -.05, .5))
func open() -> bool:   # 蓄力中＝弱點打開
	return king and leave <= 0.0 and F.beam_ph == 1
func shot(o: Vector3, d: Vector3, lv: int) -> void:   # 集氣砲瞄準嘴巴：打斷
	if lv > 0 and open() and d.angle_to(mouth() - o) < .075:
		g.fx.beam(o, mouth(), g.C_TEAL * 2.4, .5, .25)
		g.fx.later(.25, cut)
func cut() -> void:
	if not open():
		return
	cuts += 1
	hurt_t = 0.0
	F.beam_ph = 0
	F.beam_t = [6.0, 4.5, 99.0][mini(cuts - 1, 2)]
	var m := mouth()
	for i in range(7):
		g.fb(m + FxCore.rdir() * 40.0, FxCore.rdir() * 20.0, randf_range(24, 46), 2.0, 0, i * .09, 1.6)
	g.fx.emit(m, Vector3.ZERO, Color(.5, 1.8, 3.0), 60.0, .4, 0.0, 1)
	g.sfx("king_roar", 5.0, 1.25)
	g.hud.hitmark(1)
	g.hud.warn("cut")
	g.pl.shake = maxf(g.pl.shake, .5)
	if cuts >= 3:
		leave = .01
		beaten += 1
		g.vox.say("chain")
func _king(dt: float) -> void:
	if not king:
		return
	var W := g.world
	hurt_t += dt
	if leave > 0.0:
		leave += dt
		W.king_y = -330.0 * smoothstep(1.0, 9.0, leave)
		W.king_jaw = 1.0 - smoothstep(2.0, 4.0, leave)
		W.king_charge = maxf(0.0, W.king_charge - dt)
		if leave > 9.5:
			king = false
			W.king.visible = false
		return
	rise += dt
	W.king_y = lerpf(-330.0, 0.0, smoothstep(0.0, 8.0, rise))
	if rise < 9.0:
		W.king_jaw = smoothstep(6.5, 7.5, rise) * (1.0 - smoothstep(8.2, 9.0, rise))
		if rise > 6.6 and rise - dt <= 6.6:
			g.sfx("king_roar", 5.0, .85)
			g.pl.shake = .8
		return
	F._king_beam(dt)
	if hurt_t < 1.2:   # 被打中：嘴大張、身體一震
		W.king_jaw = 1.0 - hurt_t / 1.2
		W.king_y = -26.0 * sin(hurt_t / 1.2 * PI)
