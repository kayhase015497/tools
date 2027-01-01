extends SceneTree
## 場景來回切換：標題 → 平原戰 → 標題 → 舊流程，順便量每幀成本。無畫面約 20 秒，最後印 RIFT SCENE OK
func _initialize() -> void:
	for m in ["field", "story", "field"]:
		change_scene_to_file("res://menu.tscn")
		for k in range(6):
			await process_frame
		if not current_scene is RiftMenu:
			print("沒有回到標題")
			quit(1)
			return
		(current_scene as RiftMenu).go(m)
		for k in range(8):
			await process_frame
		if not current_scene is RiftGame:
			print("沒有進到戰場")
			quit(1)
			return
		var g := current_scene as RiftGame
		g.auto_play = true
		if m == "story":
			g.mission.jump(RiftMission.PUSH2)
		for k in range(240):
			await process_frame
		var t0 := Time.get_ticks_usec()
		for k in range(200):
			g.tick(1.0 / 60.0)
		print("RIFT %s 每幀腳本＋模擬 %.2f ms（蟲 %d、鐵騎 %d）" % [m, (Time.get_ticks_usec() - t0) / 200000.0, g.core.count(), g.core.army_alive()])
		g.pause(true)
		await process_frame
		g.pause(false)
		g._quit()
		for k in range(8):
			await process_frame
	print("RIFT SCENE OK")
	quit()
