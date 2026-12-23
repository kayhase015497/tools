/* sw-gunner.js — v3 build 13：砲手模式（坐進主力艦，只操作艦炮與飛彈；艦體由 AI 航行。規則同 Godot 版）
 * 滑鼠瞄準　左鍵／Space：主砲（鎖定準星下的敵艦）＋脈衝砲　右鍵／Ctrl：飛彈　滾輪：縮放　Q/E：換艦　Tab：指揮官 */
'use strict';
const GUN = { h: 0, p: 0, fov: 62, tgt: null, bcd: 0, mcd: 0, pcd: 0, pn: 0, lmb: false, rmb: false, bmax: 1, mmax: 1, dir: new THREE.Vector3(0, 0, 1), up: new THREE.Vector3(0, 1, 0), cam: new THREE.Vector3(), note: '', noteT: 0 };
const gunUsable = (a) => a && !a.dead && a.d.cls !== 'fgt' && a.kind !== 'awacs' && a.kind !== 'moon' && (a.d.beam || a.d.msl);
const gunCandidates = () => allies.filter(gunUsable);
const GUN_MSL = { n: 3, dmg: 500, cd: 6 };
const gunRange = (s, t) => (t && t.isTomb ? 16000 : (s.d.range || 2000) * 2.2);   // 手動瞄準的主砲打得比自動火控遠
function gunNote(t) { GUN.note = t; GUN.noteT = 2; }

function gunPick(pref) {
  for (const u of pref) if (gunUsable(u)) return u;
  let best = null, bd = 1e18;
  for (const a of gunCandidates()) {   // 離鏡頭近的優先，巡洋艦加權（武裝齊全、視野好）
    const dd = (a.x - camera.position.x) ** 2 + (a.y - camera.position.y) ** 2 + (a.z - camera.position.z) ** 2 - (a.kind === 'cruis' || a.kind === 'ipc' ? 4e7 : 0);
    if (dd < bd) { bd = dd; best = a; }
  }
  return best;
}
function gunAim(sh) { GUN.dir.set(Math.sin(GUN.h) * Math.cos(GUN.p), Math.sin(GUN.p), Math.cos(GUN.h) * Math.cos(GUN.p)); GUN.up.set(-Math.sin(GUN.h) * Math.sin(GUN.p), Math.cos(GUN.p), -Math.cos(GUN.h) * Math.sin(GUN.p)); if (sh) GUN.cam.set(sh.x, sh.y, sh.z).addScaledVector(GUN.dir, -sh.rad * 2.6).addScaledVector(GUN.up, sh.rad * 1.3); }
function gunMan(sh) {
  G.gunShip = sh; GUN.tgt = null; GUN.bcd = GUN.mcd = 0;
  const e = nearest(sh, enemies, 20000), dx = e ? e.x - sh.x : Math.sin(sh.h), dy = e ? e.y - sh.y : 0, dz = e ? e.z - sh.z : Math.cos(sh.h), l = Math.hypot(dx, dy, dz) || 1;
  GUN.h = Math.atan2(dx, dz); GUN.p = Math.asin(clamp(dy / l, -1, 1)); gunAim(sh);
  gunNote(L().gunManning + ' · ' + sh.d.name + ' ' + (sh.cs || '')); FPVAudio.lock(true);
}
function gunCycle(step) { const c = gunCandidates(); if (!c.length) return; const i = c.indexOf(G.gunShip); gunMan(c[i < 0 ? 0 : (i + step + c.length) % c.length]); }

