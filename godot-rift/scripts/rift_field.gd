class_name RiftField
extends RiftMission
## 平原戰任務（R6～R8）：三個目標任選順序 → 撤離。蟲巢要炸掉、信標要守住、殘骸要輸入序列回收。導演系統控制壓力起伏。
const DIFF := [   # aggr 蟲的積極度、alive 同時在場、dmg 玩家受傷倍率、army 隊友數、skill 隊友實力、lives 可重新空降次數、hold 守信標秒數
	{"aggr": .80, "alive": 440, "dmg": .32, "army": 60, "skill": .75, "lives": 8, "hold": 35.0},
	{"aggr": 1.25, "alive": 660, "dmg": .41, "army": 50, "skill": .58, "lives": 5, "hold": 45.0},
	{"aggr": 1.9, "alive": 880, "dmg": .53, "army": 40, "skill": .48, "lives": 3, "hold": 55.0},
]
enum { NEST, BEACON, WRECK, EXIT }
var lv := 1
var C: Dictionary
var obj: Array = []            # {kind, pos, k 進度, done, nodes, hp}
var cur := -1                  # 玩家正在處理的目標
var exit_t := -1.0             # 撤離倒數；-1 還沒呼叫
var ended := 0                 # 1 成功 2 失敗
var end_t := 0.0
var deaths := 0
var lives := 5
var breach_t := 55.0
var breach: Array = []         # [位置, 剩餘隻數, 計時]
var heat := 0.0                # 導演：最近的壓力 0～1
var mood := 0                  # 0 累積 1 高潮 2 喘息
var mood_t := 30.0
var ship: Node3D
var support: RiftSupport
var boss: RiftBoss
var music: RiftMusic
var boss_wait := -1.0
var test := ""

func setup(game) -> void:
	lv = clampi(int(game.opt.get("rift_diff", 1)), 0, 2)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rift-diff="):
			lv = clampi(int(a.get_slice("=", 1)), 0, 2)
		if a.begins_with("--rift-test="):
			test = a.get_slice("=", 1)
	C = DIFF[lv]
	dmg_k = float(C["dmg"]) * (1.0 if RiftGame.level == "forest" else .8)   # 平原壓平後掩護變少、受傷多了三成多；用傷害補回來，不減蟲（R90 對照 R65 量的）
	skill = float(C["skill"])
	lives = int(C["lives"])
	super.setup(game)
	g.core.set_chain([12, 11, 10][lv])   # 同時連段的隊友數
	support = RiftSupport.new()
	g.add_child(support)
	support.setup(g)
	boss = RiftBoss.new()
	g.add_child(boss)
	boss.setup(g, self)

func jump(_p: int) -> void:
	pass

func enter(p: int) -> void:
	if p != DROP:
		return
	ph = PUSH1          # 沿用推進段的生怪範圍與遠景炮火
	cine = false
	t = 0.0
	g.hud.clean = false
	g.hud.fade = 0.0
	g.pl.cam.make_current()
	var s: Vector3 = g.world.start
	g.pl.pos = Vector3(s.x, g.core.ground(s.x, s.z), s.z)
	_army(int(C["army"]), s.z + 10.0, false)
	music = RiftMusic.new()
	g.add_child(music)
	music.setup(g)
	var spots := _near_spots()
	for i in range(3):
		var q: Vector3 = spots[i]
		q.y = g.core.ground(q.x, q.z)
		obj.append({"kind": i, "pos": q, "k": 0.0, "done": false, "nodes": [], "hp": []})
		_build(obj[i])
	g.note("field", 10.0)
	g.hud.objective_raw(RiftText.t("ob_field", g.lang))
	_aim_goal()

# 奧運速度下不能跑太遠：挑路程最短的幾組，隨機一組
func _near_spots() -> Array:
	var S: Array = g.world.spots
	var L: Array = []
	for a in S:
		for b in S:
			for c in S:
				if a != b and b != c and a != c:
					L.append([(g.world.start as Vector3).distance_to(a) + (a as Vector3).distance_to(b) + (b as Vector3).distance_to(c) + (c as Vector3).distance_to(g.world.exit_at), [a, b, c]])
	L.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	return (L[randi() % mini(8, L.size())][1] as Array).duplicate()

