// 艦體外觀（完整艦 vg_ship 與斷片 ship_chunk 共用，炸開前後才會一模一樣）
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float vcol = 0.0;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_k = 0.0;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D metal_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 rough_ch = vec4(0.0, 1.0, 0.0, 0.0);
uniform vec4 metal_ch = vec4(0.0, 0.0, 1.0, 0.0);
uniform float roughness = 0.6;
uniform float metallic = 0.4;
uniform sampler2D emission_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 1.0;
uniform float clearcoat = 0.0;
uniform float lod_view = 0.0;       // F6：以顏色顯示叢集
varying float v_seed;
varying flat float v_dmg;
varying flat float v_id;
varying vec4 v_col;
varying vec3 v_lp;
varying vec3 v_mp;   // 模型座標（損傷用）
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform float near_k = 1.0;      // 近距離細節強度（0＝關）
uniform float near_style = 0.0;  // 0 裝甲、1 軍團甲殼
uniform float bio = 0.0;   // 1＝王蟲甲殼：破口是彎曲撕裂邊、青色熱邊、邊緣透藍
varying vec3 v_ln;
#include "res://shaders/near.gdshaderinc"
#include "res://shaders/damage.gdshaderinc"

void fragment() {
	vec4 al = texture(albedo_tex, UV) * albedo_color; vec3 gn = NORMAL; float cer = 0.0;
	if (vcol > 0.5) al.rgb *= v_col.rgb;
	ALBEDO = al.rgb;
	vec4 rt = texture(rough_tex, UV), mt = texture(metal_tex, UV);
	ROUGHNESS = clamp(roughness * dot(rt, rough_ch), 0.04, 1.0);
	METALLIC = metallic * dot(mt, metal_ch);
	if (normal_k > 0.0) {
		vec3 dp1 = dFdx(VERTEX), dp2 = dFdy(VERTEX); vec2 d1 = dFdx(UV), d2 = dFdy(UV);
		vec3 p2 = cross(dp2, NORMAL), p1 = cross(NORMAL, dp1), T = p2 * d1.x + p1 * d2.x, B = p2 * d1.y + p1 * d2.y;
		float im = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-20)); vec3 nm = texture(normal_tex, UV).xyz * 2.0 - 1.0; nm.xy *= normal_k; nm.z = sqrt(max(0.0, 1.0 - dot(nm.xy, nm.xy)));
		NORMAL = normalize(T * im * nm.x + B * im * nm.y + NORMAL * nm.z);
	}
	EMISSION = texture(emission_tex, UV).rgb * emission_color * emission_energy;
	vec3 fw = fwidth(v_lp); float px = max(fw.x, max(fw.y, fw.z));
	if (near_k > 0.0 && px < 4.5) {   // Build 73：貼近才長出來的裝甲細節；發光處不加
		vec3 ln = normalize(v_ln); float k = near_k * (1.0 - smoothstep(0.15, 0.6, max(EMISSION.r, max(EMISSION.g, EMISSION.b)))); Near o = near_detail(v_lp, ln, near_style, k, px, detail_tex);
		if (near_style > 1.5) {   // 黑塔空間站：越近，底圖的斑駁越淡、釉面越明顯
			cer = porcelain(ALBEDO) * (1.0 - smoothstep(0.3, 2.4, px)) * k; float lum = dot(ALBEDO, vec3(0.3, 0.59, 0.11)); ALBEDO = mix(ALBEDO, vec3(0.80, 0.81, 0.80) * mix(1.0, clamp(lum / 0.55, 0.6, 1.1), 0.35), cer * 0.85); ROUGHNESS = mix(ROUGHNESS, 0.20, cer); METALLIC *= 1.0 - cer; NORMAL = normalize(mix(NORMAL, gn, cer * 0.85));
		}
		ALBEDO *= o.tint; ROUGHNESS = clamp(ROUGHNESS + o.rough, 0.06, 1.0); METALLIC = clamp(METALLIC + o.metal, 0.0, 1.0);
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz)) * near_tilt(ln, o.tilt));
	}
	vec3 hr = hull_ray(VERTEX, v_mp), fm = fwidth(v_mp);
	float sp = 0.5;
