shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// 遠景剪影：自己的霧（場景的霧在這個距離會把它整個吃掉）
#define FAR
#include "res://shaders/vg_land.gdshaderinc"
