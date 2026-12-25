class_name VoidFx
extends Node3D
## Build 33：反物質軍團的「黑洞閃現」（移植網頁版 voidIn）——虛空中先撕開一個黑色漩渦與紫色吸積環，向內捲入粒子，
## 約 0.6~0.95 秒後艦艇從中擠出。大型艦（運輸艦）用 8 個池化的完整特效；戰機只用輕量閃光（由 battle.gd 的 _flash 處理）。
const POOL := 8
var slots: Array = []
var slot_i := 0

func _ready() -> void:
	var core_mat := StandardMaterial3D.new()
	core_mat.disable_fog = true
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(0.01, 0.0, 0.025, 0.96)
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ring_mat := StandardMaterial3D.new()
	ring_mat.disable_fog = true
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring_mat.albedo_color = Color(0.16, 0.05, 0.34, 1.0)
	ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pm_mat := StandardMaterial3D.new()
	pm_mat.disable_fog = true
	pm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm_mat.albedo_color = Color(0.6, 0.25, 1.2, 1.0)
	pm_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	for i in range(POOL):
		var root := Node3D.new()
		root.visible = false
		add_child(root)
		var core := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 24
		sm.rings = 12
		core.mesh = sm
		core.material_override = core_mat
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(core)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.982
		tm.outer_radius = 1.0
		tm.rings = 96
		tm.ring_segments = 6
		ring.mesh = tm
		ring.material_override = ring_mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)
		var ps := GPUParticles3D.new()
		var pmat := ParticleProcessMaterial.new()
		pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
		pmat.emission_sphere_radius = 1.0
		pmat.gravity = Vector3.ZERO
		pmat.radial_accel_min = -3.0
		pmat.radial_accel_max = -3.0
		pmat.scale_min = 0.6
		pmat.scale_max = 1.2
		ps.process_material = pmat
		var qm := QuadMesh.new()
		qm.size = Vector2(1, 1)
		qm.material = pm_mat
		ps.draw_pass_1 = qm
		ps.amount = 48
		ps.lifetime = 0.9
		ps.one_shot = true
		ps.explosiveness = 0.3
		ps.emitting = false
		ps.local_coords = true
		ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ps.visibility_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
		root.add_child(ps)
		slots.append({"root": root, "core": core, "ring": ring, "ps": ps, "t": 0.0, "dur": 0.0, "R": 1.0, "on": false})

func big(pos: Vector3, R: float, dur: float) -> void:
	var s: Dictionary = slots[slot_i]
	slot_i = (slot_i + 1) % POOL
	s["t"] = 0.0
	s["dur"] = dur
	s["R"] = R
	s["on"] = true
	var root: Node3D = s["root"]
	root.global_position = pos
	root.rotation = Vector3(randf() * TAU, randf() * TAU, 0.0)
	root.visible = true
	var ps: GPUParticles3D = s["ps"]
	ps.scale = Vector3.ONE * R * 1.6
	ps.lifetime = dur * 0.85
	(ps.process_material as ParticleProcessMaterial).radial_accel_min = -1.6 / (dur * dur)
	(ps.process_material as ParticleProcessMaterial).radial_accel_max = -2.2 / (dur * dur)
	(ps.process_material as ParticleProcessMaterial).scale_min = maxf(2.5, R * 0.018) / (R * 1.6)
	(ps.process_material as ParticleProcessMaterial).scale_max = maxf(2.5, R * 0.03) / (R * 1.6)
	ps.restart()
	ps.emitting = true

func update(dt: float) -> void:
	for s in slots:
		if not s["on"]:
			continue
		s["t"] = float(s["t"]) + dt
		var t: float = s["t"]
		var dur: float = s["dur"]
		var R: float = s["R"]
		var k := t / dur
		var root: Node3D = s["root"]
		var core: MeshInstance3D = s["core"]
		var ring: MeshInstance3D = s["ring"]
		if k < 1.0:
			core.scale = Vector3.ONE * lerpf(R * 0.12, R * 0.7, ease(k, 0.6))   # 黑洞本體膨脹
			ring.scale = Vector3.ONE * R * (0.5 + 1.0 * k)                       # 吸積環外擴
		elif k < 1.5:
			var f := (k - 1.0) / 0.5   # 艦艇擠出後：黑洞快速收攏
			core.scale = Vector3.ONE * R * 0.7 * (1.0 - f)
			ring.scale = Vector3.ONE * R * (1.5 + 0.8 * f)
		else:
			s["on"] = false
			root.visible = false
