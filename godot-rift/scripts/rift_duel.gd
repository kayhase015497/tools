class_name RiftDuel
extends Node3D
## 格鬥與連段（R2）：第三人稱。小蟲一鍵一隻，真蟄蟲四拍＋處決；打完自動衝向下一隻，直到逾時、按錯或附近沒有蟲
## 動作參考官方動畫與使用者提供的二創：火焰直拳、勾拳、肘擊、迴旋踢、上勾、抓摔、重砸
const PALM := ["point_blank", "palm_blast"]
const HIGH := ["k_fly", "k_crescent", "k_crescent2", "k_butterfly", "k_butterfly2", "k_flash", "rocket_kick", "superman"]
const DASH := ["k_fly", "k_punt", "k_punt2", "k_crescent", "k_butterfly2", "k_lunge", "superman", "iron_wall", "slide_kick", "double_stomp", "headbutt"]
const NEAR := ["k_mawashi", "k_mae", "k_yoko", "k_bassai", "k_high", "k_low", "k_butterfly", "k_crescent2", "k_smash", "k_hook", "k_shuto", "k_kicks", "k_onetwo", "clinch_knee", "body_slam", "headbutt", "mule_kick"]
const MESH := ["juvenile", "juvenile", "gnaw", "true", "true"]
## 打擊感（R40，規格在 docs/rift/ROADMAP-2.md）：所有停格、震動、鏡頭推進、慢動作只在這張表調
## stop＝停格秒數、shake＝鏡頭震動、zoom＝視角推進（度）、slow＝[慢動作秒數, 倍率]、pose＝受擊姿勢定格的幅度
const FEEL := {
	"light": {"stop": .05, "shake": .35, "zoom": 1.5, "slow": [0.0, 1.0], "pose": .10},
	"mid": {"stop": .10, "shake": .55, "zoom": 3.5, "slow": [0.0, 1.0], "pose": .22},
	"heavy": {"stop": .167, "shake": .80, "zoom": 6.0, "slow": [0.0, 1.0], "pose": .32},
	"last": {"stop": .267, "shake": 1.0, "zoom": 10.0, "slow": [.20, .35], "pose": .42},
	"counter": {"stop": .217, "shake": 1.0, "zoom": 13.0, "slow": [.17, .35], "pose": .46}}
const RUSH := .70               # 連段越長，輕中招的停格越短（第 12 連時乘上這個數）
const FINISH_EVERY := 8         # 每打倒幾隻來一次收尾重擊（長停格＋大擊飛）
const ASYM := [0.0, .012, .018, .03, .045]   # 非對稱停格：打的人比被打的早多少秒抽離（品種越硬越多）
const SNAP := .033              # 受擊先維持原姿勢兩幀，再直接跳到最大後仰（中間不補間）
var pre_id := -1                # 停格時就先挑好的下一隻（按鍵同時跳出來，停格期間按下也算）
var pre := false                # 這次的按鍵是提前出的
var buf := 0                    # 預先輸入的結果：0 沒有、1 成功、2 完美
var opener := false             # 連段第一隻：F 本身就是攻擊
var re_p := Vector3.ZERO
var snapped_ := false
var fr := 0
var wh := 0                     # 已經播過幾次風切
var zoom_v := 0.0
var dutch := 0.0                # 鏡頭傾斜（按鍵等待時）
var push_in := 0.0
var in_t := 9.0                 # 進場：從第一人稱的鏡頭滑過來
var in_x := Transform3D.IDENTITY
var back_t := 9.0               # 退場：滑回第一人稱
var back_x := Transform3D.IDENTITY
var back_f := 80.0
var flip_t := 0.0
var lift_c := 0.0
var hs := 0.0                   # 停格剩餘
var hs0 := .01
var sm_t := 0.0                 # 慢動作剩餘
var sm_k := 1.0
var white := 0.0                # 受擊白閃
var zoom := 0.0
var zoom_on := 0.0
var jit := Vector3.ZERO
var counter := false            # 蟲正要攻擊時被我們搶先
var fin_q: Array = []           # 處決串剩下的招
var bmat: ShaderMaterial
var face_ca := CameraAttributesPractical.new()
var wounds: Array = []         # [模型座標, 級別, 熱度]
var dent := 0.0                # 目前凹陷（公尺）
var dent_v := 0.0
var hit_at := Vector3.ZERO      # 最近一次命中特效的位置（測試用）
var dent_p := Vector3.ZERO
var dent_d := Vector3.FORWARD
var rip := 0                    # 已經扯掉的部位
var cu := ""                    # 特寫：impact 拳腳、face 面甲、eye 蟲頭、foot 踩地
var cu_t := 0.0
var cu_p := Vector3.ZERO
var fat := false                # 這一擊要大擊飛
var g: RiftGame
var chain := 0                 # 這次連段打倒幾隻
var chain_t := 0.0
var best := 0
var small := false
var since_big := 0
var alt := 0.0                 # 空中的目標：薩姆與蟲離地多高
var dash_a := Vector3.ZERO
var dash_d := .2
var csm := Vector3.ZERO        # 連段用的平滑鏡頭
var clk := Vector3.ZERO
var on := false
var sam: RiftSam
var bug: MultiMeshInstance3D
var id := -1
var kind := 3
var P := Vector3.ZERO          # 薩姆站位
var F := Vector3.FORWARD       # 薩姆面向
var rad := 1.7
var len_ := 4.6
var beat := 0
var beats: Array = []
var ph := 0                    # 0 進場 1 等 QTE 2 命中 3 挨打 4 結束
var t := 0.0
var off := 0.0                 # 蟲被打退的距離
var off_v := 0.0
var spin := 0.0
var spin_v := 0.0
var lift := 0.0
var lift_v := 0.0
var adv := 0.0                 # 薩姆往前踏
var ok := 0
var flash := 0.0
var shot := 0                  # 鏡位
var st := 0.0
var side := 1.0
var cam: Camera3D
var shake := 0.0
var struck := 0                # 本招已打出幾下
var used: Array = []           # 上一場用過的招式
var ghost: RiftSam             # 看不見的替身：先算出每招擊中時拳腳會到哪裡
var reach := {}                # 招式 → 每一下擊中點（角色座標：x 側、y 高、z 前）
var air := {}
var tuned := {}                # 擊中時刻校準過的招式
var con_air: Array = []        # 每一下擊中時離地多高
var con: Array = []            # 本招的擊中點
var re := Vector3.ZERO         # 蟲被打的反應：仰、扭、側翻（阻尼彈簧）
var rev := Vector3.ZERO
var body_y := 1.15
var carry := 0.0               # 抓著蟲的程度（過肩摔、甩投）
var bug_x := Transform3D.IDENTITY
var push := Vector3.ZERO       # 最後一擊的方向，屍體往那邊飛
var trail := {}
var rib := ImmediateMesh.new()
var key_l: OmniLight3D
var rim_l: OmniLight3D

func setup(game) -> void:
	g = game
	sam = RiftSam.make(g.world, 0, int(g.opt["skin"]))
	for n in sam.find_children("*", "VisualInstance3D", true, false):
		(n as VisualInstance3D).layers = 2
	add_child(sam)
	ghost = RiftSam.make(g.world, 1)
	ghost.spring = false
	ghost.visible = false
	add_child(ghost)
	g.army.solo = sam
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = g.world.bugs["true"][0]
	mm.instance_count = 1
	bug = MultiMeshInstance3D.new()
	bug.multimesh = mm
	bmat = g.world.bug_mat.duplicate()   # 自己一份：凹陷與傷口只畫在這一隻身上
	bug.material_override = bmat
	add_child(bug)
	cam = Camera3D.new()
	cam.near = .05
	cam.far = 3000
	face_ca.exposure_multiplier = .6
	add_child(cam)
	var rm := MeshInstance3D.new()
	rm.mesh = rib
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/rift_ribbon.gdshader")
	rm.material_override = sm
	rm.extra_cull_margin = 100
	add_child(rm)
	key_l = OmniLight3D.new()   # 演出打光：正面一盞偏冷、背後一盞火紅輪廓光
	key_l.light_color = Color(.86, .90, 1.0)
	key_l.light_energy = .6
	key_l.omni_range = 11.0
	add_child(key_l)
	rim_l = OmniLight3D.new()
	rim_l.light_color = Color(1.0, .30, .20)
	rim_l.light_energy = 1.7
	rim_l.omni_range = 13.0
	add_child(rim_l)
	visible = false

func start(bug_id: int) -> void:
	if (g.core.info(bug_id) as PackedFloat32Array).is_empty():
		return
	on = true
	leave = false
	visible = true
	chain = 0
	since_big = 0
	ok = 0
	trail.clear()
	csm = g.pl.cam.global_position
	clk = csm + g.pl.aim() * 6.0
	cam.fov = g.pl.cam.fov
	zoom_on = 0.0
	zoom = 0.0
	hs = 0.0
	sm_t = 0.0
	jit = Vector3.ZERO
	zoom_v = 0.0
	dutch = 0.0
	push_in = 0.0
	in_t = 0.0
	slk = 1.0
	slow_min = 0.0
	ka = Vector2.ZERO
	cu = ""
	cu_t = 0.0
	var vc := g.get_viewport().get_camera_3d()
	in_x = vc.global_transform if vc != null else g.pl.cam.global_transform
	wyaw = rad_to_deg(g.pl.yaw) + 180.0
	back_t = 9.0
	pre_id = -1
	nx = {}
	rhythm = RiftFlow.BEAT[randi() % RiftFlow.BEAT.size()]
	used_l = []
	yo = 0.0
	pin = 0.0
	orb = 0.0
	whip_t = -9.0
	_engage(bug_id, g.pl.pos, true)
	var bk := -F   # 從玩家背後那一側開始，再慢慢繞到側面
	caz = atan2(bk.x, bk.z) - .45 * side
	cav = 0.0
	chg = .75
	cds = 3.4
	cfv = 58.0
	col = 1.0
	far_c = 0.0
	pk = 0.0
	clk = g.pl.pos + Vector3(0, 1.2, 0)
	cam.make_current()
	g.sfx("rift_duel")

