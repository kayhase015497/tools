class_name Hands
extends RefCounted
## 看得見的雙手（Build 52，移植自網頁 sw-hands.js）：手局部座標：原點＝手腕、+Z 指尖、+Y 手背、+X 拇指側（右手）；左手全部是鏡像。
## 每幀：手腕姿態＋各指彎曲 → 前向運動學 → 雙骨反向運動學接到肩膀 → 寫入骨架。act(名稱) 可疊加動作，以權重混合。

const HF := [[Vector3(.0430, .002, .096), [.049, .032, .028]], [Vector3(.0142, .005, .101), [.054, .035, .029]], [Vector3(-.0150, .004, .097), [.049, .032, .028]], [Vector3(-.0428, -.001, .088), [.041, .027, .026]]]
const HT := [Vector3(.040, -.014, .026), [.049, .040, .033]]
const ARM_U := 0.31
const ARM_F := 0.27
const CURL := {
	"grip": [.85, 1.15, .75, .85, 1.15, .75, .88, 1.15, .75, .95, 1.2, .75, .30, .55, .45, 0.0],
	"trig": [.40, .95, .45, .85, 1.15, .75, .88, 1.15, .75, .95, 1.2, .75, .30, .55, .45, 0.0],
	"fire": [.52, 1.15, .62, .88, 1.15, .75, .90, 1.15, .75, .97, 1.2, .75, .30, .55, .45, 0.0],
	"thumb": [.40, .95, .45, .85, 1.15, .75, .88, 1.15, .75, .95, 1.2, .75, .48, .40, .70, 0.0],
	"open": [.12, .18, .12, .08, .15, .10, .12, .18, .12, .20, .25, .15, -.05, .10, .05, .25],
	"relax": [.35, .50, .30, .42, .55, .35, .50, .60, .38, .55, .65, .40, .15, .25, .20, .05],
	"point": [.05, .10, .08, 1.35, 1.5, .9, 1.4, 1.5, .9, 1.4, 1.5, .9, .55, .70, .55, 0.0],
	"fist": [1.45, 1.6, 1.0, 1.45, 1.6, 1.0, 1.45, 1.6, 1.0, 1.45, 1.6, 1.0, .75, .85, .6, 0.0],
	"claw": [.45, .85, .65, .40, .80, .60, .45, .85, .65, .55, .9, .7, .20, .55, .45, .20],
}

class HandSide:
	var s := "R"
	var pos := Vector3.ZERO
	var q := Quaternion.IDENTITY
	var cur: Array = []
	var splay := 0.0
	var pole := 0.55
	var pv := Vector3.ZERO      # 走路時直接指定上臂方向（零＝用 pole）
	var twist := 0.0            # 走路時軀幹扭轉，肩膀跟著前後移
	var E := Vector3.ZERO

class Pose:   # 動作函式改寫的目標；cur 是 null 表示不動手指
	var pos := Vector3.ZERO
	var q := Quaternion.IDENTITY
	var cur = null
	var splay := 0.0
	var pole := 0.55

var sk: Skeleton3D
var idx := {}
var kk := {}
var f0 := {}
var side := {}
var acts: Array = []           # {name, s, t, dur, w, pose}
var defs := {}                 # 名稱 → {side, dur, w:Callable(t), pose:Callable(Pose, t, s)}
var hit := 0.0
var shoulder := Vector3.ZERO
var max_speed := 0.0           # >0 時限制手的移動速度（演出銜接用）

static func frame(p: Vector3, zd: Vector3, up: Vector3) -> Transform3D:
	var x := up.cross(zd).normalized()
	return Transform3D(Basis(x, zd.cross(x), zd), p)
static func mir(m: Transform3D) -> Transform3D:
	var s := Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
	return s * m * s
static func quat(z: Vector3, y: Vector3) -> Quaternion:
	var zz := z.normalized()
	var x := y.cross(zz).normalized()
	return Quaternion(Basis(x, zz.cross(x), zz))
static func sm(t: float, a: float, b: float) -> float:
	return smoothstep(0.0, 1.0, clampf((t - a) / (b - a), 0.0, 1.0))
static func bell(t: float, a: float, b: float) -> float:
	return sm(t, 0.0, a) * (1.0 - sm(t, b, 1.0))
static func free_pose(P: Pose, p: Vector3, z: Vector3, y: Vector3, cur: String, splay := 0.0) -> void:
	P.pos = p
	P.q = quat(z, y)
	P.cur = CURL[cur]
	P.splay = splay

