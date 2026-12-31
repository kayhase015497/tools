// 艦體損傷（Build 79；對應網頁 engine/hull-damage.js，兩邊公式要一起改）
// 每艘受損的大艦在 dmg_tex 佔一列：0～7＝彈孔（中心 xyz, 半徑｜出現時刻, 亂數, 最近受熱時刻, 0），8～11＝斷口（中心 xyz, −半徑｜出現時刻, 法線 xyz）。
// pack＝損傷 d ＋ 4×列號（軍團 +256）。d：0～1 受損、1～2 瀕死（燈光閃滅）、2～3 殘骸（燈光熄滅）
uniform sampler2D dmg_tex : filter_nearest, repeat_disable;
uniform float dmg_now = 0.0;

float h3(vec3 q) { vec3 f = fract(q * vec3(0.1031, 0.1137, 0.0973)); f += dot(f, f.zyx + 31.32); return fract((f.x + f.y) * f.z); }
// Build 93：假艙室（interior mapping；對應網頁 hull-damage.js 的 rooms，兩邊公式要一起改）。平面上不放任何模型，只算「視線穿過這一點之後，會先碰到房間的哪一面牆」。
// g＝格座標、D＝視線（每往內 1 格的位移）、N＝表面法線。回傳（明度, 火光, 燈光與螢幕, 是不是隔牆本身）
vec4 rooms(vec3 g, vec3 D, vec3 N, float T, float live) {
	const vec3 R = vec3(0.55, 0.40, 0.50); vec3 q0 = (g - vec3(0.6, 0.2, 0.4) + D * 0.012) / R, c = floor(q0), q = q0 - c, d = D / R; d = mix(d, vec3(1e-3), lessThan(abs(d), vec3(1e-3)));
	vec3 t3 = (step(vec3(0.0), d) - q) / d; float t = min(t3.x, min(t3.y, t3.z)); vec3 h = clamp(q + d * t, 0.0, 1.0); float r = h3(c + 20.0), r2 = h3(c * 1.7 + 51.0); bool isy = t3.y <= t, up = d.y > 0.0;
	vec2 uv = isy ? h.xz : (t3.x <= t ? h.zy : h.xy), e = min(uv, 1.0 - uv); float ao = smoothstep(0.0, 0.22, min(e.x, e.y)) * 0.6 + 0.4;
	float grate = smoothstep(0.30, 0.42, abs(fract(uv.x * 7.0) - 0.5)) * 0.6 + 0.4, seam = (1.0 - smoothstep(0.42, 0.47, max(abs(fract(uv.x * 2.0) - 0.5), abs(fract(uv.y * 3.0) - 0.5)))) * 0.45 + 0.55, pipe = smoothstep(0.70, 0.74, uv.y) * (1.0 - smoothstep(0.86, 0.90, uv.y));
	float bk = h3(vec3(floor(uv * vec2(7.0, 6.0)), r * 91.0) + 3.0), desk = smoothstep(0.22, 0.24, uv.y) * (1.0 - smoothstep(0.55, 0.57, uv.y)) * step(0.45, r2);
	float lum = (isy ? (up ? 0.55 : grate * 0.5) : seam * (pipe * 0.5 + 0.75) * (1.0 - desk * bk * 0.6)) * ao * (1.0 - clamp(t * 0.75, 0.0, 0.5));
	float on = step(0.52, r) * live * step(0.22, fract(sin(floor(T * 9.0 + r * 70.0)) * 43758.5)), strip = isy ? (up ? (1.0 - smoothstep(0.07, 0.11, abs(uv.x - 0.5))) * smoothstep(0.05, 0.1, e.y) : 0.0) : desk * step(0.62, bk) * 0.55, lamp = on * (strip + lum * 0.16);
	float fire = step(r2, 0.40) * ((1.0 - h.y) * 0.75 + 0.25) * ao * (sin(T * (r * 5.0 + 6.0) + r2 * 60.0) * 0.22 + 0.78) * (lum * 0.6 + 0.5);
	vec3 f3 = min(q, 1.0 - q) + abs(N); float solid = max(1.0 - smoothstep(0.055, 0.075, min(f3.x, min(f3.y, f3.z))), step(fract(r * 7.31 + r2), 0.26)); return vec4(lum, fire, lamp, solid);
}

