class_name HangarVG
extends VGeo
## 機庫的虛擬幾何（Build 82）：與艦隊同一套叢集挑選，但畫在近身場景、用機庫自己的材質

func add_part(kind: String, mf: Callable, count: int) -> void:
	kinds[kind] = {"first": 0, "count": 0}
	shadow_far = 60.0
	for s in head["models"][kind]["surfaces"]:
		var mat: ShaderMaterial = mf.call(s["mat"])
		mat.set_shader_parameter("vg_verts", _vt)
		mat.set_shader_parameter("vg_corners", _ct)
		var mesh := _dummy()
		mesh.surface_set_material(0, mat)
		var c := int(s["count"]) * count + 64
		var mmr := RenderingServer.multimesh_create()
		RenderingServer.multimesh_allocate_data(mmr, c, RenderingServer.MULTIMESH_TRANSFORM_3D, false, true, true)
		RenderingServer.multimesh_set_mesh(mmr, mesh.get_rid())
		var bb := AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
		RenderingServer.multimesh_set_custom_aabb(mmr, bb)
		var inst := RenderingServer.instance_create2(mmr, get_world_3d().scenario)
		RenderingServer.instance_set_custom_aabb(inst, bb)
		RenderingServer.instance_geometry_set_cast_shadows_setting(inst, RenderingServer.SHADOW_CASTING_SETTING_ON if Cabin.MAT.has(s["mat"]) else RenderingServer.SHADOW_CASTING_SETTING_OFF)
		var buf := RenderingServer.multimesh_get_buffer_rd_rid(mmr)
		var cmd := RenderingServer.multimesh_get_command_buffer_rd_rid(mmr)
		var st := rd.uniform_set_create([_u(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 0, buf), _u(RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 1, cmd)], _shader, 1)
		_draws.append({"mm": mmr, "inst": inst, "mesh": mesh, "set": st, "cmd": cmd, "first": int(s["first"]), "count": int(s["count"]), "kind": kind, "cap": c, "two": 0, "mode": 0})
