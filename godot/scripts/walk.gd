class_name Walk
extends RefCounted
@warning_ignore_start("shadowed_variable", "confusable_local_declaration")   # 刻意的寫法，不必提醒（真正的錯誤才看得到）
## 離開座位（Build 55，移植自網頁 sw-walk.js）：停妥後在整備區走動、換機、看戰況桌、派出機隊；飛行中也能起身走進座椅後的小艙。
## 也包含補給無人機（sw-dock.js）。位置：bay 用軌道座標、cabin 用近身座標。

const EYE := 1.68
const BOX := [[-14.5, -12.9, -303.8, -302.2], [12.9, 15.0, -303.8, -302.2], [-14.5, -12.9, -333.8, -332.2], [12.9, 15.0, -333.8, -332.2],
	[-34.4, -31.6, -303.4, -297.6], [-31.4, -29.0, -301.6, -298.4], [31.5, 34.5, -354.5, -351.5], [28.7, 31.3, -355.3, -352.7], [-15.2, -11.8, -355.2, -352.8], [12.8, 15.2, -356.2, -353.8],
	[-24.6, -23.4, -354.6, -353.4], [-8.6, -7.4, -354.6, -353.4], [7.4, 8.6, -354.6, -353.4], [23.4, 24.6, -354.6, -353.4],
	[-24.8, -21.2, -341, -335], [21.2, 24.8, -341, -335], [-24.8, -21.2, -315, -309], [21.2, 24.8, -315, -309],   # 後面是飛行員區與窗邊花槽（build 82）
	[35.2, 37.6, -301.0, -291.0], [21.6, 29.6, -300.6, -298.4], [21.4, 23.2, -298.4, -297.0], [28.0, 29.8, -298.4, -297.0], [24.3, 26.9, -297.4, -294.8], [17.6, 19.6, -298.6, -293.8], [32.3, 34.1, -300.6, -299.4], [20.1, 21.9, -300.8, -299.6], [34.2, 36.4, -341.0, -309.0]]
const PATH_BAY := [[0, 0, 0, 0, 0, 0], [.22, 0, .30, -.06, .25, .30], [.45, .62, .62, .10, .9, .55], [.62, 1.35, .30, .35, -1.45, .55], [.90, 1.75, -2.6, .35, -1.5, .15], [1, 2.3, 0, .35, -1.4, 0]]
const PATH_CAB := [[0, 0, 0, 0, 0, 0], [.25, 0, .30, .02, .1, .25], [.6, .05, .56, -.62, .9, .35], [1, 0, .52, -1.12, 2.6, .05]]
const STR := {
	"en": {"seat": "[F] Climb in", "mine": "YOUR FIGHTER", "cab": "[F] Back to the seat", "ship": "[E] Take this fighter · ", "table": "[E] Command the fleet   [G] Man ship guns", "con": "[E] Launch a fighter wing", "cd": "Wing on the rail…", "door": "BRIDGE — LOCKED", "help": "WASD walk · Shift run · mouse look", "cabin": "The ship holds course. You cannot fly from here.", "took": "Fighter assigned"},
	"zh": {"seat": "[F] 登機", "mine": "你的戰機", "cab": "[F] 回到座位", "ship": "[E] 改開這架・", "table": "[E] 指揮艦隊　[G] 操作艦炮", "con": "[E] 派出一隊戰機", "cd": "戰機上軌中…", "door": "艦橋——封閉中", "help": "WASD 走動・Shift 跑步・滑鼠環顧", "cabin": "戰機保持航向，在這裡無法操作", "took": "已換乘"},
	"ja": {"seat": "[F] 搭乗", "mine": "自機", "cab": "[F] 席に戻る", "ship": "[E] この機体に乗り換え · ", "table": "[E] 艦隊を指揮　[G] 艦砲を操作", "con": "[E] 戦闘機隊を発進", "cd": "発進準備中…", "door": "艦橋——閉鎖中", "help": "WASD 移動 · Shift 走る · マウスで見回す", "cabin": "機体は進路を維持中。ここからは操縦できない", "took": "乗り換え完了"},
	"ko": {"seat": "[F] 탑승", "mine": "내 전투기", "cab": "[F] 자리로 돌아가기", "ship": "[E] 이 전투기로 교체 · ", "table": "[E] 함대 지휘   [G] 함포 조작", "con": "[E] 전투기 편대 출격", "cd": "레일 준비 중…", "door": "함교 — 폐쇄", "help": "WASD 이동 · Shift 달리기 · 마우스 시점", "cabin": "기체는 항로를 유지합니다. 여기서는 조종할 수 없습니다", "took": "교체 완료"},
}
var b
var c: Cabin
var on := false
var mode := ""
var st := ""
var t := 0.0
var p := Vector3.ZERO
var n := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var vel := Vector2.ZERO
var run := 0.0
var g := Gait.new()
var hw := 0.0
var wk := {}                   # 站姿的身體與雙腿：名稱 → 節點（build 87）
var wk_root: Node3D
var wk_l: Array = []            # 只照手臂與身體的補光（機庫牆面的光是烘好的，照不到會動的東西）
var hot = null
var cam_t := Transform3D.IDENTITY
var aft: Node3D
var ladder: Node3D
var holo: MultiMeshInstance3D
var holo_c := Vector2.INF
var hots: Array = []
var con_t := -99.0
var lamps: Array = []
var _s0 := Vector3.ZERO
var _y0 := 0.0
var _p0 := 0.0
# 補給無人機
var drones: Array = []
var du := 0.0
var d_done := false
var d_dir := Vector3.BACK
var d_said := false
var d_snd: AudioStreamPlayer

