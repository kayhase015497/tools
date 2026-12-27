// 機庫材質共用部分（build 82）：hangar.gdshader（一般網格）與 vg_hangar.gdshader（虛擬幾何）
uniform int kind = 0;
uniform vec3 base = vec3(0.4);
uniform vec3 ecol = vec3(0.12, 0.72, 1.0);   // 霓虹、招牌的顏色
uniform float wave_k = 0.0;                   // 彈射光波掃過時亮起來
uniform float rough0 = 0.5;
uniform float metal0 = 0.1;
uniform float wear_k = 0.5;
uniform float scale = 0.16;
uniform float mirror = 0.0;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D decals : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float finish = 0.0;   // 0 艙壁板、1 地板（花紋鋼板）、2 金屬拉絲
#include "res://shaders/near.gdshaderinc"
global uniform vec4 hg_root;   // 軌道原點（近身座標）
global uniform vec4 hg_a;      // 軌道燈亮到哪、光波位置、起點區、整備區
global uniform vec4 hg_b;      // 紅燈、cos(yaw)、sin(yaw)
const vec3 LAMP = vec3(0.92, 0.97, 1.0);
const vec3 AMB_L = vec3(1.0, 0.64, 0.34), TEAL_L = vec3(0.34, 0.86, 1.0);   // 頂點色 B＝燈色：0 琥珀、.5 冷白、1 青藍
vec3 lampc(float t) { return t < 0.5 ? mix(AMB_L, LAMP, t * 2.0) : mix(LAMP, TEAL_L, t * 2.0 - 1.0); }
varying vec3 v_p; varying vec3 v_n; varying vec4 v_c; varying vec3 v_r; varying vec3 v_rn; varying vec3 v_w;

vec4 tri(vec3 p, vec3 n) { vec3 w = pow(abs(n), vec3(4.0)); w /= max(dot(w, vec3(1.0)), 1e-4); return texture(detail, p.zy) * w.x + texture(detail, p.xz) * w.y + texture(detail, p.xy) * w.z; }
vec3 rail(vec3 v) { return vec3(v.x * hg_b.y + v.z * hg_b.z, v.y, v.z * hg_b.y - v.x * hg_b.z); }
float lamp_on(vec3 p) { float r = smoothstep(hg_a.x + 1.0, hg_a.x - 3.0, p.z); return mix(mix(r, hg_a.z, step(p.z, -286.0)), hg_a.w, step(p.y, -7.0)); }
float wave(float z) { float q = (z - hg_a.y) / 13.0; return exp(-q * q); }
float sq(float x) { return x * x; }

