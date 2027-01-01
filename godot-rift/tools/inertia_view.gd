extends SceneTree
## 隊友慣性連續圖（R49）：ACTS＝要拍的動作編號（rift.hpp A_*，逗號分隔），每個 12 格；111＝拉同伴起來；OUT＝輸出前綴。實戰裡抓到第一個就拍
var g: RiftGame
var n := 0
var k := 0
var who := -1
var left: Array = []
var cam: Camera3D
func _initialize() -> void:
	seed(7)
	RiftGame.mode = "field"
	g = (load("res://rift.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for a in OS.get_environment("ACTS").split(","):
		left.append(int(a))
func run(t: int) -> void:
	for i in t:
		g.tick(1.0 / 60.0)
		g.god = true
func _process(_d: float) -> bool:
	n += 1
	if n == 3:
		g.set_process(false)
		root.disable_3d = true
		run(400)
		g.hud.visible = false
		cam = Camera3D.new()
		g.add_child(cam)
		cam.fov = 42
	if n >= 4 and n % 2 == 0:
		root.disable_3d = true
		if who < 0:
			if left.is_empty():
				return true
			for _i in 4200:
				run(1)
				for m in 80:
					var q: PackedFloat32Array = g.core.army_info(m)
					if not q.is_empty() and (int(q[4]) == 8 and int(q[7]) in left or int(q[4]) == 11 and 111 in left) and Vector2(q[0] - g.pl.pos.x, q[2] - g.pl.pos.z).length() < 70:
						who = m
				if who >= 0:
					break
			if who < 0:
				print("沒抓到 ", left)
				return true
			var I: PackedFloat32Array = g.core.army_info(who)
			if OS.has_environment("CLEAN"):   # 清掉蟲，看得清楚動作
				g.core.clear()
				g.core.set_aggr(0.0)
				cam.fov = 30
			left.erase(111 if int(I[4]) == 11 else int(I[7]))
			print("拍 ", RiftMotion.ACTS[int(I[7])][0] if int(I[7]) < RiftMotion.ACTS.size() else "hero")
			var f := Vector3(sin(I[6]), 0, cos(I[6]))
			var p := Vector3(I[0], I[1] + .9, I[2]) + f * 1.6
			cam.global_position = p + f.cross(Vector3.UP) * 6.0 + Vector3(0, .8, 0)
			cam.global_position.y = maxf(cam.global_position.y, g.core.ground(cam.global_position.x, cam.global_position.z) + .8)
			cam.look_at(p)
			cam.make_current()
		else:
			run(maxi(1, int(OS.get_environment("STEP")) if OS.has_environment("STEP") else 5))
		g.pl.arm_l.visible = false
		g.pl.arm_r.visible = false
		cam.make_current()
		g._draw_all()
		root.disable_3d = false
	if n >= 4 and n % 2 == 1 and who >= 0:
		root.get_texture().get_image().save_png("%s_%03d.png" % [OS.get_environment("OUT"), k])
		k += 1
		if k % 12 == 0:
			who = -1
	return false
