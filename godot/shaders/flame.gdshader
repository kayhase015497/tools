shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
// 座艙內的火舌：雜訊往上捲、邊緣撕裂，底部白熱、頂端暗紅（COLOR.r＝種子）
uniform float k = 0.0; uniform float t = 0.0;
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { return vn(p) * 0.5 + vn(p * 2.03 + 3.1) * 0.27 + vn(p * 4.1 + 7.7) * 0.15 + vn(p * 8.3) * 0.08; }
void fragment() {
	float sd = COLOR.r * 20.0, x = UV.x - 0.5, y = UV.y, X = x + (fbm(vec2(y * 1.7 + sd, t * 1.1 + sd)) - 0.47) * y * 0.9;
	float n = fbm(vec2(X * 5.0 + sd * 7.3, y * 2.6 - t * 2.3)), m = fbm(vec2(X * 11.0 - sd * 3.1, y * 5.0 - t * 3.6)), h = y / (k * 0.85 + 0.08);
	float w = 1.0 - smoothstep(0.10, 0.48, abs(X) * (0.85 + y * 0.8)), f = clamp(n * 1.25 + m * 0.55 + 0.18 - h * 0.95, 0.0, 1.0) * w * smoothstep(0.0, 0.05, y) * (1.0 - smoothstep(0.62, 0.98, y)), e = smoothstep(0.05, 0.55, f);
	vec3 c = mix(mix(vec3(0.42, 0.04, 0.0), vec3(1.25, 0.30, 0.03), smoothstep(0.05, 0.40, f)), vec3(1.9, 1.05, 0.32), smoothstep(0.42, 0.85, f));
	ALBEDO = c * e * smoothstep(0.0, 0.12, k); ALPHA = e * 0.25 * smoothstep(0.0, 0.12, k);
}