func _engage(bug_id: int, from: Vector3, first := false) -> void:   # 鎖定一隻：算站位、抽招、衝過去
	var i: PackedFloat32Array = g.core.info(bug_id)
	id = bug_id
	kind = int(i[3])
	small = kind < 3
	rad = i[6]
	counter = small and int(i[4]) in [1, 2]
	fat = small and (chain + 1) % FINISH_EVERY == 0
	rip = 0
	wounds = []
	dent = 0.0
	dent_v = 0.0
	if small:
		fin_q = []
	len_ = [2.0, 1.9, 2.4, 4.6, 7.0][kind]
	g.core.set_state(id, 5)
	bug.multimesh.mesh = g.world.bugs[MESH[kind]][0]
	bug.visible = true
	var bp := Vector3(i[0], 0, i[2])
	var d := bp - from
	d.y = 0
	F = d.normalized() if d.length() > .3 else (F if not first else g.pl.fwd())
	P = g.core.solid(bp - F * (rad + 1.25), .6)
	P.y = g.core.ground(P.x, P.z)
	alt = maxf(0.0, i[1] - g.core.ground(bp.x, bp.z) - 1.2) if small else 0.0
	dash_a = from
	dash_p = from
	mow = 0
	dash_d = clampf(from.distance_to(P + Vector3(0, alt, 0)) / 63.0, .10, .50)
	if small:
		beats = [str(nx["k"]) if not nx.is_empty() else _quick(from.distance_to(P))]
	else:
		beats = RiftMoves.pick((4 if kind == 3 else 7) - 1, used)   # 每場隨機抽招，最後一招一定是處決
		used = beats.duplicate()
		fin_q = RiftMoves.finisher().duplicate()
		beats.append(fin_q.pop_front())
		since_big = 0
		ok = 0
	beat = 0
	t = 0.0
	st = 0.0
	off = .7 if not small else .1
	off_v = 0.0
	spin = 0.0
	spin_v = 0.0
	re = Vector3.ZERO
	rev = Vector3.ZERO
	con = []
	lift = 0.0
	lift_v = 0.0
	adv = -1.6 if not small else -.3
	struck = 0
	flash = 0.0
	if first or not small:   # 小蟲連段鏡頭固定在同一側，只有甩鏡才換
		side = 1.0 if randf() < .5 else -1.0
	shot = 0
	if not small:
		sam.set_burnt(.05)
	ph = 5
	opener = first
	var far := from.distance_to(P + Vector3(0, alt, 0))
	tmpo = int(rhythm[chain % 8]) if small else 1
	if small and far < 5.5 and not first:   # 近的：上一招的收尾直接融進下一招的起手，邊出招邊滑步過去
		dash_d = 0.0
	elif small:
		dash_b = (P + Vector3(0, alt, 0)).lerp(from, clampf(3.2 / maxf(far, .1), 0.0, .6))
		dash_d = clampf(from.distance_to(dash_b) / 37.0, .10, .55)
		sam.pose("rush", .09)
		_face(0.0)
	else:
		dash_b = P + Vector3(0, alt, 0)
		sam.pose("rush" if randf() < .6 else "fly_punch", .09)
	g.sfx("rift_dash", -3.0)
	if first or not small:
		pre = false
		buf = 0
	if small and not first and not pre:   # 衝刺途中就能按：手快的人完全不用停
		pre = true
		g.qte.start("tap", dash_d + float(RiftFlow.SEC[tmpo]) + lerpf(.90, .52, clampf(chain / 24.0 + g.diff * .25, 0, 1)), 1)
		g.qte.at = Vector2(.5 + randf_range(-.04, .04), .62)
	if dash_d <= 0.0:
		ph = 1
		_begin()

var recent: Array = []
func _quick(d: float) -> String:   # 依情況挑招：在空中的用升空招、衝得遠的用帶衝勁的招、貼身的用踢膝肘頭錘摔；最近六招不重複
	var L_: Array = HIGH if alt > 1.6 else (DASH if d > 9.0 else NEAR)
	var a := L_.filter(func(k: String) -> bool: return not recent.has(k))
	var k_: String = (a if not a.is_empty() else L_)[randi() % maxi(1, a.size() if not a.is_empty() else L_.size())]
	recent.append(k_)
	if recent.size() > 6:
		recent.pop_front()
	return k_

func _find() -> int:   # 下一隻：近的、正前方的優先；每三隻小的才接一隻真蟄蟲；隔著岩石的不算
	var b := -1
	var bs := 1e9
	var e := P + Vector3(0, 1.4 + alt, 0)
	for k in g.core.near_ids(e, 30.0, 48):
		var i: PackedFloat32Array = g.core.info(k)
		if i[4] == 5 or i[4] == 9 or (i[3] == 4 and i[4] != 4):
			continue
		var to := Vector3(i[0], i[1], i[2]) - e
		var l := to.length()
		var s := l + (1.0 - (to / maxf(l, .01)).dot(F)) * 10.0
		if i[3] >= 3:
			s += 30.0 if since_big < 3 and i[4] != 4 else -5.0
		if s < bs and g.core.march(e, to / maxf(l, .01), l) > l - 2.5:
			bs = s
			b = k
	return b

# ── 連段銜接（R95）
var nx := {}                    # 下一招：{k, mir, exit, entry, dy}
var now_m := false              # 正在播的招是不是鏡像
var rhythm: Array = [0, 0, 1, 0, 0, 1, 0, 2]
var tmpo := 0                   # 這一擊的節奏：0 快 1 中 2 重
var used_l: Array = []
var yo := 0.0                   # 身體朝向還差目標幾度（轉身要花時間）
var yo0 := 0.0
var yo_t := 0.0
var yo_d := .1
var app_a := Vector3.ZERO       # 滑步過去的起點
var app_t := 9.0
var app_d := .1
var app_hop := 0.0
var frz := Vector3.ZERO
var frz_on := false
var dash_b := Vector3.ZERO
var wyaw := 0.0                 # 身體實際朝向（度）
func _next_move() -> void:   # 命中的瞬間就決定下一招：看下一隻在哪個方向、這一招會怎麼收
	nx = {}
	if pre_id < 0 or not small:
		return
	var i: PackedFloat32Array = g.core.info(pre_id)
	if i.is_empty() or i[3] >= 3:
		return
	var d := Vector3(i[0], 0, i[2]) - sam.global_position * Vector3(1, 0, 1)
	d.y = 0.0
	var th := rad_to_deg(wrapf(atan2(d.x, d.z) - atan2(F.x, F.z), -PI, PI))
	nx = RiftFlow.pick(now, now_m, th, d.length(), i[1] - g.core.ground(i[0], i[2]) > 2.8, int(rhythm[(chain + 1) % 8]), used_l)
	if nx.is_empty():   # 手排的招沒有銜接資料：照情況挑，從頭起手
		nx = {"k": _quick(d.length()), "mir": randf() < .5, "exit": float(sam.mv["hit"][-1][0]) + .16, "entry": 0.0, "dy": 0.0}
	used_l.append_array([now + ">" + str(nx["k"]), str(nx["k"])])
	if used_l.size() > 24:
		used_l = used_l.slice(-24)
func _begin() -> void:   # 起手：姿勢、朝向、位置三樣都從「現在」接過去
	var k: String = beats[0]
	var entry := 0.0
	var mir := randf() < .5
	if not nx.is_empty() and str(nx["k"]) == k:
		entry = float(nx["entry"])
		mir = bool(nx["mir"])
	nx = {}
	_play(k, mir, entry, .13)
	_face(entry)
	app_a = sam.global_position
	app_t = 0.0
	var th := _t_hit()
	app_d = clampf(app_a.distance_to(P) / 11.0, .10, maxf(.10, th - .045))
	yo_d = clampf(absf(yo0) / 720.0, .07, maxf(.08, th - .04))
	sam.glide()
	app_hop = clampf((app_a.distance_to(P) - 1.5) * .10, 0.0, .34)   # 遠的：雙腳離地噴射進場，不拖腳
	sam.vw = clampf([.10, .133, .24][tmpo] * (float(sam.mv["hit"][0][0]) - sam.e0) / th, .09, .26)
	sam.step(0.0)
func _face(entry: float) -> void:   # 把「現在朝向」和「新招起手朝向」的差額存進 yo，再慢慢轉掉
	var y1 := rad_to_deg(atan2(F.x, F.z))
	var tb := sam.clip_turn(sam.mv, entry) if not sam.mv.is_empty() else 0.0
	yo0 = wrapf(wyaw - y1 - tb, -180.0, 180.0)
	yo = yo0
	yo_t = 0.0
	yo_d = clampf(absf(yo0) / 720.0, .07, .25)
	sam.from["turn"] = Vector3(0, tb, 0)
func _t_hit() -> float:   # 從現在到命中大約幾秒（以節奏為準）
	return float(RiftFlow.SEC[tmpo])
func _pre_rate() -> float:   # 命中前的播放速度：快招俐落、重招先沉再爆發，不再整段固定加速
	var H: Array = sam.mv["hit"]
	var c := (float(H[0][0]) - sam.e0) / float(RiftFlow.SEC[tmpo])
	if tmpo == 2:
		return clampf(c, .7, 1.4) * (.72 if sam.mt < float(sam.mv.get("w", 0.0)) else 1.55)
	return clampf(c, .85, 2.0)

var leave := false
func _link() -> void:   # 打倒一隻 → 接下一隻
	if leave or g.mission.cut_chain():   # 玩家按空白鍵收招；或 劇情要往下走：打完這隻就收
		_finish()
		return
	chain += 1
	chain_t = g.rt
	best = maxi(best, chain)
	since_big += 1
	g.on_chain(chain, kind)
	var n := pre_id
	pre_id = -1
	var i: PackedFloat32Array = g.core.info(n) if n >= 0 else PackedFloat32Array()
	if i.is_empty() or i[4] == 9 or i[4] == 5:   # 先挑好的那隻被隊友打掉了：換一隻，按鍵不變
		n = _find()
		nx = {}
		if n >= 0 and int((g.core.info(n) as PackedFloat32Array)[3]) >= 3 and pre:
			pre = false
			buf = 0
			g.qte.on = false
	if n < 0:
		_finish()
	else:
		_engage(n, sam.global_position)

func _kill_small() -> void:
	var o := bug_x.origin
	g.core.place(id, o, F)
	g.core.boss(id, 1.0)
	var v := push * randf_range(31, 42) + Vector3(0, randf_range(3, 7), 0)
	if fat:
		v = push * 64.0 + Vector3(0, 11.0, 0)
	elif tmpo < 2:   # 快招、中招：依招式決定怎麼倒，不是每隻都往前飛
		var s := F.cross(Vector3.UP) * (-1.0 if now_m else 1.0)
		match str(RiftFlow.FALL.get(now, "fold")):
			"fold":
				v = F * randf_range(13, 19) + Vector3(0, 2.5, 0)
			"spin":
				v = F * randf_range(6, 10) - s * randf_range(13, 20) + Vector3(0, 3.5, 0)
			"launch":
				v = F * randf_range(4, 8) + Vector3(0, randf_range(17, 23), 0)
			"slam":
				v = F * 5.0 + Vector3(0, 9.0, 0)
				g.deb.mark(o, 1.3, false)
				for k in range(9):
					var a := TAU * k / 9.0
					g.fx.puff(Vector3(o.x, g.core.ground(o.x, o.z) + .1, o.z), Vector3(cos(a) * 6.0, .8, sin(a) * 6.0), Color(.30, .20, .14), .5, .7, 2.4, 2.0, 0)
	if g.core.hit(id, 99.0, v, 0.0) != 2:
		g.core.set_state(id, 9)
	id = -1
	bug.visible = false

