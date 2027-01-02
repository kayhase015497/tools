shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/pbr.gdshaderinc"
// 陸戰的蟲（R12、R13）。每頂點 CUSTOM0＝(色票, 明暗, 發光, 部位)、CUSTOM1.x＝擺動量。INSTANCE_CUSTOM＝(整數亂數＋步態相位, 品種＋.1×斷肢位元/16, 閃光, 狀態)
// 材質：甲殼＝松樹皮裂片的凹凸＋幾丁質油亮＋薄膜虹彩；腹部與關節＝皮革＋次表面透光；翅＝半透膜。不用純色塑膠
uniform vec3 pal[48];
uniform float glow_k = 1.5;
uniform float still = 0.0;
uniform float view_kind = -1.0;
uniform float rate = 1.0;
uniform float shell_k = 0.62;
uniform float ember_k = 0.5;
uniform float charge = 0.0;
uniform vec3 dust = vec3(0.23, 0.15, 0.12);
uniform int wound_n = 0;                // 肉搏中的蟲才有：被打到的地方（T6）
uniform vec4 wound[6];                  // 模型座標 xyz、w＝1 灼傷／2 掀殼 ＋ 熱度（0～0.9）
uniform vec4 dent = vec4(0.0);          // 凹陷中心、深度（模型單位）
uniform float flash_r = 0.0;            // >0：受擊白閃只亮命中點附近（公尺）
uniform vec3 dent_d = vec3(0.0, 0.0, -1.0);
varying flat vec4 v_i; varying vec4 v_a; varying vec3 v_o; varying vec3 v_on; varying float v_s; varying mat3 v_m; varying float v_t;
void vertex() {
	vec4 I = INSTANCE_CUSTOM; if (view_kind >= 0.0) I = vec4(0.3, view_kind, 0.0, 0.0);
	v_i = I; v_a = CUSTOM0; v_t = CUSTOM1.x; v_on = NORMAL; v_o = VERTEX; v_s = length(MODEL_MATRIX[2].xyz); v_m = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) / v_s; float part = CUSTOM0.a, w = CUSTOM1.x, sx = sign(VERTEX.x), sd = floor(I.x) * 0.618, dead = step(8.5, I.w), st = dead > 0.5 ? 9.0 : I.w, t = TIME * (1.0 - still) * (1.0 - dead) + sd * 40.0, atk = step(0.5, st) * step(st, 1.5);
	float air = view_kind >= 0.0 ? 1.0 : step(0.2, fract(I.w)) * (1.0 - dead);   // 飛著（R96）：翅膀猛拍、甲翅張開、腳收起；停在地上就收翅
	if (part > 0.5 && part < 1.5) { float f = sin(t * 62.0 * rate + sd * 9.0) * (1.0 - still) * (1.0 - dead) * mix(0.06, 1.0, air); VERTEX.y += f * w * w * 0.30 - dead * w * 0.10; VERTEX.x -= sx * (1.0 - air) * (1.0 - dead) * w * 0.16; VERTEX.z -= (1.0 - air) * (1.0 - dead) * w * 0.14; VERTEX.x -= sx * abs(f) * w * w * 0.05; }   // 膜翅
	else if (part < 2.5 && part > 1.5) { float a = (0.10 * sin(t * 3.1) - 0.22 * atk + dead * 0.16) * w; VERTEX.x += sx * a * 0.35; VERTEX.z += a * 0.25; if (view_kind < 0.0) { VERTEX.x += sx * air * w * 0.12; VERTEX.y += air * w * (0.13 + 0.03 * sin(t * 62.0 * rate)); } }   // 甲翅開合
	else if (part < 3.5 && part > 2.5 && view_kind < 0.0) {   // 足：三角步態，踩地段相對地面不動；死亡時往內蜷曲
		float leg = step(-0.05, VERTEX.z), ph = fract(I.x + 0.5 * step(0.0, sx) + 0.5 * leg), sw = smoothstep(0.58, 1.0, ph), u = ph < 0.58 ? mix(0.5, -0.5, ph / 0.58) : mix(-0.5, 0.5, sw * sw * (3.0 - 2.0 * sw)), k = w * w;
		u *= 1.0 - air; VERTEX.z -= air * k * (0.10 + 0.02 * sin(t * 4.0 + leg * 2.0)); VERTEX.y += air * k * 0.07;
		VERTEX.z += u * 0.20 * k * (1.0 - dead); VERTEX.y += (1.0 - air) * sin(3.14159 * clamp((ph - 0.58) / 0.42, 0.0, 1.0)) * 0.13 * k * (1.0 - dead); VERTEX.x -= sx * dead * k * 0.16; VERTEX.y += dead * k * 0.10;
	} else if (part < 4.5 && part > 3.5) { VERTEX.x += sx * sin(t * (atk > 0.5 ? 13.0 : 3.6)) * w * (0.02 + 0.05 * atk); VERTEX.y -= atk * w * 0.05; }   // 顎：攻擊時張合
	if (dent.w > 0.0 && part < 4.5) { float dr = distance(v_o, dent.xyz) * v_s, dk = exp(-dr * dr / 0.16); VERTEX += dent_d * dent.w * dk; VERTEX += normalize(v_o - dent.xyz + 1e-4) * dent.w * 0.35 * exp(-pow((dr - 0.62) / 0.20, 2.0)); NORMAL = normalize(NORMAL + normalize(v_o - dent.xyz + 1e-4) * dk * dent.w * 4.0); }   // 打到的地方凹進去、旁邊一圈鼓起來
	if (view_kind < 0.0 && part < 0.5 && st < 3.5) VERTEX.y += sin(t * 2.3 + VERTEX.z * 5.0) * 0.006;   // 呼吸
}
void fragment() {
	float kd = floor(v_i.y + 0.001); int k = int(kd + 0.5) * 8, id = int(v_a.x + 0.5); float sh = v_a.y * 1.275, gl = v_a.z, part = v_a.w, sd = floor(v_i.x) * 0.618, d = length(VERTEX); vec3 c = pal[k + id];
	float cut = floor(fract(v_i.y + 0.001) * 10.0 + 0.5); if (cut > 0.5 && ((cut < 3.5 && part > 2.5 && part < 3.5 && (cut > 1.5 ? v_o.x > 0.0 : v_o.x < 0.0) && v_o.z > -0.05) || (cut > 2.5 && cut < 3.5 && part > 4.5) || (cut > 3.5 && part > 0.5 && part < 2.5) || (cut > 4.5 && v_o.z > 0.34 && v_o.y > 0.07))) discard;   // 斷肢：1 左足 2 右足 3 再加水晶 4 翅膀 5 翅膀＋頭角
	vec3 N = FRONT_FACING ? NORMAL : -NORMAL, on = normalize(v_on); float ndv = clamp(dot(N, VIEW), 0.0, 1.0), fr = pow(1.0 - ndv, 3.0), dead = step(8.5, v_i.w), st = dead > 0.5 ? 9.0 : v_i.w, atk = step(0.5, st) * step(st, 1.5), stag = step(3.5, st) * step(st, 4.5);
	float ember = ember_k * (0.75 + 0.25 * sin(TIME * 1.7 + sd * 40.0)) * (1.0 + atk * 2.2);
	if (part > 0.5 && part < 1.5) {   // 膜翅：翅脈＋半透
		float v1 = abs(fract(v_o.z * 9.0 + v_o.x * 5.0) - 0.5), v2 = abs(fract(v_o.x * 11.0 - v_o.y * 6.0) - 0.5), vein = 1.0 - smoothstep(0.012, 0.05, min(v1, v2)); ivec2 q = ivec2(FRAGCOORD.xy); if (((q.x + q.y) & 1) == 0 && vein < 0.5) discard;
		ALBEDO = mix(vec3(0.16, 0.11, 0.08), vec3(0.04, 0.025, 0.02), vein); ROUGHNESS = 0.28; SPECULAR = 0.7; BACKLIGHT = vec3(0.45, 0.25, 0.14); NORMAL = N;
	} else if (id == 4) {   // 水晶角：內部發光、切面、根部漸暗
		vec3 dn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX))); float f = fract(sin(dot(floor((INV_VIEW_MATRIX * vec4(dn, 0.0)).xyz * 5.0 + v_o * 14.0), vec3(12.99, 78.23, 37.72))) * 43758.5); Surf s = surf(v_o * v_s * 1.6, on, 8.0);
		vec3 vo = VIEW * v_m, ip = v_o * v_s; float deep = 0.0;   // 內部視差（R54）：往裡面看三層裂面，轉動時深淺會錯開，才像透明晶體而不是塑膠片
		if (d < 30.0) for (int i = 1; i < 4; i++) { vec3 q = ip - vo * (0.05 * float(i)); float a1 = abs(fract(dot(q, vec3(3.1, 1.7, 2.3)) * 1.6 + rn(q.xz * 5.0) * 0.5) - 0.5), a2 = abs(fract(dot(q, vec3(-2.2, 2.9, 1.1)) * 1.3) - 0.5); deep += (smoothstep(0.06, 0.0, a1) * 0.8 + smoothstep(0.04, 0.0, a2) * 0.6 + 0.20 * rn(q.xy * 9.0 + q.z * 4.0)) / float(i); }
		float core = pow(ndv, 2.5); ALBEDO = mix(c * 0.10, vec3(0.04, 0.02, 0.025), 0.45 * s.h); EMISSION = (c * (0.03 + 0.35 * f * f * f + 0.32 * deep + 0.30 * core * gl) * (0.20 + 0.80 * gl) + mix(c, vec3(1.0), 0.12) * fr * 0.42 * (0.35 + gl)) * ember; ROUGHNESS = 0.06 + 0.22 * s.h; SPECULAR = 0.85; CLEARCOAT = 0.35; CLEARCOAT_ROUGHNESS = 0.05; NORMAL = normalize(mix(N, dn, 0.5));
	} else {
		bool hard = id == 0 || id == 2 || id == 3; bool leg = part > 2.5 && part < 3.5; float tl = v_s * (hard ? 0.40 : 1.5); Surf s = surf(v_o * tl + sd, on, hard ? 5.0 : 8.0), f2 = surf(v_o * tl * 3.1 + 2.0, on, 8.0);
		float ridge = hard ? smoothstep(0.30, 0.75, s.h) : s.h, lum = dot(c, vec3(0.3, 0.59, 0.11)); vec3 base = mix(vec3(lum), c, 0.55);   // 壓低飽和：真實甲殼是深褐黑帶一點品種色
		vec3 shell = mix(base * 0.25 + vec3(0.010, 0.007, 0.006), base * 0.85 + vec3(0.030, 0.020, 0.014), ridge) * shell_k * 1.5, flesh = mix(vec3(0.10, 0.030, 0.026), base * 0.7 + vec3(0.07, 0.03, 0.025), f2.h); if (id == 3) shell = mix(vec3(0.19, 0.145, 0.10), vec3(0.40, 0.33, 0.24), ridge * (0.6 + 0.4 * f2.h));   // 骨甲
		if (leg) shell = mix(shell, mix(vec3(0.21, 0.165, 0.12), vec3(0.40, 0.335, 0.25), 0.35 + 0.65 * f2.h), smoothstep(0.15, 0.75, v_t) * 0.85);   // 三種質感（T8）：背甲光滑大片、肢體骨白、關節濕肉
		vec3 col = hard ? shell : flesh; float cavk = clamp(s.cav * 0.5, 0.0, 1.0); col *= mix(0.45, 1.15, cavk) * mix(0.55, 1.0, clamp(sh, 0.0, 1.0));
		float dirt = smoothstep(0.55, 0.15, s.h) * 0.5 + smoothstep(0.05, -0.28, v_o.y) * 0.35; col = mix(col, dust * 0.45, dirt * (hard ? 0.55 : 0.3));
		vec3 irid = 0.5 + 0.5 * cos(6.2831 * (ndv * 1.1 + vec3(0.0, 0.33, 0.67)) + sd * 3.0 + v_o.z * 4.0);   // 甲殼油光的虹彩
		ALBEDO = col; ROUGHNESS = clamp(hard ? mix(0.50, leg ? 0.42 : 0.20, ridge) + dirt * 0.35 : mix(0.62, 0.38, f2.h), 0.1, 1.0); SPECULAR = hard ? 0.62 : 0.5; METALLIC = 0.0; AO = mix(0.5, 1.0, cavk) * clamp(sh * 1.1, 0.4, 1.0);
		vec3 on2 = normalize(on + s.dn * (hard ? (leg ? 0.35 : 0.55) : 0.5) * smoothstep(60.0, 6.0, d) + f2.dn * 0.35 * smoothstep(18.0, 3.0, d)); vec3 vn = v_m * (on2 - on); NORMAL = normalize(N + (FRONT_FACING ? vn : -vn));
		if (hard) EMISSION = irid * mix(vec3(0.5), c / max(max(c.r, c.g), max(c.b, 0.02)), 0.6) * pow(1.0 - ndv, 2.2) * 0.035 * ridge; else { BACKLIGHT = vec3(0.35, 0.07, 0.05) * 0.7; SSS_STRENGTH = 0.35; CLEARCOAT = 0.34 * (1.0 - dead * 0.5); CLEARCOAT_ROUGHNESS = 0.22 + 0.25 * f2.h; }   // 黏膜濕亮
		if (id == 5 || id == 6) EMISSION += id == 5 ? c * gl * glow_k * ember * 0.9 : c / max(max(c.r, c.g), max(c.b, 0.02)) * gl * glow_k * (0.35 + 2.6 * pow(1.0 - ndv, 1.6)) * mix(vec3(1.0), c, 0.5); else EMISSION += c * gl * glow_k * 0.25;
	}
	float fm = flash_r > 0.0 ? smoothstep(flash_r, flash_r * 0.25, distance(v_o, dent.xyz) * v_s) : 1.0;
	EMISSION += vec3(0.8, 0.72, 0.62) * fm * smoothstep(0.17, 0.30, v_i.z) * (0.10 + 0.8 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5));
	EMISSION += pal[k + 6] * v_i.z * 0.55 * fm; if (id == 6 || id == 4) EMISSION *= 1.0 + charge * (id == 4 ? 7.0 : 2.5);
	if (wound_n > 0 && (part < 0.5 || part > 1.5)) for (int i = 0; i < wound_n; i++) {   // 灼傷：焦黑一圈、裂縫透紅；同一處再打就掀掉甲殼，露出濕肉
		float lv = floor(wound[i].w), heat = fract(wound[i].w), r = distance(v_o, wound[i].xyz) * v_s, nz = rn(v_o.xz * v_s * 7.0 + float(i) * 3.1) * 0.6 + rn(v_o.yz * v_s * 17.0) * 0.4, R = lv > 1.5 ? 0.46 : 0.30, q = r + (nz - 0.5) * 0.24, in_ = smoothstep(R, R - 0.07, q); if (r > R + 0.3) continue;
		float char_ = smoothstep(R + 0.20, R - 0.02, q), crk = smoothstep(0.10, 0.0, abs(rn((v_o.xy + v_o.zx * 0.7) * v_s * 9.0) - 0.5)); ALBEDO = mix(ALBEDO, vec3(0.012, 0.009, 0.008), char_ * 0.9);
		if (lv > 1.5) { ALBEDO = mix(ALBEDO, mix(vec3(0.085, 0.008, 0.008), vec3(0.30, 0.055, 0.040), nz), in_); ROUGHNESS = mix(ROUGHNESS, 0.34, in_); EMISSION = mix(EMISSION, vec3(0.05, 0.004, 0.003), in_); }
		EMISSION += vec3(1.0, 0.24, 0.05) * heat * (crk * char_ * 0.9 + smoothstep(0.05, 0.0, abs(q - R)) * 1.3 + (lv < 1.5 ? in_ * nz * 0.7 : 0.0));
	}
	EMISSION = EMISSION * (1.0 - dead * 0.985) + vec3(0.85, 0.035, 0.018) * stag * (0.012 + 1.0 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.8)) * (0.6 + 0.9 * (0.5 + 0.5 * sin(TIME * 7.5))) * (id == 4 ? 2.0 : 1.0);   // 可處決：全身泛紅、輪廓最亮，遠遠就認得出來（T14）   // 屍體熄滅、破防時脈動
}
