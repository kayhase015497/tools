// battle_core — 太空戰 Godot 版的原生計算核心（Build 72）
// 只放「純計算、每幀都要跑」的兩段：砲彈與追蹤飛彈的飛行／命中／繪製資料，以及艦隊姿態打包給虛擬幾何。
// 重點：GDScript 把艦隊資料交過來（sync）是主要成本，所以一幀只交一次，讓後面所有計算共用。
// 規則（傷害、擊殺、AI）全部留在 battle.gd；這裡只回報「哪一發打中誰」。擴充載入失敗時 battle.gd 會用原本的 GDScript 路徑。
#include <algorithm>
#include <cmath>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/typed_array.hpp>
#include <unordered_map>
#include <vector>
#include "swarm.hpp"
#include "rift.hpp"
using namespace godot;

class BattleCore : public RefCounted {
	GDCLASS(BattleCore, RefCounted)
	struct Shot { Vector3 pos, vel, dir; float life, dmg, w, len; int side; Color col; Variant src; bool mine; };
	struct Missile { Vector3 pos, vel, fwd, up, dv; float life, dmg, w, len, spd, age, t1, cold, wrate; int side, stage, tgt; bool vls, big; Color col; Variant src; };
	struct Ship { Vector3 pos; float rad; int side, slot; bool dead; };
	struct Kind { float sc; Vector3 cen; };
	static constexpr int F = 19;            // sync() 每艘的欄位數
	static constexpr float SMALL = 300.0f;  // 半徑小於此值的艦依 x 排序，大艦逐一檢查
	static constexpr float WMAX = 4.6f, AC = 20.0f, SPD = 470.0f, ACC = 640.0f;   // 同 battle.gd 的 MSL_*
	std::vector<Shot> shots;
	std::vector<Missile> msl;
	std::unordered_map<int, int> by_id;   // 艦編號 → 這一幀的序號
	std::vector<Ship> near_[2], big_[2];
	std::vector<Kind> kinds;
	std::vector<Vector4> tomb;
	std::vector<char> dead;
	std::vector<int> bits;   // 每艘的分類（battle.gd 的 B_*）：1 大艦、2 聯軍戰機、4 蟲群、8 螺絲星、16 玩家、32 小型艦
	uint32_t rng = 2463534242u;
	uint32_t rnd() { rng ^= rng << 13; rng ^= rng >> 17; rng ^= rng << 5; return rng; }
	std::vector<float> ships;
	int n_ships = 0;
	Basis over_b; int over_slot = -1;
	Swarm sw; bool sw_on = false, mine_next = false; int sw_player = -1;

