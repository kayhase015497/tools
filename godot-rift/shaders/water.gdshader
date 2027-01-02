shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;
// 湖水（R16）：深淺由深度決定顏色與透明，岸邊一圈亮邊，水面倒映天空，湖底微光
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec3 deep = vec3(0.004, 0.050, 0.110);
uniform vec3 shallow = vec3(0.012, 0.190, 0.240);
varying vec3 v_w;
float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
float wv(vec2 p) { float t = TIME; return n2(p * 0.7 + vec2(t * 0.25, t * 0.18)) * 0.5 + n2(p * 1.9 - vec2(t * 0.4, -t * 0.3)) * 0.3 + n2(p * 5.0 + vec2(-t * 0.7, t * 0.6)) * 0.2; }
void vertex() { v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = v_w.xz; float e = 0.12, h = wv(p); vec3 n = normalize(vec3((h - wv(p + vec2(e, 0))) * 1.1, 1.0, (h - wv(p + vec2(0, e))) * 1.1)); vec3 vn = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float z = texture(depth_tex, SCREEN_UV).r; vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0); vec3 b = q.xyz / q.w; vec3 bw = (INV_VIEW_MATRIX * vec4(b, 1.0)).xyz; float dep = max(v_w.y - bw.y, 0.0), path = max(-b.z + VERTEX.z, 0.0);
	vec3 bg = textureLod(screen_tex, SCREEN_UV + vn.xy * 0.03 * min(path, 1.0), 1.0).rgb; float ab = exp(-path * 0.55); vec3 body = mix(deep, shallow, exp(-dep * 0.75)); float foam = smoothstep(0.24, 0.03, dep + (n2(p * 3.0 + TIME * 0.4) - 0.5) * 0.25);
	float glint = smoothstep(0.72, 0.80, n2(vec2(p.x * 1.6, p.y * 3.1) + TIME * 0.5)) * smoothstep(60.0, 14.0, length(VERTEX)) * smoothstep(4.0, 12.0, length(VERTEX)) * 0.14;   // 水面橫向細光
	vec3 vw = normalize(v_w - CAMERA_POSITION_WORLD); float mr = max(dot(reflect(vw, normalize(n * vec3(1.0, 1.0, 1.0) + vec3(0.0, 0.6, 0.0))), normalize(vec3(0.5, 0.45, -0.55))), 0.0); vec3 moon = vec3(0.50, 0.72, 1.0) * (pow(mr, 260.0) * 1.5 + pow(mr, 30.0) * 0.10);   // 月光在水面拉出一道碎光
	float edge = smoothstep(0.0, 0.55, dep + (n2(p * 2.1) - 0.5) * 0.12);   // 岸邊化開，不是貼紙邊
	ALBEDO = body * 0.35 * edge; EMISSION = bg * ab * 0.62 + body * (1.0 - ab) * 0.30 + shallow * foam * 0.13 + shallow * glint + moon; ROUGHNESS = 0.06; SPECULAR = 0.65 * edge; METALLIC = 0.0; NORMAL = vn; ALPHA = 1.0;
}
