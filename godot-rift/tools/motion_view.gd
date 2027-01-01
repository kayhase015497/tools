extends SceneTree
## 動作庫截圖：CLIPS=名稱:秒,… OUT=前綴
var g: RiftGallery
var q: PackedStringArray
var n := 0
var k := 0
func _initialize() -> void:
	q = OS.get_environment("CLIPS").split(",")
	g = (load("res://gallery.tscn") as PackedScene).instantiate()
	root.add_child(g)
func _process(_d: float) -> bool:
	n += 1
	if n % 5 == 1:
		if k >= q.size():
			return true
		g.play(RiftMotion.names.find(q[k].get_slice(":", 0)))
		g.t = float(q[k].get_slice(":", 1))
		g.paused = true
		g.yaw = 1.2
		g.org = Vector3(1e6, 0, 0)
	elif n % 5 == 0:
		root.get_texture().get_image().save_png("%s_%02d.png" % [OS.get_environment("OUT"), k])
		k += 1
	return false
