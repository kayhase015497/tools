shader_type spatial;
render_mode unshaded, blend_mul, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 接觸陰影的合成（Build 77）：排在所有透明物件最前面，所以只壓在艦體與場景上，不會印在火光、煙霧、光束上
uniform sampler2D ao_tex : filter_linear, repeat_disable, hint_default_white;
uniform sampler2D scr : hint_screen_texture, filter_nearest, repeat_disable;
uniform float k = 0.92;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	vec3 c = textureLod(scr, SCREEN_UV, 0.0).rgb;   // 自己會發光的地方（裂紋、燈、螢幕）不壓暗
	float glow = max(smoothstep(0.7, 1.8, max(c.r, max(c.g, c.b))), smoothstep(0.35, 0.8, max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b))));
	ALBEDO = vec3(mix(1.0, textureLod(ao_tex, SCREEN_UV, 0.0).r, k * (1.0 - glow)));
}
