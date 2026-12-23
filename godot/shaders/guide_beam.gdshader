shader_type spatial;
// 黑塔空間站艦首導引光束：亮帶由遠端流向艦首；UV.x＝橫向、UV.y＝由艦首(0)到末端(1)
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(0.30, 0.80, 1.0);

void fragment() {
	float a = abs(UV.x - 0.5) * 2.0;
	float core = exp(-a * a * 9.0) + exp(-a * a * 2.0) * 0.35;
	float pulse = smoothstep(0.55, 1.0, fract(UV.y * 3.0 + TIME * 0.7));
	float fade = smoothstep(0.0, 0.03, UV.y) * (1.0 - smoothstep(0.7, 1.0, UV.y));
	ALBEDO = (tint * (1.2 + pulse * 2.6) + vec3(pulse * core * 0.6)) * core * fade;
}
