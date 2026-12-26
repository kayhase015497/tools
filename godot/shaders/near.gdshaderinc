// 近距離裝甲細節（Build 73）：依「一個像素蓋到幾公尺」逐級長出結構，貼多近都不會糊；遠看時全部淡出，外觀與原貼圖相同
// 概念參考 Matsynth（MPL-2.0）「依像素足跡加細節」的思路；程式與圖樣是本專案自己寫的
// style 0＝聯軍鋼板（整齊拼接、細焊縫、板面微起伏、貼近才有拉絲紋；不加污漬刮痕）；1＝軍團甲殼（多層鱗片）；2＝黑塔空間站陶瓷（只有極細接縫，釉面在艦體著色器處理）
// 白色陶瓷：偏白、低彩度的地方才算
float porcelain(vec3 c) { float hi = max(c.r, max(c.g, c.b)), lo = min(c.r, min(c.g, c.b)); return smoothstep(0.10, 0.28, lo) * (1.0 - smoothstep(0.22, 0.45, (hi - lo) / max(hi, 0.01))); }
struct Near { float tint; float rough; float metal; vec2 tilt; };
float nh(vec2 p) { p = fract(p * vec2(0.1031, 0.1137)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.31 + p.y); }
// 鋼板拼接：沿艦身長軸的長條板列，板長交錯；seam＝接縫深淺。每一級依像素足跡淡入
void strake(vec2 q, vec2 sz, float g, float px, float seed, float k, float seam, inout Near o) {
	float vis = (1.0 - smoothstep(sz.y * 0.05, sz.y * 0.17, px)) * k; if (vis <= 0.0) return;
	vec2 c = q / sz; float row = floor(c.y), jt = nh(vec2(row, seed)); if (seed > 0.0) c.x += jt * 0.5 + 0.5 * mod(row, 2.0);   // seed < 0：不錯位（室內牆板）
	 vec2 id = vec2(floor(c.x), row), f = fract(c), e = min(f, 1.0 - f) * sz; float d = min(e.x, e.y), w = max(g, px * 0.6);
	float line = 1.0 - smoothstep(w * 0.45, w * 1.1, d), lip = smoothstep(w * 0.8, w * 1.3, d) * (1.0 - smoothstep(w * 1.3, w * 2.6, d)), h = nh(id + seed); vec2 ax = e.x < e.y ? vec2(f.x < 0.5 ? -1.0 : 1.0, 0.0) : vec2(0.0, f.y < 0.5 ? -1.0 : 1.0);
	o.tint *= 1.0 + vis * ((h - 0.5) * 0.06 - line * seam + lip * seam * 0.35); o.rough += vis * ((nh(id.yx + seed) - 0.5) * 0.08 + line * 0.12); o.tilt += ax * lip * seam * 0.6 * vis;
}
void steel(vec2 q, float px, float seed, float k, sampler2D det, inout Near o) {
	strake(q, vec2(19.0, 6.4), 0.06, px, seed, k, 0.34, o); strake(q, vec2(6.33, 3.2), 0.028, px, seed + 5.0, k, 0.20, o);
	float bk = (1.0 - smoothstep(0.08, 0.4, px)) * k; o.tilt += vec2(sin(q.x * 6.2832 / 1.583), sin(q.y * 6.2832 / 1.6)) * 0.018 * bk;   // 肋骨之間的鋼板微微內凹（軍艦側舷常見）
	float br = (1.0 - smoothstep(0.004, 0.022, px)) * k; if (br > 0.0) { float a = texture(det, vec2(q.x * 0.10, q.y * 5.3)).r - 0.5, b2 = texture(det, vec2(q.x * 0.33 + 0.4, q.y * 17.0)).r - 0.5, s = a * 0.6 + b2 * 0.6; o.tint *= 1.0 + br * s * 0.16; o.rough += br * s * 0.22; o.tilt.y += br * s * 0.05; }   // 拉絲紋：沿長軸極細的橫紋
}
// 一層甲殼鱗片（沃羅諾伊），回傳邊緣距離
void scale_(vec2 q, float s, float px, float seed, float k, inout Near o) {
	float vis = 1.0 - smoothstep(s * 0.08, s * 0.26, px); if (vis <= 0.0) return; vis *= k;
	vec2 c = q / s, ip = floor(c), fp = c - ip, mg = vec2(0.0), mr = vec2(0.0), mi = vec2(0.0); float md = 8.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) { vec2 g = vec2(float(i), float(j)), r = g + vec2(nh(ip + g + seed), nh(ip.yx + g.yx + seed + 9.1)) * 0.85 - fp; float d = dot(r, r); if (d < md) { md = d; mr = r; mg = g; mi = ip + g; } }
	float e = 8.0; vec2 en = vec2(0.0); for (int j = -2; j <= 2; j++) for (int i = -2; i <= 2; i++) { vec2 g = mg + vec2(float(i), float(j)), r = g + vec2(nh(ip + g + seed), nh(ip.yx + g.yx + seed + 9.1)) * 0.85 - fp, t = r - mr; if (dot(t, t) > 1e-5) { float d = dot(0.5 * (mr + r), normalize(t)); if (d < e) { e = d; en = normalize(t); } } }
	float g = max(0.018, px / s * 0.8), line = 1.0 - smoothstep(g * 0.5, g * 2.0, e), dome = 1.0 - smoothstep(0.0, 0.34, e), h = nh(mi + seed);
	o.tint *= 1.0 + vis * ((h - 0.5) * 0.10 - line * 0.34 + dome * 0.05); o.rough += vis * ((h - 0.5) * 0.18 + line * 0.15); o.tilt += en * dome * 0.34 * vis;
}
// 室內近景（機庫、艙內）：拉絲紋（f＝橫向密度，每公尺幾次）與防滑地板的凸紋
vec2 near_plane(vec3 p, vec3 n) { vec3 a = abs(n); return a.y > a.x && a.y > a.z ? p.zx : a.x > a.z ? p.zy : p.xy; }
void brushed(vec2 q, float f, float px, float k, sampler2D det, inout Near o) {
	float v = (1.0 - smoothstep(0.12 / f, 0.6 / f, px)) * k; if (v <= 0.0) return; float s = texture(det, vec2(q.x * f * 0.018, q.y * f)).r + texture(det, vec2(q.x * f * 0.05 + 0.4, q.y * f * 2.7)).r - 1.0; o.tint *= 1.0 + v * s * 0.22; o.rough += v * s * 0.24; o.tilt.y += v * s * 0.10;
}
void tread(vec2 q, float px, float k, inout Near o) {   // 交錯的長橢圓凸點（花紋鋼板）
	const float S = 0.075; float v = (1.0 - smoothstep(S * 0.10, S * 0.32, px)) * k; if (v <= 0.0) return; vec2 c = q / S, id = floor(c), f = fract(c) - 0.5; float sw = mod(id.x + id.y, 2.0) * 2.0 - 1.0; vec2 r = vec2(f.x + f.y * sw, f.y - f.x * sw) * 0.7071; float d = length(r * vec2(2.1, 6.2)), h = 1.0 - smoothstep(0.75, 1.0, d), e = smoothstep(0.55, 0.85, d) * (1.0 - smoothstep(0.9, 1.1, d));
	o.tint *= 1.0 + v * (h * 0.14 - e * 0.10); o.rough -= v * h * 0.12; vec2 g = normalize(r * vec2(4.4, 38.0) + 1e-5); o.tilt += vec2(g.x - g.y * sw, g.y + g.x * sw) * 0.7071 * e * 0.30 * v;
}
Near near_detail(vec3 p, vec3 n, float style, float k, float px, sampler2D det) {
	Near o; o.tint = 1.0; o.rough = 0.0; o.metal = 0.0; o.tilt = vec2(0.0); vec3 a = abs(n);
	vec2 q = a.y > a.x && a.y > a.z ? p.zx : a.x > a.z ? p.zy : p.xy; float side = a.y > a.x && a.y > a.z ? 1.0 : a.x > a.z ? 2.0 : 3.0;
	if (style < 0.5) { steel(q, px, side, k, det, o); return o; }
	if (style > 1.5) { strake(q, vec2(34.0, 17.0), 0.05, px, side, k * (1.0 - smoothstep(0.2, 0.6, px)), 0.16, o); return o; }
	vec2 w = q + sin(q.yx * 0.31 + sin(q * 0.17) * 1.7) * 0.9; scale_(w * vec2(0.55, 1.0), 9.0, px, side, k * 0.32, o); scale_(w * vec2(0.6, 1.0) + 5.0, 1.7, px, side + 5.0, k * 0.45, o); scale_(q + 2.0, 0.26, px, side + 11.0, k * 0.4, o);
	// 污漬（大）→ 刮痕、顆粒（小）：只有軍團甲殼
	vec4 d0 = texture(det, q * 0.045), d1 = texture(det, q * 0.21 + 0.3), d2 = texture(det, q.yx * 0.9 + 0.7), d3 = texture(det, q * 4.1);
	float v0 = (1.0 - smoothstep(0.3, 1.2, px)) * k, v1 = (1.0 - smoothstep(0.06, 0.25, px)) * k, v2 = (1.0 - smoothstep(0.014, 0.06, px)) * k, v3 = (1.0 - smoothstep(0.003, 0.013, px)) * k;
	o.tint *= 1.0 + v0 * (d0.b - 0.5) * 0.34 + v1 * ((d1.a - 0.5) * 0.30 + d1.g * 0.30) + v2 * ((d2.r - 0.5) * 0.26 + d2.g * 0.34) + v3 * (d3.r - 0.5) * 0.22;
	o.rough += v0 * (d0.a - 0.5) * 0.25 + v1 * (d1.r - 0.5) * 0.2 - (v1 * d1.g + v2 * d2.g) * 0.22 + v3 * (d3.a - 0.5) * 0.15; return o;
}
// 把平面上的傾斜（q 平面的兩軸）轉回模型空間
vec3 near_tilt(vec3 n, vec2 t) { vec3 a = abs(n); return a.y > a.x && a.y > a.z ? vec3(t.y, 0.0, t.x) : a.x > a.z ? vec3(0.0, t.y, t.x) : vec3(t.x, t.y, 0.0); }
