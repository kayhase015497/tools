shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// FxCore 粒子（Build 50）。矩陣當資料：原點＝位置、x 軸＝速度、y 軸＝(出生, 壽命, 阻力)、z 軸＝(大小, 種類, 膨脹)
// 種類：0 柔光點、1 星芒閃光、2 震波殼、3 火星（沿速度方向拉長）、4 火舌（雜訊撕裂，白熱→原色→暗紅）
uniform float now = 0.0;
global uniform float soft_k;   // 柔邊開關（設定選單）
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying vec4 v_c;
varying vec2 v_q;
varying flat int v_type;
varying float v_z;
varying float v_sz;
varying float v_k;
varying flat float v_sd;
float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }

void vertex() {
	vec3 P = MODEL_MATRIX[3].xyz, V = MODEL_MATRIX[0].xyz, T = MODEL_MATRIX[1].xyz, S = MODEL_MATRIX[2].xyz;
	float age = now - T.x, k = 1.0 - clamp(age / max(T.y, 1e-4), 0.0, 1.0);
	float ex = exp(-T.z * age), tr = T.z > 0.001 ? (1.0 - ex) / T.z : age;
	int ty = int(S.y + 0.5);
	float size = S.z > 0.0 ? S.x * (0.25 + S.z * (1.0 - k)) : S.x * (0.4 + 0.6 * k);
	vec4 mv = VIEW_MATRIX * vec4(P + V * tr, 1.0);
	float px = -mv.z * 0.0011;
	float amp = 1.0;
	if (size < px) { amp = size * size / (px * px); size = px; }
	vec2 off = VERTEX.xy;
	if (ty == 3) {
		vec3 vv = (VIEW_MATRIX * vec4(V * (T.z > 0.001 ? ex : 1.0), 0.0)).xyz; float l = length(vv.xy); vec2 d = l > 1e-3 ? vv.xy / l : vec2(0.0, 1.0);
		off = vec2(-d.y, d.x) * VERTEX.x * 0.55 + d * VERTEX.y * (1.0 + min(l * 0.022 / max(size, 1e-3), 9.0));
	}
	if (ty == 4) { vec3 vv = (VIEW_MATRIX * vec4(V * (T.z > 0.001 ? ex : 1.0) + vec3(0.0, 2.0, 0.0), 0.0)).xyz; float l = length(vv.xy); vec2 d = l > 1e-3 ? vv.xy / l : vec2(0.0, 1.0); off = vec2(-d.y, d.x) * VERTEX.x + d * VERTEX.y * (1.35 + min(l * 0.05, 1.3)); size *= 1.75; }
	v_k = k; v_sd = fract(dot(P, vec3(3.17, 7.31, 5.73)) + T.x * 11.0) * 50.0;
	mv.xy += off * size;
	v_q = VERTEX.xy; v_type = ty; v_z = mv.z; v_sz = size;
	v_c = vec4(COLOR.rgb, (ty == 2 ? k : k * k) * amp);
	POSITION = (age < 0.0 || age > T.y) ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * mv;
}

void fragment() {
	float d = length(v_q), a; vec3 hot4 = v_c.rgb;
	if (v_type == 1) {
		a = exp(-90.0 * d * d) * 1.5 + exp(-70.0 * abs(v_q.y)) * exp(-8.0 * abs(v_q.x)) + exp(-70.0 * abs(v_q.x)) * exp(-8.0 * abs(v_q.y));
		a *= smoothstep(0.5, 0.35, d);
	} else if (v_type == 2) {
		float r = d * 2.0, t = r - 0.82;
		a = (exp(-5200.0 * t * t) * 0.30 + pow(clamp(r / 0.82, 0.0, 1.0), 9.0) * step(r, 0.82) * 0.07) * smoothstep(1.0, 0.9, r);
	} else if (v_type == 4) {
		vec2 q = v_q * 2.0; q.x *= 1.0 + 0.7 * max(-q.y, 0.0) + 0.35 * q.y; float t = n2(q * 2.2 + vec2(v_sd, v_sd * 1.7 - (1.0 - v_k) * 2.6)) * 0.62 + n2(q * 5.1 + vec2(-v_sd, v_sd - (1.0 - v_k) * 4.4)) * 0.38;
		float m = 1.0 - length(q) + (t - 0.5) * 1.15 - (1.0 - v_k) * 0.62; a = smoothstep(0.02, 0.42, m) * 0.50; float ht = smoothstep(0.30, 0.95, m) * v_k; vec3 c = mix(v_c.rgb * vec3(0.55, 0.30, 0.22), v_c.rgb, smoothstep(0.0, 0.45, m)); hot4 = mix(c, v_c.rgb * 1.2 + vec3(0.9, 0.62, 0.34) * max(v_c.r, v_c.g), ht);
	} else {
		float s = smoothstep(0.5, 0.0, d); a = s * s * 1.4;
	}
	float z = textureLod(depth_tex, SCREEN_UV, 0.0).r;   // 與艦體交界處柔化，不會切出硬邊
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	a *= mix(1.0, clamp((v_z - vp.z / vp.w) / max(v_sz * 0.35, 0.02), 0.0, 1.0), soft_k);
	ALBEDO = hot4 * (v_c.a * a * 1.6);
	ALPHA = 1.0;
}
