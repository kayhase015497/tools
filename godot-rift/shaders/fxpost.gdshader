shader_type canvas_item;
render_mode unshaded;
// 鏡頭衝擊（R59）：放射模糊、衝擊波扭曲、色散。沒有作用時整個節點關掉，不花時間
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float blur = 0.0;
uniform vec2 center = vec2(0.5);
uniform float chroma = 0.0;
uniform vec4 w0 = vec4(0.0);   // 螢幕位置 xy、半徑、強度
uniform vec4 w1 = vec4(0.0);
uniform float aspect = 1.7778;
vec2 wave(vec2 u, vec4 w) { if (w.w <= 0.0) return vec2(0.0); vec2 d = (u - w.xy) * vec2(aspect, 1.0); float l = length(d), k = (l - w.z) / 0.055; return -d / max(l, 1e-3) / vec2(aspect, 1.0) * exp(-k * k) * w.w; }
void fragment() {
	vec2 u = SCREEN_UV; u += wave(u, w0) + wave(u, w1); vec2 d = u - center; float r = length(d * vec2(aspect, 1.0)), k = blur * smoothstep(0.42, 0.95, r); vec3 c = vec3(0.0); float ch = chroma * r;
	float j = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
	for (int i = 0; i < 8; i++) { float f = (float(i) + j) / 8.0; vec2 q = u - d * k * f; c.r += textureLod(screen_tex, q + d * ch, 0.0).r; c.g += textureLod(screen_tex, q, 0.0).g; c.b += textureLod(screen_tex, q - d * ch, 0.0).b; }
	COLOR = vec4(c / 8.0, 1.0);
}
