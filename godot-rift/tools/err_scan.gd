extends SceneTree
## 錯誤掃描：選單 → 平原 → 森林 → 劇情 → 動作展示，各跑一段。搭配 grep ERROR，必須 0 條（除了結束時的 leaked）。建議有畫面跑一次
func _initialize() -> void:
	change_scene_to_file("res://menu.tscn")
	for i in 5: await process_frame
	for q in [["field", "plains"], ["field", "forest"], ["story", "plains"]]:
		RiftGame.mode = q[0]
		RiftGame.level = q[1]
		change_scene_to_file("res://rift.tscn")
		for i in int(OS.get_environment("N") if OS.has_environment("N") else "900"): await process_frame
		print("SCAN ", q)
	change_scene_to_file("res://gallery.tscn")
	for i in 30: await process_frame
	print("SCAN OK")
	quit()