#ifdef CUT
	// Build 89：受損艦專用——炸掉的地方整個挖空，邊緣燒黑、板邊透紅；淺坑磨掉塗裝；背面是船殼內襯
	float cs = floor(v_dmg / 4.0), cd = v_dmg - cs * 4.0, foe = step(256.0, cs), cpx = max(fm.x, max(fm.y, fm.z)); int crow = int(cs - foe * 256.0 + 0.5);
	vec4 cI = texelFetch(dmg_tex, ivec2(24, crow), 0), cO = texelFetch(dmg_tex, ivec2(25, crow), 0); vec3 cg = (v_mp - cO.xyz) * cO.w; float ce = -9.0; vec4 cC = vec4(0.0);
	if (cI.x > 0.5) {
		cC = carve_at(cg, cI.x - 1.0); cC.a = 0.0; if (cI.w > 0.5) EMISSION = vec3(0.0);
		if (cC.r + cC.g + cC.b + cI.w > 0.002) {   // build 92：離破口遠的像素到這裡就結束，不算撕裂邊
			if (cC.x > 0.004) ce = bio > 0.5 ? tear_bio(cg, cC.x, detail_tex, max(log2(cpx * cO.w * 90.0), 0.0)) : tear_at(cg, cC.x, detail_tex, max(log2(cpx * cO.w * 90.0), 0.0), 1.0); float dis = clamp(cd - 2.0, 0.0, 1.0);
			if (cI.w > 0.5 && dis > 0.001) ce = max(ce, dis * 1.15 - h3(floor(cg * vec3(1.9, 2.6, 1.5) + 40.0)) * 0.6 - h3(floor(cg * vec3(5.3, 6.1, 4.3) + 90.0)) * 0.4);
			if (ce >= 0.0) discard;
		}
	}
	if (!FRONT_FACING && (near_style > 0.5 || cC.b < 0.02)) discard;   // 背面只在缺口附近才畫；航母的翼膜是正反兩面重疊，畫背面會互搶
#endif
#ifdef CUT
	if (cC.b > 0.004 || cd >= 1.0)   // build 92：受損版只有靠近破口（或瀕死、已成殘骸）的像素才跑彈孔迴圈
#endif
	if (v_dmg > 0.001) hull_damage(v_mp, normalize(v_ln), hr, max(fm.x, max(fm.y, fm.z)), v_dmg, detail_tex, TIME, ALBEDO, ROUGHNESS, METALLIC, EMISSION, sp);
#ifdef CUT
	if (!FRONT_FACING && cC.g + cC.b < 0.002) { ALBEDO = vec3(0.035); ROUGHNESS = 0.92; METALLIC = 0.0; EMISSION = vec3(0.0); sp = 0.06; }
	else if (cC.g + cC.b > 0.002) {
		float L = max(log2(cpx * cO.w * 200.0), 0.0); vec4 n1 = textureLod(detail_tex, cg.xz * 0.55 + cg.y * 0.41, L), n2 = textureLod(detail_tex, cg.zy * 1.3 + cg.x * 0.9, L); float nz = n1.a * 0.65 + n2.b * 0.35, wall = FRONT_FACING ? 0.0 : 1.0;
		float soot = max(cC.b * smoothstep(0.1, 0.9, cC.b + nz * 0.7 - 0.2) * 0.9, smoothstep(-0.9, -0.15, ce) * 0.96), pit = cC.g * 0.9 + n2.a * 0.75 + n1.b * 0.35 - 1.02, bare = smoothstep(0.0, 0.06, pit), lip = smoothstep(-0.09, 0.0, pit) * (1.0 - smoothstep(0.0, 0.07, pit));
		float glow = smoothstep(-0.16, -0.02, ce) * smoothstep(0.35, 0.6, n2.a * 0.6 + n1.b * 0.4) * (exp(-max(dmg_now - cI.z, 0.0) / 9.0) * 1.1 + 0.22) * (0.75 + 0.25 * sin(TIME * 7.0 + v_mp.z * 3.0 + nz * 20.0));
		ALBEDO = mix(mix(ALBEDO * (1.0 - lip * 0.55), vec3(0.23, 0.225, 0.22) * (n2.r * 0.9 + 0.45), bare), vec3(0.035) * (n1.r + 0.5), wall) * (1.0 - soot * 0.93) + soot * 0.005;
		ROUGHNESS = mix(mix(ROUGHNESS, 0.55, bare), 0.92, max(soot, wall)); METALLIC = mix(METALLIC, 0.25, bare) * (1.0 - max(soot * 0.8, wall * 0.6)); sp = mix(sp, 0.06, max(soot * 0.8, wall)); cer *= 1.0 - max(soot, wall);
		EMISSION = EMISSION * (1.0 - soot) * (1.0 - bare) * (1.0 - wall) + (bio > 0.5 ? vec3(0.10, 0.85, 2.0) : foe > 0.5 ? vec3(1.1, 0.42, 1.9) : vec3(1.9, 0.55, 0.10)) * glow * 1.6;
	}
#endif
	if (bio > 0.5) { ALBEDO *= 0.34; EMISSION += ALBEDO * (0.05 + pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * vec3(0.5, 1.0, 1.6)); }   // Build 102：沉在黑暗裡，只留一圈冷藍輪廓
	SPECULAR = sp;   // Build 79：彈孔、焦黑、破口、餘燼
	CLEARCOAT = max(clearcoat, cer * 0.7); CLEARCOAT_ROUGHNESS = mix(0.2, 0.06, cer);
	if (lod_view > 0.5) { vec3 h = fract(sin(vec3(v_id, v_id + 7.0, v_id + 13.0) * 0.137) * 43758.5); ALBEDO = h * 0.7 + 0.1; EMISSION = ALBEDO * 0.25; METALLIC = 0.0; }
}
