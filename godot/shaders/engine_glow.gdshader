shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform;
#include "res://shaders/engine_gpu.gdshaderinc"
void vertex() {
	Eng g = engine_of(INSTANCE_ID, CAMERA_POSITION_WORLD); float s = g.size * (g.merged ? 1.25 : 1.0);
	VERTEX = g.ok ? (VIEW_MATRIX * vec4(g.pos, 1.0)).xyz + vec3((UV.x - 0.5) * s, (0.5 - UV.y) * s, 0.0) : vec3(0.0, 0.0, 10.0);
}
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	if (d > 1.0) discard;
	float halo = exp(-d * d * 5.0), core = exp(-d * d * 38.0);
	ALBEDO = color * (halo * 1.4 + core * 3.0);
	ALPHA = halo;
}
