shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_always, cull_disabled, shadows_disabled;
// 挖洞：把近身畫面清成透明，露出後面真正的太空
void fragment() { ALBEDO = vec3(0.0); ALPHA = 0.0; }
