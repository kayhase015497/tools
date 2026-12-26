shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform;
#include "res://shaders/engine_gpu.gdshaderinc"
void vertex() {
	Eng g = engine_of(INSTANCE_ID, CAMERA_POSITION_WORLD);
	float len = g.size * (2.5 + 7.0 * g.thr), w = g.size * (g.merged ? 0.4 : 0.28); vec3 axis = g.fwd * len, c = g.pos - axis * 0.5;
	vec3 side = normalize(cross(axis, normalize(CAMERA_POSITION_WORLD - c)) + vec3(1e-5)) * w;
	VERTEX = g.ok && !(g.merged && g.d2 > 3.6e7) ? (VIEW_MATRIX * vec4(c + axis * (UV.x - 0.5) + side * (UV.y - 0.5) * 2.0, 1.0)).xyz : vec3(0.0, 0.0, 10.0);
}
void fragment() {
	float x = clamp(UV.x, 0.0, 1.0), q = pow((UV.y - 0.5) * 2.0, 2.0), along = pow(x, 1.7), across = exp(-q * 5.0), core = pow(x, 5.0) * exp(-q * 14.0);
	ALBEDO = color * 0.9 * (along * across * 1.6 + core * 2.5);
	ALPHA = clamp(along * across, 0.0, 1.0);
}