	static bool seg(const Vector3 &a, const Vector3 &d, float l2, const Vector3 &c, float r, float &t) {
		t = std::min(std::max((c - a).dot(d) / l2, 0.0f), 1.0f);
		return (a + d * t - c).length_squared() < r * r;
	}

protected:
	static void _bind_methods() {
		ClassDB::bind_method(D_METHOD("fire", "pos", "dir", "spd", "dmg", "side", "w", "len", "col", "life", "src"), &BattleCore::fire);
		ClassDB::bind_method(D_METHOD("missile", "pos", "vel", "fwd", "f", "col", "up", "dv", "src"), &BattleCore::missile);
		ClassDB::bind_method(D_METHOD("trail_buffer", "capacity"), &BattleCore::trail_buffer);
		ClassDB::bind_method(D_METHOD("trail_count"), &BattleCore::trail_count);
		ClassDB::bind_method(D_METHOD("near_missiles", "eye", "range"), &BattleCore::near_missiles);
		ClassDB::bind_method(D_METHOD("sync", "pos", "vel", "ang", "aux", "fixed", "at", "now", "count", "tick", "moon", "player"), &BattleCore::sync);
		ClassDB::bind_method(D_METHOD("steer", "pos", "ang", "target", "target_vel", "p"), &BattleCore::steer);
		ClassDB::bind_method(D_METHOD("set_basis", "slot", "basis"), &BattleCore::set_basis);
		ClassDB::bind_method(D_METHOD("mark_dead", "slot"), &BattleCore::mark_dead);
		ClassDB::bind_method(D_METHOD("set_kinds", "data"), &BattleCore::set_kinds);
		ClassDB::bind_method(D_METHOD("set_tomb", "spheres"), &BattleCore::set_tomb);
		ClassDB::bind_method(D_METHOD("step", "dt"), &BattleCore::step);
		ClassDB::bind_method(D_METHOD("count"), &BattleCore::count);
		ClassDB::bind_method(D_METHOD("clear"), &BattleCore::clear);
		ClassDB::bind_method(D_METHOD("shot_buffer", "capacity"), &BattleCore::shot_buffer);
		ClassDB::bind_method(D_METHOD("pack_ships", "min_rows", "max_rows"), &BattleCore::pack_ships);
		ClassDB::bind_method(D_METHOD("nearest", "pos", "side", "range", "need", "avoid"), &BattleCore::nearest);
		ClassDB::bind_method(D_METHOD("pick", "pos", "side", "range", "need", "avoid"), &BattleCore::pick);
		ClassDB::bind_method(D_METHOD("cluster", "pos", "side", "range"), &BattleCore::cluster);
		ClassDB::bind_method(D_METHOD("around", "pos", "side", "range"), &BattleCore::around);
		ClassDB::bind_method(D_METHOD("radar", "pos", "inv", "range", "center", "radius", "half", "skip"), &BattleCore::radar);
		ClassDB::bind_method(D_METHOD("version"), &BattleCore::version);
		ClassDB::bind_method(D_METHOD("mark_mine"), &BattleCore::mark_mine);
		ClassDB::bind_method(D_METHOD("swarm_twice"), &BattleCore::swarm_twice);
		ClassDB::bind_method(D_METHOD("swarm_setup", "ext", "guns", "cap", "dmg", "seed"), &BattleCore::swarm_setup);
		ClassDB::bind_method(D_METHOD("swarm_set", "key", "value"), &BattleCore::swarm_set);
		ClassDB::bind_method(D_METHOD("swarm_spawn", "kind", "pos", "spread", "vel", "count"), &BattleCore::swarm_spawn);
		ClassDB::bind_method(D_METHOD("swarm_step", "dt", "cam"), &BattleCore::swarm_step);
		ClassDB::bind_method(D_METHOD("swarm_draw", "cam", "planes", "lod", "caps"), &BattleCore::swarm_draw);
		ClassDB::bind_method(D_METHOD("swarm_stats"), &BattleCore::swarm_stats);
		ClassDB::bind_method(D_METHOD("swarm_near", "pos", "range", "count"), &BattleCore::swarm_near);
		ClassDB::bind_method(D_METHOD("swarm_pick", "pos", "range"), &BattleCore::swarm_pick);
		ClassDB::bind_method(D_METHOD("swarm_sync", "ids"), &BattleCore::swarm_sync);
		ClassDB::bind_method(D_METHOD("swarm_hit", "id", "dmg", "mine"), &BattleCore::swarm_hit);
		ClassDB::bind_method(D_METHOD("swarm_blast", "pos", "radius", "mine"), &BattleCore::swarm_blast);
		ClassDB::bind_method(D_METHOD("swarm_ray", "from", "dir", "length", "width", "limit", "mine"), &BattleCore::swarm_ray);
		ClassDB::bind_method(D_METHOD("swarm_home", "pos"), &BattleCore::swarm_home);
		ClassDB::bind_method(D_METHOD("swarm_off"), &BattleCore::swarm_off);
		ClassDB::bind_method(D_METHOD("swarm_scatter"), &BattleCore::swarm_scatter);
	}

public:
	int version() const { return 5; }
	int count() const { return (int)(shots.size() + msl.size()); }
	void clear() { shots.clear(); msl.clear(); }
	void fire(Vector3 pos, Vector3 dir, float spd, float dmg, int side, float w, float len, Color col, float life, Variant src) {
		shots.push_back({ pos, dir * spd, dir.normalized(), life, dmg, w, len, side, col, src, mine_next }); mine_next = false;
	}
	// f：[壽命, 傷害, 粗細, 長度, 速度, 點火時間, 冷發射速度, 陣營, 目標編號, 垂直發射?, 大型?]
	void missile(Vector3 pos, Vector3 vel, Vector3 fwd, const PackedFloat32Array &f, Color col, Vector3 up, Vector3 dv, Variant src) {
		if (f.size() < 11) return;
		msl.push_back({ pos, vel, fwd, up, dv, f[0], f[1], f[2], f[3], f[4], 0.0f, f[5], f[6], 0.0f, f[7] > 0.5f, 0, (int)f[8], f[9] > 0.5f, f[10] > 0.5f, col, src });
	}
	// 每艘在內部是 19 欄：x y z 命中半徑 | h p roll 個體大小 | 陣營 艦種(-1＝不畫) 種子 損傷 | 推力 可見 半徑 | vx vy vz 編號。陣營 2＝只當飛彈目標（鐵墓），不參與砲彈命中
	// GDScript 以 Vector3 為單位交資料（寫入次數少一大半）：aux＝(損傷, 推力, 可見)、fixed 每艘 8 欄＝不變的欄位 [命中半徑, 個體大小, 陣營, 艦種, 種子, 半徑, 編號, 分類]
	// 回傳：被推開的艦 [序號, x, y, z, …]（大艦互相排斥、一律不進螺絲星；每幀處理五分之一，同 battle.gd 的 _separate_caps）
	PackedFloat32Array sync(const PackedVector3Array &pos, const PackedVector3Array &vel, const PackedVector3Array &ang, const PackedVector3Array &aux, const PackedFloat32Array &fixed, const PackedFloat32Array &at_t, float now, int count, int tick, int moon, int player) {
		n_ships = std::min<int64_t>({ (int64_t)count, pos.size(), vel.size(), ang.size(), aux.size(), fixed.size() / 8, at_t.size() }); ships.resize(n_ships * F + F);
		const Vector3 *P = pos.ptr(), *V = vel.ptr(), *A = ang.ptr(), *X = aux.ptr(); const float *f = fixed.ptr(), *tt = at_t.ptr();
		over_slot = -1; dead.assign(n_ships, 0); bits.resize(n_ships); by_id.clear(); std::vector<char> moved(n_ships, 0);
		for (int i = 0; i < n_ships; i++, f += 8) {
			const float lag = tt[i] >= 0.0f ? std::min(std::max(now - tt[i], 0.0f), 0.3f) : 0.0f;   // Build 94：遠處小艦幾幀才思考一次，中間由這裡依速度推算位置
			if (f[2] > 2.5f) dead[i] = 1;   // 陣營 3＝已陣亡，等下次整隊重寫才讓出序號
			const float r[F] = { P[i].x + V[i].x * lag, P[i].y + V[i].y * lag, P[i].z + V[i].z * lag, f[0], A[i].x, A[i].y, A[i].z, f[1], f[2], f[3], f[4], X[i].x, X[i].y, X[i].z, f[5], V[i].x, V[i].y, V[i].z, f[6] };
			std::copy(r, r + F, ships.data() + i * F); by_id[(int)f[6]] = i; bits[i] = (int)f[7];
		}
		if (tick >= 0) separate(tick, moon, player, moved);
		for (int s = 0; s < 2; s++) { near_[s].clear(); big_[s].clear(); }
		PackedFloat32Array out; const float *p = ships.data();
		for (int i = 0; i < n_ships; i++, p += F) {
			if (moved[i]) { out.push_back(i); out.push_back(p[0]); out.push_back(p[1]); out.push_back(p[2]); }
			if (p[8] > 1.5f) continue;
			int side = p[8] > 0.5f; Ship s{ Vector3(p[0], p[1], p[2]), p[3], side, i, false };
			(p[3] < SMALL ? near_ : big_)[side].push_back(s);
		}
		for (int s = 0; s < 2; s++) std::sort(near_[s].begin(), near_[s].end(), [](const Ship &a, const Ship &b) { return a.pos.x < b.pos.x; });
		return out;
	}
	void separate(int tick, int moon, int player, std::vector<char> &moved) {
		std::vector<int> L; for (int i = 0; i < n_ships; i++) { const float *q = ships.data() + i * F; if (q[8] < 1.5f && q[3] < q[14] * 0.95f) L.push_back(i); }   // 命中半徑打九折的＝大艦（hp > 1000）
		auto at = [&](int i) { return ships.data() + i * F; };
		for (size_t i = tick % 5; i < L.size(); i += 5) {
			if (L[i] == moon) continue; float *a = at(L[i]);
			for (size_t j = i + 1; j < L.size(); j++) {
				if (L[j] == moon) continue; float *b = at(L[j]); const float dx = b[0] - a[0], dy = b[1] - a[1], dz = b[2] - a[2], mn = (a[14] + b[14]) * 0.85f, d2 = dx * dx + dy * dy + dz * dz;
				if (d2 < mn * mn && d2 > 1.0f) { const float dd = std::sqrt(d2), k = (mn - dd) * 0.42f / dd; a[0] -= dx * k; a[1] -= dy * k; a[2] -= dz * k; b[0] += dx * k; b[1] += dy * k; b[2] += dz * k; moved[L[i]] = moved[L[j]] = 1; }
			}
		}
		if (moon < 0 || moon >= n_ships) return; const float *m = at(moon);
		for (int i = tick % 5; i < n_ships; i += 5) {
			float *u = at(i); if (i == moon || i == player || u[8] > 1.5f) continue; const float dx = u[0] - m[0], dy = u[1] - m[1], dz = u[2] - m[2], mn = m[14] * 1.05f + u[14], d2 = dx * dx + dy * dy + dz * dz;
			if (d2 >= mn * mn || d2 < 1.0f) continue; const float k = mn / std::sqrt(d2); u[0] = m[0] + dx * k; u[1] = m[1] + dy * k; u[2] = m[2] + dz * k; moved[i] = 1;
		}
	}
	// 戰機轉向＋前進（合併 battle.gd 的 lead_point → turn_toward → move_fwd）。p＝(彈速；0＝不預判直接朝目標, 轉速, 航速, dt)
	// 回傳：basis.x＝(h, p, roll)、basis.y＝速度、basis.z.x＝對準誤差、origin＝位置
	Transform3D steer(Vector3 pos, Vector3 ang, Vector3 target, Vector3 tvel, Vector4 a) const {
		const float dt = a.w, rate = a.y; float spd = a.z; Vector3 t = target;
		if (a.x > 0.0f) { if (pos.distance_to(target) < 260.0f) spd *= 0.9f; t = lead(pos, target, tvel, a.x); }
		const Vector3 d = t - pos; float dh = std::atan2(d.x, d.z) - ang.x; dh = std::atan2(std::sin(dh), std::cos(dh)); const float dp = std::atan2(d.y, std::sqrt(d.x * d.x + d.z * d.z)) - ang.y;
		auto cl = [](float v, float lo, float hi) { return std::min(std::max(v, lo), hi); };
		const float mh = cl(dh, -rate * dt, rate * dt), mp = cl(dp, -rate * 0.8f * dt, rate * 0.8f * dt), h = ang.x + mh, p = cl(ang.y + mp, -1.25f, 1.25f), roll = ang.z + (cl(-mh / std::max(dt, 0.0001f) * 0.45f, -1.1f, 1.1f) - ang.z) * std::min(1.0f, dt * 4.0f);
		const Vector3 v = Vector3(std::sin(h) * std::cos(p), std::sin(p), std::cos(h) * std::cos(p)) * spd; Transform3D o; o.basis.set_columns(Vector3(h, p, roll), v, Vector3(std::fabs(dh) + std::fabs(dp), 0, 0)); o.origin = pos + v * dt; return o;
	}
	// Build 94：找目標（原本每次都在 GDScript 掃過整個艦隊）。side＝要找哪一方；need／avoid＝分類位元。位置是上一幀 sync 的，差不到幾公尺
	bool ok(int i, int side, int need, int avoid) const { return !dead[i] && (int)(ships[i * F + 8] + 0.5f) == side && (bits[i] & need) == need && !(bits[i] & avoid); }
	Vector3 at(int i) const { const float *q = ships.data() + i * F; return Vector3(q[0], q[1], q[2]); }
	int nearest(Vector3 pos, int side, float range, int need, int avoid) const {
		int best = -1; float bd = range * range; for (int i = 0; i < n_ships; i++) if (ok(i, side, need, avoid)) { const float d = at(i).distance_squared_to(pos); if (d < bd) { bd = d; best = i; } } return best;
	}
	int pick(Vector3 pos, int side, float range, int need, int avoid) {   // 射程內隨機一艘（機率均等）
		int best = -1, n = 0; const float r2 = range * range; for (int i = 0; i < n_ships; i++) if (ok(i, side, need, avoid) && at(i).distance_squared_to(pos) < r2 && rnd() % ++n == 0) best = i; return best;
	}
	int cluster(Vector3 pos, int side, float range) {   // 抽 14 艘，挑周圍 900 公尺內敵人最密的（同 battle.gd 的 _bubble_target）
		std::vector<int> L; for (int i = 0; i < n_ships; i++) if (ok(i, side, 0, 0)) L.push_back(i);
		int best = -1, bs = -1; for (int k = 0; k < 14 && !L.empty(); k++) {
			const int e = L[rnd() % L.size()]; const Vector3 p = at(e); if (p.distance_to(pos) > range) continue;
			int n = 0; for (int q : L) if (at(q).distance_squared_to(p) < 810000.0f) n += bits[q] & 32 ? 1 : 4;
			if (n > bs) { bs = n; best = e; }
		} return best;
	}
	PackedInt32Array around(Vector3 pos, int side, float range) const {
		PackedInt32Array o; const float r2 = range * range; for (int i = 0; i < n_ships; i++) if (ok(i, side, 0, 0) && at(i).distance_squared_to(pos) < r2) o.push_back(i); return o;
	}
	// 雷達點：回傳 4 組線段端點 [聯軍小艦, 敵軍小艦, 聯軍大艦, 敵軍大艦]，算式同 combat_hud.gd 的 _radar
	Array radar(Vector3 pos, Basis inv, float rg, Vector2 c, float r, float half, int skip) const {
		std::vector<Vector2> L[4]; for (int i = 0; i < n_ships; i++) {
			if (dead[i] || i == skip || ships[i * F + 8] > 1.5f) continue; const Vector3 v = inv.xform(at(i) - pos); const float d = v.length(); if (d > rg) continue;
			const int big = bits[i] & 1; const float k = std::sqrt(d / rg) / std::max(d, 1.0f) * r, hw = half * (big ? 2.0f : 1.0f); const Vector2 p = c - Vector2(v.x, v.z) * k;
			auto &q = L[(ships[i * F + 8] > 0.5f ? 1 : 0) + (big ? 2 : 0)]; q.push_back(p - Vector2(hw, 0)); q.push_back(p + Vector2(hw, 0));
		}
		if (sw_on) { const size_t st = std::max<size_t>(1, sw.B.size() / 500); for (size_t i = 0; i < sw.B.size(); i += st) { const Vector3 v = inv.xform(sw.B[i].p - pos); const float d = v.length(); if (d > rg) continue; const Vector2 p = c - Vector2(v.x, v.z) * (std::sqrt(d / rg) / std::max(d, 1.0f) * r); L[1].push_back(p - Vector2(half, 0)); L[1].push_back(p + Vector2(half, 0)); } }
		Array o; for (auto &q : L) { PackedVector2Array a; a.resize(q.size()); std::copy(q.begin(), q.end(), a.ptrw()); o.push_back(a); } return o;
	}
	void set_basis(int slot, Basis b) { over_slot = slot; over_b = b; }   // 玩家的姿態是四元數，直接給矩陣
	void mark_dead(int slot) { if (slot >= 0 && slot < n_ships) dead[slot] = 1; }
	void set_kinds(const PackedFloat32Array &d) { kinds.clear(); for (int i = 0; i + 3 < d.size(); i += 4) kinds.push_back({ d[i], Vector3(d[i + 1], d[i + 2], d[i + 3]) }); }
	void set_tomb(const PackedFloat32Array &d) { tomb.clear(); for (int i = 0; i + 3 < d.size(); i += 4) tomb.push_back(Vector4(d[i], d[i + 1], d[i + 2], d[i + 3])); }

