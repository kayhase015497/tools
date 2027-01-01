shader_type sky;
// 森林夜空：深藍到地平線的淡紫，層雲、星星與一抹銀河
float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
float fb(vec2 p) { float a = 0.5, r = 0.0; for (int i = 0; i < 5; i++) { r += a * n2(p); p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.04 + 3.7; a *= 0.5; } return r; }
void sky() {
	vec3 d = normalize(EYEDIR); float y = max(d.y, 0.0); vec3 c = mix(vec3(0.150, 0.125, 0.330), vec3(0.030, 0.040, 0.165), smoothstep(0.0, 0.30, y)); c = mix(c, vec3(0.006, 0.010, 0.052), smoothstep(0.22, 0.85, y));
	vec2 u = vec2(atan(d.x, d.z) * 2.2, d.y * 3.2); float band = exp(-pow((u.x * 0.45 - u.y * 0.55 + 0.9) * 2.1, 2.0)); c += vec3(0.10, 0.09, 0.22) * band * fb(u * 2.6) * 0.8 * smoothstep(0.1, 0.5, y);
	for (int i = 0; i < 2; i++) { float s = 42.0 + float(i) * 46.0; vec2 q = u * s, k = floor(q); float r = h2(k + float(i) * 19.0); vec2 f = fract(q) - 0.5 - (vec2(h2(k + 3.0), h2(k + 7.0)) - 0.5) * 0.7; float tw = 0.7 + 0.3 * sin(TIME * (1.0 + r * 3.0) + r * 60.0); c += mix(vec3(0.7, 0.85, 1.0), vec3(1.0, 0.9, 0.95), h2(k)) * step(0.955 - 0.03 * band, r) * smoothstep(0.16, 0.0, length(f)) * tw * smoothstep(0.02, 0.25, y) * (1.2 - 0.5 * float(i)); }
	vec2 p = d.xz / (y + 0.16); float cl = smoothstep(0.50, 0.78, fb(p * vec2(0.35, 0.95) + vec2(TIME * 0.004, 0.0))) * smoothstep(0.02, 0.16, y); c = mix(c, vec3(0.018, 0.020, 0.075) + vec3(0.09, 0.07, 0.18) * exp(-y * 7.0), cl * 0.75);
	if (d.y < 0.0) c = mix(c, vec3(0.03, 0.035, 0.09), smoothstep(0.0, 0.2, -d.y)); COLOR = c * 1.15;
}
