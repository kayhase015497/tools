#include "res://shaders/pbr.gdshaderinc"
#include "res://shaders/strata.gdshaderinc"
uniform vec3 haze2 = vec3(0.098, 0.052, 0.072);   // 最遠處轉冷
uniform float strata_p = 0.0;   // >0：岩石改用大峽谷岩層色
// 大型景物（第三輪）：tools-src/rift/sculpt 的雕刻模型，虛擬幾何。頂點色 r＝材質編號、g＝自發光、b＝明暗變化；a＝遮蔽
// 材質：0 岩 1 石造／混凝土 2 深色金屬 3 青銅金 4 發光刻線 5 骨 6 蟲甲肉 7 發光囊 8 樹皮 9 鏽鐵 10 水晶
uniform sampler2D vg_verts : filter_nearest, repeat_disable;
uniform sampler2D vg_corners : filter_nearest, repeat_disable;
uniform vec3 dust = vec3(0.23, 0.15, 0.12);
uniform vec3 t_rock = vec3(0.36, 0.33, 0.33);
uniform vec3 glow_c = vec3(0.15, 0.95, 1.0);
uniform vec3 sac_c = vec3(1.0, 0.36, 0.08);
uniform float moss = 0.0;
uniform vec4 haze = vec4(0.0);                 // 遠景剪影自己的霧：rgb＝霧色、a＝濃度（0＝用場景的霧）
varying vec3 v_w; varying vec3 v_n; varying vec4 v_c; varying flat int v_id;
vec3 un_oct(float f) { float a = floor(f / 4096.0), b = f - a * 4096.0; vec2 p = vec2(a, b) / 4095.0 * 2.0 - 1.0; vec3 n = vec3(p, 1.0 - abs(p.x) - abs(p.y)); if (n.z < 0.0) n.xy = (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0); return normalize(n); }
void vertex() {
	int c0 = int(INSTANCE_CUSTOM.x), k = VERTEX_ID, n = int(INSTANCE_CUSTOM.y + 0.5) * 3;
	if (VERTEX_ID >= n) k = 0; else { int m = k % 3; if (m == 1) k += 1; else if (m == 2) k -= 1; }
	int ci = c0 + k, vi = int(texelFetch(vg_corners, ivec2(ci & 4095, ci >> 12), 0).r); ivec2 t = ivec2((vi & 2047) * 2, vi >> 11);
	vec4 a = texelFetch(vg_verts, t, 0), b = texelFetch(vg_verts, t + ivec2(1, 0), 0); float q = b.z;
	VERTEX = a.xyz; NORMAL = un_oct(a.w); v_c = vec4(floor(q / 65536.0) / 255.0, mod(floor(q / 256.0), 256.0) / 255.0, mod(q, 256.0) / 255.0, b.w); v_id = int(v_c.r * 16.0); v_w = (MODEL_MATRIX * vec4(a.xyz, 1.0)).xyz; v_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec3 n = normalize(v_n); float d = length(VERTEX), ao = v_c.a, gl = v_c.g; int id = v_id;
	float lay = id == 0 || id == 1 ? 1.0 : id == 2 || id == 3 || id == 4 ? 6.0 : id == 5 ? 8.0 : id == 6 || id == 7 ? 5.0 : id == 8 ? 4.0 : id == 9 ? 7.0 : 8.0;
	vec3 sc = id == 8 ? vec3(0.34, 0.15, 0.34) : id == 6 ? vec3(0.34) : id == 5 ? vec3(0.5) : vec3(0.28);
	Surf s = surf(v_w * sc, n, lay), b = surf(v_w * 0.061 + 3.0, n, 1.0); float dk = 1.0;
	if (d < 26.0) { Surf f = surf(v_w * sc * 3.7 + 1.7, n, lay); float k = smoothstep(26.0, 6.0, d); s.dn += f.dn * 0.8 * k; dk = mix(1.0, 0.62 + 0.76 * f.h, k); }   // 靠近才疊的第二層細節
	vec3 c; float ro = clamp(s.r, 0.45, 1.0), me = 0.0, bump = 1.1, sp = 0.42; vec3 em = vec3(0.0);
	if (id == 0) { c = strata_p > 0.0 ? strata(v_w, strata_p) * mix(0.62, 1.25, s.h) * mix(0.8, 1.2, b.h) : tint(s.c * mix(0.55, 1.35, b.h), t_rock * mix(0.8, 1.2, v_c.b), 0.6); }
	else if (id == 1) { c = tint(s.c * mix(0.7, 1.15, b.h), mix(vec3(0.30, 0.29, 0.285), vec3(0.42, 0.395, 0.37), v_c.b), 0.25); float st = smoothstep(0.55, 0.8, rn(vec2(v_w.x * 0.9 + v_w.z * 0.9, v_w.y * 0.05)) + 0.25 * s.h) * (1.0 - abs(n.y)); c *= 1.0 - 0.5 * st; bump = 0.75; }   // 雨痕往下流
	else if (id == 2) { c = mix(vec3(0.085, 0.095, 0.108), vec3(0.190, 0.205, 0.228), s.h * 0.35 + b.h * 0.3) * mix(0.8, 1.25, v_c.b); float ru = smoothstep(0.66, 0.92, rn(vec2((v_w.x + v_w.z) * 0.55, v_w.y * 0.10)) * 0.55 + rfbm(v_w.xz * 0.16) * 0.35 + 0.35 * (1.0 - ao)); c = mix(c, vec3(0.13, 0.055, 0.028) * (0.5 + s.h), ru * 0.7); me = (strata_p > 0.0 ? 0.25 : 0.85) * (1.0 - ru); if (strata_p > 0.0) c *= vec3(1.02, 0.95, 0.84); ro = mix(0.42, 0.9, ru); bump = 0.5; }   // 平原：金屬度壓低，不然整艘映成天空的紅色
	else if (id == 3) { c = vec3(0.46, 0.30, 0.10) * (0.55 + 0.7 * s.h); float pa = smoothstep(0.45, 0.75, rfbm(v_w.xy * 0.8 + v_w.z * 0.6 + 4.0) + 0.25 * (1.0 - ao)); c = mix(c, vec3(0.07, 0.17, 0.145), pa * 0.7); me = 0.9 - 0.7 * pa; ro = mix(0.36, 0.8, pa); bump = 0.5; }   // 銅綠
	else if (id == 4) { c = vec3(0.02); em = glow_c * gl * (2.2 + 1.3 * sin(TIME * 0.7 + v_w.x * 0.11 + v_w.y * 0.16)) * smoothstep(0.15, 0.5, rn(v_w.xy * 1.3 + v_w.z)); ro = 0.3; }
	else if (id == 5) { c = mix(vec3(0.17, 0.115, 0.07), mix(vec3(0.27, 0.205, 0.13), vec3(0.37, 0.295, 0.195), v_c.b), smoothstep(0.0, 0.5, b.h)) * mix(0.92, 1.05, s.h); c = mix(c, vec3(0.13, 0.055, 0.035), smoothstep(0.55, 0.20, ao) * 0.7); ro = 0.58; bump = 0.35; }
	else if (id == 6) { c = mix(vec3(0.050, 0.018, 0.024), vec3(0.17, 0.060, 0.068), s.h) * mix(0.8, 1.3, v_c.b); ro = mix(0.62, 0.24, smoothstep(0.3, 0.75, s.h)); sp = 0.6; }
	else if (id == 7) { vec3 vo = VIEW; float fr = pow(1.0 - clamp(dot(NORMAL, vo), 0.0, 1.0), 1.5), ve = smoothstep(0.10, 0.0, abs(rn(v_w.xy * 1.4 + v_w.z) - 0.5)); c = vec3(0.10, 0.02, 0.01); em = sac_c * (1.5 - fr) * (0.8 + 0.45 * sin(TIME * 1.6 + v_w.x + v_w.z * 0.7)) * mix(1.0, 0.35, ve) * 2.1; ro = 0.2; sp = 0.7; bump = 0.3; }
	else if (id == 8) { c = mix(vec3(0.040, 0.032, 0.030), vec3(0.150, 0.118, 0.100), smoothstep(0.1, 0.8, s.h)) * mix(0.7, 1.25, b.h); bump = 1.4; }
	else if (id == 9) { c = mix(vec3(0.07, 0.025, 0.014), vec3(0.30, 0.125, 0.06), s.h); me = 0.3; ro = 0.85; }
	else { float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0), ve = smoothstep(0.07, 0.0, abs(fract(dot(v_w - VIEW * 0.4, vec3(0.5, 0.8, 0.4))) - 0.5)); c = vec3(0.16, 0.012, 0.03); em = vec3(1.0, 0.08, 0.14) * (0.10 + 0.55 * fr + 0.5 * ve) * 0.7; ro = 0.14; sp = 0.8; bump = 0.25; }
	c *= dk; vec3 nn = normalize(n + s.dn * bump + b.dn * (id == 0 ? 0.8 : 0.2));
	float up = nn.y + s.h * 0.35 - 0.1;
	if (id != 4 && id != 7 && id != 10) {
		if (moss > 0.0) { float mk = moss * smoothstep(id == 8 ? 0.30 : 0.18, 0.72, up + 0.35 * (rfbm(v_w.xz * 0.22) - 0.5) + 0.20 * smoothstep(9.0, 0.0, v_w.y)); if (mk > 0.01) { Surf g = surf(v_w * 0.55, n, 3.0); vec3 mc = mix(vec3(0.045, 0.115, 0.055), vec3(0.085, 0.185, 0.070), g.h) * mix(0.7, 1.4, rn(v_w.xz * 0.35)); c = mix(c, mc, mk); ro = mix(ro, 0.95, mk); me *= 1.0 - mk; nn = normalize(mix(nn, normalize(n + g.dn), mk * 0.7)); } }
		else { float dk2 = smoothstep(0.50, 0.95, up) * 0.75; c = mix(c, dust * (0.5 + 0.7 * s.h), dk2); ro = mix(ro, 0.95, dk2); me *= 1.0 - dk2; }
	}
	if (strata_p > 0.0) c *= cloud_shade(v_w.xz);
	if (moss > 0.0) em += vec3(0.030, 0.062, 0.095) * pow(1.0 - clamp(dot(normalize(mat3(VIEW_MATRIX) * nn), VIEW), 0.0, 1.0), 3.0) * ao;   // 夜裡的冷色邊光，樹幹不會黑成一片
	ALBEDO = c * mix(0.5, 1.0, ao) * mix(0.75, 1.1, s.cav * 0.5); METALLIC = me; ROUGHNESS = ro; SPECULAR = sp; EMISSION = em; NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz); AO = ao * mix(0.6, 1.0, min(s.cav, 1.0)); AO_LIGHT_AFFECT = 0.25;
#ifdef FAR
	FOG = vec4(mix(haze.rgb, haze2, smoothstep(450.0, 1300.0, d)), 1.0 - exp(-d * haze.a - 0.6 * smoothstep(70.0, -20.0, v_w.y)));
#endif
}
