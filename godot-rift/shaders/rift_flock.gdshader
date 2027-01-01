shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled, shadows_disabled;
// 天上的蟲海：每隻的軌跡全在頂點階段算。INSTANCE_CUSTOM＝(相位, 速度, 半徑比, 大小)
uniform vec3 king_pos = vec3(0.0, 210.0, -700.0);
uniform float gather = 0.0;      // 王蟲登場後往牠身邊聚
uniform float burn = 0.0;        // 結局：被燒掉
varying float v_f; varying float v_h;
void vertex() {
	vec4 I = INSTANCE_CUSTOM; vec3 o = MODEL_MATRIX[3].xyz; float t = TIME * (0.05 + 0.09 * I.y) + I.x * 6.2831853; vec3 c = mix(o, king_pos + (o - king_pos) * 0.42, gather * step(0.35, I.y));
	vec3 p = c + vec3(cos(t) * 90.0 * I.z, sin(t * 2.3 + I.x * 9.0) * 14.0, sin(t) * 130.0 * I.z), f = normalize(vec3(-sin(t) * 90.0 * I.z, cos(t * 2.3) * 9.0, cos(t) * 130.0 * I.z)), r = normalize(cross(vec3(0, 1, 0), f)), u = cross(f, r);
	float s = I.w * step(burn, I.x + 0.001), w = CUSTOM1.x; vec3 q = VERTEX; if (CUSTOM0.a > 0.5 && CUSTOM0.a < 1.5) q.y += sin(TIME * 50.0 + I.x * 30.0) * w * w * 0.3;
	vec3 W = p + (r * q.x + u * q.y + f * q.z) * s; v_h = CUSTOM0.x; v_f = length(CAMERA_POSITION_WORLD - W); VERTEX = (inverse(MODEL_MATRIX) * vec4(W, 1.0)).xyz; NORMAL = u;
}
void fragment() { float f = 1.0 - exp(-v_f * 0.0021); vec3 c = mix(vec3(0.006, 0.003, 0.004), vec3(0.062, 0.022, 0.022), f); if (v_h > 3.5 && v_h < 6.5) c += vec3(0.9, 0.07, 0.03) * 0.35 * (1.0 - f * 0.6); ALBEDO = c; }
