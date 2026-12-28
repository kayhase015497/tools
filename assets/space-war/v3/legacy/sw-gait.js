/* sw-gait.js — v3 build 87：第一人稱走路與跑步的步態（純計算，不碰 THREE；測試 tools-src/test/space-war/gait.js 直接載入）
 *
 * 一個步態週期＝左右各一步。所有東西（腳、骨盆、軀幹、手臂、鏡頭起伏、腳步聲）共用同一個相位 ph，不各算各的。
 * 腳：著地後釘在世界座標不動，離地才往預測落點擺；膝蓋由踝與髖反推。手臂：肩→肘→腕依序延遲，與同側腿反相。
 * 座標：x 左、y 上、z 前（偏航 0 時）；偏航 a 的前方＝(sin a, cos a)，左方＝(cos a, -sin a)。
 * Godot 版是 godot/scripts/gait.gd，公式要一起改。 */
'use strict';
const GAIT = {
  HIP: .92, THIGH: .42, SHIN: .42, ANK: .08, HIPX: .095, PZ: -.10, BALL: .13, HEEL: .07, ARM_U: .31, ARM_F: .27, TAU: Math.PI * 2,
  // 關節上限（弧度）：膝 0～140 度、肘 5～130 度、肩後伸 50／前舉 60 度、腕 20 度
  LIM: { knee: 2.45, elbow: [.09, 2.27], shoulder: [-.87, 1.05], wrist: .35 },
  make() { const foot = (g) => ({ g, x: 0, z: 0, h: 0, pitch: 0, yaw: 0, down: true, s: 0, f0: 0, fx: 0, fz: 0, fy: 0, fp: 0, knee: 0, gap: 0, a: [0, 0, 0], k: [0, 0, 0], hip: [0, 0, 0], toe: 0 }); return { ph: 0, amp: 0, v: 0, moving: false, body: 0, sx: 0, sz: 0, still: 9, first: true, L: foot(1), R: foot(-1), strikes: 0, soft: 0, up: 0, side: 0, pitch: 0, look: 0, roll: 0, pelvisY: 0, pelvisYaw: 0, torsoYaw: 0, lean: 0, arm: { L: {}, R: {} }, t: 0 }; },
  mix: (a, b, k) => a + (b - a) * k, cl: (x, a, b) => Math.min(b, Math.max(a, x)), sm(x) { x = Math.min(1, Math.max(0, x)); return x * x * (3 - 2 * x); }, frac: (x) => x - Math.floor(x), wrap: (a) => Math.atan2(Math.sin(a), Math.cos(a)),
  /* 一步的長度（公尺）：走 2.1 m/s ≈ 0.87、跑 5.6 m/s ≈ 2.0 → 每分鐘約 146／168 步 */
  stepLen: (v, run, back) => (GAIT.mix(.34 + .25 * v, .35 + .295 * v, run)) * (back ? .85 : 1),
  duty: (run) => GAIT.mix(.60, .28, run),   // 一個週期裡腳踩在地上的比例；跑步小於 0.5＝有騰空期
  place(g, F, x, z, yaw) { const c = Math.cos(yaw), s = Math.sin(yaw), w = GAIT.HIPX * F.g * 1.1; F.x = x + c * w + s * GAIT.PZ; F.z = z - s * w + c * GAIT.PZ; F.yaw = yaw + F.g * .10; F.h = F.pitch = 0; F.down = true; F.s = 0; },
  /* x,z＝眼睛正下方；yaw＝視線偏航；vx,vz＝速度；run 0..1 */
  step(g, dt, x, z, yaw, vx, vz, run) {
    const G = GAIT, v = Math.hypot(vx, vz), mv = v > (g.moving ? .16 : .24); g.t += dt; g.v = v; g.strikes = g.soft = 0;
    if (g.first) { g.first = false; g.body = yaw; G.place(g, g.L, x, z, yaw); G.place(g, g.R, x, z, yaw); }
    // 身體跟著視線轉，但慢半拍（最多差 0.3 弧度），手臂才有慣性
    const lag = G.wrap(yaw - g.body); g.body += lag * (1 - Math.exp(-dt * 11)); const l2 = G.wrap(yaw - g.body); if (Math.abs(l2) > .3) g.body += l2 - .3 * Math.sign(l2); const b = g.body, sb = Math.sin(b), cb = Math.cos(b);
    g.amp += (G.cl(v / 1.5, 0, 1) - g.amp) * (1 - Math.exp(-dt * 7)); const ux = v > .01 ? vx / v : sb, uz = v > .01 ? vz / v : cb, fw = ux * sb + uz * cb, B = G.duty(run), rate = Math.max(1.2, v / G.stepLen(v, run, fw < -.3)), T = 2 / rate, ahead = Math.min(v * B * T * G.mix(.50, .42, G.cl(fw, 0, 1)), G.mix(.42, .37, run));
    const hipAt = (F) => { const w = G.HIPX * F.g; return [x + cb * w + sb * G.PZ, z - sb * w + cb * G.PZ]; };
    if (mv && !g.moving) {   // 起步：正在擺的那隻腳接著擺；都站著就讓落在後面的那隻先走
      const sw = !g.L.down ? g.L : !g.R.down ? g.R : ((g.L.x - g.R.x) * ux + (g.L.z - g.R.z) * uz > .02 ? g.R : g.L), f = B + (1 - B) * (sw.down ? 0 : sw.s); g.ph = G.frac(f + (sw === g.L ? 0 : .5)); }
    g.moving = mv; if (mv) { g.ph = G.frac(g.ph + dt / T); g.still = 0; } else g.still += dt;
    for (const F of [g.L, g.R]) {
      const o = F.g > 0 ? g.R : g.L, f = G.frac(g.ph + (F.g > 0 ? 0 : .5)), hp = hipAt(F), pOff = fw > 0 ? G.mix(.50, 1.08, fw) : G.mix(.50, -.50, -fw), pOn = fw > 0 ? -.28 * fw * (1 - run * .8) : -.26 * fw;
      if (F.down) {
        const wx = hp[0] + cb * F.g * .012, wz = hp[1] - sb * F.g * .012, off = Math.hypot(F.x - wx, F.z - wz), tw = Math.abs(G.wrap(F.yaw - F.g * .10 - b));
        const go = mv ? (f >= B && f < B + .22) || (f < B && f > .06 && (F.x - hp[0]) * ux + (F.z - hp[1]) * uz < -G.mix(.40, .62, Math.max(fw, 0)) - run * .04 && (o.down || run > .3)) || (f > .06 && f < B && F.gap > .035) : o.down && g.still > .05 && (off > .10 || tw > .5) && off + tw >= Math.hypot(o.x - (hipAt(o)[0] + cb * o.g * .012), o.z - (hipAt(o)[1] - sb * o.g * .012)) + Math.abs(G.wrap(o.yaw - o.g * .10 - b)) - 1e-6;
        if (mv) { const q = G.cl(f / B, 0, 1); if (f < B) { const on = F.pitch, tgt = q < .5 ? 0 : pOff * Math.pow((q - .5) / .5, 1.6); F.pitch = q < .5 ? on * Math.exp(-dt * 22) : tgt + (on - tgt) * Math.exp(-dt * 40); } } else F.pitch *= Math.exp(-dt * 14);
        if (go) { F.down = false; F.s = 0; F.f0 = mv ? f : -1; F.fx = F.x - hp[0]; F.fz = F.z - hp[1]; F.fy = F.yaw; F.fp = F.pitch; F.lift = mv ? G.mix(.055, .26, run) * g.amp + .02 : .05; }
      }
      if (!F.down) {
        const ds = mv ? dt / T / Math.max(.05, F.f0 >= 0 ? 1 - F.f0 : 1 - B) : dt / .30; F.s = Math.min(1, F.s + ds); const s = F.s, w = F.g * (mv ? -run * .045 : .012), tx = (mv ? ux * ahead : 0) + cb * w, tz = (mv ? uz * ahead : 0) - sb * w, m = mv ? -Math.min(.30 * v * (1 - B) * T, .22) : 0;
        // 相對髖部的曲線（起訖都帶一點向後的速度）：腿先在身後收起、再往前甩、落地前微微回收
        const s2 = s * s, s3 = s2 * s, h1 = 3 * s2 - 2 * s3, hm = 2 * s3 - 3 * s2 + s; F.x = hp[0] + G.mix(F.fx, tx, h1) + ux * m * hm; F.z = hp[1] + G.mix(F.fz, tz, h1) + uz * m * hm; F.yaw = F.fy + G.wrap(b + F.g * .10 - F.fy) * G.sm(s); const u = Math.pow(s, G.mix(.85, .72, run)); F.h = F.lift * Math.sin(Math.PI * u); F.pitch = G.mix(F.fp, mv ? pOn : 0, G.sm(s * 1.08)) + run * .55 * Math.sin(Math.PI * G.cl(s * 1.6, 0, 1)) * Math.max(fw, 0);
        if (s >= 1) { F.down = true; F.h = 0; F.f0 = 0; if (mv) g.strikes++; else g.soft++; }
      }
    }
    // 鏡頭：走路時兩腳著地最低、單腳站立最高；跑步相反（騰空最高）。側移偏向支撐腳。視線微幅反向補償，讓遠處的東西保持穩定
    const P2 = G.TAU, A = g.amp, lagH = G.mix(.03, .10, run); g.up = -Math.cos(2 * P2 * (g.ph - lagH)) * G.mix(.013, .024, run) * A; g.side = Math.sin(P2 * (g.ph - .02)) * G.mix(.011, .008, run) * A; g.pitch = g.up * .16; g.look = -g.side * .16; g.roll = -g.side * .22;
    // 骨盆往前擺的腿那側轉，胸口反轉抵消；跑步前傾
    g.pelvisYaw = -Math.cos(P2 * g.ph) * G.mix(.085, .12, run) * A * Math.max(0, fw); g.torsoYaw = Math.cos(P2 * (g.ph - .03)) * G.mix(.07, .13, run) * A * Math.max(.3, fw); g.lean += ((G.mix(.03, .15, run) * A * fw) - g.lean) * (1 - Math.exp(-dt * 8));
    // 骨盆高度：兩腳都搆得到地為止
    const pc = Math.cos(b + g.pelvisYaw), ps = Math.sin(b + g.pelvisYaw), leg = G.THIGH + G.SHIN - .012; let hy = G.HIP - G.mix(.012, .045, run) * A + g.up;
    for (const F of [g.L, g.R]) {
      const w = G.HIPX * F.g; F.hip[0] = x + sb * G.PZ + pc * w; F.hip[2] = z + cb * G.PZ - ps * w; let pt = F.pitch;
      const ank = (p) => { const piv = p > 0 ? G.BALL : -G.HEEL, c = Math.cos(p), s = Math.sin(p), r = piv - piv * c + G.ANK * s, h = F.h + G.ANK * c + piv * s; return [F.x + Math.sin(F.yaw) * r, h, F.z + Math.cos(F.yaw) * r]; };
      F.a = ank(pt); F.toe = pt; if (F.down) { const d = Math.hypot(F.a[0] - F.hip[0], F.a[2] - F.hip[2]), top = F.a[1] + Math.sqrt(Math.max(.16, leg * leg - d * d)); hy = Math.min(hy, top); }
    }
    hy = Math.max(hy, G.HIP - .12); g.pelvisY = g.t < .05 ? hy : g.pelvisY + (hy - g.pelvisY) * (1 - Math.exp(-dt * 30));
    for (const F of [g.L, g.R]) { F.hip[1] = g.pelvisY; G.leg(F, b); }
    // 手臂：同側腿著地時在後。肩 → 肘（慢 4%）→ 腕（慢 8%）
    const side = 1 - .55 * Math.abs(ux * cb - uz * sb), br = Math.sin(g.t * 1.5) * .010;
    for (const k of ['L', 'R']) {
      const q = g.arm[k], sg = k === 'L' ? 1 : -1, c = (d) => -sg * Math.cos(P2 * (g.ph - .02 - d)) * A * side * (fw < -.3 ? .6 : 1), cs = c(0), ce = c(.04), cw = c(.08), L = G.LIM;
      q.sh = G.cl(G.mix(.04 + br, G.mix(-.03, -.12, run), A) + cs * G.mix(.30, .58, run), ...L.shoulder); q.el = G.cl(G.mix(.30, G.mix(.42, 1.62, run), A) + ce * G.mix(.17, .24, run), ...L.elbow); q.wr = G.cl(-cw * G.mix(.12, .08, run) + .06, -L.wrist, L.wrist); q.out = G.mix(.10, .16, run); q.inn = G.mix(.06, .30 + .14 * ce, run); q.run = run * A;
    }
    return g;
  },
  /* 髖、踝 → 膝（往前彎）；腿長不夠時只把踝往髖拉，不拉長骨頭 */
  leg(F, b) {
    const G = GAIT, dx = F.a[0] - F.hip[0], dy = F.a[1] - F.hip[1], dz = F.a[2] - F.hip[2]; let d = Math.hypot(dx, dy, dz); F.gap = Math.max(0, d - (G.THIGH + G.SHIN - .002)); const M = G.THIGH + G.SHIN - .002, w = .02, m = d > M - w ? M - w * Math.exp(-(d - M + w) / w) : d, n = [dx / d, dy / d, dz / d]; if (m < d) F.a = [F.hip[0] + n[0] * m, F.hip[1] + n[1] * m, F.hip[2] + n[2] * m]; d = m;
    const a = G.cl((G.THIGH * G.THIGH + d * d - G.SHIN * G.SHIN) / (2 * G.THIGH * d), -1, 1), y = b * .5 + (b + G.wrap(F.yaw - b)) * .5, f = [Math.sin(y), 0, Math.cos(y)], k = f[0] * n[0] + f[2] * n[2]; let p = [f[0] - n[0] * k, -n[1] * k, f[2] - n[2] * k]; const l = Math.hypot(...p) || 1, r = G.THIGH * Math.sqrt(1 - a * a);
    F.k = [F.hip[0] + n[0] * G.THIGH * a + p[0] / l * r, F.hip[1] + n[1] * G.THIGH * a + p[1] / l * r, F.hip[2] + n[2] * G.THIGH * a + p[2] / l * r]; F.knee = Math.PI - Math.acos(G.cl((G.THIGH * G.THIGH + G.SHIN * G.SHIN - d * d) / (2 * G.THIGH * G.SHIN), -1, 1));
  }
};
if (typeof module !== 'undefined') module.exports = GAIT;
