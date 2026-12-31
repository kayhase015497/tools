/* sw-menu.js — v3 build 61：主選單
 *
 * 左側是標題、模式、角色與出擊；語言列固定在右上角（每種語言用自己的文字寫，不必先看懂其他語言就能切換）。
 * 右側不放任何東西，讓給即時場景：劇本＝鐵墓、自由＝黑塔空間站、會戰＝兩軍對峙，選哪個模式就換哪個景。
 * 場景裡的艦艇只存在 MENU.a／MENU.e，不進 allies／enemies，按下出擊就整批丟掉，不影響戰局。 */
'use strict';
const MENU = { a: [], e: [], sc: '', ready: false, t: 0, fire: 0, cut: 0 };
for (const [l, t] of Object.entries({ en: ['PAUSED', 'Close'], zh: ['暫停', '關閉'], ja: ['一時停止', '閉じる'], ko: ['일시 정지', '닫기'] })) { STR[l].menuPause = t[0]; STR[l].menuClose = t[1]; }

/* ── 場景 ── */
const _mnF = new THREE.Vector3(), _mnR = new THREE.Vector3(), _mnU = new THREE.Vector3();
function menuShip(kind, x, y, z, h, o) {   // 座標以 TOMB_POS 為原點
  const s = mkShip(kind, TOMB_POS.x + x, TOMB_POS.y + y, TOMB_POS.z + z, h, o), L_ = s.side === 'a' ? allies : enemies; L_.splice(L_.indexOf(s), 1); s.spd = o && o.v || 0; s.thr = .8; FWD(s, V); s.vx = V.x * s.spd; s.vy = V.y * s.spd; s.vz = V.z * s.spd; (s.side === 'a' ? MENU.a : MENU.e).push(s); return s;
}
const MENU_SC = {
  script: { from: [-1500, 1500, 11800], at: [-150, 2700, 0], shift: .27, fov: 42, sway: [420, 160], make() {
    menuShip('cruis', -960, 1190, 9850, Math.PI - .5, { v: 10 }); menuShip('ipc', -620, 1130, 8500, Math.PI - .4, { v: 10 }); menuShip('cruis', -1750, 1010, 8300, Math.PI - .4, { v: 10 });
    for (let i = 0; i < 9; i++) menuShip('frig', -2000 + i * 270, 1080 + (i * 397 % 620), 9900 - (i * 911 % 1900), Math.PI - .4, { v: 13 });
  } },
  free: { from: [-900, 330, 9900], at: [900, 60, 8000], shift: .36, fov: 44, sway: [260, 90], make() {
    menuShip('hss', 900, 0, 7700, .95); menuShip('cruis', 3300, 700, 5600, 1.2, { v: 8 }); menuShip('ipc', 500, -900, 5600, 1.1, { v: 8 }); menuShip('cruis', 1500, 1100, 4300, 1.2, { v: 8 });
    for (let i = 0; i < 6; i++) menuShip(i % 2 ? 'ifgt' : 'fgt', -640 + i * 30, 262 + (i % 3) * 13, 9640 - i * 44, 1.25, { v: 7 });
  } },
  swarm: { from: [-520, -120, 8900], at: [0, 40, 7900], shift: .30, fov: 44, sway: [120, 60], make() { const s = menuShip('king', 0, 0, 7900, -.42), go = () => { if (MENU.sc !== 'swarm' || G.started || SWARM.roam) return; SWARM.clear(); SWARM.roam = s; KING.begin(s); for (let i = 0; i < 5; i++) SWARM.cloud(s.x + rnd(-600, 600), s.y + rnd(-600, 600), s.z + rnd(-600, 600), 0, 0, 0, SWARM.cap * .16, 1, 600); }; SWARM.loadAll().then(go); } },
  clash: { from: [-1500, 700, 10000], at: [900, 0, 6900], shift: .34, fov: 48, sway: [300, 110], make() {
    menuShip('xzd', 60, 60, 7300, 1.75); for (let i = 0; i < 5; i++) menuShip(i % 2 ? 'ipc' : 'cruis', -300 + (i % 3) * 700, 760 - i * 390, 5900 - (i % 2) * 900, 1.8);
    for (let i = 0; i < 7; i++) menuShip('frig', 200 + (i % 4) * 330, 640 - (i * 331 % 1300), 7900 - i * 330, 1.75);
    for (let i = 0; i < 9; i++) menuShip('whale', 3700 + (i % 3) * 620, 900 - (i * 467 % 1900), 5400 - (i % 4) * 900, -1.35, { k: 1.1 + (i % 3) * .3 });
  } }
};
const menuSwarmOff = () => { SWARM.roam = null; SWARM.clear(); KING.off(); };
function menuScene(k) {
  if (!MENU.ready || G.started || MENU.sc === k) return; const first = !MENU.sc; MENU.sc = k; MENU.a.length = MENU.e.length = 0; MENU.fire = .6;
  const go = () => { if (G.started || MENU.sc !== k) return; menuSwarmOff(); MENU.a.length = MENU.e.length = 0; MENU.t = 0; setTomb(k === 'script'); setScenery(k === 'clash' || k === 'swarm'); MENU_SC[k].make(); setVeil('#000', 0, first ? 1.6 : .5); };
  clearTimeout(MENU.cut); if (first) go(); else { setVeil('#000', 1, .18); MENU.cut = setTimeout(go, 200); }
}
function menuReady() { MENU.ready = true; menuScene(selMode); }
function menuLeave() { if (window.BOOT) BOOT.done();   // 出擊：清掉選單場景，黑幕歸位（劇本模式的開場依賴全黑）
  clearTimeout(MENU.cut); menuSwarmOff(); MENU.a.length = MENU.e.length = 0; MENU.sc = 'x'; setVeil('#000', 1, 0); void veil.offsetWidth; setTomb(true); setScenery(false); document.body.classList.remove('m-title');
}
function menuCam(dt) {
  const S = MENU_SC[MENU.sc] || MENU_SC.script, wide = innerWidth > 860; MENU.t += dt; const t = MENU.t, T0 = TOMB_POS;
  camera.position.set(T0.x + S.from[0] + Math.sin(t * .07) * S.sway[0], T0.y + S.from[1] + Math.sin(t * .05 + 1) * S.sway[1], T0.z + S.from[2]); camera.up.set(0, 1, 0);
  _mnF.set(T0.x + S.at[0], T0.y + S.at[1], T0.z + S.at[2]).sub(camera.position); const D = _mnF.length(); _mnR.crossVectors(_mnF, _mnU.set(0, 1, 0)).normalize();
  const sh = wide ? S.shift : 0; camera.lookAt(camera.position.x + _mnF.x - _mnR.x * D * sh, camera.position.y + _mnF.y, camera.position.z + _mnF.z - _mnR.z * D * sh);   // 主角推到右側，左側留給選單
  if (Math.abs(camera.fov - S.fov) > .05) { camera.fov = fovCur = S.fov; camera.updateProjectionMatrix(); } cam.x = camera.position.x; cam.y = camera.position.y; cam.z = camera.position.z;
  for (const L_ of [MENU.a, MENU.e]) for (const s of L_) { s.x += s.vx * dt; s.y += s.vy * dt; s.z += s.vz * dt; }
  if (SWARM.roam) SWARM.step(Math.min(dt, .05));
  if (MENU.sc === 'clash' && MENU.e.length && (MENU.fire -= dt) < 0) {   // 對峙的零星砲火
    MENU.fire = rnd(.25, .9); const ab = Math.random() < .6, big = MENU.a.filter((s) => s.kind !== 'frig'), A = ab ? big[(Math.random() * big.length) | 0] : MENU.e[(Math.random() * MENU.e.length) | 0], B = ab ? MENU.e[(Math.random() * MENU.e.length) | 0] : big[(Math.random() * big.length) | 0]; fleet.gunWorld(A, V); const j = B.rad * .5;
    fx.beam(V.x, V.y, V.z, B.x + rnd(-j, j), B.y + rnd(-j, j), B.z + rnd(-j, j), { color: ab ? [.5, 1.1, 1.8] : [1.5, .4, 1.7], width: 9, dur: .55 }); if (Math.random() < .5) impact(B.x + rnd(-j, j), B.y + rnd(-j, j), B.z + rnd(-j, j), 9, ab ? [.4, .8, 1] : [1, .3, .8]);
  }
}