#ifdef CUT
// Build 89：結構破壞（對應網頁 hull-damage.js）。每艘一層，56×32×20 格攤成 4×5 片；R＝缺口場（0.5 是邊界，±1.5 格線性）、G＝淺坑、B＝焦黑
uniform sampler2DArray carve_tex : filter_linear, repeat_disable;
vec4 carve_tile(vec2 zx, float q, float layer) { float r = floor(q / 4.0 + 0.01); return textureLod(carve_tex, vec3(((q - r * 4.0) * 56.0 + zx.x) / 224.0, (r * 32.0 + zx.y) / 160.0, layer), 0.0); }
vec4 carve_at(vec3 g, float layer) { float y = clamp(g.y - 0.5, 0.0, 18.999), y0 = floor(y); vec2 zx = vec2(clamp(g.z, 0.5, 55.5), clamp(g.x, 0.5, 31.5)); return mix(carve_tile(zx, y0, layer), carve_tile(zx, y0 + 1.0, layer), y - y0); }
// 缺口距離（格；正＝已經炸掉）：鋼板一塊一塊缺，再加撕裂邊
float tear_at(vec3 g, float f, sampler2D det, float L, float amp) { return (f - 0.5) * 3.0 + ((h3(floor(g * vec3(1.9, 2.6, 1.5) + 40.0)) - 0.5) + (h3(floor(g * vec3(5.3, 6.1, 4.3) + 90.0)) - 0.5) * 0.24 + (textureLod(det, g.xz * 0.31 + g.y * 0.23, L).a - 0.5) * 0.4) * amp; }
// 王蟲的甲殼：不是鋼板，撕裂邊是平滑彎曲的鋸齒弧，沒有方塊
float tear_bio(vec3 g, float f, sampler2D det, float L) { float w = sin(g.x * 2.3 + sin(g.z * 1.9 + g.y * 1.1) * 1.4) * sin(g.y * 2.7 + sin(g.x * 1.3) * 1.6); float sp = abs(fract(g.x * 0.9 + g.y * 0.7 + w * 0.5) - 0.5) * 2.0; return (f - 0.5) * 3.0 + w * 0.32 + (sp - 0.5) * 0.30 + (textureLod(det, g.xy * 0.31 + g.z * 0.23, L).a - 0.5) * 0.22; }
#endif

// 每往內 1 單位深度，視線橫向移動多少（模型座標，無單位）。用螢幕導數求，不需要矩陣
vec3 hull_ray(vec3 vp, vec3 lp) {
	vec3 dx = dFdx(vp), dy = dFdy(vp), lx = dFdx(lp), ly = dFdy(lp), n = normalize(cross(dx, dy)), v = normalize(vp); float c = dot(v, n);
	vec3 t = v / (abs(c) < 0.25 ? (c < 0.0 ? -0.25 : 0.25) : c) - n; if (c < 0.0) t = -v / min(c, -0.25) - n;
	float a = dot(dx, dx), b = dot(dx, dy), d = dot(dy, dy), e = dot(t, dx), f = dot(t, dy), k = max(a * d - b * b, 1e-20);
	return (lx * (e * d - f * b) + ly * (f * a - e * b)) / k * inversesqrt(max(dot(lx, lx) / max(a, 1e-20), 1e-20));
}

