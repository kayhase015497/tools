shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/pbr.gdshaderinc"
// 物件、機甲（R11、R14）：色票 7＝岩石，其餘是裝甲／工事。INSTANCE_CUSTOM＝(損毀 0～1, 亂數, 發光倍率−1, 溶解)
// 裝甲：底漆＋邊角掉漆露出金屬＋刮痕＋凹處積塵；磨損位置由幾何曲率決定，不是亂撒
uniform vec3 pal[16];
uniform float use_custom = 1.0;
uniform vec4 fixed_i = vec4(0.0);
uniform float glow_k = 3.2;
uniform float overdrive = 0.0;
uniform float wear_k = 1.0;
uniform vec3 dust = vec3(0.23, 0.15, 0.12);   // 關卡的塵土顏色
uniform vec3 t_rock = vec3(0.36, 0.33, 0.33);
uniform float moss = 0.0;                       // 森林：朝上的岩面長苔
instance uniform vec4 o_i = vec4(0.0, 0.0, 0.0, 1.0);   // 掉落的碎塊：把頂點換回原本的模型座標，貼圖不跳
varying vec3 v_w; varying vec3 v_n; varying flat vec4 v_i; varying vec4 v_a; varying vec3 v_o; varying vec3 v_on; varying mat3 v_m;
void vertex() { v_i = mix(fixed_i, INSTANCE_CUSTOM, use_custom); v_a = CUSTOM0; v_o = VERTEX * o_i.w + o_i.xyz; v_on = NORMAL; v_m = mat3(MODEL_MATRIX) / length(MODEL_MATRIX[1].xyz); v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_n = normalize(mat3(MODEL_MATRIX) * NORMAL); }
void fragment() {
	int id = int(v_a.x + 0.5); float sh = v_a.y * 1.275, gl = v_a.z; vec3 n = normalize(v_n); float d = length(VERTEX), dmg = v_i.x;
	if (id == 8) {   // 混凝土斷面：骨材、氣孔、粉屑；裂縫深處較暗
		Surf s = surf(v_o * 1.5, normalize(v_on), 2.0), b = surf(v_o * 0.5 + 2.0, normalize(v_on), 1.0); float k = smoothstep(0.35, 0.75, s.h);
		vec3 c = mix(vec3(0.20, 0.185, 0.17), vec3(0.34, 0.32, 0.30), k) * mix(0.75, 1.2, b.h) * mix(vec3(1.0), s.c * 2.2, 0.45); c = mix(c, dust * (0.6 + 0.6 * s.h), 0.35 * smoothstep(0.3, 0.9, n.y));
		ALBEDO = c; ROUGHNESS = 0.95; SPECULAR = 0.25; AO = mix(0.45, 1.0, min(s.cav, 1.0)); NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + v_m * (s.dn * 1.1 + b.dn * 0.6)), 0.0)).xyz);
	} else if (id == 9) {   // 露出的鋼筋
		Surf s = surf(v_o * 4.0, normalize(v_on), 7.0); ALBEDO = s.c * vec3(0.75, 0.52, 0.42); METALLIC = 0.45; ROUGHNESS = 0.7;
	} else if (id == 7) {
		Surf s = surf(v_w * 0.30, n, 1.0), b = surf(v_w * 0.07 + 3.0, n, 1.0); vec3 c = tint(s.c * mix(0.6, 1.3, b.h), t_rock, 0.6); vec3 nn = normalize(n + s.dn * 1.1 + b.dn * 0.8);
		float mk = moss * smoothstep(0.35, 0.8, nn.y + s.h * 0.35 - 0.1); if (moss > 0.0) { Surf g = surf(v_w * 0.5, n, 3.0); c = mix(c, tint(g.c, vec3(0.10, 0.26, 0.20), 0.35), mk); } else c = mix(c, dust * (0.5 + 0.6 * s.h), 0.55 * smoothstep(0.55, 0.95, nn.y));
		ALBEDO = c * mix(0.7, 1.1, s.cav * 0.5); ROUGHNESS = mix(clamp(s.r, 0.5, 1.0), 0.95, mk); SPECULAR = 0.4; NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz); AO = mix(0.6, 1.0, min(s.cav, 1.0));
	} else {
		vec3 o = v_o * 2.6 + v_i.y * 7.0, on = normalize(v_on); bool metal = id == 2 || id == 1, arm = id == 0 || id == 3 || id == 5;
		Surf s = surf(o * 1.3, on, 6.0), ru = surf(o * 0.9 + 4.0, on, 7.0); float curv = clamp(length(fwidth(n)) / max(length(fwidth(v_w)), 1e-4) * 0.018 * smoothstep(14.0, 2.0, d), 0.0, 1.0);
		vec3 c = mix(pal[id], pal[8 + id], dmg) * mix(1.0, sh, 0.8); float noise_ = s.h * 0.6 + ru.h * 0.4;
		float chip = arm ? smoothstep(0.52, 0.66, curv * 0.75 * wear_k + noise_ * 0.62 + dmg * 0.25 - 0.06) : 0.0, scr = smoothstep(0.70, 0.86, s.h) * (arm ? 0.35 : 0.2) * wear_k;   // 掉漆、刮痕
		vec3 steel = vec3(0.30, 0.29, 0.28) * (0.55 + 0.7 * s.h); c = mix(c * mix(0.86, 1.06, s.h), steel, clamp(chip + scr * 0.6, 0.0, 1.0)); float met = mix(metal ? 0.85 : arm ? 0.0 : 0.3, 0.9, chip);
		float rough = mix(metal ? 0.34 : arm ? 0.36 : 0.5, 0.42, chip) + (s.r - 0.4) * 0.35;
		float grime = clamp(smoothstep(0.62, 0.28, ru.h) * (0.30 + dmg * 0.9) * wear_k + smoothstep(0.85, 0.2, sh) * 0.5, 0.0, 1.0) * (0.55 + 0.45 * smoothstep(0.3, -0.6, n.y)); c = mix(c, dust * (0.35 + 0.5 * ru.h), grime * 0.72); rough = mix(rough, 0.9, grime); met *= 1.0 - grime * 0.85;
		if (dmg > 0.3) { c = mix(c, ru.c * 0.8, smoothstep(0.3, 0.9, dmg) * smoothstep(0.3, 0.6, ru.h) * 0.7); }
		ALBEDO = c; METALLIC = met; ROUGHNESS = clamp(rough, 0.12, 1.0); SPECULAR = 0.5; if (arm && use_custom < 0.5) { CLEARCOAT = 0.35 * (1.0 - chip) * (1.0 - grime); CLEARCOAT_ROUGHNESS = 0.22; }
		vec3 dn = v_m * (s.dn * 0.16 + ru.dn * grime * 0.25); NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + dn * smoothstep(40.0, 4.0, d)), 0.0)).xyz);
		vec3 e = id == 4 ? mix(pal[4], vec3(1.0, 0.30, 0.05), overdrive) : pal[id]; if (id == 4 || id == 6) EMISSION = e * gl * glow_k * (1.0 - dmg) * (1.0 + v_i.z) * (1.0 + overdrive * 1.2);
		if (dmg > 0.5) EMISSION += vec3(1.0, 0.12, 0.02) * smoothstep(0.80, 0.9, ru.h) * 0.5 * (0.6 + 0.4 * sin(TIME * 1.3 + v_i.y * 20.0));
	}
	if (v_i.w > 0.001) { float t = rn(v_o.xy * 23.0) * 0.6 + rn(v_o.yz * 41.0) * 0.4; if (t < v_i.w) discard; EMISSION += vec3(1.0, 0.25, 0.04) * smoothstep(0.12, 0.0, t - v_i.w) * 5.0; }
}
