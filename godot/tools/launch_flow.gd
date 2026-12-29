extends Node
## 出擊／停機坪冒煙測試（要有畫面，停機坪的虛擬幾何在無畫面模式不會載入）：
## godot/tools/dev_run.sh godot/tools/launch_flow.gd --auto-start=clash　輸出不可有 SCRIPT ERROR，最後要印 LAUNCH OK
var battle
func _ready() -> void:
	battle.gov_on = false
	for i in range(4): await get_tree().process_frame
	var la = battle.launch
	la.begin(true)
	for i in range(3): await RenderingServer.frame_post_draw
	print("停機坪 on=", la.on, " st=", la.st, " 叢集=", la.hg.vg.stats()["clusters"] if la.hg != null and la.hg.vg != null and la.hg.vg.ok else -1)
	if OS.get_environment("OUT") != "": get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT"))
	for k in ["lift", "doors", "ready", "shoot", "arrest", "turn", "down", "parked"]:
		la.state(k)
		for i in range(2): await RenderingServer.frame_post_draw
	print("階段 ", la.st)
	la.release(true)
	for i in range(3): await RenderingServer.frame_post_draw
	print("LAUNCH OK 戰場叢集=", battle.vg.stats()["clusters"])
	get_tree().quit()
