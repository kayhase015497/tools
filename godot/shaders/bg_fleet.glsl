#[compute]
#version 450
// 遠景艦隊（Build 51）：幾千艘艦的位置與姿態直接由時間算出，寫進虛擬幾何的艦艇緩衝；不佔 CPU，也沒有狀態要保存。
layout(local_size_x = 64) in;
struct Inst { vec4 r0; vec4 r1; vec4 r2; vec4 p; };
layout(set = 0, binding = 0, std430) writeonly buffer In { Inst inst[]; };
layout(push_constant, std430) uniform Pc { uint first; uint count; float t; uint mode; vec4 mdl; vec4 area; vec4 q; } pc;   // mdl = 模型中心, 縮放；area = 戰區中心, 半徑；q = 種子, 速度, 陣營方向(±1), 群數

float h(float n) { return fract(sin(n * 12.9898 + pc.q.x * 78.233) * 43758.5453); }
vec3 h3(float n) { return vec3(h(n), h(n + 17.3), h(n + 41.7)); }
vec3 hot(float g, float t) { vec3 a = h3(g + 900.0) * 2.0 - 1.0; return pc.area.xyz + a * vec3(1.0, 0.45, 0.62) * pc.area.w + vec3(sin(t * 0.021 + g), 0.4 * sin(t * 0.027 + g * 2.0), cos(t * 0.019 + g)) * 700.0; }
vec3 fighter(float i, float t) {   // 纏鬥：繞著某個熱點，多組正弦疊加出不重複的追逐線
	float g = floor(h(i + 3.1) * pc.q.w); vec3 c = hot(g, t); vec3 s = h3(i) , w = 0.16 + 0.34 * h3(i + 60.0); float r = 420.0 + 1500.0 * h(i + 7.0) * h(i + 8.0), k = pc.q.y;
	vec3 p = vec3(sin(t * w.x * k + s.x * 6.283), 0.6 * sin(t * w.y * k + s.y * 6.283), cos(t * w.z * k + s.z * 6.283)) * r;
	return c + p + vec3(cos(t * w.z * 1.9 * k + s.y * 9.0), sin(t * w.x * 2.3 * k + s.x * 7.0), sin(t * w.y * 1.7 * k + s.z * 5.0)) * r * 0.32;
}
void main() {
	uint id = gl_GlobalInvocationID.x; if (id >= pc.count) return;
	float i = float(id); vec3 p, f, up = vec3(0.0, 1.0, 0.0); float s = 1.0;
	if (pc.mode == 0u) { p = fighter(i, pc.t); vec3 a = fighter(i, pc.t + 0.12), b = fighter(i, pc.t + 0.45); f = normalize(a - p); vec3 turn = normalize(b - a) - f; up = normalize(vec3(0.0, 0.35, 0.0) + turn * 6.0); }   // 往轉彎內側傾斜
	else {   // 大艦：兩軍列陣對峙，緩慢前壓、交錯
		vec3 a = h3(i + 200.0); float side = pc.q.z; p = pc.area.xyz + vec3((a.x * 2.0 - 1.0) * pc.area.w * 1.25, (a.y * 2.0 - 1.0) * pc.area.w * 0.42, side * (900.0 + a.z * a.z * pc.area.w * 0.75));
		float d = pc.t * pc.q.y * (0.6 + 0.8 * h(i + 5.0)); p.z -= side * (700.0 * sin(d * 0.0021 + a.x * 6.283)); p.x += 420.0 * sin(d * 0.0017 + a.y * 6.283);
		f = normalize(vec3(0.35 * sin(a.x * 40.0 + d * 0.001), 0.10 * sin(a.y * 30.0), -side)); s = 0.85 + 0.45 * h(i + 11.0); up = normalize(vec3(0.14 * sin(a.z * 50.0), 1.0, 0.0));
	}
	vec3 x = normalize(cross(up, f)), y = cross(f, x); float k = pc.mdl.w * s; mat3 B = mat3(x * k, y * k, f * k); vec3 o = p - B * pc.mdl.xyz;
	Inst I; I.r0 = vec4(B[0].x, B[1].x, B[2].x, o.x); I.r1 = vec4(B[0].y, B[1].y, B[2].y, o.y); I.r2 = vec4(B[0].z, B[1].z, B[2].z, o.z); I.p = vec4(k, h(i + 1.0), 0.0, 1.0);
	inst[pc.first + id] = I;
}