/* 準星下的敵艦（角度容差隨目標大小） */
function gunUnder() {
  let best = null, bs = 1e9; const c = GUN.cam, d = GUN.dir;
  for (const e of enemies) {
    if (e.dead) continue; const vx = e.x - c.x, vy = e.y - c.y, vz = e.z - c.z, dist = Math.hypot(vx, vy, vz) || 1, ang = Math.acos(clamp((vx * d.x + vy * d.y + vz * d.z) / dist, -1, 1));
    const tol = Math.max(0.03 * (GUN.fov / 62), Math.atan(e.rad / dist) * 1.35), sc = ang / tol; if (ang < tol && sc < bs) { bs = sc; best = e; }
  }
  if (!best && G.tomb) for (let i = 0; i < TOMB_PARTS.length; i++) {   // 劇情／自由模式：艦炮也能直接轟鐵墓
    tombPartPos(i, V3); const vx = V3.x - c.x, vy = V3.y - c.y, vz = V3.z - c.z, dist = Math.hypot(vx, vy, vz) || 1;
    if (Math.acos(clamp((vx * d.x + vy * d.y + vz * d.z) / dist, -1, 1)) < Math.atan(TOMB_PARTS[i][3] * TOMB_SCALE / dist)) return Object.assign({}, tombTarget(G.gunShip));   // 複製一份：tombTarget 的物件是全艦隊共用的
  }
  return best;
}
function gunnerTick(dt) {
  if (G.role !== 'gunner') return;
  if (!gunUsable(G.gunShip)) { const n = gunPick([]); if (!n) { setRole('commander'); return; } gunMan(n); }
  const sh = G.gunShip, d = sh.d; gunAim(sh);
  GUN.tgt = gunUnder(); GUN.bcd -= dt; GUN.mcd -= dt; GUN.pcd -= dt; GUN.noteT -= dt;
  if (!G.control || G.doom > 0) return;
  const t = GUN.tgt, tdist = t ? Math.hypot(t.x - sh.x, t.y - sh.y, t.z - sh.z) : 0, range = gunRange(sh, t);
  if (GUN.lmb || input.keys.Space) {
    if (d.beam && GUN.bcd <= 0 && t) {
      if (tdist < range) { GUN.bcd = GUN.bmax = d.beam.cd * 0.7; for (let v = 0; v < d.beam.n; v++) fireBeamCannon(sh, t, d.beam); cam.shake = Math.max(cam.shake, 0.6); }
      else if (GUN.noteT <= 0) gunNote(L().gunRange);
    }
    if (GUN.pcd <= 0) {   // 脈衝砲：沿準星方向的曳光彈幕
      GUN.pcd = 0.1; const far = t ? Math.hypot(t.x - GUN.cam.x, t.y - GUN.cam.y, t.z - GUN.cam.z) : 3500, col = sh.kind === 'ipc' ? [1.0, 0.4, 0.5] : [0.4, 0.85, 1.0];
      for (let k = 0; k < 2; k++) {
        const g = fleet.gunWorld(sh, V), gx = g.x, gy = g.y, gz = g.z;
        const dx = GUN.cam.x + GUN.dir.x * far - gx + rnd(-8, 8), dy = GUN.cam.y + GUN.dir.y * far - gy + rnd(-8, 8), dz = GUN.cam.z + GUN.dir.z * far - gz + rnd(-8, 8), l = Math.hypot(dx, dy, dz) || 1;
        fire(sh, gx, gy, gz, dx / l, dy / l, dz / l, 2600, 45, 3.0, 90, col, 3.2);
      }
      if (++GUN.pn % 2 === 0) FPVAudio.play('blaster', { vol: 0.5, rate: 0.62, wet: 0.2, max: 4 });
    }
  }
  if ((GUN.rmb || input.keys.ControlLeft) && GUN.mcd <= 0) {
    let mt = t && !t.isTomb ? t : null;
    if (!mt) { let bs = 0; for (const e of enemies) { if (e.dead || e.d.cls === 'fgt') continue; const vx = e.x - GUN.cam.x, vy = e.y - GUN.cam.y, vz = e.z - GUN.cam.z, dist = Math.hypot(vx, vy, vz) || 1, ang = Math.acos(clamp((vx * GUN.dir.x + vy * GUN.dir.y + vz * GUN.dir.z) / dist, -1, 1)); if (ang < 0.3 && dist < 12000 && (0.3 - ang) * e.d.hp > bs) { bs = (0.3 - ang) * e.d.hp; mt = e; } } }   // 沒瞄到：自動鎖準星附近最大的艦
    if (mt) { const ms = d.msl || GUN_MSL; fireShipMissiles(sh, mt, ms); GUN.mcd = GUN.mmax = (ms.cd || 5) * 0.8; }
    else { gunNote(L().gunNoMsl); GUN.mcd = 0.5; }
  }
}
function gunnerCamera() {
  const sh = G.gunShip; if (!sh) return false; gunAim(sh);
  camera.position.copy(GUN.cam); camera.up.copy(GUN.up); camera.lookAt(GUN.cam.x + GUN.dir.x * 100, GUN.cam.y + GUN.dir.y * 100, GUN.cam.z + GUN.dir.z * 100); return true;
}
function gunnerHud(dt) {
  const sh = G.gunShip; if (!sh) return; const S = L(), cx = W / 2, cy = H / 2, t = GUN.tgt && !GUN.tgt.dead ? GUN.tgt : null;
  const inR = t && Math.hypot(t.x - sh.x, t.y - sh.y, t.z - sh.z) < gunRange(sh, t), col = t ? (inR ? '#ff5a6e' : '#ffb04a') : '#8fe6ff';
  hx.save(); hx.shadowColor = '#000'; hx.shadowBlur = 4; hx.strokeStyle = col; hx.lineWidth = 1.5; hx.beginPath(); hx.arc(cx, cy, 26, 0, TAU);
  for (const [ax, ay] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { hx.moveTo(cx + ax * 32, cy + ay * 32); hx.lineTo(cx + ax * 50, cy + ay * 50); }
  hx.stroke(); hx.fillStyle = col; hx.fillRect(cx - 1.5, cy - 1.5, 3, 3);
  hx.font = '11px "Space Mono", monospace'; hx.textAlign = 'center'; hx.textBaseline = 'middle';
  // 敵方大艦：畫面內加框，畫面外給邊緣箭頭（最近的 4 艘）
  const caps = enemies.filter((e) => !e.dead && e.d.hp > 1000).map((e) => ({ e, d: Math.hypot(e.x - sh.x, e.y - sh.y, e.z - sh.z) })).sort((a, b) => a.d - b.d);
  let off = 0; const inv = camera.quaternion.clone().invert(), pxr = pixelsPerRad();
  for (const c of caps) {
    const s = toScreen(c.e.x, c.e.y, c.e.z);
    if (s.ok && s.x > 0 && s.x < W && s.y > 0 && s.y < H) { if (c.e !== t) bracket(s.x, s.y, clamp(c.e.rad / c.d * pxr, 8, 70), 'rgba(255,90,110,.6)', 1); }
    else if (off < 4) { off++; V.set(c.e.x - camera.position.x, c.e.y - camera.position.y, c.e.z - camera.position.z).applyQuaternion(inv); const a = Math.atan2(-V.y, V.x), r = Math.min(W, H) * 0.36, x = cx + Math.cos(a) * r, y = cy + Math.sin(a) * r;
      hx.fillStyle = 'rgba(255,90,110,.85)'; hx.beginPath(); hx.moveTo(x + Math.cos(a) * 12, y + Math.sin(a) * 12); hx.lineTo(x + Math.cos(a + 2.5) * 9, y + Math.sin(a + 2.5) * 9); hx.lineTo(x + Math.cos(a - 2.5) * 9, y + Math.sin(a - 2.5) * 9); hx.fill(); }
  }
  if (t) { const s = toScreen(t.x, t.y, t.z), dist = Math.hypot(t.x - sh.x, t.y - sh.y, t.z - sh.z); if (s.ok) { bracket(s.x, s.y, clamp(t.rad / dist * pxr, 14, 120), col, 2); }
    hx.fillStyle = col; hx.fillText((t.isTomb ? 'IRONTOMB' : t.d.name) + ' · ' + fmtD(dist) + (inR ? '' : ' · ' + S.gunRange), cx, cy + 68);
    if (!t.isTomb && t.hpMax) { hx.fillStyle = 'rgba(0,0,0,.5)'; hx.fillRect(cx - 60, cy + 78, 120, 5); hx.fillStyle = '#ff5a6e'; hx.fillRect(cx - 60, cy + 78, 120 * clamp(t.hp / t.hpMax, 0, 1), 5); } }
  if (GUN.noteT > 0) { hx.fillStyle = '#ffd98a'; hx.font = '13px "Space Mono"'; hx.fillText(GUN.note, cx, cy - 76); }
  // 左下：本艦狀態；右下：武器冷卻
  const by = H - 92; bar(18, by, 190, 8, sh.shMax ? sh.sh / sh.shMax : 0, '#4aa8ff', 'SHIELD'); bar(18, by + 24, 190, 8, sh.hp / sh.hpMax, sh.hp / sh.hpMax < 0.35 ? '#ff4466' : '#7dffb0', 'HULL');
  hx.textAlign = 'left'; hx.fillStyle = '#cfe9ff'; hx.font = '12px "Space Mono"'; hx.fillText(sh.d.name + ' · ' + (sh.cs || ''), 18, by - 24);
  const wx = W - 208, ready = (cd, max) => 1 - clamp(cd / (max || 1), 0, 1);
  if (sh.d.beam) bar(wx, by - 24, 190, 8, ready(GUN.bcd, GUN.bmax), GUN.bcd <= 0 ? '#8fe6ff' : '#4a6a88', S.gunMain);
  bar(wx, by, 190, 8, ready(GUN.mcd, GUN.mmax), GUN.mcd <= 0 ? '#ffd24a' : '#806a30', S.gunMsl);
  hx.textAlign = 'right'; hx.fillStyle = '#9fb4cc'; hx.font = '11px "Space Mono"'; hx.fillText('KILLS ' + player.kills + '  HOSTILE ' + enemies.length + (G.mode === 'clash' ? '  WAVE ' + G.wave + '/' + CLASH_WAVES : ''), W - 18, by + 26);
  hx.textAlign = 'center'; hx.fillText(S.gunHelp, cx, H - 40);
  hx.restore();
}

cv.addEventListener('mousedown', (e) => {
  if (!G.started || G.paused || G.choosing || !G.control || G.role !== 'gunner') return;
  if (document.pointerLockElement !== cv && cv.requestPointerLock) cv.requestPointerLock();
  if (e.button === 0) GUN.lmb = true; if (e.button === 2) GUN.rmb = true;
});
addEventListener('mouseup', (e) => { if (e.button === 0) GUN.lmb = false; if (e.button === 2) GUN.rmb = false; });
addEventListener('blur', () => { GUN.lmb = GUN.rmb = false; });
addEventListener('mousemove', (e) => {
  if (G.role !== 'gunner' || G.paused || document.pointerLockElement !== cv) return;
  const k = 0.0022 * GUN.fov / 62; GUN.h -= e.movementX * k; GUN.p = clamp(GUN.p - e.movementY * k, -1.45, 1.45);
});
cv.addEventListener('wheel', (e) => { if (G.role !== 'gunner' || !G.started) return; e.preventDefault(); GUN.fov = clamp(GUN.fov * Math.exp(e.deltaY * 0.001), 14, 80); }, { passive: false });
function gunnerKey(e) { if (e.code === 'KeyQ') gunCycle(-1); if (e.code === 'KeyE') gunCycle(1); }

/* ── 文字與按鈕 ── */
const GUN_STR = {
  en: { gunner: 'Gunner', chooseGun: 'Man a warship’s guns [3]', gunManning: 'MANNING', gunRange: 'OUT OF RANGE', gunNoMsl: 'NO MISSILE TARGET', gunMain: 'MAIN CANNON', gunMsl: 'MISSILES', gunHelp: 'Q/E switch ship · Wheel zoom · Tab commander',
    keysGunner: ['<b>Mouse</b> aim the guns', '<b>LMB / Space</b> main cannon + pulse guns', '<b>RMB / Ctrl</b> missile salvo', '<b>Wheel</b> zoom', '<b>Q / E</b> switch ship', '<b>Tab</b> Commander · <b>M</b> music · <b>P</b> pause'] },
  zh: { gunner: '砲手', chooseGun: '操作戰艦艦炮 [3]', gunManning: '接管火控', gunRange: '超出射程', gunNoMsl: '沒有飛彈目標', gunMain: '主砲', gunMsl: '飛彈', gunHelp: 'Q/E 換艦・滾輪縮放・Tab 指揮官',
    keysGunner: ['<b>滑鼠</b> 瞄準', '<b>左鍵／Space</b> 主砲＋脈衝砲', '<b>右鍵／Ctrl</b> 飛彈齊射', '<b>滾輪</b> 縮放', '<b>Q / E</b> 換艦', '<b>Tab</b> 指揮官・<b>M</b> 音樂・<b>P</b> 暫停'] },
  ja: { gunner: '砲手', chooseGun: '軍艦の砲を操作 [3]', gunManning: '火器管制', gunRange: '射程外', gunNoMsl: 'ミサイル目標なし', gunMain: '主砲', gunMsl: 'ミサイル', gunHelp: 'Q/E 艦を切替・ホイールでズーム・Tab 指揮官',
    keysGunner: ['<b>マウス</b> 照準', '<b>左クリック／Space</b> 主砲＋パルス砲', '<b>右クリック／Ctrl</b> ミサイル斉射', '<b>ホイール</b> ズーム', '<b>Q / E</b> 艦を切替', '<b>Tab</b> 指揮官・<b>M</b> 音楽・<b>P</b> 一時停止'] },
  ko: { gunner: '포수', chooseGun: '전함 함포 조작 [3]', gunManning: '화기 관제', gunRange: '사거리 밖', gunNoMsl: '미사일 표적 없음', gunMain: '주포', gunMsl: '미사일', gunHelp: 'Q/E 함선 전환・휠 확대・Tab 지휘관',
    keysGunner: ['<b>마우스</b> 조준', '<b>좌클릭 / Space</b> 주포+펄스포', '<b>우클릭 / Ctrl</b> 미사일 일제사격', '<b>휠</b> 확대/축소', '<b>Q / E</b> 함선 전환', '<b>Tab</b> 지휘관・<b>M</b> 음악・<b>P</b> 일시정지'] }
};
for (const l in GUN_STR) Object.assign(STR[l], GUN_STR[l]);
(function () {
  const mk = (id, key, fn) => { const b = document.createElement('button'); b.className = 'b-btn'; b.type = 'button'; b.id = id; b.dataset.i = key; b.addEventListener('click', fn); return b; };
  const rb = mk('b-role-gun', 'gunner', () => { selRole = 'gunner'; setSel('#b-rolesel', selRole); renderKeys(); }); rb.dataset.v = 'gunner'; $('#b-rolesel').appendChild(rb);
  $('#b-ch-hss').after(mk('b-ch-gun', 'chooseGun', () => { G.choosing = false; chooseEl.classList.remove('on'); setRole('gunner'); }));
  applyLang(G.lang); setSel('#b-rolesel', selRole);
})();