func _init(battle) -> void:
	b = battle
	c = b.cabin
	var g := c.part("aft", c.root)
	aft = g.find_child("Aft", true, false)
	ladder = g.find_child("Ladder", true, false)
	var dr := g.find_child("Drone", true, false) as Node3D
	ladder.get_parent().remove_child(ladder)
	c.vp.add_child(ladder)
	ladder.position = Vector3(1.02, -.12, .35)
	ladder.rotation.y = PI / 2
	ladder.visible = false
	aft.visible = false
	dr.get_parent().remove_child(dr)
	for i in range(3):
		var q := dr.duplicate() as Node3D
		q.visible = false
		c.vp.add_child(q)
		var m := q.find_child("D_Msl", true, false) as Node3D
		drones.append({"g": q, "L": q.find_child("D_ArmL", true, false), "R": q.find_child("D_ArmR", true, false), "M": m, "my": m.position.y, "sw": Vector2.ZERO, "ph": i * 2.1})
	dr.free()
	wk_root = c.part("walker", c.vp)
	for nm in ["Torso", "Pelvis", "Thigh_L", "Thigh_R", "Shin_L", "Shin_R", "Foot_L", "Foot_R"]:
		var q := wk_root.find_child(nm, true, false) as Node3D
		q.get_parent().remove_child(q)
		wk_root.add_child(q)
		wk[nm] = q
	wk_root.visible = false
	for nd in [wk_root, c.hands_node]:
		for q in (nd as Node).find_children("*", "MeshInstance3D", true, false):
			(q as VisualInstance3D).layers |= 1 << 19
	for q in [Color("e6eeff"), Color("9fc4ff")]:
		var l := c._omni(Vector3.ZERO, q, 0.0, 4.5)
		l.light_cull_mask = 1 << 19
		l.light_specular = .4
		l.visible = false
		wk_l.append(l)
	for q in [Vector3(0, .85, -1.6), Vector3(.1, .8, -3.0)]:
		var l := c._omni(q, Color("bfe8ff"), 0.0, 3.2)
		lamps.append(l)
	d_snd = AudioStreamPlayer.new()
	var a := (load("res://assets/sfx/drone.mp3") as AudioStreamMP3).duplicate() as AudioStreamMP3
	a.loop = true
	d_snd.stream = a
	d_snd.bus = "SFX"
	c.add_child(d_snd)
	hots = [{"x": 0.0, "z": -317.0, "r": 8.0, "k": "seat"}]
	for q in [[-23.0, -338.0, "fgt"], [-23.0, -312.0, "ifgt"], [23.0, -338.0, "ifgt"], [23.0, -312.0, "fgt"]]:
		hots.append({"x": q[0], "z": q[1], "r": 6.5, "k": "ship", "kind": q[2]})
	hots.append({"x": -22.0, "z": -297.5, "r": 4.2, "k": "table"})
	for q in [[-13.8, -303.0], [13.8, -303.0], [-13.8, -333.0], [13.8, -333.0]]:
		hots.append({"x": q[0], "z": q[1], "r": 2.3, "k": "con"})
	hots.append({"x": 0.0, "z": -292.5, "r": 5.0, "k": "door"})

