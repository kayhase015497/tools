// swarm.hpp — 蟲群（Build 100，S1）。數千隻蟲的行為、避讓、命中、繁殖、艦艇快砲都在這裡一次算完；battle.gd 只處理回報的事件。
// 只用標準函式庫與 Vector3，網頁版 legacy/sw-swarm.js 是同一套規則的移植，改規則時兩邊一起改。
#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <unordered_map>
#include <vector>
#include <godot_cpp/variant/vector3.hpp>
#include <godot_cpp/variant/basis.hpp>
using godot::Vector3; using godot::Basis;

struct Swarm {
	// 品種：0 幼蟄蟲、1 次蟄蟲（自爆）、2 蝕蟄蟲（只衝撞）、3 真蟄蟲、4 真蟄蟲（完整，精英）
	struct Spec { float rad, spd, acc, range, dmg, cd, len; int hp; };
	static const Spec &spec(int k) {
		static const Spec S[5] = {
			{ 6.0f, 118.0f, 2.2f, 150.0f, 5.0f, 2.6f, 9.0f, 1 },
			{ 6.0f, 135.0f, 1.9f, 0.0f, 260.0f, 0.0f, 9.0f, 1 },
			{ 7.0f, 128.0f, 2.0f, 0.0f, 14.0f, 0.0f, 10.0f, 1 },
			{ 10.0f, 105.0f, 1.8f, 260.0f, 12.0f, 3.2f, 16.0f, 1 },
			{ 17.0f, 100.0f, 1.6f, 340.0f, 34.0f, 2.6f, 27.0f, 10 } };
		return S[k];
	}
	struct Ship { Vector3 p, v, ext; Basis b; float rad; int side, kind, id, slot; bool big, dead, pl; int guns; };
	struct Bug { Vector3 p, v, off; float age, ph, cd, st, fl; int id, tgt; int8_t k, s, hp; uint8_t pl; int nb = -1; };   // s：0 接近、1 俯衝、2 脫離、3 潰散、4 盤旋（繞著空間站與艦隊飛，鋪滿畫面）
	struct Gun { Vector3 kd, kp; float n, range, bs, w; };
	struct Turret { int ship, i; float cd, t, burst; int bug; Vector3 dir, w; float seek = 0; };
	struct Ev { int t; float a, b; Vector3 p, q; };   // 1 艦受傷(序號,傷害,位置) 2 自爆(品種,傷害) 3 噴射(品種) 4 新生 5 被擊殺(品種,是否玩家) 6 曳光(粗細,延遲) 7 撞擊
	static constexpr int H = 1 << 14; static constexpr float C = 60.0f;
	static constexpr int ID0 = 5000000;

	std::vector<Bug> B; std::vector<int> head, nxt; std::unordered_map<int, int> ix, sid; std::vector<Ship> S; std::vector<int> big, small_; std::vector<Ev> ev;
	std::vector<Vector3> kext; std::vector<Gun> kgun; std::vector<Turret> T; std::unordered_map<int, int> tship;
	int why[5] = { 0, 0, 0, 0, 0 }, cause = 0; double dealt = 0;   // 擊殺來源統計：0 砲彈 1 飛彈 2 光束 3 快砲 4 連鎖與自爆（平衡用）
	float hss_k = 0.05f, gun_k = 0.28f, kami_hss = 30.0f;   // kami_hss：次蟄蟲撞空間站的傷害（之後還要乘對站倍率；build 104 前誤用 260，十幾隻就炸毀空間站）
	Vector3 home; bool roam = false;   // 沒有目標時繞著 home 盤旋（標題畫面）
	float swirl = 0.5f;   // 攻擊完改去盤旋的機率；剛分裂出來的一律先盤旋
	int soft = 1 << 30; std::vector<int> dbl; size_t dbl_i = 0, dbl_n = 1;   // soft：自然分裂到這個數量就暫停（翻倍與增援可以超過，直到 cap）；dbl：王蟲繁殖，待複製的編號
	int next_id = ID0, cap = 5000, n_kind[5] = { 0, 0, 0, 0, 0 }, kills = 0, tick = 0, chase = 0, kami = 0; float time = 0, dmg_k = 1.0f, breed = 120.0f, grow = 120.0f; bool breeding = true, broken = false;
	uint32_t r_ = 88172645u;
	uint32_t ru() { r_ ^= r_ << 13; r_ ^= r_ >> 17; r_ ^= r_ << 5; return r_; }
	float rf() { return (ru() & 0xffffff) / 16777216.0f; } float rr(float a, float b) { return a + (b - a) * rf(); }
	Vector3 rd() { const float u = rr(-1, 1), a = rf() * 6.2831853f, c = std::sqrt(1.0f - u * u); return Vector3(c * std::cos(a), u, c * std::sin(a)); }