func setup(root: Node3D) -> bool:
	var mi: MeshInstance3D = null
	for n in root.find_children("*", "MeshInstance3D", true, false):
		if (n as MeshInstance3D).skin != null:
			mi = n
			break
	sk = root.find_children("*", "Skeleton3D", true, false)[0] if mi != null else null
	if sk == null:
		return false
	var R := {}
	for i in range(4):
		_chain(R, "f%d_" % i, HF[i][0], Vector3(.03 * (1.5 - i) * .6, 0, 1).normalized(), Vector3.UP, HF[i][1])
	_chain(R, "t_", HT[0], Vector3(.66, -.28, .70).normalized(), Vector3(.55, .80, -.20), HT[1])
	for k in R:
		f0["R_" + k] = R[k]
		f0["L_" + k] = mir(R[k])
	for i in range(mi.skin.get_bind_count()):
		var nm := String(mi.skin.get_bind_name(i))
		if nm == "":
			nm = sk.get_bone_name(mi.skin.get_bind_bone(i))
		var g := mi.skin.get_bind_pose(i).affine_inverse()
		idx[nm] = sk.find_bone(nm)
		kk[nm] = ((f0[nm] as Transform3D).affine_inverse() * g) if f0.has(nm) else g
	for s in ["R", "L"]:
		var S := HandSide.new()
		S.s = s
		S.cur = (CURL["relax"] as Array).duplicate()
		side[s] = S
	defs = {
		"flip": {"side": "L", "dur": 1.5, "w": func(t): return bell(t, .30, .62), "pose": func(P: Pose, t, _s):
			var dn := sm(t, .38, .48)
			free_pose(P, Vector3(.165, -.470 - dn * .012, .640 + dn * .008), Vector3(-.38, -.22, .9), Vector3(.15, .95, .28), "point")},
		"restR": {"side": "R", "dur": 3.0, "w": func(t): return 1.0 - sm(t, .50, .82), "pose": func(P: Pose, _t, _s): free_pose(P, Vector3(-.165, -.525, .250), Vector3(.18, -.12, .97), Vector3(-.12, .98, .10), "relax")},
		"restL": {"side": "L", "dur": 3.0, "w": func(t): return 1.0 - sm(t, .10, .35), "pose": func(P: Pose, _t, _s): free_pose(P, Vector3(.165, -.525, .250), Vector3(-.18, -.12, .97), Vector3(.12, .98, .10), "relax")},
		"missile": {"side": "R", "dur": .45, "w": func(t): return bell(t, .25, .45), "pose": func(P: Pose, _t, _s): P.cur = CURL["thumb"]},
		"brace": {"side": "RL", "dur": .5, "w": func(t): return bell(t, .12, .3) * .6, "pose": func(P: Pose, _t, _s): P.cur = CURL["fist"]},
	}
	return true

func _chain(R: Dictionary, pre: String, p: Vector3, zd: Vector3, up: Vector3, Ls: Array) -> void:
	var b := frame(p, zd, up)
	for j in range(3):
		R[pre + str(j)] = b
		b.origin += zd * float(Ls[j])

func _bone(nm: String, D: Transform3D) -> void:
	if idx.has(nm):
		sk.set_bone_global_pose(idx[nm], D * (kk[nm] as Transform3D))

func act(nm: String, k := 1.0) -> void:
	if not defs.has(nm):
		return
	var A: Dictionary = defs[nm]
	for s in (A["side"] as String):
		var busy := false
		for q in acts:
			busy = busy or (q["s"] == s and q["name"] == nm)
		if not busy:
			acts.append({"name": nm, "s": s, "t": 0.0, "dur": float(A["dur"]) * k, "w": A["w"], "pose": A["pose"]})

func _grip(s: String, grip: Vector3, ax: Vector3, yaw: float, dev: float, P: Pose) -> void:
	var sg := 1.0 if s == "R" else -1.0
	var z := Vector3(sin(yaw) * sg, 0, cos(yaw))
	z = (z - ax * z.dot(ax)).normalized()
	var x := ax * sg
	P.q = Quaternion(Basis(x, z.cross(x), z)) * Quaternion(Vector3.UP, dev * sg)
	P.pos = grip - P.q * Vector3(0, -.0535, .083)

