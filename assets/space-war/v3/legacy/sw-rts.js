/* sw-rts.js — v3 build 12：指揮官操作（RTS 習慣）
 * 左鍵：點選／框選／雙擊同型艦　右鍵：下令（敵艦＝集火、空處＝移動）　右鍵拖曳：旋轉　中鍵拖曳：平移
 * 滾輪：朝游標縮放　Q/E：指令平面高度　F：聚焦選取　Home：回空間站　Shift/Ctrl+1–9：編隊　Ctrl+A：全選 */
'use strict';
const RTS = { h: 0, groups: {}, mx: 0, my: 0, over: false, lastClick: 0, lx: 0, ly: 0, lastKey: 0, lastN: 0, pan: null, rx: 0, ry: 0 };
const rtsActive = () => G.started && !G.paused && !G.choosing && G.control && G.role === 'commander' && G.doom === 0;
const rtsKind = (u) => (u.kind === 'fgt' || u.kind === 'ifgt' ? 'fgt' : u.kind);

function rtsCentroid(list) { const c = { x: 0, y: 0, z: 0 }; for (const u of list) { c.x += u.x; c.y += u.y; c.z += u.z; } const n = list.length || 1; c.x /= n; c.y /= n; c.z /= n; return c; }
function rtsPlaneY() { const s = selectedAlive(); return (s.length ? rtsCentroid(s).y : TOMB_POS.y) + RTS.h; }
function rtsSpacing(us) { let r = 0; for (const u of us) r += u.rad; return clamp(r / (us.length || 1) * 2.4, 140, 650); }
/* 游標指到的指令點（指令平面上；太遠或看不到平面回傳 null） */
function rtsPoint(mx, my) {
  const g = groundPoint(mx, my, rtsPlaneY()); if (!g || Math.hypot(g.x - TOMB_POS.x, g.z - TOMB_POS.z) > ARENA_R * 1.3) return null;
  if (G.tomb) { const dd = Math.hypot(g.x - TOMB_POS.x, g.z - TOMB_POS.z); if (dd < TOMB_AURA + 200) { const f = (TOMB_AURA + 200) / (dd || 1); g.x = TOMB_POS.x + (g.x - TOMB_POS.x) * f; g.z = TOMB_POS.z + (g.z - TOMB_POS.z) * f; } }
  return g;
}
/* 移動：向日葵陣形（大艦在中心），避免全部疊在同一點 */
function rtsMove(p) {
  const us = orderable().slice().sort((a, b) => b.rad - a.rad); if (!us.length) return;
  const sp = rtsSpacing(us);
  us.forEach((u, i) => { const rd = us.length > 1 ? sp * Math.sqrt(i) * 0.9 : 0, a = i * 2.399963; issueOrder([u], { type: 'move', x: p.x + Math.cos(a) * rd, y: p.y + Math.sin(i * 1.7) * rd * 0.25, z: p.z + Math.sin(a) * rd }); });
  cmdMark(p.x, p.y, p.z, '#8fe6ff'); FPVAudio.lock(true);
}
function rtsCommand(mx, my) {
  if (!orderable().length) return hudNote(L().rtsNone, '#ffb04a');
  const e = pickScreen(enemies, mx, my, 18); if (e) { orderFocus(e); return; }
  if (tombUnderCursor(mx, my)) { orderTomb(); return; }
  const p = rtsPoint(mx, my); if (p) rtsMove(p);
}
function rtsSelectClick(mx, my, shift) {
  const t = performance.now(), dbl = t - RTS.lastClick < 350 && Math.hypot(mx - RTS.lx, my - RTS.ly) < 10; RTS.lastClick = t; RTS.lx = mx; RTS.ly = my;
  const a = pickScreen(allies, mx, my, 16);
  if (!a || a.isPlayer) { if (!shift) selectUnits([], false); return; }
  if (dbl) { const k = rtsKind(a); selectUnits(allies.filter((u) => { if (u.dead || rtsKind(u) !== k) return false; const s = toScreen(u.x, u.y, u.z); return s.ok && s.x >= 0 && s.x <= W && s.y >= 0 && s.y <= H; }), shift); return; }
  if (shift && selected.indexOf(a) >= 0) { selected.splice(selected.indexOf(a), 1); updateCmdBar(); return; }
  selectUnits([a], shift);
}
function rtsFocus(list) {
  if (!list.length) return; const c = rtsCentroid(list); let far = 0; for (const u of list) far = Math.max(far, Math.hypot(u.x - c.x, u.y - c.y, u.z - c.z));
  ccT.tx = c.x; ccT.ty = c.y; ccT.tz = c.z; ccT.dist = clamp(far * 2.4 + 1800, 1500, 22000);
}
function rtsKey(e) {
  const code = e.code, mod = e.ctrlKey || e.metaKey || e.shiftKey || e.altKey, m = /^(?:Digit|Numpad)([1-9])$/.exec(code);
  if (m) {
    e.preventDefault(); const n = +m[1];
    if (mod) { const us = orderable(); if (us.length) { RTS.groups[n] = us.slice(); hudNote(L().rtsSet(n, us.length), '#7dffb0'); } return; }
    const g = (RTS.groups[n] || []).filter((u) => !u.dead);
    if (g.length) { selectUnits(g, false); const t = performance.now(); if (RTS.lastN === n && t - RTS.lastKey < 400) rtsFocus(g); RTS.lastN = n; RTS.lastKey = t; }
    else if (n <= 3) selectGroup(n);   // 還沒設定的 1–3：沿用原本的全部／戰機／大艦
    return;
  }
  if (code === 'KeyA' && (e.ctrlKey || e.metaKey)) { e.preventDefault(); selectGroup(1); return; }
  if (code === 'KeyF') rtsFocus(selectedAlive().length ? selected : allies.filter((u) => !u.dead && u.d.hp > 1000));
  if (code === 'Home') { e.preventDefault(); const h = allies.find((u) => u.kind === 'hss' && !u.dead); if (h) rtsFocus([h]); }
  if (code === 'KeyC') orderCharge(); if (code === 'KeyX') orderHold(); if (code === 'KeyT') orderTomb();
}

