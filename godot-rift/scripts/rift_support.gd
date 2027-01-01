class_name RiftSupport
extends Node3D
## 支援口令（R7）：按住 Ctrl，用 WASD 輸入序列。輸入時時間變慢、不能移動。口令和 QTE 用同一隻手、同一種手感
const L := {   # 名稱: [口令, 冷卻秒數, 顏色]
	"orbital": ["SSDW", 50.0, Color(1, .45, .2)],
	"supply": ["WSAD", 60.0, Color(.3, 1, .75)],
	"squad": ["WWDA", 75.0, Color(.6, .8, 1)],
	"turret": ["SADS", 70.0, Color(1, .8, .35)],
	"napalm": ["DADW", 55.0, Color(1, .35, .12)],
	"heavy": ["SWDA", 95.0, Color(.85, .9, 1)],
}
var g: RiftGame
var open := false
var buf := ""
var cd := {}
var flash := {}
var jobs: Array = []           # [種類, 位置, 時間, 節點]
var used := 0

func setup(game) -> void:
	g = game
	for k in L:
		cd[k] = 12.0 if k != "supply" else 0.0

func can_open() -> bool:
	return g.can_act() and not g.qte.on
func set_open(on: bool) -> void:
	if on == open or (on and not can_open()):
		return
	open = on
	buf = ""
	g.sfx("rift_tick" if on else "rift_radio", -6.0)

func press(k: String) -> bool:
	if not open or not k in ["W", "A", "S", "D"]:
		return false
	buf += k
	var hit := false
	for n in L:
		if str(L[n][0]).begins_with(buf) and float(cd[n]) <= 0.0:
			hit = true
			if L[n][0] == buf:
				call_(n)
				return true
	if hit:
		g.sfx("rift_tick", -2.0, 1.0 + buf.length() * .08)
	else:
		buf = ""
		g.sfx("rift_qte_bad", -6.0)
	return true

func call_(n: String) -> void:
	open = false
	buf = ""
	used += 1
	cd[n] = L[n][1]
	flash[n] = g.rt
	g.sfx("rift_qte_ok", 2.0)
	g.sfx("rift_radio", 0.0)
	g.vox.say("support")
	var d: Vector3 = g.pl.aim()
	var e: Vector3 = g.pl.eye()
	var far: float = g.core.march(e, d, 90.0)
	var p := e + d * minf(far, 60.0)
	if n in ["supply", "turret"]:   # 落在身邊，不用跑去撿
		p = g.pl.pos + g.pl.fwd() * 7.0
	p = g.core.solid(p, 1.5)
	p.y = g.core.ground(p.x, p.z)
	match n:
		"squad":
			for i in range(8):
				var q: Vector3 = g.pl.pos + Vector3(randf_range(-11, 11), 0, randf_range(-11, 11))
				g.core.army_add(Vector3(q.x, g.core.ground(q.x, q.z) + 130.0 + i * 9.0, q.z), q.x, true)
		"heavy":   # 重裝小隊：三台重裝甲空降到身邊
			for i in range(3):
				var q: Vector3 = g.pl.pos + g.pl.fwd() * 8.0 + Vector3((i - 1) * 4.0, 0, 0)
				g.core.army_skin(g.core.army_add(Vector3(q.x, g.core.ground(q.x, q.z) + 110.0 + i * 8.0, q.z), q.x, true), 1)
		"napalm":   # 燃燒彈帶：從面前往外鋪一條火線，地面續燒六秒
			jobs.append([n, g.pl.pos + g.pl.fwd() * 10.0, 0.0, null, g.pl.fwd()])
		_:
			jobs.append([n, p, 0.0, null])

