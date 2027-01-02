shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/pbr.gdshaderinc"
// 植被（R16）：樹皮用掃描材質，葉片卡在像素階段畫出一叢小葉，菌菇與花自發光。INSTANCE_CUSTOM.y＝亂數
uniform vec3 leaf_a = vec3(0.030, 0.145, 0.165);
uniform vec3 leaf_b = vec3(0.075, 0.300, 0.340);
uniform vec3 glow_c = vec3(0.05, 0.85, 0.95);
uniform vec3 petal_c = vec3(0.85, 0.16, 0.75);
uniform float glow_k = 3.2;
varying flat float v_s; varying vec2 v_uv; varying flat vec4 v_i; varying vec4 v_a; varying vec3 v_w; varying vec3 v_n;
void vertex() {
	v_s = length(MODEL_MATRIX[1].xyz);
	v_i = INSTANCE_CUSTOM; v_a = CUSTOM0; int c = int(CUSTOM0.a + 0.5); v_uv = vec2(c == 2 || c == 3 ? 1.0 : 0.0, c >= 3 ? 1.0 : 0.0); vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_w = w; v_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	float k = CUSTOM1.x, t = TIME; vec3 o = vec3(sin(t * 1.1 + w.x * 0.21 + w.z * 0.13) + 0.5 * sin(t * 2.7 + w.z * 0.6 + w.y), 0.35 * sin(t * 2.1 + w.x * 0.8), cos(t * 0.9 + w.z * 0.19)) * 0.09 * k * (int(CUSTOM0.x + 0.5) == 1 ? 1.0 : 0.5);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w + o, 1.0)).xyz;
}
void fragment() {
	int id = int(v_a.x + 0.5); float sh = v_a.y * 1.275, d = length(VERTEX); vec3 n = normalize(v_n);
	if (id == 1) {
		vec2 u = v_uv * 2.0 - 1.0; float a = 0.0, ld = 0.0;   // 七片小葉
		for (int i = 0; i < 7; i++) { float an = float(i) * 2.399 + v_i.y * 9.0, r = 0.18 + 0.52 * fract(float(i) * 0.618 + 0.2); vec2 c = vec2(cos(an), sin(an)) * r, q = u - c; float s = sin(an * 1.7), co = cos(an * 1.7); q = vec2(q.x * co - q.y * s, q.x * s + q.y * co); float l = length(q * vec2(1.0, 1.75) / 0.36); if (l < 1.0) { a = 1.0; ld = 0.7 + 0.3 * fract(float(i) * 0.37) - 0.18 * smoothstep(0.05, 0.0, abs(q.y)); } }
		if (a < 0.5) discard; float rim = smoothstep(0.35, 1.15, sh); vec3 la = v_i.x > 1.5 ? vec3(0.150, 0.085, 0.030) : v_i.x > 0.5 ? vec3(0.085, 0.030, 0.150) : leaf_a, lb = v_i.x > 1.5 ? vec3(0.46, 0.28, 0.085) : v_i.x > 0.5 ? vec3(0.30, 0.10, 0.42) : leaf_b; vec3 c = mix(la, lb, clamp(rim * ld + 0.25 * rn(v_w.xz * 0.35), 0.0, 1.0)); ALBEDO = c * ld; ROUGHNESS = 0.62; SPECULAR = 0.25; BACKLIGHT = lb * 0.55; NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); AO = clamp(sh, 0.25, 1.0); EMISSION = lb * 0.035 * rim;
	} else if (id == 0) {
		Surf s = surf(v_w * vec3(0.5, 0.28, 0.5), n, 4.0); float mk = smoothstep(0.4, 0.9, n.y + 0.5 * s.h + 0.35 * smoothstep(3.0, 0.0, v_a.y)); ALBEDO = mix(tint(s.c, vec3(0.17, 0.19, 0.22), 0.45), vec3(0.03, 0.10, 0.09), mk * 0.6) * mix(0.5, 1.1, s.cav * 0.5); ROUGHNESS = clamp(s.r, 0.6, 1.0); SPECULAR = 0.25; NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + s.dn * 1.3), 0.0)).xyz);
	} else if (id == 7) { ALBEDO = mix(vec3(0.03, 0.16, 0.12), vec3(0.06, 0.30, 0.20), rn(v_w.xz * 3.0)); ROUGHNESS = 0.35; EMISSION = vec3(0.01, 0.05, 0.035); NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); }
	else if (id == 6) { float k = rn(v_w.xz * 0.9 + v_i.y * 20.0), rib = smoothstep(0.35, 1.0, sh); ALBEDO = mix(vec3(0.012, 0.050, 0.034), vec3(0.050, 0.190, 0.095), k * 0.7 + 0.3 * rib); ROUGHNESS = 0.38; SPECULAR = 0.4; BACKLIGHT = vec3(0.04, 0.16, 0.08); NORMAL = normalize((VIEW_MATRIX * vec4(FRONT_FACING ? n : -n, 0.0)).xyz); }
	else {
		vec3 c = id == 3 ? glow_c : id == 4 ? petal_c : id == 5 ? vec3(1.0, 0.7, 0.2) : id == 2 ? mix(vec3(0.5, 0.6, 0.6), glow_c, 0.5) : vec3(0.02, 0.10, 0.08); float pulse = 0.75 + 0.25 * sin(TIME * 1.3 + v_i.y * 30.0 + v_w.x);
		float bigk = smoothstep(1.2, 2.4, v_s), gill = bigk * (0.35 + 0.65 * smoothstep(0.25, 0.75, abs(fract(atan(v_n.x, v_n.z) * 5.1 + v_w.y * 0.35) - 0.5) * 2.0)) + 1.0 - bigk;   // 巨菇：亮度壓低、菌褶一條條
		ALBEDO = c * 0.35; ROUGHNESS = 0.4; EMISSION = c * v_a.z * glow_k * pulse * mix(1.0, 0.16, bigk) * gill * (0.4 + 0.6 * pow(1.0 - abs(dot(NORMAL, VIEW)), 1.5) + 0.3); BACKLIGHT = c * 0.4;
	}
}