cv.addEventListener('mousedown', (e) => {
  if (!rtsActive()) return;
  const mx = e.clientX, my = e.clientY, mini = mx >= MINI.x && mx <= MINI.x + MINI.w && my >= MINI.y && my <= MINI.y + MINI.h;
  const miniPos = () => ({ x: MINI.X0 + (mx - MINI.x) / MINI.w * (MINI.X1 - MINI.X0), z: MINI.Z0 + (my - MINI.y) / MINI.h * (MINI.Z1 - MINI.Z0) });
  if (e.button === 1) { e.preventDefault(); RTS.pan = { x: mx, y: my }; return; }
  if (e.button === 2) {
    if (mini) { const p = miniPos(); if (orderable().length) rtsMove({ x: p.x, y: rtsPlaneY(), z: p.z }); return; }   // 小地圖右鍵：移動到該處
    drag.on = true; drag.rot = true; drag.moved = false; RTS.rx = drag.x0 = drag.x1 = mx; RTS.ry = drag.y0 = drag.y1 = my; return;
  }
  if (e.button === 0) {
    if (mini) { const p = miniPos(); ccT.tx = p.x; ccT.tz = p.z; return; }
    drag.on = true; drag.rot = false; drag.moved = false; drag.x0 = drag.x1 = mx; drag.y0 = drag.y1 = my; drag.shift = e.shiftKey;
  }
});
addEventListener('mouseup', (e) => {
  if (e.button === 1) RTS.pan = null;
  if (G.role !== 'commander' || !drag.on) return;
  if (e.button === 2 && drag.rot) { if (!drag.moved && rtsActive()) rtsCommand(e.clientX, e.clientY); drag.on = false; drag.rot = false; drag.moved = false; }
  if (e.button === 0 && !drag.rot) { if (rtsActive()) { if (drag.moved) boxSelect(); else rtsSelectClick(e.clientX, e.clientY, drag.shift); } drag.on = false; drag.moved = false; }
});
addEventListener('mousemove', (e) => {
  if (G.role !== 'commander') return;
  RTS.mx = e.clientX; RTS.my = e.clientY; RTS.over = e.target === cv || e.target === hudCv;
  if (RTS.pan) { const k = ccT.dist * 0.0011, dx = e.clientX - RTS.pan.x, dy = e.clientY - RTS.pan.y; ccT.tx += (-Math.cos(ccT.az) * dx - Math.sin(ccT.az) * dy) * k; ccT.tz += (Math.sin(ccT.az) * dx - Math.cos(ccT.az) * dy) * k; RTS.pan.x = e.clientX; RTS.pan.y = e.clientY; return; }
  if (!drag.on) return;
  if (drag.rot) {
    if (!drag.moved && Math.hypot(e.clientX - RTS.rx, e.clientY - RTS.ry) <= 6) return;
    drag.moved = true; ccT.az -= (e.clientX - drag.x1) * 0.005; ccT.pol = clamp(ccT.pol - (e.clientY - drag.y1) * 0.004, 0.12, 1.52); drag.x1 = e.clientX; drag.y1 = e.clientY; return;
  }
  drag.x1 = e.clientX; drag.y1 = e.clientY; if (Math.hypot(drag.x1 - drag.x0, drag.y1 - drag.y0) > 6) drag.moved = true;
});
cv.addEventListener('wheel', (e) => {
  if (G.role !== 'commander' || !G.started) return; e.preventDefault();
  const old = ccT.dist; ccT.dist = clamp(old * Math.exp(e.deltaY * 0.0012), 400, 45000);
  if (e.deltaY < 0) { const g = groundPoint(e.clientX, e.clientY, ccT.ty); if (g && Math.hypot(g.x - ccT.tx, g.z - ccT.tz) < old * 1.5) { const k = 1 - ccT.dist / old; ccT.tx += (g.x - ccT.tx) * k; ccT.tz += (g.z - ccT.tz) * k; } }   // 朝游標放大
}, { passive: false });
addEventListener('blur', () => { RTS.pan = null; for (const k in cmdKeys) cmdKeys[k] = false; });