var slk := 1.0                  # 主角的慢動作倍率（R96）：接招、等按鍵時慢，按下去瞬間恢復
var slow_min := 0.0             # 命中之後至少慢這麼久，手快的人也看得到
func waiting() -> bool:
	return on and ph in [0, 1, 2, 5] and (slow_min > 0.0 or g.qte.on and g.qte.state == 1)
func step(dt: float) -> void:   # dt＝真實時間
	if not on:
		return
	if hs <= 0.0:
		slow_min = maxf(0.0, slow_min - dt)
	var sw := (.20 if g.qte.kind != "hold" else .45) if waiting() else 1.0
	slk = lerpf(slk, sw, 1.0 - exp(-dt * (40.0 if sw > slk else 16.0)))
	white = maxf(0.0, white - dt * 14.0)
	if ph == 7:
		_outro_step(dt)
		return
	if ph == 6:
		if rider.step(dt):
			_rider_end()
		return
	if g.qte.state == 2 and pre and buf == 0:   # 停格、衝刺途中按對：記下來，時機一到立刻出招
		buf = g.qte.grade
	if hs > 0.0:
		zoom += dt * 9.0   # 停格時鏡頭繼續往前推，結束後彈回
	else:
		for k_ in 2:
			zoom_v += (-zoom * 460.0 - zoom_v * 17.0) * dt * .5
			zoom += zoom_v * dt * .5
	if hs > 0.0:   # 停格：只停打的人和被打的；鏡頭、火星、按鍵都照常
		hs -= dt
		fr += 1
		shake = maxf(0.0, shake - dt * 2.0)
		if not snapped_ and hs0 - hs >= minf(SNAP, hs0 * .6):
			snapped_ = true
			re += re_p
		jit = push * (1.0 if fr % 2 else -1.0) * .032 * clampf(hs / hs0, 0, 1) * (1.0 + rad * .4) if snapped_ else Vector3.ZERO
		sam.step(dt * 1.2 if hs < minf(ASYM[kind], hs0 * .35) else 0.0)
		_place(0.0)
		_camera(dt)
		if hs <= 0.0:
			jit = Vector3.ZERO
			if not snapped_:
				snapped_ = true
				re += re_p
		return
	if sm_t > 0.0:
		sm_t -= dt
		dt *= sm_k
	dt *= slk
	t += dt
	st += dt
	flash = maxf(0.0, flash - dt * 5.0)
	shake = maxf(0.0, shake - dt * 2.6)
	var q: RiftQte = g.qte
	var last := beat >= beats.size() - 1
	match ph:
		5:   # 推進衝刺
			if t >= dash_d:
				t = 0.0
				if small:
					ph = 1
					struck = 0
					_begin()
					if opener:   # 連段的第一隻：F 本身就是攻擊
						ph = 2
						sam.release()
				else:
					ph = 0
		0:   # 出招預備：推進器點火、蓄勢，同時跳出亂數按鍵
			if t > (.42 if beat == 0 else .02):
				ph = 1
				t = 0.0
				struck = 0
				_play(beats[beat])
				g.sfx("rift_spool", -5.0)
				if not pre:
					_ask(beat, 0.0)
				if not small and (last or randf() < .5):   # 蓄勢時切面甲、蟲頭或踩地的特寫；處決一定有
					_close("face" if last else ["face", "eye", "foot"][randi() % 3], .62 if last else .42)
		1:
			off_v += (.25 - off) * 5.0 * dt
			if last and q.kind == "hold" and buf == 0:   # 處決：按住蓄力，推進器越燒越亮
				_power(q.fill)
			if q.state == 2 or buf > 0:
				_power(0.0)
				ph = 2
				ok += maxi(buf, q.grade if q.state == 2 else 0)
				if last and _rider_ok():
					buf = 0
					_rider_start()
					return
				buf = 0
				pre = false
				if sm_t <= 0.0:   # 慢 → 快：按對的瞬間加速砸下去
					sm_t = .12
					sm_k = 1.2
				sam.release()
				g.sfx("rift_dash", -2.0)
			elif small and (q.state == 3 or not q.on) and not q.wrong:   # 逾時：連段自然結束，不受傷
				_finish()
				return
			elif q.state == 3 or not q.on:
				ph = 3
				t = 0.0
				pre = false
		2:
			var m: Dictionary = sam.mv
			if sam.playing():
				var H: Array = m["hit"]
				if now in PALM and struck == 0:
					if wh == 0 and not small:
						_close("palm", .5)
					var pp := sam.tip("r_farm")
					for i in range(4):
						var o_ := FxCore.rdir() * randf_range(.25, .6)
						g.fx.emit(pp + o_, -o_ * 7.0, Color(1.6, 1.3, 1.5), randf_range(.02, .05), .13, 0.0, 3)
					g.fx.emit(pp, Vector3.ZERO, Color(2.2, 1.8, 2.0), .22, .034, 0.0, 1)
				if wh < H.size() and sam.mt >= float(H[wh][0]) - .05:   # 風切聲比命中早一點
					wh = maxi(wh, struck) + 1
					g.sfx(["m_whoosh_l", "m_whoosh_m", "m_whoosh_h"][tmpo if small else 2], [-4.0, -3.0, -2.0][tmpo if small else 2])
				while struck < H.size() and sam.mt >= float(H[struck][0]):
					_impact(H[struck], struck == H.size() - 1, last and fin_q.is_empty())
					if struck == H.size() - 1 and last and RiftMoves.RIP.has(now):
						_rip(int(RiftMoves.RIP[now]))
					struck += 1
					if hs > 0.0:
						break
				if hs > 0.0:
					return_step(0.0)
					return
			if small:
				if struck >= (m.get("hit", [0]) as Array).size() or not sam.playing():
					if id >= 0:
						_kill_small()
					if not sam.playing() or sam.mt >= (float(nx["exit"]) if not nx.is_empty() else float(m["hit"][-1][0]) + .15):   # 收招播到銜接表上的收尾幀：腳落地了才接下一招
						_link()
						return
				return_step(dt)
				return
			# 招式快收尾就接下一招：連綿不斷
			if not sam.playing() or (struck >= (m["hit"] as Array).size() and (sam.mt > float(m["end"]) - (.02 if last else .16) or (buf > 0 and sam.mt > float(m["hit"][-1][0]) + .09))):   # 先按好了就取消收招，直接接下一招
				if last and not fin_q.is_empty():   # 處決：自動接下一段
					struck = 0
					shot = (shot + 1 + randi() % 5) % 7
					st = 0.0
					_play(fin_q.pop_front())
					sam.release()
					g.sfx("rift_dash", -2.0)
				else:
					_next()
		3:
			if struck >= 0 and t > .08:
				struck = -1
				sam.pose("hurt", .10)
				shake = .9
				off_v = -7.0
				adv = -.2
				flash = .6
				g.sfx("rift_hurt")
				g.sfx("rift_claw")
				g.pl.hp = maxf(6.0, g.pl.hp - (5.0 if small else 8.0 if kind == 3 else 11.0))
				for i in range(24):
					g.fx.emit(P + Vector3(0, 1.3, 0) + F * .3, FxCore.rdir() * 6.0 - F * 4.0, g.C_TEAL * 1.6, .06, .4, 2.0, 3)
			adv = lerpf(adv, -1.5, minf(1.0, dt * 6.0))
			if t > (.5 if not small else .3):
				if small:
					_finish()
					return
				_next()
	return_step(dt)

func warm() -> void:   # 進場先把每招的擊中點算好，不要第一次出招時才算（處決招要 10 毫秒以上）
	for k in RiftMoves.M:
		if not (k as String).begins_with("x_"):
			_tune(k, false)
			_tune(k, true)
# 慢蓄、快打、重收：擊中前加速、打完放慢
func _rate() -> float:
	var H: Array = sam.mv.get("hit", [])
	if ph == 1:
		return _pre_rate() if small else .7
	if ph == 2 and now in PALM and not H.is_empty() and sam.mt < float(H[0][0]):
		return .75   # 看得到光往掌心收
	if ph == 2 and not H.is_empty():
		if sam.mt < float(H[-1][0]):
			return _pre_rate() if small else 1.5
		return ([1.5, 1.3, 1.0][tmpo] * (.72 if chain % 4 == 3 else 1.0)) if small else .95   # 每四隻留一點殘勢給人看
	return 1.55 if small else 1.0
func _ask(b: int, extra: float) -> void:   # 出按鍵；extra＝提前出的話多給的時間
	var q: RiftQte = g.qte
	var hard := clampf(g.diff, 0, 1)
	if b >= beats.size() - 1:
		q.start("hold", .65, 1, "finish")
	elif kind == 4 and b % 3 == 2:
		q.start("chain", lerpf(.95, .68, hard) + extra, 3)
	elif randf() < .18:
		q.start("chain", lerpf(1.0, .72, hard) + extra, 2)
	else:
		q.start("tap", lerpf(1.1, .72, hard) + extra, 1, "parry" if beats[b] == "parry_cross" else "")
func _ask_small(extra: float) -> void:
	g.qte.start("tap", extra + .55 + lerpf(.95, .60, clampf(chain / 24.0 + g.diff * .25, 0, 1)), 1)
	g.qte.at = Vector2(.5 + randf_range(-.04, .04), .62)

