shader_type canvas_item;
render_mode unshaded;
// 受傷提示（R95，取代面甲噴血）：只在被打的那一側邊緣亮起，介面完全不動。有裝甲＝淡藍六角護盾格，傷到本體＝深紅
uniform vec4 a[4];      // xy＝方向（螢幕）、z＝強度、w＝1 裝甲 0 本體
uniform float aspect = 1.7778;
float hex(vec2 p) { p.x *= 1.1547; p.y += mod(floor(p.x), 2.0) * 0.5; p = abs(fract(p) - 0.5); return abs(max(p.x * 1.5 + p.y, p.y * 2.0) - 1.0); }
void fragment() {
	vec2 q = (UV - 0.5) * 2.0; vec3 c = vec3(0.0); float al = 0.0, ed = max(abs(q.x), abs(q.y)), edge = smoothstep(0.55, 1.0, pow(pow(abs(q.x), 4.0) + pow(abs(q.y), 4.0), 0.25));
	for (int i = 0; i < 4; i++) { float s = a[i].z; if (s < 0.01) continue; float f = smoothstep(0.15, 0.95, dot(normalize(q + 1e-4), a[i].xy)), m = f * edge * s, g = smoothstep(0.16, 0.0, hex(vec2(q.x * aspect, q.y) * 9.0)); vec3 k = mix(vec3(0.72, 0.030, 0.015), vec3(0.16, 0.62, 0.95), a[i].w); float w = m * mix(0.80, 0.18 + 0.75 * g, a[i].w); c = mix(c, k, w / max(al + w, 1e-3)); al = max(al, w); }
	COLOR = vec4(c, clamp(al, 0.0, 0.82));
}
