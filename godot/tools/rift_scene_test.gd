extends SceneTree
## 場景來回切換：標題 → 裂谷 → 標題 → 裂谷，順便量裂谷的腳本每幀成本。無畫面，約 20 秒，最後印 RIFT SCENE OK
func _initialize() -> void:
	for i in range(2):
		change_scene_to_file("res://battle.tscn")
		for k in range(12):
			await process_frame
		current_scene.menu_scene("rift")
		for k in range(6):
			await process_frame
		current_scene.ui.sel_mode = "rift"
		current_scene.ui._on_go()
		for k in range(6):
			await process_frame
		if not current_scene is RiftGame:
			print("沒有進到裂谷")
			quit(1)
			return
		var g := current_scene as RiftGame
		g.auto_play = true
		g.mission.jump(RiftMission.PUSH2)
		for k in range(240):
			await process_frame
		var t0 := Time.get_ticks_usec()
		for k in range(200):
			g.tick(1.0 / 60.0)
		print("RIFT 每幀腳本＋模擬 %.2f ms（蟲 %d、鐵騎 %d）" % [(Time.get_ticks_usec() - t0) / 200000.0, g.core.count(), g.core.army_alive()])
		g.pause(true)
		await process_frame
		g.pause(false)
		g._quit()
		for k in range(8):
			await process_frame
		if current_scene is RiftGame or current_scene == null:
			print("沒有回到標題")
			quit(1)
			return
	print("RIFT SCENE OK")
	quit()
