shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/rift_rock.gdshaderinc"
// 裂谷物件（rift.bin）：色票 7＝岩石，其餘是裝甲／工事。INSTANCE_CUSTOM＝(損毀 0～1, 亂數, 發光倍率−1, 溶解)；view_model 用在一般網格
uniform vec3 pal[16];
uniform float use_custom = 1.0;
uniform vec4 fixed_i = vec4(0.0);
uniform float glow_k = 3.2;
uniform float overdrive = 0.0;   // 完全燃燒：青綠光轉成火焰色
varying vec3 v_w; varying vec3 v_n; varying flat vec4 v_i; varying vec4 v_a; varying vec3 v_o;
void vertex() { v_i = mix(fixed_i, INSTANCE_CUSTOM, use_custom); v_a = CUSTOM0; v_o = VERTEX; v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_n = normalize(mat3(MODEL_MATRIX) * NORMAL); }
void fragment() {
	int id = int(v_a.x + 0.5); float sh = v_a.y * 1.275, gl = v_a.z; vec3 n = normalize(v_n), w = pow(abs(n), vec3(5.0)); w /= w.x + w.y + w.z; float d = length(VERTEX), dmg = v_i.x;
	if (id == 7) {
		float h = rock_h(v_w * 1.3, w), k = 0.06; vec3 t1 = normalize(cross(n, vec3(0.31, 0.2, 0.93))), t2 = cross(n, t1), g = t1 * (rock_h((v_w + t1 * k) * 1.3, w) - h) + t2 * (rock_h((v_w + t2 * k) * 1.3, w) - h); n = normalize(n - g * mix(1.0, 4.0, exp(-d * 0.05)));
		ALBEDO = rock_albedo(v_w, n, h, 0.55) * (0.62 + 0.5 * smoothstep(-0.6, 0.8, n.y)); ROUGHNESS = 0.86; SPECULAR = 0.3; NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	} else {
		vec3 o = v_o * 3.0 + v_i.y * 17.0; vec4 a = tri(o * 0.7, w), b = tri(o * 3.1, w); vec3 c = mix(pal[id], pal[8 + id], dmg) * sh; bool metal = id == 2, arm = id == 0 || id == 3 || id == 5;
		float grime = smoothstep(0.42, 0.75, a.a * 0.7 + b.a * 0.3 + (dmg - 0.2) * 0.35); float wear = smoothstep(0.66, 0.74, b.r) * (arm ? 1.0 : 0.3);
		c *= mix(1.0, 0.45, grime * (0.35 + dmg * 0.6)); c = mix(c, vec3(0.24, 0.235, 0.23), wear * 0.22 * (1.0 - dmg)); ALBEDO = c; METALLIC = metal ? 0.85 : arm ? 0.25 : 0.4; ROUGHNESS = clamp((metal ? 0.34 : arm ? 0.38 : 0.55) + grime * 0.28 + dmg * 0.25, 0.05, 1.0); SPECULAR = 0.5;
		vec3 e = id == 4 ? mix(pal[4], vec3(1.0, 0.30, 0.05), overdrive) : pal[id]; if (id == 4 || id == 6) EMISSION = e * gl * glow_k * (1.0 - dmg) * (1.0 + v_i.z) * (1.0 + overdrive * 1.2);
		if (dmg > 0.5) EMISSION += vec3(1.0, 0.12, 0.02) * smoothstep(0.80, 0.9, a.a) * 0.6 * (0.6 + 0.4 * sin(TIME * 1.3 + v_i.y * 20.0));
	}
	if (v_i.w > 0.001) { float t = rn(v_o.xy * 23.0) * 0.6 + rn(v_o.yz * 41.0) * 0.4; if (t < v_i.w) discard; EMISSION += vec3(1.0, 0.25, 0.04) * smoothstep(0.12, 0.0, t - v_i.w) * 5.0; }
}