func S(k: String) -> String:
	return (STR.get(b.lang, STR["en"]) as Dictionary)[k]
func sm(x: float) -> float:
	return smoothstep(0.0, 1.0, clampf(x, 0.0, 1.0))
func snd(k: String, v := 1.0) -> void:
	b.sfx_play(k, null, linear_to_db(maxf(v, .01)))
static func floor_y(x: float, z: float) -> float:
	return Hangar.BAY_FLOOR + (.51 if absf(x) < 9.8 and absf(z + 318.0) < 13.5 else 0.0)
func outside() -> bool:   # 已經爬出座艙（整備區）
	if not on or mode != "bay":
		return false
	return st == "free" or (t / 3.8 > .5 if st == "rise" else 1.0 - t / 3.8 > .5)

func start() -> bool:
	var L = b.launch
	if on or b.pl["dead"] or b.dying() or not c.on or not c.has_hands or b.doom > 0:
		return false
	if L.on and L.st != "parked":
		return false
	on = true
	mode = "bay" if L.on else "cabin"
	st = "rise"
	t = 0.0
	yaw = 0.0
	pitch = 0.0
	vel = Vector2.ZERO
	run = 0.0
	g = Gait.new()
	hw = 0.0
	hot = null
	L.req = false
	L.auto = false
	c.hands.acts.clear()
	c.root.remove_child(c.hands_node)
	c.vp.add_child(c.hands_node)
	snd("harness", .9)
	if mode == "bay":
		snd("canopy", .9)
	return true

func end() -> void:
	if not on:
		return
	on = false
	c.vp.remove_child(c.hands_node)
	c.root.add_child(c.hands_node)
	c.hands_node.transform = Transform3D.IDENTITY
	c.hands.shoulder = Vector3.ZERO
	for s in ["R", "L"]:
		c.hands.side[s].pv = Vector3.ZERO
		c.hands.side[s].twist = 0.0
	wk_root.visible = false
	for l in wk_l:
		l.visible = false
	ladder.visible = false
	c.root.visible = true
	for g in c.glass_meshes:
		g.visible = true
	if holo != null:
		holo.visible = false
	for l in lamps:
		l.light_energy = 0.0
	c.pov.reset()
	c.pov.last_v = b.pl["vel"]

func sit() -> void:
	st = "sit"
	t = 0.0
	vel = Vector2.ZERO
	_s0 = n
	_y0 = yaw
	_p0 = pitch

func _path(P: Array, u: float, end_y: float) -> Array:
	var i := 0
	while i < P.size() - 2 and u > float(P[i + 1][0]):
		i += 1
	var a: Array = P[i]
	var z: Array = P[i + 1]
	var k := sm((u - a[0]) / (z[0] - a[0]))
	var zy: float = end_y if i + 1 == P.size() - 1 and not is_nan(end_y) else float(z[2])
	return [Vector3(lerpf(a[1], z[1], k), lerpf(a[2], zy, k), lerpf(a[3], z[3], k)), lerpf(a[4], z[4], k), lerpf(a[5], z[5], k)]

