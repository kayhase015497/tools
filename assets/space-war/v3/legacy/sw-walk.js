/* sw-walk.js — v3 build 41：離開座位（F 鍵）
 *
 * bay：停妥後爬下戰機，在整備區走動、跑步，並可互動（換機、戰況桌、出擊控制台）。
 * cabin：飛行與戰鬥中也能起身，走進座椅後方的小艙；戰機保持航向，但不能操作任何東西，敵人照樣會打你。
 * 位置：bay 用軌道座標、cabin 用近身座標（眼睛基準點為原點）。碰撞是手寫的方塊與圓柱。 */
'use strict';
const WALK = { on: false, mode: '', st: '', t: 0, p: new THREE.Vector3(), n: new THREE.Vector3(), yaw: 0, pitch: 0, vx: 0, vz: 0, run: 0, hot: null, g: GAIT.make(), hw: 0 };
/* build 87：站姿的身體與雙腿（低頭看得到）。腳踩在哪由 sw-gait.js 決定，這裡只負責擺位 */
const WALKER = { g: null, n: {} };
function walkerInit() { return CABIN.load('walker_v3.glb', null, { shadow: true }).then((r) => { WALKER.g = r.scene; WALKER.n = r.nodes; for (const k in r.nodes) { const n = r.nodes[k]; if (/^(Torso|Pelvis|(Thigh|Shin|Foot)_[LR])$/.test(k)) { n.removeFromParent(); WALKER.g.add(n); n.matrixAutoUpdate = false; shadowProxy(n, []); } } r.scene.visible = false; cockScene.add(r.scene); }).catch((e) => console.warn('身體模型載入失敗', e)); }
const EYE_H = 1.68, BAY_BOX = [   // [x0, x1, z0, z1]：軌道座標
  [-14.5, -12.9, -303.8, -302.2], [12.9, 15.0, -303.8, -302.2], [-14.5, -12.9, -333.8, -332.2], [12.9, 15.0, -333.8, -332.2],
  [-34.4, -31.6, -303.4, -297.6], [-31.4, -29.0, -301.6, -298.4], [31.5, 34.5, -354.5, -351.5], [28.7, 31.3, -355.3, -352.7], [-15.2, -11.8, -355.2, -352.8], [12.8, 15.2, -356.2, -353.8],
  [-24.6, -23.4, -354.6, -353.4], [-8.6, -7.4, -354.6, -353.4], [7.4, 8.6, -354.6, -353.4], [23.4, 24.6, -354.6, -353.4],
  [-24.8, -21.2, -341, -335], [21.2, 24.8, -341, -335], [-24.8, -21.2, -315, -309], [21.2, 24.8, -315, -309],   // 後面是飛行員區與窗邊花槽（build 83）
  [35.2, 37.6, -301.0, -291.0], [21.6, 29.6, -300.6, -298.4], [21.4, 23.2, -298.4, -297.0], [28.0, 29.8, -298.4, -297.0], [24.3, 26.9, -297.4, -294.8], [17.6, 19.6, -298.6, -293.8], [32.3, 34.1, -300.6, -299.4], [20.1, 21.9, -300.8, -299.6], [34.2, 36.4, -341.0, -309.0]];
