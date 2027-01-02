class_name RiftPlayer
extends Node3D
## AR-26710（薩姆裝甲）第一人稱：移動、推進器、手砲、火焰格鬥
const EYE := 1.74
var g: RiftGame
var cam: Camera3D
var pos := Vector3(2, 0, 780)
var vel := Vector3.ZERO
var yaw := 0.0                         # 0＝面向 −Z
var pitch := 0.0
var hp := 100.0
var armor := 50.0                      # 護甲：先扛七成傷害；只能靠連段、補給、完成目標取得
var kick_p := Vector2.ZERO             # 後座彈簧：[上抬角, 後退]
var kick_v := Vector2.ZERO
var lag := Vector3.ZERO                # 手臂慣性：加速度的反方向，彈簧回中
var lag_v := Vector3.ZERO
var pv_ := Vector3.ZERO
var dip := 0.0                         # 落地下沉
var dip_v := 0.0
var hurt_t := 9.0
var fuel := 1.0
var dash_t := 0.0
var dash_n := 3.0                      # 閃避次數（會回充）
var lunge := -1                        # 突進中的目標編號
var lunge_t := 0.0
var lunge_k := 0                       # 0 拳 1 處決
var lines := 0.0                       # 速度線
var dash_cd := 0.0
var dash_v := Vector3.ZERO
var ground := true
var air_t := 0.0
var bob := 0.0
var charge := 0.0                      # 集氣秒數
var fire_cd := 0.0
var rec := 0.0                         # 後座
var melee_t := 9.0
var melee_i := 0
var melee_hit := true
var mode := 0                  # 手砲模式：0 速射、1 霰射、2 貫穿（數字鍵或滾輪）
func set_mode(m: int) -> void:
	m = posmod(m, 3)
	if m == mode:
		return
	mode = m
	rec = .8
	g.sfx("rift_ready", -4.0)
	g.note("mode")
var slide := false             # 陡坡滑行
var slide_t := 0.0
var slide_d := 0.0
var slide_k := 0.0
var slide_s := "steal"         # 這次用哪一種滑法
var legs: RiftSam              # 第一人稱看得到的下半身
var burn := 0.0                        # 焚燒量表 0～1（重擊用）
var over := 0.0                        # 限制解除
var shake := 0.0
var fov_k := 0.0
var gait_f := 0.0                      # 跑步相位（與鐵騎部隊同一套步態）
var aim_k := 0.0                       # 手砲舉起的程度：開火／集氣才舉，停火馬上放下
var aim_t := 9.0
var sway := Vector2.ZERO
var slam := 0                          # 0 無 1 升空 2 下墜
var slam_t := 0.0
var arm_r: Node3D
var arm_l: Node3D
var petals: Array = []
var mat: ShaderMaterial
var muzzle: Node3D
var lamp: OmniLight3D
var shots: Array = []                  # [位置, 速度, 等級, 已飛距離, 已命中表]
var swords: Array = []
var grip_r: MeshInstance3D
var buster: MeshInstance3D
var sl_t := 9.0                        # 揮劍計時
var sl_i := 0                          # 0 右橫斬 1 左橫斬 2 雙劍劈
var sl_hit := true
var heavy := false
var kick := 0                          # 1 飛踢中
var cast := {}                         # 測試用輸入

func setup(game) -> void:
	g = game
	cam = Camera3D.new()
	cam.fov = 80
	cam.near = .04
	cam.far = 3000
	add_child(cam)
	cam.make_current()
	mat = g.world.prop_mat(0.0)
	mat.set_shader_parameter("fixed_i", Vector4(.06, .3, 0, 0))
	mat.set_shader_parameter("wear_k", .55)
	RiftSam.skin_mat(mat, int(g.opt["skin"]))   # 第一人稱的手臂也跟著換色
	var M: Dictionary = g.world.models
	var put := func(par: Node3D, nm: String, at := Vector3.ZERO, flip := false) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = M[nm][0]
		mi.material_override = mat
		mi.position = at
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position *= .86
		mi.scale = Vector3(-.86 if flip else .86, .86, .86)
		par.add_child(mi)
		return mi
	arm_r = Node3D.new()
	cam.add_child(arm_r)
	put.call(arm_r, "fp_arm")
	put.call(arm_r, "fp_arm", Vector3(0, -.02, -.40))
	buster = put.call(arm_r, "buster", Vector3(0, .002, .015))
	muzzle = Node3D.new()
	muzzle.position = Vector3(0, 0, .33)
	arm_r.add_child(muzzle)
	for i in range(4):
		var h := Node3D.new()
		h.rotation.z = i * PI / 2
		arm_r.add_child(h)
		var pt: MeshInstance3D = put.call(h, "petal", Vector3(0, .066, .20))
		petals.append(pt)
	arm_l = Node3D.new()
	cam.add_child(arm_l)
	put.call(arm_l, "fp_arm", Vector3.ZERO, true)
	put.call(arm_l, "fp_arm", Vector3(0, -.02, -.40), true)
	put.call(arm_l, "hand_grip")
	for q in [[arm_l, false], [arm_r, true]]:   # 最終形態的雙劍
		var sw: MeshInstance3D = put.call(q[0], "blade_sword", Vector3(0, -.028, .085))
		sw.rotation.y = -PI / 2 if not q[1] else PI / 2
		sw.visible = false
		swords.append(sw)
	grip_r = put.call(arm_r, "hand_grip", Vector3.ZERO, true)
	grip_r.visible = false
	legs = RiftSam.make(g.world, 0, int(g.opt["skin"]))
	legs.spring = false
	legs.visible = false
	for q in ["torso", "head"]:
		(legs.j[q] as Node3D).visible = false
	for c in (legs.j["hip"] as Node3D).get_children():   # 腰部的開口也藏起來
		if c is MeshInstance3D:
			(c as MeshInstance3D).visible = false
	g.add_child(legs)
	lamp = OmniLight3D.new()
	lamp.omni_range = 9
	lamp.light_energy = 0
	cam.add_child(lamp)
	lamp.position = Vector3(.25, -.15, -1.1)
	pos.y = g.core.ground(pos.x, pos.z)

func key(a: String) -> bool:
	if cast.has(a):
		return bool(cast[a])
	if not g.can_act():
		return false
	match a:
		"fire":
			return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		"charge":
			return Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		"run":
			return Input.is_physical_key_pressed(RiftGame.KEYS["run"])
		"jump":
			return Input.is_physical_key_pressed(RiftGame.KEYS["jump"])
	return false

