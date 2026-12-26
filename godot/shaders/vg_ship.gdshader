shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// 虛擬幾何艦體（Build 51）：每個實例＝一個叢集；頂點由貼圖抓取。INSTANCE_CUSTOM＝（第一個角, 三角形數, 種子, 損傷）
uniform sampler2D vg_verts : filter_nearest, repeat_disable;
uniform sampler2D vg_corners : filter_nearest, repeat_disable;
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
varying float v_dmg;
varying flat float v_id;
varying vec4 v_col;
varying vec3 v_lp;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform float near_k = 1.0;      // 近距離細節強度（0＝關）
uniform float near_style = 0.0;  // 0 裝甲、1 軍團甲殼
varying vec3 v_ln;
#include "res://shaders/near.gdshaderinc"

vec3 un_oct(float f) { float a = floor(f / 4096.0), b = f - a * 4096.0; vec2 p = vec2(a, b) / 4095.0 * 2.0 - 1.0; vec3 n = vec3(p, 1.0 - abs(p.x) - abs(p.y)); if (n.z < 0.0) n.xy = (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0); return normalize(n); }

void vertex() {
	int c0 = int(INSTANCE_CUSTOM.x + 0.5), k = VERTEX_ID, n = int(INSTANCE_CUSTOM.y + 0.5) * 3;
	k = min(k, n - 1);   // 不足 128 個三角形的叢集：多餘的頂點收成一點
	if (VERTEX_ID >= n) k = 0;
	else { int m = k % 3; if (m == 1) k += 1; else if (m == 2) k -= 1; }   // glTF 逆時針 → Godot 順時針
	int ci = c0 + k, vi = int(texelFetch(vg_corners, ivec2(ci & 4095, ci >> 12), 0).r + 0.5);
	ivec2 t = ivec2((vi & 2047) * 2, vi >> 11);
	vec4 a = texelFetch(vg_verts, t, 0), b = texelFetch(vg_verts, t + ivec2(1, 0), 0);
	v_lp = a.xyz * length(MODEL_MATRIX[0].xyz);
	VERTEX = a.xyz; NORMAL = un_oct(a.w); UV = b.xy; v_ln = NORMAL;
	float r = floor(b.z / 65536.0), g = floor((b.z - r * 65536.0) / 256.0);
	v_col = vec4(vec3(r, g, b.z - r * 65536.0 - g * 256.0) / 255.0, b.w);
	v_seed = INSTANCE_CUSTOM.z; v_dmg = INSTANCE_CUSTOM.w; v_id = INSTANCE_CUSTOM.x;
}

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
	if (v_dmg > 0.02) {   // Build 56：0～1 焦痕→熔融裂縫→大片燃燒；1～2 瀕死（燈光閃滅、內部透光）
		vec3 pl = v_lp + v_seed * 37.0; vec4 s1 = texture(detail_tex, pl.xz * 0.030 + pl.y * 0.021), s2 = texture(detail_tex, pl.zy * 0.017 + pl.x * 0.023);
		float k = min(v_dmg, 1.0), n = s1.a * 0.55 + s2.b * 0.45, a0 = (1.0 - k) * 0.62 + 0.18, scorch = smoothstep(a0, a0 + 0.18, n);
		float ridge = 1.0 - abs(s2.a * 2.0 - 1.0), crack = smoothstep(0.965, 1.0, ridge + s1.r * 0.03) * smoothstep(0.30, 0.75, k), b0 = (1.0 - k) * 0.55 + 0.52, core = smoothstep(b0, b0 + 0.18, n + s1.g * 0.05) * smoothstep(0.45, 0.9, k);
		float die = max(v_dmg - 1.0, 0.0), fl = step(0.45, fract(sin(floor(TIME * 17.0) + floor(pl.z * 0.35) * 3.1) * 43758.5));
		ALBEDO *= 1.0 - scorch * 0.86; ROUGHNESS = mix(ROUGHNESS, 0.95, scorch); METALLIC *= 1.0 - scorch * 0.7;
		EMISSION *= die > 0.001 ? fl * (1.0 - die * 0.85) : 1.0 - scorch * 0.5;
		EMISSION += vec3(2.1, 0.46, 0.07) * (crack * 1.1 + core * 0.6 * (sin(TIME * 6.0 + pl.z * 0.9 + n * 20.0) * 0.3 + 0.7)) * 0.9 + vec3(3.0, 1.1, 0.3) * die * smoothstep(0.42, 0.75, s2.b) * (sin(TIME * 23.0 + pl.z * 0.5) * 0.4 + 0.6);
	}
	CLEARCOAT = max(clearcoat, cer * 0.7); CLEARCOAT_ROUGHNESS = mix(0.2, 0.06, cer);
	if (lod_view > 0.5) { vec3 h = fract(sin(vec3(v_id, v_id + 7.0, v_id + 13.0) * 0.137) * 43758.5); ALBEDO = h * 0.7 + 0.1; EMISSION = ALBEDO * 0.25; METALLIC = 0.0; }
}
