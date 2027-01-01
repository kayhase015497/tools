shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 腳底接觸陰影（R42）：柔邊暗塊，INSTANCE_CUSTOM.x＝濃度
varying float k;
void vertex() { k = INSTANCE_CUSTOM.x; }
void fragment() { float d = clamp(1.0 - length(UV * 2.0 - 1.0), 0.0, 1.0); ALBEDO = vec3(0.006, 0.004, 0.005); ALPHA = d * d * (3.0 - 2.0 * d) * k; }