const BAY_CYL = [[-22, -297.5, 2.75]];
const bayFloorY = (x, z) => RAIL.bayFloor + (Math.abs(x) < 9.8 && Math.abs(z + 318) < 13.5 ? .51 : 0);
function walkStart() {
  const L = LAUNCH, P = player; if (WALK.on || P.dead || DYING.on || cam.mode !== 'cockpit' || !HANDS.ready) return false; const bay = L.on; if (bay && L.st !== 'parked') return false; if (!bay && (!CABIN.aft || G.doom > 0)) return false;
  Object.assign(WALK, { on: true, mode: bay ? 'bay' : 'cabin', st: 'rise', t: 0, yaw: 0, pitch: 0, vx: 0, vz: 0, run: 0, hot: null, g: GAIT.make(), hw: 0 }); LAND.req = LAND.auto = false; input.lmb = input.rmb = false; POV.free = false; HANDS.acts.length = 0; cockScene.add(HANDS.root); FPVAudio.play('harness', { vol: .9, wet: .05 }); if (bay) { FPVAudio.play('canopy', { vol: .9, wet: .1, extra: .35 }); if (!CABIN.ladder.parent || CABIN.ladder.parent !== cockScene) cockScene.add(CABIN.ladder); CABIN.ladder.position.set(1.02, -.12, .35); CABIN.ladder.rotation.y = Math.PI / 2; } return true;
}
function walkEnd() { if (!WALK.on) return; WALK.on = false; cockRoot.add(HANDS.root); HANDS.root.position.set(0, 0, 0); HANDS.root.quaternion.identity(); HANDS.shoulder = null; for (const k of ['L', 'R']) HANDS.side[k].pv = null; if (WALKER.g) WALKER.g.visible = false; if (CABIN.ladder) CABIN.ladder.visible = false; if (HOLO.g) HOLO.g.visible = false; launchMe(false); povReset(); }
/* 起身／坐下的路徑（近身座標）：[時間比例, x, y, z, 偏航, 俯仰] */
const PATH_BAY = [[0, 0, 0, 0, 0, 0], [.22, 0, .30, -.06, .25, .30], [.45, .62, .62, .10, .9, .55], [.62, 1.35, .30, .35, -1.45, .55], [.90, 1.75, -2.6, .35, -1.5, .15], [1, 2.3, 0, .35, -1.4, 0]], PATH_CAB = [[0, 0, 0, 0, 0, 0], [.25, 0, .30, .02, .1, .25], [.6, .05, .56, -.62, .9, .35], [1, 0, .52, -1.12, 2.6, .05]];
function walkPath(P_, u, endY) { let i = 0; while (i < P_.length - 2 && u > P_[i + 1][0]) i++; const a = P_[i], b = P_[i + 1], k = smooth(clamp((u - a[0]) / (b[0] - a[0]), 0, 1)), y = (q) => (q === P_[P_.length - 1] && endY != null ? endY : q[2]); return [lerp(a[1], b[1], k), lerp(y(a), y(b), k), lerp(a[3], b[3], k), lerp(a[4], b[4], k), lerp(a[5], b[5], k)]; }
function walkStep(dt) {
  const W_ = WALK, k = input.keys, L = LAUNCH, bay = W_.mode === 'bay'; W_.t += dt; const a = launchAnchor(), ox = -L.x - a.x, oy = -L.y - a.y, oz = -L.z - a.z, floorN = bay ? bayFloorY(2.3, L.z + .35 + a.z) + oy + EYE_H : 0;
  if (W_.st === 'rise' || W_.st === 'sit') {
    const dur = bay ? 3.8 : 1.7, u = clamp(W_.t / dur, 0, 1), q = walkPath(bay ? PATH_BAY : PATH_CAB, W_.st === 'rise' ? u : 1 - u, bay ? floorN : null); W_.n.set(q[0], q[1], q[2]); W_.yaw = q[3]; W_.pitch = q[4]; if (W_.st === 'sit' && W_.s0 && u < .22) { const e = smooth(u / .22); W_.n.lerpVectors(W_.s0, W_.n, e); W_.yaw = W_.y0 + Math.atan2(Math.sin(q[3] - W_.y0), Math.cos(q[3] - W_.y0)) * e; W_.pitch = lerp(W_.p0, q[4], e); } input.mx = input.my = 0; if (bay && Math.floor(W_.t * 3.2) !== Math.floor((W_.t - dt) * 3.2) && u > .55 && u < .95) FPVAudio.play('step', { vol: .5, rate: 1.25, wet: .2 });
    if (u >= 1) { if (W_.st === 'sit') { FPVAudio.play('harness', { vol: .8, wet: .05 }); walkEnd(); return; } W_.st = 'free'; if (bay) W_.p.set(W_.n.x - ox, W_.n.y - oy, W_.n.z - oz); else W_.p.copy(W_.n); }
    return;
  }
  W_.yaw -= input.mx * .0024; W_.pitch = clamp(W_.pitch + input.my * .0024, -1.35, 1.35); input.mx = input.my = 0;
  const f = (k.KeyW ? 1 : 0) - (k.KeyS ? 1 : 0), s = (k.KeyA ? 1 : 0) - (k.KeyD ? 1 : 0), l = Math.hypot(f, s) || 1, run = bay && k.ShiftLeft && f > 0; W_.run += ((run ? 1 : 0) - W_.run) * Math.min(1, dt * 6); const sp = (f || s ? (bay ? lerp(2.1, 5.6, W_.run) : 1.1) : 0), sy = Math.sin(W_.yaw), cy = Math.cos(W_.yaw), tx = (sy * f + cy * s) / l * sp, tz = (cy * f - sy * s) / l * sp, ac = Math.min(1, dt * 9);
  W_.vx += (tx - W_.vx) * ac; W_.vz += (tz - W_.vz) * ac; const p = W_.p; p.x += W_.vx * dt; p.z += W_.vz * dt;
  if (bay) {
    p.x = clamp(p.x, -35.2, 35.9); p.z = clamp(p.z, -358.4, -293.2); const R = .38; for (const b of BAY_BOX) if (p.x > b[0] - R && p.x < b[1] + R && p.z > b[2] - R && p.z < b[3] + R) { const d = [p.x - b[0] + R, b[1] + R - p.x, p.z - b[2] + R, b[3] + R - p.z], m = Math.min(...d), i = d.indexOf(m); if (i === 0) p.x = b[0] - R; else if (i === 1) p.x = b[1] + R; else if (i === 2) p.z = b[2] - R; else p.z = b[3] + R; }
    for (const c of BAY_CYL) walkPush(p, c[0], c[1], c[2]); for (const c of HANGAR.carts) walkPush(p, c.c.position.x, c.c.position.z, 2.1); p.y += (bayFloorY(p.x, p.z) + EYE_H - p.y) * Math.min(1, dt * 12);
  } else { p.z = clamp(p.z, -3.3, -.82); const w = p.z > -1.42 ? .46 : p.z > -2.05 ? .30 : .20; p.x = clamp(p.x, -Math.min(w, .32), w); p.y = .52; }
  const g = GAIT.step(W_.g, dt, p.x, p.z, W_.yaw, W_.vx, W_.vz, W_.run); if (g.strikes || g.soft) FPVAudio.play('step', { vol: (bay ? .45 + W_.run * .3 : .3) * (g.strikes ? 1 : .45), wet: bay ? .25 : .05, rate: 1 + W_.run * .06 });   // 腳步聲＝腳真的著地的那一刻
  if (bay) { const h = L.st0; if (h && G.t - (h.hitT || -9) < .12 && Math.random() < .10) cam.shake = Math.max(cam.shake, rnd(.12, .4)); walkHot(); }
}
function walkPush(p, x, z, r) { const dx = p.x - x, dz = p.z - z, d = Math.hypot(dx, dz); if (d < r && d > 1e-4) { p.x = x + dx / d * r; p.z = z + dz / d * r; } }
const _wq = new THREE.Quaternion(), _we = new THREE.Euler(0, 0, 0, 'YXZ');
function walkCamera(dt) {   // 取代 povApply 的結果：兩台相機一起放到走路的位置
  const W_ = WALK, L = LAUNCH, a = launchAnchor(), free = W_.st === 'free', g = W_.g, am = free ? POV.k : 0, sh = Math.min(1, cam.shake) * POV.shakeK; if (free) { if (W_.mode === 'bay') W_.n.set(W_.p.x - L.x - a.x, W_.p.y - L.y - a.y, W_.p.z - L.z - a.z); else W_.n.copy(W_.p); }
  _we.set(W_.pitch + g.pitch * am + povNoise(POV.t * 23, 3) * sh * .02, W_.yaw + g.look * am + povNoise(POV.t * 21, 5) * sh * .02, g.roll * am); _wq.setFromEuler(_we);
  const c = Math.cos(W_.yaw), s = Math.sin(W_.yaw), nod = free ? Math.max(0, W_.pitch) : 0, fwd = nod * .085 + (free ? g.lean * .25 : 0);   // 低頭時脖子往前彎，眼睛跟著往前
  cockCam.position.set(W_.n.x + c * g.side * am + s * fwd, W_.n.y + g.up * am - nod * nod * .022 + povNoise(POV.t * 1.4, 1) * .002 + povNoise(POV.t * 33, 7) * sh * .03, W_.n.z - s * g.side * am + c * fwd); if (W_.mode === 'cabin') cockCam.position.add(POV.pos); cockCam.quaternion.copy(_wq).multiply(POV_FLIP); camera.position.copy(cockCam.position).add(a).applyQuaternion(player.q).add(player.pos); camera.quaternion.copy(player.q).multiply(cockCam.quaternion);
  // 手臂與身體掛在軀幹上，不跟著低頭抬頭轉
  HANDS.root.position.set(W_.n.x + c * g.side, W_.n.y + g.up, W_.n.z - s * g.side); if (free) _we.set(g.lean * .6, g.body, 0); else _we.set(W_.pitch * .72, W_.yaw, 0); HANDS.root.quaternion.setFromEuler(_we); walkBody();
}
const _w1 = new THREE.Vector3(), _w2 = new THREE.Vector3(), _w3 = new THREE.Vector3(), _w4 = new THREE.Vector3(), _w5 = new THREE.Vector3(), _w6 = new THREE.Vector3();
/* 骨頭：樞紐在 a，-Y 指向 b，+Z 盡量朝 f */
function walkBone(n, a, b, f) { _w4.copy(a).sub(b).normalize(); _w5.crossVectors(_w4, f).normalize(); _w6.crossVectors(_w5, _w4); n.matrix.makeBasis(_w5, _w4, _w6).setPosition(a); n.matrixWorldNeedsUpdate = true; }
function walkBody() {
  const W_ = WALK, B = WALKER.g, N = WALKER.n, g = W_.g; if (!B) return; B.visible = W_.st === 'free' && W_.mode === 'bay' && !g.first; if (!B.visible) return;
  B.position.set(W_.n.x - W_.p.x, W_.n.y - EYE_H, W_.n.z - W_.p.z); const sb = Math.sin(g.body), cb = Math.cos(g.body), at = (x, y, z) => _w1.set(W_.p.x + cb * x + sb * z, y, W_.p.z - sb * x + cb * z);
  const pose = (n, y, yaw, lean, drop) => { _we.set(lean, yaw, 0); n.matrix.makeRotationFromEuler(_we).setPosition(at(g.side, y, GAIT.PZ)); n.matrixWorldNeedsUpdate = true; };
  pose(N.Pelvis, g.pelvisY, g.body + g.pelvisYaw, g.lean * .4); pose(N.Torso, GAIT.HIP + g.up * .5 + (g.pelvisY - GAIT.HIP) * .55, g.body + g.torsoYaw * .6, g.lean * .8);
  for (const k of ['L', 'R']) { const F = g[k], fy = g.body * 1 + GAIT.wrap(F.yaw - g.body) * .5; const H = _w1.set(F.hip[0], F.hip[1], F.hip[2]), K = _w2.set(F.k[0], F.k[1], F.k[2]), f = _w3.set(Math.sin(fy), 0, Math.cos(fy)); walkBone(N['Thigh_' + k], H, K, f); walkBone(N['Shin_' + k], K, _w1.set(F.a[0], F.a[1], F.a[2]), f); _we.set(F.toe, F.yaw, 0); N['Foot_' + k].matrix.makeRotationFromEuler(_we).setPosition(_w1); N['Foot_' + k].matrixWorldNeedsUpdate = true; }
}
function walkVisual() {   // 每幀（frameUpdate）：決定座艙、機外、後艙、全像桌的顯示
  if (CABIN.aft) CABIN.aft.visible = (WALK.on && WALK.mode === 'cabin') || Math.abs(POV.look.y) > .7 || DYING.on; if (!WALK.on) return; const bay = WALK.mode === 'bay';
  if (bay) { const u = WALK.st === 'free' ? 1 : (WALK.st === 'rise' ? 1 : -1) * WALK.t / 3.8 + (WALK.st === 'rise' ? 0 : 1), out = u > .50; if (out) { cockRoot.visible = false; launchMe(true); } CABIN.ladder.visible = out; for (const m of GLASS.meshes) m.visible = false; holoUpdate(); } HANDS.root.visible = true;
}
/* 走路時的手（build 87）：由肩、肘、腕的角度往下推（角度來自步態），不是直接移動手掌。爬梯時雙手扶著兩側扶手 */
const _wd1 = new THREE.Vector3(), _wd2 = new THREE.Vector3(), _wd3 = new THREE.Vector3(), _wcur = new Array(16);
function walkHands(dt) {
  const W_ = WALK, g = W_.g, free = W_.st === 'free', r = free ? g.arm.L.run || 0 : 0; if (!HANDS.shoulder) HANDS.shoulder = V3n(); const S0 = HANDS.shoulder.set(0, free ? .02 + r * .10 : .02, free ? .01 + r * .09 : .02); W_.hw = free ? Math.min(1, W_.hw + dt / .45) : 0;
  const u = free ? 1 : (W_.st === 'rise' ? 1 : -1) * W_.t / (W_.mode === 'bay' ? 3.8 : 1.7) + (W_.st === 'rise' ? 0 : 1), rail = !free && W_.mode === 'bay' ? smooth(clamp((u - .50) / .10, 0, 1)) * (1 - smooth(clamp((u - .88) / .08, 0, 1))) : 0;
  for (const s of ['R', 'L']) {
    const S = HANDS.side[s], sg = s === 'R' ? -1 : 1, q = g.arm[s]; _hs1.splay = 0;
    if (free && q.sh !== undefined) {
      const ty = g.torsoYaw, sx = sg * .205, X = sx * Math.cos(ty) + S0.x, Z = -.05 - sx * Math.sin(ty) + S0.z, Y = -.265 + S0.y, fo = q.sh + q.el; _wd1.set(sg * Math.sin(q.out), -Math.cos(q.sh), Math.sin(q.sh)).normalize(); _wd2.set(-sg * Math.sin(q.inn), -Math.cos(fo), Math.sin(fo)).normalize();
      S.pv = S.pv || V3n(); S.pv.copy(_wd1); _hs1.pos.set(X, Y, Z).addScaledVector(_wd1, GAIT.ARM_U).addScaledVector(_wd2, GAIT.ARM_F); _wd3.set(sg, .10 + .25 * r, .28 * (1 - r)); _wd2.addScaledVector(_wd3, -Math.sin(q.wr)); handQuat(_wd2, _wd3, _hs1.q); for (let i = 0; i < 16; i++) _wcur[i] = lerp(CURL.relax[i], CURL.fist[i], r * .84); _hs1.cur = _wcur;
    } else {
      S.pv = null; freePose(_hs1, sg * .25, -.44, .33, [sg * -.12, -.45, .88], [sg * .95, .25, .1], 'relax');
      if (rail > 0) {   // 雙手順著梯子兩側的扶手往下滑：扶手的位置與斜度同 build_aft.py 的 Ladder
        const p0 = _wd3.copy(_hs1.pos), q0 = _wq.copy(_hs1.q), y = HANDS.root.position.y - .30, yl = y + .12; _iq.copy(HANDS.root.quaternion).invert(); _wd1.set(1.02 + .14 - yl * .1014, y, .35 + sg * .20).sub(HANDS.root.position).applyQuaternion(_iq); _wd2.set(-.1014, 1, 0).normalize().applyQuaternion(_iq);
        const px = p0.x, py = p0.y, pz = p0.z; gripPose(s, _wd1, _wd2, .30, .16, _hs1); _hs1.pos.set(lerp(px, _hs1.pos.x, rail), lerp(py, _hs1.pos.y, rail), lerp(pz, _hs1.pos.z, rail)); _hs1.q.slerpQuaternions(q0, _hs1.q, rail); if (rail > .4) _hs1.cur = CURL.grip;
      }
    }
    const a = free ? 1 - Math.exp(-dt * lerp(9, 60, W_.hw)) : 1 - Math.exp(-dt * lerp(12, 45, rail)); S.pos.lerp(_hs1.pos, a); S.q.slerp(_hs1.q, a); for (let i = 0; i < 16; i++) S.cur[i] += (_hs1.cur[i] - S.cur[i]) * (1 - Math.exp(-dt * 12)); S.splay = 0; solveArm(s, S);
  }
}
/* ── 互動點 ── */
const WALK_STR = {
  en: { rise: 'LEAVING SEAT', seat: '[F] Climb in', mine: 'YOUR FIGHTER', cabSeat: '[F] Back to the seat', ship: (n) => '[E] Take this fighter · ' + n, table: '[E] Command the fleet   [G] Man ship guns', con: '[E] Launch a fighter wing', conCd: 'Wing on the rail…', door: 'BRIDGE — LOCKED', help: 'WASD walk · Shift run · mouse look', cabin: 'The ship holds course. You cannot fly from here.', took: 'Fighter assigned', key: '<b>F</b> leave the seat (walk in the hangar or the aft cabin)' },
  zh: { rise: '離開座位', seat: '[F] 登機', mine: '你的戰機', cabSeat: '[F] 回到座位', ship: (n) => '[E] 改開這架・' + n, table: '[E] 指揮艦隊　[G] 操作艦炮', con: '[E] 派出一隊戰機', conCd: '戰機上軌中…', door: '艦橋——封閉中', help: 'WASD 走動・Shift 跑步・滑鼠環顧', cabin: '戰機保持航向，在這裡無法操作', took: '已換乘', key: '<b>F</b> 離開座位（機庫走動，或進後艙）' },
  ja: { rise: '離席', seat: '[F] 搭乗', mine: '自機', cabSeat: '[F] 席に戻る', ship: (n) => '[E] この機体に乗り換え · ' + n, table: '[E] 艦隊を指揮　[G] 艦砲を操作', con: '[E] 戦闘機隊を発進', conCd: '発進準備中…', door: '艦橋——閉鎖中', help: 'WASD 移動 · Shift 走る · マウスで見回す', cabin: '機体は進路を維持中。ここからは操縦できない', took: '乗り換え完了', key: '<b>F</b> 席を立つ（格納庫・後部区画を歩く）' },
  ko: { rise: '자리에서 일어남', seat: '[F] 탑승', mine: '내 전투기', cabSeat: '[F] 자리로 돌아가기', ship: (n) => '[E] 이 전투기로 교체 · ' + n, table: '[E] 함대 지휘   [G] 함포 조작', con: '[E] 전투기 편대 출격', conCd: '레일 준비 중…', door: '함교 — 폐쇄', help: 'WASD 이동 · Shift 달리기 · 마우스 시점', cabin: '기체는 항로를 유지합니다. 여기서는 조종할 수 없습니다', took: '교체 완료', key: '<b>F</b> 자리에서 일어나기(격납고·후방 선실)' }
};
for (const l in WALK_STR) STR[l].keysPilot.push(WALK_STR[l].key);
let conT = -99;
const HOTS = [
  { x: 0, z: -317, r: 8, near: true, t: (S) => S.seat, f() { walkSit(); FPVAudio.play('canopy', { vol: .8, wet: .1, extra: 1.6 }); } },
  ...[[-23, -338, 'fgt'], [-23, -312, 'ifgt'], [23, -338, 'ifgt'], [23, -312, 'fgt']].map(([x, z, kind]) => ({ x, z, r: 6.5, on: () => player.ship.kind !== kind, t: (S) => S.ship(DEF[kind].name), e() { const s = player.ship; s.kind = kind; s.d = DEF[kind]; launchMe(true); hudNote(WALK_STR[G.lang].took + ' · ' + DEF[kind].name, '#7dffb0'); FPVAudio.lock(true); } })),
  { x: -22, z: -297.5, r: 4.2, t: (S) => S.table, e() { setRole('commander'); }, g() { setRole('gunner'); } },
  ...[[-13.8, -303], [13.8, -303], [-13.8, -333], [13.8, -333]].map(([x, z]) => ({ x, z, r: 2.3, t: (S) => (G.t - conT < 14 ? S.conCd : S.con), e() { if (G.t - conT < 14) return; conT = G.t; FPVAudio.play('switch', { vol: .9 }); FPVAudio.play('klaxon', { vol: .4, extra: .3 }); fx.later(2.2, () => { const h = LAUNCH.home(); if (!h) return; FPVAudio.play('catapult', { vol: .3, wet: .6, cutoff: 700 }); [-29, 29, 0].forEach((q, i) => fx.later(i * .5, () => { if (!h.dead && allies.filter((s) => isFgtKind(s.kind)).length < 60 * FSC()) railFighter(h, q, 5, i % 2 ? 'fgt' : 'ifgt'); })); }); } })),
  { x: 0, z: -292.5, r: 5, t: (S) => S.door }
];
function walkHot() { let best = null, bd = 1e9; const p = WALK.p; for (const h of HOTS) { const d = Math.hypot(p.x - h.x, p.z - h.z); if (d < h.r && d < bd && (!h.on || h.on())) { bd = d; best = h; } } WALK.hot = best; }
function walkSit() { const W_ = WALK; W_.st = 'sit'; W_.t = 0; W_.vx = W_.vz = 0; W_.s0 = W_.n.clone(); W_.y0 = W_.yaw; W_.p0 = W_.pitch; }
function walkKey(code) {
  if (code === 'KeyF') { if (!WALK.on) { if (walkStart()) return true; return false; } if (WALK.st === 'free') { if (WALK.mode === 'bay') { if (WALK.hot && WALK.hot.f) WALK.hot.f(); } else if (WALK.p.z > -1.75) walkSit(); } return true; }
  if (!WALK.on) return false; const h = WALK.hot; if (WALK.st === 'free' && h) { if (code === 'KeyE' && h.e) h.e(); if (code === 'KeyG' && h.g) h.g(); } return code !== 'Tab' && code !== 'KeyP';
}
function drawWalkHud() {
  const S = WALK_STR[G.lang], cx = W / 2, cy = H / 2, bay = WALK.mode === 'bay'; hx.save(); hx.textAlign = 'center'; hx.textBaseline = 'middle'; hx.shadowColor = '#000'; hx.shadowBlur = 5; if (WALK.st === 'free') { hx.fillStyle = 'rgba(220,240,255,.6)'; hx.fillRect(cx - 1, cy - 1, 2.5, 2.5); }
  const t = WALK.st !== 'free' ? '' : bay ? (WALK.hot ? WALK.hot.t(S) : '') : WALK.p.z > -1.75 ? S.cabSeat : ''; if (t) { hx.font = '14px "Space Mono","Noto Sans TC",monospace'; const w = hx.measureText(t).width + 30, y = cy + 90; hx.fillStyle = 'rgba(4,8,16,.72)'; hx.fillRect(cx - w / 2, y - 15, w, 30); hx.strokeStyle = 'rgba(143,230,255,.5)'; hx.strokeRect(cx - w / 2, y - 15, w, 30); hx.fillStyle = '#dff4ff'; hx.fillText(t, cx, y + 1); }
  if (bay && WALK.st === 'free') drawSeatMark(S);
  hx.font = '11px "Space Mono","Noto Sans TC",monospace'; hx.fillStyle = 'rgba(200,220,240,.55)'; hx.fillText(bay ? S.help : S.cabin, cx, H - 26); if (hudMsgT > 0) { hudMsgT -= .016; hx.fillStyle = hudMsgCol; hx.font = '13px "Space Mono"'; hx.fillText(hudMsg, cx, cy + 130); } if (!bay) { bar(18, H - 60, 170, 8, player.shield / player.shieldMax, '#4aa8ff', 'SHIELD'); bar(18, H - 36, 170, 8, player.hull / player.hullMax, player.hull / player.hullMax < .35 ? '#ff4466' : '#7dffb0', 'HULL'); } hx.restore();
}
/* 走遠了也找得到自己的戰機：指向登機位置的標記，出了畫面就貼在邊緣 */
function drawSeatMark(S) {
  const L = LAUNCH, d = Math.hypot(WALK.p.x, WALK.p.z + 317); if (WALK.hot && WALK.hot.near) return; V.set(-L.x, RAIL.bayFloor + 3.4 - L.y, -317 - L.z).applyQuaternion(player.q).add(player.pos); V2.copy(V).sub(camera.position).applyQuaternion(QT.copy(camera.quaternion).invert()); const f = H / 2 / Math.tan(camera.fov * Math.PI / 360), fr = V2.z < -.1; let x = fr ? V2.x / -V2.z * f : Math.sign(V2.x || 1) * 1e4, y = fr ? -V2.y / -V2.z * f : 0; const mx = W / 2 - 90, my = H / 2 - 80, out = !fr || Math.abs(x) > mx || Math.abs(y) > my; x = W / 2 + clamp(x, -mx, mx); y = H / 2 + clamp(y, -my, my);
  hx.fillStyle = '#ffd98a'; hx.font = '12px "Space Mono","Noto Sans TC",monospace'; const a = out ? (x < W / 2 ? '◀ ' : '') : '▼ ', b = out && x >= W / 2 ? ' ▶' : ''; hx.fillText(a + S.mine + ' · ' + Math.round(d) + ' m' + b, x, y);
}
/* ── 戰況桌：即時的立體戰場縮影 ── */
const HOLO = { g: null, m: null, N: 420 };
function holoUpdate() {
  if (!HOLO.g) { HOLO.g = new THREE.Group(); const mat = SW2.cabinMat.holoMat(); HOLO.m = new THREE.InstancedMesh(new THREE.OctahedronGeometry(1, 0), mat, HOLO.N); HOLO.m.instanceColor = new THREE.InstancedBufferAttribute(new Float32Array(HOLO.N * 3), 3); HOLO.m.frustumCulled = false; HOLO.m.renderOrder = 14; HOLO.g.add(HOLO.m); HANGAR.bay.add(HOLO.g); HOLO.g.position.set(-22, RAIL.bayFloor + 2.25, -297.5); }
  HOLO.g.visible = true; HOLO.g.rotation.y = G.t * .05; const h = LAUNCH.st0; if (!h || Math.abs(WALK.p.x + 22) + Math.abs(WALK.p.z + 297.5) > 40) return; let n = 0; let ex = 0, ez = 0, en = 0; for (const s of enemies) if (s.d.hp > 1000) { ex += s.x; ez += s.z; en++; } HOLO.cx = lerp(HOLO.cx == null ? h.x : HOLO.cx, en ? (h.x + ex / en) / 2 : h.x, .05); HOLO.cz = lerp(HOLO.cz == null ? h.z : HOLO.cz, en ? (h.z + ez / en) / 2 : h.z, .05); const K_ = 2.0 / 9500, M_ = new THREE.Matrix4(), C = HOLO.m.instanceColor.array; const put = (s, c) => { if (s.dead || n >= HOLO.N) return; const x = (s.x - HOLO.cx) * K_, y = (s.y - h.y) * K_, z = (s.z - HOLO.cz) * K_; if (x * x + z * z > 4.4) return; const big = s.d.hp > 1000, r = s.kind === 'moon' ? .30 : s.d.cls === 'cap' ? .075 : big ? .042 : .018; M_.makeScale(r * .55, r * .55, r * (big ? 1.7 : 1.2)); M_.premultiply(_hm.makeRotationY(s.h || 0)); M_.setPosition(x, clamp(y, -.8, 1.1), z); HOLO.m.setMatrixAt(n, M_); C[n * 3] = c[0]; C[n * 3 + 1] = c[1]; C[n * 3 + 2] = c[2]; n++; };
  for (const s of allies) put(s, s === h ? [1.6, 1.1, .4] : s.kind === 'moon' ? [.10, .09, .03] : [.22, .85, 1.3]); for (const s of enemies) put(s, [1.5, .22, .35]); HOLO.m.count = n; HOLO.m.instanceMatrix.needsUpdate = true; HOLO.m.instanceColor.needsUpdate = true;
}
