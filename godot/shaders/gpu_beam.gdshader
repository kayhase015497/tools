shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// FxCore 光束／曳光（Build 50）。每個實例的 4×3 矩陣當資料用：原點＝起點 A、x 軸＝B−A、y 軸＝(出生, 壽命, 半寬)、z 軸＝(曳光長度, 前緣亮度, 1＝末段淡掉)
// 長度 > 0：一段光從 A 飛到 B；＝0：整條光束，隨壽命淡出。
uniform float now = 0.0;
varying float v_a;
varying vec2 v_uv;
varying vec3 v_col;
varying float v_hot;

void vertex() {
	vec3 A = MODEL_MATRIX[3].xyz, D = MODEL_MATRIX[0].xyz, T = MODEL_MATRIX[1].xyz, Q = MODEL_MATRIX[2].xyz;
	float age = now - T.x, L = length(D), u = clamp(age / max(T.y, 1e-4), 0.0, 1.0);
	vec3 dir = D / max(L, 1e-4);
	bool trav = Q.x > 0.0;
	float head = u * (L + Q.x), s0 = trav ? clamp(head - Q.x, 0.0, L) : 0.0, s1 = trav ? clamp(head, 0.0, L) : L;
	vec3 a = A + dir * s0, b = A + dir * s1, mid = (a + b) * 0.5, to_cam = CAMERA_POSITION_WORLD - mid;
	float w = max(T.z, length(to_cam) * 0.0011);   // 遠處至少約 1 像素寬，不會閃爍斷裂
	float v = VERTEX.y + 0.5;
	vec3 side = normalize(cross(dir, to_cam) + vec3(1e-6)) * w, p = mix(a, b, v) + side * (VERTEX.x * 2.0);
	v_uv = vec2(VERTEX.x + 0.5, v);
	v_col = COLOR.rgb;
	v_hot = Q.y;
	v_a = (trav ? (Q.z > 0.5 ? 1.0 - smoothstep(0.62, 1.0, u) : 1.0) : (1.0 - u) * (1.0 - u)) * min(1.0, T.z / w * 1.6);
	POSITION = (age < 0.0 || age > T.y) ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p, 1.0));
}

void fragment() {
	float a = abs(v_uv.x - 0.5) * 2.0, core = exp(-7.0 * a * a), glow = exp(-1.6 * a * a) * 0.55 * smoothstep(1.0, 0.7, a);
	float along = smoothstep(0.0, 0.12, v_uv.y) * smoothstep(1.0, 0.9, v_uv.y) * (1.0 + v_hot * v_uv.y);
	ALBEDO = mix(v_col, vec3(1.0), core * 0.18) * (core * 1.2 + glow * 0.8) * along * v_a * 1.35;
	ALPHA = 1.0;
}