## 每步：由 _step_player（飛行中）或 launch（停機）呼叫
func step(dt: float) -> void:
	var L = b.launch
	var bay := mode == "bay"
	t += dt
	var a := c.anchor()
	var o := Vector3(-L.x, -L.y, -L.z) - a if bay else Vector3.ZERO
	var mx: float = b.mouse_dx
	var my: float = b.mouse_dy
	b.mouse_dx = 0.0
	b.mouse_dy = 0.0
	if st != "free":
		var dur := 3.8 if bay else 1.7
		var u := clampf(t / dur, 0.0, 1.0)
		var q := _path(PATH_BAY if bay else PATH_CAB, u if st == "rise" else 1.0 - u, floor_y(2.3, L.z + .35 + a.z) + o.y + EYE if bay else NAN)
		n = q[0]
		yaw = q[1]
		pitch = q[2]
		if st == "sit" and u < .22:
			var e := sm(u / .22)
			n = _s0.lerp(n, e)
			yaw = lerp_angle(_y0, q[1], e)
			pitch = lerpf(_p0, q[2], e)
		if bay and int(t * 3.2) != int((t - dt) * 3.2) and u > .55 and u < .95:
			snd("step", .5)
		if u >= 1.0:
			if st == "sit":
				snd("harness", .8)
				end()
				return
			st = "free"
			p = n - o
		return
	yaw -= mx * .0024 * b.mouse_sens
	pitch = clampf(pitch + my * .0024 * b.mouse_sens, -1.35, 1.35)
	var kk := func(k: int) -> float: return 1.0 if Input.is_key_pressed(k) else 0.0
	var f: float = kk.call(KEY_W) - kk.call(KEY_S)
	var s: float = kk.call(KEY_A) - kk.call(KEY_D)
	var l := maxf(Vector2(f, s).length(), 1.0)
	run += ((1.0 if bay and f > 0.0 and Input.is_key_pressed(KEY_SHIFT) else 0.0) - run) * minf(1.0, dt * 6.0)
	var sp := 0.0 if f == 0.0 and s == 0.0 else (lerpf(2.1, 5.6, run) if bay else 1.1)
	vel = vel.lerp(Vector2(sin(yaw) * f + cos(yaw) * s, cos(yaw) * f - sin(yaw) * s) / l * sp, minf(1.0, dt * 9.0))
	p.x += vel.x * dt
	p.z += vel.y * dt
	if bay:
		p.x = clampf(p.x, -35.2, 35.9)
		p.z = clampf(p.z, -358.4, -293.2)
		for q in BOX:
			var d := [p.x - q[0] + .38, q[1] + .38 - p.x, p.z - q[2] + .38, q[3] + .38 - p.z]
			var m: float = d.min()
			if m > 0.0:
				match d.find(m):
					0: p.x = q[0] - .38
					1: p.x = q[1] + .38
					2: p.z = q[2] - .38
					3: p.z = q[3] + .38
		_push(-22.0, -297.5, 2.75)
		for q in L.hg.carts:
			_push(q[0].position.x, q[0].position.z, 2.1)
		p.y += (floor_y(p.x, p.z) + EYE - p.y) * minf(1.0, dt * 12.0)
	else:
		p.z = clampf(p.z, -3.3, -.82)
		var w := .46 if p.z > -1.42 else (.30 if p.z > -2.05 else .20)
		p.x = clampf(p.x, -minf(w, .32), w)
		p.y = .52
	g.step(dt, p.x, p.z, yaw, vel.x, vel.y, run)
	if g.strikes + g.soft > 0:   # 腳步聲＝腳真的著地的那一刻
		snd("step", (.45 + run * .3 if bay else .3) * (1.0 if g.strikes > 0 else .45))
	if bay:
		hot = null
		var bd := 1e9
		for h in hots:
			var d := Vector2(p.x - h["x"], p.z - h["z"]).length()
			if d < h["r"] and d < bd and not (h["k"] == "ship" and b.pl["ship"].kind == h["kind"]):
				bd = d
				hot = h

func _push(x: float, z: float, r: float) -> void:
	var d := Vector2(p.x - x, p.z - z)
	if d.length() < r and d.length() > 1e-4:
		d = d.normalized() * r
		p.x = x + d.x
		p.z = z + d.y

## 回傳 true＝這個按鍵已被走動模式吃掉
func key(k: int) -> bool:
	if not on:
		return false
	if k in [KEY_ESCAPE, KEY_TAB, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_M]:
		return false
	if st != "free":
		return true
	if k == KEY_F:
		if mode == "cabin":
			if p.z > -1.75:
				sit()
		elif hot != null and hot["k"] == "seat":
			sit()
			snd("canopy", .8)
	elif hot != null and k == KEY_E:
		match hot["k"]:
			"ship":
				var s = b.pl["ship"]
				s.kind = hot["kind"]
				s.d = b.DEF[hot["kind"]]
				b.note(S("took"))
				b.sfx_play("lock_acquired", null, -4.0)
			"table":
				b.set_role("commander")
				b.ui.refresh_role()
			"con":
				if b.gt - con_t > 14.0:
					con_t = b.gt
					snd("switch", .9)
					snd("klaxon", .4)
					b.fxc.later(2.2, _wing)
	elif hot != null and k == KEY_G and hot["k"] == "table":
		b.set_role("gunner")
		b.ui.refresh_role()
	return true

