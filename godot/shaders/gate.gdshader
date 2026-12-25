shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// 進場航道的發光框：亮光往艦首跑。INSTANCE_CUSTOM.x＝離艦首的距離
uniform float k = 0.0; uniform float ok = 0.0;
varying float v_z;
void vertex() { v_z = INSTANCE_CUSTOM.x; }
void fragment() { float w = pow(fract(v_z / 944.0 + TIME * 0.45), 6.0); ALBEDO = mix(vec3(0.10, 0.70, 1.0), vec3(0.15, 1.0, 0.45), ok) * (0.35 + w * 2.6) * k; }