	// 攔截點：同 battle.gd 的 lead_point
	static Vector3 lead(const Vector3 &from, const Vector3 &tp, const Vector3 &v, float spd) {
		const Vector3 d = tp - from; const double a = v.length_squared() - spd * spd, b = 2.0 * d.dot(v), c = d.length_squared(); double tt;
		if (std::fabs(a) < 1e-4) tt = -c / (b != 0.0 ? b : 1.0);
		else {
			const double q = b * b - 4.0 * a * c;
			if (q >= 0.0) { const double r1 = (-b - std::sqrt(q)) / (2.0 * a), r2 = (-b + std::sqrt(q)) / (2.0 * a); tt = std::min(r1 > 0.0 ? r1 : 1e9, r2 > 0.0 ? r2 : 1e9); if (tt > 1e8) tt = std::sqrt(c) / spd; }
			else tt = std::sqrt(c) / spd;
		}
		return tp + v * (float)std::min(std::max(tt, 0.0), 6.0);
	}
	int fly_bug(Missile &m, float dt, int &slot) {   // 追蟲：目標死了就換附近的一隻；沒有就直飛。命中回 4
		slot = -1; auto it = sw.ix.find(m.tgt); if (it == sw.ix.end()) { const int j = sw.B.empty() ? -1 : sw.nearest(m.pos, 700.0f); if (j >= 0) { m.tgt = sw.B[j].id; it = sw.ix.find(m.tgt); } }
		m.age += dt; m.life -= dt; if (m.vls && m.stage == 0) { const float k = std::min(std::max(m.age / m.t1, 0.0f), 1.0f), sp = m.cold * (1.0f - 0.5f * k); m.vel = m.up * sp + m.dv; m.pos += m.vel * dt; m.fwd = m.up; if (m.age >= m.t1) { m.stage = 1; m.spd = std::max(sp, 60.0f); m.col = Color(1.0f, 0.65f, 0.3f); return 3; } return m.life > 0 ? 0 : 1; }
		m.spd = std::min(m.spd + ACC * dt, SPD); if (it != sw.ix.end()) { const Swarm::Bug &b = sw.B[it->second]; const Vector3 to = lead(m.pos, b.p, b.v, std::max(m.spd, 100.0f)) - m.pos; const float d = to.length(); m.fwd = m.fwd.lerp(to / std::max(d, 0.001f), std::min(1.0f, 5.0f * dt)).normalized(); if (b.p.distance_to(m.pos) < 24.0f + m.spd * dt) return 4; }
		m.vel = m.fwd * m.spd; m.pos += m.vel * dt; return m.life > 0.0f ? 0 : 1;
	}
	// 一枚飛彈前進一步：0＝還在飛、1＝消失、2＝命中、3＝點火（同 battle.gd 的 _step_missile／_step_vls）
	int fly(Missile &m, float dt, int &slot) {
		if (m.tgt >= Swarm::ID0) return fly_bug(m, dt, slot);
		auto it = by_id.find(m.tgt); slot = it == by_id.end() || dead[it->second] ? -1 : it->second; Vector3 tp, tv; float rad = 0;
		if (slot >= 0) { const float *q = ships.data() + slot * F; tp = Vector3(q[0], q[1], q[2]); tv = Vector3(q[15], q[16], q[17]); rad = q[14]; }
		if (!m.vls) {
			if (slot >= 0) {
				const Vector3 to = tp - m.pos; const float dist = to.length(); m.spd = std::min(m.spd + 330.0f * dt, 340.0f);
				m.fwd = m.vel.normalized().lerp(to / std::max(dist, 0.001f), std::min(1.0f, 2.6f * dt)).normalized(); m.vel = m.fwd * m.spd; if (dist < rad + 14.0f) return 2;
			} else { m.spd = std::min(m.spd + 330.0f * dt, 340.0f); m.vel = m.fwd * m.spd; }
			m.pos += m.vel * dt; m.life -= dt; return m.life > 0.0f ? 0 : 1;
		}
		m.age += dt; m.life -= dt;
		if (m.stage == 0) {
			const float k = std::min(std::max(m.age / m.t1, 0.0f), 1.0f), sp = m.cold * (1.0f - 0.5f * k); m.vel = m.up * sp + m.dv; m.pos += m.vel * dt; m.fwd = m.up;
			if (m.age >= m.t1) { m.stage = 1; m.spd = std::max(sp, 60.0f); m.col = Color(1.0f, 0.65f, 0.3f); return 3; }
			return m.life > 0.0f ? 0 : 1;
		}
		if (slot >= 0) {
			const Vector3 to = lead(m.pos, tp, tv, std::max(m.spd, 100.0f)) - m.pos; const float dist = to.length(); const Vector3 V = to / std::max(dist, 0.001f), nose = m.fwd, cr = nose.cross(V);
			const float sn = cr.length(), ang = std::atan2(sn, nose.dot(V)), wt = std::min(WMAX, std::sqrt(2.0f * AC * ang * 0.8f)); m.wrate += std::min(std::max(wt - m.wrate, -AC * dt), AC * dt);
			const float st = std::min(m.wrate * dt, ang); if (sn > 1e-5f && st > 0.0f) m.fwd = nose.rotated(cr / sn, st).normalized();
			m.spd = std::min(m.spd + ACC * dt, SPD); m.vel += (m.fwd * m.spd - m.vel) * std::min(1.0f, 4.2f * dt); if (dist < rad + 14.0f) return 2;
		} else { m.spd = std::min(m.spd + ACC * dt, SPD); m.vel = m.fwd * m.spd; }
		m.pos += m.vel * dt; return m.life > 0.0f ? 0 : 1;
	}