func _wing() -> void:
	var h = b.launch.home()
	if h == null:
		return
	snd("catapult", .3)
	var i := 0
	for q in [-29.0, 29.0, 0.0]:
		b.fxc.later(i * .5, func():
			if not h.dead:
				b.launch.rail_fighter(h, q, 5.0, "fgt" if randf() < .5 else "ifgt"))
		i += 1

## 每幀：算出相機與手臂、顯示哪些東西
func view(dt: float) -> void:
	_drones(dt)
	aft.visible = (on and mode == "cabin") or absf(c.pov.look.x) > .7 or b.dying()
	for l in lamps:
		l.light_energy = .55 if on and mode == "cabin" else 0.0
	if not on:
		return
	var L = b.launch
	var bay := mode == "bay"
	if st == "free":
		n = p - Vector3(L.x, L.y, L.z) - c.anchor() if bay else p
	var out := outside()
	if bay:
		ladder.visible = out
		for g in c.glass_meshes:
			g.visible = false
		_holo()
	var P := c.pov
	var free := st == "free"
	var am := P.k if free else 0.0
	var sh := minf(1.0, b.cam_shake) * P.shake_k
	var nod := maxf(0.0, pitch) if free else 0.0   # 低頭時脖子往前彎，眼睛跟著往前
	var fwd := nod * .085 + (g.lean * .25 if free else 0.0)
	var cy := cos(yaw)
	var sy := sin(yaw)
	var pos := n + Vector3(cy * g.side * am + sy * fwd, g.up * am - nod * nod * .022 + Pov.noise(P.t * 1.4, 1) * .002 + Pov.noise(P.t * 33.0, 7) * sh * .03, -sy * g.side * am + cy * fwd)
	if not bay:
		pos += P.pos
	cam_t = Transform3D(Basis.from_euler(Vector3(pitch + g.pitch * am + Pov.noise(P.t * 23.0, 3) * sh * .02, yaw + g.look * am + Pov.noise(P.t * 21.0, 5) * sh * .02, g.roll * am), EULER_ORDER_YXZ) * Pov.FLIP, pos)
	# 手臂與身體掛在軀幹上，不跟著低頭抬頭轉
	var hr := Vector3(g.lean * .6, g.body, 0) if free else Vector3(pitch * .72, yaw, 0)
	c.hands_node.transform = Transform3D(Basis.from_euler(hr, EULER_ORDER_YXZ), n + Vector3(cy * g.side, g.up, -sy * g.side))
	_arms(dt)
	_body()
	for i in range(2):   # 主光在頭頂前方、輔光在另一側偏低
		wk_l[i].visible = bay and out
		wk_l[i].light_energy = [1.5, .7][i]
		wk_l[i].position = n + Basis(Vector3.UP, yaw) * ([Vector3(.7, .9, .8), Vector3(-1.1, -.3, 1.0)][i] as Vector3)

