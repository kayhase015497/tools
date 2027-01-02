class_name FxCore
extends Node3D
## 特效核心（Build 50）：與網頁 v3 的 fx.beam／fx.emit／fx.boom／fx.later 同一套介面，讓網頁版的演出可以直接照搬。
## 粒子只在發射時寫一次資料，位置、淡出全部由頂點著色器依時間算；CPU 每幀不逐顆更新。三個環形緩衝，滿了就覆蓋最舊的。

const N_BEAM := 36864
const N_PART := 49152
const N_BOOM := 768
const N_PUFF := 12288

var time := 0.0
var sun := Vector3(0.5, 0.7, 0.4)
var _mm := {}
var _mat := {}
var _i := {"hit": 0, "beam": 0, "part": 0, "boom": 0, "puff": 0}
var _hi := {"hit": 0, "beam": 0, "part": 0, "boom": 0, "puff": 0}
var booms: Array = []     # 最近的爆炸 [位置, 半徑, 風格]，座艙用來打光
var _q: Array = []        # 延遲事件 [時間, Callable]

func _ready() -> void:
	_make("beam", N_BEAM, "res://shaders/gpu_beam.gdshader", 5)
	_make("part", N_PART, "res://shaders/gpu_particle.gdshader", 6)
	_make("boom", N_BOOM, "res://shaders/gpu_boom.gdshader", 4)
	_make("hit", 96, "res://shaders/gpu_hit.gdshader", 9)
	_make("puff", N_PUFF, "res://shaders/gpu_puff.gdshader", 3)
	(_mat["boom"] as ShaderMaterial).set_shader_parameter("atlas_a", load("res://assets/tex/boom_a.webp"))
	(_mat["boom"] as ShaderMaterial).set_shader_parameter("atlas_b", load("res://assets/tex/boom_b.webp"))

func _make(nm: String, n: int, sh: String, prio: int) -> void:
	var m := ShaderMaterial.new()
	m.shader = load(sh)
	m.render_priority = prio
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = q
	mm.custom_aabb = AABB(Vector3.ONE * -60000.0, Vector3.ONE * 120000.0)   # Build 67：不設的話，每次改一格引擎都會把整批（上萬格）的外框重算一遍
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3.ONE * -60000.0, Vector3.ONE * 120000.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)
	_mm[nm] = mm
	_mat[nm] = m

func _put(nm: String, n: int, x: Vector3, y: Vector3, z: Vector3, o: Vector3, c: Color) -> void:
	var i: int = _i[nm]
	var mm: MultiMesh = _mm[nm]
	mm.set_instance_transform(i, Transform3D(x, y, z, o))
	mm.set_instance_color(i, c)
	if i >= int(_hi[nm]):
		_hi[nm] = i + 1
		mm.visible_instance_count = i + 1
	_i[nm] = (i + 1) % n

## 光束：len_ > 0 是一段從 a 飛到 b 的曳光（飛行時間 dur），否則是整條淡出的光束
func beam(a: Vector3, b: Vector3, col: Color, width: float, dur: float, len_: float = 0.0, delay: float = 0.0, hot: float = 0.0, fade: bool = false) -> void:
	_put("beam", N_BEAM, b - a, Vector3(time + delay, dur, width), Vector3(len_, hot, 1.0 if fade else 0.0), a, col)

## 粒子：type 0 柔光、1 星芒、2 震波、3 火星；grow > 0 會膨脹
func emit(p: Vector3, v: Vector3, col: Color, size: float, life: float, drag: float = 0.0, type: int = 0, grow: float = 0.0, delay: float = 0.0) -> void:
	if type == 0 and maxf(col.r, maxf(col.g, col.b)) < .62:   # 暗色的柔光點＝煙塵或體液：改用會受光、會遮擋的粒子
		puff(p, v, col, size, life, drag, grow, 0 if grow > 0.0 or life > 1.0 else 1, delay)
		return
	_put("part", N_PART, v, Vector3(time + delay, life, drag), Vector3(size, float(type), grow), p, col)

## 命中圖形（T2）：dir＝打擊方向；lv 0 輕 1 中 2 重
func hit(p: Vector3, dir: Vector3, lv: int, r: float, life: float, col: Color, delay := 0.0) -> void:
	_put("hit", 96, dir.normalized(), Vector3(time + delay, life, r), Vector3(lv, randf(), 0), p, col)
## 煙塵 0、體液 1、水花 2
func puff(p: Vector3, v: Vector3, col: Color, size: float, life: float, drag: float = 0.0, grow: float = 0.0, type: int = 0, delay: float = 0.0) -> void:
	_put("puff", N_PUFF, v, Vector3(time + delay, life, drag), Vector3(size, float(type), grow), p, col)

## 爆炸火團：style 0 橘、1 紫、2 先橘後紫
func boom(p: Vector3, v: Vector3, radius: float, life: float, style: int = 0, delay: float = 0.0, amp: float = 1.0) -> void:
	if booms.size() < 24 and radius > 6.0:
		booms.append([p, radius, style])
	_put("boom", N_BOOM, v, Vector3(time + delay, life, 1.2), Vector3(radius, randf() * TAU, float(randi() % 2) + 10.0 * float(style)), p, Color(amp, 0, 0))

func later(sec: float, fn: Callable) -> void:
	_q.append([time + sec, fn])

func update(dt: float) -> void:
	time += dt
	for k in _mat:
		(_mat[k] as ShaderMaterial).set_shader_parameter("now", time)
	(_mat["boom"] as ShaderMaterial).set_shader_parameter("sun_dir", sun)
	if _q.is_empty():
		return
	var i := 0
	while i < _q.size():
		var e: Array = _q[i]
		if float(e[0]) <= time:
			_q[i] = _q[_q.size() - 1]
			_q.pop_back()
			var f: Callable = e[1]
			if f.is_valid():
				f.call()
		else:
			i += 1

static func rdir() -> Vector3:
	var a := randf() * TAU
	var u := randf_range(-1.0, 1.0)
	var c := sqrt(1.0 - u * u)
	return Vector3(cos(a) * c, u, sin(a) * c)

## 朝 out 那半邊的隨機方向（out 為零＝四面八方）
static func half(out: Vector3) -> Vector3:
	var d := rdir()
	var k := d.dot(out)
	return (d - out * 2.0 * k if k < 0.0 else d)

static func cone(axis: Vector3, deg: float) -> Vector3:
	return (axis + rdir() * tan(deg_to_rad(deg))).normalized()
