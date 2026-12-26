// 引擎光點與尾焰共用（Build 70）：艦艇姿態直接讀虛擬幾何那份資料（每艘 4 個 texel），位置在顯示卡算。CPU 不再逐引擎計算與送出
uniform sampler2D ships : filter_nearest, repeat_disable;
uniform int first = 0;      // 這種艦在資料裡的起點
uniform int engines = 1;
uniform vec3 eng[8];        // 引擎位置（模型座標）
uniform vec3 mid;
uniform float len_m = 10.0; // 艦長（公尺）
uniform float sc = 1.0;     // 模型縮放（p.x ＝ sc × 個體大小）
uniform vec3 color = vec3(1.0);
uniform float gt = 0.0;
struct Eng { bool ok; vec3 pos; vec3 fwd; float size; float thr; bool merged; float d2; };
Eng engine_of(int id, vec3 eye) {
	int slot = first + id / engines, e = id % engines;
	vec4 r0 = texelFetch(ships, ivec2(0, slot), 0), r1 = texelFetch(ships, ivec2(1, slot), 0), r2 = texelFetch(ships, ivec2(2, slot), 0), p = texelFetch(ships, ivec2(3, slot), 0);
	Eng o; vec3 c = vec3(r0.w, r1.w, r2.w); float k = p.x, big = len_m * k / sc;
	vec3 m = vec3(dot(r0.xyz, mid), dot(r1.xyz, mid), dot(r2.xyz, mid)) + c;
	o.d2 = dot(m - eye, m - eye); o.merged = o.d2 > (big >= 100.0 ? 3.24e8 : 4.0e6); o.ok = k > 0.0 && (!o.merged || e == 0);
	vec3 a = o.merged ? mid : eng[e]; o.pos = vec3(dot(r0.xyz, a), dot(r1.xyz, a), dot(r2.xyz, a)) + c; o.fwd = normalize(vec3(r0.z, r1.z, r2.z)); o.thr = p.w;
	o.size = max(big * 0.05, 1.6) * (0.55 + 0.8 * p.w) * (0.85 + 0.3 * sin(gt * 9.0 + p.y * 97.0)); return o;
}