## 走路時的手：由肩、肘、腕的角度往下推（角度來自步態），不是直接移動手掌。爬梯時雙手扶著兩側扶手
func _arms(dt: float) -> void:
	var free := st == "free"
	var r: float = g.arm["L"].run if free else 0.0
	var S0 := Vector3(0, .02 + r * .10, .01 + r * .09) if free else Vector3(0, .02, .02)
	c.hands.shoulder = S0
	hw = minf(1.0, hw + dt / .45) if free else 0.0
	var u := 1.0 if free else (1.0 if st == "rise" else -1.0) * t / (3.8 if mode == "bay" else 1.7) + (0.0 if st == "rise" else 1.0)
	var rail := sm((u - .50) / .10) * (1.0 - sm((u - .88) / .08)) if not free and mode == "bay" else 0.0
	for s in ["R", "L"]:
		var A = c.hands.side[s]
		var sg := -1.0 if s == "R" else 1.0
		var q := Hands.Pose.new()
		var cur: Array = Hands.CURL["relax"]
		if free:
			var m: Gait.Arm = g.arm[s]
			var ty := g.torso_yaw
			var fo := m.sh + m.el
			var d1 := Vector3(sg * sin(m.out), -cos(m.sh), sin(m.sh)).normalized()
			var d2 := Vector3(-sg * sin(m.inn), -cos(fo), sin(fo)).normalized()
			A.pv = d1
			A.twist = ty
			q.pos = Vector3(sg * .205 * cos(ty), -.265, -.05 - sg * .205 * sin(ty)) + S0 + d1 * Gait.ARM_U + d2 * Gait.ARM_F
			var bk := Vector3(sg, .10 + .25 * r, .28 * (1.0 - r))
			q.q = Hands.quat(d2 - bk * sin(m.wr), bk)
			cur = []
			for i in range(16):
				cur.append(lerpf(Hands.CURL["relax"][i], Hands.CURL["fist"][i], r * .84))
		else:
			A.pv = Vector3.ZERO
			A.twist = 0.0
			Hands.free_pose(q, Vector3(sg * .25, -.44, .33), Vector3(-sg * .12, -.45, .88), Vector3(sg * .95, .25, .1), "relax")
			if rail > 0.0:   # 扶手的位置與斜度同 build_aft.py 的 Ladder
				var X: Transform3D = c.hands_node.transform.affine_inverse()
				var y: float = c.hands_node.position.y - .30
				var G := Hands.Pose.new()
				c.hands._grip(s, X * Vector3(1.02 + .14 - (y + .12) * .1014, y, .35 + sg * .20), (X.basis * Vector3(-.1014, 1, 0)).normalized(), .30, .16, G)
				q.pos = q.pos.lerp(G.pos, rail)
				q.q = q.q.slerp(G.q.normalized(), rail)
				if rail > .4:
					cur = Hands.CURL["grip"]
		var a := 1.0 - exp(-dt * (lerpf(9.0, 60.0, hw) if free else lerpf(12.0, 45.0, rail)))
		A.pos = A.pos.lerp(q.pos, a)
		A.q = A.q.slerp(q.q.normalized(), a).normalized()
		for i in range(16):
			A.cur[i] += (cur[i] - A.cur[i]) * (1.0 - exp(-dt * 12.0))
		A.splay = 0.0
		A.pole = .55
		c.hands._solve(A)

static func _bone(a: Vector3, z: Vector3, f: Vector3) -> Transform3D:   # 樞紐在 a，-Y 指向 z，+Z 盡量朝 f
	var y := (a - z).normalized()
	var x := y.cross(f).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), a)

func _body() -> void:
	wk_root.visible = st == "free" and mode == "bay" and not g.first
	if not wk_root.visible:
		return
	wk_root.position = Vector3(n.x - p.x, n.y - EYE, n.z - p.z)
	var sb := sin(g.body)
	var cb := cos(g.body)
	var at := func(y: float) -> Vector3: return Vector3(p.x + cb * g.side + sb * Gait.PZ, y, p.z - sb * g.side + cb * Gait.PZ)
	wk["Pelvis"].transform = Transform3D(Basis.from_euler(Vector3(g.lean * .4, g.body + g.pelvis_yaw, 0), EULER_ORDER_YXZ), at.call(g.pelvis_y))
	wk["Torso"].transform = Transform3D(Basis.from_euler(Vector3(g.lean * .8, g.body + g.torso_yaw * .6, 0), EULER_ORDER_YXZ), at.call(Gait.HIP + g.up * .5 + (g.pelvis_y - Gait.HIP) * .55))
	for k in ["L", "R"]:
		var F: Gait.Foot = g.L if k == "L" else g.R
		var fy := g.body + Gait.wrp(F.yaw - g.body) * .5
		var f := Vector3(sin(fy), 0, cos(fy))
		wk["Thigh_" + k].transform = _bone(F.hip, F.k, f)
		wk["Shin_" + k].transform = _bone(F.k, F.a, f)
		wk["Foot_" + k].transform = Transform3D(Basis.from_euler(Vector3(F.toe, F.yaw, 0), EULER_ORDER_YXZ), F.a)

