shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, shadows_disabled;
// 瀑布：往下流的水絲
uniform vec3 col = vec3(0.16, 0.72, 0.90);
float h1(float p) { return fract(sin(p * 127.1) * 43758.5); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i.x + i.y * 57.0), h1(i.x + 1.0 + i.y * 57.0), f.x), mix(h1(i.x + (i.y + 1.0) * 57.0), h1(i.x + 1.0 + (i.y + 1.0) * 57.0), f.x), f.y); }
void fragment() {
	vec2 u = UV; float t = TIME, fl = pow(1.0 - u.y, 0.6), wp = (n2(vec2(u.x * 5.0, u.y * 6.0 - t * 1.2)) - 0.5) * 0.35 * fl, x = u.x + wp;   // 越往下越散、左右甩動，不會像條碼
	float a = n2(vec2(x * 9.0, u.y * 3.5 - t * 1.9)), b = n2(vec2(x * 23.0 + 7.0, u.y * 8.0 - t * 3.1)), c = n2(vec2(x * 4.0 + 3.0, u.y * 15.0 - t * 4.2)), s = a * 0.5 + b * 0.25 + c * 0.35, e = smoothstep(0.0, 0.28, u.x + wp * 0.5) * smoothstep(1.0, 0.72, u.x + wp * 0.5);
	float gapk = smoothstep(0.22, 0.50, s + 0.25 * u.y), mist = smoothstep(0.16, 0.0, u.y); ALBEDO = mix(col * 0.14, vec3(0.34, 0.50, 0.58), smoothstep(0.40, 0.95, s)) * (0.45 + 0.35 * u.y) + vec3(0.05, 0.09, 0.11) * mist; ALPHA = clamp(e * gapk * (0.40 + s * 0.6) * mix(1.0, 0.5, mist) * smoothstep(1.0, 0.985, u.y), 0.0, 0.92);
}
