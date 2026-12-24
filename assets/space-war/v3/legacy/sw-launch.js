/* sw-launch.js — v3 build 34：從黑塔空間站彈射出擊
 *
 * 戰機的姿態一律存在「軌道座標」，每一步再換成世界座標——空間站會移動、轉向，軌道跟著走。
 * 飛出艦首之前，玩家戰機不在 allies 名單裡、也不是 isPlayer，所以 AI 不會攻擊軌道內的玩家。
 * 階段：boot 開機 → lift 升降 → doors 開門 → ready 等待推油門 → shoot 彈射 → （離軌）正式飛行 */
'use strict';
const LAUNCH = { on: false, st: '', t: 0, full: false, x: 0, y: 0, z: 0, v: 0, st0: null, charge: 0, count: 0, pref: 'auto', O: new THREE.Vector3(), Q: new THREE.Quaternion(), kicked: false, lit: -400, door: 0, wave: -400, yaw: 0, ext: false };
try { const v = localStorage.getItem('sw-launch'); if (['auto', 'short', 'off'].includes(v)) LAUNCH.pref = v; } catch (e) {}
const LAUNCH_T = { boot: 4, lift: 5, doors: 4, ready: 5, spool: 1.6, shoot: 3 };
const LAUNCH_ACC = 2 * RAIL.len / (LAUNCH_T.shoot * LAUNCH_T.shoot);   // 300 m／3 s → 66.7 m/s²（6.8 G），離軌 200 m/s
const _lb = [new THREE.Vector3(), new THREE.Vector3(), new THREE.Vector3()], _lm = new THREE.Matrix4(), _la = new THREE.Vector3(), _lq = new THREE.Quaternion();
/* 空間站的軌道座標系 → LAUNCH.O（原點，世界）、LAUNCH.Q（姿態） */
function railFrame(s) {
  const c = Math.cos(s.h), sn = Math.sin(s.h), cp = Math.cos(s.p), sp = Math.sin(s.p), r = s.roll || 0, cr = Math.cos(r), sr = Math.sin(r), X = _lb[0], Y = _lb[1], Z = _lb[2];
  X.set(c, 0, -sn); Y.set(-sn * sp, cp, -c * sp); Z.set(sn * cp, sp, c * cp);
  if (r) { _la.copy(X); X.multiplyScalar(cr).addScaledVector(Y, sr); Y.multiplyScalar(cr).addScaledVector(_la, -sr); }
  LAUNCH.Q.setFromRotationMatrix(_lm.makeBasis(X, Y, Z)); fleet.anchorWorld(s, 'HP_GUIDE_1', LAUNCH.O); LAUNCH.O.addScaledVector(Y, RAIL.y); return LAUNCH;
}
function launchAllowed() { return LAUNCH.pref !== 'off' && !!(G.mode === 'script' ? landHome() : LAUNCH.home()); }   // 劇情模式也走軌道；末日段前 45 秒起停用，不碰劇情時間軸
LAUNCH.home = () => allies.find((s) => s.kind === 'hss' && !s.dead) || null;
/* 開始出擊。full＝完整版（首次）；短版直接從軌道上充能開始 */
function launchBegin(full) {
  const P = player, h = LAUNCH.home(); if (!h || !HANGAR.ready) return false; hangarParked();
  const kind = P.orig && !P.orig.dead ? P.orig.kind : Math.random() < 0.5 ? 'fgt' : 'ifgt';
  const s = mkShip(kind, h.x, h.y, h.z, 0); allies.splice(allies.indexOf(s), 1); s.q = P.q; s.hidden = true; s.isPlayer = false; P.ship = s;
  P.dead = false; P.target = null; P.w.set(0, 0, 0); P.vel.set(0, 0, 0); P.thr = 0; P.boost = false; P.shield = P.shieldMax; P.hull = P.hullMax; P.energy = P.heat = 100; P.missiles = 8; P.needSupply = false; P.resT = 0; P.resting = false; P.supplyTgt = null;
  Object.assign(LAUNCH, { on: true, full, yaw: 0, st0: h, x: 0, v: 0, charge: 0, kicked: false, wave: -400, count: LAUNCH.count + 1 });
  if (full) { LAUNCH.y = RAIL.bayY; LAUNCH.z = RAIL.z0; LAUNCH.lit = -400; LAUNCH.door = 0; launchState('boot'); } else { LAUNCH.y = 0; LAUNCH.z = -RAIL.len; LAUNCH.lit = -200; LAUNCH.door = 1; launchState('ready'); }
  cam.mode = 'cockpit'; h.hidden = true; LAUNCH.ext = false; FPVAudio.scene('inside'); povReset(); launchPose(); setCenter('', false); document.body.classList.add('launching'); setVeil('#000', 1, 0); setTimeout(() => setVeil('#000', 0, full ? 1.4 : 0.5), 60); return true;
}
function launchState(st) { LAUNCH.st = st; LAUNCH.t = 0; launchCue(st); }
const LAUNCH_RADIO = {
  lift: ['HSS CONTROL', 'Rail 01 is yours. Lifting you up.', '一號軌道歸你，正在送你上去。', '1番レールを使え。上げるぞ。', '1번 레일을 쓰게. 올려 보내지.'],
  ready: ['HSS CONTROL', 'Doors open, lane is clear. Push the throttle when ready.', '閘門開啟，航道淨空。準備好就推油門。', '扉オープン、進路クリア。準備できたらスロットルを。', '문 개방, 항로 확보. 준비되면 스로틀을 밀어라.'],
  out: ['HSS CONTROL', 'Good launch. Good hunting.', '順利離艦，祝你狩獵愉快。', '発進成功。健闘を祈る。', '발진 성공. 무운을 빈다.']
};
function launchRadio(k) { const r = LAUNCH_RADIO[k], d = document.createElement('div'); d.innerHTML = '<b></b><span></span>'; d.children[0].textContent = r[0]; ['en', 'zh', 'ja', 'ko'].forEach((l, i) => { d.dataset[l] = r[1 + i]; }); d.children[1].textContent = d.dataset[G.lang]; radioEl.appendChild(d); while (radioEl.children.length > 6) radioEl.firstChild.remove(); setTimeout(() => d.classList.add('out'), 7000); setTimeout(() => d.remove(), 8200); voxControl(k); FPVAudio.play('lock_tick', { vol: 0.5, wet: 0.05 }); }
const cueLater = [];   // [時間, 函式]：依本階段經過的時間觸發，暫停時也會停
function cue(at, fn) { cueLater.push([at, fn]); }
function launchCue(st) {
  cueLater.length = 0; const P_ = FPVAudio, L = LAUNCH; dockCue(st);
  if (st === 'boot') { HANDS.acts.length = 0; HANDS.act('restR'); HANDS.act('restL'); P_.play('harness', { vol: .7, wet: .05 }); cue(.55, () => HANDS.act('flip')); cue(1.15, () => { P_.play('switch', { vol: .8, wet: .05 }); P_.play('boot', { vol: .8, wet: .1 }); }); }
  else if (st === 'lift') { P_.play('lift', { vol: .8, wet: .1 }); launchRadio('lift'); for (const t of [.1, 1.5, 2.9]) cue(t, () => P_.play('klaxon', { vol: .45, wet: .2 })); cue(.05, () => hangarSteam(0, -6, 4)); }
  else if (st === 'doors') { P_.play('blastdoor', { vol: .9, wet: .1 }); cue(.1, () => { for (const s of [1, -1]) hangarSteamAt(s * 6, 2, -286, 10); }); for (let i = 0; i < 7; i++) cue(1.0 + i * .3, () => P_.play('switch', { vol: .5, rate: .45 + i * .03, wet: .7 })); cue(2.9, () => { P_.play('clamp', { vol: .9, wet: .1 }); povKick(0, .05, -.5, .3, 0, 0); cam.shake = .4; launchSparks(26); }); }
  else if (st === 'ready' && L.full) launchRadio('ready');
  else if (st === 'charge') P_.play('charge', { vol: .9, wet: .1, rate: 1.75 / (L.full ? LAUNCH_T.spool : .8), jitter: 0 });
  else if (st === 'shoot') { P_.play('catapult', { vol: 1, wet: .05, jitter: 0 }); launchSparks(60); cam.shake = .9; povKick(0, 0, -.9, -.5, 0, 0); }
}
const _rn = new THREE.Vector3();
/* 軌道座標 → 近身座標 */
function railToNear(x, y, z, o) { const L = LAUNCH, a = launchAnchor(), c = Math.cos(L.yaw), s = Math.sin(L.yaw), dx = x - L.x, dz = z - L.z; return o.set(dx * c - dz * s - a.x, y - L.y - a.y, dx * s + dz * c - a.z); }
function hangarSteamAt(x, y, z, n) { const L = LAUNCH, a = launchAnchor(); railToNear(x, y, z, _rn); for (let i = 0; i < n; i++) NFX.emit(_rn.x + rnd(-.5, .5), _rn.y + rnd(-1, 1), _rn.z, rnd(-1.6, 1.6), rnd(-.4, 1.6), rnd(-2.4, .6), .10, .115, .13, rnd(1.4, 2.6), rnd(1.4, 2.6), .9, 0, 1.6); FPVAudio.play('steam', { vol: .6, wet: .3 }); }
function hangarSteam(x, y, n) { for (const s of [1, -1]) hangarSteamAt(s * 9 + x, LAUNCH.y + y + 2, LAUNCH.z + s * 6, n); }
const launchAnchor = () => fleet.kinds[player.ship.kind].anchors.HP_COCKPIT;
function launchSparks(n) {   // 滑車與導軌磨出的火花：從機腹兩側往後噴
  const a = launchAnchor(), v = Math.abs(LAUNCH.v); for (let i = 0; i < n; i++) { const s = Math.random() < .5 ? 1 : -1; NFX.emit(s * 2.6 - a.x, -4.0 - a.y, rnd(-2, 7) - a.z, s * rnd(1, 9), rnd(1, 9), -v * rnd(.55, .95) + rnd(-3, 3), rnd(1.6, 2.8), rnd(1.1, 1.9), rnd(.5, 1.6), rnd(.03, .08), rnd(.25, .7), .6, 0); }
}
Object.assign(HAND_ACTS, {
  restR: { side: 'R', dur: 3.0, w: (t) => 1 - smooth(clamp((t - .50) / .32, 0, 1)), pose(S) { freePose(S, -.165, -.525, .250, [.18, -.12, .97], [-.12, .98, .10], 'relax'); } },
  restL: { side: 'L', dur: 3.0, w: (t) => 1 - smooth(clamp((t - .10) / .25, 0, 1)), pose(S) { freePose(S, .165, -.525, .250, [-.18, -.12, .97], [.12, .98, .10], 'relax'); } }
});
function launchPose() {
  const P = player, L = LAUNCH, h = L.st0; railFrame(h); P.q.copy(L.Q); if (L.yaw) P.q.multiply(QT.setFromAxisAngle(AXY, L.yaw)); P.pos.set(L.x, L.y, L.z).applyQuaternion(L.Q).add(L.O);
  P.vel.set(0, 0, L.v).applyQuaternion(L.Q); P.vel.x += h.vx || 0; P.vel.y += h.vy || 0; P.vel.z += h.vz || 0;
  const s = P.ship; s.x = P.pos.x; s.y = P.pos.y; s.z = P.pos.z; s.vx = P.vel.x; s.vy = P.vel.y; s.vz = P.vel.z;
}
/* 結束：正式進入飛行。skip＝跳過（直接放到離軌的位置與速度） */
function launchRelease(skip) {
  const P = player, L = LAUNCH, s = P.ship; if (!L.on) return; walkEnd();
  if (skip) { L.x = L.y = 0; L.z = 12; L.v = LAUNCH_ACC * LAUNCH_T.shoot; launchPose(); }
  if (L.st0) L.st0.hidden = false; L.on = false; HANGAR.root.visible = false; document.body.classList.remove('launching'); launchMe(false); cueLater.length = 0; FPVAudio.scene(skip ? 'space' : 'hush'); FPVAudio.loop('hangar_amb', 0);
  if (!skip) { FPVAudio.play('railout', { vol: 1, wet: .1 }); launchRadio('out'); cam.shake = .8; const f = V.set(0, 0, 1).applyQuaternion(L.Q); for (let i = 0; i < 26; i++) fx.emit(P.pos.x + rnd(-14, 14), P.pos.y + rnd(-8, 8), P.pos.z + rnd(-14, 14), f.x * rnd(40, 170), f.y * rnd(40, 170), f.z * rnd(40, 170), .10, .13, .16, rnd(10, 26), rnd(1, 2.2), 1.2, 0, 1.6); }
  if (L.full || !skip) for (const x of [-29, 29]) railFighter(L.st0, x, -30, Math.random() < .5 ? 'fgt' : 'ifgt');   // 兩架僚機從兩側航道同時離艦
  s.isPlayer = true; allies.push(s); if (!P.orig || P.orig.dead) { P.orig = s; s.isOrig = true; }
  P.thr = 1; POV.extA.set(0, 0, 0); if (skip) { povReset(); POV.lastV.copy(P.vel); } else povKick(0, 0, 0.9, 0.35, 0, 0); setVeil('#000', 0, 0.2);
}
/* 中止：切換角色或空間站被毀 */
function launchAbort(eject) {
  const L = LAUNCH; if (!L.on) return; if (eject) { launchRelease(true); return; }
  if (L.st0) L.st0.hidden = false; L.on = false; HANGAR.root.visible = false; launchMe(false); cueLater.length = 0; FPVAudio.scene('space'); FPVAudio.loop('hangar_amb', 0); POV.extA.set(0, 0, 0); document.body.classList.remove('launching'); player.ship = null; setVeil('#000', 0, 0.2);
}
function launchStep(dt) {
  const L = LAUNCH, P = player, k = input.keys, T_ = LAUNCH_T; if (!WALK.on) input.mx = input.my = 0;   // 走動時滑鼠要留給 walkStep 轉視角
  if (!L.st0 || L.st0.dead || !P.ship) { launchAbort(true); return; }
  L.t += dt; for (let i = cueLater.length - 1; i >= 0; i--) if (L.t >= cueLater[i][0]) { const f = cueLater[i][1]; cueLater.splice(i, 1); f(); } FPVAudio.loop('hangar_amb', L.st === 'shoot' ? 0.12 : 0.5);
  P.shield = P.shieldMax; P.hull = P.hullMax; cam.shake *= Math.exp(-dt * 5);
  if (dockStep(dt)) return;
  if (L.st === 'boot') { if (L.t > T_.boot) launchState('lift'); }
  else if (L.st === 'lift') { const u = clamp(L.t / (T_.lift - 0.8), 0, 1); L.y = RAIL.bayY * (1 - smooth(u)); POV.rumble = 0.35 * (u < 1 ? 1 : 0); if (u >= 1 && !L.kicked) { L.kicked = true; povKick(0, -0.55, 0.12, 0.5, 0, 0.1); cam.shake = 0.5; FPVAudio.play('clamp', { vol: 1, wet: .1 }); launchSparks(18); hangarSteam(0, -5, 5); } if (L.t > T_.lift) launchState('doors'); }
  else if (L.st === 'doors') { L.door = smooth(clamp(L.t / 2.6, 0, 1)); L.lit = lerp(-RAIL.len, 20, clamp((L.t - 1.0) / 2.6, 0, 1)); L.z = lerp(RAIL.z0, -RAIL.len, smooth(clamp((L.t - 0.6) / 3, 0, 1))); if (L.t > T_.doors) launchState('ready'); }
  else if (L.st === 'ready') {   // 等玩家推油門；短版自動
    L.lit = Math.max(L.lit, lerp(-200, 20, clamp(L.t / 0.6, 0, 1)));
    const go = !L.full || k.KeyW || k.ShiftLeft || input.lmb || L.t > T_.ready || L.charge > 0;
    if (go) { if (!L.charge) launchCue('charge'); L.charge = Math.min(1, L.charge + dt / (L.full ? T_.spool : 0.8)); P.thr = L.charge; POV.rumble = L.charge * 0.9; L.wave = -RAIL.len + ((L.t * 420) % 340); if (L.charge >= 1) launchState('shoot'); }
  } else if (L.st === 'shoot') {
    L.v += LAUNCH_ACC * dt; L.z += L.v * dt; const u = clamp(L.t / T_.shoot, 0, 1); POV.extA.z = 190 * Math.min(1, L.t * 5); POV.rumble = 1.2; cam.shake = Math.max(cam.shake, 0.22 + 0.2 * u); L.wave = L.z + 30; if (Math.random() < dt * 40) launchSparks(7);
  }
  launchPose();
  if (L.st === 'shoot' && L.z >= 0) launchRelease(false);
}
/* 每幀：把軌道與機庫擺到機身座標，並處理燈光 */
function launchView(dt) {
  const L = LAUNCH; if (!L.on) { const cab = WALK.on && WALK.mode === 'cabin' ? 1 : 0; hangarLight[0].position.set(0, .85, -1.6); hangarLight[1].position.set(.1, .8, -3.0); for (const l of hangarLight) { l.distance = 3.2; l.intensity = cab * .55 * Math.PI; } hangarFill.intensity = 0; return; }
  for (const l of hangarLight) l.distance = 60;
  const a = fleet.kinds[player.ship.kind].anchors.HP_COCKPIT || _la.set(0, 0, 0), R = HANGAR.root;
  railToNear(0, 0, 0, R.position); R.rotation.y = -L.yaw; R.visible = true; const low = L.y < -.01 || L.st === 'boot' || L.st === 'lift', U = HU(); U.uRoot.value.copy(R.position); U.uRot.value.set(Math.cos(L.yaw), Math.sin(L.yaw)); hangarSet(L.lit, L.wave, L.door, low ? L.y : 0); hangarAnimate(dt);
  HANGAR.bay.visible = low; HANGAR.rail.visible = L.y > -16; U.uStart.value = low ? smooth(clamp((L.y + 24) / 14, 0, 1)) : 1; U.uRed.value = L.st === 'lift' || L.st === 'down' || L.st === 'turn' || (L.st === 'arrest' && L.t < 2.5) || (L.st === 'doors' && L.t < 2.8) ? 1 : 0; U.uBay.value = L.st === 'boot' ? clamp(0.25 + L.t * 0.3, 0, 1) : 1;
  if (L.ext) { launchMe(true); cockRoot.visible = false; } else launchMe(false); launchEngines(dt);
  HANGAR.N.Carriage.position.z = L.z; HANGAR.N.Carriage.visible = !low; HANGAR.N.Carriage.rotation.y = L.yaw;
  // 兩盞燈架光：依位置在前後燈架之間循環，彈射時會一明一暗掃過艙內
  const gap = 20, z = L.z, onRail = L.y > -4; for (let i = 0; i < 2; i++) { const gz = (Math.floor(z / gap) + i) * gap, lit = L.lit > gz || !onRail; railToNear(0, L.y + (onRail ? 12 : 8), gz, hangarLight[i].position); hangarLight[i].intensity = (lit ? (onRail ? 0.75 : 0.5) : 0.03) * Math.PI * (1 - Math.min(1, Math.abs(gz - z) / 26)); }
  const boot = L.st === 'boot' ? clamp(L.t / 3, 0.08, 1) : 1; hangarFill.intensity = (onRail ? 0.10 : 0.16) * Math.PI * (WALK.on || L.ext ? 4.5 : 1); cockKey.intensity = clamp((z + 60) / 60, 0, 1) * cockKey.intensity; cockFill.intensity = 0.45 * Math.PI * boot;
}
const LAUNCH_STR = {
  en: { boot: 'SYSTEMS ONLINE', lift: 'LIFT TO LAUNCH RAIL', doors: 'BLAST DOORS OPENING', ready: 'PUSH THROTTLE TO LAUNCH [W]', spool: 'CATAPULT CHARGING', shoot: 'LAUNCH', skip: '[Space] skip   [V] camera', lab: ['LAUNCH', 'Full, then short', 'Short', 'Off'] },
  zh: { boot: '系統啟動', lift: '升往發射軌道', doors: '氣密門開啟', ready: '推油門確認發射 [W]', spool: '彈射器充能', shoot: '出擊', skip: '[Space] 跳過　[V] 視角', lab: ['出擊演出', '首次完整', '短版', '關閉'] },
  ja: { boot: 'システム起動', lift: '発進レールへ上昇', doors: '気密扉オープン', ready: 'スロットルを押して発進 [W]', spool: 'カタパルト充電中', shoot: '発進', skip: '[Space] スキップ　[V] 視点', lab: ['発進演出', '初回は完全版', '短縮版', 'オフ'] },
  ko: { boot: '시스템 가동', lift: '발사 레일로 상승', doors: '기밀문 개방', ready: '스로틀을 밀어 발진 [W]', spool: '사출기 충전 중', shoot: '발진', skip: '[Space] 건너뛰기   [V] 시점', lab: ['발진 연출', '첫 회 전체', '짧게', '끄기'] }
};
for (const l in LAUNCH_STR) LAUNCH_STR[l].lab.forEach((t, i) => { STR[l]['lnch' + i] = t; });
function drawLaunchHud() {
  const L = LAUNCH, S = LAUNCH_STR[G.lang], cx = W / 2, y = H * 0.24; hx.save(); hx.textAlign = 'center'; hx.textBaseline = 'middle'; hx.shadowColor = '#000'; hx.shadowBlur = 6;
  const key = L.st === 'ready' && L.charge > 0 ? 'spool' : L.st, ds = DOCK_STR[G.lang], done = L.st === 'parked' && L.t > 3; if (WALK.on) { hx.restore(); drawWalkHud(); return; } hx.fillStyle = L.st === 'ready' && L.charge === 0 ? 'rgba(255,217,138,' + (0.65 + 0.35 * Math.sin(L.t * 6)) + ')' : '#bfeaff'; hx.font = '15px "Space Mono","Noto Sans TC",monospace'; { const c = hx.fillStyle, tw = hx.measureText(done ? ds.ready : S[key]).width + 34; hx.fillStyle = 'rgba(4,8,16,.62)'; hx.fillRect(cx - tw / 2, y - 14, tw, L.charge > 0 || L.st === 'shoot' ? (L.st === 'shoot' ? 64 : 42) : 28); hx.fillStyle = c; } hx.fillText(done ? ds.ready : S[key], cx, y);
  if (L.charge > 0 || L.st === 'shoot') { const w = 220, p = L.st === 'shoot' ? clamp(1 + L.z / RAIL.len, 0, 1) : L.charge; hx.fillStyle = 'rgba(143,230,255,.18)'; hx.fillRect(cx - w / 2, y + 16, w, 5); hx.fillStyle = L.st === 'shoot' ? '#ffd98a' : '#8fe6ff'; hx.fillRect(cx - w / 2, y + 16, w * p, 5); if (L.st === 'shoot') hx.fillText(Math.round(L.v) + ' m/s', cx, y + 38); }
  hx.font = '11px "Space Mono","Noto Sans TC",monospace'; hx.fillStyle = 'rgba(200,220,240,.55)'; if (!['arrest', 'turn', 'down', 'parked'].includes(L.st)) hx.fillText(S.skip, cx, H - 26); hx.restore();
}

