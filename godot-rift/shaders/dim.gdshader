shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 大招瞬間背景褪色（T5）：全螢幕一張，離雙方三公尺外的東西去色壓暗；特效在它之後才畫，所以保留原色
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 pa; uniform vec3 pb; uniform float k = 0.0; uniform float rad = 2.4;
uniform vec3 gp; uniform vec3 gn = vec3(0.0, 1.0, 0.0);   // 腳下的地面：在人旁邊也要褪色
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, 0.0).rgb; float z = textureLod(depth_tex, SCREEN_UV, 0.0).r; vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0); vec3 w = (INV_VIEW_MATRIX * vec4(q.xyz / q.w, 1.0)).xyz;
	vec3 ab = pb - pa; float t = clamp(dot(w - pa, ab) / max(dot(ab, ab), 1e-3), 0.0, 1.0), d = length((w - pa - ab * t) * vec3(1.0, 0.8, 1.0)), m = max(smoothstep(rad, rad * 1.7, d), smoothstep(0.34, 0.10, dot(w - gp, gn) - 0.012 * dot(w - gp, w - gp))) * k; float l = dot(c, vec3(0.3, 0.59, 0.11));
	ALBEDO = mix(c, mix(vec3(l), c, 0.12) * vec3(0.46, 0.48, 0.55), m); ALPHA = step(0.002, m);
}
