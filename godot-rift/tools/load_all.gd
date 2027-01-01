extends SceneTree
## 載入全部腳本，列出警告：yes c | godot -d --headless --path godot-rift -s res://tools/load_all.gd
func _initialize() -> void:
	for d in ["res://scripts", "res://tools"]:
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				load(d + "/" + f)
	print("LOAD OK")
	quit()