# 蟲圍著玩家生：一半在視線前方的中距離，其餘四面八方；跑太遠的蟲搬回戰場
var far_t := 0.0
func _spot(ahead: bool) -> Vector3:
	var P: Vector3 = g.pl.pos
	var a: float = g.pl.yaw + PI + (randf_range(-.9, .9) if ahead else randf_range(-PI, PI))
	var d := randf_range(38, 78) if ahead else randf_range(30, 62)
	var q := Vector3(clampf(P.x + sin(a) * d, -350, 350), 0, clampf(P.z + cos(a) * d, g.world.zlo + 6.0, 805))
	return g.core.solid(q, 1.5)
func _ridge() -> Vector3:   # 稜線、斷牆後面：玩家看不到的地方，蟲從那裡成片翻過來（T15）
	var e: Vector3 = g.pl.pos + Vector3(0, 1.7, 0)
	var q := Vector3.ZERO
	for i in range(8):
		q = _spot(true)
		var p := Vector3(q.x, g.core.ground(q.x, q.z) + 1.0, q.z)
		var d := p - e
		var l := d.length()
		if l > 34.0 and g.core.march(e, d / l, l) < l - 4.0:
			return q
	return q
var wave_t := 9.0
var wave: Array = []            # 排隊要翻過來的 [時刻, 位置, 種類]
func _surge(dt: float) -> void:   # 每二十幾秒一波：一條三十公尺寬的蟲線，前後錯開湧過稜線；總數仍受 alive 限制
	wave_t -= dt
	if wave_t <= 0.0:
		wave_t = randf_range(15, 21)
		var c := _ridge()
		var s := (g.pl.pos - c).cross(Vector3.UP).normalized()
		for i in range([14, 18, 22][clampi(int(g.diff), 0, 2)]):
			wave.append([i * .055, c + s * randf_range(-16, 16) + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), 0 if randf() < .6 else 2])
	var i := 0
	while i < wave.size():
		wave[i][0] = float(wave[i][0]) - dt
		if float(wave[i][0]) > 0.0:
			i += 1
			continue
		var q: Vector3 = wave[i][1]
		if g.core.count() < alive:
			q.y = g.core.ground(q.x, q.z) + .6
			g.core.spawn(wave[i][2], q, (g.pl.pos - q).normalized() * 6.0 + Vector3(0, 7.5, 0))
			if i % 4 == 0:
				g.fx.puff(q, Vector3(randf_range(-2, 2), 3.0, randf_range(-2, 2)), Color(.20, .12, .08), 1.6, 1.3, 1.2, 2.0, 0)
		wave.remove_at(i)
func _spawn(dt: float) -> void:
	_surge(dt)
	far_t -= dt
	if far_t <= 0.0:
		far_t = .5
		for id in g.core.far_bugs(g.pl.pos, 105.0, 10):
			var k := int((g.core.info(id) as PackedFloat32Array)[3])
			var q := _spot(randf() < .6)
			q.y = g.core.ground(q.x, q.z) + (randf_range(18, 40) if k in [1, 3] else .6)
			g.core.place(id, q, (g.pl.pos - q).normalized())
	spawn_t -= dt
	if spawn_t > 0.0 or g.core.count() >= alive - wave.size():   # 排隊中的蟲線算在總數裡，不另外加量
		return
	spawn_t = .11
	var c := _spot(randf() < .55)
	var r := randf()
	var big := .05 + g.diff * .07
	for i in range(randi_range(6, 12)):
		var k := 0 if r < .44 else (2 if r < .74 else 1)
		if r > 1.0 - big:
			k = 3 if i == 0 else 0
		var fly_ := k in [1, 3]
		var q := c + Vector3(randf_range(-7, 7), 0, randf_range(-7, 7))
		q.y = g.core.ground(q.x, q.z) + (randf_range(18, 40) if fly_ else .6)
		g.core.spawn(k, q, Vector3(0, -2 if fly_ else 7, 0) + (g.pl.pos - q).normalized() * 6.0)
		if not fly_ and i < 4:   # 從地裡鑽出來
			for j in range(3):
				g.fx.emit(q, Vector3(randf_range(-3, 3), randf_range(4, 10), randf_range(-3, 3)), Color(.11, .05, .04), 1.4, 1.2, 1.2, 0, 2.0)

