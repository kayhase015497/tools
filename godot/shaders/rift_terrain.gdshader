shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/rift_rock.gdshaderinc"
// 裂谷地形：平面網格在頂點階段讀高度圖；法線由高度差算，細節用三向投影
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_disable;
uniform float ignite = 0.0;    // 限制解除之後，整片地表開始燃燒
uniform float shake = 0.0;
varying vec3 v_w;
const vec2 ORG = vec2(-256.0, -672.0), SZ = vec2(512.0, 1024.0);
float hh(vec2 p) { return texture(height_tex, (p - ORG) / SZ).r; }
void vertex() { vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float sk = VERTEX.y; w.y = textureLod(height_tex, (w.xz - ORG) / SZ, 0.0).r + sk; v_w = w; VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz; NORMAL = vec3(0, 1, 0); }
void fragment() {
	vec2 q = v_w.xz; float e = 0.75, d = length(VERTEX); vec3 n = normalize(vec3(hh(q - vec2(e, 0)) - hh(q + vec2(e, 0)), 2.0 * e, hh(q - vec2(0, e)) - hh(q + vec2(0, e))));
	vec3 w = pow(abs(n), vec3(5.0)); w /= w.x + w.y + w.z; vec4 m = texture(mask_tex, (q - ORG) / SZ);
	vec3 p = v_w; if (n.y < 0.7) p.y *= mix(1.0, 0.34, smoothstep(0.7, 0.45, n.y));   // 岩壁：紋理拉長成豎紋
	float h = rock_h(p, w), k = 0.10, fade = exp(-d * 0.028); vec3 t1 = normalize(cross(n, vec3(0.31, 0.2, 0.93))), t2 = cross(n, t1);
	vec3 g = t1 * (rock_h(p + t1 * k, w) - h) + t2 * (rock_h(p + t2 * k, w) - h); float K = 1.1; vec3 pb = p * 0.24, gb = t1 * (rock_h(pb + t1 * K * 0.24, w) - rock_h(pb, w)) + t2 * (rock_h(pb + t2 * K * 0.24, w) - rock_h(pb, w));   // 遠看也有的大起伏
	vec3 nn = normalize(n - g * mix(0.6, 4.2, fade) - gb * mix(2.6, 1.2, fade));
	float burn = m.r; vec3 c = rock_albedo(v_w, n, h, burn);
	float grit = texture(detail_tex, q * 1.9).a; c *= mix(1.0, 0.62 + 0.76 * grit, fade * w.y); c = mix(c, vec3(0.115, 0.092, 0.082) * (0.6 + 0.8 * grit), m.a * w.y * 0.45);   // 碎石、灰燼
	float ash = smoothstep(0.55, 0.9, rfbm(q * 0.13) + 0.25 * h) * w.y; c = mix(c, vec3(0.17, 0.15, 0.145), ash * 0.34 * (1.0 - m.g));
	ALBEDO = c * m.b; NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz); ROUGHNESS = mix(0.92, 0.62, h * h * (1.0 - ash)); SPECULAR = 0.32; AO = m.b; AO_LIGHT_AFFECT = 0.5;
	// 裂縫深處的火光、岩縫裡沒熄的餘燼
	float dep = smoothstep(0.35, 1.0, m.g), fl = rfbm(vec2(q.x * 0.23 + q.y * 0.11, v_w.y * 0.4 - TIME * 0.35)); vec3 hot = mix(vec3(1.0, 0.09, 0.02), vec3(1.0, 0.34, 0.07), fl);
	float vein = smoothstep(0.016, 0.0, abs(rn(q * 0.42 + 4.0) - 0.5)) * smoothstep(0.35, 0.7, rn(q * 1.3)) * smoothstep(0.58, 0.8, rfbm(q * 0.052 + 9.0)) * w.y; float pulse = 0.75 + 0.25 * sin(TIME * 0.9 + q.x * 0.06 + q.y * 0.04);
	EMISSION = hot * (dep * dep * (0.25 + 1.5 * fl * fl) * 1.5 + vein * (0.35 + ignite * 3.0) * (1.0 - h) * pulse) + hot * ignite * smoothstep(0.62, 0.30, h) * w.y * (0.4 + fl) * 1.3;
}
