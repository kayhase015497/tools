// 艦體損傷（Build 79；對應網頁 engine/hull-damage.js，兩邊公式要一起改）
// 每艘受損的大艦在 dmg_tex 佔一列：0～7＝彈孔（中心 xyz, 半徑｜出現時刻, 亂數, 最近受熱時刻, 0），8～11＝斷口（中心 xyz, −半徑｜出現時刻, 法線 xyz）。
// pack＝損傷 d ＋ 4×列號（軍團 +256）。d：0～1 受損、1～2 瀕死（燈光閃滅）、2～3 殘骸（燈光熄滅）
uniform sampler2D dmg_tex : filter_nearest, repeat_disable;
uniform float dmg_now = 0.0;

#ifdef CUT
// Build 89：結構破壞（對應網頁 hull-damage.js）。每艘一層，56×32×20 格攤成 4×5 片；R＝缺口場（0.5 是邊界，±1.5 格線性）、G＝淺坑、B＝焦黑
uniform sampler2DArray carve_tex : filter_linear, repeat_disable;
vec4 carve_tile(vec2 zx, float q, float layer) { float r = floor(q / 4.0 + 0.01); return textureLod(carve_tex, vec3(((q - r * 4.0) * 56.0 + zx.x) / 224.0, (r * 32.0 + zx.y) / 160.0, layer), 0.0); }
vec4 carve_at(vec3 g, float layer) { float y = clamp(g.y - 0.5, 0.0, 18.999), y0 = floor(y); vec2 zx = vec2(clamp(g.z, 0.5, 55.5), clamp(g.x, 0.5, 31.5)); return mix(carve_tile(zx, y0, layer), carve_tile(zx, y0 + 1.0, layer), y - y0); }
float h3(vec3 q) { vec3 f = fract(q * vec3(0.1031, 0.1137, 0.0973)); f += dot(f, f.zyx + 31.32); return fract((f.x + f.y) * f.z); }
// 缺口距離（格；正＝已經炸掉）：鋼板一塊一塊缺，再加撕裂邊
float tear_at(vec3 g, float f, sampler2D det, float L, float amp) { return (f - 0.5) * 3.0 + ((h3(floor(g * vec3(1.9, 2.6, 1.5) + 40.0)) - 0.5) + (h3(floor(g * vec3(5.3, 6.1, 4.3) + 90.0)) - 0.5) * 0.24 + (textureLod(det, g.xz * 0.31 + g.y * 0.23, L).a - 0.5) * 0.4) * amp; }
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
	if (row > 0) for (int i = 0; i < 12; i++) {
		vec4 A = texelFetch(dmg_tex, ivec2(i * 2, row), 0); if (A.w == 0.0) continue;
		vec4 B = texelFetch(dmg_tex, ivec2(i * 2 + 1, row), 0); float age = max(dmg_now - B.x, 0.0), cut = step(A.w, 0.0), r = cut > 0.5 ? -A.w : A.w * (1.0 - 0.5 * exp(-age * 0.8)); vec3 q = (p - A.xyz) / r;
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
				float e1 = length(q + ray * 0.16) + n * 0.55 + m * 0.4, deep = 1.0 - smoothstep(0.27, 0.32, e1); vec3 q2 = abs(fract((q + (ray - ln) * 0.5) * 3.1) - 0.5); float bars = smoothstep(0.38, 0.43, max(q2.x, max(q2.y, q2.z)));
				hl = max(hl, o); inn = mix(0.016, 0.002 + 0.020 * bars, deep); gi = mix(h * h * 0.10 * smoothstep(0.50, 0.62, s1.a), 0.42 * smoothstep(0.48, 0.66, s2.b) * (1.0 - bars) * h + die * step(d, 2.0) * 0.5 * smoothstep(0.55, 0.72, s1.b) * (1.0 - bars) * (0.6 + 0.4 * sin(t * 19.0 + B.y * 40.0)), deep);
			}
		}
	}
	float fl = step(0.45, fract(sin(floor(t * 17.0) + floor(p.z * 0.35 / max(length(p) * 0.02, 1e-3)) * 3.1) * 43758.5)), lamp = d > 1.0 ? mix(1.0, fl * 0.7, min(die * 1.6, 1.0)) * clamp(3.0 - d, 0.0, 1.0) : 1.0;
	alb = mix(alb * (1.0 - 0.90 * sc) + 0.006 * sc, vec3(inn), hl); rough = mix(rough, 0.92, max(sc * 0.9, hl)); metal *= 1.0 - max(sc * 0.75, hl); spec = mix(spec, 0.06, max(sc * 0.8, hl)); em *= lamp * (1.0 - sc) * (1.0 - hl);
	g = mix(min(g, 1.4), gi, hl); if (g > 0.003) { float k = smoothstep(0.25, 1.1, g); em += (foe > 0.5 ? mix(vec3(0.24, 0.04, 0.55), vec3(1.2, 0.5, 2.0), k) : mix(vec3(0.60, 0.05, 0.006), vec3(2.0, 0.66, 0.12), k)) * g * (0.88 + 0.12 * sin(t * 5.0 + p.z * 3.0)); }
}
