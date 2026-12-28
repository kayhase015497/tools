/* sw-pov.js — v3 build 33：駕駛員的「頭」
 *
 * 頭部是一顆掛在彈簧上的質量：加速被壓向椅背、急停往前傾、轉彎時頭略落後於機身。
 * 輸出 POV.pos（公尺，機身座標：+X 左、+Y 上、+Z 前）與 POV.rot（俯仰／偏航／滾轉，弧度），主相機與座艙相機共用。
 * 三個強度（頭部晃動／震動／視野拉伸）存在瀏覽器；全部歸零＝固定鏡頭。 */
'use strict';
const POV = {
  k: 1, shakeK: 1, fovK: 1,
  p: [0, 0, 0], pv: [0, 0, 0], r: [0, 0, 0], rv: [0, 0, 0], a: new THREE.Vector3(), lastV: new THREE.Vector3(), lastShip: null,
  pos: new THREE.Vector3(), rot: new THREE.Euler(0, 0, 0, 'YXZ'), q: new THREE.Quaternion(), look: { y: 0, p: 0 }, lookT: { y: 0, p: 0 }, free: false, mx: 0, my: 0, lean: 0, leanT: 0, roll: 0, ext: new THREE.Vector3(), gaze: { y: 0, p: 0 }, g: 0, t: 0, extA: new THREE.Vector3(), rumble: 0
};
for (const [key, prop] of [['head', 'k'], ['shake', 'shakeK'], ['fov', 'fovK']]) { try { const v = parseFloat(localStorage.getItem('sw-pov-' + key)); if (v >= 0 && v <= 1.5) POV[prop] = v; } catch (e) {} }
/* 平滑噪聲（取代逐幀亂數，不會有高頻抖動） */
function povNoise(t, s) { return (Math.sin(t * 1.0 + s * 12.9) + Math.sin(t * 2.13 + s * 4.1) * 0.6 + Math.sin(t * 3.71 + s * 7.7) * 0.35) / 1.95; }
const softLim = (v, m) => m * Math.tanh(v / m);
function povReset() { for (let i = 0; i < 3; i++) POV.p[i] = POV.pv[i] = POV.r[i] = POV.rv[i] = 0; POV.a.set(0, 0, 0); POV.extA.set(0, 0, 0); POV.g = 0; }
/* 駕駛員的呼吸與結構聲：高 G 或重傷時聽得到喘息，G 力突變時艙體吱嘎 */
const BODY = { br: 2, i: 0, cr: 0, g0: 0 };
function povSounds(dt) {
  if (DYING.on) return;   // 被擊毀的演出有自己的呼吸聲，不可疊在一起
  const P = player, low = 1 - clamp(P.hull / P.hullMax / .4, 0, 1), st = clamp((POV.g - 3.5) / 5, 0, 1) + low * .8 + (LAUNCH.on && LAUNCH.st === 'shoot' ? .7 : 0); BODY.br -= dt * (1 + st * .8);
  if (st > .15 && BODY.br < 0) { BODY.br = lerp(2.1, 1.15, clamp(st, 0, 1)); FPVAudio.play('breath', { vol: .35 + .4 * Math.min(1, st), wet: .05, max: 1 }); }
  BODY.cr -= dt; if (Math.abs(POV.g - BODY.g0) > 2.6 && BODY.cr < 0) { BODY.cr = rnd(1.2, 2.4); FPVAudio.play('creak', { vol: clamp(.25 + POV.g * .04, 0, .7), wet: .08, max: 1 }); } BODY.g0 += (POV.g - BODY.g0) * Math.min(1, dt * 1.2);
  for (let i = 0; i < shots.length; i++) { const b = shots[i]; if (b.side !== 'e' || b.nm || b.homing) continue; const dx = b.x - P.pos.x, dy = b.y - P.pos.y, dz = b.z - P.pos.z; if (dx * dx + dy * dy + dz * dz < 2500) { b.nm = 1; FPVAudio.play('near_miss', { pos: b, vol: .8, ref: 60, delay: false, wet: .05, max: 1 }); } }   // 擦身而過的曳光
}
/* 外力衝擊：機身座標的速度增量（中彈、夾具鎖定、離軌） */
function povKick(x, y, z, rp, ry, rr) { POV.pv[0] += x; POV.pv[1] += y; POV.pv[2] += z; POV.rv[0] += rp || 0; POV.rv[1] += ry || 0; POV.rv[2] += rr || 0; }
/* 按住中鍵轉頭、滾輪前傾、視線微微偏向鎖定目標 */
function povLook(dt) {
  if (DYING.on) return; const L_ = POV.look, T_ = POV.lookT; if (POV.free) { T_.y = clamp(T_.y - POV.mx * 0.0032, -2.2, 2.2); T_.p = clamp(T_.p + POV.my * 0.0032, -1.05, 1.0); } else T_.y = T_.p = 0; POV.mx = POV.my = 0;
  const a = 1 - Math.exp(-dt * (POV.free ? 18 : 7)); L_.y += (T_.y - L_.y) * a; L_.p += (T_.p - L_.p) * a; POV.lean += (POV.leanT * 0.15 - POV.lean) * (1 - Math.exp(-dt * 8));
  let gy = 0, gp = 0; const e = player.target; if (e && !e.dead && !POV.free && !LAUNCH.on) { V.set(e.x - player.pos.x, e.y - player.pos.y, e.z - player.pos.z).applyQuaternion(QT.copy(player.q).invert()); const l = V.length() || 1; if (V.z > 0) { gy = softLim(Math.atan2(V.x, V.z), 0.10) * 0.45; gp = -softLim(Math.asin(V.y / l), 0.08) * 0.45; } } const b = (1 - Math.exp(-dt * 2.5)); POV.gaze.y += (gy * POV.k - POV.gaze.y) * b; POV.gaze.p += (gp * POV.k - POV.gaze.p) * b;
}
/* q＝機身姿態、vel＝世界速度、w＝機身角速度 */
function povUpdate(dt, q, vel, w, ship) {
  if (dt > 0 && !G.paused) povSounds(dt);
  if (!(dt > 0)) dt = 0.001; dt = Math.min(dt, 0.05); POV.t += dt;
  if (POV.lastShip !== ship) { POV.lastShip = ship; POV.lastV.copy(vel); povReset(); }
  V.copy(vel).sub(POV.lastV).divideScalar(dt); POV.lastV.copy(vel); if (V.length() > 900) V.set(0, 0, 0);   // 瞬移不算
  V.applyQuaternion(QT.copy(q).invert()); POV.a.lerp(V, 1 - Math.exp(-dt * 14)); const ax = POV.a.x + POV.extA.x, ay = POV.a.y + POV.extA.y, az = POV.a.z + POV.extA.z;
  POV.g += (Math.hypot(ax, ay, az) / 9.8 + Math.hypot(w.x, w.y) * vel.length() / 9.8 * 0.3 - POV.g) * Math.min(1, dt * 3);
  const tp = [-ax * 0.00030, -ay * 0.00026, -az * 0.00036], tr = [w.x * 0.030 + az * 0.00012, w.y * 0.036, w.z * 0.022 - w.y * 0.018];   // 目標偏移：慣性力方向相反；轉向時視線略往機頭轉的反向落後
  const n = Math.max(1, Math.ceil(dt / 0.012)), h = dt / n;
  for (let s = 0; s < n; s++) for (let i = 0; i < 3; i++) {
    POV.pv[i] += ((tp[i] - POV.p[i]) * 90 - POV.pv[i] * 13) * h; POV.p[i] += POV.pv[i] * h;
    POV.rv[i] += ((-tr[i] - POV.r[i]) * 110 - POV.rv[i] * 15) * h; POV.r[i] += POV.rv[i] * h;
  }
  const K = POV.k, tm = Math.min(1, cam.shake), sh = (tm * tm * 0.7 + tm * 0.3) * POV.shakeK, rb = POV.rumble * POV.shakeK, t = POV.t;
  const nz = (s, f) => povNoise(t * f, s);
  POV.pos.set(softLim(POV.p[0], 0.07) * K + nz(1, 34) * sh * 0.022 + nz(4, 71) * rb * 0.0028, softLim(POV.p[1], 0.06) * K + nz(2, 31) * sh * 0.022 + nz(5, 77) * rb * 0.0034 + Math.sin(t * (1.5 + Math.min(2, POV.g * 0.2))) * (0.0016 + Math.min(0.004, POV.g * 0.0004)) * K, softLim(POV.p[2], 0.10) * K + nz(3, 29) * sh * 0.015 + POV.lean);
  POV.rot.set(softLim(POV.r[0], 0.075) * K + nz(6, 27) * sh * 0.018 + nz(8, 63) * rb * 0.0011 + POV.look.p + POV.gaze.p, softLim(POV.r[1], 0.085) * K + nz(7, 25) * sh * 0.018 + POV.look.y + POV.gaze.y, softLim(POV.r[2], 0.09) * K + nz(9, 23) * sh * 0.022 + POV.roll);
  POV.pos.add(POV.ext); POV.q.setFromEuler(POV.rot);
}
const POV_FLIP = new THREE.Quaternion().setFromAxisAngle(AXY, Math.PI), _pq = new THREE.Quaternion();
/* 把頭部姿態套到「主相機（世界）」與「座艙相機（機身座標）」。eye＝世界座標的眼睛基準點 */
function povApply(q, eye) {
  if (DYING.on && DYING.free) { driftCamera(); return; }   // 被拋出艙外、在太空中漂流
  camera.position.copy(POV.pos).applyQuaternion(q).add(eye); camera.quaternion.copy(q).multiply(POV.q).multiply(POV_FLIP);
  if (DYING.on && DYING.out) { camera.up.set(0, 1, 0).applyQuaternion(q).applyAxisAngle(_nv.set(0, 0, 1).applyQuaternion(q), DYING.t * 0.5); camera.lookAt(player.pos); }
  cockCam.position.copy(CABIN.eye).add(POV.pos); cockCam.quaternion.copy(POV.q).multiply(POV_FLIP);
}
/* 機頭指向的螢幕位置（準星跟著機身，不跟著頭） */
const _nv = new THREE.Vector3();
function noseScreen() { if (cam.mode !== 'cockpit') return { x: W / 2, y: H / 2, ok: true }; _nv.set(0, 0, 1).applyQuaternion(player.q).multiplyScalar(3000).add(camera.position); return toScreen(_nv.x, _nv.y, _nv.z); }

const POV_STR = { en: ['Head motion', 'Shake', 'FOV stretch', 'Reduce motion'], zh: ['頭部晃動', '震動', '視野拉伸', '減少暈眩'], ja: ['頭の揺れ', '振動', '視野の伸び', '酔い軽減'], ko: ['머리 흔들림', '진동', '시야 확장', '멀미 감소'] };
for (const l in POV_STR) POV_STR[l].forEach((t, i) => { STR[l]['pov' + i] = t; });
const POV_KEYS = { en: '<b>MMB</b> look around · <b>Wheel</b> lean in', zh: '<b>中鍵</b> 轉頭環顧　<b>滾輪</b> 前傾', ja: '<b>中ボタン</b> 見回す · <b>ホイール</b> 前のめり', ko: '<b>가운데 버튼</b> 둘러보기 · <b>휠</b> 앞으로 숙이기' };
for (const l in POV_KEYS) STR[l].keysPilot.push(POV_KEYS[l]);
