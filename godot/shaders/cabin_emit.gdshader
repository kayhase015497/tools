shader_type spatial;
render_mode unshaded, shadows_disabled;
// 座艙發光件（Build 52）：kind 0 氖管、1 警示燈、2 側面小螢幕、3 三大螢幕
uniform int kind = 0;
uniform float cell = 0.0;
uniform sampler2D screen : filter_linear_mipmap, repeat_disable;
global uniform vec4 cab_accent;
global uniform vec4 cab_state;   // 通電、警示、受損
varying vec4 v_c;
void vertex() { v_c = COLOR; }
void fragment() {
	float pw = cab_state.x, alarm = cab_state.y, dmg = cab_state.z; vec3 ac = cab_accent.rgb, c;
	if (kind == 0) c = ac * pw * (1.5 - dmg * step(0.5, fract(TIME * 7.3 + v_c.b * 5.0)) * 1.1);
	else if (kind == 1) c = mix(vec3(0.05, 0.02, 0.005), vec3(2.6, 0.85, 0.12), alarm * (0.55 + sin(TIME * 9.0 + v_c.b * 3.0) * 0.45));
	else if (kind == 2) { float row = floor(UV.y * 7.0), len = fract(sin(row * 12.98 + floor(TIME * 0.6) * 0.37) * 437.5), bar = step(UV.x, len * 0.8 + 0.1) * step(0.25, fract(UV.y * 7.0)) * step(0.04, UV.x); c = mix(vec3(0.004, 0.012, 0.016), ac * 0.55, bar * 0.8) * pw; }
	else {
		vec2 e = UV - 0.5; float vg = 1.0 - dot(e, e) * 0.7, gl = dmg * step(0.93, fract(TIME * 1.7 + floor(UV.y * 2.0) * 0.31));
		vec2 u = vec2((clamp(UV.x + gl * 0.03 * sin(UV.y * 60.0), 0.002, 0.998) + cell) / 3.0, clamp((UV.y - 0.10) / 0.90, 0.012, 1.0));
		float n = fract(sin(dot(UV * vec2(91.7, 57.3) + floor(TIME * 3.1), vec2(12.9898, 78.233))) * 43758.5);
		// 像素格只在貼近螢幕時才看得到
		vec2 px = UV * vec2(384.0, 286.0); float near = clamp(1.4 - length(fwidth(px)) * 1.2, 0.0, 1.0); vec3 sub = mix(vec3(1.0), 0.55 + 0.9 * smoothstep(0.5, 0.1, abs(fract(px.x + vec3(0.0, 0.333, 0.666)) - 0.5)), near * 0.6);
		c = (texture(screen, u).rgb * 1.75 + vec3(0.004, 0.010, 0.014)) * sub * (0.93 + sin(UV.y * 700.0) * 0.05) * vg * pw * (1.0 - gl * 0.7) + ac * 0.35 * n * gl;
	}
	ALBEDO = c;
}