# ───────────── 目標物件 ─────────────
func _build(o: Dictionary) -> void:
	var P: Vector3 = o["pos"]
	match int(o["kind"]):
		NEST:   # 三座卵巢
			for i in range(3):
				var a := TAU * i / 3.0 + .4
				var q := P + Vector3(cos(a), 0, sin(a)) * 8.5
				q.y = g.core.ground(q.x, q.z)
				var n: Node3D = g.world.make_nest()
				g.add_child(n)
				n.position = q
				o["nodes"].append(n)
				o["hp"].append(100.0)
		BEACON, WRECK:
			var n: Node3D = g.world.make_beacon() if int(o["kind"]) == BEACON else g.world.make_wreck()
			g.add_child(n)
			n.position = P
			o["nodes"].append(n)

func _aim_goal() -> void:   # 羅盤指向最近的未完成目標
	var b := 1e9
	for o in obj:
		var d: float = (o["pos"] as Vector3).distance_to(g.pl.pos)
		if not o["done"] and d < b:
			b = d
			g.goal = o["pos"]

func hurt_nest(p: Vector3, r: float, d: float) -> void:   # 爆炸、重拳、集氣砲都會傷到卵巢
	for o in obj:
		if int(o["kind"]) != NEST or o["done"]:
			continue
		for i in range(3):
			var n: Node3D = o["nodes"][i]
			if float(o["hp"][i]) <= 0.0 or n.position.distance_to(p) > r + 2.6:
				continue
			o["hp"][i] = float(o["hp"][i]) - d
			n.scale = Vector3.ONE * (.82 + .18 * clampf(float(o["hp"][i]) / 100.0, 0, 1))
			g.hud.hitmark(2)
			if float(o["hp"][i]) <= 0.0:
				n.visible = false
				g.big_boom(n.position + Vector3(0, 1.5, 0), 11.0)
				g.sfx("rift_screech", 2.0, .7)
				for k in range(30):
					g.fx.emit(n.position + Vector3(0, 1.5, 0), FxCore.half(Vector3.UP) * randf_range(5, 17), Color(.5, .03, .07), randf_range(.2, .6), randf_range(.6, 1.3), 1.0)
		var left := 0
		for h in o["hp"]:
			left += int(float(h) > 0.0)
		o["k"] = 1.0 - left / 3.0
		if left == 0:
			_done(o)

func _done(o: Dictionary) -> void:
	o["done"] = true
	o["k"] = 1.0
	g.sfx("rift_qte_best", 3.0)
	g.vox.say("nest" if int(o["kind"]) == NEST else "done")
	g.pl.hp = 100.0
	g.pl.armor = minf(100.0, g.pl.armor + 50.0)
	var n := 0
	for q in obj:
		n += int(q["done"])
	if n >= 3 and exit_t < -.5:
		var e: Vector3 = g.world.exit_at
		e.y = g.core.ground(e.x, e.z)
		obj.append({"kind": EXIT, "pos": e, "k": 0.0, "done": false, "nodes": [], "hp": []})
		g.hud.objective_raw(RiftText.t("ob_exit", g.lang))
		g.sfx("rift_radio", 0.0)
	else:
		g.hud.objective_raw(RiftText.t("ob_next", g.lang) % n)
	mood = 2   # 完成目標後讓玩家喘口氣
	mood_t = 9.0
	if n == 2:
		boss_wait = 14.0
	elif n == 1:
		ambush_t = 11.0
	_aim_goal()
func cut_chain() -> bool:
	return ended > 0
func audio_pause(on: bool) -> void:
	super(on)
	if music != null:
		music.p.stream_paused = on