var now := ""                   # 正在播的招式名稱
# 大蟲受擊（T6）：凹進去、留下燒紅的傷口；同一處打第二下就把那片甲殼整塊掀飛
func _wound(tp: Vector3, v: Vector3, cls: String) -> void:
	var X := bug_x.affine_inverse()
	var l := X * tp
	var b := l
	var m := 9e9
	for q in _skin():
		var d := q.distance_squared_to(l)
		if d < m:
			m = d
			b = q
	dent_p = b
	dent_d = (X.basis * v).normalized()
	dent = {"light": .07, "mid": .13}.get(cls, .24) * (1.0 if not small else .5)
	dent_v = 0.0
	if cls == "light" or small:
		return
	for w in wounds:
		if (w[0] as Vector3).distance_to(b) * len_ < .55:
			w[2] = .9
			if int(w[1]) == 1:
				w[1] = 2
				w[0] = (w[0] as Vector3).lerp(b, .5)
				g.deb.gibs(tp, (v * .4 - F * .5) * 9.0 + Vector3(0, 7, 0), kind, 7, 2.6)
				re_p *= 1.5
				off_v *= 1.5
				g.sfx("hit_shell", 3.0, .7)
				g.sfx("rift_screech", -3.0, 1.1)
				for i in range(12):
					g.fx.puff(tp, (FxCore.half(Vector3.UP) - F * .4) * randf_range(3, 9), Color(.30, .012, .016), randf_range(.06, .14), randf_range(.5, .9), .6, 0.0, 1)
			return
	if wounds.size() >= 6:
		wounds.pop_front()
	wounds.append([b, 1, .9])
func _hurt_step(dt: float) -> void:   # 凹陷彈回來一點、傷口慢慢冷掉；停格時不動
	if hs <= 0.0:
		dent_v += (-(dent - .0) * 260.0 - dent_v * 20.0) * dt
		dent = clampf(dent + dent_v * dt, -.06, .3)
		for w in wounds:
			w[2] = maxf(.30, float(w[2]) - dt * .22)
	bmat.set_shader_parameter("dent", Vector4(dent_p.x, dent_p.y, dent_p.z, maxf(0.0, dent) / len_))
	bmat.set_shader_parameter("dent_d", dent_d)
	bmat.set_shader_parameter("flash_r", .7 if small else .9)
	bmat.set_shader_parameter("wound_n", wounds.size())
	var A: Array = []
	for i in range(6):
		A.append(Vector4(wounds[i][0].x, wounds[i][0].y, wounds[i][0].z, float(wounds[i][1]) + float(wounds[i][2])) if i < wounds.size() else Vector4.ZERO)
	bmat.set_shader_parameter("wound", A)
func _rip(lv: int) -> void:   # 扯下翅膀、頭角、腳：斷口噴血、碎塊飛出
	rip = maxi(rip, lv)
	var p := bug_x * Vector3(0, .12, .05 if lv == 4 else .45)
	g.deb.gibs(p, -F * 4.0 + Vector3(0, 6, 0), kind, 4, 1.2)
	for i in range(34):
		g.fx.emit(p + FxCore.rdir() * .3, FxCore.half(Vector3.UP) * randf_range(3, 12), Color(.55, .02, .06), randf_range(.08, .26), randf_range(.5, 1.0), 1.0)
	for i in range(8):
		g.fx.puff(p, FxCore.rdir() * randf_range(2, 6), Color(.22, .01, .018), randf_range(.1, .3), randf_range(.5, .9), .6, 0.0, 1)
	g.sfx("rift_claw", 3.0, .8)
	g.sfx("rift_screech", 0.0, 1.15)
# 超近特寫（使用者 2027-01-03 指定多一點）：短短切一下就回來
func _close(k: String, sec: float, p := Vector3.ZERO) -> void:
	cu = k
	cu_t = sec
	cu_p = p
func _close_cam() -> bool:
	if cu == "":
		return false
	var s := F.cross(Vector3.UP) * side
	var a := cu_p
	var o := Vector3.ZERO
	var f := 40.0
	match cu:
		"impact":   # 側面中景（T1）：兩邊的輪廓都完整，接觸點在畫面中央偏上；蟲越大退越遠
			a = a.lerp(sam.global_position + Vector3(0, 1.0, 0), .30 if small else .48)
			o = s * (3.15 + rad * 1.15 + (0.0 if small else .8)) - F * (.55 + rad * .15) + Vector3(0, .05 if small else .35, 0)
			f = 43.0 if small else 47.0
		"face":
			a = (sam.j["head"] as Node3D).global_transform * Vector3(0, .16, .05)
			o = F * .78 + s * .42 - Vector3(0, .06, 0)
			f = 34.0
		"eye":
			a = bug_x * Vector3(0, .06, .42)
			o = -F * (1.1 + rad * .9) + s * (1.0 + rad * .5) + Vector3(0, .1, 0)
			f = 40.0
		"palm":   # 右後方看手掌貼上去，光往掌心收
			a = sam.tip("r_farm")
			o = s * 1.9 - F * .85 + Vector3(0, .28, 0)   # 側面近景：人在一邊、手掌在中央、蟲在另一邊
			a += Vector3(0, .05, 0) - F * .25
			f = 50.0
		"beam":   # 正側面：人在一邊、蟲在中間、光束從背後穿出去
			a = a.lerp(sam.global_position + Vector3(0, 1.1, 0), .5) + F * (rad * 1.3 + 1.0)
			o = s * (4.6 + rad * 1.5) + Vector3(0, .9, 0)
			f = 56.0
		"foot":
			a = (sam.j["l_shin" if side > 0 else "r_shin"] as Node3D).global_position
			o = s * .95 + F * .5 - Vector3(0, .42, 0)
			f = 46.0
	var p := a + o
	var bc := P + F * (1.35 + rad * .8 + maxf(0.0, off)) + Vector3(0, 1.0 + (alt if small else lift * .6), 0)   # 鏡頭不准進蟲的身體：離蟲心至少「半徑＋1.2 公尺」
	var bd := p - bc
	if bd.length() < rad + 1.2:
		p = bc + bd.normalized() * (rad + 1.2)
	p.y = maxf(p.y, g.core.ground(p.x, p.z) + .25)
	var fr_ := p - a   # 有岩石擋住就往前收
	var free_: float = g.core.march(a, fr_.normalized(), fr_.length())
	if free_ < fr_.length() - .1:
		if free_ < 1.6:
			cu = ""
			return false
		p = a + fr_.normalized() * (free_ - .25)
	var jj := Vector3(sin(g.rt * 83), sin(g.rt * 71 + 1), 0) * shake * shake * .05
	cam.position = p + jj
	cam.look_at(a + jj * .5, Vector3.UP)
	cam.fov = f
	return true

func _play(k: String, mir := randf() < .5, entry := 0.0, blend := .11) -> void:
	now = k
	now_m = mir
	wh = 0
	_tune(k, mir)
	var key := k + ("~" if mir else "")
	con = reach[key]
	con_air = air[key]
	sam.play(tuned[key], entry, blend)
func _tune(k: String, mir: bool) -> void:
	var key := k + ("~" if mir else "")
	var m: Dictionary = tuned.get(key, {})
	if m.is_empty():
		m = RiftMoves.of(k, mir).duplicate(true)
		tuned[key] = m
		var q := m.duplicate()
		q.erase("plant")
		ghost.global_transform = Transform3D.IDENTITY
		ghost.ang = RiftSam.full("guard").duplicate()
		ghost.play(q)
		ghost.release()
		var a: Array = []
		for h in m["hit"]:
			var at_ := float(h[0])   # 擊中時刻對準肢體伸得最前面的那一瞬（旋身招差幾百分之一秒就轉過頭）
			var bz := -9.0
			for s in range(-5, 6):
				ghost.mt = float(h[0]) + s * .01
				ghost._apply(ghost._sample(ghost.mt), 0.0)
				var z := ghost.tip(h[1]).z - absf(s) * .004
				if z > bz:
					bz = z
					at_ = ghost.mt
			if not m.has("carry"):
				h[0] = at_
			ghost.mt = float(h[0])
			ghost._apply(ghost._sample(ghost.mt), 0.0)
			var r := ghost.root_at()
			a.append(ghost.tip(h[1]) + Vector3(0, r.z, r.x))
			air.get_or_add(key, []).append(r.z)
		reach[key] = a

