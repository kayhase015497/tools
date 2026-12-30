extends Node
## 固定場景的繪製成本：12 艘受損大艦在前、30 艘在後，量顯示卡毫秒、叢集與三角形（改 vgeo／hull_struct／船艦著色器後比對用，要有畫面）
## TAG=名稱 OUT=資料夾 godot/tools/dev_run.sh godot/tools/perf_fleet.gd --auto-start=clash
var battle
func _ready() -> void:
	battle.gov_on = false
	for i in range(4): await get_tree().process_frame
	while not battle.hst.ready_: await get_tree().process_frame
	battle.set_process(false); battle.set_physics_process(false); battle.bhud.visible = false; battle.ui.set_veil(Color.BLACK, 0.0, 0.0)
	for l in [battle.allies, battle.enemies]:
		for s in l: s.dead = true
	battle.allies.clear(); battle.enemies.clear(); battle.pl["ship"].hidden = true
	seed(5)
	var O := Vector3(0, 26000, 0)
	var ks := ["whale", "ipc", "cruis"]
	var L: Array = []
	for i in range(12): L.append(battle.mk_ship(ks[i % 3], O + Vector3((i % 4 - 1.5) * 420, (i / 4 - 1) * 260, 700 + (i / 4) * 500 + (i % 4) * 60), .6 + i * .1, 1.0 if i % 3 == 0 else 2.0))
	for i in range(30): L.append(battle.mk_ship(ks[i % 3], O + Vector3((i % 6 - 2.5) * 600, (i / 6 - 2) * 300, -900 - (i % 5) * 300), .6 + i * .1, 1.0 if i % 3 == 0 else 2.0))
	for s in L:
		s.sh = 0.0
		var e: Vector3 = battle.hull_ext(s) / .46
		var bs: Basis = battle.basis_of(s)
		for i in range(5):
			var a := .3 + i * 1.2
			var ax: Vector3 = s.pos + bs.z * e.z * (i / 5.0 - .4)
			var p: Vector3 = ax + bs * Vector3(cos(a), sin(a), 0) * e.x
			battle.damage(s, 500.0, p, null, (ax - p).normalized())
		for i in range(6): battle.gt += .1; battle.damage(s, 40.0, s.pos + bs * Vector3(5, e.y, e.z * (i / 6.0 - .4)), null)
	var c := Camera3D.new(); add_child(c); c.fov = 60.0; c.far = 90000.0; c.near = 1.0; c.environment = battle.cam.environment; c.attributes = battle.cam.attributes; c.compositor = battle.cam.compositor
	c.global_position = O; c.look_at(O + Vector3(0, 0, 1000)); c.current = true; battle.cam = c
	var vp := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	var ms: Array = []; var cpu: Array = []
	for i in range(16):
		await get_tree().create_timer(.02).timeout
		var t := Time.get_ticks_usec(); battle._core_sync(); battle._render_ships(); cpu.append((Time.get_ticks_usec() - t) / 1000.0)
		await RenderingServer.frame_post_draw
		if i > 6: ms.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	ms.sort(); cpu.sort(); var tri := 0
	for k in battle.hst.guts: tri += battle.hst.guts[k]["mm"].visible_instance_count * (battle.hst.guts[k]["mesh"] as Mesh).surface_get_array_index_len(0) / 3
	print("PERF ", OS.get_environment("TAG"), " gpu ms=%.0f" % ms[2], " 準備 ms=%.2f" % cpu[5], " 叢集=", battle.vg.stats()["clusters"], " 骨架三角=", tri)
	get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + "/gp_" + OS.get_environment("TAG") + ".png")
	var m := func(n: String) -> void:
		var a: Array = []
		for i in range(4):
			await RenderingServer.frame_post_draw
			if i > 1: a.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		a.sort(); print("  %s gpu ms=%.0f" % [n, a[0]])
	if OS.get_environment("SPLIT") != "":   # 逐項關閉，看誰最花時間
		await m.call("基準")
		var all: Array = battle.vg._draws.filter(func(d): return d["kind"] in ["whale", "ipc", "cruis"])
		var par := func(n: String, v: Variant) -> void:
			for d in all: ((d["mesh"] as Mesh).surface_get_material(0) as ShaderMaterial).set_shader_parameter(n, v)
		for d in all: d["k0"] = ((d["mesh"] as Mesh).surface_get_material(0) as ShaderMaterial).get_shader_parameter("near_k")
		par.call("near_k", 0.0); await m.call("關近距離細節")
		for d in all: ((d["mesh"] as Mesh).surface_get_material(0) as ShaderMaterial).set_shader_parameter("near_k", d["k0"])
		battle.hst.live.clear()
		var st := {}
		for l in L: st[l] = l.st; l.st = {}
		battle._core_sync(); battle._render_ships(); await m.call("全部用一般版外殼")
		var ws := {}
		for l in L: ws[l] = l.wslot; l.wslot = 0
		battle._core_sync(); battle._render_ships(); await m.call("一般版、無彈孔紀錄")
		var flat := Shader.new(); flat.code = (load("res://shaders/vg_ship.gdshader") as Shader).code.replace('#include "res://shaders/hull_surface.gdshaderinc"', "varying float v_seed; varying flat float v_dmg; varying flat float v_id; varying vec4 v_col; varying vec3 v_lp; varying vec3 v_mp; varying vec3 v_ln;\nvoid fragment() { ALBEDO = vec3(0.4); }")
		var keep := {}
		for d in all:
			var mt := (d["mesh"] as Mesh).surface_get_material(0) as ShaderMaterial
			keep[mt] = mt.shader; mt.shader = flat
		await m.call("外殼改純灰（只剩幾何＋光照）")
		for mt in keep: mt.shader = keep[mt]
	for d in battle.vg._draws: RenderingServer.instance_set_visible(d["inst"], false)
	for k in battle.hst.guts: battle.hst.guts[k]["mm"].visible_instance_count = 0
	ms.clear()
	for i in range(8):
		await RenderingServer.frame_post_draw
		if i > 2: ms.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	ms.sort(); print("沒有船 gpu ms=%.0f" % ms[1]); get_tree().quit()
