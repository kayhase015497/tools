shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
// 命中圖形（第三輪 T2，使用者目標：快打旋風 6）：粗筆刷尖刺＋潑墨，長軸沿打擊方向。先瞬間張開、再從中心往外蝕掉；不是一團光
// 矩陣當資料：原點＝接觸點、x 軸＝打擊方向（單位）、y 軸＝(出生, 壽命, 半徑)、z 軸＝(級別 0～2, 亂數, 0)；COLOR＝主色
uniform float now = 0.0;
varying vec2 v_p; varying flat vec4 v_d; varying vec3 v_c; varying flat float v_k;
float h1(float p) { return fract(sin(p * 127.1 + 3.7) * 43758.5453); }
float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	vec3 P = MODEL_MATRIX[3].xyz, D = MODEL_MATRIX[0].xyz, T = MODEL_MATRIX[1].xyz, Z = MODEL_MATRIX[2].xyz; float age = now - T.x, a = clamp(age / max(T.y, 1e-4), 0.0, 1.0);
	vec4 mv = VIEW_MATRIX * vec4(P, 1.0); vec3 dv = (VIEW_MATRIX * vec4(D, 0.0)).xyz; float l = length(dv.xy), st = mix(1.0, 1.9, clamp(l, 0.0, 1.0)); vec2 x = l > 0.05 ? dv.xy / l : vec2(1.0, 0.0), y = vec2(-x.y, x.x);
	vec2 q = VERTEX.xy * 2.0; float s = T.z; mv.xy += (x * (q.x * st) + y * q.y) * s; mv.z += 0.35;
	v_p = q; v_k = a; v_d = vec4(Z.x, Z.y, st, s); v_c = COLOR.rgb; POSITION = (age < 0.0 || age > T.y) ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * mv;
}
float spikes(vec2 p, float N, float sd, float gr, float er, out float inner) {   // 一圈粗細長短不一的尖刺；越順著打擊方向越長
	float a = atan(p.y, p.x), r = length(p), c = (a / 6.28318 + 0.5) * N + sd * 7.0, id = mod(floor(c), N), f = abs(fract(c) - 0.5) * 2.0, ln = mix(0.26, 1.0, pow(h1(id + sd * 13.0), 1.6)) * mix(0.24, 1.0, smoothstep(-0.15, 0.75, cos(a))) * gr, w = mix(0.28, 0.85, h1(id * 3.1 + sd));
	float br = n2(vec2(c * 7.0, r * 5.0 + sd * 9.0)) * 0.30; float e = w * (1.0 - r / max(ln, 1e-3)) - f - br * smoothstep(0.15, 0.8, r); inner = smoothstep(0.0, 0.35, e); return step(0.0, e) * step(er * (0.55 + 0.7 * h1(id + 5.0)), r + br * 0.3);
}
void fragment() {
	float lv = v_d.x, sd = v_d.y, k = v_k, r = length(v_p), gr = 1.0 - pow(1.0 - clamp(k * 4.0, 0.0, 1.0), 3.0), er = pow(clamp((k - 0.22) / 0.78, 0.0, 1.0), 1.3) * 1.05, i1, i2;
	float a = spikes(v_p, lv < 0.5 ? 7.0 : lv < 1.5 ? 11.0 : 16.0, sd, gr * 0.96, er, i1), b = spikes(v_p * 1.35, lv < 0.5 ? 5.0 : 7.0, sd + 0.37, gr, er * 1.1, i2);
	vec3 c = vec3(0.0); float al = 0.0;
	if (a > 0.5) { c = mix(vec3(0.55, 0.045, 0.020), v_c * 1.25, smoothstep(0.02, 0.35, i1)); c = mix(c, vec3(1.9, 1.15, 0.36), smoothstep(0.35, 0.95, i1) * (1.0 - 0.6 * k)); al = 1.0; }   // 外緣暗紅 → 主色 → 金
	if (b > 0.5 && k < 0.5) { if (a < 0.5) c = v_c * 1.25; c = mix(c, vec3(1.9, 1.65, 1.25), (0.55 + 0.45 * i2) * (1.0 - smoothstep(0.1, 0.5, k))); al = 1.0; }
	if (lv > 0.5 && lv < 1.5 && k < 0.6) {   // 刷痕弧（只給中等攻擊；重擊的弧會搶走接觸點）：沿著打擊方向前緣掃出的一道
		float an = atan(v_p.y, v_p.x), rr = 0.70 * gr + 0.18 * k, w = 0.045 * (1.0 - k) * smoothstep(1.5, 0.3, abs(an)) * (0.5 + n2(vec2(an * 9.0, sd * 30.0))); if (abs(r - rr) < w) { c = mix(v_c * 0.8, vec3(1.0, 0.75, 0.42), smoothstep(w, w * 0.2, abs(r - rr))); al = 1.0; }
	}
	if (lv > 1.5) {   // 潑墨：往前噴的墨滴，留得比尖刺久
		vec2 u = v_p * vec2(1.0, 1.25); for (int i = 0; i < 12; i++) { float q = float(i) + sd * 50.0, an = (h1(q) - 0.5) * 2.0, d = (0.35 + 0.62 * h1(q + 7.0)) * (gr * 0.8 + 0.25 * k); vec2 o = vec2(cos(an), sin(an)) * d, v = u - o; v = vec2(dot(v, normalize(o)), dot(v, vec2(-normalize(o).y, normalize(o).x))); float s = (0.022 + 0.05 * h1(q + 3.0)) * (1.0 - 0.7 * k); if (abs(v.y) * 1.5 + abs(v.x) * 0.30 + 0.35 * v.x * step(0.0, v.x) < s * (0.75 + 0.5 * h1(q + 2.0))) { c = mix(vec3(0.20, 0.008, 0.008), v_c * 1.3, h1(q + 9.0) * 0.8); al = 1.0; } }
	}
	float core = exp(-r * r * (lv > 1.5 ? 150.0 : 70.0)) * (1.0 - smoothstep(0.0, 0.16, k)); c = c * al + vec3(2.0, 1.8, 1.45) * core; al = max(al, core); if (al < 0.01) discard; ALBEDO = c; ALPHA = al;
}
