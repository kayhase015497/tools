// 裂谷岩石表面：焦黑玄武岩，三向投影，裂隙與層理；地形與石塊共用
uniform sampler2D detail_tex : filter_linear_mipmap_anisotropic, repeat_enable;
float rh(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float rn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(rh(i), rh(i + vec2(1, 0)), f.x), mix(rh(i + vec2(0, 1)), rh(i + vec2(1, 1)), f.x), f.y); }
float rfbm(vec2 p) { return rn(p) * 0.55 + rn(p * 2.03 + 7.1) * 0.28 + rn(p * 4.1 + 3.3) * 0.17; }
vec4 tri(vec3 p, vec3 w) { return texture(detail_tex, p.zy) * w.x + texture(detail_tex, p.xz) * w.y + texture(detail_tex, p.xy) * w.z; }
// 回傳高度（0～1）；用世界座標，遠近兩層
float rock_h(vec3 p, vec3 w) { vec4 a = tri(p * 0.115, w), b = tri(p * 0.53, w); return a.a * 0.55 + b.r * 0.30 + b.a * 0.15; }
vec3 rock_albedo(vec3 p, vec3 n, float h, float burn) {
	float strata = rfbm(vec2(p.y * 0.55 + rfbm(p.xz * 0.05) * 5.0, 3.0)), big = rfbm(p.xz * 0.021);
	vec3 c = mix(vec3(0.052, 0.036, 0.032), vec3(0.135, 0.088, 0.070), h * 0.75 + strata * 0.25); c = mix(c, vec3(0.105, 0.083, 0.076), big * 0.45);
	c *= mix(1.0, 0.36, burn * smoothstep(0.35, 0.8, n.y + 0.2)); return c;
}