/* ── HUD：編隊編號、垂直參考線、指令預覽、選取摘要 ── */
function rtsRing(x, y, z, r, col) {
  hx.strokeStyle = col; hx.beginPath(); let pen = false;
  for (let i = 0; i <= 32; i++) { const a = i / 32 * TAU, p = toScreen(x + Math.cos(a) * r, y, z + Math.sin(a) * r); if (!p.ok) { pen = false; continue; } if (pen) hx.lineTo(p.x, p.y); else hx.moveTo(p.x, p.y); pen = true; }
  hx.stroke();
}
function rtsDrop(x, y, z, col) {   // 垂直線落到戰場格線，看得出高低
  const a = toScreen(x, y, z), b = toScreen(x, TOMB_POS.y, z); if (!a.ok || !b.ok) return;
  hx.strokeStyle = col; hx.beginPath(); hx.moveTo(a.x, a.y); hx.lineTo(b.x, b.y); hx.stroke(); hx.fillStyle = col; hx.fillRect(b.x - 1.5, b.y - 1.5, 3, 3);
}
function rtsDraw() {
  if (G.doom > 0) return;
  const sel = selectedAlive(), Ltx = L(); hx.save(); hx.lineWidth = 1; hx.font = '10px "Space Mono", monospace'; hx.textAlign = 'left'; hx.textBaseline = 'middle';
  let n = 0; for (const u of sel) { if (u.d.cls === 'fgt') continue; if (++n > 40) break; rtsDrop(u.x, u.y, u.z, 'rgba(143,230,255,.28)'); }
  for (const k in RTS.groups) { const g = RTS.groups[k].filter((u) => !u.dead); if (!g.length) continue; const c = rtsCentroid(g), p = toScreen(c.x, c.y, c.z); if (p.ok) { hx.fillStyle = 'rgba(6,14,28,.8)'; hx.fillRect(p.x - 7, p.y - 24, 14, 13); hx.fillStyle = '#7dffb0'; hx.textAlign = 'center'; hx.fillText(k, p.x, p.y - 17); } }
  if (sel.length && RTS.over && !drag.on && !RTS.pan) {
    const e = pickScreen(enemies, RTS.mx, RTS.my, 18);
    if (e) { const p = toScreen(e.x, e.y, e.z); hx.strokeStyle = '#ff5a6e'; hx.lineWidth = 2; hx.beginPath(); hx.arc(p.x, p.y, 16, 0, TAU); hx.stroke(); hx.fillStyle = '#ff5a6e'; hx.textAlign = 'left'; hx.fillText(Ltx.rtsFocus, p.x + 20, p.y); }
    else if (!pickScreen(allies, RTS.mx, RTS.my, 16)) {
      const g = rtsPoint(RTS.mx, RTS.my);
      if (g) { const us = orderable(); rtsRing(g.x, g.y, g.z, Math.max(120, rtsSpacing(us) * Math.sqrt(Math.max(0, us.length - 1)) * 0.9), 'rgba(143,230,255,.55)'); rtsDrop(g.x, g.y, g.z, 'rgba(143,230,255,.6)'); const p = toScreen(g.x, g.y, g.z), dh = Math.round(g.y - TOMB_POS.y); if (p.ok) { hx.fillStyle = '#8fe6ff'; hx.textAlign = 'left'; hx.fillText(Ltx.rtsAlt + ' ' + (dh >= 0 ? '+' : '') + dh + ' m', p.x + 12, p.y - 8); } }
    }
  }
  if (sel.length) {
    const cnt_ = {}; for (const u of sel) { const k = rtsKind(u); cnt_[k] = (cnt_[k] || 0) + 1; }
    const txt = Object.keys(cnt_).map((k) => (Ltx.rtsNames[k] || k) + ' ' + cnt_[k]).join('  ·  ');
    hx.textAlign = 'center'; hx.fillStyle = '#cfe9ff'; hx.font = '12px "Space Mono", monospace'; hx.fillText(txt, W / 2, H - 70);
  }
  hx.restore();
}