	static uint32_t key(int x, int y, int z) { return ((uint32_t)(x * 73856093) ^ (uint32_t)(y * 19349663) ^ (uint32_t)(z * 83492791)) & (H - 1); }
	static int ci(float v) { return (int)std::floor(v / C); }
	void grid() {
		head.assign(H, -1); nxt.resize(B.size());
		for (int i = 0; i < (int)B.size(); i++) { const uint32_t k = key(ci(B[i].p.x), ci(B[i].p.y), ci(B[i].p.z)); nxt[i] = head[k]; head[k] = i; }
	}
	// 走訪包圍盒碰到的格子（同一格可能因雜湊相撞重複出現別處的蟲，由呼叫端用距離過濾）
	template <class Fn> void box(const Vector3 &lo, const Vector3 &hi, Fn f) {
		const int x0 = ci(lo.x), x1 = ci(hi.x), y0 = ci(lo.y), y1 = ci(hi.y), z0 = ci(lo.z), z1 = ci(hi.z); if ((int64_t)(x1 - x0 + 1) * (y1 - y0 + 1) * (z1 - z0 + 1) > 4000) { for (int i = 0; i < (int)B.size(); i++) f(i); return; }
		uint32_t seen[8]; int ns = 0;
		for (int x = x0; x <= x1; x++) for (int y = y0; y <= y1; y++) for (int z = z0; z <= z1; z++) {
			const uint32_t k = key(x, y, z); bool dup = false; for (int q = 0; q < ns; q++) dup |= seen[q] == k; if (dup) continue; if (ns < 8) seen[ns++] = k;
			for (int i = head[k]; i >= 0; i = nxt[i]) { const Vector3 &p = B[i].p; if (ci(p.x) == x && ci(p.y) == y && ci(p.z) == z) f(i); }
		}
	}
	int add(int k, const Vector3 &p, const Vector3 &v) {
		if ((int)B.size() >= cap) return -1; Bug b; b.p = p; b.v = v; b.off = rd(); b.age = rf() * (k == 3 || k == 4 ? breed * 0.7f : grow * 0.3f); b.ph = rf(); b.cd = rf() * 3.0f; b.st = 0; b.fl = 0; b.id = next_id++; b.tgt = -1; b.k = k; b.s = 0; b.hp = spec(k).hp; b.pl = 0;
		ix[b.id] = (int)B.size(); B.push_back(b); n_kind[k]++; if (!head.empty()) nxt.push_back(-1); return b.id;
	}
	std::vector<int> gone;   // 這一步死掉的（最後一起移除，索引才不會亂）
	void kill(int i, bool mine, bool quiet = false) { Bug &b = B[i]; if (b.hp <= 0) return; b.hp = 0; gone.push_back(i); n_kind[b.k]--; kills++; why[cause]++; if (!quiet) ev.push_back({ 5, (float)b.k, mine ? 1.0f : 0.0f, b.p, b.v }); if (b.k == 1) boom(i); }
	bool hit(int i, int dmg, bool mine) { Bug &b = B[i]; if (b.hp <= 0) return false; if (b.hp > dmg) { b.hp -= dmg; b.fl = 1.0f; return true; } kill(i, mine); return true; }
	void boom(int i) {   // 次蟄蟲爆炸：波及旁邊的蟲（連鎖）與附近的艦
		const Vector3 p = B[i].p; ev.push_back({ 2, 1.0f, 0.0f, p, Vector3() }); std::vector<int> L; const Vector3 e(38, 38, 38); box(p - e, p + e, [&](int j) { if (B[j].hp > 0 && B[j].p.distance_squared_to(p) < 38.0f * 38.0f) L.push_back(j); });
		for (int j : L) if (j < (int)B.size()) hit(j, 4, false);
	}
	void sweep() {
		if (gone.empty()) return; std::sort(gone.begin(), gone.end(), std::greater<int>());
		for (int i : gone) { ix.erase(B[i].id); if (i + 1 < (int)B.size()) { B[i] = B.back(); ix[B[i].id] = i; } B.pop_back(); }
		gone.clear(); grid();
	}
	int blast(const Vector3 &p, float r, bool mine) { int n = 0; cause = 1; std::vector<int> L; const Vector3 e(r, r, r); box(p - e, p + e, [&](int i) { if (B[i].hp > 0 && B[i].p.distance_to(p) < r + spec(B[i].k).rad) L.push_back(i); }); for (int i : L) if (hit(i, 5, mine)) n++; cause = 0; sweep(); return n; }
	// 光束：沿線段由近到遠打穿，最多 lim 隻
	int ray(const Vector3 &a, const Vector3 &d, float len, float w, int lim, bool mine) {
		cause = 2; std::vector<std::pair<float, int>> L; for (int i = 0; i < (int)B.size(); i++) { if (B[i].hp <= 0) continue; const Vector3 q = B[i].p - a; const float t = q.dot(d); if (t < 0 || t > len) continue; const float r = w + spec(B[i].k).rad; if ((q - d * t).length_squared() < r * r) L.push_back({ t, i }); }
		std::sort(L.begin(), L.end()); int n = 0; for (auto &q : L) { if (n >= lim) break; if (hit(q.second, 5, mine)) n++; } cause = 0; sweep(); return n;
	}
	// 砲彈：回傳命中的索引（−1＝沒有）與位置參數
	int seg(const Vector3 &a, const Vector3 &d, float l2, float &bt) {
		int best = -1; const Vector3 b = a + d, e(18, 18, 18), lo(std::min(a.x, b.x), std::min(a.y, b.y), std::min(a.z, b.z)), hi(std::max(a.x, b.x), std::max(a.y, b.y), std::max(a.z, b.z));
		box(lo - e, hi + e, [&](int i) { if (B[i].hp <= 0) return; const float t = std::min(std::max((B[i].p - a).dot(d) / l2, 0.0f), 1.0f), r = spec(B[i].k).rad * 1.25f + 1.0f; if (t < bt && (a + d * t - B[i].p).length_squared() < r * r) { bt = t; best = i; } }); return best;
	}
	int nearest(const Vector3 &p, float range, int skip_k = -1) { int b = -1; float bd = range * range; for (int i = 0; i < (int)B.size(); i++) if (B[i].hp > 0 && B[i].k != skip_k) { const float d = B[i].p.distance_squared_to(p); if (d < bd) { bd = d; b = i; } } return b; }
	int dense(const Vector3 &p, float range) {   // 射程內挑一隻周圍最擠的
		int b = -1, bn = -1; for (int t = 0; t < 40 && !B.empty(); t++) { const int i = ru() % B.size(); if (B[i].hp <= 0 || B[i].p.distance_to(p) > range) continue; int n = 0; for (int q = head[key(ci(B[i].p.x), ci(B[i].p.y), ci(B[i].p.z))]; q >= 0; q = nxt[q]) n++; if (n > bn) { bn = n; b = i; } if (t > 14 && b >= 0) break; } return b;
	}