void fragment() {
	vec3 p = v_r; float on = lamp_on(p), pulse = pow(sin(TIME * 5.0) * 0.5 + 0.5, 3.0);
	if (kind == 5) {   // 招牌與螢幕：深色底＋發光圖案，貼近看得到掃描線
		float k5 = texture(decals, UV).a, fl = 0.94 + 0.06 * sin(UV.y * 1400.0 - TIME * 6.0) * smoothstep(0.004, 0.0008, fwidth(UV.y));
		ALBEDO = vec3(0.008, 0.011, 0.016); ROUGHNESS = 0.25; EMISSION = ecol * (0.02 + k5 * k5 * 1.25) * fl * (0.04 + on);
	} else if (kind == 1 || kind == 2 || kind == 3) {
		ALBEDO = vec3(0.0); ROUGHNESS = 1.0; SPECULAR = 0.0;
		EMISSION = kind == 3 ? vec3(3.2, 0.12, 0.05) * (0.08 + hg_b.x * pow(sin(TIME * 5.0 + p.x * 0.2) * 0.5 + 0.5, 3.0)) : (kind == 1 ? LAMP * (0.02 + on * 1.9) : ecol * (0.05 + on + wave_k * wave(p.z) * step(-7.0, p.y) * 4.5));
	} else {
		vec4 d = tri(v_p * scale, v_n), dust = tri(v_p * scale * 0.23, v_n), fine = tri(v_p * scale * 6.0, v_n);
		vec3 b = base; float a = 1.0;
		if (kind == 4) { b = base; a = texture(decals, UV).a * smoothstep(0.16, 0.34, d.a) * 0.95; }
		float ao = kind == 4 ? 1.0 : v_c.r, lit = kind == 4 ? 0.42 : v_c.a; vec3 LC = lampc(kind == 4 ? 0.5 : v_c.b);
		float chip = smoothstep(0.50, 0.60, v_c.g * (0.40 * wear_k + 0.02) + d.a * 0.54) * v_c.g * 0.6, grime = (1.0 - (1.0 - ao) * 0.35) * (0.95 + dust.b * 0.10);
		// Build 74：乾淨的室內材質——整齊的板縫，貼近才出現防滑紋與拉絲（使用者要求：不做髒污）
		Near o; o.tint = 1.0; o.rough = 0.0; o.metal = 0.0; o.tilt = vec2(0.0); vec3 fw = fwidth(v_p); float px = max(fw.x, max(fw.y, fw.z)); vec3 ln = normalize(v_n);
		if (kind == 0 && px < 0.7) { vec2 q = near_plane(v_p, ln); if (finish < 0.5) { strake(q, vec2(3.6, 4.2), 0.010, px, -1.0, 1.0, 0.24, o); brushed(q, 34.0, px, 0.3, detail, o); } else if (finish < 1.5) { strake(q, vec2(3.0, 1.5), 0.010, px, 2.0, 1.0, 0.42, o); tread(q, px, 1.0, o); } else brushed(q, 26.0, px, 1.0, detail, o); }
		vec3 alb = mix(b * 0.97 * grime * (0.98 + (d.r - 0.5) * 0.05 + (fine.r - 0.5) * 0.04) * o.tint, vec3(0.32, 0.33, 0.35), chip);
		float lt = lit * lit * 4.0 * on, amb = ao * ao * (0.018 + on * mix(0.12, 0.24, step(p.y, -7.0))), wv = wave(p.z) * step(-7.0, p.y) * ao * 0.30;
		vec3 col = alb * (LC * lt * 0.44 + vec3(0.62, 0.78, 1.0) * amb + vec3(0.10, 0.55, 0.85) * wv + vec3(1.0, 0.10, 0.04) * hg_b.x * pulse * ao * 0.22);
		float gl = clamp(1.0 - rough0 - (dust.b - 0.5) * 0.16 - o.rough, 0.05, 1.0);
		vec3 v = rail(normalize(v_w - CAMERA_POSITION_WORLD)), tl = near_tilt(ln, o.tilt), n = normalize(v_rn + (vec3(fine.r, fine.a, d.a) - 0.5) * 0.008 + rail(tl) * 0.35), R = reflect(v, n);
		float F = pow(1.0 - max(dot(-v, n), 0.0), 5.0) * 0.9 + (metal0 > 0.6 ? 0.30 : 0.045);
		if (mirror > 0.5) {   // 地板倒影：反射線打到側牆燈帶、頂燈、霓虹光波的解析近似（畫面外的燈也反射得到；近處細節交給 SSR）
			float tx = (17.8 - p.x * (R.x > 0.0 ? 1.0 : -1.0)) / max(abs(R.x), 1e-3), ty = R.y > 1e-3 ? (14.6 - p.y) / max(R.y, 1e-3) : 400.0, t = min(tx, ty); vec3 h = p + R * t; float bl = clamp(t * 0.022 + 0.35, 0.35, 1.6);
			float wall = exp(-sq((h.y - 5.2) / bl)) * step(16.5, abs(h.x)), ceil_ = exp(-pow(abs(h.x / 3.2), 4.0)) * smoothstep(0.35, 0.95, sin(h.z * 0.6545 + 1.45) * 0.5 + 0.5) * step(13.0, h.y), rl = step(-7.0, p.y);
			col += LAMP * (wall * 1.5 + ceil_ * 1.2) * lamp_on(h) * rl * (F + 0.05) * gl * 1.6 + vec3(0.12, 0.72, 1.0) * wave(h.z) * (wall + ceil_) * rl * (F + 0.04) * 1.5;
			vec3 hz = p + R * ((-9.4 - p.y) / max(R.y, 0.05)); float g = smoothstep(0.62, 0.98, sin(hz.x * 0.5712 + 0.4) * 0.5 + 0.5) * smoothstep(0.62, 0.98, sin(hz.z * 0.3927 + 1.1) * 0.5 + 0.5) * step(0.05, R.y) * step(abs(hz.x), 34.0) * step(abs(hz.z + 326.0), 28.0) * exp(length(hz.xz - p.xz) * -0.045);
			col += LAMP * g * (1.0 - rl) * hg_a.w * (F + 0.03) * gl * 1.3;
		}
		col += LC * lt * F * gl * (metal0 > 0.6 ? 0.9 : 0.35) * (metal0 > 0.6 ? b * 1.6 : vec3(1.0));
		ALBEDO = alb; METALLIC = metal0; ROUGHNESS = clamp(1.0 - gl, 0.12, 1.0); SPECULAR = 0.5; AO = ao; AO_LIGHT_AFFECT = 0.6;
		EMISSION = col;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tl, 0.0)).xyz);
		if (kind == 4) { if (a < 0.4) discard; }
	}
}
