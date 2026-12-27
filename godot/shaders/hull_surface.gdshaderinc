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
	if (v_dmg > 0.001) hull_damage(v_mp, normalize(v_ln), hr, max(fm.x, max(fm.y, fm.z)), v_dmg, detail_tex, TIME, ALBEDO, ROUGHNESS, METALLIC, EMISSION, sp);
	SPECULAR = sp;   // Build 79：彈孔、焦黑、破口、餘燼
	CLEARCOAT = max(clearcoat, cer * 0.7); CLEARCOAT_ROUGHNESS = mix(0.2, 0.06, cer);
	if (lod_view > 0.5) { vec3 h = fract(sin(vec3(v_id, v_id + 7.0, v_id + 13.0) * 0.137) * 43758.5); ALBEDO = h * 0.7 + 0.1; EMISSION = ALBEDO * 0.25; METALLIC = 0.0; }
}