var skin := {}   # 蟲的外表取樣點（模型座標）
func _skin() -> PackedVector3Array:
	var k: String = MESH[kind]
	if not skin.has(k):
		var V: PackedVector3Array = (g.world.bugs[k][0] as Mesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var o := PackedVector3Array()
		var n := maxi(1, int(V.size() / 420.0))
		for i in range(0, V.size(), n):
			if absf(V[i].x) < .26:   # 翅膀、腿尖不算，要打在身體上
				o.append(V[i])
		skin[k] = o
	return skin[k]
# 擊中瞬間把拳腳送到蟲身上：出手時靠過去、收招時退回來。回傳 [世界座標的位移, 權重]
func _touch(gap: float) -> Array:
	var H: Array = sam.mv.get("hit", [])
	if ph != 2 or con.size() != H.size() or H.is_empty() or (sam.mv.has("carry") and sam.mt > float(H[0][0])):
		return [Vector3.ZERO, 0.0]
	var t0 := float(H[0][0])
	var t1 := float(H[-1][0])
	var w := smoothstep(t0 - .15, t0 - .01, sam.mt) * (1.0 - smoothstep(t1 + .05, t1 + .30, sam.mt))
	if w <= 0.0:
		return [Vector3.ZERO, 0.0]
	var i := 0
	while i < H.size() - 1 and sam.mt > float(H[i][0]) + .02:
		i += 1
	var B := Basis(Vector3.UP, atan2(F.x, F.z))
	var q := P + Vector3(0, alt, 0) + F * gap + B * (con[i] as Vector3)
	var m := 9e9
	var b := q
	for v in bug_x * _skin():
		var d := v - q
		d.y *= 2.5   # 站在地上時沒辦法上下移，優先找同高度的部位
		var s := d.length_squared()
		if s < m:
			m = s
			b = v
	if not small:   # 大蟲：腳掌陷進殼裡幾公分
		b += F * .07
	if hs <= 0.0:   # 停格時不重算：蟲被打歪會讓目標跳走，人會被整個拉開
		aimv = aimv.lerp((b - q).limit_length(2.4), 1.0 if w < .1 or w > .97 else .6)
	return [aimv * w, w]
var aimv := Vector3.ZERO

func _power(k: float) -> void:
	for m in sam.mats:
		m.set_shader_parameter("glow_k", 3.2 + k * 3.2)
	if k <= 0.0:
		return
	shake = maxf(shake, k * .34)
	var c := g.C_FLAME if not sam.fin else g.C_OVER
	for i in range(1 + int(k * 5)):   # 火星往拳心收攏
		var o := FxCore.rdir() * randf_range(.8, 1.9)
		g.fx.emit(sam.global_position + Vector3(0, 1.3, 0) + o, -o * 3.4, c * (1.0 + k * 1.5), .05 + k * .05, .26, 0.0, 3)

func return_step(dt: float) -> void:   # 位置、噴焰、鏡頭
	off += off_v * dt
	off_v *= exp(-dt * 5.0)
	off = clampf(off, -.35, 7.0)
	spin += spin_v * dt
	spin_v *= exp(-dt * 4.0)
	spin = lerpf(spin, 0.0, minf(1.0, dt * 2.6))
	for k_ in 2:
		rev += (-re * 150.0 - rev * 8.5) * dt * .5
		re += rev * dt * .5
	lift += lift_v * dt
	lift_v -= 16.0 * dt
	if lift < 0:
		lift = 0
		lift_v = 0
	if ph == 4:
		return
	sam.step(dt * _rate())
	_place(dt)
	_jets(dt)
	_camera(dt)

func _next() -> void:
	beat += 1
	t = 0.0
	if beat >= beats.size():
		if ok >= beats.size() - 1:   # 贏了：處決，接著打下一隻
			_win_big()
			_link()
		else:
			_finish()
		return
	ph = 0
	shot = (shot + 1 + randi() % 5) % 7
	st = 0.0
	if randf() < .4:
		side = -side

func _impact(h: Array, end_hit: bool, last: bool) -> void:
	if ph != 6:
		_place(0.0)   # 先把拳腳放到最後的位置，特效才會貼齊
	var pw: float = h[2]
	var fly: int = h[3]
	var tp := sam.tip(h[1])
	off_v = (2.0 + pw * 5.0) * (1.0 if small else 1.25) if fly != 2 else -5.0
	var lv: Vector3 = sam.tv.get(h[1], F)
	lv = lv.normalized() if lv.length() > 2.0 else F
	var sv := lv.dot(F.cross(Vector3.UP))
	push = (F * .8 + lv * .6).normalized()
	rev += Vector3(5.0 * clampf(lv.y + .35, -1, 1), -9.0 * sv, 7.0 * sv) * minf(pw, 2.0) * (1.0 if small else .95 if end_hit else .6)   # 大蟲也要整隻被打歪，不是只有閃光
	spin_v = -2.2 * sv * pw
	if fly == 1:
		lift_v = (4.5 + pw * 2.4) * (1.0 if end_hit else .45)   # 同一招後面還有下一腳：先別打飛，不然下一腳踢空
	elif fly == -1:
		lift_v = -14.0
	elif fly == 3:
		lift_v = 3.0
	var cls := "light" if not end_hit and pw < 1.0 else ("mid" if pw < 1.3 else "heavy")
	if (last and end_hit and not small) or fat:
		cls = "last"
	elif counter and end_hit:
		cls = "counter"
	var q: Dictionary = FEEL[cls]
	hs = float(q["stop"]) * (lerpf(1.0, RUSH, clampf(chain / 12.0, 0, 1)) if cls in ["light", "mid", "heavy"] and small else 1.0)
	if cls == "heavy" and not small:   # 大蟲的重擊停久一點
		hs += .033
	hs = maxf(hs, .05)   # 再快也不低於三幀
	hs0 = hs
	if end_hit and not last:
		slow_min = .17 if small else .10
	g.stop_t = hs
	sm_t = float(q["slow"][0])
	sm_k = float(q["slow"][1])
	shake = maxf(shake, float(q["shake"]))
	zoom = float(q["zoom"])
	white = 1.0
	flash = 1.0
	if cls != "light":
		g.eye.hit(tp, {"mid": .05, "heavy": .11, "last": .20, "counter": .20}[cls])
	snapped_ = false
	fr = 0
	zoom_v = 0.0
	re_p = Vector3(clampf(lv.y + .5, -1, 1), -sv, sv * .8).limit_length(1.0) * float(q["pose"]) * (1.0 if small else 1.45)   # 先擺到被打歪的姿勢定住，再飛出去
	var hi := 1.0 + minf(chain, 12) * .022 if small else 1.0   # 連段越長音越高
	# R97 重作：每一級一套完整的重擊聲（起音、骨肉、低頻、尾音已混好），再依部位疊殼裂；小蟲被打爆另外疊肉爆
	var hard := kind in [2, 3, 4]
	g.sfx({"light": "m_light", "mid": "m_mid", "heavy": "m_heavy", "last": "m_finish", "counter": "m_counter"}[cls], {"light": -2.0, "mid": -1.0, "heavy": 1.0, "last": 3.0, "counter": 2.5}[cls], hi)
	if hard or str(h[1]).ends_with("shin") or not small:
		g.sfx("m_shell", {"light": -9.0, "mid": -6.0, "heavy": -3.0, "last": -1.0, "counter": -2.0}[cls], hi)
	if small and end_hit:
		g.sfx("m_burst", -4.0 if cls != "light" else -7.0, hi)
	if pw >= 1.0 and sam.mv.has("jet"):
		g.sfx("hit_flame", {"light": -12.0, "mid": -9.0, "heavy": -6.0, "last": -4.0, "counter": -4.0}[cls], hi)
	if cls in ["last", "counter"]:
		g.sfx("explosion_med", -15.0, .52)
		g.slowmo.press(6.0)
	if end_hit and not last:   # 接招：慢動作版的重擊疊在上面，低頻拖得很長
		g.sfx_raw("s_hit", {"light": -7.0, "mid": -4.0, "heavy": -1.0, "last": 0.0, "counter": 0.0}[cls])
	if end_hit and (small or not last):   # 小蟲只有一拍，也要出。停格一開始就先出下一個按鍵
		if small:
			pre_id = -1 if leave or g.mission.cut_chain() else _find()
			if pre_id >= 0 and int((g.core.info(pre_id) as PackedFloat32Array)[3]) < 3:
				pre = true
				buf = 0
				_next_move()
				_ask_small(hs + .22 + (float(nx["exit"]) - sam.mt if not nx.is_empty() else .12) + float(RiftFlow.SEC[int(rhythm[(chain + 1) % 8])]) * .5)
		else:
			pre = true
			buf = 0
			_ask(beat + 1, hs + .25)
	if now in PALM:
		_close("beam", hs + .30, tp)
	elif small:
		pin = {"light": .0, "mid": .25, "heavy": .7}.get(cls, 1.0)
		if fat or tmpo == 2 and randf() < .4:
			orb = 1.0
	elif cls in ["heavy", "last", "counter"] and (not small or cls != "heavy") and (cls != "heavy" or randf() < .55):   # 重擊的瞬間切到拳腳特寫
		_close("impact", hs + .05, tp)
	if cls == "counter":
		counter = false
		g.sfx("explosion_big", -5.0, .45)
		g.hud.counter_t = .9
		g.pl.dash_n = 3.0
		g.pl.armor = minf(100.0, g.pl.armor + 6.0)
	var palm: bool = now in PALM   # 掌心砲（T13）：冷白帶淡粉，和拳腳的金橘分開
	var c := g.C_FLAME if not palm else Color(1.0, .74, .86)
	var o := P + F * (1.2 + rad * .4 + maxf(0.0, off)) + Vector3(0, 1.25 + lift, 0)
	tp += F * .10
	hit_at = tp
	var lvl: int = {"light": 0, "mid": 1}.get(cls, 2)
	var hd := (lv * .75 + F * .6).normalized()
	if not palm:
		g.fx.hit(tp, hd, lvl, [.55, .95, 1.55][lvl] * (1.0 if small else 1.35), [.10, .17, .30][lvl] + hs * .55, c)
	g.flash(tp, 1.7 + lvl * .6)
	if palm:   # 一道直柱光束、一圈衝擊波；不疊花瓣與火團，才讀得懂
		g.fx.emit(tp, Vector3.ZERO, Color(2.6, 2.3, 2.5), .5, .04, 0.0, 1)
		g.fx.emit(tp, Vector3.ZERO, c * .6, .3, .22, 0.0, 2, 1.5)
		g.flash(tp - F * .3 + Vector3(0, .5, 0), 1.6, Color(1.0, .8, .9))
		var bk := tp + F * (rad * .8) + Vector3(0, .15, 0)   # 光束從背後穿出來：從正面畫會被蟲身擋住
		for e in [[tp - F * .2, tp + F * .5], [bk, bk + F * 15.0]]:
			g.fx.beam(e[0], e[1], c * 1.5, .19, .16)
			g.fx.beam(e[0], e[1], Color(2.6, 2.4, 2.5), .08, .14)
		g.fx.emit(bk + F * rad * .8, Vector3.ZERO, c * .6, .3, .22, 0.0, 2, 1.8)
		if not small:
			off_v = 15.0   # 被轟退三公尺
		for i in range(14):
			g.fx.puff(bk, FxCore.cone(F, 24.0) * randf_range(6, 16), Color(.30, .012, .016), randf_range(.06, .14), randf_range(.4, .8), .7, 0.0, 1)
		for i in range(6):
			g.fx.puff(sam.tip(h[1]), -F * randf_range(.3, 1.2) + Vector3(0, .8, 0), Color(.20, .19, .2), randf_range(.10, .2), randf_range(.6, 1.1), .6, 1.6, 0, hs)
	elif lvl == 2:   # 重擊：停格結束才冒火，不遮住命中那一刻
		g.burst(tp + hd * .5, hd, .55 + pw * .25, hs)
		g.fx.emit(tp, Vector3.ZERO, c * .10, .3, .12, 0.0, 2, 1.0 + pw * .8, hs * .5)
	if cls in ["last", "counter"]:
		g.eye.dim(sam.global_position + Vector3(0, 1.0, 0), o, 2.3 + rad * .7)
	for i in range(int(10 + pw * 16)):   # 碎火沿打擊方向噴，越重越遠
		var v := FxCore.cone(hd, 24.0 + 12.0 * lvl) * randf_range(7, 18 + pw * 12)
		g.fx.emit(tp, v, c * randf_range(1.4, 2.6), randf_range(.025, .07), randf_range(.25, .6), 2.4, 3)
		if i % 2 == 0:
			g.fx.puff(tp, v * randf_range(.3, .6) + Vector3(0, 1.5, 0), Color(.34, .010, .018), randf_range(.06, .15), randf_range(.5, .9), .8, 0.0, 1)
	if lvl > 0:   # 血霧一團、地上一片
		g.fx.puff(tp, hd * 3.0, Color(.20, .012, .014), .5 + .3 * lvl, .45, 2.0, 1.6, 0)
		g.deb.mark(tp + Vector3(hd.x, 0, hd.z) * 1.6, [.0, 1.2, 2.0][lvl], true, Vector3(hd.x, 0, hd.z))
	_wound(tp, hd, cls)
	if ph != 6 and not palm and last and end_hit:   # 貼身砲、雙掌、處決：整團炸開
		if small:   # 小蟲收尾：停格時看清楚拳頭，之後才炸，火團也小
			g.burst(o + F * 1.0, F, 1.1, hs)
			g.sfx3("explosion_med", tp, -4.0, .06, 20.0)
		else:
			g.boom(tp + F * 1.5, 5.0 if not last else 8.0, 0.0)
		for i in range(0 if small else 5):
			g.fx.beam(tp, tp + FxCore.cone(F, 14.0) * 16.0, c * 3.0, .22, .28)

# 推進器：噴口噴焰（方向＝肢體速度的反向），拳腳拖出火弧
func _jets(_dt: float) -> void:
	var c := g.C_FLAME if not sam.fin else g.C_OVER
	var on_ := {}
	if not sam.mv.is_empty():
		for q in sam.mv["jet"]:
			var idle_: bool = sam.hold >= 0.0 and sam.hold_t > 0.0 and float(q[1]) <= sam.hold + .06
			if (sam.mt >= float(q[1]) and sam.mt <= float(q[2])) or idle_:
				on_[q[0]] = .35 if idle_ else 1.0
	if ph == 5:   # 衝刺尾焰
		for n in ["back", "l_shin", "r_shin"]:
			on_[n] = 1.0
	for n in on_:
		var k: float = on_[n]
		var p := sam.nozzle(n)
		var v: Vector3 = sam.tv.get(n, F * 12.0) if n.ends_with("farm") or n.ends_with("shin") else F * 14.0 + Vector3(0, 4, 0)
		var d := -v.normalized() if v.length() > 1.5 else -F
		if ph == 5:
			k = .45
			v = F * 9.0
		if hs > 0.0:   # 命中那一刻火焰收到三成，看得清楚打到哪
			k *= .3
		var l := (.35 + minf(.75, v.length() * .035)) * k * randf_range(.85, 1.15)
		g.fx.beam(p, p + d * l, Color(1.9, 1.2, .6) if not sam.fin else Color(1.6, 3.4, 2.6), .020 * (.5 + k), .034)
		g.fx.beam(p, p + d * l * 1.5, c * .7, .038 * (.5 + k), .034)
		for i in range(2 if k > .5 else 1):
			g.fx.emit(p + d * .1, d * randf_range(5, 13) * k + FxCore.rdir() * .9, c * 1.5, randf_range(.04, .11), randf_range(.08, .18), 2.0, 4)
	for n in ["l_farm", "r_farm", "l_shin", "r_shin"]:   # 出招的拳腳拖出連續的火弧
		var q := sam.tip(n)
		var a: Array = trail.get_or_add(n, [])
		var hot := ph == 2 and hs <= 0.0 and (sam.tv.get(n, Vector3.ZERO) as Vector3).length() > 13.0
		if not a.is_empty() and q.distance_to(a[0][0]) > 3.0:
			a.clear()
		a.push_front([q, 1.0 if hot else 0.0, g.rt])
		while a.size() > 14 or (a.size() > 0 and g.rt - float(a[-1][2]) > .11):
			a.pop_back()
	_ribbon(c)

func _ribbon(c: Color) -> void:
	rib.clear_surfaces()
	var e := cam.global_position
	for n in trail:
		var a: Array = trail[n]
		if a.size() < 3 or not a.any(func(x: Array) -> bool: return x[1] > 0.0):
			continue
		rib.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var M := (a.size() - 1) * 5   # 曲線內插：出招太快、取樣點少，直接連會變成折線
		for i in range(M + 1):
			var u := i / 5.0
			var b := mini(int(u), a.size() - 2)
			var f := u - b
			var p: Vector3 = (a[b][0] as Vector3).cubic_interpolate(a[b + 1][0], a[maxi(b - 1, 0)][0], a[mini(b + 2, a.size() - 1)][0], f)
			var q: Vector3 = (a[b][0] as Vector3).cubic_interpolate(a[b + 1][0], a[maxi(b - 1, 0)][0], a[mini(b + 2, a.size() - 1)][0], minf(1.0, f + .2)) if f < .8 else a[b + 1][0]
			var w := i / float(M)
			var s := (q - p).cross(e - p).normalized() * (.10 * sin(minf(1.0, w * 5.0 + .25) * PI * .5) * (1.0 - w))
			var k := (1.0 - w) * lerpf(float(a[b][1]), float(a[b + 1][1]), f) * .75
			for z in [-1.0, 1.0]:
				rib.surface_set_color(Color(c.r, c.g, c.b, k))
				rib.surface_set_uv(Vector2(z, w))
				rib.surface_add_vertex(p + s * z)
		rib.surface_end()

# ── 飛踢處決（T11、T12）
var rider: RiftRider
var rider_t := -99.0
func _rider_ok() -> bool:
	return not small and ok >= beats.size() - 1 and g.rt - rider_t > RiftRider.GAP and g.stop_t <= 0.0
func _rider_start() -> void:
	ph = 6
	rider_t = g.rt
	trail.clear()
	rib.clear_surfaces()
	g.qte.on = false
	rider = RiftRider.new(self)
func rider_skip() -> void:   # 跳躍鍵：直接到結尾
	if rider != null:
		if id >= 0:
			boom_kill(rider.C)
		_rider_end()
func _rider_end() -> void:
	P = rider.E
	P.y = g.core.ground(P.x, P.z)
	sam.global_position = P
	rider.free_()
	rider = null
	csm = cam.position
	clk = P + Vector3(0, 1.3, 0)
	ph = 0
	alt = 0.0
	if id >= 0:
		_finish()
	else:
		_link()
func boom_kill(c: Vector3) -> void:
	_win_big(c)
func _win_big(at := Vector3.INF) -> void:
	var c := P + F * (2.0 + rad + off) + Vector3(0, 1.0, 0) if at == Vector3.INF else at
	if id == g.boss_id and g.mission is RiftField and (g.mission as RiftField).boss.finish(c):   # 首領還有下一階段
		id = -1
		bug.visible = false
		return
	g.core.place(id, c, -F)
	if g.boss_id == -1:
		g.core.boss(id, 1.0)
	g.core.set_state(id, 9)
	id = -1
	bug.visible = false
	g.big_boom(c, 9.0 if kind == 3 else 13.0)

const POSE_ := [["cover/EyeLine", 46, 68], ["pursuit/Chase13Whole", 172, 201]]
func _outro() -> void:   # 收勢亮相（R95）：打完一輪擺個架式，鏡頭繞半圈；移動、跳躍或開火就取消
	ph = 7
	t = 0.0
	RiftMotion.read()
	var q: Array = POSE_[randi() % 2]
	sam.lib(RiftMotion.names.find(q[0]), q[1] / 30.0, q[2] / 30.0, .18)
	yo0 = 0.0
	g.qte.on = false
	orb = 1.0
	sam.step(0.0)
func _outro_step(dt: float) -> void:
	t += dt
	sam.step(dt * 1.25)
	var p := sam.global_position
	p.y = maxf(g.core.ground(p.x, p.z), p.y - dt * 9.0)
	sam.global_position = p
	P = p
	_cam_flow(dt)
	var stop := Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_D) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or g.auto_play and t > .25
	if t > .85 or stop and t > .10:
		_finish()

