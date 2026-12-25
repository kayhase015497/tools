shader_type spatial;
render_mode cull_disabled;
// 撕裂的金屬：內緣燒紅，往外冷卻成焦黑（COLOR.r＝熱度）
uniform float heat = 1.0; uniform sampler2D detail : filter_linear_mipmap, repeat_enable; varying vec3 v_p; varying float v_k;
void vertex() { v_p = VERTEX; v_k = COLOR.r; }
void fragment() { float a = texture(detail, (v_p.xy + v_p.zz) * 3.0).a, h = clamp((v_k * 0.75 + (a - 0.5) * 0.9) * heat, 0.0, 1.0); ALBEDO = vec3(0.05, 0.05, 0.055) * (0.5 + a); ROUGHNESS = 0.55; METALLIC = 0.7; EMISSION = mix(vec3(0.9, 0.10, 0.01), vec3(3.2, 1.5, 0.45), h) * pow(h, 2.2); }
