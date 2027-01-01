extends SceneTree
## 工事碎裂各階段截圖：KIND=wall|pylon|barrier|ruin|girder OUT=前綴 [CLOSE=1]；完好 → 輕傷 → 重擊後數個時刻
var g: RiftGame
var n := 0
var q: Array
var shots := [[0, 0], [1, 2], [2, 16], [2, 150], [3, 30], [3, 95], [3, 260]]   # [打幾下, 之後幾步]
var k := 0
var done_hits := 0
var wait := 0
var cam: Camera3D
func _initialize() -> void:
	RiftGame.mode = "field"
	g = (load("res://rift.tscn") as PackedScene).instantiate()
	root.add_child(g)
func _hit(i: int) -> void:
	var T: Transform3D = q[5]
	var kd := OS.get_environment("KIND")
	var at: Vector3 = {"wall": Vector3(.6, .8, .5), "pylon": Vector3(1.5, .5, 1.3), "barrier": Vector3(.6, .6, .5), "ruin": Vector3(.3, .5, .6), "girder": Vector3(0, .4, .6)}[kd]
	var p := T.origin + T.basis.orthonormalized() * at
	if i == 0:
		g.brk.blast(p, 2.2, 14.0)
	elif i == 1:
		g.boom(p, 4.6)
	else:   # 第三下打對角，看整座倒下
		g.boom(T.origin + T.basis.orthonormalized() * (at * Vector3(-1, 1, 1)), 4.6)
func _process(_d: float) -> bool:
	n += 1
	if n < 4:
		return false
	if n == 4:
		g.set_process(false)
		for b in g.world.breaks:
			if b[0] == OS.get_environment("KIND") and absf((b[1] as Vector3).x) < 200 and (b[1] as Vector3).z > 250:
				q = b
				break
		var T: Transform3D = q[5]
		var f := T.basis.orthonormalized()
		var hi: float = 3.6 if q[0] == "pylon" else 1.1
		cam = Camera3D.new()
		g.add_child(cam)
		var dd := (2.6 if OS.has_environment("CLOSE") else 4.6) * (2.0 if q[0] == "pylon" else 1.0)
		cam.global_position = T.origin + f * Vector3(.6 if OS.has_environment("CLOSE") else 1.8, 0, dd) + Vector3(0, hi + .5, 0)
		cam.look_at(T.origin + f * Vector3(.5, 0, 0) + Vector3(0, hi, 0))
		cam.fov = 62
		cam.make_current()
		g.hud.visible = false
		g.pl.pos = T.origin + f * Vector3(0, 0, 16)
		g.pl.arm_r.visible = false
		g.pl.arm_l.visible = false
		print("BV ", q[0], " ", T.origin)
	if wait > 0:
		wait -= 1
		if wait == 0:
			root.get_texture().get_image().save_png("%s_%d.png" % [OS.get_environment("OUT"), k])
			print("BV %d 剛體 %d 繪製 %d" % [k, g.brk.bodies.size(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
			k += 1
			if k >= shots.size():
				return true
			while done_hits < shots[k][0]:
				_hit(done_hits)
				done_hits += 1
				steps = 0
		return false
	if steps < shots[k][1]:
		root.disable_3d = true
		for i in 1:
			g.fx.update(1.0 / 60.0)
			g.brk.step(1.0 / 60.0)
		steps += 1
	else:
		root.disable_3d = false
		wait = 4
	return false
var steps := 0
