shader_type sky;
// 格拉默的天空：濃煙蔽日、地平線透出暗紅火光；雲縫裡是外太空與鋪天蓋地的蟲影。crack＝星球碎裂（結局）
uniform float gap = 0.35;
uniform float glow = 1.0;
uniform float burn = 0.0;
uniform float space = 0.0;   // 結局：外太空
uniform vec3 king_dir = vec3(0.0, 0.16, -1.0);
float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
float fb(vec2 p) { float a = 0.5, r = 0.0; for (int i = 0; i < 5; i++) { r += a * n2(p); p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.04 + 3.7; a *= 0.5; } return r; }
void sky() {
	vec3 d = normalize(EYEDIR); float y = max(d.y, 0.0), T = TIME; vec2 p = d.xz / (y + 0.13);
	float a = fb(p * 0.62 + vec2(T * 0.006, T * 0.011)), b = fb(p * 1.5 + a * 2.2 - vec2(T * 0.012, 0.0)), den = smoothstep(0.30, 0.78, a * 0.62 + b * 0.5);
	float hz = exp(-y * 5.2), kd = max(dot(d, normalize(king_dir)), 0.0), k1 = pow(kd, 5.0), k2 = pow(kd, 26.0);
	vec3 smoke = mix(vec3(0.016, 0.009, 0.010), vec3(0.085, 0.036, 0.034), b), lit = vec3(0.62, 0.115, 0.075) * hz * (0.30 + 0.9 * k1) + vec3(1.0, 0.33, 0.20) * k2 * hz * 0.75 + vec3(0.42, 0.075, 0.055) * k1 * 0.30;
	vec3 col = smoke * (0.55 + 0.6 * hz) + lit * (0.35 + 0.95 * b) * glow;
	float under = smoothstep(0.62, 0.30, b) * den; col += vec3(0.55, 0.10, 0.055) * under * 0.16 * (0.5 + k1) * glow;   // 雲底被火光照亮
	float fl = step(0.985, h2(vec2(floor(T * 2.3), 3.0))) * exp(-fract(T * 2.3) * 7.0); vec2 fc = vec2(h2(vec2(floor(T * 2.3), 8.0)), h2(vec2(floor(T * 2.3), 9.0))) * 5.0 - 2.5; col += vec3(1.0, 0.42, 0.25) * fl * exp(-length(p - fc) * 1.6) * (0.4 + b);   // 遠方炮火
	float hole = smoothstep(gap, gap - 0.13, a * 0.7 + b * 0.3) * smoothstep(0.10, 0.34, y); vec3 sp = vec3(0.010, 0.009, 0.020) + vec3(0.10, 0.03, 0.07) * fb(p * 0.8 + 11.0) * 0.6; vec2 sc = floor(p * 46.0); float sr = h2(sc); sp += vec3(0.8, 0.85, 1.0) * step(0.985, sr) * exp(-length(fract(p * 46.0) - 0.5) * 9.0);
	col = mix(col, sp, hole * 0.85);
	for (int i = 0; i < 3; i++) {   // 蟲影：三層，成群流動
		float s = 34.0 + float(i) * 27.0; vec2 q = p * s + vec2(T * (0.9 - float(i) * 0.3), T * 0.5 + float(i) * 13.0) + vec2(sin(p.y * 3.0 + T * 0.3), cos(p.x * 2.6)) * 2.0, c = floor(q), f = fract(q) - 0.5; float r = h2(c + float(i) * 7.0), cl = smoothstep(0.46, 0.66, fb(p * 1.3 + float(i) * 5.0 + T * 0.02)); f -= (vec2(r, fract(r * 57.0)) - 0.5) * 0.6;
		float wing = abs(sin(T * 9.0 + r * 40.0)); float bug = smoothstep(0.16, 0.08, length(f * vec2(1.0, 1.6 + wing))) * step(1.0 - 0.62 * cl, r) * smoothstep(0.05, 0.2, y); col = mix(col, vec3(0.010, 0.005, 0.006), bug * 0.9); col += vec3(1.0, 0.10, 0.04) * bug * step(0.93, fract(r * 91.0)) * 0.5;
	}
	col = mix(col, col * 0.4 + vec3(1.0, 0.36, 0.10) * (0.35 + 1.5 * b) * (0.35 + hz), burn);
	col = mix(col, vec3(dot(col, vec3(0.34, 0.5, 0.3))) * vec3(0.66, 0.92, 1.15) + vec3(0.004, 0.008, 0.012), smoothstep(0.22, 0.62, y) * 0.62 * (1.0 - space));   // 高處轉冷灰青，紅岩才有輪廓（第 2 次審查）
	if (d.y < 0.0) col = mix(col, vec3(0.05, 0.018, 0.016) + vec3(0.16, 0.030, 0.022) * k1 * glow, smoothstep(0.0, 0.22, -d.y));
	if (space > 0.5) { vec2 u = vec2(atan(d.x, d.z) * 3.0, d.y * 3.0); vec2 c = floor(u * 60.0); float r = h2(c); col = vec3(0.004, 0.003, 0.007) + vec3(0.05, 0.012, 0.022) * fb(u * 0.6 + 3.0) * fb(u * 1.4); col += mix(vec3(1.0, 0.8, 0.7), vec3(0.7, 0.85, 1.0), fract(r * 77.0)) * step(0.975, r) * exp(-length(fract(u * 60.0) - 0.5) * 8.0) * (0.4 + 2.0 * fract(r * 31.0)); }
	COLOR = col;
}
