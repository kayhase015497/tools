shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
uniform sampler2D decals : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform float scale = 9.0;
uniform vec3 ink = vec3(0.55, 0.56, 0.58);
varying vec3 v_p;
void vertex() { v_p = VERTEX; VERTEX += NORMAL * 0.0004; }
void fragment() { float w = smoothstep(0.16, 0.34, texture(detail, (v_p.xy + v_p.zz * 0.7) * scale).a); ALBEDO = ink; ROUGHNESS = 0.6; ALPHA = texture(decals, UV).a * w * 0.85; }
