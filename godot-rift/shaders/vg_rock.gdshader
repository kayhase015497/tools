shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/pbr.gdshaderinc"
// 虛擬幾何岩石（R26）：每個實例＝一個叢集，頂點由貼圖抓取；外觀與 rift_prop.gdshader 的岩石同一套（改一邊要改兩邊）。INSTANCE_CUSTOM＝（第一個角, 三角形數, 種子, 0）
uniform sampler2D vg_verts : filter_nearest, repeat_disable;
uniform sampler2D vg_corners : filter_nearest, repeat_disable;
uniform vec3 dust = vec3(0.23, 0.15, 0.12);
uniform vec3 t_rock = vec3(0.36, 0.33, 0.33);
uniform float moss = 0.0;
varying vec3 v_w; varying vec3 v_n; varying float v_ao;
vec3 un_oct(float f) { float a = floor(f / 4096.0), b = f - a * 4096.0; vec2 p = vec2(a, b) / 4095.0 * 2.0 - 1.0; vec3 n = vec3(p, 1.0 - abs(p.x) - abs(p.y)); if (n.z < 0.0) n.xy = (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0); return normalize(n); }
void vertex() {
	int c0 = int(INSTANCE_CUSTOM.x), k = VERTEX_ID, n = int(INSTANCE_CUSTOM.y + 0.5) * 3;
	if (VERTEX_ID >= n) k = 0;
	else { int m = k % 3; if (m == 1) k += 1; else if (m == 2) k -= 1; }
	int ci = c0 + k, vi = int(texelFetch(vg_corners, ivec2(ci & 4095, ci >> 12), 0).r); ivec2 t = ivec2((vi & 2047) * 2, vi >> 11);
	vec4 a = texelFetch(vg_verts, t, 0), b = texelFetch(vg_verts, t + ivec2(1, 0), 0);
	VERTEX = a.xyz; NORMAL = un_oct(a.w); v_ao = b.w; v_w = (MODEL_MATRIX * vec4(a.xyz, 1.0)).xyz; v_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec3 n = normalize(v_n); float d = length(VERTEX);
	{
		Surf s = surf(v_w * 0.30, n, 1.0), b = surf(v_w * 0.07 + 3.0, n, 1.0); vec3 c = tint(s.c * mix(0.6, 1.3, b.h), t_rock, 0.6); vec3 nn = normalize(n + s.dn * 1.1 + b.dn * 0.8);
		float mk = moss * smoothstep(0.35, 0.8, nn.y + s.h * 0.35 - 0.1); if (moss > 0.0) { Surf g = surf(v_w * 0.5, n, 3.0); c = mix(c, tint(g.c, vec3(0.10, 0.26, 0.20), 0.35), mk); } else c = mix(c, dust * (0.5 + 0.6 * s.h), 0.55 * smoothstep(0.55, 0.95, nn.y));
		ALBEDO = c * mix(0.7, 1.1, s.cav * 0.5); ROUGHNESS = mix(clamp(s.r, 0.5, 1.0), 0.95, mk); SPECULAR = 0.4; NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz); AO = mix(0.6, 1.0, min(s.cav, 1.0));
		ALBEDO *= mix(0.45, 1.0, v_ao); AO *= v_ao;
	}
}