/* ── 版面 ── */
function menuPaint() {
  const S = L(), h = $('#b-title h1'); if (!h || !h.dataset.m) return; const p = S.title.split(/\s*[·・]\s*/); h.innerHTML = '<span></span><i></i>'; h.children[0].textContent = p[0]; h.children[1].textContent = G.started ? S.menuPause : p[1] || ''; if (G.started) $('#b-go').textContent = S.resume; $('#b-legal').innerHTML = S.legal.replace(/<br\s*\/?>/g, ' ');
}
function menuLayout() {
  const ti = $('#b-title'), el = (c, id) => { const d = document.createElement('div'); d.className = c; if (id) d.id = id; return d; };
  const css = document.createElement('style'); css.textContent = `
  #b-title{display:grid;grid-template:auto 1fr auto/minmax(0,1fr);gap:0;padding:0;text-align:left;align-items:stretch;justify-content:stretch;overflow:hidden;background:linear-gradient(90deg,rgba(5,8,16,.93) 0,rgba(5,8,16,.8) 30%,rgba(5,8,16,.28) 56%,rgba(5,8,16,0) 78%),linear-gradient(0deg,rgba(5,8,16,.75),transparent 22%)}
  #b-title.paused{background:rgba(5,8,16,.82)}
  .m-top{display:flex;justify-content:flex-end;padding:clamp(12px,2.4vh,26px) clamp(16px,3.4vw,56px);z-index:3}
  #b-title #b-langsel{display:flex;gap:2px;flex-wrap:nowrap;align-items:center;background:rgba(7,12,24,.78);border:1px solid var(--line);border-radius:6px;padding:4px 5px 4px 12px}
  #b-langsel label{min-width:0!important;display:flex;align-items:center;margin-right:6px;color:var(--cyan)} #b-langsel svg{width:19px;height:19px;display:block}
  #b-langsel .b-btn{clip-path:none;border:0;background:none;color:#c3d0e0;font:500 14px "Noto Sans TC","Noto Sans JP","Noto Sans KR",sans-serif;letter-spacing:.02em;padding:8px 12px;border-radius:4px}
  #b-langsel .b-btn:hover{background:rgba(143,230,255,.12);color:#fff} #b-langsel .b-btn.on{background:var(--cyan);color:#07101f;font-weight:700}
  .m-main{min-height:0;overflow-y:auto;scrollbar-width:thin;display:flex;flex-direction:column;justify-content:safe center;gap:clamp(12px,2.3vh,24px);width:min(100%,640px);padding:6px clamp(16px,3.4vw,56px) 14px}
  #b-title h1{font-family:"Noto Sans TC","Noto Sans JP","Noto Sans KR",sans-serif;font-weight:700;letter-spacing:.01em;line-height:1.08;font-size:clamp(30px,4.3vw,62px);color:#f3f8ff;text-shadow:0 2px 30px rgba(0,0,0,.7);text-wrap:balance}
  #b-title h1 span{display:block} #b-title h1 i{display:block;font:400 clamp(13px,1.3vw,17px)/1.5 "Space Mono","Noto Sans TC","Noto Sans JP","Noto Sans KR",monospace;letter-spacing:.34em;color:var(--gold);margin-top:10px}
  #b-title #b-sub-t{color:#b7c4d6;font-size:clamp(13px,1.05vw,15px);line-height:1.7;max-width:46ch;margin-top:calc(-1*clamp(4px,1vh,12px))}
  #b-title #b-mode{display:flex;flex-direction:column;align-items:stretch;gap:4px;flex-wrap:nowrap} #b-mode>label{display:none}
  #b-mode .b-btn{clip-path:none;white-space:normal;text-align:left;letter-spacing:0;background:rgba(9,16,31,.42);border:0;border-left:3px solid rgba(143,230,255,.16);padding:clamp(8px,1.25vh,13px) 16px;color:#c3d0e0;transition:background .18s,border-color .18s}
  #b-mode b{display:block;font:700 clamp(16px,1.35vw,20px)/1.35 "Noto Sans TC","Noto Sans JP","Noto Sans KR",sans-serif} #b-mode small{display:block;font:400 13px/1.55 "Noto Sans TC","Noto Sans JP","Noto Sans KR",sans-serif;color:#93a3b8;margin-top:2px}
  #b-mode .b-btn:hover{background:rgba(24,46,80,.62)} #b-mode .b-btn.on{background:linear-gradient(90deg,rgba(46,112,160,.62),rgba(20,44,78,.28));border-left-color:var(--cyan);color:#fff} #b-mode .b-btn.on small{color:#c9dcec}
  .m-row{display:flex;flex-wrap:wrap;gap:10px 30px} #b-title .m-row .b-grp{justify-content:flex-start;gap:0;flex-wrap:nowrap} .m-row .b-grp label{min-width:0;margin-right:12px;letter-spacing:.06em;font-size:12px;font-family:"Noto Sans TC","Noto Sans JP","Noto Sans KR",sans-serif}
  .m-row .b-btn{clip-path:none;letter-spacing:.01em;font:500 13px "Noto Sans TC","Noto Sans JP","Noto Sans KR",sans-serif;padding:8px 13px;margin-left:-1px;color:#c3d0e0;background:rgba(9,16,31,.6)} .m-row .b-btn.on{background:rgba(143,230,255,.2);border-color:var(--cyan);color:#fff;position:relative;z-index:1}
  #b-title .m-act{display:flex;flex-wrap:wrap;justify-content:flex-start;align-items:center;gap:10px}
  #b-title #b-go{clip-path:none;border:0;border-radius:4px;background:var(--cyan);color:#06101f;font:700 clamp(17px,1.4vw,21px) "Noto Sans TC","Noto Sans JP","Noto Sans KR",sans-serif;letter-spacing:.05em;padding:15px 46px;box-shadow:0 0 34px rgba(143,230,255,.28)} #b-title #b-go:hover{background:#c4f2ff} #b-title #b-go:disabled{opacity:1;background:rgba(143,230,255,.16);color:#cfe9ff;box-shadow:none;font-weight:500;font-size:15px}
  .m-act .b-btn:not(#b-go){clip-path:none;border-radius:4px;letter-spacing:.02em;font:500 14px "Noto Sans TC","Noto Sans JP","Noto Sans KR",sans-serif;padding:11px 16px;background:rgba(9,16,31,.6);color:#d5e1ee} .m-act .b-btn:not(#b-go):hover{background:rgba(28,54,92,.8)} .m-act .b-btn.on:not(#b-go){border-color:var(--cyan);color:#fff}
  #b-title .b-btn:focus-visible{outline:2px solid var(--gold);outline-offset:2px}
  #b-title .b-panel{position:absolute;z-index:2;right:clamp(16px,3.4vw,56px);top:clamp(70px,11vh,104px);bottom:clamp(56px,9vh,84px);width:min(calc(100vw - 700px),760px);overflow-y:auto;scrollbar-width:thin;background:rgba(8,14,27,.93);border-radius:8px;padding:20px 24px 24px} #b-title.paused .b-panel{background:rgba(8,14,27,.97)}
  #b-title .b-panel #b-keys{grid-template-columns:repeat(auto-fit,minmax(270px,1fr));max-width:none;font-size:13px;gap:9px 26px;line-height:1.55;font-family:"Space Mono","Noto Sans TC","Noto Sans JP","Noto Sans KR",monospace}
  #b-title .b-panel .b-btn{clip-path:none;border-radius:3px;letter-spacing:.01em;font:500 13px "Noto Sans TC","Noto Sans JP","Noto Sans KR",sans-serif;padding:7px 13px;color:#c3d0e0} #b-title .b-panel .b-btn.on{background:rgba(143,230,255,.2);border-color:var(--cyan);color:#fff} #b-title .b-panel label{letter-spacing:.02em;font:500 13px "Noto Sans TC","Noto Sans JP","Noto Sans KR",sans-serif;color:#b7c4d6} #b-title .b-panel h3{letter-spacing:.08em;font-size:13px}
  .m-x{position:sticky;top:-8px;float:right;margin:-6px -8px 0 8px;width:34px;height:34px;border:1px solid var(--line);border-radius:4px;background:#0c1628;color:#dbe8f5;font-size:17px;line-height:1;cursor:pointer;z-index:2} .m-x:hover{background:#1b3558}
  .m-foot{padding:0 clamp(16px,3.4vw,56px) clamp(10px,1.8vh,20px);display:flex;gap:26px;align-items:flex-end;justify-content:space-between} #b-title #b-legal{max-width:none;font-size:11px!important;line-height:1.6;color:#8b9ab0;opacity:1} .m-ver{font:400 11px "Space Mono",monospace;color:#7788a0;white-space:nowrap}
  #b-title #b-hint-t,#b-title.paused #b-mode,#b-title.paused #b-rolesel,#b-title.paused #b-sub-t{display:none}
  body.m-title #b-left,body.m-title #b-boss,body.m-title #b-clock-wrap,body.m-title #b-radio,body.m-title #b-hint,body.m-title #b-hud,body.m-title #b-top{visibility:hidden}
  @media (max-width:1180px){#b-title .b-panel{width:auto;left:clamp(16px,3.4vw,56px)}}
  @media (max-width:860px){#b-title{background:linear-gradient(0deg,rgba(5,8,16,.95) 30%,rgba(5,8,16,.62))} .m-top{justify-content:center;padding:10px 10px 6px} #b-langsel .b-btn{padding:8px 8px;font-size:13px} #b-langsel{padding-left:8px!important} .m-main{width:100%} #b-title #b-go{flex:1 1 100%} .m-ver{display:none}}
  @media (max-height:640px){#b-mode small{display:none!important} #b-title #b-sub-t{display:none} #b-title h1{font-size:30px} #b-title h1 i{margin-top:2px}}
  @media (prefers-reduced-motion:reduce){#b-mode .b-btn{transition:none}}`; document.head.appendChild(css);
  const top = el('m-top'), main = el('m-main'), row = el('m-row'), act = $('#b-go').parentElement, foot = el('m-foot'), ver = el('m-ver'), lang = $('#b-langsel'), h = $('#b-title h1');
  h.removeAttribute('data-i'); h.dataset.m = 1; ver.textContent = 'v3 build ' + SW2.BUILD;
  const gl = lang.querySelector('label'); gl.removeAttribute('data-i'); gl.setAttribute('aria-label', 'Language'); gl.innerHTML = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" aria-hidden="true"><circle cx="12" cy="12" r="9.2"/><path d="M2.8 12h18.4M12 2.8c3 2.7 4.3 5.8 4.3 9.2s-1.3 6.5-4.3 9.2c-3-2.7-4.3-5.8-4.3-9.2S9 5.500 12 2.800z"/></svg>';
  lang.querySelectorAll('button').forEach((b) => { b.lang = SUBLANG[b.dataset.v] || b.dataset.v; if (b.dataset.v === 'zh') b.textContent = '繁體中文'; });
  const D = { script: ['script', 'hintScript'], free: ['free', 'hintFree'], clash: ['clash', 'hintClash'], swarm: ['swarm', 'hintSwarm'] }, md = $('#b-mode');
  for (const k of ['script', 'free', 'clash', 'swarm']) { const b = md.querySelector(`[data-v="${k}"]`); b.removeAttribute('data-i'); b.innerHTML = `<b data-i="${D[k][0]}"></b><small data-i="${D[k][1]}"></small>`; md.appendChild(b); b.addEventListener('click', () => menuScene(k)); }
  top.append(lang); row.append($('#b-rolesel'), $('#b-scalesel')); act.className = 'm-act'; act.append($('#b-go'), $('#b-restart'), ...$('#b-tabs').children); { const q = $('#b-benchgo'); if (q) act.append(q); } $('#b-tabs').remove();
  main.append(h, $('#b-sub-t'), md, row, act, $('#b-hint-t')); foot.append($('#b-legal'), ver); ti.append(top, main, foot, $('#b-p-set'), $('#b-p-keys'));
  const closeP = () => { ti.querySelectorAll('.b-panel.on').forEach((p) => p.classList.remove('on')); act.querySelectorAll('.b-btn.on').forEach((b) => b.classList.remove('on')); };
  for (const p of ti.querySelectorAll('.b-panel')) { const x = document.createElement('button'); x.type = 'button'; x.className = 'm-x'; x.textContent = '✕'; x.setAttribute('aria-label', 'Close'); x.onclick = closeP; p.prepend(x); }
  closeP(); $('#b-go').addEventListener('click', closeP);
  document.body.classList.add('m-title'); applyLang(G.lang); setSel('#b-mode', selMode); setSel('#b-rolesel', selRole); setSel('#b-voicesel', VOICE_SEL); if (MENU.ready) menuScene(selMode);
  addEventListener('keydown', (e) => {   // 標題畫面：上下選模式、Enter 出擊、Esc 收起面板
    if (G.started) return; const f = document.activeElement; if (e.code === 'Escape') { closeP(); return; } if (f && /INPUT|SELECT/.test(f.tagName)) return;
    if (e.code === 'ArrowUp' || e.code === 'ArrowDown') { const K = ['script', 'free', 'clash', 'swarm'], i = (K.indexOf(selMode) + (e.code === 'ArrowUp' ? 3 : 1)) % 4, b = md.querySelector(`[data-v="${K[i]}"]`); b.click(); b.focus(); e.preventDefault(); }
    else if (e.code === 'Enter' && (!f || f === document.body || md.contains(f)) && !$('#b-go').disabled) { e.preventDefault(); $('#b-go').click(); }
  });
}
