extends SceneTree
## 處決連續圖（R48）：環境變數 FIN＝第幾種（RiftMoves.FINISH）、OUT＝輸出前綴、STEP＝每格幾幀
var g: RiftGame
var n := 0
var k := 0
func _initialize() -> void:
	seed(5)
	RiftGame.mode = "field"
	g = (load("res://rift.tscn") as PackedScene).instantiate()
	root.add_child(g)
func _process(_d: float) -> bool:
	n += 1
	var d := g.duel
	if n == 3:
		g.set_process(false)
		root.disable_3d = true
		for i in 60:
			g.tick(1.0 / 60.0)
		g.core.clear()
		var p: Vector3 = g.pl.pos + g.pl.fwd() * 7.0
		p.y = g.core.ground(p.x, p.z) + 1.5
		d.start(g.core.spawn(3, p, Vector3.ZERO))
		d.fin_q = (RiftMoves.FINISH[int(OS.get_environment("FIN"))] as Array).duplicate()
		d.beats = [d.fin_q.pop_front()]
		g.hud.visible = false
		for i in 400:
			g.god = true
			if d.ph == 1:
				g.qte.held = true
			if d.ph == 1 and g.qte.fill > .55:
				break
			g.tick(1.0 / 60.0)
	if n >= 4 and n % 2 == 0:
		if k >= 12 or not d.on:
			return true
		root.disable_3d = false
	if n >= 4 and n % 2 == 1:
		root.get_texture().get_image().save_png("%s_%02d.png" % [OS.get_environment("OUT"), k])
		k += 1
		root.disable_3d = true
		for i in int(OS.get_environment("STEP")):
			g.god = true
			g.qte.held = true
			g.tick(1.0 / 60.0)
	return false
