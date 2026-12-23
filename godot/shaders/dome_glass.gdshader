shader_type spatial;
// 仙舟無畏艦的城市穹頂：中央幾乎透明、邊緣反光（菲涅爾），讓人看得出是一層玻璃罩
render_mode blend_mix, depth_draw_never, cull_back;
uniform vec3 tint : source_color = vec3(0.55, 0.85, 1.0);

void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.4);
	ALBEDO = tint * 0.25;
	ROUGHNESS = 0.05;
	METALLIC = 0.2;
	EMISSION = tint * f * 0.9;
	ALPHA = clamp(0.06 + f * 0.6, 0.0, 1.0);
}
