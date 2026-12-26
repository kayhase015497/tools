extends Node
var battle
var n := 0
var out := ""
func _process(_d: float) -> void:
	n += 1
	if battle.pl.has("hull"): battle.pl["hull"] = 300.0
	if n % 900 == 0:
		var hp := [0.0, 0.0]
		for s in battle.allies: hp[0] += s.hp
		for s in battle.enemies: hp[1] += s.hp
		out += " | %d秒 友%d 敵%d 血量比 %.2f" % [n / 60, battle.allies.size(), battle.enemies.size(), hp[0] / maxf(hp[1], 1.0)]
	if n >= 3600:
		print("FH ", battle.core != null, " 擊落 ", battle.kills, out)
		get_tree().quit()
