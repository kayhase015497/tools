shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/pbr.gdshaderinc"
#include "res://shaders/strata.gdshaderinc"
uniform float strata_k = 0.0;
// 地形（R10～R16）：平面網格在頂點階段讀高度圖。材質依坡度、碎石遮罩、凹陷混合四層掃描材質；平原與森林共用，差別在 lay／tint
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_disable;   // r 焦黑（森林＝草）、g 裂縫火光（森林＝水邊濕地）、b 遮蔽、a 碎石
uniform float ignite = 0.0;
uniform float shake = 0.0;
uniform vec4 lay = vec4(0.0, 1.0, 2.0, 0.0);      // 地面、岩壁、碎石、第二地面
uniform vec3 t_ground = vec3(0.78, 0.80, 0.86);
uniform vec3 t_rock = vec3(0.36, 0.33, 0.33);
uniform vec3 t_rub = vec3(0.62, 0.58, 0.56);
uniform vec3 t_alt = vec3(0.3, 0.3, 0.3);
uniform vec4 sat = vec4(0.72, 0.6, 0.8, 0.5);
uniform float lava_k = 1.0;
uniform float wet = 0.35;
uniform float alt_k = 1.0;
varying vec3 v_w;
const vec2 ORG = vec2(-384.0, -672.0), SZ = vec2(768.0, 1536.0);
float hh(vec2 p) { return texture(height_tex, (p - ORG) / SZ).r; }
// 頂點對準高度圖的像素中心（＋0.5）：畫出來的地面才和 rift.hpp 的 ground() 一致，角色不會浮空或陷地
void vertex() { vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; w.xz += 0.5; float sk = VERTEX.y; w.y = textureLod(height_tex, (w.xz - ORG) / SZ, 0.0).r + sk; v_w = w; VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz; NORMAL = vec3(0, 1, 0); }
void fragment() {
	vec2 q = v_w.xz; float d = length(VERTEX), e = strata_k > 0.0 ? max(0.75, d * 0.011) : 0.75; vec3 n = normalize(vec3(hh(q - vec2(e, 0)) - hh(q + vec2(e, 0)), 2.0 * e, hh(q - vec2(0, e)) - hh(q + vec2(0, e))));
	vec4 m = texture(mask_tex, (q - ORG) / SZ); float big = rfbm(q * 0.035), mid = rfbm(q * 0.21 + 3.0), steep = smoothstep(0.80, 0.60, n.y + (mid - 0.5) * 0.14);
	Surf g = surf(v_w * 0.33, n, lay.x); g.c = tint(g.c, t_ground, sat.x);
	if (d < 90.0) { Surf f = surf(v_w * 0.061 + 5.0, n, lay.x); g.c *= mix(0.72, 1.3, f.h); g.dn = mix(g.dn, g.dn + f.dn * 0.7, 0.8); } else g.c *= mix(0.8, 1.2, big);
	Surf al = surf(v_w * 0.27 + 9.0, n, lay.w); al.c = tint(al.c, t_alt, sat.w); g = blend(g, al, clamp(smoothstep(0.35, 0.75, (m.r * 0.6 + big * 0.6) * alt_k), 0.0, 1.0));
	Surf ru = surf(v_w * 0.42, n, lay.z); ru.c = tint(ru.c, t_rub, sat.z); g = blend(g, ru, clamp(m.a * 0.9 + smoothstep(0.55, 0.8, mid) * 0.35, 0.0, 1.0));
	if (strata_k > 0.0 && d < 160.0) {   // 貼地層次（T20）：風蝕沙紋、露出的岩板、碎石坡，交界一兩公尺
		float za = rfbm(q * 0.026 + 20.0), zb = rfbm(q * 0.031 + 50.0), fl = smoothstep(0.90, 0.97, n.y), nr = smoothstep(160.0, 40.0, d);
		float rip = smoothstep(0.50, 0.58, za) * fl * nr, ph = dot(q, vec2(0.83, 0.56)) * 5.2 + (rfbm(q * 0.35) - 0.5) * 9.0, sw = sin(ph); if (rip > 0.01) { float pk = 1.0 - abs(sw); g.dn += vec3(0.83, 0.0, 0.56) * cos(ph) * 0.42 * rip; g.c *= mix(1.0, mix(0.72, 1.18, pow(0.5 + 0.5 * sw, 1.5)), rip); g.h = mix(g.h, 0.5 + 0.5 * sw, rip * 0.6); }
		float pl = smoothstep(0.60, 0.65, zb + (mid - 0.5) * 0.10) * nr; if (pl > 0.01) { Surf k = surf(vec3(q.x, v_w.y, q.y) * 0.19, n, lay.y); vec2 cq = q * 0.62 + (rfbm(q * 0.9) - 0.5) * 0.7, ci = floor(cq), cf = fract(cq); float f1 = 9.0, f2 = 9.0; for (int yy = -1; yy < 2; yy++) for (int xx = -1; xx < 2; xx++) { vec2 oo = vec2(float(xx), float(yy)), rr = oo + vec2(rh(ci + oo + 3.0), rh(ci + oo + 31.0)) - cf; float dd = dot(rr, rr); if (dd < f1) { f2 = f1; f1 = dd; } else f2 = min(f2, dd); } float ck = mix(0.45, 1.0, smoothstep(0.02, 0.10, sqrt(f2) - sqrt(f1))); k.c = mix(vec3(0.045, 0.022, 0.015), strata_pal(0.22 + 0.42 * rh(ci + 7.0)) * mix(0.45, 0.95, k.h), ck) * 0.78; if (d < 30.0) { Surf kk = surf(v_w * 0.52 + 3.0, n, lay.y); float kn = smoothstep(30.0, 8.0, d); k.c *= mix(1.0, 0.6 + 0.8 * kk.h, kn); k.dn = k.dn * 0.7 + kk.dn * 0.9 * kn; } k.r = 0.92; k.h = mix(0.1, 0.55 + 0.4 * k.h, ck); g.c *= mix(1.0, 0.55 + 0.45 * ck, pl); g = blend(g, k, pl); }
	}
	float riv = 0.0; if (strata_k > 0.0) { riv = smoothstep(11.0, 6.5, abs(q.x - river_x(q.y)) + (mid - 0.5) * 5.0) * smoothstep(222.0, 250.0, q.y) * smoothstep(735.0, 700.0, q.y); g.c = mix(g.c, g.c * 0.82 + vec3(0.030, 0.022, 0.014), 1.0); if (riv > 0.01) { vec2 cq = q * 0.9 + (mid - 0.5) * 2.0, ci = floor(cq), cf = fract(cq); float f1 = 9.0, f2 = 9.0; for (int yy = -1; yy < 2; yy++) for (int xx = -1; xx < 2; xx++) { vec2 oo = vec2(float(xx), float(yy)), rr = oo + vec2(rh(ci + oo), rh(ci + oo + 17.0)) - cf; float dd = dot(rr, rr); if (dd < f1) { f2 = f1; f1 = dd; } else f2 = min(f2, dd); } float ck = smoothstep(0.02, 0.16, sqrt(f2) - sqrt(f1)); g.c = mix(g.c, mix(vec3(0.070, 0.040, 0.026), vec3(0.34, 0.245, 0.165) * mix(0.8, 1.15, g.h), ck), riv * 0.9); g.r = mix(g.r, 0.85, riv); } }   // 龜裂的淺色泥板
	if (steep > 0.01) { Surf r1 = surf(v_w * vec3(0.16, 0.11, 0.16), n, lay.y), r2 = surf(v_w * 0.045 + 2.0, n, lay.y); r1.c = tint(r1.c * mix(0.55, 1.35, r2.h), t_rock, sat.y); if (strata_k > 0.0) r1.c = mix(r1.c, strata(v_w, 1.0) * mix(0.6, 1.25, r1.h) * mix(0.8, 1.2, r2.h), strata_k); if (strata_k > 0.0) r1.c *= mix(0.36, 1.0, smoothstep(0.5, 9.0, v_w.y)); r1.dn = r1.dn * 1.2 + r2.dn * 1.6; r1.h = r1.h * 0.6 + r2.h * 0.4; g = blend(g, r1, steep); }
	if (strata_k > 0.0) g.c = mix(vec3(dot(g.c, vec3(0.3, 0.59, 0.11))), g.c, mix(0.80, 1.0, steep));   // 地面彩度降兩成，蟲與主角才跳得出來
	float near = exp(-d * 0.012); vec3 nn = normalize(n + g.dn * mix(0.45, 1.25, near)); float cav = clamp(g.cav, 0.0, 2.0);
	float burn = lava_k * smoothstep(0.25, 0.8, m.r * (0.6 + 0.6 * mid)); vec3 c = g.c * mix(1.0, strata_k > 0.0 ? 0.62 : 0.42, burn) * mix(0.72, 1.12, cav * 0.5);
	float pud = smoothstep(0.30, 0.10, g.h) * smoothstep(0.93, 0.99, n.y) * smoothstep(0.45, 0.7, big) * wet; c *= 1.0 - 0.45 * pud;   // 低窪積水：暗、亮面
	if (strata_k > 0.0) c *= cloud_shade(q);
	ALBEDO = c * mix(0.6, 1.0, m.b); NORMAL = normalize((VIEW_MATRIX * vec4(mix(nn, n, pud * 0.9), 0.0)).xyz); ROUGHNESS = mix(clamp(g.r * 1.05, 0.45, 1.0), 0.10, pud); SPECULAR = 0.42; AO = m.b * mix(0.55, 1.0, min(cav, 1.0)); AO_LIGHT_AFFECT = 0.35;
	if (lava_k > 0.0) {   // 裂縫深處的火光、岩縫裡沒熄的餘燼
		float dep = smoothstep(0.35, 1.0, m.g), fl = rfbm(vec2(q.x * 0.23 + q.y * 0.11, v_w.y * 0.4 - TIME * 0.35)); vec3 hot = mix(vec3(1.0, 0.09, 0.02), vec3(1.0, 0.34, 0.07), fl);
		float vein = smoothstep(0.016, 0.0, abs(rn(q * 0.42 + 4.0) - 0.5)) * smoothstep(0.35, 0.7, rn(q * 1.3)) * smoothstep(0.60, 0.8, rfbm(q * 0.052 + 9.0)) * n.y, pulse = 0.75 + 0.25 * sin(TIME * 0.9 + q.x * 0.06 + q.y * 0.04);
		EMISSION = hot * (dep * dep * (0.25 + 1.5 * fl * fl) * 1.5 + vein * (0.30 + ignite * 3.0) * (1.0 - g.h) * pulse) + hot * ignite * smoothstep(0.62, 0.30, g.h) * n.y * (0.4 + fl) * 1.3;
	}
}