func look(rel: Vector2) -> void:
	var s: float = .0022 * float(g.opt.get("mouse_sens", 1.0))
	yaw -= rel.x * s
	pitch = clampf(pitch - rel.y * s * (-1.0 if bool(g.opt.get("invert_y", false)) else 1.0), -1.45, 1.45)
	sway = (sway - rel * .00045).clamp(Vector2(-.06, -.06), Vector2(.06, .06))

func fwd() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))
func aim() -> Vector3:
	return -cam.global_transform.basis.z
func eye() -> Vector3:
	return pos + Vector3(0, EYE, 0)

func press(a: String) -> void:   # 單次動作
	match a:
		"dash":
			if dash_cd <= 0.0 and dash_n >= 1.0:
				var w := _wish()
				if w.length() < .1:
					w = fwd()
				lunge = -1
				dash_n -= 1.0
				dash_v = w.normalized() * (36.0 if over > 0 else 26.0)
				dash_t = .18
				g.eye.rush(.10)
				dash_cd = .16
				g.sfx("rift_dash")
				for i in range(16):
					g.fx.emit(pos + Vector3(0, 1.0, 0) + FxCore.rdir() * .3, -dash_v * .12 + FxCore.rdir() * 2.0, g.C_FLAME * 1.4 if over <= 0 else g.C_OVER * 1.4, .22, .35, 3.0, 4)
		"melee":   # 突進：鎖定準心附近的蟲，瞬間貼身再打；打完馬上可以接下一隻
			if slam > 0 or lunge >= 0 or melee_t < .13:
				return
			charge = 0.0
			var d: int = g.duel_target()
			if d >= 0:
				_lunge(d, 1)
				return
			var id: int = g.lunge_target(48.0)
			if id >= 0:
				if over <= 0.0 and int((g.core.info(id) as PackedFloat32Array)[3]) < 3:   # 小蟲：直接進連段
					g.duel_begin(id)
				else:
					_lunge(id, 0)
			elif over > 0.0:   # 最終形態：飛踢，落地爆炸
				kick = 1
				air_t = 0.0
				ground = false
				vel = aim() * 70.0 + Vector3(0, 9.0, 0)
				g.sfx("rift_dash")
			else:
				vel += aim() * 9.0
				_swing()
		"slam":
			if burn >= 1.0 and slam == 0:
				burn = 0.0
				slam = 1
				slam_t = 0.0
				vel = Vector3(vel.x * .4, 21.0, vel.z * .4)
				g.sfx("rift_dash")
				g.note("slam")

func _lunge(id: int, k: int) -> void:
	lunge = id
	lunge_t = 0.0
	lunge_k = k
	dash_t = 0.0
	ground = false
	g.sfx("rift_dash")

func _swing() -> void:
	if over > 0.0:
		kick = 0
		g.quake(pos + aim() * 2.0, 8.0, 40.0, true)
		shake = .9
		return
	melee_t = 0.0
	melee_i = (melee_i + 1) % 3
	melee_hit = false
	g.sfx("m_whoosh_m")

func _lunge_step(dt: float) -> void:
	lunge_t += dt
	var i: PackedFloat32Array = g.core.info(lunge)
	if i.is_empty() or i[4] == 9 or lunge_t > 1.15:
		lunge = -1
		vel *= .35
		return
	var to := Vector3(i[0], i[1], i[2]) - eye()
	var d := to.length()
	var near := i[6] + 1.5
	var sp := 90.0 if over > 0 else 75.0
	vel = to / maxf(d, .01) * minf(sp, maxf(0.0, d - near) / maxf(dt, .001) + 6.0)
	if d < near + 1.4:
		var id := lunge
		lunge = -1
		vel = vel.limit_length(14.0) + Vector3(0, 4.0, 0)
		if lunge_k == 1:
			g.duel_begin(id)
			return
		yaw = lerp_angle(yaw, atan2(-to.x, -to.z), .7)
		pitch = lerpf(pitch, clampf(asin(to.y / maxf(d, .1)), -.9, .9), .6)
		_swing()
	else:
		var c: Color = g.C_OVER if over > 0 else g.C_FLAME
		for k in range(4):
			g.fx.emit(pos + Vector3(0, 1.0, 0) + FxCore.rdir() * .5, -vel * .06, c * 1.5, .3, .35, 2.0, 4)

func _wish() -> Vector3:
	var w := Vector2.ZERO
	if cast.has("move"):
		w = cast["move"]
	elif g.can_act() and not g.mission.slow_():
		w = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)))
	var f := fwd()
	return (f * w.y + Vector3(-f.z, 0, f.x) * w.x).limit_length(1.0)

var dmg_win := 0.0                     # 最近一秒受到的傷害（會隨時間消退）
var blast_t := 9.0
func blast_hurt(d: float, from: Vector3) -> void:   # 爆炸：半秒內的第二發之後只剩兩成，一群次蟄蟲同時炸也不會秒殺
	hurt(d * g.mission.dmg_k * (.2 if blast_t < .5 else 1.0), from)
	blast_t = 0.0
func hurt(d: float, from: Vector3) -> void:
	if g.duel.on and g.duel.small and not g.god:   # 小蟲連段中不是完全無敵，但也不會因此倒下
		hp = maxf(minf(hp, 12.0), hp - d * .35)
		g.hud.hit_from(from, .5)
		return
	if g.god or g.phase_safe():
		return
	d *= .55 if over > 0 else 1.0
	d = minf(d, maxf(0.0, 42.0 - dmg_win))   # 一秒內最多掉 42：滿血不可能瞬間倒下
	dmg_win += d
	var ab := minf(armor, d * .7)
	armor -= ab
	d -= ab
	hp -= d
	hurt_t = 0.0
	shake = minf(.5, shake + .06 + d * .01)   # 受傷不搖畫面，改成往反方向輕輕一頓（R95）
	g.hud.hit_from(from, clampf(.55 + (d + ab) * .05, .55, 1.0), ab / maxf(.01, ab + d))
	var fl := cam.global_basis.inverse() * (pos - from).normalized()
	lag_v += Vector3(fl.x, 0, fl.z) * 1.1
	g.sfx("rift_hurt")
	if hp <= 0.0:
		hp = 0.0
		g.player_down()

