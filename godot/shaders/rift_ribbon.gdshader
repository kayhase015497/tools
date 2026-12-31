shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// 拳腳拖出的火弧：中央白熱，邊緣撕裂成火舌
float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() { float a = abs(UV.x), t = n(vec2(UV.x * 2.5, UV.y * 7.0 - TIME * 9.0)) * 0.6 + n(vec2(UV.x * 5.0, UV.y * 17.0 - TIME * 14.0)) * 0.4, e = smoothstep(1.0, 0.25, a + (t - 0.35) * (0.35 + UV.y * 1.3)); ALBEDO = (COLOR.rgb * 2.6 + vec3(2.4, 1.7, 0.9) * exp(-a * a * 9.0) * (1.0 - UV.y)) * e * COLOR.a; ALPHA = 1.0; }
