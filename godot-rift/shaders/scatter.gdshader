shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/pbr.gdshaderinc"
// 地表細節（R15、R16）：一批固定數量的草叢或小石，位置跟著鏡頭環繞重複，高度從高度圖讀；CPU 每幀零成本
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform sampler2D mask_tex : filter_linear, repeat_disable;
uniform float span = 84.0;
uniform int kind = 0;              // 0 草 1 小石 2 蕨
uniform vec3 col_a = vec3(0.010, 0.036, 0.022);
uniform vec3 col_b = vec3(0.050, 0.155, 0.075);
uniform float density = 1.0;
uniform float water = -99.0;
uniform vec3 t_rock = vec3(0.5);
uniform vec3 foot = vec3(0.0);     // 玩家位置：草被踩開
varying float v_h; varying flat float v_r; varying vec3 v_w; varying vec3 v_n;
const vec2 ORG = vec2(-384.0, -672.0), SZ = vec2(768.0, 1536.0);
float hh(vec2 p) { return textureLod(height_tex, (p - ORG) / SZ, 0.0).r; }
void vertex() {
	vec3 b = MODEL_MATRIX[3].xyz; vec2 cam = CAMERA_POSITION_WORLD.xz, p = b.xz + span * floor((cam - b.xz) / span + 0.5); float y = hh(p), e = 0.6; vec3 n = normalize(vec3(hh(p - vec2(e, 0)) - hh(p + vec2(e, 0)), 2.0 * e, hh(p - vec2(0, e)) - hh(p + vec2(0, e)))); vec4 m = textureLod(mask_tex, (p - ORG) / SZ, 0.0);
	float r = rh(p * 0.731 + 3.1), r2 = rh(p * 1.37 + 9.0), ds = distance(p, cam), edge = smoothstep(span * 0.49, span * 0.36, ds), want = kind != 1 ? m.r * (kind == 2 ? smoothstep(0.45, 0.75, rn(p * 0.09 + 5.0)) : 1.0) : 0.25 + 0.75 * m.a, k = edge * step(r, want * density) * step(water + 0.12, y) * smoothstep(0.62, 0.78, n.y); v_r = r2;
	vec3 v = mat3(MODEL_MATRIX) * VERTEX;
	if (kind != 1) { float hgt = 0.55 + 0.75 * r2 + 0.35 * rn(p * 0.12); v *= vec3(1.0, hgt, 1.0) * k; float q = UV.y * UV.y; vec2 wd = vec2(sin(TIME * 1.5 + p.x * 0.17 + p.y * 0.11), cos(TIME * 1.2 + p.y * 0.19)) * (0.10 + 0.12 * rn(p * 0.05 + TIME * 0.25)); vec2 aw = p - foot.xz; float al = length(aw); wd += aw / max(al, 0.1) * 0.45 * smoothstep(1.7, 0.3, al); v.xz += wd * q; v.y -= dot(wd, wd) * q * 0.5; }
	else v *= k * mix(0.35, 1.9, r2 * r2 * r2);
	v_h = UV.y; vec3 w = vec3(p.x, y - 0.03, p.y) + v; v_w = w; v_n = kind != 1 ? n : normalize(mat3(MODEL_MATRIX) * NORMAL); VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}
void fragment() {
	if (kind != 1) { vec3 c = mix(col_a, col_b, v_h * (0.55 + 0.6 * v_r)); if (kind == 2) c = mix(vec3(0.006, 0.040, 0.036), vec3(0.035, 0.150, 0.110), v_h * (0.5 + 0.7 * v_r)); ALBEDO = c; ROUGHNESS = 0.8; SPECULAR = 0.08; BACKLIGHT = c * 0.6; AO = mix(0.35, 1.0, v_h); NORMAL = normalize((VIEW_MATRIX * vec4(v_n, 0.0)).xyz + NORMAL * 0.25); }
	else { vec3 n = normalize(v_n); Surf s = surf(v_w * 0.9, n, 1.0); ALBEDO = tint(s.c * (0.6 + 0.7 * v_r), t_rock, 0.6); ROUGHNESS = 0.9; NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + s.dn), 0.0)).xyz); }
}
