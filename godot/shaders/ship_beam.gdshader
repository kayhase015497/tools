shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// 艦載粒子砲（Build 108）：公式與網頁 nodes.js 的 beamMaterial 相同，兩邊一起改。
// 關鍵是「寬度是半寬，而且不會細過畫面上約 3 像素」：以前照實際寬度畫，巡防艦的光束在遠處不到一像素，被反鋸齒抹掉，看起來就像沒有開火。
// 實例矩陣當資料用：原點＝砲口、x 軸＝砲口到命中點、y 軸＝(半寬, 亮度, 0)
varying vec2 v_uv;
varying vec3 v_col;
void vertex() {
	vec3 A = MODEL_MATRIX[3].xyz, D = MODEL_MATRIX[0].xyz, dir = normalize(D + vec3(1e-5)), to_cam = CAMERA_POSITION_WORLD - (A + D * 0.5);
	float w = max(MODEL_MATRIX[1].x, length(to_cam) * 0.0016), v = VERTEX.y + 0.5;
	vec3 side = normalize(cross(dir, to_cam) + vec3(1e-5)) * w, p = A + D * v + side * (VERTEX.x * 2.0);
	v_uv = vec2(VERTEX.x + 0.5, v);
	v_col = COLOR.rgb * MODEL_MATRIX[1].y;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p, 1.0));
}
void fragment() {
	float a = abs(v_uv.x - 0.5) * 2.0, core = exp(-7.0 * a * a), glow = exp(-1.6 * a * a) * 0.55 * smoothstep(1.0, 0.7, a);
	float along = smoothstep(0.0, 0.12, v_uv.y) * smoothstep(1.0, 0.88, v_uv.y);
	ALBEDO = (mix(v_col, vec3(1.0), core * 0.12) * (core * 1.25 + glow * 0.7)) * along * 0.95;
	ALPHA = 1.0;
}
