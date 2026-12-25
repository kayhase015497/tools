class_name Flak
extends RefCounted
## 防空彈幕（Build 50，移植自網頁 v3 build 57 的 sw-flak.js）
## Build 62：像真的方陣快砲。砲口方向有慣性（帶阻尼的彈簧追著預判點，會甩過頭再拉回），每發沿當下的砲口方向直飛，
## 高射速下先後射出的彈排起來就是一條甩動的弧線。沒打中的繼續飛、到遠處才淡掉；目標死了不停火，直接甩向下一架。
## 曳光彈只在顯示卡上飛；打 NPC 依命中率結算，打玩家用真正的砲彈（躲得掉）。

const N := {"frig": 2, "cruis": 5, "ipc": 5, "cap": 6, "hss": 9, "xzd": 10, "moon": 9, "whale": 3}
const MAX_VIS := 66   # Build 64：同時看得見的彈鏈上限；超過的砲塔照常結算命中，只是不畫
const R := {"frig": 1900.0, "cruis": 2400.0, "ipc": 2400.0, "cap": 2600.0, "hss": 2800.0, "xzd": 3000.0, "moon": 5600.0, "whale": 2000.0}
const DMG := [26.0, 17.0]
const HIT := [0.036, 0.040]
const GAP := 0.024

class Turret:
	var a := 0.0
	var b := 0.0
	var c := 0.0
	var tg = null
	var n := 0
	var k := 0
	var sk := 1
	var cd := 0.0
	var ph := randf() * 60.0
	var dir := Vector3.ZERO   # 砲口目前的方向
	var w := Vector3.ZERO     # 砲口角速度
	var gd := Vector3.UP
	var off := Vector2.ZERO   # 看彈著修正的甩動
	var kt := 0.0

var bt            # battle.gd
var fx: FxCore
var tokens := 0.0
var density := 1.0
var shown := 0
var hits := 0

var vis: Array = []
func _slot(sec: float) -> bool:
	var now: float = bt.gt
	vis = vis.filter(func(x): return x > now and x < now + 9.0)
	if vis.size() >= MAX_VIS:
		return false
	vis.append(now + sec)
	return true

## Build 67：砲塔的計算搬到另一個 CPU 核心。每幀：tick() 收回上一幀的結果並畫出來 → 各艦呼叫 step() 排進佇列 → go() 交給背景計算。
## 背景只讀艦艇資料、只寫自己的砲塔；所有會動到畫面、音效、砲彈的動作都記在 cmd 裡，由主執行緒執行（晚一幀，看不出來）。
var threaded := true
var jobs: Array = []
var cmd: Array = []
var task := -1
var cam_at := Vector3.ZERO
var pl_dead := false
var t_go := 0.0

func tick(dt: float) -> void:
	sync()
	tokens = minf(480.0, tokens + dt * 14000.0 * density)

func sync() -> void:
	if task >= 0:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1
	if cmd.is_empty():
		return
	var lag := t_go - fx.time   # 補回晚的那一幀，彈鏈間距不變
	for c in cmd:
		match c[0]:
			0: fx.beam(c[1], c[2], c[3], c[4], c[5], c[6], c[7] + lag, 0.8, c[8])
			1: fx.emit(c[1], Vector3.ZERO, c[2], c[3], 0.06, 0.0, 1)
			2: burst(c[1], maxf(c[2] + lag, 0.0), c[3])
			3: _hit(c[1], c[2], c[3], c[4], maxf(c[5] + lag, 0.0))
			4: bt.fire_shot(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8], 3.2)
			5: bt.sfx_play(c[1], c[2], -6.0, 0.06, 400.0)
	cmd = []

func _hit(s, tg, side: int, col: Color, fly: float) -> void:
	fx.later(fly, func():
		if tg.dead:
			return
		hits += 1
		bt.damage(tg, DMG[side], tg.pos, s)
		bt.impact(tg.pos, 2.2, col))

func step(s, dt: float) -> void:
	jobs.append([s, dt])

func go() -> void:
	if jobs.is_empty():
		return
	cam_at = bt.cam.global_position
	pl_dead = bool(bt.pl.get("dead", false))
	t_go = fx.time
	var j := jobs
	jobs = []
	var L := [bt.allies.duplicate(), bt.enemies.duplicate()]   # 背景計算期間主執行緒可能增減艦艇，用副本
	if threaded:
		task = WorkerThreadPool.add_task(_run.bind(j, L), true)
	else:
		_run(j, L)

