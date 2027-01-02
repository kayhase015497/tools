shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// 不發光的粒子（R21）：煙塵、體液、水花。矩陣當資料：原點＝位置、x＝速度、y＝(出生, 壽命, 阻力)、z＝(大小, 種類, 膨脹)。種類 0 煙塵 1 體液（沿速度拉長、受重力）2 水花
uniform float now = 0.0;
uniform vec3 key_c = vec3(1.0, 0.7, 0.5);
uniform vec3 amb_c = vec3(0.4, 0.4, 0.5);
uniform vec3 sun_dir = vec3(0.5, 0.6, -0.9);
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying vec4 v_c; varying vec2 v_q; varying flat int v_t; varying float v_z; varying float v_sz; varying flat float v_sd; varying float v_k; varying vec3 v_sun;
float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	vec3 P = MODEL_MATRIX[3].xyz, V = MODEL_MATRIX[0].xyz, T = MODEL_MATRIX[1].xyz, S = MODEL_MATRIX[2].xyz; float age = now - T.x, a = clamp(age / max(T.y, 1e-4), 0.0, 1.0); int ty = int(S.y + 0.5); float ex = exp(-T.z * age), tr = T.z > 0.001 ? (1.0 - ex) / T.z : age, gv = ty == 0 || ty == 3 ? 0.0 : 11.0;
	vec3 w = P + V * tr - vec3(0.0, 0.5 * gv * age * age, 0.0); vec4 mv = VIEW_MATRIX * vec4(w, 1.0); float size = S.x * (ty == 0 || ty == 3 ? 0.45 + S.z * sqrt(a) * 0.55 + 0.35 * a : 1.0 - 0.4 * a); vec2 off = VERTEX.xy;
	if (ty == 1) { vec3 vv = (VIEW_MATRIX * vec4(V * ex - vec3(0.0, gv * age, 0.0), 0.0)).xyz; float l = length(vv.xy); vec2 d = l > 1e-3 ? vv.xy / l : vec2(0.0, 1.0); off = vec2(-d.y, d.x) * VERTEX.x * 0.9 + d * VERTEX.y * (1.5 + min(l * 0.55, 6.0)) * (1.0 - 0.35 * a); }   // 血：甩出去的細絲，不是一根根紅棒
	else if (ty == 3) { vec3 vv = (VIEW_MATRIX * vec4(V, 0.0)).xyz; float l = length(vv.xy); vec2 d = l > 1e-3 ? vv.xy / l : vec2(0.0, 1.0); off = vec2(-d.y, d.x) * VERTEX.x * 0.8 + d * VERTEX.y * mix(1.0, 2.5, min(l * 0.25, 1.0)); }   // 噴射煙：沿方向拉長
	else if (ty > 1) { vec3 vv = (VIEW_MATRIX * vec4(V * ex - vec3(0.0, gv * age, 0.0), 0.0)).xyz; float l = length(vv.xy); vec2 d = l > 1e-3 ? vv.xy / l : vec2(0.0, 1.0); off = vec2(-d.y, d.x) * VERTEX.x + d * VERTEX.y * (1.0 + min(l * 0.16, 2.6)); }
	mv.xy += off * size * 2.0; v_q = VERTEX.xy; v_t = ty; v_z = mv.z; v_sz = size; v_k = a; v_sd = fract(dot(P, vec3(3.17, 7.31, 5.73)) + T.x * 11.0) * 50.0; v_c = COLOR; v_sun = (VIEW_MATRIX * vec4(normalize(sun_dir), 0.0)).xyz; POSITION = (age < 0.0 || age > T.y) ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * mv;
}
void fragment() {
	float r = length(v_q) * 2.0, z = texture(depth_tex, SCREEN_UV).r; vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0); float gap = v_z - q.z / q.w, soft = clamp(gap / max(v_sz * (v_t == 0 || v_t == 3 ? 1.6 : 0.5), 0.04), 0.0, 1.0) * smoothstep(0.6, 1.3 + 2.2 * v_sz, -v_z); float a; vec3 c;
	if (v_t == 0 || v_t == 3) {
		float an = v_sd + v_k * 0.5; vec2 u = mat2(vec2(cos(an), sin(an)), vec2(-sin(an), cos(an))) * v_q; float n = n2(u * 4.0 + v_sd) * 0.55 + n2(u * 9.0 + v_sd * 1.7 - v_k) * 0.30 + n2(u * 21.0 + v_sd) * 0.15; a = smoothstep(0.18, 0.75, n * 1.25 + (1.0 - r) * 0.75 - 0.45) * smoothstep(1.0, 0.55, r) * smoothstep(0.0, 0.08, v_k) * pow(1.0 - v_k, 1.3) * 0.50;
		vec3 nn = normalize(vec3(v_q * 2.0 + (n - 0.5) * 0.9, sqrt(max(1.0 - r * r, 0.05)))); c = v_c.rgb * (amb_c * 1.1 + key_c * 1.5 * clamp(dot(nn, v_sun) * 0.6 + 0.35, 0.0, 1.0)) * (0.65 + 0.6 * n);
	} else if (v_t == 1) {   // 血絲：中軸歪扭、粗細不一、越久斷得越碎，兩側帶細珠
		float y = v_q.y * 2.0, bend = (n2(vec2(v_q.y * 5.0 + v_sd, v_sd)) - 0.5) * 0.9, w = (0.10 + 0.34 * pow(n2(vec2(v_q.y * 9.0 + v_sd * 2.0, 3.0)), 1.6)) * smoothstep(1.0, 0.35, abs(y)) * mix(1.2, 0.7, v_k), x = v_q.x * 2.0 - bend;
		float brk = smoothstep(v_k * 0.75, v_k * 0.75 + 0.12, n2(vec2(v_q.y * 13.0 + v_sd * 5.0, v_sd)) + 0.12), th = smoothstep(w, w * 0.35, abs(x)); vec2 g = v_q * vec2(7.0, 15.0) + v_sd, gi = floor(g), gf = fract(g) - 0.5; float bead = step(0.80, h2(gi)) * smoothstep(0.34, 0.20, length(gf)) * smoothstep(0.9, 0.3, r);
		a = max(th * brk, bead) * (1.0 - v_k * v_k); c = v_c.rgb * mix(1.5, 0.55, th) * (amb_c * 0.55 + key_c * 0.5) + smoothstep(0.10, 0.0, abs(x + w * 0.4)) * th * key_c * 0.10;
	} else { a = smoothstep(1.0, 0.72, r + (n2(v_q * 7.0 + v_sd) - 0.5) * 0.7) * (1.0 - v_k * v_k); float gl = smoothstep(0.35, 0.0, length(v_q - vec2(-0.12, 0.16))); if (v_t == 2) { c = v_c.rgb * (amb_c * 1.3 + key_c * 0.9) + gl * key_c * 0.5; a *= 0.6; } else { float th = smoothstep(0.0, 0.9, r); c = v_c.rgb * mix(0.45, 1.0, th) * (amb_c * 0.55 + key_c * 0.5) + smoothstep(0.22, 0.0, length(v_q - vec2(-0.14, 0.18))) * key_c * 0.28; } }   // 體液：中心厚而暗、邊緣透一點、有一個濕亮的反光點（R53）
	ALBEDO = c; ALPHA = a * soft * v_c.a;
}