	// 前進一步；回傳事件清單。每筆 [艦的欄位序號, 位置, 傷害, 粗細, 顏色, 射手]
	//   序號 >=0＝砲彈命中、-1＝砲彈打中鐵墓、-2＝飛彈點火、-3＝飛彈命中（後面改接 [目標序號, 大型?, 陣營]）
	Array step(float dt) {
		Array out;
		for (size_t i = 0; i < msl.size();) {
			int slot; Missile &m = msl[i]; const int e = fly(m, dt, slot);
			if (e == 4) { Array h; h.push_back(-4); h.push_back(m.pos); h.push_back(m.dmg); h.push_back(m.big); h.push_back(m.side); h.push_back(m.src); out.push_back(h); }
			if (e == 2 || e == 3) { Array h; h.push_back(e == 3 ? -2 : -3); h.push_back(m.pos); h.push_back(m.dmg); if (e == 2) { h.push_back(slot); h.push_back(m.big); h.push_back(m.side); h.push_back(m.src); } out.push_back(h); }
			if (e == 1 || e == 2 || e == 4 || m.life <= 0.0f) { if (i + 1 < msl.size()) msl[i] = std::move(msl.back()); msl.pop_back(); } else i++;
		}
		for (size_t i = 0; i < shots.size();) {
			Shot &b = shots[i]; Vector3 a = b.pos; b.pos += b.vel * dt; b.life -= dt;
			const int foe = 1 - b.side; const Vector3 d = b.pos - a; const float l2 = std::max(d.length_squared(), 0.0001f);
			int hit = -2; float bt = 2.0f, t; const float lo = std::min(a.x, b.pos.x) - SMALL, hi = std::max(a.x, b.pos.x) + SMALL;
			auto &N = near_[foe]; auto it = std::lower_bound(N.begin(), N.end(), lo, [](const Ship &s, float v) { return s.pos.x < v; });
			for (; it != N.end() && it->pos.x <= hi; ++it) if (!dead[it->slot] && seg(a, d, l2, it->pos, it->rad, t) && t < bt) { bt = t; hit = it->slot; }
			for (auto &s : big_[foe]) if (!dead[s.slot] && seg(a, d, l2, s.pos, s.rad, t) && t < bt) { bt = t; hit = s.slot; }
			Vector3 at = a + d * bt;
			if (sw_on && b.side == 0 && !sw.B.empty()) { float st = bt; const int j = sw.seg(a, d, l2, st); if (j >= 0) { sw.hit(j, 1, b.mine); if (i + 1 < shots.size()) shots[i] = std::move(shots.back()); shots.pop_back(); continue; } }
			if (hit == -2 && b.side == 0) for (auto &q : tomb) if (seg(a, d, l2, Vector3(q.x, q.y, q.z), q.w, t)) { hit = -1; at = b.pos; break; }
			if (hit != -2) { Array h; h.push_back(hit); h.push_back(at); h.push_back(b.dmg); h.push_back(b.w); h.push_back(b.col); h.push_back(b.src); out.push_back(h); }
			if (hit != -2 || b.life <= 0.0f) { if (i + 1 < shots.size()) shots[i] = std::move(shots.back()); shots.pop_back(); } else i++;
		}
		return out;
	}

