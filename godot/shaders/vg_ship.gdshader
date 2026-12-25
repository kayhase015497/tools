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

vec3 un_oct(float f) { float a = floor(f / 4096.0), b = f - a * 4096.0; vec2 p = vec2(a, b) / 4095.0 * 2.0 - 1.0; vec3 n = vec3(p, 1.0 - abs(p.x) - abs(p.y)); if (n.z < 0.0) n.xy = (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0); return normalize(n); }

void vertex() {
	int c0 = int(INSTANCE_CUSTOM.x + 0.5), k = VERTEX_ID, n = int(INSTANCE_CUSTOM.y + 0.5) * 3;
	k = min(k, n - 1);   // 不足 128 個三角形的叢集：多餘的頂點收成一點
	if (VERTEX_ID >= n) k = 0;
	else { int m = k % 3; if (m == 1) k += 1; else if (m == 2) k -= 1; }   // glTF 逆時針 → Godot 順時針
	int ci = c0 + k, vi = int(texelFetch(vg_corners, ivec2(ci & 4095, ci >> 12), 0).r + 0.5);
	ivec2 t = ivec2((vi & 2047) * 2, vi >> 11);
	vec4 a = texelFetch(vg_verts, t, 0), b = texelFetch(vg_verts, t + ivec2(1, 0), 0);
	VERTEX = a.xyz; NORMAL = un_oct(a.w); UV = b.xy;
	float r = floor(b.z / 65536.0), g = floor((b.z - r * 65536.0) / 256.0);
	v_col = vec4(vec3(r, g, b.z - r * 65536.0 - g * 256.0) / 255.0, b.w);
	v_seed = INSTANCE_CUSTOM.z; v_dmg = INSTANCE_CUSTOM.w; v_id = INSTANCE_CUSTOM.x;
}

void fragment() {
	vec4 al = texture(albedo_tex, UV) * albedo_color;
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
	CLEARCOAT = clearcoat; CLEARCOAT_ROUGHNESS = 0.2;
	if (lod_view > 0.5) { vec3 h = fract(sin(vec3(v_id, v_id + 7.0, v_id + 13.0) * 0.137) * 43758.5); ALBEDO = h * 0.7 + 0.1; EMISSION = ALBEDO * 0.25; METALLIC = 0.0; }
}
