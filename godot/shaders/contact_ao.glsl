#[compute]
#version 450
// 接觸陰影（Build 77）：與網頁版 engine/ao.js 同一套公式（Scalable Ambient Obscurance，程式自寫）。半解析度、取樣半徑隨距離放大、依深度模糊。
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D src;   // 第一趟＝深度、第二趟＝第一趟的結果
layout(set = 0, binding = 1, rg16f) uniform writeonly image2D dst;   // r＝遮蔽（1＝沒有）、g＝距離
layout(push_constant, std430) uniform Pc { vec4 p; vec4 s; vec4 k; vec4 q; } pc;   // p＝P00, P11, P32, P22；s＝寬, 高, 第幾趟, 濃度；k＝近距比例, 近距上限, 遠距比例, 遠距上限；q＝淡出距離, 深度誤差, 模糊的相對／絕對容差
float lin(vec2 uv) { return pc.p.z / max(textureLod(src, uv, 0.0).r + pc.p.w, 1e-7); }
vec2 snap(vec2 uv) { vec2 z = vec2(textureSize(src, 0)); return (floor(uv * z) + 0.5) / z; }   // 對齊深度貼圖的像素中心：位置與深度必須是同一點，否則和視線平行的牆會出現直紋
vec3 pos(vec2 uv, float l) { return vec3((uv * 2.0 - 1.0) / pc.p.xy * l, -l); }
void main() {
	ivec2 id = ivec2(gl_GlobalInvocationID.xy); if (id.x >= int(pc.s.x) || id.y >= int(pc.s.y)) return;
	vec2 tx = 1.0 / pc.s.xy, uv = (vec2(id) + 0.5) * tx;
	if (pc.s.z > 0.5) {   // 第二趟：4×4 模糊，剛好抹平第一趟的 4×4 旋轉排列
		vec2 c = texelFetch(src, id, 0).rg; float s = 0.0, w = 0.0; ivec2 hi = ivec2(pc.s.xy) - 1;
		for (int y = -1; y <= 2; y++) for (int x = -1; x <= 2; x++) { vec2 t = texelFetch(src, clamp(id + ivec2(x, y), ivec2(0), hi), 0).rg; float g = exp(-abs(t.g - c.g) / (c.g * pc.q.z + pc.q.w)); s += t.r * g; w += g; }
		imageStore(dst, id, vec4(s / max(w, 1e-4), c.g, 0.0, 0.0)); return;
	}
	uv = snap(uv); float l = lin(uv); if (l >= pc.q.x) { imageStore(dst, id, vec4(1.0, 60000.0, 0.0, 0.0)); return; }
	vec3 P = pos(uv, l); vec2 ft = 1.0 / vec2(textureSize(src, 0)), dx = vec2(ft.x, 0.0), dy = vec2(0.0, ft.y); float xa = lin(uv + dx), xb = lin(uv - dx), ya = lin(uv + dy), yb = lin(uv - dy);
	vec3 ex = abs(xa - l) < abs(xb - l) ? pos(uv + dx, xa) - P : P - pos(uv - dx, xb), ey = abs(ya - l) < abs(yb - l) ? pos(uv + dy, ya) - P : P - pos(uv - dy, yb);
	vec3 n = normalize(cross(ex, ey)); if (dot(n, P) > 0.0) n = -n;
	float r = max(min(l * pc.k.x, pc.k.y), min(l * pc.k.z, pc.k.w)); vec2 ruv = r * pc.p.xy / (l * 2.0); float bias = max(l * 0.0012, l * l * pc.q.y) / r + 0.04;
	vec2 c = vec2(id % 4); float a0 = fract((c.x * 5.0 + c.y * 7.0 + c.x * c.y * 3.0) / 16.0) * 6.28318, sum = 0.0, cnt = 0.0; const int N = 14;
	for (int i = 0; i < N; i++) {
		float f = (float(i) + 0.5) / float(N), a = float(i) * 2.399963 + a0; vec2 q = uv + vec2(cos(a), sin(a)) * sqrt(f) * ruv;
		if (q.x <= 0.0 || q.y <= 0.0 || q.x >= 1.0 || q.y >= 1.0) continue;   // 畫面外沒有資料：跳過，否則邊緣會出現一條條假陰影（發射軌道最明顯）
		q = snap(q); cnt += 1.0; vec3 v = (pos(q, lin(q)) - P) / r; float vv = dot(v, v), k = max(1.0 - vv, 0.0);
		sum += k * k * k * max(dot(v, n) - bias, 0.0) / (vv + 0.012);
	}
	float far = 1.0 - smoothstep(pc.q.x * 0.55, pc.q.x, l), px = smoothstep(1.5, 5.0, ruv.y / tx.y);
	imageStore(dst, id, vec4(clamp(1.0 - sum * pc.s.w * 5.0 / max(cnt, 5.0) * far * px, 0.0, 1.0), min(l, 60000.0), 0.0, 0.0));
}