func _finish() -> void:   # 連段結束，回到第一人稱
	if ph != 7 and ph != 4 and small and id < 0 and chain >= 4 and not g.mission.cut_chain() and alt < .5:
		_outro()
		return
	ph = 4
	if id >= 0:   # 還抓著一隻：牠掙脫
		var c := P + F * (2.0 + rad + off) + Vector3(0, 1.0 + alt, 0)
		g.core.place(id, c, -F)
		g.core.set_state(id, 3)
		if not small:
			g.core.hit(id, 3.0, F * 6.0, 6.0)
	g.qte.on = false
	if small:   # 人現在在哪就從哪裡回第一人稱，不跳回原本的站位
		P = Vector3(sam.global_position.x, P.y, sam.global_position.z)
		P.y = g.core.ground(P.x, P.z)
	g.pl.pos = g.core.solid(P, .6) + Vector3(0, alt, 0)
	g.pl.vel = Vector3.ZERO
	g.pl.ground = alt < .3
	g.pl.yaw = atan2(-F.x, -F.z)
	g.pl.pitch = 0.0
	on = false
	visible = false
	pre = false
	pre_id = -1
	buf = 0
	back_t = 0.0   # 鏡頭滑回第一人稱，不硬切
	back_x = cam.global_transform
	back_f = cam.fov
	g.duel_end(chain > 0, kind)

