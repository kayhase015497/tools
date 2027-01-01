extends SceneTree
## 近看四種蟲與機甲的材質：-- 輸出.png [field|forest]
func _initialize() -> void:
	for a_ in OS.get_cmdline_user_args():
		if a_.begins_with("--rift-level="):
			RiftGame.level = a_.get_slice("=", 1)
	var g: RiftGame = (load("res://rift.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in range(4):
		await process_frame
	g.paused = true
	g.hud.visible = false
	g.pl.visible = false
	g.core.clear()
	g.core.army_clear()
	var o: Vector3 = g.world.start + Vector3(0, 0, -6)
	var X := [[0, -3.3, 0.0], [1, -1.0, .6], [2, 1.6, 0.0], [3, 4.8, -1.5]]
	for q in X:
		var p := o + Vector3(q[1], 0, q[2])
		p.y = g.core.ground(p.x, p.z) + [1.0, 1.3, 1.1, 2.3][q[0]]
		var id: int = g.core.spawn(q[0], p, Vector3.ZERO)
		g.core.place(id, p, Vector3(.55 - q[1] * .1, 0, 1).normalized())
	var s := RiftSam.make(g.world, 0)
	g.add_child(s)
	s.position = o + Vector3(-5.6, 0, 1.0)
	s.position.y = g.core.ground(s.position.x, s.position.z)
	s.rotation.y = .5
	s.pose("guard", 0.0)
	var c := Camera3D.new()
	g.add_child(c)
	c.position = o + Vector3(-.4, 0, 7.4)
	c.position.y = g.core.ground(c.position.x, c.position.z) + 1.9
	c.look_at(o + Vector3(-.2, g.core.ground(o.x, o.z) + 1.2 - o.y, 0))
	c.fov = 62
	c.make_current()
	if OS.has_environment("AT"):   # AT=x,y離地,z,看x,看y離地,看z：取景
		var q := OS.get_environment("AT").split_floats(",")
		c.position = Vector3(q[0], g.core.ground(q[0], q[2]) + q[1], q[2])
		c.look_at(Vector3(q[3], g.core.ground(q[3], q[5]) + q[4], q[5]))
		c.fov = 75
	for i in range(14):
		g._draw_all()
		await process_frame
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
