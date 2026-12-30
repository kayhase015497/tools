shader_type spatial;
#define CUT
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// 艦體內部骨架（Build 89；對應網頁 hull-damage.js 的 gutsMaterial，兩邊公式要一起改）：甲板、隔艙、樑柱，跟船殼讀同一份遮罩。
// 頂點色 R＝耐炸（樑比板多撐一截，所以缺口裡會伸出樑）、G＝每塊亂數、B＝深度
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
instance uniform float c_dmg = 0.0;    // 碎塊用（完整艦走 INSTANCE_CUSTOM.x）
instance uniform float c_clip = 0.0;   // 每個斷口兩位元：1＝留正面、2＝留背面
#include "res://shaders/damage.gdshaderinc"
varying vec3 v_p;
varying vec3 v_c;
varying vec3 v_n;
varying flat float v_d;
uniform float to_model = 1.0;
void vertex() {
	v_n = NORMAL; v_p = VERTEX * to_model; v_c = COLOR.rgb; v_d = c_dmg > 0.0 ? c_dmg : INSTANCE_CUSTOM.x;
	// build 92：離破口遠的整片在頂點階段就收成一點，不再逐像素丟棄。CUSTOM0＝這一片的中心，遮罩 A＝破口附近
	float s0 = floor(v_d / 4.0); int row = int(s0 - step(256.0, s0) * 256.0 + 0.5); vec4 I = texelFetch(dmg_tex, ivec2(24, row), 0), O = texelFetch(dmg_tex, ivec2(25, row), 0);
	vec3 g = (CUSTOM0.xyz * to_model - O.xyz) * O.w; float l = max(I.x - 1.0, 0.0);   // 自己在破口附近，或前後左右兩格內有缺口
	if (I.x < 0.5 || carve_at(g, l).a + carve_at(g + vec3(2.0, 0.0, 0.0), l).r + carve_at(g - vec3(2.0, 0.0, 0.0), l).r + carve_at(g + vec3(0.0, 0.0, 2.0), l).r + carve_at(g - vec3(0.0, 0.0, 2.0), l).r < 0.004) VERTEX = vec3(0.0);
}
void fragment() {
	float s0 = floor(v_d / 4.0), d = v_d - s0 * 4.0, foe = step(256.0, s0); int row = int(s0 - foe * 256.0 + 0.5); vec4 I = texelFetch(dmg_tex, ivec2(24, row), 0), O = texelFetch(dmg_tex, ivec2(25, row), 0);
	vec3 fw = fwidth(v_p), g = (v_p - O.xyz) * O.w; float px = max(fw.x, max(fw.y, fw.z)), L = max(log2(px * O.w * 90.0), 0.0); vec4 C = carve_at(g, max(I.x - 1.0, 0.0));
	float e = tear_at(g + v_c.g * 3.0, C.x, detail_tex, L, 0.55) - (v_c.r * 0.95 + 0.18);
	if (I.x < 0.5 || C.b < 0.03 || (C.x > 0.004 && e >= 0.0) || (I.w > 0.5 && clamp(d - 2.0, 0.0, 1.0) * 1.2 >= v_c.g + 0.05)) discard;
	if (c_clip > 0.5) { float c = floor(c_clip + 0.5); for (int i = 0; i < 3; i++) { float q = floor(c / 4.0), b = c - q * 4.0; c = q; if (b < 0.5) continue; vec3 a = texelFetch(dmg_tex, ivec2(16 + i * 2, row), 0).xyz, nn = texelFetch(dmg_tex, ivec2(17 + i * 2, row), 0).yzw; float sd = dot(v_p - a, nn); if ((b < 1.5) != (sd > 0.0)) discard; } }
	vec4 n1 = textureLod(detail_tex, g.xz * 0.7 + g.y * 0.53, L); float open = smoothstep(0.02, 0.45, C.x), soot = max(smoothstep(-1.3, -0.1, e), C.b * 0.7), rib = smoothstep(0.40, 0.46, abs(fract((g.x + g.z) * 3.0) - 0.5)) * (1.0 - v_c.r) * (1.0 - smoothstep(0.1, 0.5, px * O.w * 3.0));
	// build 93：板子上看得進艙室；樑、隔牆、太遠都是 0
	float T = dmg_now, live = d < 2.0 ? 1.0 : clamp(3.0 - d, 0.0, 1.0) * 0.7 + 0.3; vec3 nn = normalize(v_n); float rk = step(v_c.r, 0.5) * (1.0 - smoothstep(0.03, 0.12, px * O.w)); vec4 rm = rk > 0.001 ? rooms(g, hull_ray(VERTEX, v_p) + (FRONT_FACING ? -nn : nn), nn, T, live) : vec4(0.0, 0.0, 0.0, 1.0); float hole = rk * (1.0 - rm.w);
	ALBEDO = mix(vec3(0.115, 0.105, 0.098), foe > 0.5 ? vec3(0.15, 0.12, 0.17) : vec3(0.20, 0.19, 0.18), v_c.r) * (n1.r * 0.8 + 0.6) * (1.0 - rib * 0.45) * (1.0 - soot * 0.82); ALBEDO = mix(ALBEDO, (foe > 0.5 ? vec3(0.12, 0.10, 0.16) : vec3(0.17, 0.165, 0.155)) * rm.x * (1.0 - soot * 0.55), hole); ROUGHNESS = 0.8; METALLIC = 0.35;
	// 艙內還在燒：火光在各艙室間明滅；偶爾整個艙室被電弧照亮
	float room = h3(floor(g * vec3(1.1, 1.6, 0.8) + 20.0));
	float burn = smoothstep(0.30, 0.72, textureLod(detail_tex, g.zy * 0.085 + g.x * 0.06 + vec2(T * 0.012, T * -0.02), max(L - 1.0, 0.0)).b) * (room * 0.75 + 0.25) * (n1.r * 0.7 + 0.45) * (1.0 - rib * 0.5) * (1.0 - soot * 0.55) * (0.75 + 0.25 * sin(T * (room * 5.0 + 5.0) + room * 40.0));
	float rim = smoothstep(mix(-0.13, -0.35, v_c.r), -0.02, e) * smoothstep(0.4, 0.62, n1.b), heat = exp(-max(T - I.z, 0.0) / 14.0) * 0.75 + 0.25, zap = step(0.93, fract(sin(floor(T * 16.0) * 12.99 + floor(room * 13.0) * 78.2) * 43758.5));
	EMISSION = ((foe > 0.5 ? vec3(0.95, 0.32, 1.7) : vec3(1.7, 0.46, 0.07)) * (mix(burn * 0.85 * open, rm.y * 0.95 * smoothstep(0.0, 0.25, C.b) + burn * open * rm.x * 0.45, hole) + rim) * heat + (foe > 0.5 ? vec3(0.6, 0.3, 1.3) : vec3(0.35, 0.65, 1.3)) * zap * open * mix(n1.r * 0.5 + 0.25, rm.x * 0.8, hole) + (foe > 0.5 ? vec3(0.62, 0.42, 1.25) : vec3(1.0, 0.86, 0.62)) * rm.z * hole * 0.75) * live * 1.05;
}
