/* battle-main.js（v3 build 11：會戰模式） — 啟動、載入、主迴圈、除錯介面 */
'use strict';
let lastT = 0, assetsReady = false;
function frame(now) {
  requestAnimationFrame(frame);
  const raw = now - lastT; if (!BENCH.on) governor(raw);
  const dt = BENCH.on ? 1 / 60 : Math.min(0.05, raw / 1000 || 0.016); lastT = now;
  if (!assetsReady) return;
  if (BENCH.on && BENCH.i < 0) { benchStart(); return; }
  PERF.begin();
  let dtS = dt; const running = G.started && !G.paused && !G.choosing && !PHOTO.on;
  if (running) {
    dtS = dirTime(dt, dt); stepWorld(dtS);
    if (G.role === 'commander' && G.doom === 0) updateCommanderCamera(dt);
    if (DYING.free) FPVAudio.engine(0, false, 0); else FPVAudio.engine(G.role === 'pilot' ? clamp(player.vel.length() / 300, 0, 1) : G.role === 'gunner' ? 0.12 : 0, G.role === 'pilot' && player.boost, G.role === 'pilot' && !player.dead ? (LAUNCH.on ? Math.max(0, LAUNCH.charge) * .8 + (LAUNCH.st === 'shoot' ? .3 : 0) : player.thr) : 0);
  }
  PERF.mark('sim');
  placeCamera(dt); FPVAudio.listener(camera); if (G.started) FPVAudio.hum(allies, enemies);
  if (G.started) fleet.update(allies, enemies); else fleet.update(MENU.a, MENU.e);
  SWARM.draw(); SWARM.buzzStep();
  for (const s of allies) { s.sel = false; s.ring = false; }
  if (G.role === 'commander') for (const s of selected) { if (!s.dead) { s.sel = true; s.ring = s.d.hp > 1000; } }
  frameUpdate(dt); PERF.mark('fleet');
  if (G.started) { fx.update(running ? dtS : 0); trails(dt, running); } else fx.update(dt); SWBreakup.warmTick();
  PERF.mark('fx'); if (BENCH.skip !== 'render') render(); PERF.mark('render'); if (BENCH.skip !== 'hud') drawHud(dt);
  if (G.started) updateHudDom(dt);
  PERF.mark('hud'); const cpu = PERF.end(); if (BENCH.on) benchFrame(raw, cpu);
}
let trT = 0;
function trails(dt, running) {   // 戰機尾焰：鏡頭附近的戰機在引擎噴口留下會擴散的光點
  if (!running) return; trT -= dt; if (trT > 0) return; trT = 0.05;
  const lists = [allies, enemies], lim = G.role === 'commander' ? 3500 : 2400;
  for (let Li = 0; Li < 2; Li++) {
    const arr = lists[Li], col = Li === 0 ? [0.35, 0.75, 1.0] : [1.0, 0.35, 0.85];
    for (let i = 0; i < arr.length; i++) {
      const s = arr[i]; if (s.dead || s.hidden || (s.kind !== 'fgt' && s.kind !== 'ifgt' && s.kind !== 'fly')) continue;
      if (Math.abs(s.x - cam.x) > lim || Math.abs(s.z - cam.z) > lim || Math.abs(s.y - cam.y) > lim) continue;
      for (let e = 1; e <= 2; e++) { fleet.anchorWorld(s, 'HP_ENGINE_' + e, V); fx.emit(V.x, V.y, V.z, -s.vx * 0.04 + rnd(-1, 1), -s.vy * 0.04 + rnd(-1, 1), -s.vz * 0.04 + rnd(-1, 1), s.kind === 'ifgt' ? 1.0 : col[0], s.kind === 'ifgt' ? 0.45 : col[1], s.kind === 'ifgt' ? 0.25 : col[2], s.kind === 'fgt' || s.kind === 'ifgt' ? 2.6 : 2.2, 0.6, 1.4, 0, 0.6); }
    }
  }
}
const MODELS = ['frigate', 'cruiser', 'hss', 'xzd', 'ipc', 'moon', 'whale', 'king', 'butterfly', 'debris', 'irontomb', 'fighter', 'ipcfighter', 'ipcsid'];
const BOOT_ = window.BOOT || { set() {}, done() {} };
const loadTick = setInterval(() => { if (assetsReady) { clearInterval(loadTick); return; } const l = SW2.load, go = $('#b-go'); if (l.total) BOOT_.set(.25 + .7 * Math.min(1, l.done / Math.max(l.total, 24))); if (l.total) go.textContent = L().loading.replace(/[.…]+$/, '') + ' ' + Math.round(l.done / Math.max(l.total, 24) * 100) + '%'; }, 150);
/* v3 build 89：結構破壞的資料與內部骨架；載不到就照舊（只是沒有挖空效果） */
function structLoad() {
  const B = '../assets/space-war/models/pack/guts/', L = new THREE.GLTFLoader(), one = (n) => new Promise((ok, no) => L.load(B + n + '_guts.glb', (g) => { let m = null; g.scene.traverse((o) => { if (o.isMesh) m = o; }); ok(m); }, undefined, no));
const N = ['whale', 'cruiser', 'ipc', 'king'];
  return Promise.all([fetch(B + 'struct.json').then((r) => r.json()), ...N.map(one)]).then(([json, ...g]) => ({ json, guts: Object.fromEntries(N.map((n, i) => [n, g[i]])), mat: window.SW2.nodes.gutsMaterial() })).catch((e) => { console.warn('結構資料載入失敗', e); return null; });
}
function modelsLoaded(a) { setupRender(a); assetsReady = true; const go = $('#b-go'); go.disabled = false; go.textContent = L().go; go.dataset.i = 'go'; cabinShadows(); menuReady(); BOOT_.set(.97); { let n = 3; const f = () => (--n ? requestAnimationFrame(f) : BOOT_.done()); requestAnimationFrame(f); }   /* 3D 場景畫過兩幀才收起載入畫面 */ setTimeout(() => SWBreakup.warm(), 1200); }
for (const k of ['cruiser', 'frigate', 'ipc', 'hss', 'xzd', 'ipcsid', 'ipcfighter', 'moon']) { const m = SWAssets.MANIFEST[k]; m.file = m.file.replace('.glb', '_v3.glb'); }   // v3 build 14～15：精雕版艦艇（tools-src/blender/space-war/refine_*.py）；v2 仍用原模型
SWAssets.MANIFEST.king = { file: 'king_v3.glb', length: 24.286 };   // build 100：碎星王蟲（24.286 × 14＝340 公尺）
for (const [k, len] of [['frigate', 10], ['cruiser', 21], ['ipc', 24], ['whale', 27]]) { SWAssets.MANIFEST[k + '_lod'] = { file: k + '_lod.glb', length: len }; MODELS.push(k + '_lod'); }
Promise.all([SWAssets.loadAll('../assets/space-war/models/pack/', null, MODELS).then((a) => Promise.all([AX.load(), structLoad()]).then(([, st]) => { AX.fixUV(a); if (st) Object.defineProperty(a, '__struct', { value: st }); return a; })), CABIN.init(), handsInit(), hangarInit(), aftInit(), walkerInit(), WRECK.load(), TRAFFIC.load()]).then((r) => modelsLoaded(r[0])).catch((e) => { $('#b-go').textContent = 'Model load failed'; console.error(e); });

