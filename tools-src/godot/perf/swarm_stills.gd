extends Node
## 蟲群任務宣傳圖佈景：SHOT=1..4、FR=2、OUT=輸出夾、TAG=檔名、PDX=-0.66 PDY=-0.2 PDZ=-0.72（行星方向），用 godot/tools/dev_run.sh 跑
var battle
func d3(on): RenderingServer.viewport_set_disable_3d(get_viewport().get_viewport_rid(), not on)
func alive():
	battle.pl["hull"] = 400.0; battle.pl["shield"] = 100.0; battle.pl["dead"] = false
func near_ships(p: Vector3, n: int) -> Array:
	var L: Array = battle.bigs().filter(func(a): return a.side == 0 and not a.dead and a.kind != "moon")
	L.sort_custom(func(x, y): return x.pos.distance_squared_to(p) < y.pos.distance_squared_to(p)); return L.slice(0, n)
func _ready():
	var sh := int(OS.get_environment("SHOT")); var S = battle
	S.gov_on = false; S.opt["cinematics"] = false; seed(sh * 11 + 5)
	for i in range(4): await get_tree().process_frame
	S.apply_quality(2); S.gov_on = false; S.ui.set_veil(Color.BLACK, 0.0, 0.0); S.cam_mode = 1; d3(false)
	S.cabin.vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	while S.gt < 5.0: alive(); await get_tree().process_frame
	S.swarm.cap = 8000; S.core.swarm_set("cap", 8000.0); S.swarm.t_n = 0.0
	S.next_wave = 9999.0
	var h: Vector3 = S.hss_at; var xz = null
	for a in S.bigs():
		if a.kind == "xzd": xz = a
	for a in S.bigs():
		if a.side == 0: a.sh = 0.0; a.sh_max = 0.0; a.hp = a.hp_max
	S.core.swarm_set("guns", 0.02); S.core.swarm_set("dmg", 0.0)
	var PD: Vector3 = Vector3(OS.get_environment("PDX").to_float(), OS.get_environment("PDY").to_float(), OS.get_environment("PDZ").to_float()).normalized()
	var move := func(a, p: Vector3, at: Vector3): a.pos = p; a.home = p; a.vel = Vector3.ZERO; var d := (at - p).normalized(); a.h = atan2(d.x, d.z); a.p = asin(clampf(d.y, -1, 1)); a.roll = 0.0
	var ships: Array = S.bigs().filter(func(a): return a.side == 0 and not a.dead and a.kind in ["cruis", "ipc"])
	var frigs: Array = S.bigs().filter(func(a): return a.side == 0 and not a.dead and a.kind == "frig")
	print("REN warm ", Time.get_ticks_msec() / 1000)
	print("REN hss ", h, " xzd ", xz.pos, " rad ", xz.rad)
	var C := Camera3D.new(); add_child(C); C.far = 90000.0; C.near = 1.0; C.environment = S.cam.environment; C.attributes = S.cam.attributes; C.compositor = S.cam.compositor
	var put := func(p: Vector3, at: Vector3):
		var pl = S.pl["ship"]; pl.pos = p; pl.q = Basis.looking_at(at - p, Vector3.UP, true).get_rotation_quaternion(); S.pl["pos"] = p if S.pl.has("pos") else p; S.pl["vel"] = (at - p).normalized() * 40.0 if S.pl.has("vel") else null
	var ring := func(c: Vector3, r0: float, r1: float, n: int):   # 球殼狀包圍
		for i in range(n / 40):
			var p: Vector3 = c + FxCore.rdir() * Vector3(1, .7, 1) * randf_range(r0, r1); S.swarm.spawn([3, 0, 2, 3, 1][i % 5], p, 260.0, (c - p).normalized() * 60.0, 40)
	var run := func(sec: float):
		var e: float = S.gt + sec
		while S.gt < e: alive(); await get_tree().process_frame
	var F := int(OS.get_environment("FR"))
	match sh:
		1:   # 駕駛艙：友軍陣線在前方，蟲群迎面壓來
			var f := PD.rotated(Vector3.UP, .34); f.y = -.06; f = f.normalized(); var X := f.cross(Vector3.UP).normalized(); var Y := X.cross(f)
			var p: Vector3 = h + Vector3(-600, 1100, -3800); var c := p + f * 1000.0
			for q in range(5): move.call(ships[q], p + f * [430, 640, 900, 1250, 1600][q] + X * [-150, 175, -300, 380, 30][q] + Y * [-30, 70, 170, 0, 90][q], p + f * 9000.0 + X * [900, -1200, 400, 0, 0][q])
			for q in range(8): move.call(frigs[q], p + f * (420.0 + q * 170) + X * (-260 + (q * 191) % 560) + Y * (-90 + (q * 83) % 270), p + f * 9000.0)
			S.moon_ship.pos -= f * 20000.0; S.spawn_n += 1; put.call(p, p + f * 100.0)
			ring.call(c, 200.0, 900.0, 3600); ring.call(c + f * 900.0, 200.0, 1100.0, 3000)
			await run.call(.5); put.call(p, p + f * 100.0)
			S.swarm.spawn(3, p + f * 230, 150.0, f * -50, 90); S.swarm.spawn(2, p + f * 200, 130.0, f * -50, 40); S.swarm.spawn(4, p + f * 120 - X * 42 + Y * 22, 8.0, f * -40, 1); S.swarm.spawn(1, p + f * 230, 140.0, f * -50, 26)
			await run.call(.15); put.call(p, p + f * 100.0)
		2:   # 駕駛艙：仙舟無畏級被蟲海淹沒
			ring.call(xz.pos, 700.0, 1900.0, 5000)
			await run.call(2.2)
			var b2: Basis = S.basis_of(xz); var p2: Vector3 = xz.pos + b2 * Vector3(-1250, 330, 1750); put.call(p2, xz.pos + Vector3(0, 60, 0))
			var f2: Vector3 = (xz.pos - p2).normalized()
			S.swarm.spawn(3, p2 + f2 * 300, 230.0, f2 * 50, 120); S.swarm.spawn(0, p2 + f2 * 240, 170.0, f2 * 50, 60); S.swarm.spawn(1, p2 + f2 * 260, 180.0, f2 * 60, 24)
			await run.call(.4); put.call(p2, xz.pos + Vector3(0, 60, 0))
		3, 4:
			pass
	if sh >= 3:
		S.pl["ship"].pos = h + Vector3(9000, 0, 9000)
	if sh == 3:   # 遠景：艦隊剪影之後，王蟲自黑暗中浮現
		S._king_arrive(); while S.king == null: alive(); await get_tree().process_frame
		var X := PD.cross(Vector3.UP).normalized(); var Y := X.cross(PD).normalized(); var O := h + Vector3(0, 900, -3500)
		S.swarm.act_t = 99.0; S.swarm.born_t = S.gt - 9.0; S.king.sh = 0.0; S.king.sh_max = 0.0; S.void_q.clear(); await run.call(3.0)
		C.fov = 34.0; C.global_position = O; C.look_at(O + PD * 1000.0 - X * 10.0 + Y * 40.0)
		var kp: Vector3 = O + PD * 1750.0 - X * 10.0 + Y * 190.0
		move.call(S.king, kp, O - Y * 200.0)
		for q in range(5): move.call(ships[q], O + PD * [900, 1150, 760, 1350, 1250][q] + X * [-330, 330, 250, -520, 560][q] + Y * [-150, -120, -205, 40, 130][q], kp)
		for q in range(6): move.call(frigs[q], O + PD * (560.0 + q * 130) + X * (-210 + (q * 173) % 470) + Y * (-150 + (q * 97) % 260), kp)
		S.spawn_n += 1
		ring.call(kp, 380.0, 1500.0, 5200); ring.call(O + PD * 1000.0, 250.0, 700.0, 1400); S.swarm.spawn(3, O + PD * 330.0 + X * 40.0, 190.0, PD * 40.0, 40)
		await run.call(.6)
		move.call(S.king, kp, O - Y * 200.0); S.swarm.act = "beam"; S.swarm.act_t = 1.5; S.swarm.glow = .4; S.swarm.jaw = .8; S.king.sh = 0.0; S.king.sh_max = 0.0
	if sh == 4:   # 第三人稱：整個艦隊被蟲群包住
		var X := PD.cross(Vector3.UP).normalized(); var Y := Vector3.UP; var F4 := X.cross(Y).normalized() * -1.0
		if F4.dot(PD) < 0: F4 = -F4
		S.moon_ship.pos += X * -16000.0
		var O4: Vector3 = h + Vector3(0, 400, 0); var hs = null
		for a in S.bigs(): if a.kind == "hss": hs = a
		move.call(hs, O4 - X * 900.0 + F4 * 100.0 + Y * 260.0, O4 - X * 2400.0 - F4 * 900.0); move.call(xz, O4 + X * 750.0 + F4 * 300.0 - Y * 330.0, O4 + X * 2600.0 - F4 * 900.0)
		for q in range(mini(12, ships.size())): var a := TAU * q / 12.0; var p := O4 + (X * cos(a) * 1150.0 + F4 * sin(a) * 1300.0) + Y * sin(a * 3.0 + 1.0) * 480.0; move.call(ships[q], p, O4 + (p - O4) * 3.0)
		for q in range(mini(20, frigs.size())): var a := TAU * q / 20.0 + .2; var p := O4 + (X * cos(a) * 1900.0 + F4 * sin(a) * 1350.0) + Y * cos(a * 5.0) * 420.0; move.call(frigs[q], p, O4 + (p - O4) * 3.0)
		S.spawn_n += 1
		ring.call(O4, 1000.0, 2500.0, 6900); await run.call(.9)
		C.fov = 47.0; C.global_position = O4 - F4 * 3900.0 + Y * 800.0; C.look_at(O4 + Y * 60.0); S.swarm.spawn(3, C.global_position + F4 * 420.0 - Y * 110.0, 260.0, F4 * 40.0, 60); await run.call(.1)
	var keep = [S.pl["ship"].pos, S.pl["ship"].q]
	for a in S.allies: a.bmcd = 99.0; a.mcd = 99.0
	S.moon_ship.bcd = 999.0
	for q in S.bubbles: (q["node"] as Node3D).queue_free()
	S.bubbles.clear()
	if sh != 2: S.bbeams.clear()
	else: S.bbeams = S.bbeams.slice(0, 5)
	await run.call(.5); S.pl["ship"].pos = keep[0]; S.pl["ship"].q = keep[1]
	S.hud_on = false; S.bhud.visible = false
	for n in S.get_children():
		if n is CanvasLayer and n != S.cine.layer:
			for k in n.get_children():
				if k is Control and k.get_script() != null and String(k.get_script().resource_path).contains("hud"): k.visible = false
	S.swarm.gloom = .52; S.swarm.env.background_energy_multiplier = .52
	if sh >= 3:
		S.set_process(false); S.cabin_hide(); S.cam = C; C.current = true; S.swarm.draw(); S._render_ships()
	print("REN staged ", Time.get_ticks_msec() / 1000)
	S.apply_quality(0); S.gov_on = false; get_viewport().scaling_3d_scale = 1.0
	if sh < 3: S.cabin.vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	d3(true)
	if sh < 3:
		var pp: Vector3 = S.pl["ship"].pos; var qq = S.pl["ship"].q; Engine.time_scale = .05
		for i in range(4): alive(); S.pl["ship"].pos = pp; S.pl["ship"].q = qq; await get_tree().process_frame
		S.set_process(false)
	for i in range(F): await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/swarm_%d_%s.png" % [OS.get_environment("OUT"), sh, OS.get_environment("TAG")]); print("REN ok ", Time.get_ticks_msec() / 1000, " ", sh, " ", S.core.swarm_stats()[0], " ", get_viewport().size); get_tree().quit()