func _solve(S: HandSide) -> void:
	var s := S.s
	var sg := -1.0 if s == "R" else 1.0
	var W := Transform3D(Basis(S.q), S.pos)
	_bone(s + "_hand", W)
	for i in range(5):
		var D := W
		for j in range(3):
			var nm := ("%s_f%d_%d" % [s, i, j]) if i < 4 else ("%s_t_%d" % [s, j])
			if j == 0:
				D = D * (f0[nm] as Transform3D)
				D.basis = D.basis * (Basis(Vector3.UP, (1.5 - i) * S.splay * sg) if i < 4 else Basis(Vector3.BACK, S.cur[15] * -sg))
			else:
				D = D.translated_local(Vector3(0, 0, float(((HF[i][1] if i < 4 else HT[1]) as Array)[j - 1])))
			D.basis = D.basis * Basis(Vector3.RIGHT, S.cur[i * 3 + j])
			_bone(nm, D)
	var sh := Vector3(sg * .205 * cos(S.twist), -.265, -.05 - sg * .205 * sin(S.twist)) + shoulder
	var d := S.pos - sh
	var L := maxf(d.length(), 0.001)
	var st := maxf(1.0, L / (ARM_U + ARM_F - .004))
	var u := ARM_U * st
	var f := ARM_F * st
	d /= L
	var a := clampf((u * u + L * L - f * f) / (2.0 * u * L), -1.0, 1.0)
	var pole := S.pv if S.pv != Vector3.ZERO else Vector3(sg * S.pole, -1, -.15)
	pole = (pole - d * pole.dot(d)).normalized()
	S.E = sh + d * (u * a) + pole * (u * sqrt(1.0 - a * a))
	var z := (S.pos - S.E).normalized()
	var y := (S.q * Vector3.UP).lerp(-pole, .35)
	y = (y - z * y.dot(z)).normalized()
	_bone(s + "_fore", Transform3D(Basis(y.cross(z), y, z * st), S.pos))
	z = (S.E - sh).normalized()
	y = (-pole).lerp(Vector3(sg, .3, 0), .5)
	y = (y - z * y.dot(z)).normalized()
	_bone(s + "_upper", Transform3D(Basis(y.cross(z), y, z * st), S.E))

## stick／throttle＝兩支桿的變換（機身座標）、trig＝扳機 0..1、pov＝頭部（取噪聲時間）
func update(dt: float, stick: Transform3D, throttle: Transform3D, trig: float, pt: float, shake_k: float) -> void:
	hit *= exp(-dt * 5.0)
	for s in ["R", "L"]:
		var S: HandSide = side[s]
		var nd := stick if s == "R" else throttle
		var P := Pose.new()
		_grip(s, nd * (Vector3(-.013, .149, -.016) if s == "R" else Vector3(.009, .125, .009)), (nd.basis * (Vector3(-.087, .99, -.104) if s == "R" else Vector3(.07, .99, .07))).normalized(), .30 if s == "R" else .34, .16, P)
		var pos := P.pos
		var q := P.q
		var want: Array = []
		for i in range(16):
			want.append(lerpf(CURL["trig"][i], CURL["fire"][i], trig) if s == "R" else CURL["grip"][i])
		var spl := 0.0
		var pole := 0.55
		var i := acts.size() - 1
		while i >= 0:
			var A: Dictionary = acts[i]
			if A["s"] == s:
				A["t"] += dt
				var t: float = A["t"] / A["dur"]
				if t >= 1.0:
					acts.remove_at(i)
				else:
					P.pos = pos
					P.q = q
					P.cur = null
					P.splay = 0.0
					P.pole = 0.55
					(A["pose"] as Callable).call(P, t, s)
					var w: float = (A["w"] as Callable).call(t)
					pos = pos.lerp(P.pos, w)
					q = q.slerp(P.q, w)
					if P.cur != null:
						for j in range(16):
							want[j] = lerpf(want[j], P.cur[j], w)
					spl = lerpf(spl, P.splay, w)
					pole = lerpf(pole, P.pole, w)
			i -= 1
		if hit > .01:
			pos.x += Pov.noise(pt * 47.0, 3.0 if s == "R" else 8.0) * .006 * hit * shake_k
			pos.y += Pov.noise(pt * 53.0, 5.0 if s == "R" else 9.0) * .007 * hit * shake_k
		if max_speed > 0.0 and dt > 0.0:
			var dd := pos.distance_to(S.pos)
			var m := max_speed * dt
			if dd > m:
				pos = S.pos.lerp(pos, m / dd)
				q = S.q.slerp(q, maxf(m / dd, .25))
		S.pos = pos
		S.q = q.normalized()
		S.splay = spl
		S.pole = pole
		var a := 1.0 - exp(-dt * 28.0)
		for j in range(16):
			S.cur[j] += (want[j] - S.cur[j]) * a
		_solve(S)