# ───────────── 導演 ─────────────
func _director(dt: float) -> void:
	heat = clampf(heat + (g.pl.dmg_win / 42.0 * .9 - .05) * dt, 0, 1)
	mood_t -= dt
	if mood_t <= 0.0:
		mood = [1, 2, 0][mood]
		mood_t = [randf_range(22, 34), randf_range(16, 24), randf_range(8, 12)][mood]
		if mood == 1 and not boss.alive():   # 高潮開始：真蟄蟲帶隊壓上
			_elite_pack()
	if mood == 1 and heat > .75:   # 玩家快撐不住：提早進入喘息
		mood = 2
		mood_t = 9.0
	var k: float = [.9, 1.2, .75][mood]   # 喘息時也要有東西打
	var prog := 0.0
	for o in obj:
		prog += .2 * float(o["k"])
	if exit_t >= 0.0:
		k = 1.1
	alive = mini(int(float(C["alive"]) * k * (1.0 + prog * .6)), 1250)
	g.diff = clampf(.15 + prog + .15 * lv, 0, 1)
	g.core.set_aggr(float(C["aggr"]) * [.9, 1.2, .6][mood])
	breach_t -= dt * (1.0 if mood != 2 else .3)
	if breach_t <= 0.0:   # 蟲洞湧出
		breach_t = randf_range(50, 75) / (1.0 + .25 * lv)
		var a := randf() * TAU
		var q: Vector3 = g.pl.pos + Vector3(cos(a), 0, sin(a)) * randf_range(26, 40)
		q.x = clampf(q.x, -340, 340)
		q.z = clampf(q.z, g.world.zlo + 10.0, 790)
		q.y = g.core.ground(q.x, q.z)
		breach.append([q, 16 + lv * 7, 0.0])
		g.core.set_rally(q, 9.0)   # 突擊班去堵缺口
		g.hud.warn("breach")
		g.vox.say("breach")
		g.sfx("rift_screech", 3.0, .6)
		g.boom(q, 7.0, 2.0)
	for i in range(breach.size() - 1, -1, -1):
		var b: Array = breach[i]
		b[2] = float(b[2]) - dt
		if float(b[2]) <= 0.0:
			b[2] = .24
			b[1] = int(b[1]) - 1
			var r := randf()
			var kd := 3 if int(b[1]) % 9 == 0 else (0 if r < .5 else 2 if r < .82 else 1)
			var p: Vector3 = (b[0] as Vector3) + Vector3(randf_range(-2, 2), .6, randf_range(-2, 2))
			g.core.spawn(kd, p, Vector3(randf_range(-7, 7), randf_range(9, 14), randf_range(-7, 7)))
			for j in range(5):
				g.fx.emit(p, Vector3(randf_range(-4, 4), randf_range(6, 15), randf_range(-4, 4)), Color(.11, .05, .04), 1.6, 1.2, 1.2, 0, 2.0)
			if int(b[1]) <= 0:
				breach.remove_at(i)

func _elite_pack() -> void:
	var c := _spot(true)
	for i in range(2 + lv):
		var q := c + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9))
		q.y = g.core.ground(q.x, q.z) + randf_range(8, 16)
		g.core.spawn(3, q, Vector3(0, -2, 0))
	for i in range(10 + lv * 4):
		var q := c + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12))
		q.y = g.core.ground(q.x, q.z) + .6
		g.core.spawn(2 if i % 2 else 0, q, Vector3(0, 7, 0))
	g.hud.warn("elite")
	g.vox.say("big")
var ambush_t := -1.0
func _ambush(dt: float) -> void:   # 完成目標後過一會兒，四面同時鑽出來
	if ambush_t < 0.0:
		return
	ambush_t -= dt
	if ambush_t >= 0.0 or boss.alive():
		return
	g.hud.warn("ambush")
	g.sfx("rift_screech", 3.0, .7)
	g.vox.say("breach")
	var n := 22 + lv * 8
	for i in range(n):
		var a := TAU * i / n
		var q: Vector3 = g.pl.pos + Vector3(cos(a), 0, sin(a)) * randf_range(17, 23)
		q = g.core.solid(q, 1.0)
		q.y = g.core.ground(q.x, q.z) + .5
		g.core.spawn(0 if i % 3 else 2, q, Vector3(0, randf_range(7, 11), 0))
		for j in range(3):
			g.fx.emit(q, Vector3(randf_range(-3, 3), randf_range(5, 12), randf_range(-3, 3)), Color(.11, .05, .04), 1.4, 1.1, 1.2, 0, 2.0)

