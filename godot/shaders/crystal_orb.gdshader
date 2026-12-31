shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
// 王蟲的水晶球（範圍炸彈）：稜面、亮邊、白熱核心
void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX))); float f = 1.0 - abs(dot(n, VIEW)), h = fract(sin(dot(floor(n * 6.0), vec3(12.9, 78.2, 37.7))) * 43758.5);
	float c = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	float e = smoothstep(0.06, 0.0, min(abs(UV.x * 9.0 - floor(UV.x * 9.0 + 0.5)), abs(UV.y * 5.0 - floor(UV.y * 5.0 + 0.5))));
	ALBEDO = vec3(0.03, 0.28, 0.9) * (0.25 + h * 0.7 + f * f * 1.6) + vec3(0.5, 1.4, 2.6) * e + vec3(1.4, 2.6, 3.4) * c * c * (0.8 + 0.2 * sin(TIME * 9.0));
	ALPHA = 0.85;
}
