// 大峽谷岩層色（平原，使用者 2027-01-02 指定參考大峽谷）：依高度一層一層換色，地形岩壁與方山共用。p＝層厚倍率（遠景放大時跟著變厚）
vec3 strata_pal(float k) { return k < 0.25 ? mix(vec3(0.13, 0.050, 0.042), vec3(0.27, 0.085, 0.045), k * 4.0) : k < 0.5 ? mix(vec3(0.27, 0.085, 0.045), vec3(0.40, 0.165, 0.075), k * 4.0 - 1.0) : k < 0.78 ? mix(vec3(0.40, 0.165, 0.075), vec3(0.47, 0.275, 0.150), (k - 0.5) / 0.28) : mix(vec3(0.47, 0.275, 0.150), vec3(0.56, 0.43, 0.30), (k - 0.78) / 0.22); }
vec3 strata(vec3 w, float p) {
	float y = (w.y + (rn(w.xz * 0.011 / p) - 0.5) * 7.0 * p + (rn(w.xz * 0.06 / p) - 0.5) * 1.6 * p) / (2.3 * p), i = floor(y), f = y - i;
	float a = rn(vec2(i * 1.37 + 0.5, 3.7)), b = rn(vec2((i + 1.0) * 1.37 + 0.5, 3.7)); vec3 c = strata_pal(clamp((mix(a, b, smoothstep(0.80, 1.0, f)) - 0.5) * 1.5 + 0.5, 0.0, 1.0));
	return c * mix(0.62, 1.0, smoothstep(0.0, 0.12, f));   // 層底一道陰影線
}
// 大片雲影慢慢飄過（直徑約一百公尺）
float cloud_shade(vec2 q) { return mix(0.52, 1.0, smoothstep(0.36, 0.56, rn(q * 0.0095 + TIME * vec2(0.022, 0.009)) * 0.75 + rn(q * 0.028 + 3.0 + TIME * 0.02) * 0.25)); }
// 乾河床：從出發點彎向戰艦、再通往峽谷口；高度在 rift_land.gd 的 river()，兩邊公式一起改
float river_x(float z) { return 14.0 + 46.0 * sin((690.0 - z) * 0.0135) + 16.0 * sin(z * 0.037); }