func step(dt: float) -> void:
	hurt_t += dt
	blast_t += dt
	dmg_win = maxf(0.0, dmg_win - dt * 42.0)
	dash_cd -= dt
	fire_cd -= dt
	melee_t += dt
	dash_n = minf(3.0, dash_n + dt * (1.6 if over > 0 else .95))
	if over > 0.0:
		burn = minf(1.0, burn + dt * .10)
	elif hurt_t > 4.5:
		hp = minf(100.0, hp + dt * 14.0)
	# 移動
	var w := _wish()
	var run := key("run") and w.dot(fwd()) > .3
	var sp := 3.8   # 一般人的速度（使用者 R95 試玩後指定：原本太快）：小跑 3.8、全力跑 6.6 公尺／秒；推進器也等比例放慢
	if run:
		sp = 6.6
	if over > 0.0:
		sp *= 1.35
	if charge > .2:
		sp *= .82
	var a := (7.0 if not run else 4.5) if ground else 2.5
	# 陡坡（R44）：往下自動盜壘式滑行；往上走得慢，按跳就噴射上去
	var nn: Vector3 = g.core.normal(pos.x, pos.z)
	var gr := Vector2(nn.x, nn.z).length() / nn.y
	var dn := Vector3(nn.x, 0, nn.z).normalized() if gr > .05 else Vector3.ZERO
	var upw := -w.dot(dn)
	if not slide and ground and slam == 0 and dash_t <= 0.0 and lunge < 0 and gr > .80 and ((upw < -.2 and vel.dot(dn) > 2.0) or (gr > 1.15 and upw < .2)):
		slide = true
		slide_t = 0.0
		slide_s = ["steal", "steal_hand", "steal_two"][randi() % 3]
		vel = dn * maxf(6.0, vel.dot(dn))
		g.sfx("rift_land", -6.0)
	if slide:
		slide_t += dt
		if (gr < .42 and slide_t > .35) or not ground and air_t > .25 or dash_t > 0.0 or slam > 0 or lunge >= 0 or (Vector2(vel.x, vel.z).length() < 2.5 and slide_t > .5) or upw > .6 and slide_t > .5:
			slide = false
	if upw > .1 and ground:
		sp *= 1.0 - clampf(gr * .5, 0.0, .5) * upw
	var h := Vector3(vel.x, 0, vel.z).lerp(w * sp, minf(1.0, dt * a))
	if slide:
		h = Vector3(vel.x, 0, vel.z) + (dn * 14.0 * minf(1.3, gr) + Vector3(-dn.z, 0, dn.x) * w.dot(Vector3(-dn.z, 0, dn.x)) * 9.0) * dt
		h = (h * exp(-dt * .4)).limit_length(19.0)
		slide_d -= dt
		if slide_d <= 0.0 and ground:
			slide_d = .04
			var q0 := pos + h.normalized() * 1.1
			q0.y = g.core.ground(q0.x, q0.z)
			for i in range(2):
				g.slide_dust(q0, h + Vector3(0, (q0.y - pos.y) / 1.1 * h.length(), 0), .88)
	vel.x = h.x
	vel.z = h.z
	vel.y -= 30.0 * dt
	if slam > 0:
		slam_t += dt
		if slam == 1 and vel.y < 2.0:
			slam = 2
			vel = Vector3(0, -58, 0) + aim() * Vector3(1, 0, 1) * 18.0
		if slam == 2:
			vel.y = -58.0
			for i in range(3):
				g.fx.emit(eye() + FxCore.rdir() * .8, Vector3(0, 24, 0), g.C_FLAME * 1.6, .45, .4, 1.0, 4)
	elif key("jump"):
		if ground:
			vel.y = 9.0
			if slide:
				vel.y = 11.0
				slide = false
			elif gr > .6 and upw > .3:   # 面向陡坡起跳：推進器全開，直接飛上去
				vel.y = 21.0
				fuel = maxf(.15, fuel - .25)
				shake = maxf(shake, .4)
				g.sfx("rift_dash")
				for i in range(26):
					g.fx.emit(pos + FxCore.rdir() * .4, Vector3(0, -10, 0) + FxCore.rdir() * 4.0, g.C_FLAME * 1.7, .35, .45, 2.0, 4)
			ground = false
			air_t = 0.0
			g.sfx("rift_jump")
		elif fuel > 0.02 and vel.y < 11.0 and air_t > .10:   # 推進器：按住空白鍵
			vel.y += 72.0 * dt
			fuel -= dt * (.18 if over > 0 else .42)
			if randf() < dt * 60.0:
				g.fx.emit(pos + Vector3(randf_range(-.2, .2), .4, randf_range(-.2, .2)), Vector3(0, -9, 0) + vel * .3, g.C_FLAME * 1.5, .3, .35, 1.0, 4)
	if dash_t > 0.0:
		dash_t -= dt
		vel.x = dash_v.x
		vel.z = dash_v.z
		vel.y = maxf(vel.y, -1.0)
	if lunge >= 0:
		_lunge_step(dt)
		if not g.can_act() and not cast.has("fire"):
			return
	var hs0 := Vector2(vel.x, vel.z).length()
	var np := pos + vel * dt
	var gh: float = g.core.ground(np.x, np.z)
	var rise := gh - pos.y
	var hd := Vector2(np.x - pos.x, np.z - pos.z).length()
	if rise > .25 + hd * 1.35 and gh > np.y:   # 岩壁太陡：沿著牆滑
		var n: Vector3 = g.core.normal(np.x, np.z)
		var nf := Vector3(n.x, 0, n.z).normalized()
		var v := vel - nf * minf(0.0, vel.dot(nf))
		np = pos + Vector3(v.x, vel.y, v.z) * dt
		gh = g.core.ground(np.x, np.z)
		if gh - pos.y > .25 + hd * 1.35 and gh > np.y:
			np = Vector3(pos.x, np.y, pos.z)
			gh = g.core.ground(np.x, np.z)
	np = g.core.solid(np, .5)
	np.z = clampf(np.z, g.zmin, 835.0)
	np.x = clampf(np.x, -365.0, 365.0)
	gh = g.core.ground(np.x, np.z)
	var was := ground
	if np.y <= gh + (.32 + hd * .7 if was and vel.y <= 0.5 else 0.0):
		np.y = gh
		if not was:
			_land(-vel.y)
		ground = true
		air_t = 0.0
		vel.y = maxf(vel.y, 0.0) if vel.y > 0.5 else 0.0
		if over > 0 and run and hs0 > 12.0:   # 推進滑行：貼地噴焰、捲起煙塵
			for k in range(2):
				g.fx.emit(pos + Vector3(randf_range(-.3, .3), .15, randf_range(-.3, .3)) - vel * .02, -vel * .12 + Vector3(0, randf_range(.5, 3), 0), (g.C_OVER if over > 0 else g.C_FLAME) * .9, .3, .4, 2.0, 4)
			g.fx.emit(pos - vel * .03, Vector3(randf_range(-3, 3), 2, randf_range(-3, 3)), Color(.10, .045, .035), 1.6, 1.0, 1.5, 0, 2.0)
		fuel = minf(1.0, fuel + dt * 1.1)
	else:
		ground = false
		air_t += dt
		if kick == 1:
			for k in range(3):
				g.fx.emit(pos + Vector3(0, .6, 0) + FxCore.rdir() * .5, -vel * .15, g.C_OVER * 1.4, .4, .4, 2.0, 4)
			if air_t > .12 and g.near_any(pos + Vector3(0, 1, 0), 2.2) or air_t > 1.6:
				_kick_end()
	pos = np
	if gh < -3.0 and pos.y < gh + 1.5 and lunge < 0 and g.world.lava(pos.x, pos.z):   # 掉進熔岩裂縫：受傷，推進器緊急噴射彈出
		g.pl.hurt(9.0, pos - Vector3(0, 3, 0))
		vel.y = 34.0
		vel += (Vector3(-sin(yaw), 0, -cos(yaw))) * 6.0
		ground = false
		g.sfx("rift_dash")
	var hs := Vector2(vel.x, vel.z).length()
	if ground and hs > 1.0 and not slide:
		bob += dt * minf(hs, 16.0) * .75
		var f0 := gait_f
		gait_f = fposmod(gait_f + dt * minf(hs, 26.0) / float(g.core.loco(clampf(hs, .6, 12.0), 0.0)[61]), 1.0)
		if hs0 < 26.0 and (f0 > gait_f or (f0 < .5 and gait_f >= .5)):   # 腳步聲踩在著地的瞬間
			g.sfx("step", -7.0)
			if g.world.forest and pos.y < .0:
				for i in range(8):
					g.fx.puff(Vector3(pos.x, .05, pos.z) + FxCore.rdir() * Vector3(.4, 0, .4), Vector3(randf_range(-2, 2), randf_range(2, 4.5), randf_range(-2, 2)) + vel * .25, Color(.35, .8, .95), randf_range(.05, .12), .7, .2, 0.0, 2)
			for i in range(4):
				g.fx.emit(pos + FxCore.rdir() * .25 + Vector3(0, .1, 0), Vector3(randf_range(-1, 1), randf_range(.5, 1.6), randf_range(-1, 1)), Color(.10, .05, .04), .5, .8, 2.0, 0, 1.0)
	# 手砲：左鍵連射，右鍵集氣（放開發射）
	if over > 0.0:
		_blades(dt)
	var ch := key("charge") and melee_t > .3 and slam == 0 and over <= 0.0
	if ch:
		var c0 := charge
		charge += dt * (1.7 if over > 0 else 1.0)
		if c0 < .12 and charge >= .12:
			g.sfx("g_charge", -4.0)
			chg_p = g.last_p
		for m in [.55, 1.35]:
			if c0 < m and charge >= m:
				shake = maxf(shake, .12)
		if c0 < 1.8 and charge >= 1.8:   # 集滿後按住：低沉的循環嗡鳴
			g.sfx("g_charge_hold", -6.0)
			chg_h = g.last_p
	elif charge > 0.0:
		for q_ in [chg_p, chg_h]:
			if q_ != null:
				(q_ as AudioStreamPlayer).stop()
		chg_p = null
		chg_h = null
		if charge > .3:
			fire(1 if charge < 1.35 else 2)
		charge = 0.0
	aim_t += dt
	if ch or (over <= 0.0 and key("fire") and melee_t > .24):
		aim_t = 0.0
	aim_k = move_toward(aim_k, 1.0 if aim_t < .16 else 0.0, dt * (14.0 if aim_t < .16 else 6.5))
	if over <= 0.0 and key("fire") and not ch and fire_cd <= 0.0 and melee_t > .24 and slam == 0 and aim_k > .7:
		fire(0)
	if melee_t > .05 and not melee_hit:
		melee_hit = true
		_strike()
	_shots(dt)
	_view(dt, run, hs)