/* ── 外部視角（V）：把自己的戰機也畫進近身場景 ── */
const LAUNCH_ME = {};
function launchMe(on) { for (const k in LAUNCH_ME) LAUNCH_ME[k].visible = false; if (!on) return; const k = player.ship.kind; if (!LAUNCH_ME[k]) { const g = LAUNCH_ME[k] = new THREE.Group(), a = fleet.kinds[k].anchors.HP_COCKPIT; for (const src of fleet.kinds[k].meshes) g.add(shipClone(src, [new THREE.Matrix4()])); g.position.set(-a.x, -a.y, -a.z); cockScene.add(g); } LAUNCH_ME[k].visible = true; return LAUNCH_ME[k]; }
const _ex = new THREE.Vector3(12, 4, 12), _exT = new THREE.Vector3(), _exL = new THREE.Vector3();
/* local：近身座標（以座艙眼睛為原點）的相機位置與注視點 → 同時設定兩台相機 */
function nearCam(pos, look, roll) { const a = launchAnchor(); cockCam.position.copy(pos); cockCam.up.set(Math.sin(roll || 0), Math.cos(roll || 0), 0); cockCam.lookAt(look); camera.position.copy(pos).add(a).applyQuaternion(player.q).add(player.pos); camera.quaternion.copy(player.q).multiply(cockCam.quaternion); }
function launchExtCam(dt) {
  const L = LAUNCH, a = launchAnchor(), t = L.t, sh = cam.shake * POV.shakeK * .25; _exL.set(-a.x, -a.y, -a.z);
  if (L.st === 'boot') _exT.set(13 - t * .8, 2.5, 13 - t * .6); else if (L.st === 'lift') _exT.set(10 - t, 4.5 - t * .5, 14); else if (L.st === 'doors') _exT.set(-9 + t * 1.6, 4.5, -17); else if (L.st === 'ready') _exT.set(-3.2, 2.0, -15 + L.charge * 2); else _exT.set(-3.2 + t * 1.2, 1.6 + t * .3, -13 - Math.min(16, t * t * 2.2));
  _ex.lerp(_exT, 1 - Math.exp(-dt * (L.st === 'shoot' ? 5 : 1.8))); _exL.z += L.st === 'shoot' ? 9 : L.st === 'ready' ? 5 : 0; _la.set(_ex.x + povNoise(POV.t * 31, 1) * sh, _ex.y + povNoise(POV.t * 37, 2) * sh, _ex.z); nearCam(_la, _exL, povNoise(POV.t * 9, 3) * sh * .05);
}
function launchEngines(dt) {   // 近身場景裡的引擎光
  const K = fleet.kinds[player.ship.kind], a = launchAnchor(), ipc = player.ship.kind === 'ifgt', k = LAUNCH.st === 'shoot' ? 1 : LAUNCH.charge * .8 + (LAUNCH.st === 'boot' ? 0 : .12), c = ipc ? [.95, .38, .12] : [.18, .55, 1.05]; if (k <= 0) return;
  for (const e of K.engines) { NFX.emit(e.x - a.x, e.y - a.y, e.z - a.z, 0, 0, 0, c[0] * k, c[1] * k, c[2] * k, .9 + k * .8, .06, 0, 0); if (Math.random() < dt * 60) NFX.emit(e.x - a.x, e.y - a.y, e.z - a.z, rnd(-.4, .4), rnd(-.4, .4), -rnd(18, 40) * k, c[0] * k * .6, c[1] * k * .6, c[2] * k * .6, rnd(.5, 1.0) * (0.4 + k), .22, 0, 0); }
}
/* AI 戰機從艦首航道飛出 */
function railFighter(h, x, z, kind) {
  railFrame(h); const f = mkFighter(kind, 0, 0, 0, h.h); V.set(x, 0, z).applyQuaternion(LAUNCH.Q).add(LAUNCH.O); f.x = V.x; f.y = V.y; f.z = V.z; f.p = h.p; V2.set(0, 0, 1).applyQuaternion(LAUNCH.Q); f.vx = V2.x * 200; f.vy = V2.y * 200; f.vz = V2.z * 200; f.thr = 1.4; f.mode = 1; f.mt = 3; f.boostUntil = G.t + 2.2; f.bx = f.x + V2.x * 1500; f.by = f.y + V2.y * 1500 + rnd(-150, 150); f.bz = f.z + V2.z * 1500; return f;
}
