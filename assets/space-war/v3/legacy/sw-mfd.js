/* sw-mfd.js — v3 build 35：座艙三螢幕的內容＋會動的零件（操縱桿、扳機、油門、踏板）
 * 左＝AWACS 指派目標（含方向箭頭）、中＝目前鎖定、右＝下一個目標。輪流更新，每塊約 7 Hz。 */
'use strict';
const MFD = { scr: {}, turn: 0, last: 0, on: false };
function mfdInit() {
  for (const k of ['l', 'c', 'r']) {
    const n = CABIN.nodes['Scr_' + k.toUpperCase()]; if (!n) return; const c = document.createElement('canvas'); c.width = 384; c.height = 286; const t = new THREE.DataTexture(new Uint8Array(384 * 286 * 4), 384, 286); t.magFilter = THREE.LinearFilter; t.flipY = false; t.anisotropy = 4; t.generateMipmaps = true; t.minFilter = THREE.LinearMipmapLinearFilter;
    MFD.scr[k] = { c, g: c.getContext('2d', { willReadFrequently: true }), t }; n.traverse((m) => { if (m.isMesh) m.material = SW2.cabinMat.screenMat(t); });
  }
  MFD.on = true;
}
function mfdShip(g, kind, x, y, s, col) {   // 目標剪影（俯視線框）
  g.save(); g.translate(x, y); g.scale(s, s); g.strokeStyle = col; g.lineWidth = 2 / s; g.beginPath();
  if (kind === 'whale') { g.moveTo(0, -1); g.bezierCurveTo(.45, -.6, .42, .4, .16, .8); g.lineTo(.4, 1); g.lineTo(-.4, 1); g.lineTo(-.16, .8); g.bezierCurveTo(-.42, .4, -.45, -.6, 0, -1); g.moveTo(-.3, -.1); g.lineTo(-.75, .35); g.lineTo(-.28, .25); g.moveTo(.3, -.1); g.lineTo(.75, .35); g.lineTo(.28, .25); }
  else { g.moveTo(0, -.9); g.lineTo(.14, -.1); g.lineTo(.85, .5); g.lineTo(.18, .4); g.lineTo(.12, .8); g.lineTo(-.12, .8); g.lineTo(-.18, .4); g.lineTo(-.85, .5); g.lineTo(-.14, -.1); g.closePath(); }
  g.stroke(); g.restore();
}
function mfdBar(g, x, y, w, h, v, col) { g.fillStyle = 'rgba(140,200,230,.14)'; g.fillRect(x, y, w, h); g.fillStyle = col; g.fillRect(x, y, w * clamp(v, 0, 1), h); }
function mfdDraw(k) {
  const S = MFD.scr[k], g = S.g, w = 384, h = 286, P = player; g.fillStyle = '#02080c'; g.fillRect(0, 0, w, h); const F = '"Space Mono","Noto Sans TC",monospace';
  const aw = awacsUnit(), tgt = P.target && !P.target.dead ? P.target : null; let e, col, title, empty;
  if (k === 'l') { e = aw && P.suggest && !P.suggest.dead ? P.suggest : null; col = '#7dffb0'; title = 'AWACS'; empty = aw ? 'NO ASSIGNMENT' : 'DATALINK DOWN'; } else if (k === 'c') { e = tgt; col = '#ffd24a'; title = 'LOCK'; empty = 'NO LOCK'; } else { const n = nextTargetPreview(); e = n && n !== tgt ? n : null; col = '#8fe6ff'; title = 'NEXT [Y]'; empty = 'NO OTHER TARGET'; }
  g.fillStyle = col; g.globalAlpha = 0.16; g.fillRect(0, 0, w, 40); g.globalAlpha = 1; g.font = '700 24px ' + F; g.textBaseline = 'middle'; g.textAlign = 'left'; g.fillText(title, 14, 21);
  g.strokeStyle = col; g.globalAlpha = 0.5; g.lineWidth = 2; g.strokeRect(2, 2, w - 4, h - 4); g.beginPath(); g.moveTo(2, 40); g.lineTo(w - 2, 40); g.moveTo(2, h - 52); g.lineTo(w - 2, h - 52); g.stroke(); g.globalAlpha = 1;
  if (LAUNCH.on) { const st = { boot: 'BOOT', lift: 'LIFT', doors: 'DOORS', ready: LAUNCH.charge > 0 ? 'CHARGE' : 'READY', shoot: 'LAUNCH', arrest: 'ARREST', turn: 'TURN', down: 'LOWER', parked: 'REFIT' }[LAUNCH.st]; g.textAlign = 'center'; g.font = '700 46px ' + F; g.fillStyle = col; g.fillText(k === 'c' ? st : k === 'l' ? 'RAIL 01' : Math.round(LAUNCH.v) + ' m/s', w / 2, h * 0.47); if (k === 'c') mfdBar(g, 50, h * 0.66, w - 100, 14, LAUNCH.st === 'shoot' ? 1 + LAUNCH.z / RAIL.len : LAUNCH.charge, col); }
  else if (!e) { g.textAlign = 'center'; g.font = '26px ' + F; g.fillStyle = 'rgba(170,205,225,.45)'; g.fillText(empty, w / 2, h * 0.47); }
  else {
    const d = Math.hypot(e.x - P.pos.x, e.y - P.pos.y, e.z - P.pos.z); g.textAlign = 'left'; g.font = '700 27px ' + F; g.fillStyle = '#eaf6ff'; const nm = e.d.name.split(' '); g.fillText(nm[0], 16, 70); if (nm[1]) g.fillText(nm.slice(1).join(' '), 16, 100); g.font = '700 34px ' + F; g.fillStyle = col; g.fillText(fmtD(d), 16, 146);
    mfdBar(g, 16, 196, 210, 16, e.hpMax ? e.hp / e.hpMax : 1, '#ff5a6e'); g.font = '18px ' + F; g.fillStyle = 'rgba(200,225,240,.7)'; g.fillText(Math.round((e.hpMax ? e.hp / e.hpMax : 1) * 100) + '%', 16, 180);
    if (k === 'l') { V.set(e.x - P.pos.x, e.y - P.pos.y, e.z - P.pos.z).applyQuaternion(QT2.copy(P.q).invert()); const L_ = V.length() || 1, m = Math.hypot(V.x, V.y) || 1, front = V.z > 0, bx = 302, by = 136, r = 58; g.strokeStyle = 'rgba(125,255,176,.4)'; g.beginPath(); g.arc(bx, by, r, 0, TAU); g.stroke();
      if (front && m < 0.12 * L_) { g.fillStyle = col; g.beginPath(); g.arc(bx, by, 12, 0, TAU); g.fill(); } else { const ax = -V.x / m, ay = -V.y / m; g.fillStyle = front ? col : '#ffb04a'; g.beginPath(); g.moveTo(bx + ax * r, by + ay * r); g.lineTo(bx + ax * 18 - ay * 24, by + ay * 18 + ax * 24); g.lineTo(bx + ax * 18 + ay * 24, by + ay * 18 - ax * 24); g.fill(); } }
    else mfdShip(g, e.kind, 304, 134, 66, col);
  }
  // 底部狀態列：左＝護盾／船體、中＝速度／油門、右＝飛彈／加力
  g.font = '18px ' + F; g.textAlign = 'left'; g.fillStyle = '#9fc4d8';
  if (k === 'l') { g.fillText('SHD', 12, h - 38); mfdBar(g, 60, h - 45, 306, 12, P.shield / P.shieldMax, '#4aa8ff'); g.fillText('HUL', 12, h - 16); mfdBar(g, 60, h - 23, 306, 12, P.hull / P.hullMax, P.hull < P.hullMax * 0.35 ? '#ff4466' : '#7dffb0'); }
  else if (k === 'c') { g.font = '700 26px ' + F; g.fillStyle = '#eaf6ff'; g.fillText(Math.round(P.vel.length()) + ' m/s', 14, h - 26); g.textAlign = 'right'; g.fillText('THR ' + Math.round(P.thr * 100), w - 14, h - 26); }
  else { for (let i = 0; i < 8; i++) { g.fillStyle = i < P.missiles ? '#ffd24a' : 'rgba(255,210,74,.16)'; g.fillRect(14 + i * 25, h - 44, 16, 32); } mfdBar(g, 230, h - 45, 138, 12, P.energy / 100, '#ff9a4a'); mfdBar(g, 230, h - 23, 138, 12, P.heat / 100, '#ffd24a'); }
  S.t.image.data.set(g.getImageData(0, 0, w, h).data); S.t.needsUpdate = true;   // v3 build 64：畫布留在 CPU 端、直接上傳像素（原本每次都要從顯示卡讀回再傳，Firefox 上一次要好幾毫秒）
}
const CTRL = { sx: 0, sz: 0, tr: 0, th: 0, pl: 0, pr: 0 };
function cabinRig(dt) {
  if (!CABIN.ready) return; const N = CABIN.nodes, P = player, k = input.keys, live = G.control && !LAUNCH.on, a = 1 - Math.exp(-dt * 16);
  CTRL.sx += (clamp(P.w.x, -1.7, 1.7) * 0.15 - CTRL.sx) * a; CTRL.sz += (clamp(-P.w.y * 0.14 + P.w.z * 0.10, -0.3, 0.3) - CTRL.sz) * a; CTRL.tr += ((live && (input.lmb || k.Space) ? 1 : 0) - CTRL.tr) * (1 - Math.exp(-dt * 40)); CTRL.th += (P.thr + (P.boost ? 0.18 : 0) - CTRL.th) * (1 - Math.exp(-dt * 9));
  CTRL.pl += ((live && k.KeyA ? 1 : 0) - CTRL.pl) * a; CTRL.pr += ((live && k.KeyD ? 1 : 0) - CTRL.pr) * a;
  if (N.Stick) N.Stick.rotation.set(CTRL.sx, 0, CTRL.sz); if (N.Trigger) N.Trigger.rotation.x = CTRL.tr * 0.28;
  if (N.Throttle) { N.Throttle.position.z = CABIN.rest.Throttle.z + (CTRL.th - 0.5) * 0.15; N.Throttle.rotation.x = (CTRL.th - 0.5) * 0.25; }
  if (N.Pedal_L) { N.Pedal_L.position.z = CABIN.rest.Pedal_L.z + CTRL.pl * 0.05; N.Pedal_R.position.z = CABIN.rest.Pedal_R.z + CTRL.pr * 0.05; }
  const U = SW2.cabinMat.CABU, low = 1 - clamp(P.hull / P.hullMax / 0.4, 0, 1), boot = LAUNCH.on && LAUNCH.st === 'boot' ? LAUNCH.t : 9; U.power.value = boot > 3 ? 1 : boot < 0.8 ? 0 : (Math.sin(boot * 40) > 0 ? 1 : 0.25) * clamp((boot - 0.6) / 2, 0, 1); U.damage.value = low; U.alarm.value = low > 0 ? 1 : (G.t - P.lastHit < 0.6 ? 0.7 : 0);
  if (P.ship && CABIN.kind !== P.ship.kind) { CABIN.kind = P.ship.kind; const ipc = CABIN.kind === 'ifgt'; if (ipc) { U.accent.value.set(1.0, 0.42, 0.10); U.tint.value.set(1.25, 1.02, 0.88); } else { U.accent.value.set(0.16, 0.82, 1.0); U.tint.value.set(0.92, 1.0, 1.15); } cockFill.color.set(ipc ? 0xff8a3c : 0x35c8ff); }
  const now = performance.now(); if (MFD.on && now - MFD.last > 48) { MFD.last = now; mfdDraw(['l', 'c', 'r'][MFD.turn++ % 3]); }
}
