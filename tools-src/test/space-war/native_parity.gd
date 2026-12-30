# C++ 與 GDScript 數值對照：飛彈軌跡、艦隊姿態、砲彈命中
extends Node
var battle
func _ready() -> void:
	for i in range(200): await get_tree().process_frame
	battle.bpaused = true
	var b = battle
	b._core_sync()
	var c = ClassDB.instantiate("BattleCore")
	var kd := PackedFloat32Array()
	for kind in b.fleets:
		var ce: Vector3 = b.fleets[kind]["center"]
		kd.append_array([float(b.fleets[kind]["sc"]), ce.x, ce.y, ce.z])
	c.set_kinds(kd)
	var ks: Array = b.fleets.keys()
	for i in range(b.core_n): b.cb_fix[i * 8 + 3] = ks.find(b.core_ships[i].kind)
	c.sync(b.cb_pos, b.cb_vel, b.cb_ang, b.cb_aux, b.cb_fix, b.cb_t, b.gt, b.core_n, -1, -1, -1)
	c.set_basis(b.pl["ship"].slot, Basis(b.pl["ship"].q))
	# 姿態
	var r: Array = c.pack_ships(1024, 16384)
	var worst := 0.0
	var cnt := {}
	for i in range(b.core_n):
		var s = b.core_ships[i]
		if s.hidden or b.cb_aux[i].z < 0.5: continue
		var ki := ks.find(s.kind)
		var at: int = r[1][ki] + cnt.get(ki, 0)
		cnt[ki] = cnt.get(ki, 0) + 1
		var csc: float = b.fleets[s.kind]["sc"]
		var bs: Basis = b.basis_of(s) * (csc * s.k)
		var o: Vector3 = s.pos - bs * (b.fleets[s.kind]["center"] as Vector3)
		var e := [bs.x.x, bs.y.x, bs.z.x, o.x, bs.x.y, bs.y.y, bs.z.y, o.y, bs.x.z, bs.y.z, bs.z.z, o.z, csc * s.k, float(s.id % 97) / 97.0]
		for q in range(14): worst = maxf(worst, absf(e[q] - r[0][at * 16 + q]) / maxf(1.0, absf(e[q])))
	print("EQ 姿態 ", b.core_n, " 艘 最大相對誤差 ", worst)
	# 飛彈
	var ms: Array = []
	var core = b.core
	b.core = null
	var tg: Array = b.enemies.filter(func(s): return not s.dead)
	for i in range(60):
		var m = b.BShot.new()
		m.homing = true
		m.vls = i % 2 == 0
		m.pos = b.allies[i % b.allies.size()].pos
		m.up = Vector3(0.1 * sin(i), 1, 0.1 * cos(i)).normalized()
		m.fwd = m.up
		m.vel = m.up * 130.0
		m.spd = 130.0
		m.life = 18.0 if m.vls else 9.0
		m.t1 = 0.7
		m.cold = 130.0
		m.dv = Vector3(3, 0, 1)
		m.side = 0
		m.tgt = tg[i % tg.size()]
		m.src = b.allies[0]
		m.w = 6.0
		m.len = 40.0
		ms.append(m)
		c.missile(m.pos, m.vel, m.fwd, PackedFloat32Array([m.life, 1.0, m.w, 40.0, 130.0, 0.7, 130.0, 0, m.tgt.id, 1.0 if m.vls else 0.0, 0.0]), Color.WHITE, m.up, m.dv, m.src)
	var hp0: Array = tg.map(func(s): return s.hp)
	var far := 0.0
	var hg := 0
	var hc := 0
	for st in range(400):
		for i in range(ms.size() - 1, -1, -1):
			var tt = ms[i].tgt
			tt.sh = 1e9
			if not b._step_missile(ms[i], 1.0 / 60.0):
				if ms[i].life > 0.0: hg += 1
				ms.remove_at(i)
		for h in c.step(1.0 / 60.0):
			if int(h[0]) == -3: hc += 1
		if st % 40 == 39:
			var bf: PackedFloat32Array = c.trail_buffer(3000)
			var pc: Array = []
			for i in range(c.trail_count()): pc.append(Vector3(bf[i * 16 + 3], bf[i * 16 + 7], bf[i * 16 + 11]) + Vector3(bf[i * 16], bf[i * 16 + 4], bf[i * 16 + 8]) * 0.5)
			for m in ms:
				var d := 1e9
				for p in pc: d = minf(d, p.distance_to(m.pos))
				far = maxf(far, d)
			print("EQ 飛彈 步", st + 1, " 剩 ", ms.size(), "/", c.trail_count(), " 命中 ", hg, "/", hc, " 最大位置差 %.3f m" % far)
	# 砲彈
	c.clear()
	b._build_grid()
	var same := 0
	var hit := 0
	for i in range(3000):
		var a: Vector3 = b.allies[randi() % b.allies.size()].pos + Vector3(randf_range(-900, 900), randf_range(-900, 900), randf_range(-900, 900))
		var t = tg[randi() % tg.size()]
		var dir: Vector3 = (t.pos + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * t.rad * 1.3 - a).normalized()
		var h: Array = b._hit_test(a, a + dir * 1500.0, 0)
		c.fire(a, dir, 1500.0, 1.0, 0, 1.0, 1.0, Color.WHITE, 5.0, null)
		var e: Array = c.step(1.0).filter(func(x): return int(x[0]) >= 0)
		c.clear()
		if not h.is_empty(): hit += 1
		if h.is_empty() == e.is_empty() and (h.is_empty() or b.core_ships[int(e[0][0])] == h[0]): same += 1
	print("EQ 砲彈 3000 發 命中 ", hit, " 結果相同 ", same)
	# 轉向：連續 200 步
	var sd := 0.0
	for i in range(80):
		var s = b.BShip.new()
		s.pos = Vector3(randf_range(-3000, 3000), randf_range(-900, 900), randf_range(-3000, 3000))
		s.h = randf_range(-3, 3)
		var t2 = tg[randi() % tg.size()]
		var hp3 := Vector3(s.h, 0, 0)
		var q: Vector3 = s.pos
		for k in range(200):
			var near: bool = s.pos.distance_to(t2.pos) < 260.0
			b.turn_toward(s, b.lead_point(s.pos, t2, 1300.0), 1.0 / 60.0, 1.7)
			b.move_fwd(s, 105.0 * (0.9 if near else 1.0), 1.0 / 60.0)
			var o: Transform3D = c.steer(q, hp3, t2.pos, t2.vel, Vector4(1300.0, 1.7, 105.0, 1.0 / 60.0))
			hp3 = o.basis.x
			q = o.origin
		sd = maxf(sd, q.distance_to(s.pos))
	print("EQ 轉向 80 架 200 步 最大位置差 %.4f m" % sd)
	# 大艦排斥：同一組重疊的艦，兩邊各跑 20 幀
	b.core = null
	var caps: Array = (b.allies + b.enemies).filter(func(x): return not x.dead and x.hp_max > 1000.0 and x != b.moon_ship).slice(0, 40)
	b.allies = caps.filter(func(x): return x.side == 0)
	b.enemies = caps.filter(func(x): return x.side == 1)
	b.moon_ship = null
	caps = b.allies + b.enemies
	for x in caps: x.pos = Vector3(randf_range(-700, 700), randf_range(-300, 300), randf_range(-700, 700))
	var p0: Array = caps.map(func(x): return x.pos)
	var pos := PackedVector3Array(p0)
	var z := PackedVector3Array()
	z.resize(caps.size())
	var fx := PackedFloat32Array()
	for x in caps: fx.append_array([x.rad * 0.9, 1.0, x.side, 0, 0, x.rad, x.id])
	for f in range(20):
		b.tick_n = f
		b._separate_caps()
		var mv: PackedFloat32Array = c.sync(pos, z, z, z, fx, caps.size(), f, -1, -1)
		for i in range(0, mv.size(), 4): pos[int(mv[i])] = Vector3(mv[i + 1], mv[i + 2], mv[i + 3])
	var md := 0.0
	var tot := 0.0
	for i in range(caps.size()):
		md = maxf(md, pos[i].distance_to(caps[i].pos))
		tot = maxf(tot, pos[i].distance_to(p0[i]))
	print("EQ 排斥 ", caps.size(), " 艘 推開最多 %.0f m 兩邊最大差 %.3f m" % [tot, md])
	get_tree().quit()
