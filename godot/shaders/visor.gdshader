shader_type canvas_item;
// 面罩（Build 54）：熱浪扭曲、結霜、裂紋折射、視線變暗。全部在一個全螢幕著色器，平常整個關閉
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D frost_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D crack_tex : filter_linear_mipmap, repeat_disable;
uniform float heat = 0.0; uniform float frost = 0.0; uniform float crack = 0.0; uniform float dark_k = 0.0; uniform float dark_r = 1.0; uniform float red = 0.0; uniform float soft = 0.0;
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); vec4 h = fract(sin(vec4(dot(i, vec2(12.99, 78.23)), dot(i + vec2(1, 0), vec2(12.99, 78.23)), dot(i + vec2(0, 1), vec2(12.99, 78.23)), dot(i + vec2(1, 1), vec2(12.99, 78.23)))) * 43758.5); return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y); }
void fragment() {
	vec2 u = SCREEN_UV, c = u - vec2(0.5, 0.52); float d = length(c * vec2(1.0, 0.9)) * 2.0, edge = smoothstep(0.35, 1.25, d);
	vec2 off = vec2(0.0);
	if (heat > 0.0) off += (vec2(n2(u * vec2(16.0, 9.0) + vec2(0.0, TIME * 5.0)), n2(u * vec2(14.0, 11.0) + vec2(7.0, TIME * 6.0))) - 0.5) * 0.022 * heat * (0.35 + edge);
	float fr = 0.0; if (frost > 0.0) { float grow = smoothstep(1.35 - frost * 1.25, 1.75 - frost * 0.9, d); fr = texture(frost_tex, u).r * grow; vec2 px = SCREEN_PIXEL_SIZE * 2.0; off += vec2(texture(frost_tex, u + vec2(px.x, 0)).r - texture(frost_tex, u - vec2(px.x, 0)).r, texture(frost_tex, u + vec2(0, px.y)).r - texture(frost_tex, u - vec2(0, px.y)).r) * 0.012 * grow; }
	float ck = 0.0; if (crack > 0.0) { vec2 q = vec2(u.x * 0.62 + 0.16, u.y * 0.66); vec2 px = vec2(1.6 / 2048.0, 1.6 / 1024.0); float a = texture(crack_tex, q).r; ck = smoothstep(1.0 - crack, 1.0 - crack + 0.1, a); vec2 g = vec2(texture(crack_tex, q + vec2(px.x, 0)).r - texture(crack_tex, q - vec2(px.x, 0)).r, texture(crack_tex, q + vec2(0, px.y)).r - texture(crack_tex, q - vec2(0, px.y)).r); off += g * 0.03 * crack; }
	float lod = soft * (0.6 + edge * 3.0) + fr * 2.0 + frost * edge * 2.5;
	vec3 col = textureLod(screen_tex, u + off, lod).rgb;
	col += vec3(1.0, 0.30, 0.03) * heat * pow(edge, 1.4) * 0.75;
	col = mix(col, vec3(0.78, 0.89, 1.0) * (0.62 + 0.5 * dot(col, vec3(0.4))), clamp(fr * 0.75 + frost * edge * 0.35, 0.0, 0.9));
	col = mix(col * (1.0 - ck * 0.25), vec3(0.85, 0.94, 1.0), ck * 0.45);
	if (dark_k > 0.0) { float a = mix(clamp(dark_k * 1.5 - 0.6, 0.0, 1.0), clamp(dark_k * 1.25, 0.0, 1.0), smoothstep(dark_r * 1.24, dark_r * 1.24 + 0.68, d)); col = mix(col, vec3(red * mix(1.0, 0.4, edge), 0.0, 0.0), a); }
	COLOR = vec4(col, 1.0);
}