	void retarget(Bug &b) {
		if (S.empty()) { b.tgt = -1; return; }
		if (b.k == 1) {   // 次蟄蟲：多數撞大艦，同時最多 3 隻追玩家
			if (pl_ >= 0 && kami < 3 && B.size() > 0 && rf() < 0.04f && S[pl_].p.distance_to(b.p) < 3500.0f) { b.tgt = S[pl_].id; b.pl = 1; kami++; return; }
		} else if (pl_ >= 0 && chase < 16 && S[pl_].p.distance_to(b.p) < 1300.0f && rf() < 0.3f) { b.tgt = S[pl_].id; b.pl = 1; chase++; return; }
		b.pl = 0; if (hss_ >= 0 && rf() < hss_k) { b.tgt = S[hss_].id; b.off = rd(); return; }   // 固定有一部分直撲空間站：清得慢就會失守
		float bd = 1e18f; int best = -1; const std::vector<int> &L = (b.k != 1 && !small_.empty() && rf() < 0.18f) || big.empty() ? small_ : big;
		for (int t = 0; t < 7 && !L.empty(); t++) { const Ship &s = S[L[ru() % L.size()]]; const float d = s.p.distance_to(b.p) - s.rad * 0.8f; if (d < bd) { bd = d; best = s.id; } }
		b.tgt = best; b.off = rd();
	}
	int pl_ = -1, hss_ = -1;
	void begin_ships() { S.clear(); big.clear(); small_.clear(); sid.clear(); pl_ = hss_ = -1; }
	void add_ship(const Ship &s) { const int i = (int)S.size(); S.push_back(s); sid[s.id] = i; if (s.side == 0 && !s.dead) { if (s.kind == 4) hss_ = i; if (s.pl) pl_ = i; else (s.big ? big : small_).push_back(i); } }