func step(dt: float, rdt: float) -> void:
	t += dt
	if music != null:
		var near: int = g.core.near_ids(g.pl.pos, 32.0, 12).size()
		music.step(rdt, 1.0 if g.duel.on else near / 9.0, ended == 0 and (boss.alive() or boss.king or exit_t > 0.0 or (mood == 1 and near > 5) or g.duel.chain >= 12 and g.duel.on), ended > 0, 1.0 if g.duel.on and g.duel.chain >= 4 or near >= 11 else (.6 if boss.alive() else 0.0))
	if ended > 0:
		end_t += rdt
		return
	support.step(dt, rdt)
	boss.step(dt)
	if test != "" and t > 2.0:   # 測試參數 --rift-test=boss／king
		if test == "boss":
			boss.begin()
		else:
			boss.king_begin()
		test = ""
	if boss_wait > 0.0:
		boss_wait -= dt
		if boss_wait <= 0.0:
			boss.begin()
	if g.hud.dead:
		return
	_far_war(dt)
	_director(dt)
	_ambush(dt)
	_spawn(dt)
	if t > 1.5 and t < 2.0:
		g.vox.say("start")
	elif t > 9.0 and g.core.near_ids(g.pl.pos, 24.0, 9).size() > 7:
		g.vox.say("contact")
	if g.pl.hp < 32.0:
		g.vox.say("low")
	drop_t -= dt
	if drop_t <= 0.0 and g.core.army_alive() < int(C["army"]):
		drop_t = 1.6 if g.core.army_alive() > int(C["army"]) * .6 else .6
		var q: Vector3 = g.pl.pos + Vector3(randf_range(-45, 45), 0, randf_range(-30, 40))
		q.z = clampf(q.z, g.world.zlo + 10.0, 800)
		g.core.army_add(Vector3(q.x, g.core.ground(q.x, q.z) + 260.0, q.z), q.x, true)
	if not boss.alive():
		g.boss_id = -1
	_objectives(dt)
	front = g.goal

func _objectives(dt: float) -> void:
	cur = -1
	g.goal_k = -1.0
	for i in range(obj.size()):
		var o: Dictionary = obj[i]
		if o["done"]:
			continue
		var d := Vector2(g.pl.pos.x - o["pos"].x, g.pl.pos.z - o["pos"].z).length()
		if d > 24.0:
			continue
		cur = i
		g.goal = o["pos"]
		g.goal_k = float(o["k"])
		match int(o["kind"]):
			NEST:
				if randf() < dt * 1.6 and g.core.count() < 240:   # 活著的卵巢一直孵
					var j := randi() % 3
					if float(o["hp"][j]) > 0.0:
						g.core.spawn(0 if randf() < .7 else 2, (o["nodes"][j] as Node3D).position + Vector3(0, 2.4, 0), Vector3(randf_range(-6, 6), 8, randf_range(-6, 6)))
			BEACON:
				if d < 15.0:
					o["k"] = minf(1.0, float(o["k"]) + dt / maxf(g.slow, .3) / float(C["hold"]))   # 連段的慢動作不拖慢進度
					g.vox.say("hold")
					mood = 1 if float(o["k"]) < .95 else mood
					mood_t = maxf(mood_t, 2.0)
					if float(o["k"]) >= 1.0:
						_done(o)
			WRECK:
				if d < 7.0 and not g.duel.on and not g.qte.on and g.parry_id < 0 and not support.open:   # 靠近就開始解鎖：四輪、每輪四鍵
					if g.qte.result == "wreck":
						g.qte.result = ""
						if g.qte.grade > 0:
							o["k"] = float(o["k"]) + .25
							g.hud.mark_t = g.time
							if float(o["k"]) >= .99:
								_done(o)
								return
						o["wait"] = 1.1
					o["wait"] = float(o.get("wait", .6)) - dt
					if float(o["wait"]) <= 0.0:
						g.qte.start("chain", 1.7, 4, "unlock")
						g.qte.tag = "wreck"
			EXIT:
				if exit_t < -.5 and d < 14.0:
					exit_t = 60.0 + 10.0 * lv
					g.hud.warn("exit")
					g.vox.say("exit")
					if lv > 0:
						boss.king_begin()
					g.sfx("rift_radio", 2.0)
				elif exit_t <= 0.0 and exit_t > -.5 and d < 11.0:
					_finish(1)
	if exit_t > 0.0:
		exit_t = maxf(0.0, exit_t - dt / maxf(g.slow, .3))
		g.hud.objective_raw(RiftText.t("ob_hold" if exit_t > 0.0 else "ob_board", g.lang) % ([ceili(exit_t)] if exit_t > 0.0 else []))
		g.goal_k = 1.0 - exit_t / (60.0 + 10.0 * lv)
		if exit_t < 9.0 and ship == null:
			ship = g.world.make_ship()
			g.add_child(ship)
			g.sfx("rift_limit", -2.0)
			g.vox.say("ship")
		if exit_t <= 0.0:
			exit_t = 0.0
	if ship != null:
		var e: Vector3 = g.world.exit_at
		var h := 90.0 * pow(clampf(exit_t / 9.0, 0, 1), 1.6)
		ship.position = Vector3(e.x, g.core.ground(e.x, e.z) + 1.2 + h, e.z)
		for k in range(4):
			g.fx.emit(ship.position + Vector3(randf_range(-3, 3), .4, randf_range(-4, 4)), Vector3(0, -22, 0), g.C_TEAL * 1.6, .9, .35, 1.0, 4)
	if cur < 0 and exit_t < 0.0:
		_aim_goal()