func _run(j: Array, L: Array) -> void:
	for q in j:
		if not q[0].dead:
			_step(q[0], L[1 - q[0].side], q[1])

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
		if e.dead or e.d["cls"] != "fgt" or (e.is_player and pl_dead):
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

func _step(s, foes: Array, dt: float) -> void:
	if s.fl.is_empty():
		s.fl = _init_ship(s)
		s.fl_t = randf() * 0.4
	var few := foes.size() < 5
	var rng_: float = float(R.get(s.kind, 1800.0)) + (0.0 if s.kind == "moon" else s.rad * 0.5) + (7000.0 if few else 0.0)
	s.fl_t -= dt
	if s.fl_t <= 0.0:
		s.fl_t = randf_range(0.34, 0.5)
		_scan(s, foes, rng_)
	var C: Array = s.fl_c
	var side: int = s.side
	var spec: Dictionary = s.d["flak"]
	var col: Color = spec["col"]
	var cam_p := cam_at
	var far_mul := 3 if s.pos.distance_squared_to(cam_p) > 6.4e7 else 1   # 8 公里外：三發合併成一次計算，傷害機率乘回來
	var gap0 := GAP * (1.2 if s.kind == "frig" else 1.0)
	var width := maxf(0.8, float(spec["w"]) * 0.6)
	var bas := Basis()
	var ext := Vector3.ZERO
	var ready := false
	var now: float = bt.gt
	for i in range(s.fl.size()):
		var t: Turret = s.fl[i]
		t.cd -= dt
		var rep := 0
		while t.cd <= 0.0 and rep < 8:   # 遠處的艦每隔幾幀才算一次，一次補打累積的發數；late 讓間距保持均勻
			rep += 1
			var mul := 6 if t.sk == 0 and t.n > 6 else far_mul   # Build 67：這一輪沒有畫出來的砲塔，六發合併計算
			var gap := gap0 * mul
			var damp := exp(-4.4 * gap)
			var late := minf(-t.cd, 0.2)
			var e = t.tg
			var fresh := false
			if e != null and (e.dead or e.pos.distance_squared_to(s.pos) > rng_ * rng_ * 1.2):
				e = null
			if t.n <= 0:   # 新的一輪
				if e == null:
					e = _pick(C, i)
				if e == null:
					t.tg = null
					t.cd = randf_range(0.2, 0.5)
					break
				t.n = 60 + randi() % 75
				t.k = 0
				t.sk = 1
				mul = far_mul
				gap = gap0 * mul
				damp = exp(-4.4 * gap)
				fresh = true
			elif e == null:   # 打到一半目標沒了：甩向下一架；真的沒有就順著慣性把尾巴甩完
				e = _pick(C, i)
				if e == null:
					t.n = mini(t.n, 16)
			t.tg = e
			if not ready:
				ready = true
				bas = bt.basis_of(s)
				ext = bt.hull_ext(s)
			if fresh:   # 由面向目標那一側的砲塔開火
				var to: Vector3 = e.pos - s.pos
				if s.kind == "moon":
					t.gd = (to.normalized() + Vector3(t.a, t.b, t.c) * 0.22).normalized()
				else:
					t.a = absf(t.a) * (-1.0 if to.dot(bas.x) < 0.0 else 1.0)
					t.b = absf(t.b) * (-1.0 if to.dot(bas.y) < 0.0 else 1.0)
			var g: Vector3 = s.pos + t.gd * s.rad * 1.01 if s.kind == "moon" else s.pos + bas * Vector3(t.a * ext.x, t.b * ext.y, t.c * ext.z)
			var vs_pl: bool = e != null and e.is_player
			var bs: float = float(spec["bs"]) * (1.0 if vs_pl else 1.15)
			var dist := rng_
			var ang := 9.0
			if e != null:
				var aim: Vector3 = bt.lead_point(g, e, bs)
				dist = maxf(aim.distance_to(g), 1.0)
				var d := (aim - g) / dist
				var sd := Vector3(-d.z, 0.0, d.x).normalized()
				t.kt -= gap
				if t.kt < 0.0:   # 每隔一陣子往旁邊猛甩一下，再收回目標身上
					t.kt = randf_range(0.6, 1.6)
					t.off = Vector2.from_angle(randf() * TAU) * randf_range(0.22, 0.62)
				t.off *= exp(-2.3 * gap)
				d = (d + sd * (sin(now * 5.1 + t.ph) * 0.016 + sin(now * 2.3 + t.ph * 3.0) * 0.014 + t.off.x) + Vector3.UP * (cos(now * 4.3 + t.ph * 2.0) * 0.016 + t.off.y)).normalized()
				if fresh:   # 起手偏開 20～45 度再甩過去；同一架續打則從剛才停下的方向接著追
					var d0 := t.dir.dot(d)
					if not (d0 > 0.55 and d0 < 0.995):
						var q := randf() * TAU
						t.dir = (d + (sd * cos(q) + Vector3.UP * sin(q)) * randf_range(0.35, 0.8)).normalized()
						t.w = Vector3.ZERO
				if t.k % 30 < mul and cam_p.distance_squared_to(s.pos) < 3.0e7:
					cmd.append([5, "blaster" if side == 0 else "enemy_blaster", s.pos])
				# 彈簧：角加速度 ∝ 偏差、帶阻尼（略微不足 → 會甩過頭）；最高約每秒 130 度
				var ax := t.dir.cross(d)
				var al := maxf(ax.length(), 1e-6)
				ang = atan2(al, t.dir.dot(d))
				t.w = (t.w * damp + ax * (ang / al * 34.0 * gap)).limit_length(2.8)
				ang += absf(t.off.x) + absf(t.off.y)
			t.dir = (t.dir + t.w.cross(t.dir) * gap).normalized()
			var dir := t.dir + Vector3(randf_range(-0.0022, 0.0022), randf_range(-0.0022, 0.0022), randf_range(-0.0022, 0.0022))
			if vs_pl and t.k % 10 >= 10 - mul:
				cmd.append([4, s, g, dir.normalized(), float(spec["bs"]), float(spec["dmg"]), float(spec["w"]), float(spec["len"]), col])
			else:
				var hit: bool = e != null and not vs_pl and ang < (0.5 if few else 0.16) and randf() < float(HIT[side]) * mul * (9.0 if few else 1.0) * maxf(1.05 - ang * 6.0, 0.35 if few else 0.0) * clampf(1.35 - dist / rng_, 0.4 if few else 0.25, 1.0)
				var near := minf((g + dir * dist * 0.6).distance_squared_to(cam_p), g.distance_squared_to(cam_p))
				if t.k % 10 < mul:   # 疏密整輪固定、只會變密，彈鏈不會忽有忽無
					var qk := (1 if near < 1.6e8 else 0) if mul >= 3 else 1 if near < 8.0e6 else (2 if near < 3.5e7 else (4 if near < 1.6e8 else 0))
					if fresh:
						t.sk = qk if qk > 0 and (vs_pl or _slot(t.n * GAP)) else 0
					elif t.sk > 0 and qk > 0 and qk < t.sk:
						t.sk = qk
				if t.sk > 0 and (mul >= 3 or t.k % t.sk == 0) and tokens >= 1.0:
					tokens -= 1.0
					shown += 1
					var D := dist if hit else clampf(dist * 1.8, 1500.0, 4200.0) * randf_range(0.96, 1.08)
					var m := clampf(2600.0 / sqrt(near), 0.3, 0.8)   # 遠處壓暗：線寬有最小像素，整片艦群疊起來會過曝
					cmd.append([0, g, g + dir * D, m * Color(3.0, 1.9, 0.8) if t.k % 6 < mul and randf() < 1.0 / mul else m * Color(col.r * 2.4 + 0.3, col.g * 2.4 + 0.3, col.b * 2.4 + 0.3), width, D / bs, maxf(20.0, bs * gap * t.sk * 0.88), -late, not hit])
					if t.k % 3 == 0 and near < 3.0e7:
						cmd.append([1, g, Color(col.r + 0.6, col.g + 0.6, col.b + 0.6) * 1.4, float(spec["w"]) * 7.0])
				if hit:
					var fly := dist / bs
					if t.sk > 0 and near < 6.0e7:
						cmd.append([2, g + dir * dist, fly, near < 9.0e6])
					cmd.append([3, s, e, side, col, fly])
			t.n -= mul
			t.k += mul
			t.cd += gap
			if t.n <= 0:
				t.cd = randf_range(1.6, 4.0)
		if t.cd < -0.25:
			t.cd = 0.0

func _pick(C: Array, i: int):
	for k in range(C.size()):
		var e = C[(i / 2 + k) % C.size()][1]
		if not e.dead:
			return e
	return null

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
