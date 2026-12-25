shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled;
varying vec3 v_w; varying vec3 v_nw;
void vertex() { v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_nw = mat3(MODEL_MATRIX) * NORMAL; }
void fragment() { float f = pow(1.0 - abs(dot(normalize(v_nw), normalize(v_w - CAMERA_POSITION_WORLD))), 1.5); ALBEDO = COLOR.rgb * (0.45 + f * 1.1) * (0.88 + sin(v_w.y * 260.0 + TIME * 9.0) * 0.12); ALPHA = 0.0; }
