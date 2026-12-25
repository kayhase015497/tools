shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// 座艙／手套／機庫的實體材質（Build 52）。頂點色：R＝遮蔽、G＝磨損、B＝面材亂數、A＝預留（機庫烘焙光）
uniform vec3 base = vec3(0.1);
uniform float rough0 = 0.5;
uniform float metal0 = 0.0;
uniform float wear_k = 0.0;
uniform float scale = 2.2;
uniform float weave = 0.0;
uniform float bump = 0.4;
uniform float use_tint = 0.0;
uniform float coat = 0.0;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform vec4 cab_tint;
varying vec3 v_p;
varying vec3 v_n;
varying vec4 v_c;

vec4 tri(vec3 p, vec3 n) { vec3 w = pow(abs(n), vec3(4.0)); w /= max(dot(w, vec3(1.0)), 1e-4); return texture(detail, p.zy) * w.x + texture(detail, p.xz) * w.y + texture(detail, p.xy) * w.z; }

void vertex() { v_p = VERTEX; v_n = NORMAL; v_c = COLOR; }

void fragment() {
	vec4 d = tri(v_p * scale, v_n), dust = tri(v_p * scale * 0.31, v_n);
	vec3 b = base * mix(vec3(1.0), cab_tint.rgb, use_tint);
	float chip = 0.0, scratch = 0.0;
	if (wear_k > 0.0) { chip = smoothstep(0.52, 0.62, v_c.g * (0.42 * min(1.0, wear_k) + 0.12) + d.a * 0.62) * v_c.g; scratch = d.g * 0.5 * smoothstep(0.35, 0.7, dust.b); }
	float bare = clamp(chip + scratch * 0.45, 0.0, 1.0) * (metal0 >= 1.0 ? 0.0 : 1.0);
	vec3 col = b * (0.82 + v_c.b * 0.22 + (dust.b - 0.5) * 0.35 + (d.r - 0.5) * 0.16);
	float h = d.r * 0.25 - scratch * 0.7 - chip * 1.2;
	if (weave > 0.0) { vec3 q = v_p * weave; float fw = clamp(1.6 - length(fwidth(q)) * 0.6, 0.0, 1.0); float wv = sin(q.x + q.y) * sin(q.z - q.y) * fw; col *= 0.85 + wv * 0.18; h += wv * 0.5; }
	ALBEDO = mix(col, vec3(0.30, 0.31, 0.33), bare) * mix(0.42, 1.0, v_c.r);
	ROUGHNESS = clamp(rough0 + (dust.b - 0.5) * 0.34 + (d.r - 0.5) * 0.14 - bare * 0.12, 0.12, 1.0);
	METALLIC = mix(metal0, 1.0, bare);
	AO = v_c.r; AO_LIGHT_AFFECT = 0.25;
	CLEARCOAT = coat * (1.0 - bare); CLEARCOAT_ROUGHNESS = 0.18;
	// 由高度的螢幕微分做出凹凸：刮痕與掉漆會真的凹下去、吃到光
	vec3 px = dFdx(VERTEX), py = dFdy(VERTEX), r1 = cross(py, NORMAL), r2 = cross(NORMAL, px); float dt = dot(px, r1), hx = dFdx(h), hy = dFdy(h);
	float fade = clamp(1.0 - length(VERTEX) * 0.05, 0.0, 1.0);
	NORMAL = normalize(abs(dt) * NORMAL - sign(dt) * (hx * r1 + hy * r2) * 0.0006 * bump * fade / max(scale * 0.35, 0.35));
}
