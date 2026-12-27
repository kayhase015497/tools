shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// 斷裂後的碎塊（Build 79）：外觀與完整艦共用同一份程式，並接手炸開前的損傷紀錄
instance uniform vec3 c_off;      // 這塊網格的原點在整艘船模型座標裡的位置
instance uniform float c_dmg;     // 損傷 ＋ 4×列號
#include "res://shaders/hull_surface.gdshaderinc"

void vertex() { v_mp = VERTEX + c_off; v_lp = v_mp * length(MODEL_MATRIX[0].xyz); v_ln = NORMAL; v_col = COLOR; v_seed = 0.0; v_id = 0.0; v_dmg = c_dmg; }
