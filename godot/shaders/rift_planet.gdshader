shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled;
// 結局的格拉默：每塊地殼各自飛散。CUSTOM0＝(塊中心方向 xyz, 亂數)
uniform float crack = 0.0;
uniform float burst = 0.0;
uniform vec3 sun = vec3(-0.75, 0.35, 0.45);
varying vec3 v_d; varying float v_in; varying vec3 v_n; varying float v_r;
float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) { vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
float f3(vec3 p) { return n3(p) * 0.5 + n3(p * 2.1) * 0.25 + n3(p * 4.3) * 0.14 + n3(p * 8.7) * 0.08; }
void vertex() {
	vec3 c = CUSTOM0.xyz; float r = CUSTOM0.w, b = burst * (0.35 + 1.3 * r * r); v_d = normalize(VERTEX); v_in = COLOR.r; v_r = r; vec3 ax = normalize(vec3(r - 0.5, fract(r * 7.3) - 0.5, fract(r * 13.7) - 0.5)); float a = b * 1.6 * (r - 0.3), s = sin(a), k = cos(a);
	vec3 o = VERTEX - c; o = o * k + cross(ax, o) * s + ax * dot(ax, o) * (1.0 - k); v_n = normalize(v_d * k + cross(ax, v_d) * s + ax * dot(ax, v_d) * (1.0 - k)); VERTEX = c * (1.0 + b * 0.9) + o;
}
void fragment() {
	float t = f3(v_d * 5.0), l = max(dot(v_n, normalize(sun)), 0.0); vec3 c = mix(vec3(0.030, 0.012, 0.012), vec3(0.20, 0.085, 0.065), t * t * 2.2) * (0.04 + 0.62 * l); float cl = smoothstep(0.42, 0.62, f3(v_d * 3.0 + vec3(TIME * 0.01, 4.0, 0.0))); c = mix(c, vec3(0.13, 0.045, 0.040) * (0.05 + l), cl * 0.6);
	float w = abs(f3(v_d * 3.6 + 9.0) - 0.485), g = smoothstep(0.030, 0.0, w), z = distance(v_d, normalize(vec3(0.15, 0.1, 1.0))); float on = smoothstep(crack * 2.4, crack * 2.4 - 0.35, z); vec3 hot = mix(vec3(1.0, 0.16, 0.03), vec3(1.0, 0.85, 0.45), g); c += hot * g * on * (1.2 + 3.5 * crack);
	c += vec3(1.0, 0.30, 0.06) * on * crack * crack * 0.5 * t; c = mix(c, mix(vec3(2.6, 0.55, 0.08), vec3(0.06, 0.02, 0.015), clamp(burst * 0.55, 0.0, 1.0)) * (0.4 + t), v_in);
	float fr = pow(1.0 - max(dot(v_n, normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz)), 0.0), 3.0); c += vec3(0.75, 0.20, 0.14) * fr * (0.15 + l) * (1.0 - v_in) * exp(-burst * 2.0); ALBEDO = c * exp(-burst * 0.25);
}
