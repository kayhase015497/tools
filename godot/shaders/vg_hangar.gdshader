shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx, ambient_light_disabled;
// 機庫的虛擬幾何版（Build 82）：頂點由貼圖抓取，表面與 hangar.gdshader 相同
uniform sampler2D vg_verts : filter_nearest, repeat_disable;
uniform sampler2D vg_corners : filter_nearest, repeat_disable;
#include "res://shaders/hangar_surface.gdshaderinc"

vec3 un_oct(float f) { float a = floor(f / 4096.0), b = f - a * 4096.0; vec2 p = vec2(a, b) / 4095.0 * 2.0 - 1.0; vec3 n = vec3(p, 1.0 - abs(p.x) - abs(p.y)); if (n.z < 0.0) n.xy = (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0); return normalize(n); }

void vertex() {
	int c0 = int(INSTANCE_CUSTOM.x + 0.5), k = VERTEX_ID, n = int(INSTANCE_CUSTOM.y + 0.5) * 3;
	k = min(k, n - 1);   // 不足 128 個三角形的叢集：多餘的頂點收成一點
	if (VERTEX_ID >= n) k = 0;
	else { int m = k % 3; if (m == 1) k += 1; else if (m == 2) k -= 1; }   // glTF 逆時針 → Godot 順時針
	int ci = c0 + k, vi = int(texelFetch(vg_corners, ivec2(ci & 4095, ci >> 12), 0).r + 0.5);
	ivec2 t = ivec2((vi & 2047) * 2, vi >> 11);
	vec4 a = texelFetch(vg_verts, t, 0), b = texelFetch(vg_verts, t + ivec2(1, 0), 0);
	VERTEX = a.xyz; NORMAL = un_oct(a.w); UV = b.xy; v_p = VERTEX; v_n = NORMAL;
	float r = floor(b.z / 65536.0), g = floor((b.z - r * 65536.0) / 256.0);
	v_c = vec4(vec3(r, g, b.z - r * 65536.0 - g * 256.0) / 255.0, b.w);
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_r = rail(v_w - hg_root.xyz); v_rn = rail(normalize(mat3(MODEL_MATRIX) * NORMAL));
	if (kind == 4) VERTEX += NORMAL * 0.006;
}
