#[compute]
#version 450
// 鏡頭動態模糊（Build 57）：由深度重建位置，換算到上一幀的鏡頭，沿位移方向取樣。座艙是獨立畫面，不受影響、保持銳利
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D col;
layout(set = 0, binding = 1) uniform sampler2D dep;
layout(set = 0, binding = 2, rgba16f) uniform writeonly image2D dst;
layout(push_constant, std430) uniform Pc { vec4 r0; vec4 r1; vec4 r2; vec4 p; vec4 s; } pc;   // 本幀→上一幀的 3×4；p＝P00, P11, near, far；s＝寬, 高, 強度, 時間
void main() {
	ivec2 id = ivec2(gl_GlobalInvocationID.xy); if (id.x >= int(pc.s.x) || id.y >= int(pc.s.y)) return;
	if (pc.s.z < 0.0) { imageStore(dst, id, texelFetch(col, id, 0)); return; }   // 第二趟：寫回畫面
	vec2 uv = (vec2(id) + 0.5) / pc.s.xy, n = vec2(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0);
	float d = textureLod(dep, uv, 0.0).r, z = pc.p.z * pc.p.w / (pc.p.z + d * (pc.p.w - pc.p.z)); vec4 v = vec4(n.x * z / pc.p.x, n.y * z / pc.p.y, -z, 1.0);
	vec3 q = vec3(dot(pc.r0, v), dot(pc.r1, v), dot(pc.r2, v)); vec4 c0 = textureLod(col, uv, 0.0); vec2 vel = vec2(0.0);
	if (q.z < -0.01) { vec2 m = vec2(q.x * pc.p.x, q.y * pc.p.y) / -q.z; vel = vec2(n.x - m.x, m.y - n.y) * 0.5 * pc.s.z; }
	float l = length(vel * pc.s.xy); if (l < 0.75) { imageStore(dst, id, c0); return; }
	vel *= min(1.0, pc.s.x * 0.020 / l);
	float j = fract(52.9829189 * fract(dot(vec2(id), vec2(0.06711056, 0.00583715))) + pc.s.w) - 0.5; vec3 a = vec3(0.0);
	for (int i = 0; i < 11; i++) a += min(textureLod(col, uv + vel * ((float(i) + j) / 10.0 - 0.5), 0.0).rgb, vec3(40.0));
	imageStore(dst, id, vec4(a / 11.0, c0.a));
}
