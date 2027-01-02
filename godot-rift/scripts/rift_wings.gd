class_name RiftWings
extends RefCounted
## 蟲翅膀的聲音（R97）：最近的六隻小蟲、兩隻大蟲各掛一個振翅循環，跟著牠們跑、有都卜勒；貼身掠過另有咻聲。落地收翅就停
const N := [6, 2]
var g: RiftGame
var v: Array = []               # [播放器, 大小, 蟲編號, 上次位置, 上次距離, 音量, 基準音高]
var pick_t := 0.0
var passed := {}
var sit := {}
var ear_t := 4.0
var dive_t := 5.0
var dives: Array = []
func setup(g_: RiftGame) -> void:
	g = g_
	for b in 2:
		for i in N[b]:
			var s := g._stream(["w_small", "w_big"][b])
			if s == null:
				return
			var p := AudioStreamPlayer3D.new()
			p.stream = s
			p.bus = "SFX"
			p.unit_size = [4.5, 9.0][b]
			p.max_distance = [45.0, 90.0][b]
			p.attenuation_filter_cutoff_hz = 7000.0
			p.volume_db = -60.0
			g.add_child(p)
			v.append([p, b, -1, Vector3.ZERO, 99.0, 0.0, randf_range(.9, 1.12)])
func step(dt: float) -> void:
	if v.is_empty() or dt <= 0.0:
		return
	var e := g.pl.eye() if not g.duel.on else g.duel.sam.global_position
	pick_t -= dt
	ear_t -= dt
	dive_t -= dt
	if dive_t <= 0.0 and not g.duel.on:   # 每隔幾秒挑一隻從頭邊呼嘯而過
		dive_t = randf_range(3.5, 8.0)
		for id in g.core.near_ids(e, 40.0, 48):
			var I: PackedFloat32Array = g.core.info(id)
			var x := Vector3(I[0], I[1], I[2])
			var b := 1 if I[3] >= 3.0 else 0
			if x.distance_to(e) < 9.0:
				continue
			var sd := (e - x).cross(Vector3.UP).normalized() * (1.0 if randf() < .5 else -1.0)
			var to: Vector3 = e + sd * [1.5, 3.4][b] + Vector3(0, [.5, 1.6][b], 0)
			if g.core.swoop(id, to, [13.0, 11.0][b]):
				dives.append([id, b, to, 4.0])
				break
	for i in range(dives.size() - 1, -1, -1):   # 咻聲最響的地方在檔案中段：提早約半秒播，剛好在掠過耳邊時最大聲
		var D: Array = dives[i]
		D[3] = float(D[3]) - dt
		var I: PackedFloat32Array = g.core.info(D[0])
		if I.is_empty() or float(D[3]) <= 0.0 or I[4] != 0.0:
			dives.remove_at(i)
		elif Vector3(I[0], I[1], I[2]).distance_to(D[2]) < [6.0, 6.8][D[1]]:
			g.sfx3(["w_pass_s", "w_pass_b"][D[1]], D[2], [0.0, 2.0][D[1]], .1)
			if randf() < .5:
				g.sfx("w_ear", -5.0)
			passed[D[0]] = g.rt + 2.5
			dives.remove_at(i)
	if pick_t <= 0.0:
		pick_t = .25
		var want := [[], []]
		for id in g.core.near_ids(e, 60.0, 48):
			var I: PackedFloat32Array = g.core.info(id)
			var b := 1 if I[3] >= 3.0 else 0
			if I[12] < .5:
				sit[id] = true
			elif sit.has(id):   # 從地上振翅起飛
				sit.erase(id)
				g.sfx3("w_takeoff", Vector3(I[0], I[1], I[2]), -4.0, .2)
			if I[12] > .5 and (want[b] as Array).size() < N[b]:
				(want[b] as Array).append(id)
		for q in v:
			if not (want[q[1]] as Array).has(q[2]):
				q[2] = -1
			(want[q[1]] as Array).erase(q[2])
		for q in v:
			if q[2] < 0 and float(q[5]) < .05 and not (want[q[1]] as Array).is_empty():
				q[2] = (want[q[1]] as Array).pop_front()
				var I: PackedFloat32Array = g.core.info(q[2])
				q[3] = Vector3(I[0], I[1], I[2])
				q[4] = (q[3] as Vector3).distance_to(e)
				(q[0] as AudioStreamPlayer3D).play(randf() * 2.0)
	for q in v:
		var p: AudioStreamPlayer3D = q[0]
		var I := PackedFloat32Array()
		if q[2] >= 0:
			I = g.core.info(q[2])
			if I.is_empty() or I[12] < .5:
				q[2] = -1
		q[5] = move_toward(float(q[5]), 1.0 if q[2] >= 0 else 0.0, dt * 5.0)
		if q[2] >= 0:
			var x := Vector3(I[0], I[1], I[2])
			var d := x.distance_to(e)
			var vr := clampf((d - float(q[4])) / dt, -40.0, 40.0)   # 遠離＝正
			p.global_position = x
			p.pitch_scale = maxf(.05, float(q[6]) * (1.0 - vr * .011) * (1.12 if I[4] in [1.0, 2.0] else 1.0) * lerpf(1.0, g.slowmo.bend, .9))
			if vr > 1.2 and float(q[4]) < [7.0, 12.0][q[1]] and g.rt > float(passed.get(q[2], 0.0)):   # 剛從身邊掠過
				passed[q[2]] = g.rt + 2.5
				g.sfx3(["w_pass_s", "w_pass_b"][q[1]], x, [-3.0, 1.0][q[1]], .16)
				if d < 2.2 and ear_t <= 0.0:
					ear_t = randf_range(6.0, 12.0)
					g.sfx("w_ear", -5.0)
			q[4] = d
			q[3] = x
		p.volume_db = linear_to_db(maxf(.001, float(q[5]))) + [-3.0, 1.0][q[1]]
		if float(q[5]) <= .01 and p.playing:
			p.stop()
	if passed.size() > 200:
		passed.clear()
		sit.clear()
