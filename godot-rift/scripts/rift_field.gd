class_name RiftField
extends RiftMission
## 平原戰（R1）：沒有劇情，一波接一波。用來驗證連段、隊友、難度；R6 會換成自由選擇的目標點
const DIFF := [   # aggr 蟲的積極度、alive 同時在場、dmg 玩家受傷倍率、big 大隻比例、army 隊友數、skill 隊友實力
	{"aggr": .80, "alive": 105, "dmg": .55, "army": 60, "skill": .75},
	{"aggr": 1.2, "alive": 150, "dmg": .85, "army": 50, "skill": .58},
	{"aggr": 1.7, "alive": 200, "dmg": 1.15, "army": 40, "skill": .48},
]
var lv := 1
var wave := 0
var rest := 0.0
var deaths := 0
var C: Dictionary

func setup(game) -> void:
	lv = clampi(int(game.opt.get("rift_diff", 1)), 0, 2)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rift-diff="):
			lv = clampi(int(a.get_slice("=", 1)), 0, 2)
	C = DIFF[lv]
	dmg_k = float(C["dmg"])
	skill = float(C["skill"])
	super.setup(game)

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
	g.pl.pos = Vector3(4, 0, 640)
	g.pl.pos.y = g.core.ground(4, 640)
	front = Vector3(0, 0, 560)
	g.goal = front
	_army(int(C["army"]), 650.0, false)
	_loop(bgm, "bgm", -9.0)
	g.note("field", 10.0)
	_wave()

func _wave() -> void:
	wave += 1
	base = g.mine
	need = 70 + wave * 22
	alive = mini(int(C["alive"]) + wave * 8, 260)
	g.diff = clampf(.15 + wave * .08, 0, 1)
	g.core.set_aggr(float(C["aggr"]) * (1.0 + wave * .04))
	g.hud.objective_raw(RiftText.t("ob_wave", g.lang) % wave)
	g.sfx("rift_radio", -6.0)
	var z: float = [560.0, 470.0, 380.0, 640.0, 300.0][(wave - 1) % 5]   # 戰場會移動，不在同一個坑裡打
	front = Vector3(randf_range(-90, 90), 0, z)
	g.goal = front
	if wave > 1:
		for i in range(1 + int(wave / 3.0)):
			_elite(4 if wave % 3 == 0 and i == 0 else 3)

func step(dt: float, rdt: float) -> void:
	t += dt
	g.goal_k = clampf((g.mine - base) / float(need), 0, 1)
	if g.hud.dead:
		return
	_far_war(dt)
	if rest > 0.0:
		rest -= rdt
		if rest <= 0.0:
			_wave()
		return
	_spawn(dt)
	drop_t -= dt
	if drop_t <= 0.0 and g.core.army_alive() < int(C["army"]):
		drop_t = 1.1
		var q: Vector3 = g.pl.pos + Vector3(randf_range(-45, 45), 0, randf_range(-15, 45))
		q.z = clampf(q.z, 230, 800)
		g.core.army_add(Vector3(q.x, g.core.ground(q.x, q.z) + 260.0, q.z), q.x, true)
	if g.boss_id >= 0:
		var i: PackedFloat32Array = g.core.info(g.boss_id)
		if i.is_empty() or i[4] == 9:
			g.boss_id = -1
	if g.goal_k >= 1.0 and not g.duel.on:
		rest = 6.0
		g.pl.hp = 100.0
		g.goal_k = 1.0
		g.hud.objective_raw(RiftText.t("ob_clear", g.lang) % wave)

func on_down() -> void:   # 倒下：原地重新空降，這一波的進度保留
	deaths += 1
	g.hud.dead = true
	g.fx.later(2.2, func() -> void:
		g.hud.dead = false
		g.pl.hp = 100.0
		g.pl.lunge = -1
		g.pl.vel = Vector3.ZERO
		g.qte.on = false
		g.venom.clear()
		g.pl.pos = Vector3(clampf(g.pl.pos.x, -250, 250), 0, clampf(g.pl.pos.z + 30.0, 240, 800))
		g.pl.pos.y = g.core.ground(g.pl.pos.x, g.pl.pos.z) + 40.0
		g.core.blast(g.pl.pos - Vector3(0, 40, 0), 16.0, 20.0, 22.0, 20.0))

func on_duel(_win: bool, _kind: int) -> void:
	pass
func key(_k: String) -> void:
	pass
