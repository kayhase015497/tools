shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, shadows_disabled;
// 瀑布：往下流的水絲
uniform vec3 col = vec3(0.16, 0.72, 0.90);
float h1(float p) { return fract(sin(p * 127.1) * 43758.5); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i.x + i.y * 57.0), h1(i.x + 1.0 + i.y * 57.0), f.x), mix(h1(i.x + (i.y + 1.0) * 57.0), h1(i.x + 1.0 + (i.y + 1.0) * 57.0), f.x), f.y); }
void fragment() { vec2 u = UV; float t = TIME, a = n2(vec2(u.x * 26.0, u.y * 2.2 - t * 2.1)), b = n2(vec2(u.x * 60.0 + 7.0, u.y * 4.0 - t * 3.4)), e = smoothstep(0.0, 0.14, u.x) * smoothstep(1.0, 0.86, u.x); float s = a * 0.6 + b * 0.5; ALBEDO = mix(col * 0.35, vec3(0.75, 0.95, 1.0), smoothstep(0.35, 0.95, s)) * (0.55 + 0.5 * u.y); ALPHA = clamp(e * (0.45 + s * 0.7), 0.0, 0.96); }
