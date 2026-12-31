extends SceneTree
## 裂谷取景：godot --path . -s res://tools/rift_view.gd -- 輸出夾 標籤 "x,y離地,z,看x,看y,看z" …
func _initialize() -> void:
	var A := OS.get_cmdline_user_args()
	var w := RiftWorld.new()
	root.add_child(w)
	var t0 := Time.get_ticks_msec()
	w.build(int(OS.get_environment("Q")) if OS.has_environment("Q") else 1)
	print("RV build ms ", Time.get_ticks_msec() - t0)
	var c := Camera3D.new()
	c.fov = 78
	c.far = 3000
	w.add_child(c)
	await process_frame
	for i in range(2, A.size()):
		var q := A[i].split(",")
		c.position = Vector3(float(q[0]), w.height(float(q[0]), float(q[2])) + float(q[1]), float(q[2]))
		c.look_at(Vector3(float(q[3]), float(q[4]), float(q[5])))
		for k in range(6):
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/rv_%s%d.png" % [A[0], A[1], i - 1])
	print("RV ok")
	quit()
