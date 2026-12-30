shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
// 光束：兩片交叉的長條面，橫向 UV 做出白熱核心＋有色外暈，加法混色（HDR，配合 Glow 發光）。
uniform float intensity = 1.8;
varying vec2 uv_v;
varying vec3 v_col;
uniform vec3 beam_color = vec3(1.0);
void vertex() { uv_v = UV; v_col = COLOR.rgb * beam_color; }
void fragment() {
	float x = clamp(abs(uv_v.x - 0.5) * 2.0, 0.0, 1.0), k = 1.0 - x;   // Build 95：邊緣柔和收掉（原本外暈有一條硬邊），白芯縮窄，看得出光束的顏色
	vec3 c = (v_col * (k * k * 0.75 + pow(k, 5.0) * 1.3) + vec3(1.0) * pow(k, 14.0) * 0.9) * intensity;
	ALBEDO = c;
	ALPHA = 1.0;
}