func _place(_dt: float) -> void:
	if ph == 5:   # 衝刺：從上一個站位飛過去
		var k := clampf(t / maxf(dash_d, .001), 0, 1)
		var q := dash_a.lerp(dash_b, 1.0 - (1.0 - k) * (1.0 - k))
		q.y = maxf(q.y, g.core.ground(q.x, q.z))
		_plow(dash_p, q)
		dash_p = q
		sam.global_transform = Transform3D(Basis(Vector3.UP, atan2(F.x, F.z) + deg_to_rad(yo)), q)
	yo_t += _dt
	yo = yo0 * (1.0 - smoothstep(0.0, 1.0, yo_t / yo_d)) if yo_t < yo_d else 0.0
	var rr := sam.root_at() if not sam.mv.is_empty() else Vector3(adv, 0, 0)
	if not sam.mv.is_empty():
		adv = rr.x
	else:
		adv = lerpf(adv, -.3, minf(1.0, _dt * 6.0)) if ph != 3 else adv
		rr = Vector3(adv, 0, 0)
	var hi := 0
	if ph == 2 and con.size() == (sam.mv.get("hit", []) as Array).size():
		while hi < con.size() - 1 and sam.mt > float(sam.mv["hit"][hi][0]) + .02:
			hi += 1
	var rest := 1.15 if small else 1.55 if kind == 3 else 2.35
	var by := rest
	if ph in [1, 2] and not con.is_empty() and not sam.mv.has("stay"):   # stay＝爬到蟲身上的招，蟲不動。蟲的身體迎向這一招的高度；空中連擊時被一路帶上去
		var za: float = con_air[hi]
		by = clampf((con[hi] as Vector3).y - (za if con.size() > 1 or not small else 0.0), .5 if small else rest - .7, 2.9 if small else rest + .5)   # 單下的騰空招（後空翻踢）沒有「帶上去」，蟲要直接迎到腳的高度
		if con.size() > 1 and ph == 2 and (za > .4 or hi > 0 and float(con_air[hi - 1]) > .4):
			lift = lerpf(lift, clampf((con[hi] as Vector3).y - by, 0.0, za), minf(1.0, _dt * (14.0 if za > .4 else 34.0)))   # 人在空中、腳卻往下掃的招：蟲跟著腳的高度
			lift_v = 0.0
	body_y = lerpf(body_y, by, minf(1.0, _dt * 12.0))
	var gap := maxf(0.0, off) * .8 * clampf(rr.x + .3, 0, 1)   # 蟲被打退時跟上去
	var tc := _touch(gap)
	var sp: Vector3 = P + F * (rr.x + gap) + F.cross(Vector3.UP) * (rr.y * side * (1.0 - float(tc[1]))) + tc[0]
	sp.y = maxf(g.core.ground(sp.x, sp.z), P.y - .4) + rr.z + alt + (maxf((tc[0] as Vector3).y, -rr.z) if rr.z > .12 or alt > .5 else 0.0)
	if small and ph == 2 and con.size() > 0 and struck >= con.size():   # 打中之後人留在原地，只保留招式自己的位移：腳才不會被拖著滑
		if not frz_on:
			frz_on = true
			frz = sp - F * rr.x
		sp.x = frz.x + F.x * rr.x
		sp.z = frz.z + F.z * rr.x
		sp.y = maxf(g.core.ground(sp.x, sp.z), P.y - .4) + rr.z + alt
	else:
		frz_on = false
	app_t += _dt
	if small and app_t < app_d and ph in [1, 2]:   # 滑步：從上一招結束的地方平順移到出招位置，第一幀不跳位
		var e := smoothstep(0.0, 1.0, app_t / app_d)
		var q2 := app_a.lerp(sp, e)
		q2.y = maxf(lerpf(app_a.y, sp.y, e), g.core.ground(q2.x, q2.z))
		q2.y += sin(PI * e) * app_hop
		_plow(dash_p, q2)
		dash_p = q2
		sam.gl_u = app_t / app_d
		sam.gl_rem = (sp - q2) * Vector3(1, 0, 1)
		sp = q2
	else:
		sam.gl_u = 1.0
	if ph != 5:
		sam.global_transform = Transform3D(Basis(Vector3.UP, atan2(F.x, F.z) + deg_to_rad(yo)), sp)
		sam.lock_on = ph in [1, 2, 7] and app_t >= app_d
		sam.feet(_dt)
	wyaw = rad_to_deg(atan2(F.x, F.z)) + yo + float((sam.ang.get("turn", Vector3.ZERO) as Vector3).y)
	var o := P + F * (1.35 + rad * .8 + off)
	var h: float = g.core.ground(o.x, o.z) + body_y + alt + lift + (sin(g.rt * 3.1) * .06 if hs <= 0.0 else 0.0)
	carry = 0.0
	if ph == 2 and sam.mv.has("carry"):   # 抓起來：蟲跟著雙手走，放手時從那個位置飛出去
		var ca: Array = sam.mv["carry"]
		carry = smoothstep(float(ca[0]) - .05, float(ca[0]) + .03, sam.mt) * (1.0 - smoothstep(float(ca[1]), float(ca[1]) + .03, sam.mt))
		if carry > 0.0:
			var hd := (sam.tip("l_farm") + sam.tip("r_farm")) * .5
			var arm := (hd - (sam.j["torso"] as Node3D).global_transform * Vector3(0, .3, 0)).normalized()
			var c := Vector3(o.x, h, o.z).lerp(hd + arm * len_ * (.20 if small else .24), carry)
			var gy: float = g.core.ground(c.x, c.z) + rad * .5
			c.y = maxf(c.y, gy)
			o = Vector3(c.x, o.y, c.z)
			h = c.y
			if carry > .98:
				off = clampf((c - P).dot(F) - 1.35 - rad * .8, -.35, 7.0)
				off_v = 0.0
				lift = maxf(0.0, h - g.core.ground(o.x, o.z) - body_y - alt)
				lift_v = 0.0
	var rear := (.95 if ph != 3 else .55) if not small else .25   # 立起上身對峙；撲咬時壓低
	var z := (-F * cos(rear) + Vector3.UP * sin(rear)).normalized()
	z = z.rotated(Vector3.UP, spin + re.y)
	var x := Vector3.UP.cross(z).normalized()
	z = z.rotated(x, -re.x)
	var b := Basis(z, re.z) * Basis(x, z.cross(x), z)
	if hs > 0.0 and snapped_:   # 被打扁
		b = b * Basis.from_scale(Vector3(1.07, 1.07, .84))
	bug_x = Transform3D(b.scaled(Vector3.ONE * len_), Vector3(o.x, h, o.z) + jit)
	bug.multimesh.set_instance_transform(0, bug_x)
	_hurt_step(_dt)
	bug.multimesh.set_instance_custom_data(0, Color(.37, float(kind) + rip * .1, flash * .10 + white * .22, 1.0 if ph == 3 else 0.0))

const IN := .26                 # 進、出連段的鏡頭過渡秒數
const OUT := .20
func _camera(dt: float) -> void:
	cam.fov += zoom_on
	_cam(dt)
	cu_t -= dt
	if cu_t <= 0.0:
		cu = ""
	var tight := _close_cam()
	rim_l.visible = cu != "face"
	cam.attributes = face_ca if cu == "face" else null
	key_l.visible = cu != "face"   # 貼臉時補光會把白甲打爆
	# 防穿牆：鏡頭和角色之間有岩石就往前收；小蟲連段還會換到沒擋住的那一側
	flip_t -= dt
	var a := sam.global_position + Vector3(0, 1.3, 0)
	var d := cam.global_position - a
	var l := d.length()
	if l > .6 and not tight:
		var free: float = g.core.march(a, d / l, l)
		var kc := clampf((free - .35) / l, .30, 1.0) if free < l - .1 else 1.0
		col = lerpf(col, kc, 1.0 - exp(-dt * (30.0 if kc < col else 4.0))) if small or ph == 5 else kc   # 收近要快、放遠要慢，不可一格跳
		if col < .995:
			cam.global_position = a + d * col
			if (small or ph == 5) and free < l * .6 and flip_t <= 0.0:
				side = -side
				flip_t = 3.0
	var up := 0.0   # 中間隔著小丘：鏡頭抬高，不要只看到半個人
	for k_ in [.2, .4, .6, .8]:
		var m := a.lerp(cam.global_position, k_)
		up = maxf(up, (g.core.ground(m.x, m.z) + .30 - m.y) / k_)
	lift_c = lerpf(lift_c, minf(up, 3.0), minf(1.0, dt * 8.0))
	if lift_c > .02 and not tight:
		cam.global_position.y += lift_c
		cam.look_at(a.lerp(clk, .5), Vector3.UP)
	# 等按鍵時慢慢推近、微微傾斜；出手就回正
	var w := 1.0 if ph == 1 else 0.0
	push_in = lerpf(push_in, w * (4.0 if not small else 1.5), minf(1.0, dt * (4.0 if w > 0.0 else 14.0)))
	dutch = lerpf(dutch, w * side * (.11 if not small else .04), minf(1.0, dt * (4.0 if w > 0.0 else 12.0)))
	if absf(dutch) > .001:
		cam.global_basis = cam.global_basis * Basis(Vector3(0, 0, 1), dutch)
	if in_t < IN:
		in_t += dt
		cam.global_transform = in_x.interpolate_with(cam.global_transform, smoothstep(0.0, IN, in_t))
	if in_t > .09 and cu in ["", "impact"]:   # 保底：主角或蟲跑出畫面就轉回來（第 5 次審查：後空翻踢拍到空地）
		var bp := bug_x.origin if id >= 0 and ph != 5 else a
		var soft := small or ph == 5
		if soft:   # 連段：快出鏡時先慢慢拉遠、把中心移過去
			far_c = lerpf(far_c, 0.0 if _seen(a, .72) and _seen(a.lerp(bp, .7), .72) else 1.3, 1.0 - exp(-dt * 7.0))
		if not (_seen(a, .86 if soft else .80) and _seen(a.lerp(bp, .7), .86 if soft else .80)):
			var mid := a.lerp(bp, .42)
			var to := cam.global_position - mid
			var need := maxf(2.6, a.distance_to(bp) * 1.15 + 1.3)
			if to.length() < need:
				cam.global_position = mid + to.normalized() * need
				cam.global_position.y = maxf(cam.global_position.y, g.core.ground(cam.global_position.x, cam.global_position.z) + .3)
			cam.look_at(mid, Vector3.UP)
			clk = mid
	zoom_on = (zoom + push_in) * (.5 if tight else 1.0)
	cam.fov = clampf(cam.fov - zoom_on, 20.0, 110.0)
	zoom_on = minf(zoom_on, 90.0)

func _seen(p: Vector3, mg := .88) -> bool:   # 在畫面裡（四邊留一成）
	var q := cam.global_transform.affine_inverse() * p
	if q.z > -.3:
		return false
	var h := tan(deg_to_rad(clampf(cam.fov - (zoom + push_in), 20.0, 110.0)) * .5) * mg
	return absf(q.y) < -q.z * h and absf(q.x) < -q.z * h * 1.7
var ka := Vector2.ZERO
var ka_s := 0.0
func key_at(sz: Vector2) -> Vector2:   # 按鍵的位置：接觸點的外側（人和蟲的反方向偏下），平順跟隨；上下限避開黑邊與台詞
	var a := sam.global_position + Vector3(0, 1.1, 0)
	var b := bug_x.origin if ph != 5 and id >= 0 else a + F * 2.0
	var c := a.lerp(b, .5)
	var w := Vector2(.5, .6) * sz
	if not cam.is_position_behind(c) and not cam.is_position_behind(a) and not cam.is_position_behind(b):
		var pa := cam.unproject_position(a) * sz / get_viewport().get_visible_rect().size
		var pb := cam.unproject_position(b) * sz / get_viewport().get_visible_rect().size
		var m := (pa + pb) * .5
		var far := maxf(absf(pa.x - pb.x) * .5 + sz.y * .20, sz.y * .27)
		var sd := signf(pb.x - pa.x) if absf(pb.x - pa.x) > sz.x * .03 else 1.0
		if absf(sd - ka_s) > .5 and (m.x + sd * far < sz.x * .18 or m.x + sd * far > sz.x * .82):   # 那一側沒位置就換邊
			sd = -sd
		w = m + Vector2(sd * far, sz.y * .10)
	w = w.clamp(sz * Vector2(.18, .30), sz * Vector2(.82, .66))
	ka = w if ka == Vector2.ZERO or ka.distance_to(w) > sz.x * .5 else ka.lerp(w, 1.0 - exp(-get_process_delta_time() * 9.0))
	return ka

