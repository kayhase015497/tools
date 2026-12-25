shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// 鐵墓精雕版（Build 59）：骨面縱向裂紋與凹蝕（真的凹下去）、頂點色遮蔽、紅色逆光、下半身沒入紅霧、掌心與胸腔的紫光隨心跳起伏
uniform vec3 base = vec3(0.115, 0.08, 0.096);
uniform float metal0 = 0.05;
uniform float rough0 = 0.62;
uniform vec3 emit_c = vec3(0.0);
uniform float is_emit = 0.0;
uniform float surge = 0.0;      // 末日：全身發亮
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 v_p; varying vec3 v_n; varying float v_ao;
void vertex() { v_p = CUSTOM0.xyz; v_n = NORMAL; v_ao = COLOR.r; }
void fragment() {
	vec3 p = v_p; vec4 d = texture(detail, vec2((p.x + p.z) * 0.028, p.y * 0.009)), f = texture(detail, vec2((p.x - p.z) * 0.105, p.y * 0.065)), g = texture(detail, vec2((p.x + p.z * 0.7) * 0.45, p.y * 0.30));
	float crack = smoothstep(0.80, 0.97, 1.0 - abs(d.a * 2.0 - 1.0)), pit = smoothstep(0.55, 0.75, f.b), k = 1.0 - is_emit, occ = v_ao * v_ao * 0.85 + 0.15;
	ALBEDO = base * 1.5 * (0.72 + d.b * 0.5 + (g.r - 0.5) * 0.25 * k) * (1.0 - crack * 0.55 * k) * (1.0 - pit * 0.28 * k) * occ; METALLIC = metal0; ROUGHNESS = clamp(rough0 + (f.r - 0.5) * 0.3 + pit * 0.1, 0.2, 1.0); AO = occ; AO_LIGHT_AFFECT = 0.4;
	float h = -crack * 1.4 - pit * 0.6 + g.r * 0.18 - g.g * 0.5; vec3 px = dFdx(VERTEX), py = dFdy(VERTEX), r1 = cross(py, NORMAL), r2 = cross(NORMAL, px); float dt = dot(px, r1);
	NORMAL = normalize(abs(dt) * NORMAL - sign(dt) * (dFdx(h) * r1 + dFdy(h) * r2) * 1.8 * k * clamp(1.0 - length(VERTEX) / 16000.0, 0.0, 1.0));
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim = pow(1.0 - nv, 2.8), mist = smoothstep(30.0, -115.0, p.y), beat = pow(sin(TIME * 1.15) * 0.5 + 0.5, 3.0) * 0.45 + 0.72;
	vec3 em = vec3(2.6, 0.13, 0.24) * rim * (1.0 + surge * 1.5) * occ + vec3(0.105, 0.012, 0.030) * (mist + surge);
	EMISSION = mix(em, em * 0.35 + emit_c * beat * (1.0 + surge) * (0.55 + d.r * 0.35 + rim * 0.8) * (occ * 0.6 + 0.4), is_emit);
	RIM = 0.4 * k; RIM_TINT = 0.6;
}
