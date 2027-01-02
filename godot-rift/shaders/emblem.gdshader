shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 飛踢蓄力時腳下的紋章（T11）：六瓣螢火＋外圈刻度，自己的設計。k＝展開程度
uniform float k = 0.0;
float seg(float d, float w) { return smoothstep(w, w * 0.35, abs(d)); }
void fragment() {
	vec2 p = (UV - 0.5) * 2.0; float r = length(p), t = TIME; p = mat2(vec2(cos(k * 1.2), sin(k * 1.2)), vec2(-sin(k * 1.2), cos(k * 1.2))) * p; float a = atan(p.y, p.x), e = 0.0, R = 0.86 * k;
	e += seg(r - R, 0.014) + seg(r - R * 0.90, 0.007) + step(0.5, fract(a * 11.459)) * step(R * 0.915, r) * step(r, R * 0.985) * 0.5;
	float s = abs(fract(a / 1.0472) - 0.5) * 1.0472, pet = R * 0.80 * pow(max(cos(s * 3.0), 0.0), 0.55); e += seg(r - pet, 0.018) + seg(r - pet * 0.62, 0.010) * 0.7; e += smoothstep(0.012, 0.0, abs(s - 0.5236) * r) * step(R * 0.30, r) * step(r, R * 0.84) * 0.6;
	e += exp(-r * r * 60.0) * 1.2 + smoothstep(0.03, 0.0, abs(r - R * fract(t * 2.2))) * 0.35; ALBEDO = mix(vec3(1.0, 0.42, 0.10), vec3(1.0, 0.82, 0.45), smoothstep(0.5, 1.5, e)) * (e * 2.2 + 0.10 * smoothstep(R, 0.0, r)) * smoothstep(0.0, 0.15, k); ALPHA = 1.0;
}
