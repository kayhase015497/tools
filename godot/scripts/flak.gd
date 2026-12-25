class_name Flak
extends RefCounted
## 防空彈幕（Build 50，移植自網頁 v3 build 57 的 sw-flak.js）
## 每艘艦 4～20 座砲塔，各自咬住一架敵機連發掃射：起頭偏、逐漸收斂到目標身上，末端空炸；目標死亡或飛出射程才換人。
## 曳光彈只在顯示卡上飛；打 NPC 依命中率結算，打玩家用真正的砲彈（躲得掉）。

const N := {"frig": 4, "cruis": 9, "ipc": 9, "cap": 12, "hss": 18, "xzd": 20, "moon": 18, "whale": 7}
const R := {"frig": 1900.0, "cruis": 2400.0, "ipc": 2400.0, "cap": 2600.0, "hss": 2800.0, "xzd": 3000.0, "moon": 5600.0, "whale": 2000.0}
const DMG := [26.0, 17.0]
const HIT := [0.008, 0.016]
const GAP := 0.055

class Turret:
	var a := 0.0
	var b := 0.0
	var c := 0.0
	var tg = null
	var n := 0
	var m := 0
	var cd := 0.0
	var e := 1.0
	var ax := 0.0
	var ay := 0.0

var bt            # battle.gd
var fx: FxCore
var tokens := 0.0
var density := 1.0
var shown := 0
var hits := 0

func tick(dt: float) -> void:
	tokens = minf(320.0, tokens + dt * 9000.0 * density)

func _init_ship(s) -> Array:
	var n: int = N.get(s.kind, 4)
	var out: Array = []
	for i in range(n):
		var t := Turret.new()
		t.a = (-1.0 if (i >> 1) % 2 == 1 else 1.0) * randf_range(0.35, 0.8)
		t.b = (-1.0 if i % 2 == 1 else 1.0) * randf_range(0.55, 0.9)
		t.c = lerpf(-0.75, 0.75, float(i) / float(maxi(n - 1, 1)))
		t.cd = randf() * 1.5
		out.append(t)
	return out

func _scan(s, foes: Array, rng_: float) -> void:   # 最近的 7 架
	var out: Array = []
	var r2 := rng_ * rng_
	var sp: Vector3 = s.pos
	for e in foes:
		if e.dead or e.d["cls"] != "fgt" or (e.is_player and bt.pl["dead"]):
			continue
		var d: float = sp.distance_squared_to(e.pos)
		if d > r2:
			continue
		var j := out.size()
		if j >= 7:
			if d >= float(out[6][0]):
				continue
			out.pop_back()
			j = 6
		while j > 0 and float(out[j - 1][0]) > d:
			j -= 1
		out.insert(j, [d, e])
	s.fl_c = out

