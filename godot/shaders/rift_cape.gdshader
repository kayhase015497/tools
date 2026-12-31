shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;
// 最終形態的火焰披風與髮帶：根部青、末端黃綠；頂點隨氣流擺動（擺動量＝CUSTOM1.x）
uniform float power = 1.0;
uniform vec3 wind = vec3(0.0);     // 物件座標的氣流
varying float v_w; varying vec3 v_o;
void vertex() { float w = CUSTOM1.x, t = TIME * 5.0; v_w = w; VERTEX += (vec3(sin(t + VERTEX.y * 7.0 + VERTEX.x * 9.0) * 0.07, sin(t * 0.7 + VERTEX.x * 12.0) * 0.03, cos(t * 0.8 + VERTEX.y * 5.0) * 0.08) + wind) * w * w; v_o = VERTEX; }
void fragment() {
	float fr = 1.0 - abs(dot(normalize(NORMAL), VIEW)), st = 0.5 + 0.5 * sin(v_o.x * 90.0 + v_o.y * 14.0 - TIME * 9.0); vec3 c = mix(vec3(0.03, 0.62, 0.78), vec3(0.62, 0.95, 0.16), smoothstep(0.25, 1.0, v_w)); c = mix(vec3(0.35, 1.0, 1.0), c, smoothstep(0.0, 0.25, v_w));
	ALBEDO = c * (0.16 + 0.85 * fr * fr + 0.20 * st * st) * power; ALPHA = 1.0;
}
