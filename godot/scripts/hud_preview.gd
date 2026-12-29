class_name HudPreview
extends Control
## 設定頁的 HUD 展示：用真正的 CombatHud 跑一個小型模擬戰場（build 88，同網頁 sw-hud.js 的 pvEnv）
class Mock:   # 模擬 battle.gd 裡 HUD 會讀的欄位
	var gt := 0.0
	var lang := "en"
	var pl := {}
	var allies: Array = []
	var enemies: Array = []
	var shots: Array = []
	var cam = null
	var cabin = null
	var nose_c := Vector2.ZERO
	var tomb_on := false
	var TOMB_POS := Vector3.ZERO
	var radar_on := true
	var hit_t := -9.0
	var kill_t := -9.0
	var msl_t := -99.0
	var gun_ship = null
	var gun_tgt = null
	var gun_h := 0.0
	var gun_p := 0.0
	var gun_fov := 62.0
	var gun_bcd := 0.0
	var gun_mcd := 0.0
	func lead_point(p: Vector3, t, spd: float) -> Vector3:
		return t.pos + t.vel * (p.distance_to(t.pos) / spd)
	func gun_reach(_s, _t) -> float:
		return 3000.0
class Unit:
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var q := Quaternion.IDENTITY
	var kind := "fly"
	var d := {}
	var rad := 7.0
	var hp := 90.0
	var hp_max := 90.0
	var sh := 0.0
	var sh_max := 0.0
	var side := 1
	var dead := false
	var is_tomb := false
	var tgt = null

var style := "clean"
var shape := "auto"
var gunner := false
var picked := false
var lang := "en"
var m := Mock.new()
var ch: CombatHud
var stars := PackedVector2Array()

func _init(st: String) -> void:
	style = st
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in range(90):
		stars.append(Vector2(r.randf(), r.randf()))
	ch = CombatHud.new(self, m)
	ch.mock = true
	var ship := _unit("Interceptor", "fgt", 150.0, "fgt", Vector3.ZERO, 0)
	var foe := [_unit("Legion Fighter", "fly", 90.0, "fgt", Vector3(0, 0, 430)), _unit("Legion Fighter", "fly", 90.0, "fgt", Vector3(0, 0, 700)), _unit("Legion Fighter", "fly", 90.0, "fgt", Vector3(0, 0, 1300)), _unit("Legion Carrier", "whale", 9000.0, "cap", Vector3(-900, 330, 2300)), _unit("Legion Fighter", "fly", 90.0, "fgt", Vector3(0, 0, -520)), _unit("Legion Fighter", "fly", 90.0, "fgt", Vector3(260, 160, 1900)), _unit("Legion Fighter", "fly", 90.0, "fgt", Vector3(-420, -120, 2100))]
	foe[3].rad = 190.0
	foe[3].hp = 5600.0
	foe[0].hp = 63.0
	foe[4].tgt = ship
	m.enemies = foe
	m.allies = [_unit("HSS", "hss", 90000.0, "cap", Vector3(-1500, 700, 4200), 0)]
	m.gun_ship = _unit("Cruiser", "cruis", 9000.0, "cap", Vector3.ZERO, 0)
	m.gun_ship.d["beam"] = {"cd": 3.0}
	m.gun_ship.hp = 8200.0
	m.pl = {"ship": ship, "vel": Vector3(0, 0, 125), "w": Vector3.ZERO, "thr": .7, "boost": false, "assist": true, "shield": 200.0, "shield_max": 300.0, "hull": 330.0, "hull_max": 400.0, "heat": 80.0, "energy": 88.0, "missiles": 6, "msl_cd": 0.0, "fire_cd": 0.0, "last_hit": -9.0, "target": null, "suggest": null, "need_supply": false, "dead": false}

func _unit(n: String, k: String, hp: float, cls: String, p: Vector3, side := 1) -> Unit:
	var e := Unit.new()
	e.d = {"name": n, "hp": hp, "cls": cls}
	e.kind = k
	e.hp = hp
	e.hp_max = hp
	e.pos = p
	e.side = side
	e.vel = Vector3(30, 0, 90)
	return e

func _process(_dt: float) -> void:
	if not is_visible_in_tree():
		return
	var t := Time.get_ticks_msec() / 1000.0
	if t - m.gt < .033:
		return
	m.gt = t
	m.lang = lang
	var s := sin(t * .9)
	var c := cos(t * .9)
	var E := m.enemies
	E[0].pos = Vector3(-50 + 90 * sin(t * .7), 16 + 34 * sin(t * 1.1), 520 + 180 * sin(t * .4))
	E[1].pos = Vector3(210 + 60 * sin(t * .8), 90 * cos(t * .5), 700)
	E[2].pos = Vector3(-330 + 90 * s, 170, 1300)
	E[4].pos = Vector3(380 * cos(t * .6), 60, -520)
	E[3].pos = Vector3(-40 + 120 * s, 30 * c, 1700) if gunner else Vector3(-900, 330, 2300)
	var cy := fmod(t, 6.0)
	var P := m.pl
	P["w"] = Vector3(.5 * s, 1.5 * c, .8 * c)
	P["vel"] = Vector3(0, 0, 125 + 30 * s)
	P["boost"] = cy > 5.0
	P["heat"] = 74 + 22 * c
	P["energy"] = 60.0 if cy > 5.0 else 88.0
	P["last_hit"] = t - cy
	P["target"] = E[int(t / 3.6) % 2]
	P["fire_cd"] = .11 - fmod(t, .11)
	m.gun_tgt = E[3]
	m.gun_h = .05 * s
	m.gun_p = .06 * c
	m.gun_bcd = maxf(0, 2.1 - fmod(t, 3.0))
	m.gun_mcd = maxf(0, 1.6 - fmod(t, 4.0))
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(.012, .024, .05))
	for i in range(12):
		draw_circle(size * Vector2(.25, .8), size.y * (.34 - i * .012), Color(.05 + i * .022, .09 + i * .032, .30 + i * .045))
	for i in range(stars.size()):
		draw_rect(Rect2(stars[i] * size, Vector2.ONE * (2 if i % 13 == 0 else 1)), Color(1, 1, 1, .3 + .6 * fmod(i * .37, 1.0)))
	if ch.f1 == null:
		ch.f1 = load("res://assets/fonts/SpaceMono-Regular.ttf")
		ch.f2 = load("res://assets/fonts/SpaceMono-Bold.ttf")
		for f in [ch.f1, ch.f2]:
			if f.fallbacks.is_empty():
				f.fallbacks = [ThemeDB.fallback_font]
	ch.use(style, shape)
	if gunner:
		ch.gunner()
	else:
		for e in m.enemies:
			if e.pos.z > 0.0 and e.d["cls"] == "fgt":
				var p := ch.scr(e.pos)
				var q := clampf(2600.0 / e.pos.z, 1, 6)
				draw_colored_polygon(PackedVector2Array([p + Vector2(-q * 1.6, 0), p + Vector2(0, -q * .5), p + Vector2(q * 1.6, 0), p + Vector2(0, q * .5)]), Color(1, .85, .63))
		ch.pilot()
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2), Color(1, .85, .54) if picked else Color(.56, .9, 1, .35), false, 2.0 if picked else 1.0)
