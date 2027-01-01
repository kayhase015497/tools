// 掃描材質庫（R11）：兩張貼圖陣列，雙平面投影（取三向中最主要的兩面，比三向省三分之一取樣）。a＝顏色＋高度、b＝法線 xy＋粗糙度＋凹陷
// 層：0 紅土 1 風化巨岩 2 碎石 3 落葉泥地 4 樹皮 5 松樹皮（甲殼）6 磨損金屬 7 鏽蝕 8 皮革 9 卵石
uniform sampler2DArray pbr_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray pbr_b : filter_linear_mipmap_anisotropic, repeat_enable;
struct Surf { vec3 c; float h; vec3 dn; float r; float cav; };
float rh(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float rn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(rh(i), rh(i + vec2(1, 0)), f.x), mix(rh(i + vec2(0, 1)), rh(i + vec2(1, 1)), f.x), f.y); }
float rfbm(vec2 p) { return rn(p) * 0.55 + rn(p * 2.03 + 7.1) * 0.28 + rn(p * 4.1 + 3.3) * 0.17; }
vec3 axis_(int i) { return i == 0 ? vec3(1, 0, 0) : i == 1 ? vec3(0, 1, 0) : vec3(0, 0, 1); }
// p＝已乘上重複密度的座標，n＝同一空間的幾何法線；回傳的 dn 是要加到 n 上的擾動
Surf surf(vec3 p, vec3 n, float lay) {
	vec3 a = abs(n), dx = dFdx(p), dy = dFdy(p); int ma = a.x > a.y && a.x > a.z ? 0 : a.y > a.z ? 1 : 2, mi = a.x < a.y && a.x < a.z ? 0 : a.y < a.z ? 1 : 2; if (mi == ma) mi = (ma + 1) % 3; int me = 3 - ma - mi;
	int u1 = (ma + 1) % 3, v1 = (ma + 2) % 3, u2 = (me + 1) % 3, v2 = (me + 2) % 3; vec2 q1 = vec2(p[u1], p[v1]), q2 = vec2(p[u2], p[v2]) + 0.37;
	vec2 w = clamp((vec2(a[ma], a[me]) - 0.5773) / 0.4227, 0.0, 1.0); w = pow(w, vec2(1.3)) + vec2(1e-4, 0.0); w /= w.x + w.y;
	vec2 x1 = vec2(dx[u1], dx[v1]), y1 = vec2(dy[u1], dy[v1]), x2 = vec2(dx[u2], dx[v2]), y2 = vec2(dy[u2], dy[v2]);
	vec4 A = textureGrad(pbr_a, vec3(q1, lay), x1, y1) * w.x + textureGrad(pbr_a, vec3(q2, lay), x2, y2) * w.y, B1 = textureGrad(pbr_b, vec3(q1, lay), x1, y1), B2 = textureGrad(pbr_b, vec3(q2, lay), x2, y2);
	vec2 t1 = B1.rg * 2.0 - 1.0, t2 = B2.rg * 2.0 - 1.0; Surf s; s.c = A.rgb; s.h = A.a; s.r = B1.b * w.x + B2.b * w.y; s.cav = (B1.a * w.x + B2.a * w.y) * 2.0;
	s.dn = (axis_(u1) * t1.x - axis_(v1) * t1.y) * w.x + (axis_(u2) * t2.x - axis_(v2) * t2.y) * w.y; return s;
}
Surf blend(Surf a, Surf b, float k) {   // 依高度混合：交界處石頭會從土裡露出來，不是淡入淡出
	float d = 0.18, ha = a.h + 1.0 - k, hb = b.h + k, m = max(ha, hb) - d, wa = max(ha - m, 0.0), wb = max(hb - m, 0.0), t = wb / max(wa + wb, 1e-4);
	Surf s; s.c = mix(a.c, b.c, t); s.h = mix(a.h, b.h, t); s.dn = mix(a.dn, b.dn, t); s.r = mix(a.r, b.r, t); s.cav = mix(a.cav, b.cav, t); return s;
}
vec3 tint(vec3 c, vec3 to, float sat) { float l = dot(c, vec3(0.3, 0.59, 0.11)); return mix(vec3(l), c, sat) * to; }
