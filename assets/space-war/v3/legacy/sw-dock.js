/* sw-dock.js — v3 build 40：返航降落與整補、補給無人機
 *
 * L 鍵要求降落：艦首外出現進場航道（發光框），可手動對準飛進去，再按一次 L 交給自動駕駛。
 * 進入艦首後由滑車攔截：arrest 攔截 → turn 轉盤掉頭 → down 降到整備區 → parked 整補（船體、護盾、飛彈補滿）→ 推油門再出擊。
 * 原本「靠近補給艦停留 2 秒補飛彈」不變，只是現在有無人機飛來裝填。 */
'use strict';
const LAND = { req: false, auto: false, pl: new THREE.Vector3(), cd: 0, n: 0 };
const landHome = () => { const h = LAUNCH.home(); return h && HANGAR.ready && G.doom === 0 && !(G.mode === 'script' && G.t > T.FLASH - 45) ? h : null; };
/* ── 進場航道：八個發光框，亮光往艦首跑 ── */
const GATES = (() => {
  const N = 8, bar = new THREE.BoxGeometry(1, 1, 1), mat = SW2.cabinMat.gateMat(), m = new THREE.InstancedMesh(bar, mat, N * 12); m.frustumCulled = false; m.visible = false; m.renderOrder = 4; scene.add(m); const M_ = new THREE.Matrix4(), q = new THREE.Quaternion(), p = new THREE.Vector3(), s = new THREE.Vector3(); let i = 0;
  for (let g = 0; g < N; g++) { const z = 110 + g * 118, w = 25 + g * 1.9, h = 15 + g * 1.3; for (const [x, y, a, b] of [[1, 1], [-1, 1], [1, -1], [-1, -1]].map((c) => c.concat([0, 0]))) { void a; void b; m.setMatrixAt(i++, M_.compose(p.set(x * (w - 4), y * h, z), q.identity(), s.set(8, .7, .7))); m.setMatrixAt(i++, M_.compose(p.set(x * w, y * (h - 3), z), q.identity(), s.set(.7, 6, .7))); m.setMatrixAt(i++, M_.compose(p.set(x * w, y * h, z + 9), q.identity(), s.set(.35, .35, 17))); } }
  m.count = i; const f = new THREE.Mesh(new THREE.PlaneGeometry(34, 22), SW2.cabinMat.fieldMat(mat.uniforms.uK)); f.position.z = 26; f.frustumCulled = false; f.renderOrder = 3; m.add(f); return { m, u: mat.uniforms, k: 0 };
})();
function landToggle() {
  const h = landHome(); if (!h || LAUNCH.on || DYING.on || player.dead) return; if (!LAND.req) { LAND.req = true; LAND.auto = false; hudNote(DOCK_STR[G.lang].req, '#8fe6ff'); FPVAudio.lock(true); } else if (!LAND.auto) { LAND.auto = true; hudNote(DOCK_STR[G.lang].auto, '#7dffb0'); FPVAudio.lock(true); } else { LAND.req = LAND.auto = false; hudNote(DOCK_STR[G.lang].cancel, '#ffb04a'); FPVAudio.lock(false); }
}
/* 由 stepPlayer 呼叫；回傳 true 代表這一步已進入攔截 */
function landStep(dt) {
  const h = LAND.req ? landHome() : null; if (!h) { LAND.req = LAND.auto = false; return false; } const P = player; railFrame(h); const l = LAND.pl.copy(P.pos).sub(LAUNCH.O).applyQuaternion(QT.copy(LAUNCH.Q).invert());
  if (LAND.auto) {
    const lat = Math.hypot(l.x, l.y), onAxis = l.z > -40 && lat < 45 + Math.max(0, l.z) * .30; V3.set(0, 0, 0); if (onAxis) V3.set(l.x * .6, l.y * .6, l.z - 400); else if (l.z < 420 && lat < 420) V3.set((l.x < 0 ? -1 : 1) * 760, l.y * .4 + 160, Math.max(l.z + 200, 300)); else V3.set(0, 0, 1050);
    V3.applyQuaternion(LAUNCH.Q).add(LAUNCH.O).sub(P.pos).normalize(); V2.set(0, 0, 1).applyQuaternion(P.q); const ang = Math.acos(clamp(V2.dot(V3), -1, 1)), st = Math.min(ang, dt * (l.z < 500 && onAxis ? .7 : 1.1));
    if (ang > 1e-4) { V.crossVectors(V2, V3); if (V.lengthSq() < 1e-8) V.set(0, 1, 0); QT.setFromAxisAngle(V.normalize(), st); P.q.premultiply(QT).normalize(); }
    if (onAxis) { V.set(0, 1, 0).applyQuaternion(LAUNCH.Q).applyQuaternion(QT.copy(P.q).invert()); P.w.z += clamp(Math.atan2(V.x, V.y) * -1.6, -1, 1) * dt * 5; } P.thr += ((ang > .6 ? .35 : onAxis && l.z < 700 ? .56 : 1) - P.thr) * Math.min(1, dt * 1.6);
    if (onAxis) { const sp = l.z > 600 ? 150 : 105, w = clamp((lat - 12) / 40, 0, 1) * clamp(1 - l.z / 420, 0, 1); V.set(clamp(-l.x * .75, -70, 70), clamp(-l.y * .75, -70, 70), -sp * (1 - w)).applyQuaternion(LAUNCH.Q); V.x += h.vx || 0; V.y += h.vy || 0; V.z += h.vz || 0; P.vel.lerp(V, Math.min(1, dt * 2.6)); } input.mx = input.my = 0;
  }
  if (l.z < 34 && l.z > -70 && Math.abs(l.x) < 16 && Math.abs(l.y) < 10.5) { V.copy(P.vel).applyQuaternion(QT.copy(LAUNCH.Q).invert()); V2.set(0, 0, 1).applyQuaternion(P.q).applyQuaternion(QT); if (V.z < -20 && V2.z < -.75) { dockBegin(h, l, -V.z); return true; } }
  return false;
}
function dockBegin(h, l, v) {
  const P = player, L = LAUNCH, i = allies.indexOf(P.ship); if (i >= 0) allies.splice(i, 1); P.ship.isPlayer = false; P.ship.hidden = true; if (P.ship.isOrig) { P.ship.isOrig = false; P.orig = null; } hangarParked(); P.boost = false; P.target = null; LAND.req = LAND.auto = false; LAND.n++;
  Object.assign(L, { on: true, full: true, st0: h, x: l.x, y: l.y, z: Math.min(l.z, 0), v: -Math.min(260, v), charge: 0, kicked: false, wave: -400, lit: 20, door: 1, yaw: Math.PI, ext: false, armed: false, ax: l.x, ay: l.y, za: 0 });
  flashVeil('#9fe8ff', .9, .55); h.hidden = true; cam.mode = 'cockpit'; setCenter('', false); document.body.classList.add('launching'); FPVAudio.scene('inside'); launchState('arrest'); FPVAudio.play('dock', { vol: 1, wet: .1 }); cam.shake = 1.1; povKick(0, -.1, .9, .5, 0, 0); launchSparks(70); launchPose();
}
/* 降落各階段；由 launchStep 呼叫，處理了就回傳 true */
function dockStep(dt) {
  const L = LAUNCH, P = player, t = L.t;
  if (L.st === 'arrest') {
    if (t < 1.5) { L.v += dt * Math.max(60, -L.v * 2.1); if (L.v > -8) L.v = -8; L.z += L.v * dt; POV.extA.z = -210 * clamp(-L.v / 90, 0, 1); cam.shake = Math.max(cam.shake, .35); if (Math.random() < dt * 40) launchSparks(8); L.za = L.z; } else { POV.extA.z = 0; const u = clamp((t - 1.5) / 3.8, 0, 1); L.z = lerp(L.za, RAIL.z0, smooth(u)); POV.rumble = .3 * (1 - u); L.v = -60 * Math.sin(u * Math.PI); }
    const k = smooth(clamp(t / 1.2, 0, 1)); L.x = L.ax * (1 - k); L.y = L.ay * (1 - k); P.thr = Math.max(0, P.thr - dt); L.wave = L.z - 25; if (t > 5.4) { L.v = 0; launchState('turn'); }
  } else if (L.st === 'turn') { const u = smooth(clamp(t / 2.6, 0, 1)); L.yaw = Math.PI * (1 + u); L.door = 1 - smooth(clamp((t - .3) / 2, 0, 1)); L.lit = lerp(20, -400, clamp((t - 1) / 2, 0, 1)); if (t > 2.9) { L.yaw = 0; launchState('down'); }
  } else if (L.st === 'down') { const u = clamp(t / 4.0, 0, 1); L.y = RAIL.bayY * smooth(u); POV.rumble = .3 * (u < 1 ? 1 : 0); if (u >= 1 && !L.kicked) { L.kicked = true; povKick(0, -.4, 0, .3, 0, 0); cam.shake = .35; FPVAudio.play('clamp', { vol: .9, wet: .1 }); hangarSteam(0, -5, 5); } if (t > 4.5) launchState('parked');
  } else if (L.st === 'parked') {
    const k = clamp(t / 3, 0, 1); P.hull = Math.max(P.hull, P.hullMax * k); P.shield = Math.max(P.shield, P.shieldMax * k); P.missiles = Math.max(P.missiles, Math.floor(8 * k)); P.energy = P.heat = 100; if (k >= 1 && L.charge === 0) { L.charge = -1; P.needSupply = false; P.supplyTgt = null; FPVAudio.lock(true); }
    if (Math.random() < dt * (k < 1 ? 5 : .4)) { nfxSparks(rnd(-3, 3), rnd(-2.5, -1), rnd(1.5, 6), 9, 1.4); if (k < 1) FPVAudio.play('tool', { vol: .5, wet: .2, max: 1 }); }
    const push = input.keys.KeyW || input.keys.ShiftLeft; if (WALK.on) { walkStep(dt); L.armed = false; } else if (!push) L.armed = true; else if (L.armed && t > 1) dockRelaunch();   // 要先放開再推，避免坐下時誤觸
  } else return false;
  launchPose(); return true;
}
function dockRelaunch() { const L = LAUNCH; Object.assign(L, { full: true, charge: 0, kicked: false, lit: -400, door: 0, wave: -400, yaw: 0, y: RAIL.bayY, z: RAIL.z0, x: 0, v: 0 }); input.keys.KeyW = false; launchState('lift'); }
function dockCue(st) {
  const A = FPVAudio; if (st === 'arrest') { launchRadio('dock'); cue(1.5, () => A.play('lift', { vol: .6, wet: .1, rate: 1.2 })); } else if (st === 'turn') { A.play('lift', { vol: .6, wet: .1, rate: 1.5 }); A.play('blastdoor', { vol: .6, wet: .2, rate: 1.1 }); } else if (st === 'down') { A.play('lift', { vol: .8, wet: .1 }); for (const t of [.1, 1.5]) cue(t, () => A.play('klaxon', { vol: .4, wet: .2 })); } else if (st === 'parked') { launchRadio('parked'); A.play('tool', { vol: .6, wet: .2 }); }
}

