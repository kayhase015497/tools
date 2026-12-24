/* sw-launch.js — v3 build 34：從黑塔空間站彈射出擊
 *
 * 戰機的姿態一律存在「軌道座標」，每一步再換成世界座標——空間站會移動、轉向，軌道跟著走。
 * 飛出艦首之前，玩家戰機不在 allies 名單裡、也不是 isPlayer，所以 AI 不會攻擊軌道內的玩家。
 * 階段：boot 開機 → lift 升降 → doors 開門 → ready 等待推油門 → shoot 彈射 → （離軌）正式飛行 */
'use strict';
const LAUNCH = { on: false, st: '', t: 0, full: false, x: 0, y: 0, z: 0, v: 0, st0: null, charge: 0, count: 0, pref: 'auto', O: new THREE.Vector3(), Q: new THREE.Quaternion(), kicked: false, lit: -400, door: 0, wave: -400 };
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
function launchAllowed() { return G.mode !== 'script' && LAUNCH.pref !== 'off' && !!LAUNCH.home(); }
LAUNCH.home = () => allies.find((s) => s.kind === 'hss' && !s.dead) || null;
/* 開始出擊。full＝完整版（首次）；短版直接從軌道上充能開始 */
function launchBegin(full) {
  const P = player, h = LAUNCH.home(); if (!h || !HANGAR.ready) return false; hangarParked();
  const kind = P.orig && !P.orig.dead ? P.orig.kind : Math.random() < 0.5 ? 'fgt' : 'ifgt';
  const s = mkShip(kind, h.x, h.y, h.z, 0); allies.splice(allies.indexOf(s), 1); s.q = P.q; s.hidden = true; s.isPlayer = false; P.ship = s;
  P.dead = false; P.target = null; P.w.set(0, 0, 0); P.vel.set(0, 0, 0); P.thr = 0; P.boost = false; P.shield = P.shieldMax; P.hull = P.hullMax; P.energy = P.heat = 100; P.missiles = 8; P.needSupply = false; P.resT = 0; P.resting = false; P.supplyTgt = null;
  Object.assign(LAUNCH, { on: true, full, st0: h, x: 0, v: 0, charge: 0, kicked: false, wave: -400, count: LAUNCH.count + 1 });
  if (full) { LAUNCH.y = RAIL.bayY; LAUNCH.z = RAIL.z0; LAUNCH.lit = -400; LAUNCH.door = 0; launchState('boot'); } else { LAUNCH.y = 0; LAUNCH.z = -RAIL.len; LAUNCH.lit = -200; LAUNCH.door = 1; launchState('ready'); }
  cam.mode = 'cockpit'; h.hidden = true; povReset(); launchPose(); setCenter('', false); document.body.classList.add('launching'); setVeil('#000', 1, 0); setTimeout(() => setVeil('#000', 0, full ? 1.4 : 0.5), 60); return true;
}
function launchState(st) { LAUNCH.st = st; LAUNCH.t = 0; launchCue(st); }
function launchCue(st) {   // B15 會換成專用音效
  if (st === 'doors') FPVAudio.play('cannon', { vol: 0.5, rate: 0.5, wet: 0.5 }); if (st === 'shoot') { FPVAudio.boost(); FPVAudio.play('beam_fire', { vol: 0.9, rate: 0.8, wet: 0.3 }); }
}
function launchPose() {
  const P = player, L = LAUNCH, h = L.st0; railFrame(h); P.q.copy(L.Q); P.pos.set(L.x, L.y, L.z).applyQuaternion(L.Q).add(L.O);
  P.vel.set(0, 0, L.v).applyQuaternion(L.Q); P.vel.x += h.vx || 0; P.vel.y += h.vy || 0; P.vel.z += h.vz || 0;
  const s = P.ship; s.x = P.pos.x; s.y = P.pos.y; s.z = P.pos.z; s.vx = P.vel.x; s.vy = P.vel.y; s.vz = P.vel.z;
}
/* 結束：正式進入飛行。skip＝跳過（直接放到離軌的位置與速度） */
function launchRelease(skip) {
  const P = player, L = LAUNCH, s = P.ship; if (!L.on) return;
  if (skip) { L.x = L.y = 0; L.z = 12; L.v = LAUNCH_ACC * LAUNCH_T.shoot; launchPose(); }
  if (L.st0) L.st0.hidden = false; L.on = false; HANGAR.root.visible = false; document.body.classList.remove('launching');
  s.isPlayer = true; allies.push(s); if (!P.orig || P.orig.dead) { P.orig = s; s.isOrig = true; }
  P.thr = 1; POV.extA.set(0, 0, 0); if (skip) { povReset(); POV.lastV.copy(P.vel); } else povKick(0, 0, 0.9, 0.35, 0, 0); setVeil('#000', 0, 0.2);
}
/* 中止：切換角色或空間站被毀 */
function launchAbort(eject) {
  const L = LAUNCH; if (!L.on) return; if (eject) { launchRelease(true); return; }
  if (L.st0) L.st0.hidden = false; L.on = false; HANGAR.root.visible = false; POV.extA.set(0, 0, 0); document.body.classList.remove('launching'); player.ship = null; setVeil('#000', 0, 0.2);
}
function launchStep(dt) {
  const L = LAUNCH, P = player, k = input.keys, T_ = LAUNCH_T; input.mx = input.my = 0;
  if (!L.st0 || L.st0.dead) { launchAbort(true); return; }
  L.t += dt; P.shield = P.shieldMax; P.hull = P.hullMax; cam.shake *= Math.exp(-dt * 5);
  if (L.st === 'boot') { if (L.t > T_.boot) launchState('lift'); }
  else if (L.st === 'lift') { const u = clamp(L.t / (T_.lift - 0.8), 0, 1); L.y = RAIL.bayY * (1 - smooth(u)); POV.rumble = 0.35 * (u < 1 ? 1 : 0); if (u >= 1 && !L.kicked) { L.kicked = true; povKick(0, -0.55, 0.12, 0.5, 0, 0.1); cam.shake = 0.5; FPVAudio.play('hit_hull', { vol: 0.7, rate: 0.6, wet: 0.5 }); } if (L.t > T_.lift) launchState('doors'); }
  else if (L.st === 'doors') { L.door = smooth(clamp(L.t / 2.6, 0, 1)); L.lit = lerp(-RAIL.len, 20, clamp((L.t - 1.0) / 2.6, 0, 1)); L.z = lerp(RAIL.z0, -RAIL.len, smooth(clamp((L.t - 0.6) / 3, 0, 1))); if (L.t > T_.doors) launchState('ready'); }
  else if (L.st === 'ready') {   // 等玩家推油門；短版自動
    L.lit = Math.max(L.lit, lerp(-200, 20, clamp(L.t / 0.6, 0, 1)));
    const go = !L.full || k.KeyW || k.ShiftLeft || input.lmb || L.t > T_.ready || L.charge > 0;
    if (go) { L.charge = Math.min(1, L.charge + dt / (L.full ? T_.spool : 0.8)); P.thr = L.charge; POV.rumble = L.charge * 0.9; L.wave = -RAIL.len + ((L.t * 420) % 340); if (L.charge >= 1) launchState('shoot'); }
  } else if (L.st === 'shoot') {
    L.v += LAUNCH_ACC * dt; L.z += L.v * dt; const u = clamp(L.t / T_.shoot, 0, 1); POV.extA.z = 190 * Math.min(1, L.t * 5); POV.rumble = 1.2; cam.shake = Math.max(cam.shake, 0.22 + 0.2 * u); L.wave = L.z + 30;
  }
  launchPose();
  if (L.st === 'shoot' && L.z >= 0) launchRelease(false);
}
/* 每幀：把軌道與機庫擺到機身座標，並處理燈光 */
function launchView(dt) {
  const L = LAUNCH; if (!L.on) { for (const l of hangarLight) l.intensity = 0; hangarFill.intensity = 0; return; }
  const a = fleet.kinds[player.ship.kind].anchors.HP_COCKPIT || _la.set(0, 0, 0), R = HANGAR.root;
  R.position.set(-L.x - a.x, -L.y - a.y, -L.z - a.z); R.visible = true; const low = L.st === 'boot' || L.st === 'lift', U = HU(); U.uRoot.value.copy(R.position); hangarSet(L.lit, L.wave, L.door, low ? L.y : 0); hangarAnimate(dt);
  HANGAR.bay.visible = low; HANGAR.rail.visible = L.y > -16; U.uStart.value = low ? smooth(clamp((L.y + 24) / 14, 0, 1)) : 1; U.uRed.value = L.st === 'lift' || (L.st === 'doors' && L.t < 2.8) ? 1 : 0; U.uBay.value = L.st === 'boot' ? clamp(0.25 + L.t * 0.3, 0, 1) : 1;
  HANGAR.N.Carriage.position.z = L.z; HANGAR.N.Carriage.visible = !low;
  // 兩盞燈架光：依位置在前後燈架之間循環，彈射時會一明一暗掃過艙內
  const gap = 20, z = L.z, onRail = L.y > -4; for (let i = 0; i < 2; i++) { const gz = (Math.floor(z / gap) + i) * gap, lit = L.lit > gz || !onRail; hangarLight[i].position.set(0, (onRail ? 12 : 8) - L.y * 0 - a.y, gz - z - a.z); hangarLight[i].intensity = (lit ? (onRail ? 0.75 : 0.5) : 0.03) * Math.PI * (1 - Math.min(1, Math.abs(gz - z) / 26)); }
  const boot = L.st === 'boot' ? clamp(L.t / 3, 0.08, 1) : 1; hangarFill.intensity = (onRail ? 0.10 : 0.16) * Math.PI; cockKey.intensity = clamp((z + 60) / 60, 0, 1) * cockKey.intensity; cockFill.intensity = 0.45 * Math.PI * boot;
}
const LAUNCH_STR = {
  en: { boot: 'SYSTEMS ONLINE', lift: 'LIFT TO LAUNCH RAIL', doors: 'BLAST DOORS OPENING', ready: 'PUSH THROTTLE TO LAUNCH [W]', spool: 'CATAPULT CHARGING', shoot: 'LAUNCH', skip: '[Space] skip', lab: ['LAUNCH', 'Full, then short', 'Short', 'Off'] },
  zh: { boot: '系統啟動', lift: '升往發射軌道', doors: '氣密門開啟', ready: '推油門確認發射 [W]', spool: '彈射器充能', shoot: '出擊', skip: '[Space] 跳過', lab: ['出擊演出', '首次完整', '短版', '關閉'] },
  ja: { boot: 'システム起動', lift: '発進レールへ上昇', doors: '気密扉オープン', ready: 'スロットルを押して発進 [W]', spool: 'カタパルト充電中', shoot: '発進', skip: '[Space] スキップ', lab: ['発進演出', '初回は完全版', '短縮版', 'オフ'] },
  ko: { boot: '시스템 가동', lift: '발사 레일로 상승', doors: '기밀문 개방', ready: '스로틀을 밀어 발진 [W]', spool: '사출기 충전 중', shoot: '발진', skip: '[Space] 건너뛰기', lab: ['발진 연출', '첫 회 전체', '짧게', '끄기'] }
};
for (const l in LAUNCH_STR) LAUNCH_STR[l].lab.forEach((t, i) => { STR[l]['lnch' + i] = t; });
function drawLaunchHud() {
  const L = LAUNCH, S = LAUNCH_STR[G.lang], cx = W / 2, y = H * 0.24; hx.save(); hx.textAlign = 'center'; hx.textBaseline = 'middle'; hx.shadowColor = '#000'; hx.shadowBlur = 6;
  const key = L.st === 'ready' && L.charge > 0 ? 'spool' : L.st; hx.fillStyle = L.st === 'ready' && L.charge === 0 ? 'rgba(255,217,138,' + (0.65 + 0.35 * Math.sin(L.t * 6)) + ')' : '#bfeaff'; hx.font = '15px "Space Mono","Noto Sans TC",monospace'; { const c = hx.fillStyle, tw = hx.measureText(S[key]).width + 34; hx.fillStyle = 'rgba(4,8,16,.62)'; hx.fillRect(cx - tw / 2, y - 14, tw, L.charge > 0 || L.st === 'shoot' ? (L.st === 'shoot' ? 64 : 42) : 28); hx.fillStyle = c; } hx.fillText(S[key], cx, y);
  if (L.charge > 0 || L.st === 'shoot') { const w = 220, p = L.st === 'shoot' ? clamp(1 + L.z / RAIL.len, 0, 1) : L.charge; hx.fillStyle = 'rgba(143,230,255,.18)'; hx.fillRect(cx - w / 2, y + 16, w, 5); hx.fillStyle = L.st === 'shoot' ? '#ffd98a' : '#8fe6ff'; hx.fillRect(cx - w / 2, y + 16, w * p, 5); if (L.st === 'shoot') hx.fillText(Math.round(L.v) + ' m/s', cx, y + 38); }
  hx.font = '11px "Space Mono","Noto Sans TC",monospace'; hx.fillStyle = 'rgba(200,220,240,.55)'; hx.fillText(S.skip, cx, H - 26); hx.restore();
}
