shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// 蟲群（Build 100）：沒有貼圖。每頂點 CUSTOM0＝(色票, 明暗, 發光, 部位)、CUSTOM1.x＝擺動量；INSTANCE_CUSTOM＝(相位, 品種, 閃光, 狀態)。對應網頁 legacy/sw-swarm.js
uniform vec3 pal[48];          // （品種＋王蟲）×8 色票（線性）
uniform float glow_k = 2.6;
uniform float still = 0.0;     // 檢視用：停住動作
uniform float view_kind = -1.0;   // 王蟲的活動零件：固定用第 5 組色票
uniform float rate = 1.0;          // 膜翅頻率（王蟲慢得多）
// Build 102（使用者：蟲群太亮，要暗、陰森、有壓迫感）：甲殼近乎剪影，水晶平時只剩餘燼、俯衝時才亮，最亮的只有眼睛與發光孔
uniform float shell_k = 0.40;
uniform float ember_k = 0.26;
uniform float charge = 0.0;        // 蓄力：口腔與水晶變亮
varying flat vec4 v_i;
varying vec4 v_a;
varying vec3 v_o;
void vertex() {
	vec4 I = INSTANCE_CUSTOM; if (view_kind >= 0.0) I = vec4(0.3, view_kind, 0.0, 0.0);
	v_i = I; v_a = vec4(CUSTOM0.rgb, CUSTOM0.a); v_a.x = CUSTOM0.x; float part = CUSTOM0.a, w = CUSTOM1.x, sx = sign(VERTEX.x), t = TIME * (1.0 - still) * (1.0 - step(8.5, I.w)) + I.x * 40.0;
	if (part > 0.5 && part < 1.5) { float f = sin(t * 62.0 * rate + I.x * 9.0) * (1.0 - still); VERTEX.y += f * w * w * 0.30; VERTEX.x -= sx * abs(f) * w * w * 0.05; }   // 膜翅
	else if (part < 2.5 && part > 1.5) { float a = (0.10 * sin(t * 3.1) + (I.w > 0.5 && I.w < 1.5 ? -0.22 : 0.0)) * w; VERTEX.x += sx * a * 0.35; VERTEX.z += a * 0.25; }   // 甲翅開合；俯衝時收攏
	else if (part < 3.5 && part > 2.5) { VERTEX.z += sin(t * 4.0 + VERTEX.z * 9.0 + sx) * w * 0.035 - (I.w > 0.5 && I.w < 1.5 ? w * 0.10 : 0.0); }
	else if (part < 4.5 && part > 3.5) { VERTEX.x += sx * sin(t * (I.w > 0.5 && I.w < 1.5 ? 11.0 : 3.6)) * w * 0.02; }
	v_o = VERTEX;
}
void fragment() {
	int k = int(v_i.y + 0.5) * 8, id = int(v_a.x + 0.5); vec3 c = pal[k + id]; float sh = v_a.y * 1.275, gl = v_a.z, part = v_a.w; vec3 n = FRONT_FACING ? NORMAL : -NORMAL; NORMAL = n; float fr = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	float dive = step(0.5, v_i.w) * step(v_i.w, 1.5), dead = step(8.5, v_i.w), stag = step(3.5, v_i.w) * step(v_i.w, 4.5), far_k = v_i.y > 4.5 ? 0.0 : smoothstep(250.0, 2200.0, length(VERTEX)), breath = 0.72 + 0.28 * sin(TIME * 1.7 + v_i.x * 40.0);
	float ember = ember_k * breath * (1.0 + dive * 2.4 + far_k * 9.0 + smoothstep(2000.0, 4500.0, length(VERTEX)) * 14.0 * step(v_i.y, 4.5));   // 近處是黑影，遠處連成一片暗紅的餘燼海
	vec3 hot = max(pal[k + 4], pal[k + 6] * 0.8); if (id == 5) c = mix(c, hot, far_k);   // 遠處的餘燼保留各品種的顏色：橘、紅、洋紅混在一起（使用者認可的色調）
	if (part > 0.5 && part < 1.5) {   // 膜翅：網狀翅脈、棋盤抖動出半透明
		float v1 = abs(fract(v_o.z * 9.0 + v_o.x * 5.0) - 0.5), v2 = abs(fract(v_o.x * 11.0 - v_o.y * 6.0) - 0.5); float vein = 1.0 - smoothstep(0.012, 0.05, min(v1, v2)); ivec2 q = ivec2(FRAGCOORD.xy); if (((q.x + q.y) & 1) == 0 && vein < 0.5) discard; c = mix(c, pal[k + 5], vein * 0.8); EMISSION = c * (0.10 + vein * 0.9) * ember * (1.0 - far_k * 0.9); ROUGHNESS = 0.55; ALBEDO = c * shell_k;
	} else {
		bool hard = id == 0 || id == 2; vec3 dn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		if (id == 4) {   // 水晶：每個切面明暗不同，邊緣透光
			float f = fract(sin(dot(floor((INV_VIEW_MATRIX * vec4(dn, 0.0)).xyz * 5.0 + v_o * 14.0), vec3(12.99, 78.23, 37.72))) * 43758.5); ALBEDO = c * 0.16; EMISSION = (c * (0.10 + 1.05 * f * f * f) * (0.35 + 0.65 * gl) + c * fr * 0.55 * gl) * ember; ROUGHNESS = 0.16; METALLIC = 0.0;
		} else {   // 甲殼：上緣亮、下緣沉，加一點流線紋
			float line = hard ? smoothstep(0.46, 0.5, abs(fract(v_o.z * 7.0 + v_o.y * 3.0 + sin(v_o.x * 14.0) * 0.18) - 0.5)) : 0.0; ALBEDO = c * sh * (0.78 + 0.35 * smoothstep(-0.25, 0.35, v_o.y)) * (1.0 - line * 0.45) * (id == 3 ? shell_k * 0.75 : shell_k); METALLIC = hard ? 0.12 : 0.0; ROUGHNESS = hard ? 0.30 + line * 0.3 : 0.6; EMISSION = c * gl * glow_k * (id == 5 ? ember * 1.5 : 0.85) + (hard ? pal[k + 5] * (fr * 0.035 + line * 0.02 * (part > 1.5 ? 2.0 : 1.0)) : vec3(0.0));
		}
		SPECULAR = 0.42;
	}
	EMISSION += pal[k + 6] * v_i.z * 1.6 * (v_i.y > 0.5 && v_i.y < 1.5 && (id < 4 || id > 6) ? 0.03 : 1.0);   // 次蟄蟲衝刺時只有火焰紋與水晶亮，身體維持黑影
	 if (id == 6 || id == 4) EMISSION *= 1.0 + charge * (id == 4 ? 7.0 : 2.5);
	EMISSION = EMISSION * (1.0 - dead * 0.985) + pal[k + 6] * stag * (0.10 + 0.22 * (0.5 + 0.5 * sin(TIME * 9.0))) * (id == 4 ? 4.0 : 1.0);   // 裂谷：屍體熄滅、破防時脈動
}
