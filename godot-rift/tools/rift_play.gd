extends SceneTree
## 裂谷陸戰自動測試：--headless --fixed-fps 30 -s res://tools/rift_play.gd -- [--rift-phase=N] [--rift-auto] SEC=秒 SHOT=夾 AT=秒,秒
var game: RiftGame
var fr := 0
var last := -9
var ats: Array = []
func _initialize() -> void:
	for a_ in OS.get_cmdline_user_args():
		if a_.begins_with("--rift-level="):
			RiftGame.level = a_.get_slice("=", 1)
		if a_.begins_with("--rift-mode="):
			RiftGame.mode = a_.get_slice("=", 1)
	ats = Array(OS.get_environment("AT").split(",", false))
	game = (load("res://rift.tscn") as PackedScene).instantiate()
	root.add_child(game)
func _process(_d: float) -> bool:
	fr += 1
	var s := game.rt
	if DisplayServer.get_name() != "headless":   # 只在快要拍照時才算圖
		root.disable_3d = ats.is_empty() or s < float(ats[0]) - .16
	if game.mission != null and game.mission.ph != last:
		last = game.mission.ph
		print("RP phase %d at %.1fs army=%d score=%d hp=%.0f" % [last, s, game.core.army_alive(), game.score, game.pl.hp])
	if OS.has_environment("DUEL") and fr == 20:   # 直接開打：驗格鬥演出
		var p: Vector3 = game.pl.pos + game.pl.fwd() * 9.0
		p.y = game.core.ground(p.x, p.z) + 2.0
		var id: int = game.core.spawn(int(OS.get_environment("DUEL")), p, Vector3.ZERO)
		game.duel_begin(id)
	if fr % 300 == 0:
		print("RP t=%.0f ph=%d n=%d army=%d score=%d hp=%.0f mine=%.0f core=%.2fms z=%.0f duel=%s" % [s, last, game.core.count(), game.core.army_alive(), game.score, game.pl.hp, game.mine, game.core_ms, game.pl.pos.z, game.duel.on])
	if not ats.is_empty() and s >= float(ats[0]):
		var n: String = ats.pop_front()
		root.get_texture().get_image().save_png("%s/rp_%s.png" % [OS.get_environment("SHOT"), n])
	if s > float(OS.get_environment("SEC")):
		print("RP ok")
		return true
	return false