void hull_damage(vec3 p, vec3 ln, vec3 ray, float px, float pack, sampler2D det, float t, inout vec3 alb, inout float rough, inout float metal, inout vec3 em, inout float spec) {
	float slot = floor(pack / 4.0), d = pack - slot * 4.0, foe = step(256.0, slot), die = clamp(d - 1.0, 0.0, 1.0); int row = int(slot - foe * 256.0 + 0.5);
	float sc = 0.0, hl = 0.0, inn = 0.0, g = 0.0, gi = 0.0;
#ifdef CUT
	int nw = 12;
#else
	int nw = texelFetch(dmg_tex, ivec2(24, row), 0).x < -0.5 ? 24 : 12;   // Build 94：44 欄起＝超硬大船的淺坑（黑塔空間站、仙舟無畏級）
#endif
	if (row > 0) for (int i = 0; i < nw; i++) {
		int col = i < 12 ? i * 2 : i * 2 + 20; vec4 A = texelFetch(dmg_tex, ivec2(col, row), 0); if (A.w == 0.0) continue;
		vec4 B = texelFetch(dmg_tex, ivec2(col + 1, row), 0); float age = max(dmg_now - B.x, 0.0), cut = step(A.w, 0.0), r = cut > 0.5 ? -A.w : A.w * (1.0 - 0.5 * exp(-age * 0.8)); vec3 q = (p - A.xyz) / r;
		float d0 = length(q); if (d0 > 1.75) continue;
		float L = max(log2(px / r * 90.0), 0.0), sd = cut > 0.5 ? 0.37 : B.y; vec4 s1 = textureLod(det, q.xz * 0.21 + q.y * 0.13 + sd, L), s2 = textureLod(det, q.zy * 0.37 + q.x * 0.23 + sd * 1.7, L);
		float n = (s1.a + s2.a - 1.0) * 0.85, m = (s1.b + s2.b - 1.0) * 0.55, vein = smoothstep(0.80, 1.0, 1.0 - abs(s2.a - 0.5) * 11.0) * smoothstep(0.42, 0.60, s1.b);
		if (cut > 0.5) {   // 斷口：沿切面一圈焦黑，邊緣燒紅後冷卻
			float e = abs(dot(q, B.yzw)) * 2.4 + n * 0.7 + m * 0.5, h = exp(-age / 8.0); sc = max(sc, 1.0 - smoothstep(0.25, 1.25, e)); g += (1.0 - smoothstep(0.0, 0.10, e)) * smoothstep(0.46, 0.62, s1.r * 0.35 + s2.a * 0.65) * 0.7 * h + vein * (1.0 - smoothstep(0.15, 0.6, e)) * 0.45 * h * h;
		} else {
			float e = d0 + n * 0.9 + m * 0.6, h = exp(-max(dmg_now - B.z, 0.0) / 11.0), w = (e - 0.355) / 0.032;
#ifdef CUT
			sc = max(sc, (1.0 - smoothstep(0.42, 1.2, e)) * 0.6); w = 9.0;
#else
			sc = max(sc, 1.0 - smoothstep(0.42, 1.2, e));
#endif
			g += exp(-w * w) * smoothstep(0.34, 0.56, s1.b * 0.6 + s2.r * 0.4) * 1.1 * h + vein * (1.0 - smoothstep(0.36, 0.75, e)) * 0.32 * h * h;
#ifdef CUT
			float o = 0.0;   // 受損版是真的挖空，不再畫假的破口
#else
			float o = 1.0 - smoothstep(0.31, 0.34, e);
#endif
			if (o > 0.0) {   // 破口：先看到撕裂的外殼厚度，再往裡是甲板骨架
				float e1 = length(q + ray * 0.16) + n * 0.55 + m * 0.4, deep = 1.0 - smoothstep(0.27, 0.32, e1);   // Build 94：坑底改用假艙室（原本是平面格線）
				vec4 rm = rooms(q * 3.4 + B.y * 40.0, ray - ln, ln, t, h * 0.6 + 0.4); float fine = 1.0 - smoothstep(0.02, 0.09, px / r), lum = mix(0.35, rm.x * (1.0 - rm.w * 0.45), fine), fire = mix(0.22, rm.y * (1.0 - rm.w), fine);
				hl = max(hl, o); inn = mix(0.016, lum * 0.11 + 0.004, deep); gi = mix(h * h * 0.10 * smoothstep(0.50, 0.62, s1.a), fire * (h * 1.5 + 0.15) + rm.z * fine * (1.0 - rm.w) * 0.35 + die * step(d, 2.0) * 0.5 * smoothstep(0.55, 0.72, s1.b) * (0.6 + 0.4 * sin(t * 19.0 + B.y * 40.0)), deep);
			}
		}
	}
	// Build 94：光束熔痕（26 欄起，每筆 3 格：起點, 半寬｜終點, 亂數｜開始時刻, 結束時刻, 強度, 0）。線段上每一點各有自己被燒到的時刻，從白熱、橘紅冷卻到焦黑
	if (row > 0) for (int i = 0; i < 6; i++) {
		vec4 A = texelFetch(dmg_tex, ivec2(26 + i * 3, row), 0); if (A.w <= 0.0) continue;
		vec4 B = texelFetch(dmg_tex, ivec2(27 + i * 3, row), 0), C = texelFetch(dmg_tex, ivec2(28 + i * 3, row), 0); vec3 ab = B.xyz - A.xyz, v = p - A.xyz;
		float u = min(clamp(dot(v, ab) / max(dot(ab, ab), 1e-9), 0.0, 1.0), clamp((dmg_now - C.x) / max(C.y - C.x, 0.01), 0.0, 1.0)); vec3 q0 = v - ab * u, q = q0 - ln * dot(q0, ln) * 0.7; float dd = length(q) / A.w; if (dd > 4.5) continue;
		float age = max(dmg_now - mix(C.x, C.y, u), 0.0), L = max(log2(px / A.w * 60.0), 0.0); vec3 k = p / A.w; vec4 t1 = textureLod(det, k.xz * 0.09 + k.y * 0.07 + B.w, L), t2 = textureLod(det, k.zy * 0.21 + k.x * 0.17, L);
		float e = dd + (t1.a - 0.5) * 1.5 + (t2.a - 0.5) * 0.9, rm = (e - 1.05) / 0.16, hot = exp(-age / 4.5), wh = exp(-age / 0.55), core = 1.0 - smoothstep(0.45, 0.95, e), crust = smoothstep(0.40, 0.62, t2.b * 0.6 + t1.r * 0.4 + hot * 0.25);
		sc = max(sc, (1.0 - smoothstep(0.9, 3.4, e)) * (0.5 + 0.45 * exp(-age / 45.0))); g += core * (hot * (crust * 1.1 + 0.25) + wh * 2.4) + (1.0 - smoothstep(0.8, 2.4, e)) * wh * 0.7 + exp(-rm * rm) * hot * 0.55;
	}
	float fl = step(0.45, fract(sin(floor(t * 17.0) + floor(p.z * 0.35 / max(length(p) * 0.02, 1e-3)) * 3.1) * 43758.5)), lamp = d > 1.0 ? mix(1.0, fl * 0.7, min(die * 1.6, 1.0)) * clamp(3.0 - d, 0.0, 1.0) : 1.0;
	alb = mix(alb * (1.0 - 0.90 * sc) + 0.006 * sc, vec3(inn), hl); rough = mix(rough, 0.92, max(sc * 0.9, hl)); metal *= 1.0 - max(sc * 0.75, hl); spec = mix(spec, 0.06, max(sc * 0.8, hl)); em *= lamp * (1.0 - sc) * (1.0 - hl);
	g = mix(min(g, 2.8), gi, hl); if (g > 0.003) { float k = smoothstep(0.25, 1.1, g); em += (foe > 0.5 ? mix(vec3(0.24, 0.04, 0.55), vec3(1.2, 0.5, 2.0), k) : mix(vec3(0.60, 0.05, 0.006), vec3(2.0, 0.66, 0.12), k)) * g * (0.88 + 0.12 * sin(t * 5.0 + p.z * 3.0)); }
}
