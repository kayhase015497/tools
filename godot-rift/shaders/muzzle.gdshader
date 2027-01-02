shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 槍口焰（R95）：只活三幀。kind 0 速射＝細長星、1 霰射＝寬扇、2 貫穿＝針狀長焰、3 集氣＝大花
uniform float k = 1.0; uniform float kind = 0.0; uniform float sd = 0.0; uniform vec3 col = vec3(0.12, 1.0, 0.82);
float h(float p) { return fract(sin(p * 127.1 + sd * 311.7) * 43758.5453); }
void fragment() {
	vec2 p = (UV - 0.5) * 2.0; float r = length(p), an = atan(p.y, p.x), N = kind < 0.5 ? 5.0 : kind < 1.5 ? 11.0 : kind < 2.5 ? 4.0 : 13.0, c = (an / 6.28318 + 0.5) * N + sd * 3.0, id = mod(floor(c), N), f = abs(fract(c) - 0.5) * 2.0, ln = mix(0.35, 1.0, h(id)) * (0.55 + 0.45 * k);
	float e = smoothstep(0.0, 0.25, (1.0 - r / ln) * mix(0.5, 1.0, h(id + 9.0)) - f * 0.8), core = exp(-r * r * (kind < 0.5 ? 70.0 : 48.0)); ALBEDO = (mix(col * 0.95, mix(col, vec3(1.0), 0.55) * 1.5, e * (1.0 - r)) * e + mix(col, vec3(1.0), 0.7) * 1.5 * core) * k; ALPHA = 1.0;
}