	void mark_mine() { mine_next = true; }
	void swarm_setup(const PackedVector3Array &ext, const PackedFloat32Array &guns, int cap, float dmg, int seed) {
		sw = Swarm(); sw_on = true; sw.cap = cap; sw.dmg_k = dmg; if (seed) sw.r_ = (uint32_t)seed * 2654435761u | 1u; for (int i = 0; i < ext.size(); i++) sw.kext.push_back(ext[i]);
		for (int i = 0; i + 3 < guns.size(); i += 4) { Swarm::Gun g; g.n = guns[i]; g.range = guns[i + 1]; g.bs = guns[i + 2]; g.w = guns[i + 3]; sw.kgun.push_back(g); } sw.grid();
	}
	int swarm_twice() { return sw.twice(); }
	void swarm_set(String k, float v) { if (k == "breed") sw.breed = v; else if (k == "grow") sw.grow = v; else if (k == "cap") sw.cap = (int)v; else if (k == "dmg") sw.dmg_k = v; else if (k == "guns") sw.gun_k = v; else if (k == "kami") sw.kami_hss = v; else if (k == "soft") sw.soft = (int)v; else if (k == "swirl") sw.swirl = v; else if (k == "hss") sw.hss_k = v; else if (k == "breeding") sw.breeding = v > 0.5f; }
	int swarm_spawn(int kind, Vector3 pos, float spread, Vector3 vel, int count) { int n = 0; for (int i = 0; i < count; i++) if (sw.add(kind, pos + sw.rd() * (spread * std::cbrt(sw.rf())), vel + sw.rd() * 25.0f) >= 0) n++; sw.grid(); return n; }
	// 前進一步；每筆 9 個數：類型, a, b, p, q（見 swarm.hpp 的 Ev）
	PackedFloat32Array swarm_step(float dt, Vector3 cam) {
		sw.begin_ships(); const float *q = ships.data(); for (int i = 0; i < n_ships; i++, q += F) {
			if (q[8] > 1.5f || dead[i] || q[13] < 0.5f && !(bits[i] & 16)) continue; Swarm::Ship s; s.p = Vector3(q[0], q[1], q[2]); s.v = Vector3(q[15], q[16], q[17]); s.rad = q[14]; s.side = q[8] > 0.5f; s.kind = bits[i] >> 8; s.id = (int)q[18]; s.slot = i; s.big = bits[i] & 1; s.dead = false; s.pl = bits[i] & 16; s.b = i == over_slot ? over_b : ang(q[4], q[5], q[6]);
			s.ext = (s.kind < (int)sw.kext.size() ? sw.kext[s.kind] : Vector3(1, 1, 1) * s.rad) * q[7]; s.guns = 0; sw.add_ship(s);
		}
		sw.step(dt, cam); PackedFloat32Array o; o.resize(sw.ev.size() * 9); float *w = o.ptrw(); for (auto &e : sw.ev) { const float r[9] = { (float)e.t, e.a, e.b, e.p.x, e.p.y, e.p.z, e.q.x, e.q.y, e.q.z }; std::copy(r, r + 9, w); w += 9; } sw.ev.clear(); return o;
	}
	static Basis ang(float h, float p, float roll) { const float cy = std::cos(h), sn = std::sin(h), cp = std::cos(p), sp = std::sin(p); Vector3 X(cy, 0, -sn), Y(-sn * sp, cp, -cy * sp), Z(sn * cp, sp, cy * cp); if (roll != 0.0f) { const float cr = std::cos(roll), sr = std::sin(roll); const Vector3 x2 = X * cr + Y * sr, y2 = Y * cr - X * sr; X = x2; Y = y2; } Basis b; b.set_columns(X, Y, Z); return b; }
	// 繪製資料：分三級細節。lod＝[近距離, 中距離]（以 16 公尺的真蟄蟲為準，依體長縮放）；caps＝各組容量。
	// 組別 0～3＝近（幼/次、蝕、真）…：索引＝級別×3＋模型（0 幼次、1 蝕、2 真），最後一組 6＝遠（共用剪影）。每隻 16 個數：3×4 矩陣＋(振翅相位, 品種, 閃光, 狀態)
	Array swarm_draw(Vector3 cam, const PackedFloat32Array &pl, Vector2 lod, const PackedInt32Array &caps) {
		PackedFloat32Array B[7]; float *w[7]; int n[7] = { 0 }; for (int g = 0; g < 7; g++) { B[g].resize(caps[g] * 16); w[g] = B[g].ptrw(); } const int np = pl.size() / 4; static const int MD[5] = { 0, 0, 1, 2, 2 };
		for (auto &b : sw.B) {
			const Swarm::Spec &q = Swarm::spec(b.k); bool out = false; for (int k = 0; k < np && !out; k++) out = pl[k * 4] * b.p.x + pl[k * 4 + 1] * b.p.y + pl[k * 4 + 2] * b.p.z - pl[k * 4 + 3] > q.len; if (out) continue;
			const float d = b.p.distance_to(cam) * 16.0f / q.len; int g = d < lod.x ? MD[b.k] : d < lod.y ? 3 + MD[b.k] : 6; if (g < 3 && n[g] >= caps[g]) g += 3; if (g < 6 && n[g] >= caps[g]) g = 6; if (n[g] >= caps[g]) continue;
			const float sp = std::max(b.v.length(), 1.0f); Vector3 Z = b.v / sp, X = Vector3(0, 1, 0).cross(Z); const float xl = X.length(); X = xl > 0.05f ? X / xl : Vector3(1, 0, 0); Vector3 Y = Z.cross(X); const float bank = std::sin(sw.time * 1.3f + b.ph * 30.0f) * 0.35f, cb = std::cos(bank), sb = std::sin(bank); const Vector3 X2 = X * cb + Y * sb; Y = Y * cb - X * sb; X = X2;
			const float gr = b.k == 0 || b.k == 2 ? 0.82f + 0.36f * std::min(1.0f, b.age / sw.grow) : 1.0f, s = q.len * gr * (g == 6 ? std::min(5.0f, std::max(1.0f, d / 800.0f)) : 1.0f);   // 太遠會小於一個像素而消失：至少保持看得見，蟲海才有壓迫感
			 float *o = w[g] + n[g]++ * 16; const float m[16] = { X.x * s, Y.x * s, Z.x * s, b.p.x, X.y * s, Y.y * s, Z.y * s, b.p.y, X.z * s, Y.z * s, Z.z * s, b.p.z, b.ph, (float)b.k, b.fl, (float)b.s }; std::copy(m, m + 16, o);
		}
		Array r; PackedInt32Array c; for (int g = 0; g < 7; g++) { std::fill(w[g] + n[g] * 16, w[g] + caps[g] * 16, 0.0f); c.push_back(n[g]); r.push_back(B[g]); } r.push_back(c); return r;
	}
	PackedInt32Array swarm_stats() const { PackedInt32Array o; o.push_back((int)sw.B.size()); for (int i = 0; i < 5; i++) o.push_back(sw.n_kind[i]); o.push_back(sw.kills); for (int w : sw.why) o.push_back(w); o.push_back((int)sw.dealt); return o; }
	PackedInt32Array swarm_near(Vector3 p, float range, int count) { std::vector<std::pair<float, int>> v; const float r2 = range * range; for (auto &b : sw.B) { const float d = b.p.distance_squared_to(p); if (d < r2) v.push_back({ d, b.id }); } const int n = std::min<int>(count, v.size()); std::partial_sort(v.begin(), v.begin() + n, v.end()); PackedInt32Array o; for (int i = 0; i < n; i++) o.push_back(v[i].second); return o; }
	int swarm_pick(Vector3 p, float range) { const int i = sw.dense(p, range); return i < 0 ? -1 : sw.B[i].id; }
	PackedFloat32Array swarm_sync(const PackedInt32Array &ids) { PackedFloat32Array o; o.resize(ids.size() * 8); float *w = o.ptrw(); for (int i = 0; i < ids.size(); i++, w += 8) { auto it = sw.ix.find(ids[i]); if (it == sw.ix.end()) { std::fill(w, w + 8, -1.0f); continue; } const Swarm::Bug &b = sw.B[it->second]; const float r[8] = { (float)b.k, b.p.x, b.p.y, b.p.z, b.v.x, b.v.y, b.v.z, (float)b.hp / Swarm::spec(b.k).hp }; std::copy(r, r + 8, w); } return o; }
	void swarm_hit(int id, int dmg, bool mine) { auto it = sw.ix.find(id); if (it != sw.ix.end()) { sw.hit(it->second, dmg, mine); sw.sweep(); } }
	int swarm_blast(Vector3 p, float r, bool mine) { return sw_on ? sw.blast(p, r, mine) : 0; }
	int swarm_ray(Vector3 a, Vector3 d, float len, float w, int lim, bool mine) { return sw_on ? sw.ray(a, d, len, w, lim, mine) : 0; }
	void swarm_home(Vector3 p) { sw.home = p; sw.roam = true; }
	void swarm_off() { sw = Swarm(); sw_on = false; }
	void swarm_scatter() { sw.scatter(); }