func _finish(k: int) -> void:
	ended = k
	if k == 1:
		g.vox.say("win")
	end_t = 0.0
	done = true
	g.god = true
	g.hud.report = {"win": k == 1, "time": t, "kills": g.score, "chain": g.duel.best, "deaths": deaths, "fallen": g.fallen, "big": boss.beaten}
	_grade(k == 1)
	g.sfx("rift_limit" if k == 1 else "rift_down", 2.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _grade(win: bool) -> void:   # 評價＝連段、沒倒下、擊退巨型蟲、時間；只有成功才記最佳
	var p := minf(g.duel.best, 50) * 1.0 + 20.0 * boss.beaten + 25.0 - deaths * 12.0 + clampf((600.0 - t) / 12.0, 0, 25)
	var r := "D" if not win else ("S" if p >= 100.0 else "A" if p >= 75.0 else "B" if p >= 50.0 else "C")
	g.hud.report["grade"] = r
	if not win or g.auto_play:
		return
	var cf := ConfigFile.new()
	cf.load("user://settings.cfg")
	var bk := "%s%d" % [g.world.level, lv]
	var old: Array = cf.get_value("best", bk, [])
	var rank := "SABCD"
	if old.size() != 3 or rank.find(r) < rank.find(str(old[0])) or (r == str(old[0]) and t < float(old[1])):
		cf.set_value("best", bk, [r, t, g.duel.best])
		cf.save("user://settings.cfg")
		g.hud.report["best"] = true

func on_down() -> void:   # 倒下：扣一次空降次數，在附近重新降落
	deaths += 1
	lives -= 1
	g.vox.say("down")
	g.hud.dead = true
	if lives < 0:
		_finish(2)
		return
	g.fx.later(2.2, func() -> void:
		g.hud.dead = false
		g.pl.hp = 100.0
		g.pl.armor = 50.0
		g.pl.lunge = -1
		g.pl.vel = Vector3.ZERO
		g.qte.on = false
		g.venom.clear()
		var q := Vector3(clampf(g.pl.pos.x, -320, 320), 0, clampf(g.pl.pos.z + 18.0, g.world.zlo + 10.0, 790))
		q.y = g.core.ground(q.x, q.z)
		g.core.blast(q, 16.0, 20.0, 22.0, 20.0)
		g.quake(q, 14.0, 20.0, true)
		g.pl.pos = q)

func code(k: String) -> bool:
	return support.press(k)
func code_open(on: bool) -> void:
	support.set_open(on)
func slow_() -> bool:
	return support != null and support.open
var _bt := 0.0
func bot(dt: float) -> void:   # 測試機器人：隔一陣子叫支援；蟲巢用集氣砲打
	_bt += dt
	if boss.open() and beam_t < 1.2 and randf() < dt * .8:   # 機器人：有時候打得斷王蟲
		boss.cut()
	if _bt > 9.0 and not g.duel.on:
		_bt = 0.0
		for n in RiftSupport.L:
			if float(support.cd[n]) <= 0.0 and (n != "supply" or g.pl.hp + g.pl.armor < 110.0):
				support.call_(n)
				break
	if cur >= 0 and int(obj[cur]["kind"]) == NEST and fmod(t, 2.4) < dt:
		for i in range(3):
			if float(obj[cur]["hp"][i]) > 0.0:
				g._burst((obj[cur]["nodes"][i] as Node3D).position + Vector3(0, 1.5, 0))
				break
func on_duel(_win: bool, _kind: int) -> void:
	pass
func key(k: String) -> void:
	if ended > 0 and end_t > 1.2:
		if k == "Enter" or k == "Space":
			g.restart()
		elif k == "Backspace":
			g._quit()
