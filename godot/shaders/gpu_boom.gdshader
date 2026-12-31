shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// FxCore 爆炸（Build 50）：tools-src/fx/sim_explosion.py 的流體模擬序列圖（R 左光、G 上光、B 熱度、A 不透明度；6×6 格兩套）。
// 比網頁版多：艦體交界柔化、用熱度梯度推動的細節擾動（近看不糊）、火光照亮自己的煙。
// 矩陣當資料：原點＝位置、x 軸＝速度、y 軸＝(出生, 壽命, 阻力)、z 軸＝(半徑, 旋轉, 套別＋陣營×10)；COLOR.r＝亮度
uniform float now = 0.0;
uniform vec3 smoke_tint = vec3(1.0);   // 裂谷的紅色環境光
global uniform float soft_k;   // 柔邊開關（設定選單）
uniform vec3 sun_dir = vec3(0.5, 0.7, 0.4);
uniform sampler2D atlas_a : filter_linear_mipmap, repeat_disable;
uniform sampler2D atlas_b : filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying vec2 v_u;
varying vec4 v_d;   // 進度、旋轉、套別、陣營
varying float v_amp;
varying vec3 v_sun;
varying float v_z;
varying float v_r;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void vertex() {
	vec3 P = MODEL_MATRIX[3].xyz, V = MODEL_MATRIX[0].xyz, T = MODEL_MATRIX[1].xyz, S = MODEL_MATRIX[2].xyz;
	float age = now - T.x, a = clamp(age / max(T.y, 1e-4), 0.0, 1.0), tr = T.z > 0.001 ? (1.0 - exp(-T.z * age)) / T.z : age;
	vec4 mv = VIEW_MATRIX * vec4(P + V * tr, 1.0);
	float s = min(S.x * (1.0 + a * 0.22), 2.4 * max(1.0, -mv.z) / abs(PROJECTION_MATRIX[1][1]));
	mv.xy += VERTEX.xy * s * 2.0;
	float st = floor(S.z / 10.0);
	v_u = VERTEX.xy; v_d = vec4(a, S.y, S.z - st * 10.0, st); v_amp = COLOR.r; v_z = mv.z; v_r = S.x;
	v_sun = (VIEW_MATRIX * vec4(normalize(sun_dir), 0.0)).xyz;
	POSITION = (age < 0.0 || age > T.y) ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * mv;
}

vec2 cell(float i, vec2 p) { return (vec2(mod(i, 6.0), floor(i / 6.0)) + vec2(p.x, 1.0 - p.y)) / 6.0; }

void fragment() {
	float c = cos(v_d.y), s = sin(v_d.y);
	vec2 p = vec2(v_u.x * c + v_u.y * s, v_u.y * c - v_u.x * s) + 0.5;
	vec3 l = vec3(v_sun.x * c + v_sun.y * s, v_sun.y * c - v_sun.x * s, v_sun.z);
	vec2 w = vec2(vn(p * 19.0 + v_d.y), vn(p * 19.0 + 7.7 + v_d.y)) - 0.5;   // 細節擾動：把序列圖的像素邊界打散成翻捲的細紋
	p += w * 0.016 * smoothstep(0.0, 0.2, v_d.x);
	if (p.x < 0.004 || p.x > 0.996 || p.y < 0.004 || p.y > 0.996) discard;
	float f = pow(v_d.x, 0.80) * 34.99, f0 = floor(f), k = f - f0;
	vec2 u0 = cell(f0, p), u1 = cell(min(f0 + 1.0, 35.0), p), dx = dFdx(p) / 6.0, dy = dFdy(p) / 6.0;
	vec4 t = v_d.z > 0.5 ? mix(textureGrad(atlas_b, u0, dx, dy), textureGrad(atlas_b, u1, dx, dy), k) : mix(textureGrad(atlas_a, u0, dx, dy), textureGrad(atlas_a, u1, dx, dy), k);
	float lx = mix((1.0 - t.r) * 0.9 + 0.05, t.r, smoothstep(0.35, -0.35, l.x)), ly = mix((1.0 - t.g) * 0.9 + 0.05, t.g, smoothstep(-0.35, 0.35, l.y)), wz = max(l.z, 0.0);
	float lit = lx * l.x * l.x + ly * l.y * l.y + (t.r + t.g) * 0.5 * wz * wz + 0.02;
	float fade = 1.0 - smoothstep(0.62, 1.0, v_d.x), al = t.a * fade, grit = 0.80 + 0.45 * vn(p * 46.0 - v_d.x * 5.0);
	float hot = max(t.b - 0.025, 0.0) * 1.28 * smoothstep(0.01, 0.08, t.a) * mix(1.0, grit, 0.55);
	float pur = v_d.w > 1.5 ? smoothstep(0.05, 0.30, v_d.x) : clamp(v_d.w, 0.0, 1.0);
	vec3 orange = vec3(hot * 2.9, pow(hot, 1.75) * 1.75, pow(hot, 3.0) * 1.05), violet = vec3(pow(hot, 1.35) * 1.9, pow(hot, 2.5) * 1.15, hot * 3.0);
	vec3 fire = mix(orange, violet, pur) * v_amp * 1.45;
	vec3 smoke = mix(vec3(0.062, 0.054, 0.050), vec3(0.052, 0.042, 0.072), pur) * (vec3(1.0, 0.92, 0.80) * lit * 2.3 + vec3(0.10, 0.14, 0.24)) * grit;
	smoke += fire * 0.06 * (1.0 - v_d.x);   // 火光映在自己的煙上
	float z = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float soft = mix(1.0, clamp((v_z - vp.z / vp.w) / (v_r * 0.35), 0.0, 1.0), soft_k);
	ALBEDO = (smoke * smoke_tint * al + fire * fade) * soft;
	ALPHA = al * soft;
}