$('#b-go').addEventListener('click', () => {
  FPVAudio.init(selMode === 'swarm' ? '../assets/space-war/v3/music/eyes-in-the-void.mp3' : '../assets/irontomb-bgm.mp3', undefined, selMode === 'swarm' ? 1.6 : 1);   // 蟲群任務：Eyes In The Void — Scott Buckley（CC-BY 4.0）
  if (!G.started) {
    menuLeave(); SWARM.on = selMode === 'swarm'; G.mode = SWARM.on ? 'clash' : selMode; G.role = selRole; G.started = true;
    document.body.classList.toggle('role-cmd', G.role === 'commander'); document.body.classList.toggle('role-pilot', G.role === 'pilot'); document.body.classList.toggle('role-gunner', G.role === 'gunner');
    initWorld(); FPVAudio.setScale(G.role === 'pilot' ? 1 : G.role === 'gunner' ? 3 : 6); FPVAudio.musicSeek(0);
    if (G.mode === 'clash' && DIR.pref && !BENCH.on) clashOpening();
    if (G.mode !== 'script') { setVeil('#000', 0, 1.2); hudShow(!DIR.on); DIR.hud = true; G.revealed = true; setObjective(true);
      if (SWARM.on) say(SWARM.hello[0], SWARM.hello[1], true); else if (G.mode === 'clash') say(CLASH_HELLO[0], CLASH_HELLO[1], false); else say('Welcome aboard. The fleet is engaging the Antimatter Legion.', '歡迎上艦。艦隊正與反物質軍團交火。', false); } else hudShow(false);
    bossEl.style.display = ''; $('#b-clock-wrap').style.display = G.mode === 'script' ? '' : 'none';
    hintEl.innerHTML = G.role !== 'commander' ? L().toCmd : L().toPilot;
    $('#b-title').classList.remove('paused');
  }
  setPaused(false);
});
requestAnimationFrame(frame);

window.battleDebug = { G, player, allies, enemies, shots, input, DBG, cc, ccT, selected,
  get ready() { return assetsReady; }, get fleet() { return fleet; }, get fx() { return fx; }, get ironFrac() { return ironFrac(); }, get ironDmg() { return ironDmg; }, bubbles, blasts, beams, THREE,
  start(mode, role) { selMode = mode || 'script'; selRole = role || 'pilot'; $('#b-go').click(); },
  warp(sec, aim) { const n = Math.round(sec / 0.05); for (let i = 0; i < n; i++) { if (aim) { if (!player.target || player.target.dead) player.target = enemies.filter((e) => e.kind === 'fly').sort((a, b) => Math.hypot(a.x - player.pos.x, a.z - player.pos.z) - Math.hypot(b.x - player.pos.x, b.z - player.pos.z))[0] || null; } stepWorld(0.05); fx.update(0.05); } },
  CLASH, killShip, setRole, selectGroup, orderMove, orderCharge, orderHold, orderFocus, orderTomb, callSupport, cycleTarget, issueOrder, awacsUnit, allocateTargets, setCam(m) { cam.mode = m; if (player.ship) player.ship.hidden = m === 'cockpit'; } };
G.lite = true; try { G.fleetScale = Math.max(1, Math.min(5, +(Q.get('scale') || localStorage.getItem('sw2-scale') || 2) | 0)); } catch (e) { G.fleetScale = 2; }   // v2 預設：護盾泡泡、艦體損傷、受損冒煙起火全部關閉（F8 可開）
window.G = G; window.swPerf = PERF; window.swGov = GOV; window.battleKnobs = { get: () => knobs, set: setKnob };   // v2：F3 面板的效能旋鈕
// 測試用：在同一個工作週期內走完一幀的「相機 → 艦隊矩陣 → 特效更新 → 繪製」（無頭瀏覽器的 requestAnimationFrame 太慢，截圖前呼叫它）
window.__frameOnce = () => { placeCamera(0.016); fleet.update(allies, enemies); SWARM.draw(); for (const s of allies) { s.sel = false; s.ring = false; } frameUpdate(0.016); fx.update(0.0001); render(); drawHud(0.016); };
