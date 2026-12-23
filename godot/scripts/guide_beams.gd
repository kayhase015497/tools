class_name GuideBeams
extends MeshInstance3D
## Build 39：黑塔空間站艦首的導引光束。網格以模型單位建立（原點＝HP_GUIDE_1，+Z 朝艦首），
## 由 battle.gd 每幀套上空間站的變換。數值與網頁版 sw-plumes.js 一致。

const LANES := [Vector2(-1.1, 0.0), Vector2(-0.45, 0.0), Vector2(0.45, 0.0), Vector2(1.1, 0.0), Vector2(-0.75, -0.75), Vector2(0.75, -0.75)]
const LENGTH := 18.0
const WIDTH := 0.13

func _init() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for l: Vector2 in LANES:
		for side: Vector3 in [Vector3(WIDTH, 0, 0), Vector3(0, WIDTH, 0)]:   # 十字交叉的兩片，任何角度都看得到
			var o := Vector3(l.x, l.y, 0.0)
			var e := o + Vector3(0, 0, LENGTH)
			var q := [[o - side, Vector2(0, 0)], [o + side, Vector2(1, 0)], [e + side, Vector2(1, 1)], [o - side, Vector2(0, 0)], [e + side, Vector2(1, 1)], [e - side, Vector2(0, 1)]]
			for v in q:
				st.set_uv(v[1])
				st.add_vertex(v[0])
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/guide_beam.gdshader")
	st.set_material(m)
	mesh = st.commit()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