func step(dt: float, rdt: float) -> void:
	for k in cd:
		cd[k] = maxf(0.0, float(cd[k]) - dt)
	if open and not can_open():
		open = false
	var i := 0
	while i < jobs.size():
		var j: Array = jobs[i]
		var a: float = j[2]
		j[2] = a + dt
		var b: float = j[2]
		var p: Vector3 = j[1]
		var c: Color = L[j[0]][2]
		if b < 2.2:   # 信號光柱
			g.fx.beam(p, p + Vector3(0, 220, 0), c * 1.6, .10 + .10 * b, .05)
		var kill := false
		match j[0]:
			"orbital":
				for k in range(6):
					var at := 2.0 + k * .34
					if a < at and b >= at:
						var q := p + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9)) * (0.0 if k == 0 else 1.0)
						q.y = g.core.ground(q.x, q.z)
						g.fx.beam(q + Vector3(0, 260, 0), q, Color(4, 2, .9), .9, .22)
						g.boom(q + Vector3(0, 1, 0), 13.0, 4.0)
						g.mine += g.core.blast(q, 13.0, 60.0, 30.0, 60.0)
						g.mission.hurt_nest(q, 11.0, 60.0)
						if q.distance_to(g.pl.pos) < 9.0:
							g.pl.blast_hurt(22.0, q)
				kill = b > 4.4
			"napalm":
				var f: Vector3 = j[4]
				for k in range(9):
					var at := 1.2 + k * .10
					var q := p + f * k * 6.0
					q.y = g.core.ground(q.x, q.z)
					if a < at and b >= at:
						g.fx.beam(q + Vector3(0, 90, 0) - f * 20.0, q, Color(4, 1.6, .5), .5, .16)
						g.boom(q + Vector3(0, 1, 0), 7.0, 0.0)
						g.mine += g.core.blast(q, 7.5, 22.0, 18.0, 24.0)
						g.mission.hurt_nest(q, 7.0, 30.0)
						g.deb.mark(q, 4.5, false)
					elif b > at and b < at + 6.0:
						if randf() < dt * 26.0:
							var o := q + Vector3(randf_range(-4, 4), .2, randf_range(-4, 4))
							o.y = g.core.ground(o.x, o.z) + .2
							g.fx.emit(o, Vector3(randf_range(-.6, .6), randf_range(2, 5), randf_range(-.6, .6)), g.C_FLAME * 1.3, randf_range(.6, 1.5), randf_range(.5, .9), .6, 4)
						if int(a * 2.0) != int(b * 2.0):
							g.mine += g.core.blast(q, 5.5, 2.2, 3.0, 1.0)
							if q.distance_to(g.pl.pos) < 4.0 and not g.duel.on:
								g.pl.blast_hurt(4.0, q)
				kill = b > 8.4
			"supply", "turret":
				if a < 1.7 and b >= 1.7:
					g.boom(p, 4.0, -2.0)
					g.core.blast(p, 6.0, 12.0, 20.0, 12.0)
					var n: Node3D = g.world.make_pod() if j[0] == "supply" else g.world.make_turret()
					add_child(n)
					n.position = p
					j[3] = n
				if b < 1.7 and b > 1.1:
					g.fx.emit(p + Vector3(0, (1.7 - b) * 180.0, 0), Vector3(0, -40, 0), Color(3, 1.4, .5), 1.4, .12, 0.0, 1)
				if b >= 1.7 and j[0] == "supply":
					if p.distance_to(g.pl.pos) < 4.2:
						g.pl.hp = 100.0
						g.pl.armor = 100.0
						g.pl.burn = minf(1.0, g.pl.burn + .5)
						g.sfx("rift_qte_best", 2.0)
						kill = true
					kill = kill or b > 40.0
				elif b >= 1.7:
					_turret(j, a, b)
					kill = b > 42.0
		if kill:
			if j[3] != null:
				(j[3] as Node3D).queue_free()
			jobs.remove_at(i)
		else:
			i += 1
	if rdt > 0.0 and open:
		g.pl.sway = g.pl.sway.lerp(Vector2(0, -.05), minf(1.0, rdt * 8.0))

func _turret(j: Array, a: float, b: float) -> void:
	if int(a / .09) == int(b / .09):
		return
	var o: Vector3 = (j[1] as Vector3) + Vector3(0, 1.75, 0)
	var n: Node3D = j[3]
	for id in g.core.near_ids(o, 46.0, 6):
		var i: PackedFloat32Array = g.core.info(id)
		if i[4] in [5.0, 9.0]:
			continue
		var q := Vector3(i[0], i[1], i[2])
		var d := (q - o).normalized()
		if g.core.march(o, d, q.distance_to(o)) < q.distance_to(o) - 2.0:
			continue
		n.get_node("gun").look_at(q, Vector3.UP)
		g.fx.beam(o + d * .9, q, Color(2.6, 1.7, .6), .05, .05, 9.0, 0.0, 2.0)
		g.fx.emit(o + d * 1.0, Vector3.ZERO, Color(3, 2, .8), .4, .05, 0.0, 1)
		g.core.hit(id, 1.1, d * 3.0, .7)
		g.sfx3("rift_ally", o, -7.0, .09)
		return