func _land(v: float) -> void:
	if kick == 1:
		_kick_end()
		return
	if slam == 2:
		slam = 0
		shake = 1.0
		g.quake(pos, 15.0, 26.0, true)
		return
	slam = 0
	shake = maxf(shake, clampf(v * .02, 0.0, .5))
	dip_v -= clampf(v * .11, 0.0, 3.2)
	g.sfx("rift_land", clampf(v - 18.0, -12.0, 0.0))

func fire(lv: int) -> void:
	var o := muzzle.global_position
	var d := aim()
	# 準心指到的點：手砲在右手，彈道要收斂到準心
	var far: float = g.core.march(cam.global_position, d, 220.0)
	var r: PackedFloat32Array = g.core.ray(cam.global_position, d, far, .3)
	var tp := cam.global_position + d * maxf(r[1], 4.0)
	d = (tp - o).normalized()
	if g.mission is RiftField:
		(g.mission as RiftField).boss.shot(o, aim(), lv)
	var sp: float = [190.0, 170.0, 150.0][lv]
	if lv == 0 and mode == 1:   # 霰射（R96）：一槍一發重砲，扇面內的小蟲一槍斃命、大隻貼臉直接破防
		for i in range(14):
			shots.append([o, (d + FxCore.rdir() * .075).normalized() * sp, 0, 222.0, {}])
	elif lv == 0 and mode == 2:   # 貫穿：慢、穿透，打甲殼與大隻
		shots.append([o, d * 260.0, 1, 0.0, {}, 2.0])   # R96：威力三倍，一槍貫穿整排
	else:
		shots.append([o, d * sp, lv, 0.0, {}])
	rec = [.45, .9, 1.3][lv] if mode == 0 or lv > 0 else 1.0
	# 後座（R95）：速射約半度、霰射三度半、貫穿四度半、集氣四到六度；彈簧自己回正，不影響落點
	var m_ := lv + 2 if lv > 0 else mode
	kick_v += Vector2([1.3, 13.0, 13.0, 10.0, 15.0][m_] * randf_range(.88, 1.12), [3.0, 9.0, 10.0, 8.0, 13.0][m_])
	roll_v += [.35, 1.3, .9, 1.2, 2.2][m_] * (1.0 if randf() < .5 else -1.0)
	fire_cd = [.125, .88, .80][mode]
	if mode > 0 and lv == 0:
		shake = maxf(shake, .22)
		vel -= d * (1.6 if ground else 3.0)
		for i in range(5):   # 槍口煙
			g.fx.puff(o + d * .2, d * randf_range(2, 6) + FxCore.rdir() * 1.2 + Vector3(0, .8, 0), Color(.10, .11, .11), randf_range(.05, .11), randf_range(.35, .7), 3.0, 2.2, 3)
	_muzzle([0, 1, 2, 3, 3][m_], [.13, .27, .21, .30, .44][m_])
	var c: Color = g.C_FLAME if over > 0 else g.C_TEAL
	if lv > 0:
		g.fx.emit(o, d * 2.0, c * 2.2, [.0, .45, .7][lv], .07, 0.0, 1)
	if lv > 0:
		g.fx.emit(o, d * 3.0, c * 1.2, .3, .35, 0.0, 2, [3.0, 6.0][lv - 1])
		shake = maxf(shake, [.25, .5][lv - 1])
		vel -= d * [2.0, 5.0][lv - 1]
		for i in range(14 * lv):
			g.fx.emit(o, d * randf_range(6, 26) + FxCore.rdir() * 5.0, c * 1.8, .09, .3, 3.0, 3)
	g.slowmo.press([0.0, 3.0, 3.0, 4.0, 6.0][m_])
	g.sfx(["g_rapid", "g_shotgun", "g_pierce", "g_cfire", "g_cfire"][m_], [-4.0, 1.5, 1.0, -3.0, 1.5][m_], [1.0, 1.0, 1.0, 1.28, 1.0][m_])
	lamp.light_color = c
	lamp.light_energy = [1.0, 1.8, 2.6][lv]