func step(s, foes: Array, dt: float) -> void:
	if s.fl.is_empty():
		s.fl = _init_ship(s)
		s.fl_t = randf() * 0.4
	var few := foes.size() < 5
	var rng_: float = float(R.get(s.kind, 1800.0)) + (0.0 if s.kind == "moon" else s.rad * 0.5) + (3000.0 if few else 0.0)
	s.fl_t -= dt
	if s.fl_t <= 0.0:
		s.fl_t = randf_range(0.34, 0.5)
		_scan(s, foes, rng_)
	var C: Array = s.fl_c
	var side: int = s.side
	var spec: Dictionary = s.d["flak"]
	var col: Color = spec["col"]
	var cam_p: Vector3 = bt.cam.global_position
	var bas := Basis()
	var ext := Vector3.ZERO
	var ready := false
	var cnt: int = s.fl.size()
	for i in range(cnt):
		var t: Turret = s.fl[i]
		t.cd -= dt
		for rep in range(3):   # 遠處的艦每隔幾幀才算一次，一次補打累積的發數
			if t.cd > 0.0:
				break
			var e = t.tg
			if t.n <= 0:
				if e != null and (e.dead or e.pos.distance_squared_to(s.pos) > rng_ * rng_ * 1.15):
					e = null
				if e == null:
					if C.is_empty():
						t.cd = randf_range(0.2, 0.5)
						t.tg = null
						continue
					e = C[int(i / 3.0) % C.size()][1]
					t.e = 1.0
				t.tg = e
				t.n = 12 + randi() % 14
				t.m = t.n
				t.e = maxf(0.42, t.e)
				var q := randf() * TAU
				t.ax = cos(q)
				t.ay = sin(q)
				if cam_p.distance_squared_to(s.pos) < 3.0e7:
					bt.sfx_play("blaster" if side == 0 else "enemy_blaster", s.pos, -6.0, 0.06, 400.0)
			if e == null or e.dead:
				t.n = 0
				t.tg = null
				t.cd = randf_range(0.15, 0.5)
				continue
			if not ready:
				ready = true
				bas = bt.basis_of(s)
				ext = bt.hull_ext(s)
			var g: Vector3
			if s.kind == "moon":
				g = s.pos + ((e.pos - s.pos).normalized() + Vector3(t.a, t.b, t.c) * 0.22).normalized() * s.rad * 1.01
			else:
				g = s.pos + bas * Vector3(t.a * ext.x, t.b * ext.y, t.c * ext.z)
			var real: bool = e.is_player and t.n % 6 == 0
			var bs: float = float(spec["bs"]) * (1.0 if real else 1.9)
			var aim: Vector3 = bt.lead_point(g, e, bs)
			var dist := aim.distance_to(g)
			var dir := (aim - g) / maxf(dist, 0.001)
			var sd := Vector3(-dir.z, 0.0, dir.x).normalized()
			var err := t.e * dist * 0.075 + 4.0
			var w := t.n * 0.55
			aim += sd * err * (t.ax + 0.35 * sin(w)) + Vector3.UP * err * (t.ay + 0.35 * cos(w))   # 火線沿一個方向掃到目標身上
			t.e *= 0.86
			if real:
				bt.fire_shot(s, g, (aim - g).normalized(), float(spec["bs"]), float(spec["dmg"]), float(spec["w"]), float(spec["len"]), col, 2.2)
			else:
				var near := minf(aim.distance_squared_to(cam_p), g.distance_squared_to(cam_p))
				var fly := dist / bs
				var last := t.n == 1
				if tokens >= 1.0 and near < 2.2e8 and (near < 2.5e7 or randf() < 0.5):
					tokens -= 1.0
					shown += 1
					var o := 1.0 if (last or e.is_player) else 1.12
					fx.beam(g, g + (aim - g) * o, Color(2.2, 1.4, 0.55) if t.n % 3 == 0 else Color(col.r * 1.7 + 0.15, col.g * 1.7 + 0.15, col.b * 1.7 + 0.15), maxf(0.6, float(spec["w"]) * 0.45), fly * o + 0.04, 40.0 + float(spec["len"]) * 0.6, 0.0, 0.8)
					if t.n == t.m:
						fx.emit(g, Vector3.ZERO, Color(col.r + 0.6, col.g + 0.6, col.b + 0.6) * 1.4, float(spec["w"]) * 9.0, 0.10, 0.0, 1)
					if (last or t.n % 4 == 0) and near < 6.0e7:
						burst(aim, fly, near < 9.0e6)
				if not e.is_player and randf() < float(HIT[side]) * (9.0 if few else 1.0) * (1.15 - t.e) * clampf(1.35 - dist / rng_, 0.25, 1.0):
					var tg = e
					fx.later(fly, func():
						if tg.dead:
							return
						hits += 1
						bt.damage(tg, DMG[side], tg.pos, s)
						bt.impact(tg.pos, 2.2, col))
			t.n -= 1
			t.cd = t.cd + GAP * (1.25 if s.kind == "frig" else 1.0) if t.n > 0 else randf_range(0.22, 0.70)

## 空炸：一閃、火團、火星；近處再加一小團流體爆炸
func burst(p: Vector3, delay: float, close: bool) -> void:
	p += Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	fx.emit(p, Vector3.ZERO, Color(2.6, 1.9, 1.0), randf_range(26, 44), 0.16, 0.0, 1, 0.0, delay)
	if close:
		fx.boom(p, Vector3.ZERO, randf_range(7.0, 11.0), randf_range(0.7, 1.1), 0, delay, 0.9)
	else:
		fx.emit(p, Vector3.ZERO, Color(1.7, 0.7, 0.2), randf_range(12, 20), randf_range(0.35, 0.6), 0.0, 0, 1.4, delay)
	for i in range(9 if close else 3):
		fx.emit(p, FxCore.rdir() * randf_range(16.0, 62.0), Color(2.4, 1.3, 0.45), randf_range(0.5, 1.1), randf_range(0.3, 0.8), 1.6, 3, 0.0, delay)
