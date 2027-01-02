#include <cstring>
// rift.hpp — 裂谷陸戰（格拉默的餘燼）：地面蟲群的行為、命中與繪製資料。真實尺寸：幼蟄蟲約一人大，真蟄蟲 4.6 公尺，完整體 7 公尺。
#pragma once
#include <algorithm>
#include <cmath>
#include <unordered_map>
#include <vector>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/basis.hpp>
#include <godot_cpp/variant/transform3d.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/vector3.hpp>
namespace rift {
using namespace godot;
// 狀態：0 逼近 1 預備（發光預告） 2 攻擊 3 收招 4 破防（可處決） 5 被抓住（格鬥演出中） 6 被打飛 9 屍體
struct Spec { float len, rad, spd, acc, hp, poise, dmg, reach, hover; bool fly; };
static const Spec &spec(int k) { static const Spec S[5] = {
	{ 2.0f, .75f, 6.6f, 5.0f, 2.0f, 99.0f, 7.0f, 2.2f, 0.0f, false }, { 1.9f, .7f, 10.5f, 3.0f, 1.0f, 99.0f, 26.0f, 1.8f, 7.0f, true }, { 2.4f, .9f, 8.6f, 3.5f, 4.0f, 99.0f, 12.0f, 2.6f, 0.0f, false },
	{ 4.6f, 1.7f, 7.4f, 2.4f, 26.0f, 14.0f, 16.0f, 4.0f, 3.6f, true }, { 7.0f, 2.6f, 5.6f, 2.0f, 90.0f, 34.0f, 26.0f, 5.6f, 0.0f, false } }; return S[k]; }
struct Bug { Vector3 p, v, d, up; float gp = 0, am = 1; int8_t cut = 0; float hp, po, t, cd, ph, age, fl; int id, tg; int8_t k, s, mv; Vector3 pv, ac; float lf = 0; float wh = 7, hh = 9; bool gr = false, mute = false; float ld = 0, nl = -1; };   // ld 停在地上還剩幾秒、nl 幾秒後想落地（R96：大小蟲平常都用飛的，偶爾才落地）   // wh 翅膀耐久、hh 頭角與毒腺耐久；gr 翅膀斷了飛不起來、mute 毒腺破了不能噴毒   // tg：-1 玩家、0… 隊友
// 鐵騎：0 前進 1 射擊 2 格鬥（揮拳） 3 倒下（可扶起） 4 陣亡 5 降落 6 集結
struct Foot { Vector3 lk, n0, n1; float h0 = 0, h1 = 0, x = 0, z = 0; int8_t c = -1; }; struct Step { Foot f[2]; float Y = 0, Yv = 0, last = -9, ex = 0; };   // 一雙腳的狀態（R96）：lk 著地鎖點、h0／h1 離地與落點的地面高、x z 鎖點造成的水平偏移、c 觸地中；Y 骨盆參考高度
struct Sam { Step st; float sf = 0, ss = 0; float rl = 0; int8_t mag = 0; int hp_ = -1; Vector3 p, v, iw, iv, iv0; float hy = 0; float gf = 0, gv = 0, yaw, t, cd, hp, ph, wk, bl, pb; int id, tg; int8_t s, pa, pc; float slot; float dcd = 0, hv = 0, ht = 9, stk = 0, chk = 0, sb = 1, bt = 0; Vector3 lp, dv, a0; float ay = 0, af = 0, ak = 1, ar = 1, acd = 0; int8_t ac = -1, cn = 0; int ct = -1, cm = 0; float ccd = 3, cl = 0; Vector3 cf; int sq = 0, tgt = 0; int8_t role = 0, duty = 0, bn = 0, hit = 0; bool mw = false; float ly = 0, pd = 0, ld = 0; bool rv = false; Vector3 pv, ac_; float jc = 0, du = 0, gd = 0; int8_t sk = 0; };   // sk 裝甲款式：0 Type-IV、1 重裝甲、2 Type-V、3 肩砲；gd 肩砲展開程度   // ly 下半身轉向、rv 倒退走、pd 骨盆下沉、ac_ 平滑後的加速度
static constexpr float SLOW = .5f, WALK = .62f;   // R96（使用者指定）：蟲飛行與落地後的速度都減半；隊友改成一般人的速度
static float hov(const Bug &b, float fd) { static const float H[5] = { 4.5f, 7.0f, 5.0f, 5.5f, 7.0f }; float k = (fd - 7) / 15; k = k < 0 ? 0 : k > 1 ? 1 : k; return spec(b.k).rad * .5f + .75f + (H[b.k] * (.6f + .9f * b.ph) - .6f) * k; }   // 遠的飛高、靠近獵物就壓低到胸口高度
class RiftCore : public RefCounted {
	std::vector<Sam> A; std::vector<float> PT; int rally = 0; Vector3 goal; float sk = 1; static constexpr int NJ = 19;
	// ── 步態（動作力學）：步頻 SR＝0.31v＋1.58 步/秒、觸地 Tc＝0.78v^-0.89 秒（短跑研究的迴歸式）；走路站立期 62%；骨盆軸轉約 16°、胸廓約 23° 反向；頭部抵銷兩者保持穩定。
	// 前腳掌觸地期間在世界上不動（體座標以 −v 後移），腿用 IK；離地後由髖帶動（FK），兩端的角度與角速度都接得起來。φ＝0 左腳著地，右腳差半個週期。
	static constexpr float LA = .40f, LB = .585f, HX = .12f, HY = 1.09f, AH = .105f, BL = .13f;   // 大腿、小腿、髖寬、髖高、踝高、踝到前掌
	struct Gp { float S, b, len, lean, cr, bo; };
	static float mixf(float a, float b, float k) { return a + (b - a) * k; } static float sm(float a, float b, float x) { x = std::min(1.0f, std::max(0.0f, (x - a) / (b - a))); return x * x * (3 - 2 * x); }
	static Gp gp(float v) { v = std::max(v, .3f); const float r = sm(1.8f, 3.4f, v), sr = mixf(1.15f + .55f * v, .31f * std::min(v, 9.5f) + 1.58f - .95f * sm(10, 22, v), r), tc = .78f * std::pow(v, -.89f); Gp g; g.S = 2 * v / sr; g.bo = mixf(.018f, .040f, r) + .04f * sm(8, 20, v); g.b = mixf(.62f, std::min(.5f, tc * sr * .5f), r); { const float mx = mixf(.80f, .92f, r); if (g.b * g.S > mx) g.b = mx / g.S; } g.len = g.b * g.S; g.lean = 3 + 23 * sm(1, 20, v); g.cr = .070f + .055f * sm(.4f, 5, v) + std::max(0.0f, g.bo - .02f); return g; }
	static void ik(const Basis &pel, const Vector3 &hip, const Vector3 &ank, float &hx, float &hz, float &kn) {   // 兩骨 IK（骨盆座標），輸出大腿 x／z 與膝
		const Vector3 d = pel.xform_inv(ank - hip); const float L = std::min(LA + LB - .002f, std::max(.25f, d.length())), c = (LA * LA + LB * LB - L * L) / (2 * LA * LB); kn = 3.14159265f - std::acos(std::max(-1.0f, std::min(1.0f, c))); const float wy = -(LA + LB * std::cos(kn)), wz = -LB * std::sin(kn), z = std::asin(std::max(-.9f, std::min(.9f, d.x / -wy))); hz = z; hx = std::remainder(std::atan2(d.z, d.y) - std::atan2(wz, wy * std::cos(z)), 6.2831853f); }
	static Vector3 ankle(float u, const Gp &g, float &pit) {   // 站立期：前掌固定，後段提踵
		const float q = u / g.b; pit = -.10f * (1 - sm(0, .22f, q)) + mixf(.80f, .95f, sm(1.8f, 5, g.S)) * sm(mixf(.45f, .12f, sm(1.5f, 4, g.S)), 1, q); const float ball = g.len * .5f - .06f + BL * .35f - u * g.S; return Vector3(0, AH * std::cos(pit) + BL * std::sin(pit), ball - BL * std::cos(pit) + AH * std::sin(pit)); }
	static void pel(float f, const Gp &g, float k, Basis &B, Vector3 &o, Vector3 &e) { const float w = 6.2831853f; e = Vector3(g.lean * .30f, -16 * k * std::cos(w * (f + .03f)), 5 * k * std::sin(w * f)); o = Vector3(.012f * std::sin(w * f), -g.cr - g.bo * std::cos(2 * w * (f - g.b * .5f)), 0); B = eu(e); }
	static void leg(float f, float u, float sx, const Gp &g, float k, float &hx, float &hz, float &kn, Vector3 &ft) {   // 站立期的腿；腳掌用完整旋轉抵銷骨盆的轉動與傾斜，才不會被帶著打滑
		Basis B; Vector3 o, e; pel(f, g, k, B, o, e); float p; Vector3 a = ankle(u, g, p); a.x = sx * (HX * (1 - .45f * sm(2, 8, g.S))); const Vector3 hip = Vector3(0, 1.12f, 0) + o + B.xform(Vector3(sx * HX, -.03f, 0)); ik(B, hip, a, hx, hz, kn); ft = ((B * Basis::from_euler(Vector3(hx, 0, hz)) * Basis::from_euler(Vector3(kn, 0, 0))).inverse() * Basis::from_euler(Vector3(p, 0, 0))).get_euler(); }
	static void gait_(float v, float f, float *P, float *con) {   // P：NJ×3 角度（度）；con：[左觸地, 右觸地, 左前掌 z, 右前掌 z]
		const Gp g = gp(v); const float D = 57.29578f, w = 6.2831853f, k = sm(.3f, 5, v), run = sm(2, 9, v); f -= std::floor(f); std::fill(P, P + NJ * 3, 0.0f); Basis B; Vector3 o, e; pel(f, g, k, B, o, e); auto st = [&](int j, float x, float y, float z) { P[j * 3] = x; P[j * 3 + 1] = y; P[j * 3 + 2] = z; };
		st(0, e.x, e.y, e.z); st(15, o.x, o.y, o.z); const float c = std::cos(w * (f + .01f)), ty = 16 * k * std::cos(w * (f + .03f)) + 20 * k * c; st(1, g.lean * .70f, ty, -e.z * 1.3f); st(2, -(g.lean) * .86f, -(e.y + ty) * .94f, e.z * .3f); st(18, -4 * run, 0, 6 + 10 * run + 3 * std::sin(2 * w * f) * k);
		for (int i = 0; i < 2; i++) { const float sx = i ? -1.0f : 1.0f, F = f + i * .5f; float u = F - std::floor(F), hx, hz, kn; Vector3 ft;
			if (u < g.b) { leg(f, u, sx, g, k, hx, hz, kn, ft); con[i] = 1; con[2 + i] = g.len * .5f - .06f + BL * .35f - u * g.S; }
			else { const float s = (u - g.b) / (1 - g.b), dl = .004f, f0 = g.b - i * .5f, f1 = 1.0f - i * .5f; float a[6], a_[6], b[6], b_[6], r[6]; auto lg = [&](float ff, float uu, float *q) { Vector3 t; leg(ff, uu, sx, g, k, q[0], q[1], q[2], t); q[3] = t.x; q[4] = t.y; q[5] = t.z; }; lg(f0, g.b, a); lg(f0 - dl, g.b - dl, a_); lg(f1, 0, b); lg(f1 + dl, dl, b_);
				const float m = (1 - g.b) / dl, h0 = (1 + 2 * s) * (1 - s) * (1 - s), tau = std::min(1.0f, std::max(.16f, 2.4f * g.b)), e0 = std::max(0.0f, 1 - s / tau), e1 = std::max(0.0f, 1 - (1 - s) / tau), h1 = s * e0 * e0, h2 = s * s * (3 - 2 * s), h3 = -(1 - s) * e1 * e1; for (int q = 0; q < 6; q++) r[q] = h0 * a[q] + h1 * (a[q] - a_[q]) * m + h2 * b[q] + h3 * (b_[q] - b[q]) * m; auto bump = [&](float w_) { const float q = std::sin(3.14159265f * s * (1 + w_ * (1 - s))); return q * q; };
				hx = r[0] - bump(-.25f) * mixf(.70f, .62f, run); hz = r[1]; kn = r[2] + bump(mixf(.04f, .42f, sm(1.5f, 3, v))) * mixf(1.50f, 1.30f, sm(4, 10, v)); { const float kw = 16 * s * s * (1 - s) * (1 - s); kn += (.5f * (kn + std::sqrt(kn * kn + .03f)) - kn) * std::min(1.0f, kw); } ft = Vector3(r[3] - bump(mixf(.0f, .45f, sm(1.5f, 3, v))) * mixf(.42f, .34f, run), r[4], r[5]); con[i] = 0; con[2 + i] = 0;
				const Basis Bt = B * Basis::from_euler(Vector3(hx, 0, hz)), Bs = Bt * Basis::from_euler(Vector3(kn, 0, 0)), Bf = Bs * Basis::from_euler(ft); const Vector3 hip = Vector3(0, 1.12f, 0) + o + B.xform(Vector3(sx * HX, -.03f, 0)); Vector3 an = hip + Bt.xform(Vector3(0, -LA, 0)) + Bs.xform(Vector3(0, -LB, 0));   // 擺動腳離地間隙不夠：抬高踝關節（平滑），腳掌朝向不變
				const float ss = std::sin(3.14159265f * s), need = .035f * ss * ss - (an + Bf.xform(Vector3(0, -AH, BL))).y - .004f, up = .5f * (need + std::sqrt(need * need + .0006f)) * sm(0, .30f, s) * sm(0, .30f, 1 - s) * (1 - sm(7, 11, v)); if (v < 11) { an.y += up; ik(B, hip, an, hx, hz, kn); ft = ((B * Basis::from_euler(Vector3(hx, 0, hz)) * Basis::from_euler(Vector3(kn, 0, 0))).inverse() * Bf).get_euler(); } }
			const float sw = u < g.b ? 0 : (u - g.b) / (1 - g.b), fw = sm(0, .2f, sw) * sm(0, .2f, 1 - sw); st(9 + i, hx * D, 0, hz * D); st(11 + i, std::max(0.0f, std::min(141.0f, kn * D)), 0, 0); st(13 + i, std::max(-41.5f, std::min(57.0f, ft.x * D)), mixf(ft.y * D, 25 * std::tanh(ft.y * D / 25), fw), mixf(ft.z * D, 22 * std::tanh(ft.z * D / 22), fw));
			const float A = mixf(16, 52, run) * k; st(3 + i, 6 + sx * A * std::cos(w * (f - .02f)) - 6 * run, 0, sx * mixf(9, 15, run)); st(5 + i, -mixf(16, 88, run) + sx * 20 * k * std::cos(w * (f - .06f)), 0, 0); st(7 + i, sx * 12 * k * std::cos(w * (f - .11f)), 0, 0); }   // 肩→肘→腕依序延遲
	}
	// ── 動作庫（R33）：200 段人體動作（Ajian Motion，MIT），tools-src/rift/motion/bake.py 轉到機甲骨架。每幀 64 個 int16：離地、位移 x／z、朝向、15 個關節四元數
	struct Clip { int at, n; }; struct Act { int c; float a, b, bi, bo, yo; }; struct Cyc { int c, a, b; float S, off; };
	std::vector<int16_t> MD; std::vector<Clip> MC; std::vector<Act> AC; std::vector<Cyc> CY; std::vector<uint8_t> vlt;
	void motion_load(const PackedByteArray &d, const PackedInt32Array &clips, const PackedFloat32Array &acts, const PackedFloat32Array &cyc) {
		MD.assign((const int16_t *)d.ptr(), (const int16_t *)d.ptr() + d.size() / 2); MC.clear(); AC.clear(); CY.clear();
		for (int i = 0; i + 1 < clips.size(); i += 2) MC.push_back({ clips[i], clips[i + 1] }); for (int i = 0; i + 5 < acts.size(); i += 6) AC.push_back({ (int)acts[i], acts[i + 1], acts[i + 2], acts[i + 3], acts[i + 4], acts[i + 5] }); for (int i = 0; i + 4 < cyc.size(); i += 5) CY.push_back({ (int)cyc[i], (int)cyc[i + 1], (int)cyc[i + 2], cyc[i + 3], cyc[i + 4] });
	}
	bool ms_(int c, float f, Quaternion *Q, float *r) const {   // 取樣：f＝幀；r＝離地、x、z（公尺）、朝向（弧度）
		if (c < 0 || c >= (int)MC.size()) return false; const Clip &m = MC[c]; f = std::min(std::max(f, 0.0f), m.n - 1.001f); const int i = (int)f; const float k = f - i; const int16_t *a = &MD[(size_t)(m.at + i) * 64], *b = a + 64; static const float U[4] = { .001f, .003f, .003f, .02f * .01745329f };
		for (int q = 0; q < 4; q++) r[q] = (a[q] + (b[q] - a[q]) * k) * U[q]; for (int q = 0; q < 15; q++) { const int16_t *x = a + 4 + q * 4, *y = b + 4 + q * 4; Q[q] = Quaternion(x[0] + (y[0] - x[0]) * k, x[1] + (y[1] - x[1]) * k, x[2] + (y[2] - x[2]) * k, x[3] + (y[3] - x[3]) * k).normalized(); } return true; }
	static Quaternion sl(const Quaternion &a, Quaternion b, float k) { if (k <= 0) return a; if (a.dot(b) < 0) b = -b; return k >= 1 ? b : a.slerp(b, k).normalized(); }
	static Quaternion eq(const Vector3 &d) { const float k = .01745329f; return Quaternion::from_euler(Vector3(d.x * k, d.y * k, d.z * k)); }
	float stride(float v) const { if (CY.size() < 3) return gp(v).S; static const float V[3] = { 1.4f, 3.8f, 6.6f }; if (v <= V[0]) return CY[0].S * std::max(.55f, v / V[0]); if (v <= V[1]) return mixf(CY[0].S, CY[1].S, (v - V[0]) / (V[1] - V[0])); if (v <= V[2]) return mixf(CY[1].S, CY[2].S, (v - V[1]) / (V[2] - V[1])); return mixf(CY[2].S * (1 + .05f * std::min(4.5f, v - V[2])), gp(v).S, sm(12, 15, v)); }
	void loco_(float v, float f, Quaternion *Q, Vector3 &dr, float *con) const {   // 走跑：低速用動作庫的循環，高速（人類跑不到的速度）腿與前傾改用步態公式，手臂仍是真人的擺法
		float G[NJ * 3]; gait_(v, f, G, con); for (int q = 0; q < 15; q++) Q[q] = eq(Vector3(G[q * 3], G[q * 3 + 1], G[q * 3 + 2])); dr = Vector3(G[45], G[46], G[47]); if (CY.size() < 3) return;
		const float x = v < 3.8f ? std::max(0.0f, (v - 1.4f) / 2.4f) : 1 + std::min(1.0f, (v - 3.8f) / 2.8f); const int i = std::min(1, (int)x); const float k = x - i; Quaternion A[15], B[15]; float ra[4], rb[4];
		auto at = [&](const Cyc &c, Quaternion *o, float *r) { float u = f + c.off; u -= std::floor(u); ms_(c.c, c.a + u * (c.b - c.a), o, r); const float e = std::max(0.0f, (u - .86f) / .14f); if (e > 0) { Quaternion t[15]; float q[4]; ms_(c.c, c.a - (1 - u) * (c.b - c.a), t, q); for (int j = 0; j < 15; j++) o[j] = sl(o[j], t[j], e); r[0] = mixf(r[0], q[0], e); } };   // 循環接縫：最後一成四淡入上一輪
		at(CY[i], A, ra); at(CY[i + 1], B, rb); const float h = sm(12.0f, 15.0f, v); for (int j = 0; j < 15; j++) { const Quaternion m = sl(A[j], B[j], k); const bool arm = j >= 3 && j <= 8; Q[j] = sl(m, Q[j], arm ? h * .25f : h); } dr = Vector3(0, mixf(ra[0], rb[0], k), 0).lerp(dr, h); }
	PackedFloat32Array loco(float v, float f) const { PackedFloat32Array o = gait(v, f); float *w = o.ptrw(); Quaternion Q[15]; Vector3 d; float c[4]; loco_(v, f, Q, d, c); for (int q = 0; q < 15; q++) { const Vector3 e = Basis(Q[q]).get_euler() * 57.29578f; w[q * 3] = e.x; w[q * 3 + 1] = e.y; w[q * 3 + 2] = e.z; } w[45] = d.x; w[46] = d.y; w[47] = d.z; w[NJ * 3 + 4] = stride(v); return o; }
	PackedFloat32Array motion_pose(int c, float t) const { PackedFloat32Array o; Quaternion Q[15]; float r[4]; if (!ms_(c, t * 30, Q, r)) return o; for (float x : r) o.push_back(x); for (auto &q : Q) { o.push_back(q.x); o.push_back(q.y); o.push_back(q.z); o.push_back(q.w); } return o; }
	void set_vault(const PackedVector2Array &p) { vlt.assign(blk.size(), 0); for (int i = 0; i < p.size(); i++) for (size_t k = 0; k < blk.size(); k++) if (std::abs(blk[k].x - p[i].x) < .02f && std::abs(blk[k].z - p[i].y) < .02f) vlt[k] = 1; }
	struct Mv { int c; float hit, end; }; std::vector<Mv> MV; int nchain = 0, maxchain = 6;   // 隊友連段用的招式（rift_moves.gd，啟動時由 rift_motion.gd 取樣接在動作庫後面）
	void set_moves(const PackedFloat32Array &m, int lim) { MV.clear(); for (int i = 0; i + 2 < m.size(); i += 3) MV.push_back({ (int)m[i], m[i + 1], m[i + 2] }); maxchain = lim; }
	void set_chain(int n) { maxchain = n; } int get_chain() const { return nchain; }
	int IDLE = -1; void set_idle(int c) { IDLE = c; }
	enum { A_STOP, A_LAND, A_VA, A_VB, A_VC, A_TRIP, A_SAVEL, A_SAVEH, A_REVL, A_REVR, A_START, A_KNEEL, A_RUNLAND, A_CUTL, A_CUTR, A_REVL2, A_REVR2, A_STOP2, A_STOP3, A_HOLDGO, A_START2, A_RISE, A_HERO };
	int acts_[32] = { 0 }; PackedInt32Array act_count() const { PackedInt32Array o; for (int k = 0; k < 32; k++) o.push_back(acts_[k]); return o; }   // 測試用：各動作播了幾次
	bool act(Sam &a, int k, float k_, float rate, float yaw) { if (k >= (int)AC.size()) return false; acts_[k]++; a.s = 8; a.t = 0; a.ac = k; a.af = AC[k].a; a.ak = k_; a.ar = rate; a.ay = yaw; a.a0 = a.p; return true; }
	GDCLASS(RiftCore, RefCounted)
	float ncut = .25f; void set_near(float v) { ncut = v; }   // 離鏡頭太近的蟲不畫，免得擋住連段的視線
	static constexpr int W = 768, L = 1536, GW = W / 8, GL = L / 8; static constexpr float X0 = -384, Z0 = -672;
	std::vector<float> H; std::vector<Vector3> blk; std::vector<Bug> B; std::unordered_map<int, int> ix; std::vector<float> ev; int nid = 1, kills = 0; float time = 0, aggr = 1.0f; uint32_t r_ = 2463534242u;
	std::vector<std::vector<int>> bg; std::vector<int> head, nxt; static constexpr int HN = 4096; static constexpr float C = 4.0f;
	static Basis eu(const Vector3 &d) { const float k = .01745329f; return Basis::from_euler(Vector3(d.x * k, d.y * k, d.z * k)); }
	Vector3 pj(const Sam &a, int j, float k) const { const float *x = &PT[(a.pa * NJ + j) * 3], *y = &PT[(a.pc * NJ + j) * 3]; return Vector3(x[0] + (y[0] - x[0]) * k, x[1] + (y[1] - x[1]) * k, x[2] + (y[2] - x[2]) * k); }
	void ps(Sam &a, int p, float d) { if (a.pc == p) return; a.pa = a.pc; a.pc = p; a.bl = 0; a.pb = 1 / d; }
	uint32_t ru() { r_ ^= r_ << 13; r_ ^= r_ >> 17; r_ ^= r_ << 5; return r_; } float rf() { return (ru() & 0xffffff) / 16777216.0f; } float rr(float a, float b) { return a + (b - a) * rf(); }
	Vector3 rd() { const float u = rr(-1, 1), a = rf() * 6.2831853f, c = std::sqrt(1 - u * u); return Vector3(c * std::cos(a), u, c * std::sin(a)); }
	static int key(int x, int z) { return ((x * 73856093) ^ (z * 83492791)) & (HN - 1); } static int ci(float v) { return (int)std::floor(v / C); }
	void grid() { head.assign(HN, -1); nxt.resize(B.size()); for (int i = 0; i < (int)B.size(); i++) { const int k = key(ci(B[i].p.x), ci(B[i].p.z)); nxt[i] = head[k]; head[k] = i; } }
	void E(float t, float a, float b, const Vector3 &p, const Vector3 &q) { const float r[9] = { t, a, b, p.x, p.y, p.z, q.x, q.y, q.z }; ev.insert(ev.end(), r, r + 9); }
	void die(Bug &b, const Vector3 &push, int how) { if (b.s == 9) return; b.s = 9; b.t = 0; b.hp = 0; b.cd = 0; b.mv = 0; kills++; b.v = b.v * .3f + push; E(1, b.k, how, b.p, push); if (b.k == 1) E(2, b.id, 0, b.p, Vector3()); }
protected:
	static void _bind_methods() {
		ClassDB::bind_method(D_METHOD("setup", "heights", "blocks"), &RiftCore::setup); ClassDB::bind_method(D_METHOD("clear"), &RiftCore::clear); ClassDB::bind_method(D_METHOD("ground", "x", "z"), &RiftCore::ground); ClassDB::bind_method(D_METHOD("normal", "x", "z"), &RiftCore::normal);
		ClassDB::bind_method(D_METHOD("spawn", "kind", "pos", "vel"), &RiftCore::spawn); ClassDB::bind_method(D_METHOD("step", "dt", "player", "pvel", "alive", "allies"), &RiftCore::step); ClassDB::bind_method(D_METHOD("draw", "cam", "planes", "caps", "lod"), &RiftCore::draw);
		ClassDB::bind_method(D_METHOD("ray", "from", "dir", "length", "radius"), &RiftCore::ray); ClassDB::bind_method(D_METHOD("hit", "id", "dmg", "push", "poise"), &RiftCore::hit); ClassDB::bind_method(D_METHOD("blast", "pos", "radius", "dmg", "push", "poise"), &RiftCore::blast);
		ClassDB::bind_method(D_METHOD("near_ids", "pos", "range", "count"), &RiftCore::near_ids); ClassDB::bind_method(D_METHOD("info", "id"), &RiftCore::info); ClassDB::bind_method(D_METHOD("set_state", "id", "state"), &RiftCore::set_state); ClassDB::bind_method(D_METHOD("place", "id", "pos", "dir"), &RiftCore::place);
		ClassDB::bind_method(D_METHOD("count"), &RiftCore::count); ClassDB::bind_method(D_METHOD("shift", "indices", "offset"), &RiftCore::shift); ClassDB::bind_method(D_METHOD("set_occ", "on"), &RiftCore::set_occ); ClassDB::bind_method(D_METHOD("get_occ"), &RiftCore::get_occ); ClassDB::bind_method(D_METHOD("motion_load", "data", "clips", "acts", "cycles"), &RiftCore::motion_load); ClassDB::bind_method(D_METHOD("motion_pose", "clip", "time"), &RiftCore::motion_pose); ClassDB::bind_method(D_METHOD("loco", "speed", "phase"), &RiftCore::loco); ClassDB::bind_method(D_METHOD("set_vault", "blocks"), &RiftCore::set_vault); ClassDB::bind_method(D_METHOD("set_idle", "clip"), &RiftCore::set_idle); ClassDB::bind_method(D_METHOD("set_moves", "moves", "limit"), &RiftCore::set_moves); ClassDB::bind_method(D_METHOD("set_chain", "limit"), &RiftCore::set_chain); ClassDB::bind_method(D_METHOD("get_chain"), &RiftCore::get_chain); ClassDB::bind_method(D_METHOD("far_bugs", "pos", "range", "count"), &RiftCore::far_bugs); ClassDB::bind_method(D_METHOD("army_act", "index", "act"), &RiftCore::army_act); ClassDB::bind_method(D_METHOD("boss", "id", "armor"), &RiftCore::boss); ClassDB::bind_method(D_METHOD("unblock", "x", "z", "radius"), &RiftCore::unblock); ClassDB::bind_method(D_METHOD("set_near", "distance"), &RiftCore::set_near);
		ClassDB::bind_method(D_METHOD("gait", "speed", "phase"), &RiftCore::gait); ClassDB::bind_method(D_METHOD("army_setup", "poses"), &RiftCore::army_setup); ClassDB::bind_method(D_METHOD("army_add", "pos", "slot", "drop"), &RiftCore::army_add); ClassDB::bind_method(D_METHOD("army_step", "dt", "goal", "skill", "player"), &RiftCore::army_step); ClassDB::bind_method(D_METHOD("army_draw", "cam", "planes", "cap", "lod"), &RiftCore::army_draw);
		ClassDB::bind_method(D_METHOD("army_pos"), &RiftCore::army_pos); ClassDB::bind_method(D_METHOD("army_want", "index"), &RiftCore::army_want); ClassDB::bind_method(D_METHOD("blobs", "points"), &RiftCore::blobs); ClassDB::bind_method(D_METHOD("legs", "parts", "pos", "vel", "phase", "speed", "moving", "dt", "air"), &RiftCore::legs); ClassDB::bind_method(D_METHOD("act_count"), &RiftCore::act_count); ClassDB::bind_method(D_METHOD("part", "id", "part", "dmg"), &RiftCore::part); ClassDB::bind_method(D_METHOD("army_skin", "index", "skin"), &RiftCore::army_skin); ClassDB::bind_method(D_METHOD("set_rally", "pos", "sec"), &RiftCore::set_rally); ClassDB::bind_method(D_METHOD("army_alive"), &RiftCore::army_alive); ClassDB::bind_method(D_METHOD("army_hurt", "index", "dmg"), &RiftCore::army_hurt); ClassDB::bind_method(D_METHOD("army_blast", "pos", "radius", "dmg"), &RiftCore::army_blast); ClassDB::bind_method(D_METHOD("army_info", "index"), &RiftCore::army_info); ClassDB::bind_method(D_METHOD("army_clear"), &RiftCore::army_clear); ClassDB::bind_method(D_METHOD("get_kills"), &RiftCore::get_kills); ClassDB::bind_method(D_METHOD("solid", "pos", "radius"), &RiftCore::solid); ClassDB::bind_method(D_METHOD("set_aggr", "k"), &RiftCore::set_aggr); ClassDB::bind_method(D_METHOD("march", "from", "dir", "length"), &RiftCore::march);
	}
public:
	void setup(const PackedFloat32Array &h, const PackedVector3Array &b) { H.assign(h.ptr(), h.ptr() + h.size()); blk.clear(); bg.assign(GW * GL, {}); for (int i = 0; i < b.size(); i++) { const Vector3 q = b[i]; blk.push_back(q); for (int z = (int)((q.z - q.y - 3 - Z0) / 8); z <= (int)((q.z + q.y + 3 - Z0) / 8); z++) for (int x = (int)((q.x - q.y - 3 - X0) / 8); x <= (int)((q.x + q.y + 3 - X0) / 8); x++) if (x >= 0 && x < GW && z >= 0 && z < GL) bg[z * GW + x].push_back(i); } clear(); }
	void clear() { B.clear(); ix.clear(); ev.clear(); grid(); }
	int count() const { int n = 0; for (auto &b : B) n += b.s != 9; return n; } int get_kills() const { return kills; } void set_aggr(float k) { aggr = k; }
	float ground(float x, float z) const { const float u = std::min(std::max(x - X0 - .5f, 0.0f), W - 1.001f), v = std::min(std::max(z - Z0 - .5f, 0.0f), L - 1.001f); const int i = (int)u, j = (int)v, k = j * W + i; const float f = u - i, g = v - j; return (H[k] * (1 - f) + H[k + 1] * f) * (1 - g) + (H[k + W] * (1 - f) + H[k + W + 1] * f) * g; }
	Vector3 normal(float x, float z) const { return Vector3(ground(x - 1, z) - ground(x + 1, z), 2, ground(x, z - 1) - ground(x, z + 1)).normalized(); }
	Vector3 solid(Vector3 p, float r) const {   // 推出障礙物（圓柱）；障礙：x、半徑、z
		const int x = (int)((p.x - X0) / 8), z = (int)((p.z - Z0) / 8); if (x < 0 || z < 0 || x >= GW || z >= GL) return p; for (int i : bg[z * GW + x]) { const Vector3 &q = blk[i]; const float dx = p.x - q.x, dz = p.z - q.z, d2 = dx * dx + dz * dz, m = q.y + r; if (d2 < m * m && d2 > 1e-6f && p.y < ground(q.x, q.z) + q.y * 1.35f + .9f) { const float d = std::sqrt(d2); p.x = q.x + dx / d * m; p.z = q.z + dz / d * m; } } return p;
	}
	void boss(int id, float am) { auto it = ix.find(id); if (it == ix.end()) return; Bug &b = B[it->second]; b.am = am; b.hp = spec(b.k).hp; b.po = spec(b.k).poise; }   // 首領：傷害打折、不會被打死，只能破防後處決
	void unblock(float x, float z, float r) { for (auto &q : blk) if ((q.x - x) * (q.x - x) + (q.z - z) * (q.z - z) < r * r) q = Vector3(1e6f, 0, 1e6f); }   // 工事垮了：障礙移除
	PackedInt32Array shift(const PackedInt32Array &a, int o) const { PackedInt32Array r; r.resize(a.size()); const int *s = a.ptr(); int *d = r.ptrw(); for (int i = 0; i < (int)a.size(); i++) d[i] = s[i] + o; return r; }   // 合併網格用：索引整段平移
	bool occ = true; int nocc = 0;
	void set_occ(bool on) { occ = on; } int get_occ() const { return nocc; }
	bool behind(const Vector3 &c, const Vector3 &p, float h) {   // 被山丘擋住：從鏡頭看牠頭頂的視線，中途低於地面就看不到。25 公尺內不檢查
		if (!occ) return false; const Vector3 t(p.x, p.y + h, p.z), d = t - c; const float l = d.length(); if (l < 25) return false; const int n = std::min(40, (int)(l / 5)); for (int i = 1; i < n; i++) { const Vector3 q = c + d * ((float)i / n); if (ground(q.x, q.z) > q.y + .4f) { nocc++; return true; } } return false; }
	float march(Vector3 a, Vector3 d, float len) const {   // 射線碰到地形或障礙的距離
		float t = 0, st = .5f; while (t < len) { const Vector3 p = a + d * t; if (p.y < ground(p.x, p.z)) return t; const int x = (int)((p.x - X0) / 8), z = (int)((p.z - Z0) / 8); if (x >= 0 && z >= 0 && x < GW && z < GL) for (int i : bg[z * GW + x]) { const Vector3 &q = blk[i]; const float dx = p.x - q.x, dz = p.z - q.z; if (dx * dx + dz * dz < q.y * q.y * .8f && p.y < ground(q.x, q.z) + q.y * 1.1f + .7f) return t; } st = std::min(2.5f, .5f + t * .02f); t += st; } return len;
	}
	void army_setup(const PackedFloat32Array &p) { PT.assign(p.ptr(), p.ptr() + p.size()); } void army_clear() { A.clear(); }
	int army_add(Vector3 p, float slot, bool drop) { Sam a; a.p = p; a.v = Vector3(); a.yaw = 3.14159f; a.t = 0; a.cd = rr(.2f, 1.5f); a.hp = 100; a.ph = rf() * 6.28f; a.wk = 0; a.bl = 1; a.pb = 1; a.id = 1000 + (int)(ru() % 98000); a.tg = -1; a.s = drop ? 5 : 0; a.pa = a.pc = drop ? 9 : 0; a.slot = slot; a.lp = p; a.hv = rr(1, 4); a.sb = rf() < .5f ? 1.0f : -1.0f; auto job = [&](int q) { static const int8_t RL[5] = { 2, 0, 0, 1, 1 }, DU[5] = { 2, 0, 1, 0, 1 }; a.sq = q / 5; a.role = RL[q % 5]; a.duty = DU[a.sq % 5]; a.sk = a.role == 2 ? 3 : q % 11 == 4 ? 1 : q % 17 == 7 ? 2 : 0; if (a.sk == 1) a.role = 1; }; for (int i = 0; i < (int)A.size(); i++) if (A[i].s == 4 && A[i].t > 16) { job(i); A[i] = a; return i; } job((int)A.size()); A.push_back(a); return (int)A.size() - 1; }   // 陣亡超過 16 秒的位置給補充兵用
	PackedVector3Array army_pos() const { PackedVector3Array o; for (auto &a : A) o.push_back(a.s == 4 ? Vector3(0, -9999, 0) : a.p); return o; }   // 陣亡的丟到很遠，蟲不會去找
	void army_skin(int i, int s) { if (i >= 0 && i < (int)A.size()) { A[i].sk = (int8_t)s; A[i].role = s == 3 ? 2 : 1; } }
	Vector3 rly; float rlt = 0; void set_rally(Vector3 p, float s) { rly = p; rlt = s; }   // 堵缺口：突擊班往蟲洞集中
	int army_alive() const { int n = 0; for (auto &a : A) n += a.s != 4; return n; }
	bool army_hurt(int i, float d) { if (i < 0 || i >= (int)A.size() || A[i].s == 4 || A[i].s == 3) return false; Sam &a = A[i]; if (a.s == 9) d *= .25f; if (a.sk == 1) d *= .45f; else if (a.sk == 2) d *= .7f; a.hp -= d; a.ht = 0; if (a.hp > 0) { if (d > 9 && a.acd <= 0 && (a.s == 0 || a.s == 1) && rf() < .5f) { a.acd = rr(2.5f, 5.0f); const float sp = Vector2(a.v.x, a.v.z).length(); if (sp > 2) act(a, A_TRIP, std::min(3.0f, sp / 2.4f), 1.25f, std::atan2(a.v.x, a.v.z)); else act(a, rf() < .5f ? A_SAVEL : A_SAVEH, 1.0f, 1.35f, a.yaw); } return false; } if (a.ct >= 0) { auto it = ix.find(a.ct); if (it != ix.end() && B[it->second].s == 7) B[it->second].s = 0; a.ct = -1; } if (rf() < .5f && a.p.y - ground(a.p.x, a.p.z) < 1) { a.s = 3; a.t = 0; a.wk = 0; a.hp_ = -1; a.v = a.v * .7f; ps(a, 16, .35f); E(25, a.id, i, a.p, Vector3()); return false; }   // 一半的人只是倒下，十秒內有人來拉就站得起來
		a.s = 4; a.t = 0; a.v = a.v * .8f + Vector3(rr(-3, 3), 0, rr(-3, 3)); ps(a, (const int[3]){ 7, 16, 17 }[(int)(rf() * 2.999f)], rr(.28f, .5f)); E(11, a.id, i, a.p, Vector3()); return true; }
	int army_blast(Vector3 p, float r, float d) { int n = 0; for (int i = 0; i < (int)A.size(); i++) if (A[i].s != 4 && A[i].p.distance_to(p) < r) n += army_hurt(i, d * (1 - .5f * A[i].p.distance_to(p) / r)); return n; }
	PackedInt32Array far_bugs(Vector3 p, float r, int n) const { PackedInt32Array o; for (auto &b : B) if ((b.s == 0) && b.k < 4 && b.am == 1 && b.p.distance_squared_to(p) > r * r) { o.push_back(b.id); if (o.size() >= n) break; } return o; }   // 離玩家太遠、幫不上戰鬥的蟲
	int link_(const Sam &a, const Vector3 &pl) const {   // 連段的下一隻：近、沒人抓著、不是玩家正要處決的
		int id = -1; float bs = 1e9f; for (auto &b : B) { if (b.s == 9 || b.s == 5 || b.s == 7 || b.k > 3 || b.am < 1) continue; const Vector3 o = b.p - a.p; const float d = o.length(); if (d > 24 || o.y > 9) continue; if (b.s == 4 && b.p.distance_squared_to(pl) < 400) continue; if (b.p.distance_squared_to(pl) < 12) continue; const float sc = d + (b.k == 3 ? 5 : 0); if (sc < bs) { bs = sc; id = b.id; } } return id; }
	bool grab_(Sam &a, int i, int id) { auto it = ix.find(id); if (it == ix.end()) return false; Bug &b = B[it->second]; a.ct = id; b.s = 7; b.t = 0; b.v = Vector3(); a.ac = -1; a.t = 0; a.cl = 0; a.hit = 0; const Vector3 o = b.p - a.p; E(15, a.id, i, a.p, o.normalized() * 30); ps(a, rf() < .45f ? 12 : 11, .06f); return true; }
	void chain_end(Sam &a) { auto it = ix.find(a.ct); if (it != ix.end() && B[it->second].s == 7) { B[it->second].s = 0; } a.ct = -1; a.ccd = rr(2.5f, 5.5f) * (a.sk == 2 ? .4f : 1); const float gy = ground(a.p.x, a.p.z); a.p = solid(a.p, .55f); if (a.p.y > gy + .6f) { a.s = 6; a.v = a.cf * 5; a.v.y = 1; ps(a, 9, .12f); } else { a.p.y = gy; a.s = 0; ps(a, 0, .2f); } a.t = 0; a.yaw = std::atan2(a.cf.x, a.cf.z); a.lp = a.p; }
	void chain_(Sam &a, int i, float dt, const Vector3 &pl) {   // 隊友的連段（使用者指定要熱鬧）：推進器衝到蟲面前 → 功夫招式 → 打倒 → 衝向下一隻
		auto it = ix.find(a.ct); Bug *b = it != ix.end() && B[it->second].s == 7 ? &B[it->second] : nullptr; nchain++; a.ht = std::max(a.ht, 1.0f); a.wk = 0;
		if (a.ac < 0) {   // 衝刺
			if (!b || a.t > 1.6f) { chain_end(a); return; } b->t = 0; Vector3 o = b->p - a.p; Vector3 f(o.x, 0, o.z); f = f.length() > .05f ? f.normalized() : a.cf; a.cf = f; const float stand = 1.35f + spec(b->k).rad * .8f; Vector3 to = b->p - f * stand; to.y = std::max(ground(to.x, to.z), b->p.y - 1.15f); const Vector3 d = to - a.p; const float l = d.length(), st = 30 * WALK * dt; a.yaw = std::atan2(f.x, f.z);
			if (l <= st + .05f) { a.p = to; a.ac = (int8_t)(ru() % MV.size()); a.cm = a.ac; a.af = 0; a.hit = 0; b->d = -f; } else { a.p += d / l * st; a.p.y = std::max(a.p.y, ground(a.p.x, a.p.z)); }
			if ((a.cl -= dt) <= 0) { a.cl = .035f; E(20, a.id, i, a.p, d / std::max(l, .01f)); } return; }
		const Mv &m = MV[a.ac]; a.af += dt * 1.45f; if (b) { b->t = 0; }
		if (!a.hit && a.af >= m.hit) { a.hit = 1; if (b) { const int k = b->k; const Vector3 bp = b->p; E(12, i, k, bp, a.cf); b->s = 4; if (k < 3) die(*b, a.cf * rr(14, 24) + Vector3(0, rr(4, 11), 0), 2); else { b->hp -= 9; b->fl = 1; if (b->hp <= 0) die(*b, a.cf * 10 + Vector3(0, 5, 0), 2); else { b->s = 7; b->t = 0; a.hit = 2; } } } }
		if (a.hit == 2 && a.af >= std::min(m.end, m.hit + .24f) && b) { a.ac = (int8_t)((a.ac + 1 + ru() % (MV.size() - 1)) % MV.size()); a.af = 0; a.hit = 0; return; }   // 真蟄蟲要連打三招
		if (a.af >= std::min(m.end, m.hit + .30f)) { const int nx = --a.cn > 0 ? link_(a, pl) : -1; if (nx < 0 || !grab_(a, i, nx)) chain_end(a); } }
	bool army_act(int i, int k) { if (i < 0 || i >= (int)A.size()) return false; Sam &a = A[i]; const float sp = Vector2(a.v.x, a.v.z).length(); return act(a, k, std::max(1.0f, sp / 6), 1, a.yaw); }   // 測試用
	PackedFloat32Array army_info(int i) const { PackedFloat32Array o; if (i < 0 || i >= (int)A.size()) return o; const Sam &a = A[i]; for (float f : { a.p.x, a.p.y, a.p.z, (float)a.id, (float)a.s, a.hp, a.yaw, (float)a.ac }) o.push_back(f); return o; }
	// ───────────── 隊友（R4 重寫）─────────────
	// 每 5 人一班。職責 duty：0 前線（班在玩家前方展開）1 側翼 2 護衛（貼著玩家，專打撲向玩家的蟲）。打法 role：0 射手（保持距離、點放）1 格鬥（推進突刺＋三連擊）2 重砲（蹲下集氣、範圍爆破）
	// 狀態 s：0 行動 1 射擊中 2 格鬥 4 陣亡 5 空降 6 噴射跳（跨過障礙、脫困）7 重砲集氣
	// 姿勢序（POSES）：0 站 1 瞄準 2 右拳預備 3 右拳 4 左勾 5 踢預備 6 踢 7 倒地 8 跪 9 懸停 10 上勾
	// 事件：10 開火(序號, 目標) 11 陣亡(編號, 序號) 12 拳腳命中(序號) 13 落地 14 重砲(序號, 目標) 15 噴射（閃避、起跳）
	bool wall(const Vector3 &p, float gy, float r) const {   // 這一步走不過去：障礙物、懸崖、裂縫
		const float g = ground(p.x, p.z); if (g > gy + 3.2f || g < gy - 4.5f) return true;
		const int x = (int)((p.x - X0) / 8), z = (int)((p.z - Z0) / 8); if (x < 0 || z < 0 || x >= GW || z >= GL) return true;
		for (int i : bg[z * GW + x]) { const Vector3 &q = blk[i]; const float dx = p.x - q.x, dz = p.z - q.z, m = q.y + r; if (dx * dx + dz * dz < m * m) return true; }
		return false;
	}
	float clear_(const Vector3 &p, const Vector3 &d, float len) const { float gy = ground(p.x, p.z); for (float t = 1.0f; t <= len; t += 1.2f) { const Vector3 q = p + d * t; if (wall(q, gy, .75f)) return t; gy = ground(q.x, q.z); } return len; }
	Vector3 steer(Sam &a, const Vector3 &want) const {   // 往想去的方向看，被擋就找最省力的繞路；記住繞哪一邊，不左右搖擺
		const float sp = want.length(); if (sp < 1) return want; const Vector3 d = want / sp; const float look = std::min(10.0f, 3.5f + sp * .35f); if (clear_(a.p, d, look) >= look) return want;
		float best = -1e9f; Vector3 o = d; static const float AN[8] = { .4f, .8f, 1.2f, 1.7f, -.4f, -.8f, -1.2f, -1.7f };
		for (float an : AN) { const Vector3 q = d.rotated(Vector3(0, 1, 0), an * a.sb); const float c = clear_(a.p, q, look), k = c / look * 2.2f - std::abs(an) * .55f - (an < 0 ? .35f : 0); if (k > best) { best = k; o = q; } }
		if (o.cross(d).y * a.sb > 0) a.sb = -a.sb; return o * sp;
	}
	void hop(Sam &a, int i, const Vector3 &dir, float up, float fw) { a.s = 6; a.t = 0; a.stk = 0; a.v = dir * fw + Vector3(0, up, 0); ps(a, 9, .12f); E(15, a.id, i, a.p, a.v); }
	void army_step(float dt, Vector3 g, float skill, Vector3 pl) {
		rlt -= dt; const int chains = nchain; nchain = 0; int fresh = 0;
		if (head.size() != HN || nxt.size() != B.size()) grid();
		std::vector<int16_t> crowd(B.size(), 0); for (auto &a : A) if (a.s != 4) { auto it = ix.find(a.tg); if (it != ix.end()) crowd[it->second]++; }
		Vector3 fw = g - pl; fw.y = 0; const float gl = fw.length(); fw = gl > 12 ? fw / gl : Vector3(0, 0, -1); const Vector3 rt(-fw.z, 0, fw.x); const Vector3 cen = pl + fw * std::min(26.0f, gl * .5f);
		for (int i = 0; i < (int)A.size(); i++) {
			Sam &a = A[i]; a.t += dt; a.cd -= dt; a.dcd -= dt; a.hv -= dt; a.ht += dt; a.bt -= dt; a.bl = std::min(1.0f, a.bl + dt * a.pb); a.mw = false; const float gy = ground(a.p.x, a.p.z);
			if (a.s == 4) { a.wk = 0; a.v *= std::exp(-dt * 3.5f); a.p.x += a.v.x * dt; a.p.z += a.v.z * dt; a.p.y += (gy - a.p.y) * std::min(1.0f, dt * 9); continue; }
			if (a.s == 3) { a.wk = 0; a.v *= std::exp(-dt * 3.5f); a.p.x += a.v.x * dt; a.p.z += a.v.z * dt; a.p.y += (gy - a.p.y) * std::min(1.0f, dt * 9); if (a.t > 11) { a.s = 4; a.t = 0; E(11, a.id, i, a.p, Vector3()); } continue; }
			if (a.s == 11) {   // 拉同伴起來：蹲下伸手，拉起後兩人一起回到戰鬥
				Sam *o = a.hp_ >= 0 && a.hp_ < (int)A.size() ? &A[a.hp_] : nullptr; a.v = Vector3(); a.wk = 0; a.p.y = gy;
				if (!o || o->s != 3) { a.s = 0; a.hp_ = -1; ps(a, 0, .25f); continue; } Vector3 d = o->p - a.p; a.yaw += std::remainder(std::atan2(d.x, d.z) - a.yaw, 6.2831853f) * std::min(1.0f, dt * 10);
				if (a.t > 1.0f) { o->hp = 65; o->ht = 0; o->pc = 0; o->pa = 16; o->bl = 0; o->pb = 2.2f; o->s = 0; o->t = 0; o->v = Vector3(); o->hp_ = -1; if (!AC.empty()) act(*o, A_RISE, .6f, 1.2f, o->yaw); a.s = 0; a.t = 0; a.hp_ = -1; ps(a, 0, .3f); E(26, o->id, i, o->p, Vector3()); } continue; }
			if (a.s == 5) { a.v.y = std::max(a.v.y - 16 * dt, a.p.y - gy < 22 ? -7.0f : -46.0f); if (a.p.y - gy < 22 && a.v.y < -8) a.v.y += 90 * dt; a.p += a.v * dt; if (a.p.y <= gy) { a.p.y = gy; a.s = 0; a.t = 0; a.v = Vector3(); ps(a, 0, .3f); if (rf() < .55f && (int)AC.size() > A_HERO) act(a, A_HERO, 1, 1, a.yaw); else act(a, A_LAND, .5f, 1.1f, a.yaw); E(13, a.id, i, a.p, Vector3()); } continue; }
			if (a.ht > 4) a.hp = std::min(100.0f, a.hp + 7 * dt); a.acd -= dt; a.ccd -= dt;
			if (a.s == 9) { chain_(a, i, dt, pl); continue; }
			if (a.ccd <= 0 && (a.s == 0 || a.s == 1) && !MV.empty() && chains + fresh < maxchain && a.p.distance_squared_to(pl) < 80 * 80) { const int id = link_(a, pl); if (id >= 0 && grab_(a, i, id)) { a.s = 9; a.cn = 3 + (int)(rf() * 4); fresh++; continue; } a.ccd = .3f; }
			if (a.s == 8) {   // 播放整段動作：位移與轉向都由動作帶著走
				const Act &c = AC[a.ac]; Quaternion Q[15]; float r0[4], r1[4], r2[4]; ms_(c.c, c.a, Q, r0); ms_(c.c, a.af, Q, r1); a.af += dt * 30 * a.ar; ms_(c.c, std::min(a.af, c.b), Q, r2); const float cy = std::cos(a.ay - r0[3]), sy = std::sin(a.ay - r0[3]), dx = (r2[1] - r1[1]) * a.ak, dz = (r2[2] - r1[2]) * a.ak; Vector3 d(dx * cy + dz * sy, 0, -dx * sy + dz * cy);
				const bool va = a.ac >= A_VA && a.ac <= A_VC; a.p += d; if (!va) a.p = solid(a.p, .55f); a.p.x = std::min(std::max(a.p.x, X0 + 6), X0 + W - 6.0f); a.p.y = ground(a.p.x, a.p.z); if (dt > 1e-5f) a.v = d / dt; a.v.y = 0; a.yaw = a.ay + r2[3] - r0[3]; a.wk = std::min(1.0f, Vector2(a.v.x, a.v.z).length() / 6.0f);
				if (a.af >= c.b) { a.s = 0; a.t = 0; a.yaw = std::remainder(a.yaw, 6.2831853f); a.lp = a.p; a.gv = std::max(.6f, Vector2(a.v.x, a.v.z).length()); if (va) a.p = solid(a.p, .55f); } continue; }
			if (a.s == 10) {   // 陡坡往下：盜壘式滑鏟（R44，使用者指定），揚塵；坡緩了就順勢跑起來
				const Vector3 nn = normal(a.p.x, a.p.z); const float gr = std::sqrt(nn.x * nn.x + nn.z * nn.z) / nn.y; const Vector3 dn = gr > .05f ? Vector3(nn.x, 0, nn.z).normalized() : a.cf; a.wk = 0; a.v.y = 0;
				a.v += dn * (12.0f * std::min(1.3f, gr)) * dt; a.v *= std::exp(-dt * (gr < .5f ? 1.6f : .45f)); const float sp = std::min(16.0f, a.v.length()); if (sp > .1f) { a.v = a.v.normalized() * sp; a.cf = a.v / sp; }
				a.p.x += a.v.x * dt; a.p.z += a.v.z * dt; a.p = solid(a.p, .6f); a.p.x = std::min(std::max(a.p.x, X0 + 6), X0 + W - 6.0f); const float g2 = ground(a.p.x, a.p.z); if (a.p.y - g2 > sp * dt * 2.4f + .25f) { a.s = 6; a.t = 0; ps(a, 9, .15f); continue; } a.p.y = g2;
				a.yaw += std::remainder(std::atan2(a.cf.x, a.cf.z) - a.yaw, 6.2831853f) * std::min(1.0f, dt * 12); if ((a.du -= dt) <= 0) { a.du = .05f; E(22, a.id, i, a.p, a.v); }
				if ((gr < .42f && a.t > .35f) || a.t > 7 || (sp < 2.2f && a.t > .5f)) { a.s = 0; a.t = 0; a.gv = std::max(3.0f, sp); a.jc = 1.0f; a.lp = a.p; ps(a, 0, .22f); } continue; }
			if (a.s == 6) {   // 噴射跳
				a.v.y -= 24 * dt; a.p += a.v * dt; a.wk = 0; if (a.v.y > 0) { a.p.y = std::max(a.p.y, gy + .05f); if (a.jc > 1.2f && (a.du -= dt) <= 0) { a.du = .04f; E(23, a.id, i, a.p, a.v); } } if (a.p.x < X0 + 4 || a.p.x > X0 + W - 4) a.v.x = -a.v.x; const float g2 = ground(a.p.x, a.p.z); if (a.p.y <= g2 && a.v.y < 0) { a.p.y = g2; a.p = solid(a.p, .6f); a.s = 0; a.t = 0; a.v.y = 0; a.lp = a.p; ps(a, 0, .2f); if (rf() < .4f && (int)AC.size() > A_HERO) act(a, A_HERO, .6f, 1.35f, std::atan2(a.v.x, a.v.z)); else act(a, A_RUNLAND, std::max(.8f, Vector2(a.v.x, a.v.z).length() / 4.6f), 1.2f, std::atan2(a.v.x, a.v.z)); continue; } const float yw = std::atan2(a.v.x, a.v.z); a.yaw += std::remainder(yw - a.yaw, 6.2831853f) * std::min(1.0f, dt * 8); continue; }
			// ── 找目標：近的優先；同一隻不超過三人圍；護衛先救玩家；重砲找大隻或成群的
			if ((a.chk -= dt) <= 0) {
				a.chk = .22f + .1f * rf(); float bs = 1e9f; int id = -1; bool danger = false; Vector3 dd, bud; { float bd = 36; for (int k = 0; k < (int)A.size(); k++) if (k != i && A[k].s != 4 && A[k].s != 3) { Vector3 o = a.p - A[k].p; o.y = 0; const float d2 = o.length_squared(); if (d2 < bd && d2 > .01f) { bd = d2; bud = o / std::sqrt(d2); } } }   // 背靠背（R50）：身邊有同伴時，優先打朝外那一側的蟲
				for (int k = 0; k < (int)B.size(); k++) { const Bug &b = B[k]; if (b.s == 9 || b.s == 5) continue; const Vector3 o = b.p - a.p; const float d2 = o.length_squared(); if (d2 > 115 * 115) continue; const float d = std::sqrt(d2); if (b.s == 4 && b.p.distance_squared_to(pl) < 900) continue;   // 破防的留給玩家處決
					if (b.tg == i && (b.s == 1 || b.s == 2) && d < 11) { danger = true; dd = o; }
					float sc = (bud.x != 0 || bud.z != 0 ? -6.5f * (o.x * bud.x + o.z * bud.z) / std::max(d, 1.0f) : 0.0f) + d + std::max(0, (int)crowd[k] - (b.k >= 3 ? 5 : 1)) * 7.0f - (b.tg == i ? 9 : 0) - (b.id == a.tg ? 5 : 0); if (a.duty == 2 && b.tg == -1) sc -= 16; if (a.role == 2) sc += b.k >= 3 ? -18 : d < 10 ? 12 : 0; if (a.role == 1) { sc += d * .6f; if (b.p.y - ground(b.p.x, b.p.z) > 6) sc += 15; } if (sc < bs) { bs = sc; id = b.id; } }
				a.tg = id;
				if (danger && a.dcd <= 0 && a.s != 2 && rf() < .35f + .3f * skill) { a.dcd = rr(1.3f, 2.4f); dd.y = 0; dd.normalize(); Vector3 sd(-dd.z, 0, dd.x); if (rf() < .5f) sd = -sd; if (clear_(a.p, sd, 5) < 5) sd = -sd; a.dv = (sd - dd * .35f).normalized() * 10; a.bt = .24f; E(15, a.id, i, a.p, a.dv); }   // 側向噴射閃避
				{ const float m = Vector2(a.p.x - a.lp.x, a.p.z - a.lp.z).length(); a.stk = a.tgt && m < .45f ? a.stk + 1 : 0; a.lp = a.p; }   // 卡住：想走卻沒動，連續三次就噴射跳開
			}
			auto it = ix.find(a.tg); const Bug *b = it != ix.end() && B[it->second].s != 9 && B[it->second].s != 5 ? &B[it->second] : nullptr; if (!b) a.tg = -1;
			// ── 該站哪裡
			Vector3 post; const float lat = ((a.sq * 5 % 7) - 3) * 12.5f, in = ((i % 5) - 2) * 3.4f;
			if (a.duty == 2) { const float an = a.ph + a.sq; post = pl + Vector3(std::cos(an), 0, std::sin(an)) * (6.0f + (i % 5) * 1.6f); }
			else if (a.duty == 1) post = cen + rt * ((a.sq & 1 ? 1.0f : -1.0f) * (34 + in)) - fw * 6.0f; else post = cen + rt * (lat + in) + fw * ((a.sq % 3) * 7.0f + std::sin(a.ph * 5) * 3);
			int fall = -1; if (a.s == 0 || a.s == 1) { float bd = 20 * 20; for (int k = 0; k < (int)A.size(); k++) if (A[k].s == 3 && (A[k].hp_ < 0 || A[k].hp_ == i)) { const float d2 = A[k].p.distance_squared_to(a.p); if (d2 < bd) { bd = d2; fall = k; } } if (fall >= 0) { for (int k = 0; k < (int)A.size(); k++) if (A[k].s == 3 && A[k].hp_ == i && k != fall) A[k].hp_ = -1; A[fall].hp_ = i; } }   // 附近有人倒下：最近的一個過去拉
			if (rlt > 0 && a.duty == 0 && i % 2 == 0) { const float an = a.ph * 2; post = rly + Vector3(std::cos(an), 0, std::sin(an)) * 9; }
			Vector3 to = post - a.p; to.y = 0; const float pd = to.length(); Vector3 want; float face = a.yaw; const float leash = a.duty == 2 ? 26 : 80;
			if (pd > 2.5f) want = to / pd * (pd > leash ? 9.6f : pd > 14 ? 8.0f : 4.6f);
			if (b) {
				Vector3 o = b->p - a.p; const float d = o.length(), R_ = spec(b->k).rad; const float hi = b->p.y - gy; face = std::atan2(o.x, o.z); o.y = 0; const float od_ = o.length(); const Vector3 od = od_ > .01f ? o / od_ : Vector3(0, 0, 1), sd(-od.z, 0, od.x); const float str = std::sin(time * (.5f + a.ph * .07f) + a.ph * 9) > 0 ? 1.0f : -1.0f;
				if (a.s == 2) {   // 突刺＋三連擊
					want = od * (od_ > R_ + 1.5f ? 33.0f : 0); static const float TH[3] = { .20f, .46f, .74f }; static const int8_t PS_[3] = { 3, 4, 10 }, PK[3] = { 6, 3, 10 };
					if (a.hit < 3 && a.t > TH[a.hit]) { ps(a, a.ph > 3.1f ? PK[a.hit] : PS_[a.hit], .09f); if (d < R_ + 3.2f) { E(12, i, b->k, b->p, od); hit(b->id, b->k >= 3 ? 2.0f * skill : 4, (od + Vector3(0, .6f, 0)) * 14, 1.6f); } a.hit++; }
					if (a.t > .98f) { a.s = 0; a.t = 0; a.cd = rr(.7f, 1.6f) / std::max(.4f, skill); ps(a, 0, .2f); }
				} else if (a.s == 7) {   // 重砲：蹲下集氣 → 範圍爆破
					want = Vector3(); if (a.t > .62f) { const Vector3 mz = a.sk == 3 ? a.p + Vector3(std::cos(face) * .30f + std::sin(face) * .5f, 1.28f, -std::sin(face) * .30f + std::cos(face) * .5f) : a.p + Vector3(std::sin(face), 1.2f, std::cos(face)); E(14, i, b->id, mz, b->p); blast(b->p, 4.8f, 7.0f * skill, 15, 9); a.s = 0; a.t = 0; a.hv = rr(4.0f, 6.5f) / std::max(.4f, skill); ps(a, 0, .3f); }
				} else {
					const bool far_ = pd > leash;   // 離隊太遠先歸隊；其餘一律主動壓上去接敵，不在原地等
					if (!far_) { if (a.role == 1) { if (hi < 6) want = od * (d > 9 ? 9.4f : 2.5f) + sd * str * 2; else if (d < 12) want = -od * 3 + sd * str * 4; } else { const float lo = a.role == 2 ? 14 : 6, up = a.role == 2 ? 30 : 15; if (d < lo) want = -od * 4 + sd * str * 4; else if (d < up) want = od * 2.5f + sd * str * 4.5f; else want = od * 8.6f; } }
					if (!far_ && a.role == 0 && d > 15 && hi < 8) { const bool go = ((int)(time / 3.2f) + a.sq) % 2 == 0; if (go) want *= 1.12f; else { want *= .30f; a.cd -= dt * .5f; } }   // 交替躍進（R50）：半數的班往前衝，另一半放慢、加快射速掩護
					if (a.cd <= 0 && d < R_ + (a.role == 1 ? 13 : 5) && a.role != 2 && hi < 7 && !far_) { a.s = 2; a.t = 0; a.hit = 0; ps(a, a.ph > 3.1f ? 5 : 2, .14f); E(15, a.id, i, a.p, od * 20); }
					else if (a.role == 2 && a.hv <= 0 && d > 7 && d < 52 && !far_) { a.s = 7; a.t = 0; ps(a, 8, .2f); }
					else if (a.cd <= 0 && a.rl <= 0 && d < 56) {   // 點放：射手四發、其他人兩發
						if (a.bn <= 0) a.bn = a.role == 0 ? 4 : 2; a.bn--; a.cd = a.bn > 0 ? .11f : rr(.55f, 1.25f) * (a.role == 0 ? 1 : 1.5f); ps(a, 1, .1f); a.s = 1; a.t = 0; if (a.bn <= 0 && ++a.mag >= 5) { a.mag = 0; a.rl = 1.5f; E(27, a.id, i, a.p, Vector3(std::sin(face), 0, std::cos(face))); }   // 打完五輪：手砲過熱，抬臂排氣、換能量匣
						 const Vector3 mz = a.p + Vector3(std::sin(face) * .75f - std::cos(face) * .2f, 1.42f, std::cos(face) * .75f + std::sin(face) * .2f); E(10, i, b->id, mz, b->p);
						if (rf() < .42f * (.10f + .34f * skill) * (d > 35 ? .7f : 1)) hit(b->id, 1.0f, od * 2, .22f); } }
			} else if (a.s == 2 || a.s == 7) { a.s = 0; a.t = 0; ps(a, 0, .2f); }
			if (fall >= 0 && (a.s == 0 || a.s == 1)) { Vector3 o = A[fall].p - a.p; o.y = 0; const float d = o.length(); if (d < 1.3f) { a.s = 11; a.t = 0; a.hp_ = fall; ps(a, 19, .22f); continue; } want = o / std::max(d, .01f) * 9.2f; if (!b) face = std::atan2(o.x, o.z); }
			if (a.s == 1 && a.t > .7f) a.s = 0; a.rl -= dt; if (a.s == 0) ps(a, a.rl > 0 ? 18 : 0, a.rl > 0 ? .14f : .25f); if (!b && want.length_squared() > 1) face = std::atan2(want.x, want.z);
			// ── 移動：繞路、閃避、分開站、脫困
			if (a.s == 0 || a.s == 1) { const float sp = Vector2(a.v.x, a.v.z).length(), wl = want.length(); const Vector3 vd = sp > .1f ? a.v / sp : Vector3(0, 0, 1);
				if (a.acd <= 0 && sp > 2.3f && !AC.empty()) {
					int hit_ = -1; if (wl > 4) { const Vector3 c = a.p + vd * 2.6f; const int x = (int)((c.x - X0) / 8), z = (int)((c.z - Z0) / 8); if (x >= 0 && z >= 0 && x < GW && z < GL) for (int q : bg[z * GW + x]) if (q < (int)vlt.size() && vlt[q]) { const float ox = blk[q].x - a.p.x, oz = blk[q].z - a.p.z, al = ox * vd.x + oz * vd.z, la = std::abs(ox * vd.z - oz * vd.x); if (al > 1.5f && al < 3.4f && la < 1.3f) { hit_ = q; break; } } }
					if (hit_ >= 0) { const float k = std::min(2.4f, std::max(1.0f, sp / 5.4f)); if (clear_(a.p + vd * 5.5f * k, vd, 2) >= 1.9f) { a.acd = rr(2, 4); const int w = A_VA + (int)(rf() * 2.99f); act(a, w, k, std::min(1.3f, std::max(.95f, sp / 8)), std::atan2(vd.x, vd.z)); E(17, a.id, i, a.p, vd); continue; } }
					else if (std::abs(a.ly) < .7f && !a.rv && sp < 13) {   // 慣性（R49，使用者指定）：高速變向一定要踩煞、蹬地再出去；戰鬥中也要看得到，不限沒有目標的時候
						const float cs = wl > .1f ? want.dot(vd) / wl : 1, vy = std::atan2(vd.x, vd.z); const bool lf = want.cross(vd).y > 0, near_ = b && b->p.distance_to(a.p) < 7; const Vector3 wd_ = wl > .1f ? want / wl : vd;
						if (near_) {}
						else if (wl > 4 && sp > 2.8f && cs < -.62f && clear_(a.p + vd * 2.2f, vd, 1.5f) >= 1.4f) { a.acd = rr(1.2f, 2.6f); const bool u = rf() < .5f; act(a, lf ? (u ? A_REVL : A_REVL2) : (u ? A_REVR : A_REVR2), sp / 5.0f, 1.2f, vy); E(18, a.id, i, a.p, vd); continue; }
						else if (wl > 4 && sp > 3.0f && cs < .42f && cs > -.45f && clear_(a.p, wd_, 4) >= 3.9f) { a.acd = rr(1.0f, 2.2f); act(a, lf ? A_CUTL : A_CUTR, sp / 4.0f, 1.25f, vy); E(18, a.id, i, a.p, vd); continue; }
						else if (wl < 1.5f && sp > 3.0f) { a.acd = rr(1.2f, 2.5f); const float q_ = rf(); act(a, q_ < .4f ? A_STOP : q_ < .7f ? A_STOP2 : A_STOP3, std::min(2.0f, sp / (q_ < .4f ? 6.6f : 5.2f)), 1.2f, vy); E(18, a.id, i, a.p, vd); continue; } } }
				else if (a.acd <= 0 && sp < .8f && wl > 6 && a.ht > .5f && !AC.empty() && std::abs(std::remainder(std::atan2(want.x, want.z) - a.yaw, 6.2831853f)) < .6f && clear_(a.p, want / wl, 4) >= 3.9f) { a.acd = rr(2, 4); act(a, rf() < .6f ? A_START : A_START2, 1.25f, 1.25f, std::atan2(want.x, want.z)); continue; }   // 起跑：先前傾蹬地
				else if (a.acd <= 0 && sp < .6f && wl < 1 && !b && a.t > 2.5f && rf() < dt * .12f && !AC.empty()) { a.acd = rr(8, 20); act(a, A_KNEEL, 1, 1, a.yaw); continue; } }
			// ── 陡坡（R44）：往下就滑，往上就開噴射飛上去
			a.jc -= dt;
			if ((a.s == 0 || a.s == 1) && a.jc <= 0) {
				const Vector3 nn = normal(a.p.x, a.p.z); const float gr = std::sqrt(nn.x * nn.x + nn.z * nn.z) / nn.y, wl = want.length(); const Vector3 wd = wl > .1f ? want / wl : Vector3();
				if (gr > .80f) { const Vector3 dn = Vector3(nn.x, 0, nn.z).normalized(); if (wd.dot(dn) > .25f || gr > 1.25f) { a.s = 10; a.t = 0; a.du = 0; a.v.y = 0; a.cf = dn; a.v = dn * std::max(4.5f, a.v.dot(dn)); ps(a, 13 + (int)(rf() * 2.999f), .14f); continue; } }   // 三種滑法隨機（都是腳先到；頭朝前的撲壘使用者說好笑，不要）
				if (wl > 3 && ground(a.p.x + wd.x * 5, a.p.z + wd.z * 5) - gy > 3.7f) {
					float top = gy, td = 0, last = gy; for (float d = 2; d <= 40; d += 2) { const float h = ground(a.p.x + wd.x * d, a.p.z + wd.z * d); if (h > top) { top = h; td = d; } if (d > 5 && h - last < .9f) break; last = h; }
					const float dh = top - gy; if (dh > 2.5f && dh < 30) { const float vy = std::sqrt(48 * (dh + 2.6f)), T = vy / 24 + std::sqrt(5.2f / 24); hop(a, i, wd, vy, std::min(20.0f, (td + 2.5f) / T)); a.jc = T + 1.6f; a.du = 0; continue; } } }
			want *= WALK;
			if (want.length_squared() > 1 && a.s != 2) { const Vector3 w0 = want / want.length(); want = steer(a, want); if (a.stk >= 3 || (a.stk >= 1 && clear_(a.p, w0, 3) < 2.5f)) { Vector3 h = w0; if (clear_(a.p + h * 9, h, 1.2f) < 1.2f) h = h.rotated(Vector3(0, 1, 0), a.sb * 1.1f); hop(a, i, h, 11.0f, 8.0f); continue; } }
			a.tgt = want.length_squared() > 6 && a.s != 2 && a.s != 7; a.mw = a.tgt;
			Vector3 sep; for (int k = 0; k < (int)A.size(); k++) if (k != i && A[k].s != 4) { Vector3 o = a.p - A[k].p; o.y = 0; const float d2 = o.length_squared(); if (d2 < 7.3f && d2 > 1e-4f) { const float d = std::sqrt(d2); sep += o / d * (2.7f - d) * 3; } } { Vector3 o = a.p - pl; o.y = 0; const float d = o.length(); if (d < 2.6f && d > .01f) sep += o / d * (2.6f - d) * 6; }
			Vector3 vv = want + sep; float ac = a.s == 2 ? 14.0f : 6.0f; if (a.bt > 0) { vv = a.dv; ac = 22; } a.v.y = 0; { const Vector3 nn = normal(a.p.x, a.p.z); const float l_ = vv.length(); if (l_ > 1 && a.bt <= 0) { const float up = -(nn.x * vv.x + nn.z * vv.z) / (nn.y * l_); vv *= 1 - std::min(.45f, std::max(-.05f, up * .55f)); } const float gr = std::sqrt(nn.x * nn.x + nn.z * nn.z) / nn.y; if (gr > 1.15f) { const Vector3 dn = Vector3(nn.x, 0, nn.z).normalized(); const float c = vv.dot(dn); if (c < 0) vv -= dn * c; vv += dn * std::min(7.0f, (gr - 1.15f) * 9); } } { Vector3 dv_ = (vv - a.v) * std::min(1.0f, dt * ac); const float mx = (a.bt > 0 || a.s == 2 ? 400.0f : 27.0f) * dt, l_ = dv_.length(); if (l_ > mx) dv_ *= mx / l_; a.v += dv_; }   // 一般跑動加減速上限 27 公尺/秒²：有重量，不會瞬間變向
			a.p.x += a.v.x * dt; a.p.z += a.v.z * dt; a.p = solid(a.p, .55f); a.p.x = std::min(std::max(a.p.x, X0 + 6), X0 + W - 6.0f); const float ng = ground(a.p.x, a.p.z); a.p.y = ng;
			const float sp = Vector2(a.v.x, a.v.z).length(); a.wk += (std::min(1.0f, sp / 3.0f) * (a.s == 2 || a.s == 7 ? 0 : 1) - a.wk) * std::min(1.0f, dt * 8); { const float gv = std::max(.6f, sp); a.gv += (gv - a.gv) * std::min(1.0f, dt * 6); { const Vector3 nn = normal(a.p.x, a.p.z); const float il = sp > .3f ? 1 / sp : 0, gx = -nn.x / nn.y, gz = -nn.z / nn.y, e = std::min(1.0f, dt * 7); a.sf += (std::atan((gx * a.v.x + gz * a.v.z) * il) - a.sf) * e; a.ss += (std::atan((gx * a.v.z - gz * a.v.x) * il) - a.ss) * e; } a.gf += (a.rv ? -1 : 1) * dt * sp / (stride(a.gv) * kst_(a.gv, a.sf)); a.gf -= std::floor(a.gf); }
			{ float rel = sp > .6f ? std::remainder(std::atan2(a.v.x, a.v.z) - a.yaw, 6.2831853f) : 0; a.rv = std::abs(rel) > (a.rv ? 1.75f : 2.0f); if (a.rv) rel = std::remainder(rel + 3.14159265f, 6.2831853f); rel = std::min(1.3f, std::max(-1.3f, rel)); a.ly += (rel - a.ly) * std::min(1.0f, dt * 9); }
			if (dt > 1e-5f) { a.ac_ = a.ac_.lerp((a.v - a.pv) / dt, std::min(1.0f, dt * 7)); a.pv = a.v; }
			const float dy = std::remainder(face - a.yaw, 6.2831853f); a.hy += (std::min(1.1f, std::max(-1.1f, dy)) - a.hy) * std::min(1.0f, dt * 14); { const float mx = 7.5f * dt, st = dy * std::min(1.0f, dt * 9); a.yaw += std::min(mx, std::max(-mx, st)); }   // 轉身最快每秒 430 度，頭先轉過去
		}
	}
	bool army_want(int i) const { return i >= 0 && i < (int)A.size() && A[i].mw; }   // 測試用：這一刻想移動嗎
	// 17 個零件 × 2 級細節；零件序＝RiftArmy.PART
	PackedFloat32Array gait(float v, float f) const { PackedFloat32Array o; o.resize(NJ * 3 + 6); float *w = o.ptrw(); gait_(v, f, w, w + NJ * 3); const Gp g = gp(v); w[NJ * 3 + 4] = g.S; w[NJ * 3 + 5] = g.b; return o; }
	// ── 非平面的腳步（R96，研究：絕區零、鳴潮的樓梯與斜坡）：擺腳一離地就先查好落點多高，照落差抬腳；著地腳鎖在原地；骨盆跟著「前後腳的連線」走，不被腳下的小坑彈。隊友與主角的腿共用
	static float tri_(float v, float w, float r, float s) { return v < 1.4f ? w : v < 3.8f ? mixf(w, r, (v - 1.4f) / 2.4f) : mixf(r, s, std::min(1.0f, (v - 3.8f) / 2.8f)); }   // 走、跑、衝的數值依速度內插
	static float kst_(float v, float th) { const float d = std::abs(th) * 57.3f, u = tri_(v, -.0085f, -.0083f, -.0080f), q = tri_(v, -.0090f, .0020f, .0030f), q2 = tri_(v, -.0100f, -.0110f, -.0110f); return std::max(.70f, 1 + (th > 0 ? u * d : d < 10 ? q * d : q * 10 + q2 * (d - 10))); }   // 步幅隨坡度縮放：上坡小步快頻，緩下坡略大，陡下坡收小
	void feet_(Step &F, const Vector3 &p, const Vector3 &vel, float gf, float gv, float mv, bool rv, float sf, Transform3D *T, float dt, bool air, float k, float &pd) {   // T：17 個零件（11、12 大腿，13、14 小腿，15、16 腳掌）；mv：走跑動畫佔多少；air：騰空時只保證腳不插進地裡
		const float LA = .4f * k, LB = .585f * k, MX = .975f * k, sp = Vector2(vel.x, vel.z).length(); const bool rst = time - F.last > .12f || dt <= 0; F.last = time; if (air || sp < .4f) mv = 0;
		const Vector3 dir = sp > .05f ? Vector3(vel.x, 0, vel.z) / sp : Vector3(0, 0, 1); const float S = stride(gv) * kst_(gv, sf), ks = mixf(1, kst_(gv, sf), mv), b = tri_(gv, .70f, .38f, .38f), up = std::max(0.0f, std::sin(sf)), dn = std::max(0.0f, -std::sin(sf)), tsw = (1 - b) * S / std::max(sp, .5f); if (rst) { F.f[0].c = F.f[1].c = -1; F.f[0].x = F.f[0].z = F.f[1].x = F.f[1].z = 0; }
		Vector3 tg[2], fn[2]; float cw[2], need = 0;
		for (int s = 0; s < 2; s++) { Foot &f = F.f[s]; Vector3 A = T[15 + s].origin; const Vector3 H0 = T[11 + s].origin; const float hf = std::max(.100f, A.y - p.y);
			if (ks != 1) { const float al = (A.x - H0.x) * dir.x + (A.z - H0.z) * dir.z; A.x += dir.x * al * (ks - 1); A.z += dir.z * al * (ks - 1); }
			if (air) { tg[s] = Vector3(A.x, std::max(A.y, ground(A.x, A.z) + .1f), A.z); fn[s] = normal(A.x, A.z); cw[s] = 1 - sm(.12f, .35f, A.y - ground(A.x, A.z)); f.c = -1; f.x = f.z = 0; continue; }
			float ph = gf + (s ? .5f : 0); ph -= std::floor(ph); const bool con = mv > .35f && ph < b; float u = ph < b ? 0 : (ph - b) / (1 - b); if (rv) u = 1 - u;
			if (con) { if (f.c != 1) { f.c = 1; f.lk = Vector3(A.x + f.x, 0, A.z + f.z); } f.x = f.lk.x - A.x; f.z = f.lk.z - A.z; const float l = std::sqrt(f.x * f.x + f.z * f.z), lim = tri_(gv, .20f, .24f, .26f); if (l > lim) { f.x *= lim / l; f.z *= lim / l; f.lk = Vector3(A.x + f.x, 0, A.z + f.z); } }
			else { const float e = std::exp(-dt * 16); f.x *= e; f.z *= e; if (f.c != 0) { f.c = 0; f.h0 = ground(A.x + f.x, A.z + f.z); f.n0 = normal(A.x + f.x, A.z + f.z); f.h1 = f.h0; }
				if (mv > 0 && (u < .72f || rst)) { const float tl = (1 - u) * tsw, fr = tri_(gv, .42f, .27f, .40f) * ks * k, sd = (s ? -.10f : .10f) * k * (rv ? -1 : 1); const Vector3 L(p.x + dir.x * (sp * tl + fr) + dir.z * sd, 0, p.z + dir.z * (sp * tl + fr) - dir.x * sd); const float g1 = ground(L.x, L.z), q = u < .08f ? 1.0f : std::min(1.0f, dt * 22); f.h1 += (g1 - f.h1) * q; f.n1 = normal(L.x, L.z); } }
			A.x += f.x; A.z += f.z; const float gA = ground(A.x, A.z); const Vector3 nA = normal(A.x, A.z); const float cs = 1 - sm(.16f, .40f, hf); float ys = gA + hf + .105f * k * (1 / nA.y - 1) * cs, ym = ys; Vector3 nm = nA; float cm = 1;
			if (mv > 0 && f.c == 0) { const float rise = f.h1 - f.h0, w_ = std::min(1.0f, std::abs(rise) / .22f), e0 = sm(0, 1, u), e1 = rise > 0 ? sm(0, .55f, u) : sm(.34f, 1, u), sn = std::sin(3.14159265f * u), s2 = sn * sn; const float base = mixf(f.h0, f.h1, mixf(e0, e1, w_));
				ym = base + hf + up * tri_(gv, .25f, .18f, .10f) * s2; ym = std::max(ym, gA + .105f * k + tri_(gv, .05f, .07f, .09f) * s2); const float ld = tri_(gv, .133f, .083f, .067f) / std::max(tsw, .1f), c1 = sm(1 - std::min(.6f, ld * 1.6f), 1, u), c0 = 1 - sm(0, .22f, u); nm = c1 > 0 ? f.n1 : f.n0; cm = std::max(c0, c1); }
			else if (mv > 0) ym = gA + std::min(hf, .30f) + .105f * k * (1 / nA.y - 1);
			tg[s] = Vector3(A.x, mixf(ys, ym, mv), A.z); fn[s] = nA.lerp(nm, mv).normalized(); cw[s] = mixf(.3f + .7f * cs, cm, mv); const Vector3 d = tg[s] - H0; const float v = d.y + std::sqrt(std::max(.01f, MX * MX - d.x * d.x - d.z * d.z)); const float wn = mixf(sm(.0f, .6f, cs), f.c == 1 ? sm(0, .12f, ph / b) * (1 - sm(.55f, .92f, ph / b)) : 0.0f, mv); need += std::min(0.0f, v - need) * wn; }   // 只有承重的腳能拉低骨盆；腳跟要離地時就放掉，不讓骨盆忽上忽下
		if (air) { pd = 0; F.Y = p.y; F.Yv = 0; F.ex = 0; }
		else { const float d_ = S * .30f, gF = ground(p.x + dir.x * d_, p.z + dir.z * d_), gB = ground(p.x - dir.x * d_, p.z - dir.z * d_), g0 = ground(p.x, p.z), ref = mixf(p.y, p.y - g0 + (gF + gB + g0) / 3, mv), vr = mv * (gF - gB) / (2 * d_) * sp; const Vector3 nr = normal(p.x, p.z); const float gr = std::sqrt(std::max(0.0f, 1 / (nr.y * nr.y) - 1));
			float cr = -.15f * sm(.15f, .85f, gr) * (1 - mv); float ps = gf * 2; ps -= std::floor(ps); cr += mv * (-.08f * up - .16f * dn + .07f * up * std::sin(6.2831853f * (ps - .30f)) - .11f * dn * std::exp(-std::pow((ps - .22f) / .13f, 2.0f)));   // 上坡蹬直頂起、下坡著地緩衝：不然會像站在手扶梯上
			if (rst || std::abs(F.Y - ref) > .9f) { F.Y = ref; F.Yv = vr; F.ex = std::min(0.0f, need); } const float w = mixf(18, tri_(gv, 9, 12, 14), mv); const int N = dt > .03f ? 4 : 1; const float h = dt / N; for (int i = 0; i < N; i++) { F.Yv += (w * w * (ref - F.Y) + 2 * w * (vr - F.Yv)) * h; F.Y += F.Yv * h; }
			float o = F.Y - p.y + cr; const float lack = std::min(0.0f, need - o); F.ex = rst ? lack : F.ex + (lack - F.ex) * std::min(1.0f, dt * mixf(16, 10, mv)); pd = std::max(-.60f, std::min(.35f, o + F.ex)); }
		for (int q = 0; q < 17; q++) T[q].origin.y += pd;
		for (int s = 0; s < 2; s++) {
			const Vector3 H_ = T[11 + s].origin; Vector3 d = tg[s] - H_; const float L_ = std::min(LA + LB - .003f, std::max(.3f, d.length())); const Vector3 u = d.normalized(); Vector3 ax = T[11 + s].basis.get_column(0); ax = (ax - u * ax.dot(u)).normalized(); const Vector3 y = -u, z = ax.cross(y);
			const float kn = 3.14159265f - std::acos(std::min(1.0f, std::max(-1.0f, (LA * LA + LB * LB - L_ * L_) / (2 * LA * LB)))), ha = std::acos(std::min(1.0f, std::max(-1.0f, (LA * LA + L_ * L_ - LB * LB) / (2 * LA * L_)))); const Basis th = Basis(ax, y, z) * Basis(Vector3(1, 0, 0), -ha), sh = th * Basis(Vector3(1, 0, 0), kn);
			Basis ft = T[15 + s].basis; const Vector3 c = Vector3(0, 1, 0).cross(fn[s]); const float cl = c.length(); if (cl > 1e-3f) ft = Basis(c / cl, std::asin(std::min(1.0f, cl)) * cw[s]) * ft;
			const Vector3 kk(k, k, k); T[11 + s].basis = Basis(th).scaled(kk); T[13 + s] = Transform3D(Basis(sh).scaled(kk), H_ + th.xform(Vector3(0, -LA, 0))); T[15 + s] = Transform3D(ft, T[13 + s].origin + sh.xform(Vector3(0, -LB, 0))); } }
	Step me_; Array legs(Array L, Vector3 p, Vector3 v, float gf, float gv, float mv, float dt, bool air) {   // 主角的腿：L＝[左右大腿, 左右小腿, 左右腳掌] 的世界矩陣，回傳解好的，最後一格是骨盆位移
		Transform3D T[17]; for (int i = 0; i < 6; i++) T[11 + i] = L[i]; const Vector3 n = normal(p.x, p.z); const float sp = std::max(.3f, Vector2(v.x, v.z).length()); float pd = 0; mt_ += dt; const float keep = time; time = mt_; feet_(me_, p, v, gf, gv, mv, false, std::atan(-(n.x * v.x + n.z * v.z) / (n.y * sp)), T, dt, air, 1, pd); time = keep; Array o; for (int i = 0; i < 6; i++) o.push_back(T[11 + i]); o.push_back(pd); return o; }
	float mt_ = 0;
	// 腳底接觸陰影（R42）：背光處沒有日影，靠這個看出有踩到地。每塊 16 個數：貼坡的方片＋濃度
	std::vector<float> SHD;
	void blob_(const Vector3 &p, float h, float r, float k) { const float g = ground(p.x, p.z), u = std::max(0.0f, p.y - g - h); k *= 1 - sm(.02f, .55f, u); if (k < .03f) return; r *= 1 + u; const Vector3 n = normal(p.x, p.z), x = n.cross(Vector3(0, 0, 1)).normalized(), z = x.cross(n); const float m[16] = { x.x * r, n.x, z.x * r, p.x + n.x * .03f, x.y * r, n.y, z.y * r, g + n.y * .03f, x.z * r, n.z, z.z * r, p.z + n.z * .03f, k, 0, 0, 0 }; SHD.insert(SHD.end(), m, m + 16); }
	PackedFloat32Array blobs(const PackedVector3Array &f) { SHD.clear(); for (int i = 0; i < f.size(); i++) blob_(f[i], i % 3 == 2 ? 1.1f : .105f, i % 3 == 2 ? .95f : .36f, i % 3 == 2 ? .40f : .75f); PackedFloat32Array o; o.resize(SHD.size()); std::copy(SHD.begin(), SHD.end(), o.ptrw()); return o; }
	PackedByteArray BT[8]; int bp_ = 0;   // 隊友骨架貼圖（R51）：上半張、下半張輪流寫，動態向量要用到上一幀
	Array army_draw(Vector3 cam, const PackedFloat32Array &pl, int cap, float lod) {
		static const Vector3 RS[17] = { Vector3(0, 1.12f, 0), Vector3(0, .08f, 0), Vector3(0, .43f, 0), Vector3(.165f, .37f, -.02f), Vector3(-.165f, .37f, -.02f), Vector3(.215f, .32f, 0), Vector3(-.215f, .32f, 0), Vector3(0, -.3f, 0), Vector3(0, -.3f, 0), Vector3(0, -.225f, 0), Vector3(0, -.225f, 0), Vector3(.12f, -.03f, 0), Vector3(-.12f, -.03f, 0), Vector3(0, -.4f, 0), Vector3(0, -.4f, 0), Vector3(0, -.585f, 0), Vector3(0, -.585f, 0) };
		static const int PR[17] = { -1, 0, 1, 1, 1, 1, 1, 5, 6, 7, 8, 0, 0, 11, 12, 13, 14 }, PJ[17] = { 0, 1, 2, 18, 18, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14 };
		static const int CP[4] = { 0, 40, 40, 64 }; static const float SK[4] = { 1, 1.16f, 1.03f, 1.06f }; float *w[8]; int n[8] = { 0 }; bp_ ^= 1; for (int g = 0; g < 8; g++) { const int c_ = g < 2 ? cap : CP[g / 2]; if (BT[g].size() != c_ * 2 * 68 * 16) { BT[g].resize(c_ * 2 * 68 * 16); std::memset(BT[g].ptrw(), 0, BT[g].size()); } w[g] = (float *)BT[g].ptrw() + bp_ * c_ * 68 * 4; } const int np = pl.size() / 4; if (PT.empty()) return Array(); SHD.clear(); float con[4]; Vector3 J[NJ];
		for (auto &a : A) { if (ncut > 1 && a.p.distance_to(cam - Vector3(0, 1, 0)) < 2.6f) continue; bool out = false; for (int k = 0; k < np && !out; k++) out = pl[k * 4] * a.p.x + pl[k * 4 + 1] * (a.p.y + 1) + pl[k * 4 + 2] * a.p.z - pl[k * 4 + 3] > 2.4f; if (out) continue; if (behind(cam, a.p, 2.6f)) continue; const int ld_ = a.p.distance_to(cam) > lod; int g = a.sk * 2 + ld_; if (a.sk && n[g] >= CP[a.sk]) g = ld_; const int sk = g / 2; if (n[g] >= (sk ? CP[sk] : cap)) continue; const float sc = SK[sk];
			const float k = 1 - std::pow(1 - a.bl, 3.0f), wk = std::min(1.0f, a.wk); Quaternion Q[19], Lq[15]; for (int q = 0; q < NJ; q++) { const float *x = &PT[(a.pa * NJ + q) * 3], *y = &PT[(a.pc * NJ + q) * 3]; J[q] = pj(a, q, k); Q[q] = q < 15 || q == 18 ? sl(eq(Vector3(x[0], x[1], x[2])), eq(Vector3(y[0], y[1], y[2])), k) : Quaternion(); }
			const float id = (a.pc == 0 ? k : 0) + (a.pa == 0 ? 1 - k : 0); if (id > .01f && !AC.empty() && IDLE >= 0) { float r[4]; const float n_ = MC[IDLE].n - 2.0f; if (ms_(IDLE, std::fmod(time * 30 + a.ph * 97, n_), Lq, r)) { for (int q = 0; q < 15; q++) Q[q] = sl(Q[q], Lq[q], id * (q < 3 ? .85f : .6f)); J[15].y = mixf(J[15].y, r[0], id * .6f); } }   // 待機：真人的重心轉移
			if (wk > .01f) { Vector3 dr; loco_(a.gv, a.gf, Lq, dr, con); const bool gun = a.pc == 1 || a.pa == 1; const float gw = gun ? (a.pc == 1 ? k : 1 - k) : 0; for (int q = 0; q < 15; q++) { float m = wk; if (q == 4 || q == 6 || q == 8) m *= 1 - gw; if (q >= 1 && q <= 8 && (a.pc == 18 || a.pa == 18)) m *= 1 - (a.pc == 18 ? k : 1 - k) * .95f; Q[q] = sl(Q[q], Lq[q], m); } J[15] = J[15].lerp(dr, wk); J[16] = J[16] * (1 - wk); J[17] = J[17] * (1 - wk); }
			{   // 跑姿混搭（R43，使用者的圖）：三成五的人衝刺時壓低上半身、手肘外張大擺；兩成五半壓低；其餘是原本的真人跑姿
				const float st = a.id % 20 < 7 ? 1.0f : a.id % 20 < 12 ? .5f : 0.0f, hw = st * wk * sm(5.2f, 8.2f, a.gv) * (a.s == 0 || a.s == 1 ? 1 : 0) * (a.rv ? 0 : 1) * (1 - std::min(1.0f, std::abs(a.ly) * 1.4f));
				if (hw > .01f) { const float D_ = .01745329f * hw; const Vector3 X(1, 0, 0), Z(0, 0, 1); Q[0] = Q[0] * Quaternion(X, 9 * D_); Q[9] = Quaternion(X, -9 * D_) * Q[9]; Q[10] = Quaternion(X, -9 * D_) * Q[10]; Q[1] = Q[1] * Quaternion(X, 31 * D_); Q[2] = Q[2] * Quaternion(X, -33 * D_);
					for (int s_ = 0; s_ < 2; s_++) { const float sd = s_ ? -1.0f : 1.0f; const Vector3 e = Basis(Q[3 + s_]).get_euler(); if (!(s_ && a.pc == 1)) { Q[3 + s_] = Quaternion(Z, sd * 20 * D_) * Q[3 + s_] * Quaternion(X, (e.x * .35f) * hw - 14 * D_); Q[5 + s_] = Q[5 + s_] * Quaternion(X, -14 * D_); } } J[15].y -= .035f * hw; } }
			if (a.s == 8) { const Act &c = AC[a.ac]; float r[4]; ms_(c.c, std::min(a.af, c.b), Lq, r); const float w_ = std::min(1.0f, std::min((a.af - c.a) / (30 * a.ar) / c.bi, std::max(0.0f, (c.b - a.af) / (30 * a.ar) / c.bo))), m = sm(0, 1, w_); for (int q = 0; q < 15; q++) Q[q] = sl(Q[q], Lq[q], m); J[15] = J[15].lerp(Vector3(0, r[0] + c.yo, 0), m); J[16] = J[16] * (1 - m); J[17] = J[17] * (1 - m); }
			if (a.s == 9 && a.ac >= 0) { const Mv &mv_ = MV[a.ac]; float r[4]; ms_(mv_.c, a.af * 30, Lq, r); const float m = std::min(1.0f, a.af / .07f); for (int q = 0; q < 15; q++) Q[q] = sl(Q[q], Lq[q], m); J[15] = J[15].lerp(Vector3(r[1], r[0], r[2]), m); J[16] = J[16] * (1 - m); J[17] = J[17] * (1 - m); }
			{   // 慣性彈簧（R49）：下半身先停、上半身往前甩再彈回來；轉身時頭先轉、軀幹跟上
				const float dd = std::min(.05f, std::max(0.0f, time - a.ld)); const Vector3 ac = (a.v - a.iv0) / std::max(dd, .004f); if (dd > 0) { a.iv0 = a.v; const Vector3 f(std::max(-60.0f, std::min(60.0f, ac.x)), 0, std::max(-60.0f, std::min(60.0f, ac.z))); a.iv += (f * -.10f - a.iw * 95.0f - a.iv * 7.0f) * dd; a.iw += a.iv * dd; }
				const float ok = a.s == 4 || a.s == 3 || a.s == 9 || a.s == 10 || a.s == 5 ? 0.0f : a.s == 8 ? .5f : 1.0f, cy = std::cos(a.yaw), sy = std::sin(a.yaw), fz = (a.iw.x * sy + a.iw.z * cy) * ok * 9, fx = (a.iw.x * cy - a.iw.z * sy) * ok * 9; const float P_ = std::max(-.34f, std::min(.42f, fz)), R_ = std::max(-.30f, std::min(.30f, fx)); const Vector3 X(1, 0, 0), Z(0, 0, 1), Y(0, 1, 0);
				Q[1] = Q[1] * Quaternion(X, P_) * Quaternion(Z, -R_); Q[2] = Q[2] * Quaternion(X, -P_ * .55f) * Quaternion(Z, R_ * .5f); for (int s_ = 0; s_ < 2; s_++) if (!(s_ && a.pc == 1)) { Q[3 + s_] = Quaternion(X, -P_ * 1.1f) * Q[3 + s_]; Q[5 + s_] = Q[5 + s_] * Quaternion(X, -std::abs(P_) * .7f); }
				const float hy = a.hy * ok * (a.s == 8 ? 0 : 1); if (std::abs(hy) > .01f) { Q[1] = Quaternion(Y, hy * .30f) * Q[1]; Q[2] = Quaternion(Y, hy * .45f) * Q[2]; } }
			// ── 配合地形（R42）：下半身朝移動方向、上半身朝敵人；身體往加速方向與上坡傾；骨盆下沉、兩腳各自踩到坡面、腳掌貼坡
			const bool air = a.s == 5 || a.s == 6 || a.s == 9, sld = a.s == 10; const Vector3 nr = normal(a.p.x, a.p.z); const float ly = (a.s == 0 || a.s == 1) ? a.ly * wk : 0; Basis tl;
			if (ly != 0) { Q[1] = Quaternion(Vector3(0, 1, 0), -ly * .8f) * Q[1]; Q[2] = Quaternion(Vector3(0, 1, 0), -ly * .2f) * Q[2]; }
			Vector3 lean; if (wk > .01f && !air && !sld && a.s < 2) {   // 上坡前傾、下坡收回來、橫坡只微微靠向坡上；骨盆拿四成五、胸拿五成五，頭抵銷七成再看路（R96）
				const float sp_ = Vector2(a.v.x, a.v.z).length(); if (sp_ > .3f) { const float lo = a.id % 20 < 7 && a.gv > 5 ? .5f : 1.0f, fa = std::max(-.52f, std::min(.52f, a.sf)), sa = std::max(-.52f, std::min(.52f, a.ss)), cf = fa > 0 ? tri_(a.gv, .35f, .40f, .45f) * lo : tri_(a.gv, .20f, .38f, .48f); const Vector3 df = Vector3(a.v.x, 0, a.v.z) / sp_, ds(df.z, 0, -df.x); lean = (df * (fa * cf) + ds * (sa * .13f)) * (a.rv ? .5f : 1.0f);
					const float cy = std::cos(a.yaw), sy = std::sin(a.yaw), lz = (lean.x * sy + lean.z * cy) * wk, lx = (lean.x * cy - lean.z * sy) * wk; const Vector3 X(1, 0, 0), Z(0, 0, 1); Q[1] = Quaternion(X, lz * .55f) * Quaternion(Z, -lx * .55f) * Q[1]; Q[2] = Q[2] * Quaternion(X, -lz * .70f + (fa > 0 ? -.05f : .14f) * std::min(1.0f, std::abs(fa) / .35f) * wk) * Quaternion(Z, lx * .7f);
					const float dw = std::min(1.0f, std::max(0.0f, -fa) / .35f) * wk, uw = std::min(1.0f, std::max(0.0f, fa) / .35f) * wk; for (int s_ = 0; s_ < 2; s_++) if (!(s_ && a.pc == 1)) { const float sd = s_ ? -1.0f : 1.0f; Q[3 + s_] = Quaternion(Z, sd * (.17f * dw + (sa * sd < 0 ? .17f * std::min(1.0f, std::abs(sa) / .35f) * wk : 0))) * Q[3 + s_]; Q[5 + s_] = Q[5 + s_] * Quaternion(X, -.17f * uw); } } }
			{ Vector3 tv = a.s == 4 || a.s == 3 || sld ? Vector3(nr.x, 0, nr.z) : air ? Vector3() : (lean * .45f).lerp(Vector3(-nr.x, 0, -nr.z) / nr.y * .30f, 1 - wk) + Vector3(a.ac_.x, 0, a.ac_.z) * (a.s == 8 ? 0.0f : .011f); float an = tv.length(); if (an > 1e-3f) { const Vector3 ax = Vector3(0, 1, 0).cross(tv / an); an = a.s == 4 || a.s == 3 || sld ? std::asin(std::min(1.0f, an)) : std::min(.34f, an); tl = Basis(ax, an); } }
			Transform3D T[17], root(tl * Basis(Vector3(0, 1, 0), a.yaw) * eu(Vector3(J[16].x, J[17].y, J[16].z)) * Basis(Vector3(0, 1, 0), ly), Vector3()); root.origin = a.p + Basis(Vector3(0, 1, 0), a.yaw).xform(J[15]); if (std::abs(J[16].x) + std::abs(J[16].z) > .5f) { const Basis yb(Vector3(0, 1, 0), a.yaw); root.origin += tl.xform(Vector3(0, 1.12f, 0) - (yb * eu(Vector3(J[16].x, J[17].y, J[16].z))).xform(Vector3(0, 1.12f, 0))); }   // 躺、俯衝：繞著腰轉（同 RiftSam），不是繞著腳——以前遺體因此沉在地底下
			for (int q = 0; q < 17; q++) { Quaternion e = Q[PJ[q]]; if (q == 4) { e.y = -e.y; e.z = -e.z; } T[q] = (PR[q] < 0 ? root : T[PR[q]]) * Transform3D(Basis(e), RS[q]); }
			if (sc != 1) for (int q = 0; q < 17; q++) { T[q].origin = a.p + (T[q].origin - a.p) * sc; T[q].basis = T[q].basis.scaled(Vector3(sc, sc, sc)); }
			const float ddt = std::min(.1f, std::max(0.0f, time - a.ld)); a.ld = time; if (a.s != 4 && a.s != 3 && !sld) feet_(a.st, a.p, a.v, a.gf, a.gv, a.s == 0 || a.s == 1 || a.s == 7 ? wk : 0, a.rv, a.sf, T, ddt, air, sc, a.pd); else a.pd = 0;
			if (sk == 3) { a.gd += ((a.s == 7 ? 1.0f : 0.0f) - a.gd) * std::min(1.0f, ddt * (a.s == 7 ? 9 : 3)); const float k_ = sm(0, 1, a.gd); const Quaternion q0 = (T[1].basis.orthonormalized() * eu(Vector3(108 - 12 * std::min(1.0f, a.wk), 0, -14))).get_rotation_quaternion(), q1 = Basis(Vector3(0, 1, 0), a.yaw).get_rotation_quaternion(); T[3].basis = Basis(sl(q0, q1, k_)).scaled(Vector3(sc, sc, sc)); }
			if (ld_ == 0 && a.s != 4 && a.s != 3) { blob_(T[15].origin, .105f, .36f, .75f); blob_(T[16].origin, .105f, .36f, .75f); blob_(T[0].origin, 1.1f, .95f, .40f); }
			for (int q = 0; q < 17; q++) { float *o = w[g] + (n[g] * 17 + q) * 16; const Basis &b = T[q].basis; const Vector3 &p = T[q].origin; const float m[16] = { b.rows[0].x, b.rows[0].y, b.rows[0].z, p.x, b.rows[1].x, b.rows[1].y, b.rows[1].z, p.y, b.rows[2].x, b.rows[2].y, b.rows[2].z, p.z, a.s == 4 ? std::min(1.0f, .3f + a.t * .5f) : .12f, a.ph * .159f, a.s == 1 && a.t < .15f && q == 8 ? 2.0f : sk == 3 && q == 3 && a.s == 7 ? 5 * a.t : 0.0f, 0 }; std::copy(m, m + 16, o); } n[g]++; }
		Array r; for (int g = 0; g < 8; g++) r.push_back(BT[g]); PackedInt32Array c; for (int g = 0; g < 8; g++) c.push_back(n[g]); r.push_back(c); r.push_back(bp_); PackedFloat32Array sh; sh.resize(SHD.size()); std::copy(SHD.begin(), SHD.end(), sh.ptrw()); r.push_back(sh); return r;
	}
	int spawn(int k, Vector3 p, Vector3 v) { Bug b; b.p = p; b.v = v; b.d = v.length_squared() > .1f ? v.normalized() : Vector3(0, 0, 1); b.up = Vector3(0, 1, 0); b.hp = spec(k).hp; b.po = spec(k).poise; b.t = 0; b.cd = rr(.4f, 2.0f); b.ph = rf(); b.age = 0; b.fl = 0; b.id = nid++; b.tg = -1; b.k = k; b.s = 0; b.mv = 0; ix[b.id] = (int)B.size(); B.push_back(b); nxt.push_back(-1); return b.id; }
	// 被打飛的屍體（R40）：撞上岩石、工事先黏住震動再彈開；沿路撞倒別的小蟲
	void fling_(Bug &b, const Spec &q, float gy) {
		if (b.mv == 0 && b.p.y - gy < 6) { const Vector3 s = solid(b.p, q.rad * .5f); Vector3 n(s.x - b.p.x, 0, s.z - b.p.z); if (n.length() > .03f) { n.normalize(); b.mv = 1; b.cd = .26f; const Vector3 w = b.v; b.p = s; b.v = n * rr(3, 6) + Vector3(0, rr(1, 3), 0); E(21, b.k, w.length(), b.p, n); return; } }
		if (b.v.length_squared() < 150) return;
		for (auto &o : B) { if (&o == &b || o.k > 2 || o.s == 9 || o.s == 5 || o.s == 7 || o.s == 6) continue; const float r = q.rad + spec(o.k).rad; if (o.p.distance_squared_to(b.p) > r * r * .8f) continue;
			const Vector3 w = b.v; b.v *= .72f; o.fl = 1; o.hp -= 1.5f; if (o.hp <= 0) die(o, w * .55f + Vector3(0, 3, 0), 0); else { o.v = w * .6f + Vector3(0, 4, 0); o.s = 6; o.t = 0; } return; } }
	// 事件：21 屍體撞牆(品種,速度；方向＝牆面法線) 1 死亡(品種,方式) 2 自爆(編號) 3 咬到玩家(傷害,品種) 4 噴毒(品種) 5 咬到隊友(序號) 6 破防(編號,品種) 7 預備攻擊(品種) 8 落地重擊(品種)
	float DT = 26;
	PackedFloat32Array step(float dt, Vector3 pp, Vector3 pv, bool alive, const PackedVector3Array &al) {
		time += dt; grid(); int melee = 0, spit = 0; for (auto &b : B) if (b.tg == -1 && (b.s == 1 || b.s == 2)) (b.mv ? spit : melee)++;
		{ int nd = 0; for (auto &b : B) nd += b.s == 9; DT = nd > 420 ? 7.0f : nd > 260 ? 12.0f : 26.0f; }   // 屍體留多久：不多就留久一點
		const int mm = (int)(4 * aggr + .5f), ms = (int)(2.5f * aggr + .5f);
		for (int i = 0; i < (int)B.size(); i++) {
			Bug &b = B[i]; const Spec &q = spec(b.k); if (b.nl < 0) b.nl = rr(6, 26); if (b.ld > 0) b.ld -= dt; else if (b.s == 0 && (b.nl -= dt) <= 0) { b.nl = rr(12, 28); b.ld = b.k == 1 ? 0 : rr(3, 6); } const bool fly_ = !b.gr && b.am >= 1 && b.ld <= 0; b.age += dt; b.t += dt; b.cd -= dt; b.fl = std::max(0.0f, b.fl - dt * 5);
			if (b.s == 5) continue; const float gy = ground(b.p.x, b.p.z);
			if (b.s == 7) { if (b.t > 1.3f) b.s = 0; continue; }   // 被隊友鎖定
			if (b.s == 9 && b.cd > 0) { b.p.x += std::sin(b.t * 190) * .025f; b.p.y += std::cos(b.t * 230) * .02f; continue; }
			if (b.s == 9 && b.v.length_squared() > 64 && b.t < 2.5f) fling_(b, q, gy);
			if (b.s == 9) { b.v.y -= 22 * dt; b.p += b.v * dt; const float h = gy + q.len * .16f + b.lf; if (b.p.y < h) { if (b.hh > -5) { b.hh = -9; int c = 0; for (int j = head[key(ci(b.p.x), ci(b.p.z))], m = 0; j >= 0 && m < 40; j = nxt[j], m++) if (j != i && B[j].s == 9 && B[j].hh < -5) { const Vector3 o = B[j].p - b.p; if (o.x * o.x + o.z * o.z < (q.rad + .5f) * (q.rad + .5f)) c++; } b.lf = std::min(c, 4) * q.rad * .42f; } b.p.y += (h - b.p.y) * std::min(1.0f, dt * 12); b.v *= std::exp(-dt * 7); } else b.d = b.d.rotated(Vector3(0, 1, 0), dt * 3); if (b.t > DT - 2.5f) b.p.y -= (b.t - DT + 2.5f) * dt * 2; continue; }   // 屍體疊在屍體上（R53）
			if (b.s == 6) { b.v.y -= 24 * dt; b.p += b.v * dt; if (b.p.y < gy + q.rad * .5f) { b.p.y = gy + q.rad * .5f; b.s = 3; b.t = 0; b.cd = .9f; b.ld = std::max(b.ld, rr(1.0f, 2.4f)); E(8, b.k, 0, b.p, Vector3()); } continue; }
			if (b.s == 4) { b.v *= std::exp(-dt * 5); b.p += b.v * dt; const float h = gy + q.rad * .55f; b.p.y += (h - b.p.y) * std::min(1.0f, dt * 6); if (b.t > 6.5f) { b.s = 0; b.po = q.poise; b.cd = 1; } continue; }
			// 目標：玩家優先；離隊友近得多就打隊友
			if ((i + (int)(time * 4)) % 7 == 0 || b.tg >= al.size()) { float bd = alive ? b.p.distance_to(pp) * (.80f - .14f * aggr) : 1e9f; int bt = -1; for (int a = 0; a < al.size(); a++) { const float d = b.p.distance_to(al[a]) + (a % 3) * 3; if (d < bd) { bd = d; bt = a; } } if (b.s == 0) b.tg = bt; }
			const Vector3 T = b.tg < 0 ? pp + Vector3(0, 1.0f, 0) : al[b.tg] + Vector3(0, 1, 0), tv = b.tg < 0 ? pv : Vector3(); Vector3 to = T - b.p; const float dist = to.length(); const Vector3 flat = Vector3(to.x, 0, to.z); const float fd = std::max(flat.length(), .01f); const Vector3 fn = flat / fd; Vector3 want; float sp = q.spd * SLOW * (!fly_ && b.am >= 1 ? .8f : 1.0f);
			if (b.s == 0) {
				const float w = std::sin(time * .9f + b.ph * 40) * std::min(1.0f, fd / 14); const Vector3 side(-fn.z, 0, fn.x); const float keep = b.k == 3 ? 11 + 7 * b.ph : b.k == 4 ? 6 : 0, ring = b.tg < 0 && melee >= mm && b.k != 1 ? 7 + 6 * b.ph : keep;
				if (fd > ring + 2) want = fn + side * w * .8f; else if (fd < ring - 1.5f) want = -fn * .7f + side * (b.ph > .5f ? 1.0f : -1.0f); else want = side * (b.ph > .5f ? .7f : -.7f); if (fd > 40) sp *= 1.7f;
				if (b.cd <= 0) {
					if (b.k == 1) { if (fd < 30) { b.s = 1; b.t = 0; b.mv = 0; E(7, b.k, b.id, b.p, T); } }
					else if (b.k >= 3 && !b.mute && dist > 8 && dist < 46 && (b.tg >= 0 || spit < ms) && rf() < dt * 1.6f) { b.s = 1; b.t = 0; b.mv = 1; if (b.tg < 0) spit++; E(7, b.k, b.id, b.p, T); }
					else if (dist < (b.k == 4 ? 15 : b.k == 3 ? 17 : b.k == 2 ? 13 : 7) && (b.tg >= 0 || melee < mm) && rf() < dt * (3 + 3 * aggr)) { b.s = 1; b.t = 0; b.mv = 0; if (b.tg < 0) melee++; E(7, b.k, b.id, b.p, T); }
				}
			} else if (b.s == 1) {   // 預備：停住、對準、發光（玩家看得到要躲）
				b.v *= std::exp(-dt * 6); const float wu = b.k == 4 ? .95f : b.k == 3 ? .75f : b.k == 1 ? .55f : .45f; if (b.t > wu) { b.s = 2; b.t = 0; if (b.mv) { E(4, b.k, 0, b.p + b.d * q.len * .42f + Vector3(0, q.len * .05f, 0), T + tv * std::min(1.0f, dist / 34) * .8f); b.s = 3; b.cd = rr(2.2f, 4.2f) / aggr; } else { const float js = b.k == 1 ? 17 : b.k == 4 ? 13 : b.k == 3 ? 14 : 11; const float ft = dist / js; Vector3 a = T + tv * ft * .45f - b.p; b.v = a.normalized() * js; if (!fly_) b.v.y += 5.5f + ft * 6; } }
			} else if (b.s == 2) {
				if (!fly_) b.v.y -= 20 * dt; if (b.k == 1) b.v += (to / std::max(dist, .1f) * 18 - b.v) * std::min(1.0f, dt * 2.2f); b.fl = std::max(b.fl, .35f);
				if (dist < q.reach + (b.tg < 0 ? .5f : 0)) { if (b.k == 1) { die(b, Vector3(), 3); continue; } if (b.tg < 0) E(3, q.dmg, b.k, b.p, b.v); else E(5, b.tg, q.dmg, b.p, b.v); b.s = 3; b.t = 0; b.cd = rr(1.4f, 3.0f) / aggr; b.v = -fn * 5 + Vector3(0, fly_ ? 5 : 3, 0); }
				else if (b.t > (b.k == 1 ? 3.6f : 1.5f) || (b.t > .25f && b.p.y < gy + q.rad * .4f)) { if (b.k == 1) { die(b, Vector3(), 3); continue; } b.s = 3; b.t = 0; b.cd = rr(1.0f, 2.4f) / aggr; if (b.k == 4) E(8, b.k, 1, b.p, Vector3()); }
			} else if (b.s == 3) { want = -fn * .4f; sp *= .5f; if (b.t > .6f) b.s = 0; }
			if (b.s == 0 || b.s == 3) {   // 移動與避讓
				Vector3 sep; int c = 0; const int cx = ci(b.p.x), cz = ci(b.p.z); for (int x = cx - 1; x <= cx + 1; x++) for (int z = cz - 1; z <= cz + 1; z++) for (int j = head[key(x, z)]; j >= 0 && c < 18; j = nxt[j], c++) { if (j == i) continue; if (B[j].s == 9) { c--; continue; } Vector3 o = b.p - B[j].p; const float m = (q.rad + spec(B[j].k).rad) * 1.15f, d2 = o.length_squared(); if (d2 < m * m && d2 > 1e-5f) sep += o / std::sqrt(d2) * (1 - std::sqrt(d2) / m); }
				if (!fly_ && b.k != 1 && b.k < 3) { float up = 0; if (!(b.id & 1)) { const int hk = key(cx, cz); for (int j = head[hk], m_ = 0; j >= 0 && m_ < 18; j = nxt[j], m_++) { if (j == i || B[j].s == 9 || !(B[j].id & 1) || B[j].k > 2) continue; const Vector3 o = b.p - B[j].p; const float d_ = std::sqrt(o.x * o.x + o.z * o.z), R2 = q.rad + spec(B[j].k).rad; up = std::max(up, 1 - d_ / R2); } } b.lf += ((up > .05f ? std::min(1.0f, up * 2.2f) * q.rad * 1.25f : 0) - b.lf) * std::min(1.0f, dt * 7); }
				if (b.cut >= 1 && b.cut <= 3 && b.k < 3) sp *= .62f * (.75f + .25f * std::sin(b.age * 9)); Vector3 vv = want * sp + sep * 9; if (fly_) { const float hv = gy + hov(b, fd) + std::sin(time * 1.6f + b.ph * 30) * (fd < 9 ? .18f : .6f); vv.y = std::max(-9.0f, std::min(7.0f, (hv - b.p.y) * 1.6f)); } const float k = std::min(1.0f, dt * q.acc); b.v.x += (vv.x - b.v.x) * k; b.v.z += (vv.z - b.v.z) * k; if (fly_) b.v.y += (vv.y - b.v.y) * k; else { b.v.y -= 22 * dt; if (b.ld > 0 && !b.gr) b.v.y = std::max(b.v.y, -6.0f); }   // 收翅降落，不是直接摔下來
			}
			if (dt > 1e-5f) { b.ac = b.ac.lerp((b.v - b.pv) / dt, std::min(1.0f, dt * 7)); b.pv = b.v; }   // 慣性（R49）：轉彎往內傾、加速抬頭、煞車低頭
			if (!fly_ || b.p.y < gy + q.rad * 1.3f) { b.gp += dt * Vector2(b.v.x, b.v.z).length() / (q.len * .34f); b.gp -= std::floor(b.gp); }   // 步態相位＝走過的距離，腳才不會打滑
			b.p += b.v * dt; const float lo = ground(b.p.x, b.p.z) + (fly_ ? q.rad * .7f : q.rad * .55f) + b.lf; if (b.p.y < lo) { b.p.y = lo; if (b.v.y < 0) b.v.y = 0; } if (b.s != 2) b.p = solid(b.p, q.rad * .6f);
			Vector3 fd2 = b.s == 1 || (b.s == 0 && fd < 18) ? to : b.v; if (!fly_ && b.s != 2) fd2.y = 0; if (fd2.length_squared() > .3f) { fd2.normalize(); b.d = b.d.lerp(fd2, std::min(1.0f, dt * (b.s == 1 ? 9 : 6))); if (b.d.length_squared() < 1e-3f) b.d = fd2; b.d.normalize(); }
			b.up = b.up.lerp(fly_ || b.p.y > lo + 1 ? Vector3(0, 1, 0) : normal(b.p.x, b.p.z), std::min(1.0f, dt * 6)).normalized(); { Vector3 tl = Vector3(b.ac.x, 0, b.ac.z) * (fly_ ? .030f : .016f); const float l_ = tl.length(); if (l_ > .55f) tl *= .55f / l_; b.up = (b.up + tl * std::min(1.0f, dt * 6)).normalized(); }
		}
		for (int i = (int)B.size() - 1; i >= 0; i--) if (B[i].s == 9 && B[i].t > DT) { ix.erase(B[i].id); if (i + 1 < (int)B.size()) { B[i] = B.back(); ix[B[i].id] = i; } B.pop_back(); }
		grid(); PackedFloat32Array o; o.resize(ev.size()); std::copy(ev.begin(), ev.end(), o.ptrw()); ev.clear(); return o;
	}
	// 回傳 [編號, 距離]；沒打到＝[-1, len]
	PackedFloat32Array ray(Vector3 a, Vector3 d, float len, float r) const { int b = -1; float bt = len; for (auto &q : B) { if (q.s == 9 || q.s == 5) continue; const Vector3 o = q.p + q.up * spec(q.k).rad * .2f - a; const float t = o.dot(d); if (t < 0 || t > bt + 2) continue; const float m = spec(q.k).rad * .95f + r; const float e = (o - d * t).length_squared(); if (e < m * m) { const float tt = std::max(0.0f, t - std::sqrt(m * m - e)); if (tt < bt) { bt = tt; b = q.id; } } } PackedFloat32Array o; o.push_back(b); o.push_back(bt); return o; }
	int hit(int id, float dmg, Vector3 push, float po) {   // 0 沒中、1 命中、2 擊殺、3 破防
		auto it = ix.find(id); if (it == ix.end()) return 0; Bug &b = B[it->second]; if (b.s == 9) return 0; dmg *= b.am; po *= b.am; b.fl = 1; b.hp -= dmg; const Spec &q = spec(b.k); if (b.am < 1 && b.hp <= 0) { b.hp = 1; if (b.s != 4 && b.s != 5) { b.s = 4; b.t = 0; b.po = 0; E(6, b.id, b.k, b.p, Vector3()); return 3; } return 1; } if (dmg > 2.5f && b.cut < 3 && rf() < .5f) { b.cut = (int8_t)std::min(3, b.cut + 1 + (int)(rf() * 2)); E(16, b.id, b.k, b.p, push); } if (b.hp <= 0) { if (b.k >= 3 && b.s != 5 && b.s != 4 && dmg < q.hp * .5f) { b.hp = 1; b.s = 4; b.t = 0; b.po = 0; E(6, b.id, b.k, b.p, Vector3()); return 3; } die(b, push, 0); return 2; }
		if (b.s == 5) return 1; if (b.k < 3) { if (push.length_squared() > 16) { b.v = push; b.s = 6; b.t = 0; } } else if (b.s != 4) { b.po -= po; b.v += push * .15f; if (b.po <= 0) { b.s = 4; b.t = 0; b.v = push * .3f; E(6, b.id, b.k, b.p, Vector3()); return 3; } } return 1;
	}
	// 部位破壞（R49）：part 0 翅膀、1 頭角與毒腺。打壞回 true：翅膀斷了墜地、毒腺破了不能噴毒，都會大減架勢
	bool part(int id, int pt, float dmg) { auto it = ix.find(id); if (it == ix.end()) return false; Bug &b = B[it->second]; if (b.k < 3 || b.s == 9 || b.s == 5) return false; float &h = pt ? b.hh : b.wh; if (h <= 0) return false; h -= dmg * (b.k == 4 ? .4f : 1); if (h > 0) return false; if (pt) { b.mute = true; b.cut = 5; } else { b.gr = true; if (b.cut < 4) b.cut = 4; b.v.y = -6; } b.po -= 7; b.fl = 1; E(24, b.id, pt, b.p, b.d); return true; }
	int blast(Vector3 p, float r, float dmg, float push, float po) { std::vector<int> L_; for (auto &b : B) if (b.s != 9 && b.s != 5 && b.p.distance_to(p) < r + spec(b.k).rad) L_.push_back(b.id); int n = 0; for (int id : L_) { auto it = ix.find(id); if (it == ix.end()) continue; const Vector3 o = B[it->second].p - p; const float k = 1 - .6f * std::min(1.0f, o.length() / r); if (hit(id, dmg * k, (o.normalized() + Vector3(0, .55f, 0)) * push * k, po * k) == 2) n++; } return n; }
	PackedInt32Array near_ids(Vector3 p, float range, int n) const { std::vector<std::pair<float, int>> v; for (auto &b : B) if (b.s != 9) { const float d = b.p.distance_squared_to(p); if (d < range * range) v.push_back({ d, b.id }); } std::sort(v.begin(), v.end()); PackedInt32Array o; for (int i = 0; i < (int)v.size() && i < n; i++) o.push_back(v[i].second); return o; }
	PackedFloat32Array info(int id) const { PackedFloat32Array o; auto it = ix.find(id); if (it == ix.end()) return o; const Bug &b = B[it->second]; const float r[12] = { b.p.x, b.p.y, b.p.z, (float)b.k, (float)b.s, b.hp / spec(b.k).hp, spec(b.k).rad, b.t, b.d.x, b.d.y, b.d.z, std::max(0.0f, b.po / spec(b.k).poise) }; for (float f : r) o.push_back(f); return o; }
	void set_state(int id, int s) { auto it = ix.find(id); if (it == ix.end()) return; Bug &b = B[it->second]; if (s == 9) die(b, Vector3(0, 3, 0), 1); else { b.s = s; b.t = 0; } }
	void place(int id, Vector3 p, Vector3 d) { auto it = ix.find(id); if (it == ix.end()) return; B[it->second].p = p; B[it->second].d = d; }
	// 7 組：近（幼、蝕、真）、中（同）、遠；格式同蟲群的 bug.gdshader
	Array draw(Vector3 cam, const PackedFloat32Array &pl, const PackedInt32Array &caps, Vector2 lod) {
		nocc = 0;
		PackedFloat32Array O[7]; float *w[7]; int n[7] = { 0 }; for (int g = 0; g < 7; g++) { O[g].resize(caps[g] * 16); w[g] = O[g].ptrw(); } const int np = pl.size() / 4; static const int MD[5] = { 0, 0, 1, 2, 2 };
		for (auto &b : B) { if (b.s == 5) continue; const Spec &q = spec(b.k); if (b.p.distance_to(cam) < q.rad + ncut) continue; bool out = false; for (int k = 0; k < np && !out; k++) out = pl[k * 4] * b.p.x + pl[k * 4 + 1] * b.p.y + pl[k * 4 + 2] * b.p.z - pl[k * 4 + 3] > q.len; if (out) continue; if (behind(cam, b.p, q.len)) continue; const float d = b.p.distance_to(cam) * 4.0f / q.len; int g = d < lod.x ? MD[b.k] : d < lod.y ? 3 + MD[b.k] : 6; if (g < 3 && n[g] >= caps[g]) g += 3; if (g < 6 && n[g] >= caps[g]) g = 6; if (n[g] >= caps[g]) continue;
			Vector3 Z = b.d, U = b.up; if (b.s == 9) U = Vector3(std::sin(b.ph * 40) * .5f, -1, std::cos(b.ph * 30) * .4f).normalized(); else if (b.s == 4) { Z = (Z + Vector3(0, -.45f + .06f * std::sin(b.t * 9), 0)).normalized(); U = (U + Vector3(std::sin(b.t * 5) * .15f, 0, 0)).normalized(); } else if (b.s == 6) U = U.rotated(Vector3(1, 0, 0), b.t * 9); else if (b.s == 1) Z = (Z + Vector3(0, b.mv ? .1f : .32f, 0)).normalized(); else { const float pz = std::max(-.38f, std::min(.30f, b.ac.dot(b.d) * .016f)); Z = (Z + U * pz).normalized(); }
			Vector3 X = U.cross(Z); if (X.length_squared() < 1e-4f) X = Vector3(1, 0, 0); X.normalize(); const Vector3 Y = Z.cross(X); const float s = q.len * (.94f + .12f * b.ph), air_ = !b.gr && b.am >= 1 && b.ld <= 0 && b.s != 9 && b.s != 4 && b.s != 6 ? .25f : 0, bob = air_ == 0 && b.s == 0 ? std::abs(std::sin(b.age * 11 + b.ph * 9)) * .10f * q.rad : 0; float *o = w[g] + n[g]++ * 16; const float st = b.s == 9 ? 9.0f : b.s == 1 || b.s == 2 ? 1.0f : b.s == 4 ? 4.0f : 0.0f; const float m[16] = { X.x * s, Y.x * s, Z.x * s, b.p.x, X.y * s, Y.y * s, Z.y * s, b.p.y + bob, X.z * s, Y.z * s, Z.z * s, b.p.z, std::floor(b.ph * 60) + b.gp * .995f, b.k + b.cut * .1f, b.fl * .16f, st + air_ }; std::copy(m, m + 16, o); }
		Array r; PackedInt32Array c; for (int g = 0; g < 7; g++) { c.push_back(n[g]); r.push_back(O[g]); } r.push_back(c); return r;
	}
};
}
