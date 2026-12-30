shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// 斷面（Build 79 重寫；對應網頁 nodes.js 的 breakMaterial，兩邊公式要一起改）：
// 船艙剖面——水平甲板＋交錯的隔艙，艙室往內凹、幾乎全黑；少數艙室還在燒、甲板邊緣燒紅，各自在不同時間熄滅
uniform float burn_override = 0.0;   // 1＝剛斷裂 → 0＝冷卻
uniform vec3 ember_color = vec3(1.0, 0.28, 0.05);   // 聯軍橘、軍團紫
uniform float ship_len = 20.0;       // 整艘船長（模型單位）
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
instance uniform vec3 c_off;
instance uniform float c_dmg;        // 與外殼同一個網格節點，這裡用不到
#include "res://shaders/damage.gdshaderinc"
varying vec3 v_p;
varying vec3 v_n;
float h2(vec2 p) { p = fract(p * vec2(0.1031, 0.1137)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.31 + p.y); }
// 回傳 (骨架, 艙室亂數, 骨架亂數)
vec3 decks(vec2 q, float aa) {
	float row = floor(q.y), x = q.x * 0.45 + h2(vec2(row, 3.0)) * 7.0, col = floor(x); vec2 f = abs(vec2(fract(x), fract(q.y)) - 0.5);
	float d = smoothstep(0.36 - aa, 0.42 + aa, f.y), w = smoothstep(0.45 - aa * 0.5, 0.475 + aa * 0.5, f.x) * step(0.3, h2(vec2(col, row + 9.0))); return vec3(max(d, w), h2(vec2(col, row)), h2(vec2(col + 5.0, floor(q.y + 0.5))));
}
void vertex() { v_p = VERTEX + c_off; v_n = NORMAL; }
void fragment() {
	float K = 64.0 / ship_len; vec3 ray = hull_ray(VERTEX, v_p), fw = fwidth(v_p) * K; float px = max(fw.x, max(fw.y, fw.z)), b = clamp(burn_override, 0.0, 1.0), far = smoothstep(0.35, 1.1, px);
	vec2 pq = vec2(v_p.x + v_p.z * 0.7, v_p.y) * K;   // 縱深也算進去：朝側面的斷面才有艙室格線
	vec4 s = texture(detail_tex, pq * 0.045), s2 = texture(detail_tex, pq * 0.16 + v_p.z * K * 0.05); vec2 q = pq + (s.ab - 0.5) * 1.1;   // 被扯歪的骨架
	vec3 a = decks(q, px * 0.6), c = decks(q + vec2(ray.x + ray.z * 0.7, ray.y) * 0.9, px * 0.6);   // 表面一層、往內 0.9 格再一層
	vec3 nn = normalize(v_n); float rk = (1.0 - smoothstep(0.08, 0.30, px * 0.8)) * smoothstep(0.50, 0.57, s.b * 0.7 + s2.a * 0.3); vec4 rm = rk > 0.001 ? rooms(v_p * 24.0 / ship_len + (s.abr - 0.5) * 0.30, ray + (FRONT_FACING ? -nn : nn), nn, TIME, clamp(b * 1.4 - 0.4, 0.0, 1.0)) : vec4(0.0, 0.0, 0.0, 1.0); float hole = rk * (1.0 - rm.w);   // build 93：斷面零散幾處看得進艙室；鋪滿會像磚牆
	float fire = smoothstep(0.80, 0.86, c.y) * clamp(b * 2.2 - c.y * 6.0 + 4.6, 0.0, 1.0), edge = smoothstep(0.56, 0.80, s2.a * 0.6 + s.b * 0.5) * b * b;
	float bar = mix(max(a.x, c.x * 0.45), 0.35, far); ALBEDO = vec3(0.075, 0.070, 0.066) * bar * (0.6 + 0.8 * s2.r) + 0.004; ALBEDO = mix(ALBEDO, vec3(0.085, 0.080, 0.075) * rm.x * (0.6 + 0.6 * s2.r), hole); ROUGHNESS = 0.85; METALLIC = 0.35 * bar;
	float g = mix(mix(a.x * edge * 1.1 + (1.0 - a.x) * (1.0 - c.x) * fire * (0.05 + 0.85 * smoothstep(0.42, 0.74, s2.a * 0.5 + s2.b * 0.5)), rm.y * b * 0.62 * smoothstep(0.40, 0.62, s.a) + edge * rm.w * 0.5, hole), 0.20 * b * b, far) * (0.85 + 0.15 * sin(TIME * 6.0 + c.y * 40.0));
	EMISSION = mix(ember_color * vec3(1.0, 0.55, 0.5), mix(ember_color, vec3(1.0, 0.8, 0.6), 0.18), smoothstep(0.2, 1.0, g)) * g + vec3(1.0, 0.86, 0.66) * rm.z * hole * 0.6;
}
