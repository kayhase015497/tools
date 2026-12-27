shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx, ambient_light_disabled;
// 機庫（Build 53；82 起表面程式拆到 hangar_surface.gdshaderinc）
#include "res://shaders/hangar_surface.gdshaderinc"

void vertex() { v_p = VERTEX; v_n = NORMAL; v_c = COLOR; v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_r = rail(v_w - hg_root.xyz); v_rn = rail(normalize(mat3(MODEL_MATRIX) * NORMAL)); if (kind == 4) VERTEX += NORMAL * 0.006; }