/* ── 補給無人機：從補給艦方向飛來，停在座艙旁把飛彈裝上，裝完飛走 ── */
const DRONE = { list: [], u: 0, on: false, done: 0, dir: new THREE.Vector3(0, 0, -1), said: false };
const DRONE_SLOT = [[2.25, .10, 3.7, .55], [-2.45, .30, 3.3, -.6], [.55, 1.75, 3.9, .1]];
function aftInit() { return CABIN.load('aft_v3.glb', null, { shadow: true }).then((r) => { const N = r.nodes; CABIN.aft = N.Aft; N.Aft.visible = false; cockRoot.add(N.Aft); CABIN.ladder = N.Ladder; for (let i = 0; i < 3; i++) { const g = N.Drone.clone(); g.visible = false; cockScene.add(g); DRONE.list.push({ g, L: g.getObjectByName('D_ArmL'), R: g.getObjectByName('D_ArmR'), M: g.getObjectByName('D_Msl'), p: new THREE.Vector3(), sw: new THREE.Vector3(), ph: i * 2.1 }); } DRONE.list.forEach((d) => { d.my = d.M.position.y; }); }); }
function droneUpdate(dt) {
  const D = DRONE, P = player, sh = P.supplyTgt; if (!D.list.length) return; const cock = cockpitVisible() && !LAUNCH.on && !DYING.on; let want = false;
  if (cock && P.needSupply && sh && !sh.dead) { const d = Math.hypot(sh.x - P.pos.x, sh.y - P.pos.y, sh.z - P.pos.z); if (d < sh.rad + 1300) { want = true; if (D.u === 0) { D.dir.set(sh.x - P.pos.x, sh.y - P.pos.y, sh.z - P.pos.z).normalize().applyQuaternion(QT.copy(P.q).invert()); D.done = 0; } if (d < sh.rad + 450) D.u = Math.max(D.u, .55); } }
  if (D.u > 0 && !P.needSupply && !D.done) { D.done = 1; D.dir.set(rnd(-.6, .6), 1, -.6).normalize(); FPVAudio.play('clamp', { vol: .6, rate: 1.3, wet: .1 }); }
  D.u = clamp(D.u + dt * (want ? .62 : -.75), 0, 1); const vis = D.u > 0 && cock; FPVAudio.loop('drone', vis ? .28 * D.u * D.u : 0, .9 + .2 * D.u); if (!vis && !cock) D.u = 0;
  D.list.forEach((d, i) => {
    d.g.visible = vis; if (!vis) return; const s = DRONE_SLOT[i], e = clamp((D.u - i * .06) / (1 - i * .06), 0, 1), k = 1 - Math.pow(1 - e, 3), far = (1 - k) * 160, t = POV.t + d.ph; d.sw.x += (P.w.y * .28 - d.sw.x) * Math.min(1, dt * 5); d.sw.y += (-P.w.x * .28 - d.sw.y) * Math.min(1, dt * 5);
    d.p.set(s[0] + D.dir.x * far + Math.sin(t * 1.3) * .05 + d.sw.x * 1.4, s[1] + D.dir.y * far + Math.sin(t * 1.7) * .06 + d.sw.y * 1.4, s[2] + D.dir.z * far + Math.sin(t * .9) * .05); d.g.position.copy(d.p); d.g.rotation.set(.12 * Math.sin(t * 1.1) + (1 - k) * .5, Math.PI + s[3] + (1 - k) * 1.2, .1 * Math.sin(t * 1.4) + d.sw.x * .8);
    const work = P.resT > .05 && k > .9 ? clamp(P.resT / RESUPPLY_TIME, 0, 1) : 0, a = Math.sin(t * 6) * .12 * (work > 0 ? 1 : .2); if (d.L) { d.L.rotation.x = .25 + a; d.R.rotation.x = .25 - a; } const m = D.done ? 1 : smooth(clamp((work - .25) / .55, 0, 1)); d.M.position.y = d.my - m * 1.1; d.M.position.z = m * -.5; d.M.visible = m < .98;
    if (work > 0 && Math.random() < dt * 22) { V.set((Math.random() < .5 ? 1 : -1) * .14, -.18, 1.08).applyEuler(d.g.rotation).add(d.p); nfxSparks(V.x, V.y, V.z, 7, .9, 0, -.4, 0); if (Math.random() < .2) FPVAudio.play('tool', { vol: .35, wet: .1, max: 2, rate: 1.2 }); }
    if (Math.random() < dt * 14) NFX.emit(d.p.x + rnd(-.6, .6), d.p.y - .1, d.p.z + rnd(-.4, .4), 0, -1.4, 0, .05, .22, .32, .16, .3, 0, 0);
  });
  if (vis && !D.said && P.resT > 0) { D.said = true; launchRadio('drone'); } if (D.u === 0) D.said = false;
}
const DOCK_STR = {
  en: { req: 'LANDING REQUESTED · FOLLOW THE GATES  [L] AUTO-DOCK', auto: 'AUTO-DOCK ENGAGED  [L] CANCEL', cancel: 'LANDING CANCELLED', hint: '[L] LAND AND REFIT', arrest: 'ARRESTED', turn: 'TURNTABLE', down: 'LOWERING TO BAY', parked: 'REFITTING', ready: '[W] LAUNCH AGAIN   [F] LEAVE SEAT', lane: 'LANDING LANE', key: '<b>L</b> land on the station (again: auto-dock)' },
  zh: { req: '已要求降落・沿著光框飛入　[L] 自動降落', auto: '自動降落中　[L] 取消', cancel: '已取消降落', hint: '[L] 降落整補', arrest: '攔截成功', turn: '轉盤掉頭', down: '降至整備區', parked: '整補中', ready: '[W] 再次出擊　[F] 離開座位', lane: '進場航道', key: '<b>L</b> 降落空間站（再按一次自動降落）' },
  ja: { req: '着艦要請・光の枠に沿って進入　[L] 自動着艦', auto: '自動着艦中　[L] 解除', cancel: '着艦を中止', hint: '[L] 着艦して補給', arrest: '拘束完了', turn: 'ターンテーブル', down: '整備区画へ降下', parked: '整備中', ready: '[W] 再出撃　[F] 席を立つ', lane: '進入レーン', key: '<b>L</b> ステーションに着艦（もう一度で自動）' },
  ko: { req: '착함 요청 · 빛의 틀을 따라 진입  [L] 자동 착함', auto: '자동 착함 중  [L] 취소', cancel: '착함 취소', hint: '[L] 착함 및 정비', arrest: '포획 완료', turn: '턴테이블', down: '정비 구역으로 하강', parked: '정비 중', ready: '[W] 재출격   [F] 자리에서 일어나기', lane: '진입 항로', key: '<b>L</b> 정거장 착함(다시 누르면 자동)' }
};
for (const l in DOCK_STR) { STR[l].keysPilot.push(DOCK_STR[l].key); for (const k of ['arrest', 'turn', 'down', 'parked']) LAUNCH_STR[l][k] = DOCK_STR[l][k]; }
Object.assign(LAUNCH_RADIO, {
  dock: ['HSS CONTROL', 'Hook caught. Welcome back.', '攔截成功，歡迎回來。', '着艦確認。おかえり。', '착함 확인. 돌아온 걸 환영하네.'],
  parked: ['DECK CREW', 'Refit under way. Missiles and hull, coming up.', '開始整補，飛彈和船體馬上好。', '整備開始。ミサイルと船体、すぐ終わる。', '정비 시작. 미사일과 선체 금방 끝난다.'],
  drone: ['RESUPPLY DRONE', 'Hold steady. Loading missiles.', '請保持穩定，正在裝填飛彈。', '姿勢を保て。ミサイル装填中。', '자세 유지. 미사일 장전 중.']
});
function drawLandHud(cx, cy, sc) {
  const S = DOCK_STR[G.lang], P = player; if (LAND.req) { const l = LAND.pl, d = Math.max(0, l.z), w = 120, x = cx - w / 2, y = cy + 92 * sc + 36; hx.textAlign = 'center'; hx.font = '12px "Space Mono","Noto Sans TC"'; hx.fillStyle = LAND.auto ? '#7dffb0' : '#8fe6ff'; hx.fillText(S.lane + ' · ' + fmtD(Math.hypot(l.x, l.y, l.z)), cx, y - 12); hx.strokeStyle = 'rgba(143,230,255,.5)'; hx.strokeRect(x, y, w, 40); const px = clamp(-l.x / Math.max(30, d * .3), -1, 1), py = clamp(-l.y / Math.max(20, d * .2), -1, 1); hx.fillRect(cx + px * w / 2 * -1 - 2, y + 20 - py * -18 - 2, 5, 5); hx.strokeStyle = 'rgba(143,230,255,.25)'; hx.beginPath(); hx.moveTo(cx, y); hx.lineTo(cx, y + 40); hx.moveTo(x, y + 20); hx.lineTo(x + w, y + 20); hx.stroke(); return; }
  if (P.hull < P.hullMax * .6 || P.missiles <= 2) { const h = landHome(); if (h && Math.hypot(h.x - P.pos.x, h.y - P.pos.y, h.z - P.pos.z) < 5000) { hx.textAlign = 'center'; hx.font = '12px "Space Mono","Noto Sans TC"'; hx.fillStyle = 'rgba(143,230,255,' + (.6 + .3 * Math.sin(G.t * 4)) + ')'; hx.fillText(S.hint, cx, cy + 122 * sc); } }
}
function dockVisual(dt) {   // 每幀：航道框＋無人機
  const h = LAND.req && !LAUNCH.on ? landHome() : null; GATES.k += ((h ? 1 : 0) - GATES.k) * Math.min(1, dt * 3); GATES.m.visible = GATES.k > .01; if (GATES.m.visible) { const s = h || LAUNCH.home(); if (s) { railFrame(s); GATES.m.position.copy(LAUNCH.O); GATES.m.quaternion.copy(LAUNCH.Q); } GATES.u.uK.value = GATES.k; GATES.u.uOk.value = LAND.auto ? 1 : 0; GATES.u.uT.value = G.t; } droneUpdate(dt);
}