	static void body(float *o, const Vector3 &pos, const Vector3 &dir, float w, float len, const Color &c) {   // 長方體：沿 dir 拉長，前端在 pos
		const Vector3 z = -dir, up = std::fabs(dir.y) < 0.99f ? Vector3(0, 1, 0) : Vector3(1, 0, 0), x = up.cross(z).normalized(), y = z.cross(x), p = pos - dir * (len * 0.5f);
		const float m[16] = { x.x * w, y.x * w, z.x * len, p.x, x.y * w, y.y * w, z.y * len, p.y, x.z * w, y.z * w, z.z * len, p.z, c.r, c.g, c.b, c.a };
		std::copy(m, m + 16, o);
	}
	// 砲彈與飛彈的 MultiMesh 資料：每個實例 12 個矩陣值＋4 個顏色值（陣列長度固定為容量）
	PackedFloat32Array shot_buffer(int cap) {
		PackedFloat32Array r; r.resize(cap * 16); float *o = r.ptrw(), *e = o + cap * 16;
		for (auto &b : shots) { if (o == e) break; body(o, b.pos, b.dir, b.w, b.len, b.col); o += 16; }
		for (auto &m : msl) { if (o == e) break; body(o, m.pos, m.fwd, m.w, m.len, m.col); o += 16; }
		std::fill(o, e, 0.0f); return r;
	}
	int trail_count() const { return (int)msl.size(); }
	// 飛彈尾跡（格式同 fx_extra.gd 的 add_trail）
	PackedFloat32Array trail_buffer(int cap) {
		PackedFloat32Array r; r.resize(cap * 16); float *o = r.ptrw(), *e = o + cap * 16;
		for (auto &m : msl) {
			if (o == e) break;
			const bool cold = m.vls && m.stage == 0; const float len = cold ? 30.0f + m.spd * 0.25f : 50.0f + m.spd * 0.35f, w = cold ? 7.0f : m.big ? 4.0f : 1.6f;
			const Vector3 x = m.fwd * len, y = (std::fabs(m.fwd.y) < 0.99f ? Vector3(0, 1, 0) : Vector3(1, 0, 0)) * w, c = m.pos - m.fwd * (len * 0.5f); const Color q = cold ? Color(0.85f, 0.87f, 0.92f) : Color(1.0f, 0.65f, 0.3f);
			const float t[16] = { x.x, y.x, 0, c.x, x.y, y.y, 0, c.y, x.z, y.z, 1, c.z, q.r, q.g, q.b, q.a };
			std::copy(t, t + 16, o); o += 16;
		}
		std::fill(o, e, 0.0f); return r;
	}
	// 鏡頭附近的飛彈（煙霧發射器用）：最近的 16 枚，每筆 [距離, 位置, 大型?, 陣營]
	Array near_missiles(Vector3 eye, float range) {
		std::vector<std::pair<float, int>> v; for (int i = 0; i < (int)msl.size(); i++) { const float d = msl[i].pos.distance_to(eye); if (d < range) v.push_back({ d, i }); }
		std::sort(v.begin(), v.end()); Array out; for (int i = 0; i < (int)v.size() && i < 16; i++) { const Missile &m = msl[v[i].second]; Array h; h.push_back(v[i].first); h.push_back(m.pos); h.push_back(m.big); h.push_back(m.side); out.push_back(h); }
		return out;
	}

