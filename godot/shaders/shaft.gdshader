shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
// 燈下的薄霧光錐（沒開體積霧的畫質檔用）
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform float k = 1.0;
varying vec3 v_w; varying vec3 v_nw;
void vertex() { v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_nw = mat3(MODEL_MATRIX) * NORMAL; }
void fragment() { float f = abs(dot(normalize(v_nw), normalize(v_w - CAMERA_POSITION_WORLD))), nz = texture(detail, vec2((v_w.x + v_w.z) * 0.03, v_w.y * 0.02 + TIME * 0.006)).b; ALBEDO = vec3(1.0, 0.92, 0.80) * f * f * pow(1.0 - UV.y, 1.6) * smoothstep(0.0, 0.08, UV.y) * (nz * 0.9 + 0.25) * 0.085 * k; ALPHA = 0.0; }
