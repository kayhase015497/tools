shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 空氣中的東西（R57、R58）：固定數量的小點跟著鏡頭環繞重複，CPU 零成本。kind 0 平原的灰與火星、1 森林的螢光與飄葉
uniform int kind = 0;
uniform float span = 36.0;
uniform float tall = 12.0;
varying vec2 v_q; varying vec3 v_c; varying float v_a; varying flat float v_leaf;
float h1(float p) { return fract(sin(p * 127.1) * 43758.5453); }
void vertex() {
	vec3 b = MODEL_MATRIX[3].xyz; float s = MODEL_MATRIX[0].x, r = h1(s * 7.3), r2 = h1(s * 13.7), t = TIME; vec3 cam = CAMERA_POSITION_WORLD;
	bool leaf = kind == 1 && r2 > 0.62; v_leaf = leaf ? 1.0 : 0.0;
	vec3 dr = kind == 0 ? vec3(1.6 + r, 0.35 * r2 + 0.1, 0.5 - r) * t : leaf ? vec3(0.7, -0.55 - 0.4 * r, 0.3) * t : vec3(0.15, 0.03, 0.1) * t;
	vec3 wob = leaf ? vec3(sin(t * 1.7 + r * 40.0), 0.3 * sin(t * 2.3 + r * 9.0), cos(t * 1.3 + r * 50.0)) * 0.6 : vec3(sin(t * (0.5 + r) + r * 60.0), sin(t * (0.7 + r2) + r2 * 40.0) * 0.6, cos(t * 0.6 + r * 30.0)) * 0.8;
	vec3 p = b + dr; vec3 sp = vec3(span, tall, span), c0 = cam - sp * vec3(0.5, 0.35, 0.5); p = c0 + mod(p - c0, sp) + wob;
	vec4 mv = VIEW_MATRIX * vec4(p, 1.0); float d = -mv.z, sz = leaf ? 0.05 + 0.04 * r : kind == 0 ? 0.010 + 0.016 * r * r : 0.016 + 0.014 * r; float sq = leaf ? abs(cos(t * 2.6 + r * 30.0)) * 0.8 + 0.2 : 1.0, an = t * (0.8 + r) + r * 30.0;
	vec2 q = VERTEX.xy * vec2(sq, 1.0); q = mat2(vec2(cos(an), sin(an)), vec2(-sin(an), cos(an))) * q; float w = max(sz, d * 0.0011); mv.xy += q * w * (leaf ? 2.0 : 6.0); v_q = VERTEX.xy * 2.0; POSITION = PROJECTION_MATRIX * mv;
	vec3 e = abs(p - (c0 + sp * 0.5)) / (sp * 0.5); v_a = smoothstep(1.0, 0.75, max(e.x, max(e.y, e.z))) * smoothstep(0.5, 1.6, d) * sz / w;
	if (kind == 0) { bool hot = r2 > 0.55; v_c = hot ? vec3(2.6, 0.75, 0.16) * (0.5 + 0.5 * sin(t * (6.0 + 9.0 * r) + r * 90.0)) : vec3(0.16, 0.11, 0.09); }
	else v_c = leaf ? vec3(0.05, 0.16, 0.11) : mix(vec3(0.25, 1.5, 1.1), vec3(1.2, 0.35, 1.4), step(0.8, r)) * pow(0.5 + 0.5 * sin(t * (0.8 + r) + r * 70.0), 3.0) * 1.6;
}
void fragment() { float r = length(v_q); if (v_leaf > 0.5) { float a = step(abs(v_q.x), 0.55 * (1.0 - v_q.y * v_q.y)); if (a < 0.5) discard; ALBEDO = v_c * (0.7 + 0.6 * step(abs(v_q.x), 0.06)); } else ALBEDO = v_c * (exp(-r * r * 22.0) * 1.6 + exp(-r * r * 4.0) * 0.22 * smoothstep(1.0, 0.6, r)); ALPHA = v_a; }