	// 艦隊姿態：依艦種順序排好，每艘 16 個值（格式同 vgeo.gd 的 push）。回傳 [資料, 各艦種起點, 各艦種數量, 總數]
	Array pack_ships(int min_rows, int max_rows) {
		const int K = (int)kinds.size(); PackedInt32Array first, num; first.resize(K); num.resize(K);
		std::vector<int> cnt(K, 0), at(K, 0); const float *p = ships.data();
		auto vis = [&](int i) { const float *q = p + i * F; return !dead[i] && q[13] > 0.5f && q[9] >= 0.0f && (int)q[9] < K; };
		for (int i = 0; i < n_ships; i++) if (vis(i)) cnt[(int)p[i * F + 9]]++;
		int tot = 0; for (int k = 0; k < K; k++) { cnt[k] = std::min(cnt[k], max_rows - tot); at[k] = tot; first[k] = tot; num[k] = cnt[k]; tot += cnt[k]; }
		PackedFloat32Array r; r.resize(std::max(tot, min_rows) * 16); float *o = r.ptrw(); std::fill(o, o + r.size(), 0.0f);
		for (int i = 0; i < n_ships; i++) {
			if (!vis(i)) continue;
			const float *q = p + i * F; const int k = (int)q[9]; if (at[k] >= first[k] + num[k]) continue;
			const float s = kinds[k].sc * q[7]; Vector3 X, Y, Z;
			if (i == over_slot) { X = over_b.get_column(0); Y = over_b.get_column(1); Z = over_b.get_column(2); }
			else {
				const float cy = std::cos(q[4]), sn = std::sin(q[4]), cp = std::cos(q[5]), sp = std::sin(q[5]);
				X = Vector3(cy, 0, -sn); Y = Vector3(-sn * sp, cp, -cy * sp); Z = Vector3(sn * cp, sp, cy * cp);
				if (q[6] != 0.0f) { const float cr = std::cos(q[6]), sr = std::sin(q[6]); const Vector3 x2 = X * cr + Y * sr, y2 = Y * cr - X * sr; X = x2; Y = y2; }
			}
			X *= s; Y *= s; Z *= s; const Vector3 &c = kinds[k].cen, t = Vector3(q[0], q[1], q[2]) - (X * c.x + Y * c.y + Z * c.z);
			const float m[16] = { X.x, Y.x, Z.x, t.x, X.y, Y.y, Z.y, t.y, X.z, Y.z, Z.z, t.z, s, q[10], q[11], q[12] };
			std::copy(m, m + 16, o + at[k]++ * 16);
		}
		Array out; out.push_back(r); out.push_back(first); out.push_back(num); out.push_back(tot); return out;
	}
};

static void init(ModuleInitializationLevel l) { if (l == MODULE_INITIALIZATION_LEVEL_SCENE) { GDREGISTER_CLASS(BattleCore); GDREGISTER_CLASS(rift::RiftCore); } }
static void fini(ModuleInitializationLevel) {}
extern "C" GDExtensionBool GDE_EXPORT battle_core_init(GDExtensionInterfaceGetProcAddress a, const GDExtensionClassLibraryPtr l, GDExtensionInitialization *r) {
	GDExtensionBinding::InitObject o(a, l, r); o.register_initializer(init); o.register_terminator(fini); o.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE); return o.init();
}