func _holo() -> void:   # 戰況桌：即時的立體戰場縮影
	var L = b.launch
	if holo == null:
		var m := SphereMesh.new()
		m.radius = 1.0
		m.height = 2.0
		m.radial_segments = 4
		m.rings = 1
		var sm_ := ShaderMaterial.new()
		sm_.shader = load("res://shaders/holo.gdshader")
		m.material = sm_
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = m
		mm.instance_count = 900
		holo = MultiMeshInstance3D.new()
		mm.visible_instance_count = 0   # Build 82：填好位置之前不畫，否則會畫出未初始化的資料（整片爆白）
		holo.multimesh = mm
		holo.custom_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 4, 8))
		holo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holo.position = Vector3(-22, Hangar.BAY_FLOOR + 2.25, -297.5)
		L.hg.bay.add_child(holo)
	holo.visible = true
	holo.rotation.y = b.gt * .05
	var h = L.home_
	if h == null or absf(p.x + 22.0) + absf(p.z + 297.5) > 40.0:
		return
	var e := Vector2.ZERO
	var en := 0
	for s in b.enemies:
		if float(s.d["hp"]) > 1000.0:
			e += Vector2(s.pos.x, s.pos.z)
			en += 1
	var hp := Vector2(h.pos.x, h.pos.z)
	var to := (hp + e / en) * .5 if en > 0 else hp
	holo_c = to if holo_c == Vector2.INF else holo_c.lerp(to, .05)
	var i := 0
	var mm := holo.multimesh
	mm.visible_instance_count = -1
	for list in [b.allies, b.enemies]:
		for s in list:
			if s.dead or i >= 900:
				continue
			var q := Vector3(s.pos.x - holo_c.x, s.pos.y - h.pos.y, s.pos.z - holo_c.y) * (2.0 / 9500.0)
			if q.x * q.x + q.z * q.z > 4.4:
				continue
			var big: bool = float(s.d["hp"]) > 1000.0
			var r := .30 if s.kind == "moon" else (.075 if s.kind in ["hss", "cap", "xzd"] else (.042 if big else .018))
			q.y = clampf(q.y, -.8, 1.1)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, s.h) * Basis.from_scale(Vector3(r * .55, r * .55, r * (1.7 if big else 1.2))), q))
			mm.set_instance_color(i, Color(1.5, .22, .35) if s.side == 1 else (Color(1.6, 1.1, .4) if s == h else (Color(.10, .09, .03) if s.kind == "moon" else Color(.22, .85, 1.3))))
			i += 1
	mm.visible_instance_count = i

# ───────────── 補給無人機 ─────────────
func _drones(dt: float) -> void:   # 從補給艦方向飛來，停在座艙旁把飛彈裝上，裝完飛走
	var P: Dictionary = b.pl
	var s = P["ship"]
	var tg = P.get("supply_tgt")
	var cock: bool = c.on and not b.launch.on and not b.dying()
	var want := false
	if cock and P["need_supply"] and tg != null and not tg.dead:
		var to: Vector3 = tg.pos - s.pos
		if to.length() < tg.rad + 1300.0:
			want = true
			if du == 0.0:
				d_dir = s.q.inverse() * to.normalized()
				d_done = false
			if to.length() < tg.rad + 450.0:
				du = maxf(du, .55)
	if du > 0.0 and not P["need_supply"] and not d_done:
		d_done = true
		d_dir = Vector3(randf_range(-.6, .6), 1, -.6).normalized()
		snd("clamp", .6)
	du = clampf(du + dt * (.62 if want else -.75), 0.0, 1.0)
	var vis := du > 0.0 and cock
	if not cock:
		du = 0.0
	if vis != d_snd.playing:
		d_snd.playing = vis
	d_snd.volume_db = linear_to_db(maxf(.28 * du * du, .001))
	const SLOT := [[2.25, .10, 3.7, .55], [-2.45, .30, 3.3, -.6], [.55, 1.75, 3.9, .1]]
	var w: Vector3 = P["w"]
	for i in range(3):
		var d: Dictionary = drones[i]
		var g: Node3D = d["g"]
		g.visible = vis
		if not vis:
			continue
		var q: Array = SLOT[i]
		var e := clampf((du - i * .06) / (1.0 - i * .06), 0.0, 1.0)
		var k := 1.0 - pow(1.0 - e, 3.0)
		var tt: float = c.pov.t + d["ph"]
		d["sw"] = (d["sw"] as Vector2).lerp(Vector2(w.y * .28, -w.x * .28), minf(1.0, dt * 5.0))
		g.position = Vector3(q[0] + sin(tt * 1.3) * .05 + d["sw"].x * 1.4, q[1] + sin(tt * 1.7) * .06 + d["sw"].y * 1.4, q[2] + sin(tt * .9) * .05) + d_dir * (1.0 - k) * 160.0
		g.basis = Basis.from_euler(Vector3(.12 * sin(tt * 1.1) + (1.0 - k) * .5, PI + q[3] + (1.0 - k) * 1.2, .1 * sin(tt * 1.4) + d["sw"].x * .8), EULER_ORDER_XYZ)
		var work: float = clampf(P["res_t"] / 2.0, 0.0, 1.0) if P["res_t"] > .05 and k > .9 else 0.0
		var a := sin(tt * 6.0) * .12 * (1.0 if work > 0.0 else .2)
		(d["L"] as Node3D).rotation.x = .25 + a
		(d["R"] as Node3D).rotation.x = .25 - a
		var m := 1.0 if d_done else sm((work - .25) / .55)
		var ms: Node3D = d["M"]
		ms.position = Vector3(ms.position.x, d["my"] - m * 1.1, m * -.5)
		ms.visible = m < .98
		if work > 0.0 and randf() < dt * 22.0:
			c.sparks(g.transform * Vector3(.14 if randf() < .5 else -.14, -.18, 1.08), 7, .9, Vector3(0, -.4, 0))
			b.sfx_play("tool", null, -10.0, 0.5)
		if randf() < dt * 14.0:
			c.nfx.emit(g.position + Vector3(randf_range(-.6, .6), -.1, randf_range(-.4, .4)), Vector3(0, -1.4, 0), Color(.05, .22, .32), .16, .3)
	if vis and not d_said and P["res_t"] > 0.0:
		d_said = true
		b.launch.radio("drone")
	if du == 0.0:
		d_said = false

