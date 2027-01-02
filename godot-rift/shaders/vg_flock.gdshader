shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled, fog_disabled;
// 天上的蟲（虛擬幾何）：和地面同一套模型與色票，材質簡化；遠處自己融進天色。INSTANCE_CUSTOM＝（第一個角, 三角形數, 相位, 品種）
// 頂點色 r＝色票、g＝發光、b＝明暗、a＝部位（tools-src/rift/flock.py）
uniform sampler2D vg_verts : filter_nearest, repeat_disable;
uniform sampler2D vg_corners : filter_nearest, repeat_disable;
uniform vec3 pal[48];
uniform vec3 king_pos = vec3(0.0, 210.0, -700.0);
uniform float gather = 0.0;
uniform float burn = 0.0;
uniform vec3 haze = vec3(0.080, 0.022, 0.022);
varying vec3 v_o; varying flat vec4 v_c; varying flat float v_kd; varying float v_d;
vec3 un_oct(float f) { float a = floor(f / 4096.0), b = f - a * 4096.0; vec2 p = vec2(a, b) / 4095.0 * 2.0 - 1.0; vec3 n = vec3(p, 1.0 - abs(p.x) - abs(p.y)); if (n.z < 0.0) n.xy = (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0); return normalize(n); }
void vertex() {
	int c0 = int(INSTANCE_CUSTOM.x), k = VERTEX_ID, n = int(INSTANCE_CUSTOM.y + 0.5) * 3; if (VERTEX_ID >= n) k = 0; else { int m = k % 3; if (m == 1) k += 1; else if (m == 2) k -= 1; }
	int ci = c0 + k, vi = int(texelFetch(vg_corners, ivec2(ci & 4095, ci >> 12), 0).r); ivec2 t = ivec2((vi & 2047) * 2, vi >> 11); vec4 a = texelFetch(vg_verts, t, 0), b = texelFetch(vg_verts, t + ivec2(1, 0), 0); float q = b.z;
	vec3 p = a.xyz; v_c = vec4(floor(q / 65536.0) / 255.0, mod(floor(q / 256.0), 256.0) / 255.0, mod(q, 256.0) / 255.0, b.w); float part = floor(v_c.a * 8.0), ph = INSTANCE_CUSTOM.z * 30.0, w = clamp(length(p.xz) * 1.5 - 0.1, 0.0, 1.0);
	if (part > 0.5 && part < 1.5) p.y += sin(TIME * 50.0 + ph) * w * w * 0.24; else if (part > 1.5 && part < 2.5) p.x *= 1.0 + 0.10 * sin(TIME * 3.0 + ph); else if (part > 2.5 && part < 3.5) { p.z -= 0.10 * w; p.y += 0.05 * w * sin(TIME * 2.0 + ph + p.z * 6.0); }   // 膜翅振動、甲翅開合、腳往後收
	VERTEX = p; NORMAL = un_oct(a.w); v_o = p; v_kd = INSTANCE_CUSTOM.w; v_d = length((MODELVIEW_MATRIX * vec4(p, 1.0)).xyz);
}
void fragment() {
	int id = int(v_c.r * 16.0); float part = floor(v_c.a * 8.0), gl = v_c.g, f = 1.0 - exp(-v_d * 0.0024); vec3 c = pal[int(v_kd + 0.5) * 8 + id];
	if (part > 0.5 && part < 1.5) { ivec2 q = ivec2(FRAGCOORD.xy); if (((q.x + q.y) & 1) == 0) discard; }
	float l = dot(c, vec3(0.3, 0.59, 0.11)); ALBEDO = mix(vec3(l), c, 0.6) * 0.42 * v_c.b * 1.25 * (1.0 - f); ROUGHNESS = id == 4 ? 0.15 : 0.42; SPECULAR = 0.5 * (1.0 - f); NORMAL = FRONT_FACING ? NORMAL : -NORMAL; BACKLIGHT = (part > 0.5 && part < 1.5 ? vec3(0.45, 0.16, 0.10) : vec3(0.0)) * (1.0 - f);
	EMISSION = haze * f + c * gl * (id == 4 ? 0.38 : 1.0) * (1.0 - f * 0.55) + pal[int(v_kd + 0.5) * 8 + 4] * (id == 4 ? 0.06 : 0.0); if (burn > 0.0) EMISSION += vec3(1.0, 0.3, 0.05) * burn * 2.0;
}