var chg_h: AudioStreamPlayer
var chg_p: AudioStreamPlayer    # 集氣聲：放開就停
var mz: Array = []              # 槍口焰：正面一片、沿槍管兩片交叉
var mz_t := 9.0
var roll_v := 0.0
var roll_p := 0.0
func _muzzle(k: int, r: float) -> void:
	if mz.is_empty():
		for i in range(3):
			var q := MeshInstance3D.new()
			q.mesh = QuadMesh.new()
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/muzzle.gdshader")
			q.material_override = m
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			muzzle.add_child(q)
			mz.append(q)
	mz_t = 0.0
	var a := randf() * TAU
	for i in range(3):
		var q: MeshInstance3D = mz[i]
		var m: ShaderMaterial = q.material_override
		m.set_shader_parameter("kind", float(k))
		m.set_shader_parameter("sd", randf())
		m.set_shader_parameter("col", Vector3(1.0, .42, .10) if over > 0 else Vector3(.12, 1.0, .82))
		(q.mesh as QuadMesh).size = Vector2.ONE * r * 2.0 if i == 0 else Vector2(r * [1.0, 1.5, .55, 1.6][k], r * [3.2, 2.4, 6.5, 4.0][k])
		q.basis = Basis(Vector3(0, 0, 1), a) if i == 0 else Basis(Vector3(0, 0, 1), a + i * PI * .5) * Basis(Vector3(1, 0, 0), PI * .5)
		q.position = Vector3(0, 0, .03) if i == 0 else Vector3(0, 0, (q.mesh as QuadMesh).size.y * .42)