/* ── 文字與按鈕 ── */
const RTS_STR = {
  en: { rtsFighters: 'Fighters', rtsCaps: 'Capitals', rtsNone: 'No units selected — left-click or drag to select', rtsFocus: 'FOCUS FIRE', rtsAlt: 'ALT', rtsSet: (n, c) => `GROUP ${n} SET (${c})`, rtsNames: { fgt: 'Fighter', frig: 'Frigate', cruis: 'Cruiser', ipc: 'IPC Cruiser', hss: 'HSS', xzd: 'Dreadnought', moon: 'Screwllum', awacs: 'SID' },
    keys: ['<b>Left-click / drag</b> select (double-click: same type)', '<b>Right-click</b> move / attack', '<b>Right-drag</b> rotate · <b>Middle-drag / WASD</b> pan', '<b>Wheel</b> zoom to cursor · <b>Q / E</b> order height', '<b>Shift or Ctrl + 1–9</b> set group · <b>1–9</b> recall (twice: go there)', '<b>F</b> focus selection · <b>Home</b> station · <b>Ctrl+A</b> all', '<b>C</b> charge · <b>X</b> hold · <b>T</b> focus Irontomb', '<b>Tab</b> Pilot · <b>M</b> music · <b>P / Esc</b> pause'] },
  zh: { rtsFighters: '全戰機', rtsCaps: '全大艦', rtsNone: '尚未選取單位——左鍵點選或拖曳框選', rtsFocus: '集火', rtsAlt: '高度', rtsSet: (n, c) => `編隊 ${n} 已設定（${c}）`, rtsNames: { fgt: '戰機', frig: '護衛艦', cruis: '巡洋艦', ipc: 'IPC 巡洋艦', hss: '空間站', xzd: '無畏艦', moon: '螺絲咕姆', awacs: '專用艦' },
    keys: ['<b>左鍵點選／框選</b>（雙擊：同型艦）', '<b>右鍵點擊</b> 移動／集火', '<b>右鍵拖曳</b> 旋轉・<b>中鍵拖曳／WASD</b> 平移', '<b>滾輪</b> 朝游標縮放・<b>Q / E</b> 指令高度', '<b>Shift 或 Ctrl + 1–9</b> 編隊・<b>1–9</b> 叫出（連按兩次飛過去）', '<b>F</b> 聚焦選取・<b>Home</b> 回空間站・<b>Ctrl+A</b> 全選', '<b>C</b> 衝鋒・<b>X</b> 固守・<b>T</b> 集火鐵墓', '<b>Tab</b> 飛行員・<b>M</b> 音樂・<b>P / Esc</b> 暫停'] },
  ja: { rtsFighters: '全戦闘機', rtsCaps: '全大型艦', rtsNone: 'ユニット未選択——左クリックかドラッグで選択', rtsFocus: '集中砲火', rtsAlt: '高度', rtsSet: (n, c) => `部隊 ${n} を登録（${c}）`, rtsNames: { fgt: '戦闘機', frig: '護衛艦', cruis: '巡洋艦', ipc: 'IPC巡洋艦', hss: 'ステーション', xzd: '弩級艦', moon: 'スクリューガム', awacs: '専用艦' },
    keys: ['<b>左クリック／ドラッグ</b> 選択（ダブルクリック：同型）', '<b>右クリック</b> 移動／攻撃', '<b>右ドラッグ</b> 回転・<b>中ドラッグ／WASD</b> 移動', '<b>ホイール</b> ズーム・<b>Q / E</b> 指令高度', '<b>Shift / Ctrl + 1–9</b> 部隊登録・<b>1–9</b> 呼出', '<b>F</b> 選択に注目・<b>Home</b> ステーション・<b>Ctrl+A</b> 全選択', '<b>C</b> 突撃・<b>X</b> 待機・<b>T</b> 鉄墓を集中砲火', '<b>Tab</b> パイロット・<b>M</b> 音楽・<b>P / Esc</b> 一時停止'] },
  ko: { rtsFighters: '전 전투기', rtsCaps: '전 대형함', rtsNone: '선택한 유닛 없음——좌클릭 또는 드래그로 선택', rtsFocus: '집중 사격', rtsAlt: '고도', rtsSet: (n, c) => `부대 ${n} 지정 (${c})`, rtsNames: { fgt: '전투기', frig: '호위함', cruis: '순양함', ipc: 'IPC 순양함', hss: '정거장', xzd: '드레드노트', moon: '스크루룸', awacs: '전용함' },
    keys: ['<b>좌클릭 / 드래그</b> 선택 (더블클릭: 같은 함종)', '<b>우클릭</b> 이동 / 공격', '<b>우 드래그</b> 회전・<b>휠 드래그 / WASD</b> 이동', '<b>휠</b> 확대/축소・<b>Q / E</b> 명령 고도', '<b>Shift / Ctrl + 1–9</b> 부대 지정・<b>1–9</b> 호출', '<b>F</b> 선택 보기・<b>Home</b> 정거장・<b>Ctrl+A</b> 전체', '<b>C</b> 돌격・<b>X</b> 대기・<b>T</b> 아이언툼 집중', '<b>Tab</b> 파일럿・<b>M</b> 음악・<b>P / Esc</b> 일시정지'] }
};
for (const l in RTS_STR) { const s = Object.assign({}, RTS_STR[l]); s.keysCmd = s.keys; delete s.keys; Object.assign(STR[l], s); }
(function () {
  const all = $('#b-c-all');
  const mk = (id, key, n) => { const b = document.createElement('button'); b.className = 'b-btn'; b.type = 'button'; b.id = id; b.dataset.i = key; b.addEventListener('click', () => { selectGroup(n); b.blur(); }); return b; };
  all.after(mk('b-c-fgt', 'rtsFighters', 2), mk('b-c-cap', 'rtsCaps', 3));
  applyLang(G.lang);
})();