# 衝刺路上的蟲一併撞死（R95，使用者指定）：小蟲直接撞飛，大隻撞退
var mow := 0
var dash_p := Vector3.ZERO
func _plow(a: Vector3, b: Vector3) -> void:
	var l := a.distance_to(b)
	if l < .02:
		return
	for k in g.core.near_ids((a + b) * .5 + Vector3(0, .9, 0), l * .5 + 3.4, 40):
		if k == id or k == pre_id:
			continue
		var i: PackedFloat32Array = g.core.info(k)
		if i.is_empty() or i[4] == 9 or i[4] == 5:
			continue
		var p := Vector3(i[0], i[1], i[2])
		var c := Geometry3D.get_closest_point_to_segment(p, a + Vector3(0, .9, 0), b + Vector3(0, .9, 0))
		if p.distance_to(c) > 1.5 + i[6]:
			continue
		var s := (p - c) * Vector3(1, 0, 1)
		s = s.normalized() if s.length() > .15 else F.cross(Vector3.UP) * (1.0 if randf() < .5 else -1.0)
		var big := i[3] >= 3
		var v := F * randf_range(16, 26) + s * randf_range(9, 17) + Vector3(0, randf_range(7, 13), 0)
		if g.core.hit(k, 4.0 if big else 99.0, v * (.5 if big else 1.0), 6.0) == 2:
			g.mine += 1.0
		g.burst(p, (F + s * .6).normalized(), .75)
		for j in range(4):
			g.fx.puff(p, (F + s).normalized() * randf_range(5, 13) + Vector3(0, randf_range(1, 5), 0), Color(.32, .011, .018), randf_range(.06, .15), randf_range(.5, .8), .8, 0.0, 1)
		shake = maxf(shake, .28)
		if mow < 6:   # 一路撞過去，聲音一聲接一聲往上
			g.sfx("m_burst", -5.0, .9 + mow * .07)
			g.sfx("m_light", -5.0, 1.0 + mow * .05)
		mow += 1
func back(dt: float) -> void:   # 連段結束：滑回第一人稱（每幀由 RiftGame 呼叫）
	if on or back_t >= OUT:
		return
	back_t += dt * clampf(5.0 / maxf(.1, back_x.origin.distance_to(g.pl.cam.global_position)), .38, 1.0)   # 離得遠就久一點
	var k := smoothstep(0.0, OUT, back_t)
	cam.global_transform = back_x.interpolate_with(g.pl.cam.global_transform, k)
	cam.fov = lerpf(back_f, g.pl.cam.fov, k)
	if back_t >= OUT:
		g.pl.cam.make_current()

# 連段鏡頭（R95）：固定在同一側的跟拍，用「方位角」平順轉動，不硬切；依招式換高度與距離
var caz := 0.0                  # 鏡頭在中點的哪個方位
var cav := 0.0
var pin := 0.0                  # 命中推近
var pk := 0.0
var orb := 0.0                  # 重招環繞，剩餘量
var whip_t := -9.0
var chg := 1.0                  # 高度、距離、視角（平順後）
var cds := 3.5
var cfv := 52.0
var col := 1.0                  # 鏡頭被岩石擋住時收近的比例
var far_c := 0.0                # 快出鏡時拉遠幾公尺
func _cam_flow(dt: float) -> void:
	var fxk := clampf(float(g.opt["lens_fx"]), 0.0, 1.0)   # 設定調到 0：只留穩定跟拍
	var sp := sam.global_position + Vector3(0, 1.15, 0)
	var bp := bug_x.origin if id >= 0 and ph != 5 else P + F * 1.9 + Vector3(0, 1.1 + alt, 0)
	if bp.distance_to(sp) > 4.5:
		bp = sp + (bp - sp).normalized() * 4.5
	var v := -F * 2.0 + F.cross(Vector3.UP) * 2.75 * side
	var want := atan2(v.x, v.z)
	var df := wrapf(want - caz, -PI, PI)
	if absf(df) > deg_to_rad(75.0) and g.rt - whip_t > 6.0 and fxk > .05 and hs <= 0.0:   # 目標轉角大：換到順的那一側，甩鏡過去
		var v2 := -F * 2.0 - F.cross(Vector3.UP) * 2.75 * side
		if absf(wrapf(atan2(v2.x, v2.z) - caz, -PI, PI)) < absf(df):
			side = -side
			want = atan2(v2.x, v2.z)
			df = wrapf(want - caz, -PI, PI)
		whip_t = g.rt
		g.eye.rush(.10 * fxk)
	var top := deg_to_rad(430.0 if g.rt - whip_t < .22 else 190.0)
	if orb > 0.0:
		orb = maxf(0.0, orb - dt / .62)
		want = caz + side * .9 * fxk
		df = side * .9 * fxk * orb
	cav = lerpf(cav, clampf(df * 7.0, -top, top), 1.0 - exp(-dt * 13.0))
	caz += cav * dt * (.35 if hs > 0.0 and orb <= 0.0 else 1.0)
	pin = maxf(0.0, pin - (0.0 if hs > 0.0 else dt * 5.0))
	pk = lerpf(pk, pin * fxk, 1.0 - exp(-dt * (26.0 if pin > pk else 7.0)))
	var air_ := now in RiftFlow.AIRY and ph in [1, 2] and fxk > .05
	var run_ := ph == 5 and fxk > .05
	var h := .15 if air_ else (-.25 if run_ else .75)
	var ds := 3.25 if air_ else (3.0 if run_ else 3.7)
	var fv := 48.0 if air_ else (62.0 if run_ else 52.0)
	var e := 1.0 - exp(-dt * 6.5)
	chg = lerpf(chg, h, e)
	cds = lerpf(cds, ds - .75 * pk, 1.0 - exp(-dt * (20.0 if pk > .2 else 6.5)))
	cfv = lerpf(cfv, fv, e)
	var mid := sp.lerp(bp, .45)
	clk = clk.lerp(mid, 1.0 - exp(-dt * (22.0 if ph == 5 else 13.0)))
	var lg := 1.3   # 中心最多落後 1.3 公尺，主角不會衝出畫面
	if clk.distance_to(mid) > lg:
		clk = mid + (clk - mid).normalized() * lg
	var spread := maxf(0.0, sp.distance_to(bp) - 2.0) * .55
	csm = clk + Vector3(sin(caz), 0, cos(caz)) * (cds + spread + far_c) + Vector3(0, chg, 0)
	csm.y = maxf(csm.y, g.core.ground(csm.x, csm.z) + .35)
	var jj := push * sin(g.rt * 62.0) * shake * shake * .09 + Vector3(0, sin(g.rt * 71.0) * shake * shake * .05, 0)   # 沿打擊方向震，不亂晃
	cam.position = csm + jj
	cam.look_at(clk + jj * .5 + Vector3(0, .12 if air_ else 0.0, 0), Vector3.UP)
	cam.fov = cfv - 6.0 * pk
	key_l.position = clk + (csm - clk) * .6 + Vector3(0, 1.8, 0)
	rim_l.position = clk - (csm - clk).normalized() * 3.6 + Vector3(0, 2.4, 0)

func _cam(dt: float) -> void:
	if small or ph == 5:
		_cam_flow(dt)
		return
	var m := P + F * (1.0 + maxf(0.0, off) * .35) + Vector3(0, 1.35, 0)
	var s := F.cross(Vector3.UP) * side
	var o: Vector3
	var look := m
	var fov := 46.0
	var k := smoothstep(0.0, 1.6, st)
	match shot:
		0:
			o = m + s * lerpf(5.4, 4.4, k) - F * .6 + Vector3(0, .1, 0)
		1:
			o = P - F * lerpf(2.3, 1.9, k) + s * .95 + Vector3(0, 1.95, 0)
			look = m + F * 1.4 + Vector3(0, .25, 0)
			fov = 58.0
		2:
			o = m + s * 3.0 + F * 1.2 - Vector3(0, 1.0 - k * .15, 0)
			look = sam.global_position + Vector3(0, 1.45, 0)
			fov = 50.0
		3:
			o = P + F * lerpf(3.6, 3.0, k) + s * 1.9 + Vector3(0, .9, 0)
			look = sam.global_position + Vector3(0, 1.42, 0)
			fov = 42.0
		4:
			o = m + s * 2.6 - F * 2.6 + Vector3(0, 2.2 - k * .5, 0)
			fov = 52.0
		6:   # 高空俯視：看得到跳起與下墜
			o = m + s * 4.6 - F * 1.2 + Vector3(0, 3.0, 0)
			fov = 50.0
		5:
			o = m + s * lerpf(3.4, 2.7, k) - Vector3(0, .85, 0)
			look = m + F * .6 + Vector3(0, .35, 0)
			fov = 55.0
	# 兩邊都要在畫面裡：看向雙方中點，距離拉開時鏡頭跟著退
	var sp := sam.global_position + Vector3(0, 1.2, 0)
	var bp := P + F * (1.35 + rad * .8 + off) + Vector3(0, 1.6 + lift * .6, 0)
	var far := sp.distance_to(bp)
	if shot in [0, 4, 5, 6]:
		var c := sp.lerp(bp, .42)
		var dv := o - look
		look = c
		o = c + dv * maxf(1.0, far / 3.1)
	elif shot in [1]:
		o = sp + (o - (P + Vector3(0, 1.2, 0)))
	var h := sam.root_at().z   # 角色離地時鏡頭往後拉、往上看
	o += (o - look) * (.35 if kind == 4 else .0) + (o - look) * clampf(h * .16, 0, .7)
	look.y += h * .45
	var gy: float = g.core.ground(o.x, o.z) + .3
	o.y = maxf(o.y, gy)
	var j := Vector3(sin(g.rt * 67), sin(g.rt * 59 + 1), sin(g.rt * 71 + 2)) * shake * shake * .16
	cam.position = o + j + Vector3(sin(g.rt * 1.3), cos(g.rt * 1.1), 0) * .02
	key_l.position = look + (cam.position - look) * .8 + Vector3(0, 1.8, 0)
	rim_l.position = look - (cam.position - look).normalized() * 3.6 + Vector3(0, 2.4, 0)
	cam.look_at(look + j * .5, Vector3.UP.rotated(F, sin(st * .8) * .03 * side))
	csm = cam.position
	clk = look
	cam.fov = lerpf(cam.fov, fov - (9.0 if ph == 2 and t < .2 else 0.0), minf(1.0, dt * 14.0)) if st > dt * 1.5 else fov
