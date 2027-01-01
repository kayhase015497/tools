extends SceneTree
## 劇情任務全程自動跑到底：--headless --fixed-fps 60 -s res://tools/story_flow.gd -- --rift-auto　印 STORY OK（有跑到結尾）
var g: RiftGame
var last := -1
func _initialize() -> void:
	RiftGame.mode = "story"
	g = (load("res://rift.tscn") as PackedScene).instantiate()
	root.add_child(g)
	current_scene = g
	root.disable_3d = true
func _process(_d: float) -> bool:
	if not is_instance_valid(g):   # 結尾自己回到標題
		print("STORY OK")
		return true
	if g.mission == null:
		return false
	if g.mission.ph != last:
		last = g.mission.ph
		print("STORY 階段 %d 於 %.0f 秒" % [last, g.rt])
	if g.mission.done:
		print("STORY OK %.0f 秒" % g.rt)
		return true
	if g.rt > 1500.0:
		print("STORY 卡在階段 %d" % last)
		return true
	return false
