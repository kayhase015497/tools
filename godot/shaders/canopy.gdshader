shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
// 艙罩玻璃（Build 52）：平常幾乎看不見；逆光時顯現刮痕與髒污，邊緣有反光；受損時出現裂紋。只加亮度、不擋戰場
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D crack_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 sun = vec3(0.0, 1.0, 0.0);
uniform float sun_k = 1.0;
uniform float crack = 0.0;
uniform vec3 flash = vec3(0.0);
global uniform vec4 cab_accent;
global uniform vec4 cab_state;
varying vec3 v_w;
varying vec3 v_nw;
void vertex() { v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_nw = mat3(MODEL_MATRIX) * NORMAL; }
void fragment() {
	vec3 v = normalize(v_w - CAMERA_POSITION_WORLD); vec4 d = texture(detail, UV * vec2(2.5, 1.5)), d2 = texture(detail, UV * vec2(0.85, 0.55));
	float s = max(dot(v, normalize(sun)), 0.0), glint = (pow(s, 40.0) * 0.9 + pow(s, 7.0) * 0.16) * sun_k * 0.4, off = smoothstep(0.10, 0.55, length(v.xy));
	float dirt = d.g * 0.9 + pow(d2.b, 3.0) * 0.5, f = pow(1.0 - abs(dot(normalize(v_nw), v)), 4.0);
	float t = 1.0 - crack * 0.95, cr = texture(crack_tex, UV).r, ck = smoothstep(t, t + 0.08, cr) * step(0.01, crack);
	ALBEDO = vec3(1.0, 0.93, 0.82) * dirt * glint * mix(0.35, 1.0, off) + vec3(0.05, 0.09, 0.13) * f * 0.8 + cab_accent.rgb * f * 0.05 * cab_state.x + vec3(0.55, 0.65, 0.75) * ck * (0.10 + glint * 1.6) + flash * (dirt * 0.35 + ck * 0.8);
	ALPHA = 0.0;
}
