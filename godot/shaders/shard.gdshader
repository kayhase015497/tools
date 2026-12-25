shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 sun = vec3(0.0, 1.0, 0.0); varying vec3 v_n;
void vertex() { v_n = normalize(mat3(MODEL_MATRIX) * NORMAL); }
void fragment() { float f = pow(abs(dot(v_n, normalize(sun))), 14.0) * 3.2 + 0.07; ALBEDO = vec3(0.85, 0.95, 1.0) * f; ALPHA = 0.06; }
