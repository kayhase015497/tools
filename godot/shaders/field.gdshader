shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// 降落用的力場門：六角紋＋向外擴散的波紋
uniform float k = 0.0;
void fragment() {
	vec2 q = (UV - 0.5) * vec2(34.0, 22.0); float r = length(q * vec2(0.62, 1.0)), e = max(abs(q.x) / 17.0, abs(q.y) / 11.0);
	vec2 g = vec2(q.x * 0.9, q.y * 0.9 + step(1.0, mod(q.x * 0.9, 2.0)) * 0.5), c = abs(fract(g) - 0.5); float hex = smoothstep(0.40, 0.49, max(c.x, c.y)), wv = pow(sin(r * 1.1 - TIME * 5.0) * 0.5 + 0.5, 4.0), lane = exp(-abs(q.x) * 0.16) * exp(-abs(q.y + 3.5) * 0.22);
	ALBEDO = vec3(0.015, 0.06, 0.09) + vec3(0.10, 0.62, 0.95) * (hex * 0.35 + wv * 0.28 + lane * 0.85) + vec3(0.6, 1.3, 1.6) * smoothstep(0.94, 0.985, e); ALPHA = k * smoothstep(1.0, 0.99, e);
}
