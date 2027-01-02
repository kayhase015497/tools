#[compute]
#version 450
// 飛蟲版虛擬幾何（使用者 2027-01-02 指定：天上的裝飾蟲用正式模型＋虛擬幾何）：每隻的軌跡在這裡算，再依螢幕誤差挑叢集。剔除規則同 vg_cull.glsl
// 實例資料：r0＝中心 xyz、大小；r1＝相位, 速度, 半徑比, 品種
layout(local_size_x = 64) in;
struct Cluster { vec4 self_s; vec4 parent_s; vec4 cull_s; vec4 cone; vec4 e; };   // e = 自身誤差, 父層誤差, 第一個角, 三角形數
struct Inst { vec4 r0; vec4 r1; vec4 r2; vec4 p; };                               // 三列 3×4 矩陣；p = 縮放, 亂數種子, 損傷, 旗標
layout(set = 0, binding = 0, std430) readonly buffer Cl { Cluster cl[]; };
layout(set = 0, binding = 1, std430) readonly buffer In { Inst inst[]; };
layout(set = 0, binding = 2, std140) uniform Cam { vec4 plane[6]; vec4 eye; vec4 k; vec4 m; vec4 king; } cam;   // m = 時間, 聚集, 燒掉   // k = 像素係數, 容許誤差(像素), 陰影距離, 遠處加粗係數
layout(set = 1, binding = 0, std430) writeonly buffer Out { vec4 o[]; };
layout(set = 1, binding = 1, std430) buffer Cmd { uint cmd[]; };
layout(push_constant, std430) uniform Pc { uint first_c; uint count_c; uint first_i; uint count_i; uint cap; uint a; uint b; uint c; } pc;

vec3 xf(Inst I, vec3 v) { return vec3(dot(I.r0, vec4(v, 1.0)), dot(I.r1, vec4(v, 1.0)), dot(I.r2, vec4(v, 1.0))); }
float px(Inst I, vec4 s, float err) { float d = max(distance(xf(I, s.xyz), cam.eye.xyz) - s.w * I.p.x, 0.05); return err * I.p.x * cam.k.x / d; }

void main() {
	uint id = gl_GlobalInvocationID.x;
	if (id >= pc.count_c * pc.count_i) return;
	Cluster C = cl[pc.first_c + id % pc.count_c];
	Inst J = inst[pc.first_i + id / pc.count_c]; vec4 q = J.r1; if (q.x < cam.m.z) return;
	float t = cam.m.x * (0.05 + 0.09 * q.y) + q.x * 6.2831853, s = J.r0.w; vec3 oc = J.r0.xyz, ce = mix(oc, cam.king.xyz + (oc - cam.king.xyz) * 0.42, cam.m.y * step(0.35, q.y));
	vec3 P = ce + vec3(cos(t) * 90.0 * q.z, sin(t * 2.3 + q.x * 9.0) * 14.0, sin(t) * 130.0 * q.z), f = normalize(vec3(-sin(t) * 90.0 * q.z, cos(t * 2.3) * 9.0, cos(t) * 130.0 * q.z)), rr = normalize(cross(vec3(0, 1, 0), f));
	float bank = 0.5 * sin(t * 2.3 + q.x * 5.0); vec3 u0 = cross(f, rr), r_ = rr * cos(bank) + u0 * sin(bank), u_ = cross(f, r_);
	Inst I; I.r0 = vec4(r_.x * s, u_.x * s, f.x * s, P.x); I.r1 = vec4(r_.y * s, u_.y * s, f.y * s, P.y); I.r2 = vec4(r_.z * s, u_.z * s, f.z * s, P.z); I.p = vec4(s, q.x, q.w, 0.0);
	vec3 c = xf(I, C.cull_s.xyz); float r = C.cull_s.w * I.p.x; bool seen = true;
	for (int i = 0; i < 6; i++) if (dot(cam.plane[i].xyz, c) - cam.plane[i].w > r) { seen = false; break; }
	float d = distance(c, cam.eye.xyz), tau = cam.k.y;
	if (!seen) return;
	if (r * cam.k.x / max(d, 1.0) < 0.6) return;               // 比一個像素還小：不畫
	if (px(I, C.self_s, C.e.x) > tau) return;                  // 自己還不夠細 → 交給更細的子叢集
	if (C.e.y < 1e8 && px(I, C.parent_s, C.e.y) <= tau) return; // 父層就夠細 → 由父層畫
	if (pc.a == 0u && seen && C.cone.w < 0.999) { vec3 ax = normalize(vec3(dot(I.r0.xyz, C.cone.xyz), dot(I.r1.xyz, C.cone.xyz), dot(I.r2.xyz, C.cone.xyz))); if (d > r * 1.5 && d > cam.k.z && dot(c - cam.eye.xyz, ax) >= C.cone.w * d + r) return; }   // 整群背對鏡頭
	uint n = atomicAdd(cmd[1], 1u);
	if (n >= pc.cap) { atomicMin(cmd[1], pc.cap); return; }
	uint b = n * 4u;
	o[b] = I.r0; o[b + 1u] = I.r1; o[b + 2u] = I.r2; o[b + 3u] = vec4(C.e.z, C.e.w, I.p.y, I.p.z);
}