func draw_hud(h: Control) -> void:
	var cn := h.size * .5
	if st == "free":
		h.draw_circle(cn, 1.8, Color(.86, .94, 1, .7))
	var tx := ""
	if st == "free":
		if mode == "cabin":
			tx = S("cab") if p.z > -1.75 else ""
		elif hot != null:
			match hot["k"]:
				"ship": tx = S("ship") + String(b.DEF[hot["kind"]]["name"])
				"con": tx = S("cd") if b.gt - con_t < 14.0 else S("con")
				_: tx = S(hot["k"])
	if tx != "":
		h.draw_rect(Rect2(cn.x - 230, cn.y + 74, 460, 32), Color(.016, .03, .06, .72))
		h.draw_rect(Rect2(cn.x - 230, cn.y + 74, 460, 32), Color(.56, .9, 1, .5), false, 1.0)
		h._txt(Vector2(0, cn.y + 96), tx, 16, Color("dff4ff"), HORIZONTAL_ALIGNMENT_CENTER, h.size.x)
	h._txt(Vector2(0, h.size.y - 24), S("help") if mode == "bay" else S("cabin"), 13, Color(.78, .86, .94, .6), HORIZONTAL_ALIGNMENT_CENTER, h.size.x)
	if mode == "bay" and st == "free" and not (hot != null and hot["k"] == "seat"):   # 走遠了也找得到自己的戰機
		var L = b.launch
		var w: Vector3 = b.pl["ship"].pos + Basis(b.pl["ship"].q) * Vector3(-L.x, Hangar.BAY_FLOOR + 3.4 - L.y, -317.0 - L.z)
		var lp: Vector3 = b.cam.global_transform.affine_inverse() * w
		var f := h.size.y * .5 / tan(deg_to_rad(b.cam.fov) * .5)
		var q := Vector2(lp.x, -lp.y) / maxf(-lp.z, .1) * f if lp.z < -.1 else Vector2(signf(lp.x) * 1e4, 0)
		var lim := cn - Vector2(110, 90)
		var off := absf(q.x) > lim.x or absf(q.y) > lim.y
		q = cn + q.clamp(-lim, lim)
		h._txt(q - Vector2(200, 0), ("◀ " if off and q.x < cn.x else ("" if off else "▼ ")) + "%s · %d m" % [S("mine"), int(Vector2(p.x, p.z + 317.0).length())] + (" ▶" if off and q.x >= cn.x else ""), 14, Color("ffd98a"), HORIZONTAL_ALIGNMENT_CENTER, 400)
	if mode == "cabin":
		var P: Dictionary = b.pl
		h._bar(Vector2(24, h.size.y - 76), Vector2(200, 12), P["shield"] / P["shield_max"], Color(.3, .65, 1, .85), "SHIELD")
		h._bar(Vector2(24, h.size.y - 54), Vector2(200, 12), P["hull"] / P["hull_max"], Color(.4, 1, .5, .85), "HULL")
