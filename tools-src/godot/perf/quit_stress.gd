extends Node
var battle
var n := 0
func _process(_d):
	n += 1
	if n == 3: battle.gov_on = false; battle.cam_mode = 1
	if n > int(OS.get_environment("QN")): get_tree().quit() if OS.get_environment("M") == "q" else get_tree().reload_current_scene()