func _muzzle_step(dt: float) -> void:
	mz_t += dt
	for q in mz:
		(q as MeshInstance3D).visible = mz_t < .050
		((q as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("k", 1.0 - mz_t / .060)
	roll_v += (-roll_p * 420.0 - roll_v * 24.0) * dt
	roll_p += roll_v * dt

func _shots(dt: float) -> void:
	var c: Color = g.C_TEAL
	var i := 0
	while i < shots.size():
		var s: Array = shots[i]
		var p: Vector3 = s[0]
		var v: Vector3 = s[1]
		var lv: int = s[2]
		var len_ := v.length() * dt
		var d := v.normalized()
		var wall: float = g.core.march(p, d, len_)
		var dead := wall < len_ - .01
		var left := wall
		var q := p
		for k in range(1 if lv == 0 else 14):   # 集氣砲貫穿
			var r: PackedFloat32Array = g.core.ray(q, d, left, [.42, .8, 1.7][lv])
			if r[0] < 0:
				break
			var id := int(r[0])
			var hpnt := q + d * r[1]
			if not (s[4] as Dictionary).has(id):
				s[4][id] = 1
				g.shot_hit(id, hpnt, d, lv, float(s[5]) if s.size() > 5 else (4.0 if s[3] >= 222.0 else 1.0), 3 + lv if s.size() <= 5 and lv > 0 else (2 if s.size() > 5 else (1 if s[3] >= 222.0 else 0)))
			if lv == 0:
				dead = true
				wall = 0.0
				break
			q = hpnt + d * .6
			left -= r[1] + .6
			if left <= 0:
				break
		var e := p + d * wall
		if lv == 0:
			var sc: bool = s[3] >= 222.0   # 霰射八發疊在一起：細一點、暗一點，離槍口一公尺才開始畫
			g.fx.beam(p - d * 1.1 if not sc or s[3] > 223.0 else p + d * 1.2, p + d * minf(len_, wall + .2), c * (2.6 if not sc else 1.1), .045 if not sc else .022, .045)
			g.fx.emit(p + d * minf(len_, wall), Vector3.ZERO, c * 1.5, .26, .04)
		else:
			var near := clampf((float(s[3]) - 2.0) / 14.0, 0, 1)   # 剛出膛貼著鏡頭：細一點、暗一點，不刷白畫面
			g.fx.beam(p - d * 5.0 if s[3] > 6.0 else p + d * 1.2, e, c * (1.6 + lv) * (.35 + .65 * near), .10 * lv * (.35 + .65 * near), .16)
			g.fx.emit(e, Vector3.ZERO, Color(2, 2, 2) + c * 2.0, .6 * lv, .05)
			g.fx.emit(e, Vector3.ZERO, c * 1.3, 1.5 * lv, .06)
			for k in range(2 * lv):
				g.fx.emit(p + d * randf() * len_, FxCore.rdir() * 3.0, c * 1.4, .12, .4, 2.0, 3)
		if dead and wall > 0.0:
			g.shot_wall(e, d, lv)
		s[0] = p + d * len_
		s[3] += len_
		if dead or s[3] > 260.0:
			shots.remove_at(i)
		else:
			i += 1

func _strike() -> void:   # 火焰拳腳：扇形範圍
	var d := aim()
	var o := eye() + d * 1.6
	shake = maxf(shake, .3)
	var c: Color = g.C_FLAME
	for i in range(26):
		g.fx.emit(o + FxCore.rdir() * .5, d * randf_range(4, 16) + FxCore.rdir() * 4.0, c * 1.5, randf_range(.18, .5), randf_range(.2, .45), 3.0, 4)
	var n: int = g.punch(o + d * .8, d, 3.4 if melee_i < 2 else 4.4)
	if n > 0:
		g.sfx("m_heavy" if melee_i >= 2 else "m_mid", -1.0)
		g.stop_t = .055
		shake = maxf(shake, .55)
		g.fb(o + d * 1.2, d * 3.0, 2.2, .5, 0, 0.0, 1.2)

func _view(dt: float, run: bool, hs: float) -> void:
	_muzzle_step(minf(dt, .02))
	shake = maxf(0.0, shake - dt * 2.6)
	lines = lerpf(lines, clampf((vel.length() - 28.0) / 70.0, 0, 1), minf(1.0, dt * 10.0))
	rec = maxf(0.0, rec - dt * (4.5 if rec > .5 else 6.0))
	for s_ in 2:   # 阻尼彈簧，略欠阻尼：槍會往後頂、再回彈一點
		kick_v += (-kick_p * 420.0 - kick_v * 26.0) * dt * .5
		kick_p += kick_v * dt * .5
	var acc := cam.global_transform.basis.inverse() * ((vel - pv_) / maxf(dt, .004))
	pv_ = vel
	for s_ in 2:
		lag_v += (-lag * 190.0 - lag_v * 17.0 - acc.limit_length(160.0) * .055) * dt * .5
		lag += lag_v * dt * .5
		dip_v += (-dip * 150.0 - dip_v * 15.0) * dt * .5
		dip += dip_v * dt * .5
	lag = lag.limit_length(.16)
	sway = sway.lerp(Vector2.ZERO, minf(1.0, dt * 9.0))
	lamp.light_energy = maxf(0.0, lamp.light_energy - dt * 60.0)
	if charge > .2:
		lamp.light_color = g.C_FLAME if over > 0 else g.C_TEAL
		lamp.light_energy = maxf(lamp.light_energy, minf(3.5, charge * 2.4))
	var t: float = g.time
	var k: float = shake * shake * float(g.opt.get("pov_shake", 1.0))
	var b := Vector3(sin(bob) * .022, -absf(cos(bob)) * .035, 0) * clampf(hs / 16.0, 0.0, 1.0) * (1.0 if ground else 0.0) * (.25 if run else 1.0) * float(g.opt.get("pov_head", 1.0))
	slide_k = move_toward(slide_k, 1.0 if slide else 0.0, dt * (5.5 if slide else 4.0))
	var sk := smoothstep(0.0, 1.0, slide_k)
	_legs(dt)
	cam.position = pos + Vector3(0, EYE + dip - .80 * sk, 0) + b + Vector3(sin(t * 61.0), sin(t * 73.0 + 1.0), sin(t * 57.0 + 2.0)) * k * .07
	cam.rotation = Vector3(pitch + sin(t * 47.0) * k * .03 + rec * .004 + kick_p.x * .30, yaw + sin(t * 53.0) * k * .03, -clampf(vel.dot(cam.global_transform.basis.x), -40, 40) * .0024 + sin(t * 41.0) * k * .03 + roll_p * .18)
	fov_k = lerpf(fov_k, (7.0 if run and hs > 8 else 0.0) + (24.0 if dash_t > 0 or slam == 2 or lunge >= 0 else 0.0) + (4.0 if over > 0 else 0.0) - minf(charge, 1.4) * 3.0, minf(1.0, dt * 8.0))
	cam.fov = 80.0 + fov_k * float(g.opt.get("pov_fov", 1.0))
	# 右臂：手砲
	var rb := Vector3(sin(bob) * .010, -absf(cos(bob)) * .012, 0) * clampf(hs / 16.0, 0, 1) * (1.0 if ground else 0.0) * (.25 if run else 1.0)
	var ck := clampf(charge / 1.35, 0.0, 1.0)
	# 收在右下角、斜斜指向準心（前縮），不是整隻手伸直
	var o := Vector3(.315, -.275, -.33) + rb + Vector3(sway.x, sway.y, 0) + Vector3(0, .018, .085) * rec + Vector3(-.035, .02, .02) * ck + Vector3(sin(t * 57.0), sin(t * 71.0), 0) * .0035 * ck
	o += Vector3(0, kick_p.y * .05, kick_p.y * .55)
	var rx := -.10 * rec - kick_p.x * .9 - .16
	var ry := .30
	var bz := Basis.from_euler(Vector3(rx, PI + ry, .0))
	var sw_r := _swing_arm(1.0, hs)
	var sw_l := _swing_arm(-1.0, hs)
	var ak := smoothstep(0.0, 1.0, aim_k)
	o = sw_r.origin.lerp(o, ak)
	bz = sw_r.basis.slerp(bz.orthonormalized(), ak)
	var pr := _punch_curve() if melee_i == 0 or melee_i == 2 else 0.0
	o = o.lerp(Vector3(.05, -.13, -.80), pr)
	bz = bz.orthonormalized().slerp(Basis.from_euler(Vector3(0, PI + .06, 0)), pr)
	o += lag + Vector3(0, dip * .35, 0)
	arm_r.transform = arm_r.transform.interpolate_with(Transform3D(bz * Basis.from_euler(Vector3(-lag.y * 1.6, lag.x * 1.8, lag.x * 2.2)), o), minf(1.0, dt * (34.0 if melee_t < .4 else 24.0)))
	for i in range(4):
		(petals[i] as Node3D).rotation.x = -.05 - ck * .95 - rec * .25
		(petals[i] as Node3D).position = Vector3(0, .066 + ck * .012, .19)
	if over > 0.0:
		_view_blades(dt, rb, t)
		return
	# 左臂：平時收在左下，格鬥時出拳；舉砲集氣時扶住砲管
	var ol := sw_l.origin + Vector3(sway.x, sway.y, 0)
	var bl := sw_l.basis
	# 舉砲時左手也抬起來，擺在左下角（雙手施法的構圖）
	ol = ol.lerp(Vector3(-.285, -.275, -.40) + rb * 1.3 + Vector3(sway.x, sway.y, 0) + Vector3(sin(t * 57.0), sin(t * 71.0), 0) * .0035 * ck + Vector3(0, .012, .03) * rec, ak)
	bl = bl.orthonormalized().slerp(Basis.from_euler(Vector3(-.30, PI - .34, .35)), ak)
	if melee_i == 1:
		ol = ol.lerp(Vector3(-.02, -.12, -.72), _punch_curve())
		bl = bl.orthonormalized().slerp(Basis.from_euler(Vector3(.0, PI - .18, 1.2)), _punch_curve())
	if slide_s == "steal_hand" and slide_k > 0.0:   # 左手往旁邊撐地
		var hk := smoothstep(0.0, 1.0, slide_k)
		ol = ol.lerp(Vector3(-.50, -.52, -.42) + Vector3(sin(t * 47.0), sin(t * 61.0), 0) * .006, hk)
		bl = bl.orthonormalized().slerp(Basis.from_euler(Vector3(.75, PI + .35, .5)), hk)
	ol += lag * 1.15 + Vector3(0, dip * .4, 0)
	arm_l.transform = arm_l.transform.interpolate_with(Transform3D(bl.orthonormalized() * Basis.from_euler(Vector3(-lag.y * 1.6, lag.x * 1.8, lag.x * 2.4)), ol), minf(1.0, dt * (34.0 if melee_t < .4 else 20.0)))
	if melee_t < .30:
		var f := (arm_l if melee_i == 1 else arm_r).global_position
		for i in range(3):
			g.fx.emit(f + FxCore.rdir() * .08, FxCore.rdir() * .8 + vel, g.C_FLAME * 1.2, .13, .22, 2.0, 4)
	if over > 0.0 and randf() < dt * 30.0:
		var f2 := (arm_l if randf() < .5 else arm_r).global_transform * Vector3(randf_range(-.05, .05), .05, randf_range(-.3, .1))
		g.fx.emit(f2, Vector3(0, 1.2, 0) + vel, g.C_FLAME * .9, .07, .35, 1.0, 4)
	mat.set_shader_parameter("glow_k", 3.2 + ck * 5.0 + rec * 2.0)

func _legs(dt: float) -> void:   # 滑行時低頭看得到自己的腿：一腳伸直、一腳收起，貼著坡面
	var low_ := smoothstep(.42, .62, -pitch) if slide_k <= .05 else 0.0   # 低頭：看得到自己在跑、在站的腿（R50）
	legs.visible = (slide_k > .05 or low_ > 0.0) and not g.duel.on and cam.current
	if not legs.visible:
		return
	if slide_k <= .05:
		var hv := Vector3(vel.x, 0, vel.z)
		var sp := hv.length()
		var L: PackedFloat32Array = g.core.loco(clampf(sp, .6, 12.0), gait_f)
		var k := clampf(sp / 2.5, 0, 1) if ground else .45
		var turn := clampf(wrapf(atan2(hv.x, hv.z) - (yaw + PI), -PI, PI), -1.0, 1.0) * k if sp > 1.0 else 0.0
		for q in range(15):
			(legs.j[RiftSam.JN[q]] as Node3D).rotation_degrees = Vector3(L[q * 3], L[q * 3 + 1], L[q * 3 + 2]) * k
		(legs.j["l_thigh"] as Node3D).visible = true
		(legs.j["root"] as Node3D).position = Vector3(0, L[46] * k, 0)
		var bs := Basis(Vector3.UP, yaw + PI + turn)
		legs.global_transform = Transform3D(bs, pos - Basis(Vector3.UP, yaw + PI).z * .16)
		var N_: Array = ["l_thigh", "r_thigh", "l_shin", "r_shin", "l_foot", "r_foot"]   # 腿配合地形：和隊友同一份解算（R96）
		var o: Array = g.core.legs(N_.map(func(q: String) -> Transform3D: return (legs.j[q] as Node3D).global_transform), legs.global_position, hv, gait_f, clampf(sp, .6, 12.0), k if ground else 0.0, dt, not ground)
		(legs.j["root"] as Node3D).position.y += float(o[6])
		for i in 6:
			(legs.j[N_[i]] as Node3D).global_transform = o[i]
		legs.global_position += Vector3(0, dip * .4 - (1.0 - low_) * .5, 0)
		return
	var lp := "steal_two" if slide_s == "steal_two" else "steal"   # 第一人稱：單腿、單腿＋左手撐地、兩腳並伸
	if legs.to != RiftSam.full(lp):
		legs.pose(lp, .01)
	(legs.j["l_thigh"] as Node3D).visible = lp == "steal_two"
	legs.step(dt)
	var v := Vector3(vel.x, 0, vel.z)
	var f := v.normalized() if v.length() > .5 else fwd()
	var n: Vector3 = g.core.normal(pos.x, pos.z)
	var x := Vector3.UP.cross(f).normalized()
	var b := Basis(x, Vector3.UP, f)
	var c := Vector3.UP.cross(n)
	if c.length() > .001:
		b = Basis(c.normalized(), asin(minf(1.0, c.length()))) * b
	legs.global_transform = Transform3D(b, pos + b.z * .30 + b.y * .22 + b.x * .10 - Vector3(0, (1.0 - smoothstep(0.0, 1.0, slide_k)) * .6, 0))

func _swing_arm(s: float, hs: float) -> Transform3D:   # 跑步擺臂：肩、肘、腕角度取自步態，換算到鏡頭座標（s＝1 右手）
	var v := clampf(hs, 0.0, 22.0)
	var G: PackedFloat32Array = g.core.loco(clampf(v, .6, 12.0), gait_f)
	var k := clampf(v / 3.0, 0, 1) * (1.0 if ground else .35)
	var i := 1 if s > 0 else 0
	var up := Vector3(lerpf(8.0, G[(3 + i) * 3], k), 0, lerpf(9.0 * -s, G[(3 + i) * 3 + 2], k))
	var lo := Vector3(lerpf(-52.0, G[(5 + i) * 3] - 6.0, k), 0, 0)
	if not ground:   # 騰空：手臂微張保持平衡
		up.x = lerpf(up.x, 14.0, .6)
	var Ru := RiftSam._e(up)
	var Rf := Ru * RiftSam._e(lo + Vector3(0, 0, 0))
	var sh := Vector3(-.215 * s, -.17, .06) + Vector3(0, .07, .06) * smoothstep(4.0, 9.0, v)   # 衝刺時抬高一點，看得到雙手交替
	var w := sh + Ru * Vector3(0, -.30, 0) + Rf * Vector3(0, -.225, 0)
	var z := Rf * Vector3(0, -1, 0)
	var y := (Rf * Vector3(-s, 0, 0) + Rf * Vector3(0, 0, .45)).normalized()
	y = (y - z * y.dot(z)).normalized()
	var fl := Basis(Vector3.UP, PI)
	return Transform3D(fl * Basis(y.cross(z), y, z), fl * w + Vector3(0, 0, -.06))

func _punch_curve() -> float:
	return clampf(melee_t / .04, 0, 1) * (1.0 - smoothstep(.10, .24, melee_t)) if melee_t < .24 else 0.0

# ───────────── 最終形態：雙手水晶劍 ─────────────
func enter_final() -> void:
	over = 1.0
	charge = 0.0
	shots.clear()
	buster.visible = false
	grip_r.visible = true
	for q in petals:
		(q as Node3D).visible = false
	for q in swords:
		(q as Node3D).visible = true
	var p: PackedVector3Array = mat.get_shader_parameter("pal")
	for k in RiftSam.FINAL_PAL:
		p[k] = RiftSam.FINAL_PAL[k]
	mat.set_shader_parameter("pal", p)

func leave_final() -> void:
	over = 0.0
	buster.visible = true
	grip_r.visible = false
	for q in petals:
		(q as Node3D).visible = true
	for q in swords:
		(q as Node3D).visible = false

func _kick_end() -> void:
	kick = 0
	vel *= .25
	shake = 1.0
	g.quake(pos + aim() * Vector3(1, 0, 1), 9.0, 40.0, true)

func _blades(dt: float) -> void:
	sl_t += dt
	var dur := .52 if heavy else .30
	if kick == 0 and slam == 0 and sl_t > dur and (key("fire") or key("charge")):
		heavy = key("charge")
		sl_i = 2 if heavy else (sl_i + 1) % 2
		sl_t = 0.0
		sl_hit = false
		var n: Vector3 = g.near_front(26.0)
		if n != Vector3.ZERO and n.distance_to(eye()) > 4.0:
			vel = (n - eye()).normalized() * clampf(n.distance_to(eye()) * 6.0, 20.0, 110.0)
		g.sfx("rift_blade")
	if not sl_hit and sl_t > (.17 if heavy else .07):
		sl_hit = true
		var d := aim()
		g.slash(eye() + d * 1.2, d, sl_i, heavy)
		shake = maxf(shake, .8 if heavy else .4)

static func _hold(p: Vector3, f: Vector3, b: Vector3, right: bool) -> Transform3D:   # 前臂朝 f、劍尖朝 b
	var z := f.normalized()
	var x := (b - z * b.dot(z)).normalized() * (1.0 if right else -1.0)
	return Transform3D(Basis(x, z.cross(x), z), p)

func _view_blades(dt: float, rb: Vector3, t: float) -> void:
	var sw := Vector3(sway.x, sway.y, 0)
	var idle := sin(t * 1.6) * .008
	var gs := cos(TAU * gait_f) * clampf(Vector2(vel.x, vel.z).length() / 9.0, 0, 1) * (1.0 if ground else .3)   # 持劍也跟著步伐前後擺
	var R := [Vector3(.31, -.27 + idle - .05 * gs, -.44 + .15 * gs) + rb + sw, Vector3(-.10, .30, -1), Vector3(-.42, .72, -.5)]
	var L := [Vector3(-.31, -.29 - idle + .05 * gs, -.44 - .15 * gs) + rb * Vector3(-1, 1, 1) + sw, Vector3(.10, .30, -1), Vector3(.45, .66, -.5)]
	var dur := .52 if heavy else .30
	if sl_t < dur:
		var u := clampf(sl_t / (dur * .62), 0, 1)
		u = u * u * (3.0 - 2.0 * u)
		var bk := smoothstep(dur * .72, dur, sl_t)
		if sl_i == 2:
			for h in [[R, 1.0], [L, -1.0]]:
				var a: Array = h[0]
				a[0] = (Vector3(.16 * h[1], .16, -.40).lerp(Vector3(.10 * h[1], -.30, -.66), u)).lerp(a[0], bk)
				a[1] = Vector3(0, .8, -.6).lerp(Vector3(0, -.35, -1), u).lerp(a[1], bk)
				a[2] = Vector3(.25 * h[1], 1.0, .25).lerp(Vector3(-.08 * h[1], -.45, -1), u).lerp(a[2], bk)
		else:
			var s := 1.0 if sl_i == 0 else -1.0
			var a: Array = R if sl_i == 0 else L
			a[0] = (Vector3(.46 * s, .02, -.42).lerp(Vector3(-.20 * s, -.17, -.60), u)).lerp(a[0], bk)
			a[1] = Vector3(.5 * s, .1, -.8).lerp(Vector3(-.75 * s, -.1, -.7), u).lerp(a[1], bk)
			a[2] = Vector3(.75 * s, .6, .25).lerp(Vector3(.0, .0, -1), sin(u * PI)).lerp(Vector3(-1.0 * s, -.25, .05), u).lerp(a[2], bk)
	if kick == 1:
		R[0] = Vector3(.42, -.12, -.30)
		L[0] = Vector3(-.42, -.12, -.30)
		R[2] = Vector3(.8, .3, .6)
		L[2] = Vector3(-.8, .3, .6)
	var k := minf(1.0, dt * (34.0 if sl_t < dur else 14.0))
	arm_r.transform = arm_r.transform.interpolate_with(_hold(R[0], R[1], R[2], true), k)
	arm_l.transform = arm_l.transform.interpolate_with(_hold(L[0], L[1], L[2], false), k)
	mat.set_shader_parameter("glow_k", 3.6 + (2.5 if sl_t < dur else 0.0))
	mat.set_shader_parameter("overdrive", 0.0)
	lamp.light_color = g.C_OVER
	lamp.light_energy = maxf(lamp.light_energy, .45)