	void step(float dt, const Vector3 &cam) {
		time += dt; tick++; cause = 4; if (head.empty() || (int)nxt.size() != (int)B.size()) grid();
		if (tick % 3 == 0) grid();
		chase = kami = 0; for (auto &b : B) if (b.pl) (b.k == 1 ? kami : chase)++;
		std::unordered_map<int, std::pair<float, Vector3>> hurt; std::vector<std::pair<int, Vector3>> born; const int N = (int)B.size();
		for (int i = 0; i < N; i++) {
			Bug &b = B[i]; if (b.hp <= 0) continue; const Spec &q = spec(b.k); b.age += dt; b.cd -= dt; b.st -= dt; b.fl = std::max(0.0f, b.fl - dt * 4.0f);
			if (b.s == 3) { b.v += (b.off * 160.0f - b.v) * std::min(1.0f, dt * 0.6f); b.p += b.v * dt; if (b.st <= 0) kill(i, false); continue; }
			if (b.s == 4 && (b.st <= 0 || hss_ < 0 || broken)) { b.s = 0; b.tgt = -1; }
			auto it = b.tgt >= 0 && b.s != 4 ? sid.find(b.tgt) : sid.end(); if (b.s != 4 && (it == sid.end() || S[it->second].dead)) { b.pl = 0; retarget(b); it = b.tgt >= 0 ? sid.find(b.tgt) : sid.end(); b.s = 0; }
			Vector3 want = b.v; float sp = q.spd;
			if (it != sid.end()) {
				const Ship &s = S[it->second]; const Vector3 aim = s.big ? s.p + s.b.xform(Vector3(b.off.x * s.ext.x, b.off.y * s.ext.y, b.off.z * s.ext.z)) : s.p; Vector3 to = aim - b.p; const float d = std::max(to.length(), 0.01f); to /= d;
				if (b.s == 0) {   // 接近：繞著彎飛，不排成直線
					const float w = std::min(1.0f, d / 900.0f), a = time * 0.7f + b.ph * 40.0f; const Vector3 side = to.cross(Vector3(std::sin(b.ph * 17.0f), std::cos(b.ph * 29.0f), 0.3f)); want = to + side * (std::sin(a) * 0.75f * w) + Vector3(0, std::cos(a * 0.8f) * 0.35f * w, 0); if (d < 2600.0f && d > 700.0f) sp *= 1.35f; if (d < (b.k == 1 ? 900.0f : 420.0f)) { b.s = 1; b.st = 9.0f; }
					if (!s.big && d < 500.0f) sp = std::max(sp, std::min(s.v.length() * 1.05f + 20.0f, 230.0f));
				} else if (b.s == 1) {   // 攻擊：噴射、衝撞；次蟄蟲加速自爆
					want = to; if (b.k == 1) { sp = 290.0f; b.fl = 0.6f + 0.4f * std::sin(time * 30.0f); } else if (!s.big) sp = std::max(sp, std::min(s.v.length() * 1.05f + 15.0f, 230.0f));
					if (q.range > 0 && b.cd <= 0 && d < q.range) { b.cd = q.cd * rr(0.8f, 1.3f); auto &h = hurt[s.slot]; h.first += q.dmg * (s.big ? 1.0f : 0.5f); h.second = aim; if (b.p.distance_squared_to(cam) < 1.6e7f) ev.push_back({ 3, (float)b.k, (float)s.slot, b.p, aim }); }
					const float reach = q.rad + (s.big ? 10.0f : s.rad + 4.0f);
					if (d < reach) { if (b.k == 1) { auto &h = hurt[s.slot]; h.first += s.pl ? 70.0f : s.kind == 4 ? kami_hss : s.big ? q.dmg : 200.0f; h.second = aim; kill(i, false, true); continue; } auto &h = hurt[s.slot]; h.first += q.dmg * (s.pl ? 1.2f : 0.8f); h.second = aim; ev.push_back({ 7, (float)b.k, (float)s.slot, b.p, aim }); b.s = 2; b.st = rr(1.6f, 3.4f); Vector3 o = b.p - s.p; b.off = (o.normalized() * 1.2f + rd()).normalized(); }
					else if (b.st <= 0) { b.s = 2; b.st = rr(1.2f, 2.5f); b.off = rd(); }
				} else { want = b.off; if (b.st <= 0 && b.k != 1 && !b.pl && hss_ >= 0 && rf() < swirl) { b.s = 4; b.st = rr(9.0f, 22.0f); } else if (b.st <= 0) { b.s = 0; if (rf() < 0.4f) { b.pl = 0; retarget(b); } else b.off = rd(); } }
			}
			else if (b.s == 4) { const float Q = 1000.0f + 4300.0f * b.ph, t = std::sin(b.ph * 50.0f), u = std::cos(b.ph * 70.0f); const Vector3 o = b.p - S[hss_].p; const float l = std::max(o.length(), 1.0f); want = Vector3(0.45f * t, 1.0f, 0.45f * u).cross(o / l) + o / l * std::max(-1.2f, std::min(1.2f, (Q - l) / 700.0f)) + Vector3(0, std::sin(time * 0.4f + b.ph * 40.0f) * 0.5f, 0); sp *= 1.25f; }
			else if (roam) { const Vector3 o = b.p - home; const float l = std::max(o.length(), 1.0f), R = 300.0f + 900.0f * b.ph; want = Vector3(0.25f * std::sin(b.ph * 50.0f), 1.0f, 0.25f * std::cos(b.ph * 70.0f)).cross(o / l) + o / l * ((R - l) / R) + Vector3(0, std::sin(time * 0.5f + b.ph * 40.0f) * 0.4f, 0); }
			if ((i + tick) % 3 == 0) {   // 避讓與隊形：同格附近的蟲
				Vector3 sep, al; int n = 0; const uint32_t k = key(ci(b.p.x), ci(b.p.y), ci(b.p.z)); int c = 0; for (int j = head[k]; j >= 0 && c < 14; j = nxt[j], c++) { if (j == i || j >= N || B[j].hp <= 0) continue; const Vector3 o = b.p - B[j].p; const float d2 = o.length_squared(); if (d2 > 3600.0f) continue; al += B[j].v; n++; const float m = q.rad + spec(B[j].k).rad + 6.0f; if (d2 < m * m * 4.0f) sep += o / std::max(d2, 1.0f) * m; }
				if (n) b.v += sep * (26.0f * std::min(dt * 3.0f, 0.1f) * 10.0f) + (b.s == 0 ? (al / (float)n - b.v) * 0.05f : Vector3());
			}
			const float wl = want.length(); if (wl > 1e-4f) b.v += (want * (sp / wl) - b.v) * std::min(1.0f, dt * q.acc); b.p += b.v * dt;
			if ((i + tick) % 16 == 0 || b.nb < 0) { float bd = 1e18f; b.nb = 0; for (int j : big) { const float d2 = S[j].p.distance_squared_to(b.p) - S[j].rad * S[j].rad; if (d2 < bd) { bd = d2; b.nb = S[j].id; } } }   // 最近的大艦（每 16 步更新一次）
			if ((i + tick) % 2 == 0) for (int z_ = 0; z_ < 1; z_++) {   // 不鑽進大艦裡
				const auto ni = sid.find(b.nb); if (ni == sid.end()) continue; const Ship &s = S[ni->second]; const Vector3 o = b.p - s.p; if (o.length_squared() > s.rad * s.rad * 1.9f) continue; const Vector3 l = s.b.xform_inv(o), u(l.x / s.ext.x, l.y / s.ext.y, l.z / s.ext.z); const float m = u.length(); if (m < 1.0f && m > 0.01f) { const Vector3 g = s.b.xform(Vector3(u.x / s.ext.x, u.y / s.ext.y, u.z / s.ext.z)).normalized(); b.p += g * std::min(12.0f, (1.0f - m) * std::min(s.ext.x, std::min(s.ext.y, s.ext.z))); const float vn = b.v.dot(g); if (vn < 0) b.v -= g * vn * 1.4f; }
			}
			if (breeding && (int)(B.size() + born.size()) < soft) {   // 真蟄蟲定期分裂出幼蟄蟲（三成是蝕蟄蟲）；幼蟄蟲、蝕蟄蟲長成真蟄蟲
				if (b.k >= 3 && b.age > breed) { b.age = rr(0, breed * 0.15f); const int m = b.k == 4 ? 4 : 2; for (int z = 0; z < m; z++) born.push_back({ rf() < 0.3f ? 2 : 0, b.p + rd() * 16.0f }); }
				}
			if (breeding) {
				if ((b.k == 0 || b.k == 2) && b.age > grow) { n_kind[b.k]--; b.k = 3; n_kind[3]++; b.hp = spec(3).hp; b.age = rr(0, breed * 0.2f); b.fl = 1.0f; ev.push_back({ 4, 1.0f, 0.0f, b.p, b.v }); }
			}
		}
		for (auto &z : born) { if (add(z.first, z.second, rd() * 70.0f) < 0) break; if (hss_ >= 0) { B.back().s = 4; B.back().st = rr(5.0f, 20.0f); } if (ev.size() < 1500) ev.push_back({ 4, 0.0f, 0.0f, z.second, Vector3() }); }
		for (size_t e = std::min(dbl.size(), dbl_i + dbl_n); dbl_i < e; dbl_i++) { auto it = ix.find(dbl[dbl_i]); if (it == ix.end() || B[it->second].hp <= 0) continue; const Bug o = B[it->second]; if (add(o.k, o.p + rd() * (spec(o.k).rad * 2.5f), o.v + rd() * 45.0f) < 0) { dbl.clear(); dbl_i = 0; break; } if (o.k != 1 && hss_ >= 0) { B.back().s = 4; B.back().st = rr(3.0f, 16.0f); } if (ev.size() < 1500) ev.push_back({ 4, 0.0f, 0.0f, o.p, Vector3() }); }
		for (auto &h : hurt) ev.push_back({ 1, (float)h.first, h.second.first * dmg_k, h.second.second, Vector3() });
		for (auto &h : hurt) dealt += h.second.first * dmg_k;
		sweep(); guns(dt, cam); cause = 0;
	}
	// 艦艇快砲：每座砲塔追著一隻蟲掃射，一發一隻；砲口有慣性，換目標時彈鏈自然甩出弧線（同 flak.gd）
	void guns(float dt, const Vector3 &cam) {
		if (S.empty() || kgun.empty()) return; cause = 3; if (tick % 40 == 1) { std::vector<Turret> K; std::unordered_map<int, int> have; for (auto &t : T) { auto it = sid.find(t.ship); if (it != sid.end() && !S[it->second].dead) { K.push_back(t); have[t.ship]++; } } T.swap(K); for (int j : big) { const Ship &s = S[j]; const Gun &g = kgun[s.kind]; for (int z = have[s.id]; z < (int)g.n; z++) T.push_back({ s.id, z, rf() * 1.5f, 0, 0, -1, s.b.xform(rd()), Vector3() }); } }
		int shown = 0; for (size_t z = 0; z < T.size(); z++) {
			Turret &t = T[z]; auto si = sid.find(t.ship); if (si == sid.end()) continue; const Ship &s = S[si->second]; if (s.dead) continue; const Gun &g = kgun[s.kind]; t.cd -= dt; if (t.cd > 0) continue;
			auto bi = t.bug >= 0 ? ix.find(t.bug) : ix.end(); const float R = g.range + s.rad * 0.5f; const Vector3 m((t.i >> 1) % 2 ? -0.7f : 0.7f, t.i % 2 ? -0.8f : 0.8f, -0.75f + 1.5f * t.i / std::max(1.0f, g.n - 1)), gp = s.p + s.b.xform(Vector3(m.x * s.ext.x, m.y * s.ext.y, m.z * s.ext.z));
			if (bi == ix.end() || B[bi->second].hp <= 0 || B[bi->second].p.distance_squared_to(s.p) > R * R * 1.2f) {
				if ((t.seek -= dt) > 0) continue; t.seek = 0.1f;   // 每 0.1 秒找一次目標（原本每 6 幀，幀率越高快砲越強）
				int b = -1; float bd = 1e18f; for (int k = 0; k < 26 && !B.empty(); k++) { const int j = ru() % B.size(); if (B[j].hp <= 0) continue; const float d = B[j].p.distance_squared_to(gp); if (d < R * R && d < bd) { bd = d; b = j; } }
				if (b < 0) { t.cd = 0.25f; t.bug = -1; continue; } t.bug = B[b].id; t.t = 0; if (t.burst <= 0) t.burst = rr(2.0f, 4.0f); bi = ix.find(t.bug);
			}
			Bug &b = B[bi->second]; const float dist = b.p.distance_to(gp), fly = dist / g.bs; const Vector3 d = (b.p + b.v * fly - gp).normalized(); if (t.dir.dot(d) < 0.7f) t.dir = (d + rd() * 0.14f).normalized();
			const Vector3 ax = t.dir.cross(d); const float al = std::max(ax.length(), 1e-6f), an = std::atan2(al, t.dir.dot(d)); t.w = t.w * std::exp(-11.5f * dt) + ax * (an / al * 52.0f * dt); const float wl = t.w.length(); if (wl > 2.4f) t.w *= 2.4f / wl; t.dir = (t.dir + t.w.cross(t.dir) * dt).normalized();
			t.t += dt; t.burst -= dt; const bool vis = shown < 46 && s.p.distance_squared_to(cam) < 2.5e7f;
			if (vis) { shown++; int n = (int)(dt / 0.024f) + (rf() < std::fmod(dt / 0.024f, 1.0f)); n = std::min(n, 3); for (int k = 0; k < n; k++) { const Vector3 e = t.dir + rd() * 0.0035f; ev.push_back({ 6, (float)s.kind, rf() * dt, gp, gp + e * std::min(dist * 1.35f, R) }); } }
			if (an < 0.05f && t.t > 0.28f + fly * 0.5f && rf() < dt * gun_k) { hit(bi->second, 1, false); t.t = 0; if (t.burst <= 0) { t.cd = rr(0.5f, 1.6f); t.bug = -1; } }
		}
		sweep();
	}
	int twice() { dbl.clear(); dbl_i = 0; for (auto &b : B) if (b.hp > 0 && b.s != 3) dbl.push_back(b.id); dbl_n = std::max<size_t>(1, dbl.size() / 100); return (int)dbl.size(); }   // 王蟲繁殖：場上活著的全部複製一份，分散在約 100 步內完成
	void scatter() { dbl.clear(); dbl_i = 0;  broken = true; breeding = false; for (auto &b : B) { b.s = 3; b.off = rd(); b.st = rr(1.5f, 9.0f); } }   // 王蟲死亡：失去指揮，四散潰亡
};
