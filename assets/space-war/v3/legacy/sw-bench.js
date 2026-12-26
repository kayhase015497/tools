/* sw-bench.js — v3 build 31：效能量測（網址 ?bench=1，或標題選單的「效能測試」）
 *
 * 固定亂數種子＋固定步長（1/60 秒），依序跑幾個場景，每場先暖機再量測；結束後列出報告並可一鍵複製。
 * 數字的意思：frame＝實際幀間隔（受螢幕更新率限制）；cpu＝主執行緒每幀花的時間；gpu＝顯示卡時間（瀏覽器支援時才有）。
 * PERF 平時也會跑（成本可忽略），給 F3 面板與動態解析度使用。 */
'use strict';
const PERF = { seg: {}, t: 0, cpu: 0,
  begin() { this.t = this.t0 = performance.now(); },
  mark(k) { const n = performance.now(), d = n - this.t; this.t = n; this.seg[k] = (this.seg[k] || 0) + (d - (this.seg[k] || 0)) * 0.1; if (BENCH.rec) BENCH.rec.seg[k] = (BENCH.rec.seg[k] || 0) + d; },
  end() { const d = performance.now() - this.t0; this.cpu += (d - this.cpu) * 0.1; return d; } };
const BENCH = { on: Q.get('bench') === '1', i: -1, rec: null, out: [], frames: 0, warm: 0, last: 0, tick: null, WARM: 50, N: +(Q.get('bn') || 420), MAXSEC: 14 };

function benchSeed(n) { let s = n | 0 || 1; Math.random = () => { s = (s + 0x6D2B79F5) | 0; let t = Math.imul(s ^ (s >>> 15), 1 | s); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }
function benchWarp(sec) { for (let i = Math.round(sec * 20); i > 0; i--) { stepWorld(0.05); fx.update(0.05); benchKeep(); } }
function benchKeep() {   // 量測中不能輸、不能死
  player.hull = player.hullMax; player.shield = player.shieldMax; player.heat = 100; const h = allies.find((a) => a.kind === 'hss' && !a.dead); if (h) h.hp = h.hpMax;
}
function benchCam(x, y, z, dist, az, pol) { Object.assign(ccT, { tx: x, ty: y, tz: z, dist, az, pol }); Object.assign(cc, ccT); }
const BENCH_SCENES = [
  { id: 'cockpit', name: 'Cockpit furball', init() {
    setRole('pilot', 'hss'); cam.mode = 'cockpit'; player.ship.hidden = true; const e = enemies.filter((q) => !q.dead && q.kind === 'fly')[0]; if (e) player.pos.set(e.x + 300, e.y + 80, e.z + 700); DBG.aim = true;
  }, step(f) { if (!player.target || player.target.dead || f % 150 === 0) cycleTarget('next'); player.thr = 0.6; input.lmb = true; if (f % 90 === 0) playerMissile(); }, exit() { DBG.aim = false; input.lmb = false; } },
  { id: 'peak', name: 'Battle peak', init() { setRole('commander'); let sx = 0, sy = 0, sz = 0, n = 0; for (const e of enemies) if (e.d.hp > 1000 && !e.dead) { sx += e.x; sy += e.y; sz += e.z; n++; } n = n || 1; benchCam(sx / n, sy / n, sz / n, 3200, 0.5, 1.2); }, step() { ccT.az += 0.0016; } },
  { id: 'overview', name: 'Commander overview', init() { setRole('commander'); benchCam(0, TOMB_POS.y, TOMB_POS.z, 22000, 0.45, 1.0); }, step() { ccT.az += 0.001; } },
  { id: 'boom', name: 'Explosion close-up', init() { setRole('commander'); this.next(); }, next() { const s = allies.find((a) => (a.kind === 'cruis' || a.kind === 'ipc') && !a.dead) || allies[0]; this.s = s; benchCam(s.x, s.y, s.z, 900, 0.8, 1.25); },
    step(f) { if (f % 100 === 20 && this.s && !this.s.dead) killShip(this.s, null); if (f % 100 === 99) this.next(); } },
  { id: 'station', name: 'Station close-up', init() { setRole('commander'); const h = allies.find((a) => a.kind === 'hss'); benchCam(h.x, h.y, h.z, 2300, 2.6, 1.3); }, step() { ccT.az += 0.002; } },
  { id: 'hangar', name: 'Hangar and launch', init() { setRole('commander'); G.role = 'pilot'; launchBegin(true); LAUNCH.st = 'ready'; LAUNCH.y = 0; LAUNCH.z = -RAIL.len; LAUNCH.lit = 20; LAUNCH.door = 1; LAUNCH.t = 0; }, step() { if (!LAUNCH.on) { launchBegin(false); } }, exit() { launchAbort(false); setRole('commander'); } }
];
/* v3 build 65：對照組——同一個座艙場景，每次只關掉或打開一樣東西。frame 遠大於 cpu＋gpu 時，差額在瀏覽器裡，靠這幾組找出是誰 */
{ const C = BENCH_SCENES[0], hud = () => document.getElementById('b-hud'); for (const [id, on, off] of [
  ['  +batch', () => { if (SW2.WB) SW2.WB.on = true; }, () => { if (SW2.WB) SW2.WB.on = Q.get('wb') === '1'; }],
  ['  -hud', () => { BENCH.skip = 'hud'; hud().style.display = 'none'; }, () => { BENCH.skip = ''; hud().style.display = ''; }],
  ['  -shadow', () => { BENCH.sh = cockKey.castShadow; cockKey.shadow.autoUpdate = false; }, () => { cockKey.shadow.autoUpdate = true; }],
  ['  -render', () => { BENCH.skip = 'render'; }, () => { BENCH.skip = ''; }]]) BENCH_SCENES.push({ id, name: 'Cockpit' + id, N: 200, init() { C.init(); on(); }, step: C.step, exit() { C.exit(); off(); } }); }
function benchStart() {
  benchSeed(20261224); radioSay = () => {}; LAUNCH.pref = 'off'; DIR.pref = false; FPVAudio.init = () => null; G.fleetScale = +(Q.get('scale') || 2);
  selMode = 'clash'; selRole = 'commander'; $('#b-go').click(); player.missiles = 8;
  benchWarp(30); benchNext();
}
function benchNext() {
  const old = BENCH_SCENES[BENCH.i]; if (old && old.exit) old.exit();
  if (BENCH.rec) { BENCH.out.push(BENCH.rec); BENCH.rec = null; }
  if (++BENCH.i >= BENCH_SCENES.length) { BENCH.on = false; setPaused(true); $('#b-title').classList.add('off'); benchReport(); return; }
  benchSeed(1000 + BENCH.i); BENCH_SCENES[BENCH.i].init(); BENCH.frames = 0; BENCH.warm = BENCH.WARM; benchLabel();
}
function benchLabel() { let el = $('#b-bench-l'); if (!el) { el = document.createElement('div'); el.id = 'b-bench-l'; el.style.cssText = 'position:absolute;left:50%;top:40px;transform:translateX(-50%);z-index:40;font:13px "Space Mono",monospace;color:#ffd98a;background:rgba(5,8,16,.7);padding:6px 14px;pointer-events:none'; $('#b-root').appendChild(el); } el.textContent = 'BENCH ' + (BENCH.i + 1) + '/' + BENCH_SCENES.length + ' · ' + BENCH_SCENES[BENCH.i].name; }
/* 由主迴圈呼叫：raw＝與上一幀的間隔(ms) */
function benchFrame(raw, cpu) {
  if (BENCH.i < 0) return; benchKeep(); const sc = BENCH_SCENES[BENCH.i];
  if (BENCH.warm > 0) { if (--BENCH.warm === 0) BENCH.rec = { id: sc.id, name: sc.name, f: [], c: [], g: [], seg: {}, t0: performance.now(), draws: 0, tris: 0, ships: 0 }; }
  else {
    const R = BENCH.rec; if (R.f.length || R.c.length) R.f.push(raw); R.c.push(cpu);
    const inf = SW2.renderer.info.render; R.draws = Math.max(R.draws, inf.drawCalls || 0); R.tris = Math.max(R.tris, inf.triangles || 0); R.ships = Math.max(R.ships, allies.length + enemies.length);
    if (SW2.renderer.backend.trackTimestamp && R.c.length % 5 === 0) SW2.renderer.resolveTimestampsAsync('render').then(() => { const g = SW2.renderer.info.render.timestamp; if (g > 0) R.g.push(g); }).catch(() => {});
    if (R.c.length >= (sc.N || BENCH.N) || performance.now() - R.t0 > BENCH.MAXSEC * 1000) { benchNext(); return; }
  }
  sc.step(++BENCH.frames);
}
function benchStat(a) { if (!a.length) return null; const s = a.slice().sort((x, y) => x - y), k = Math.max(1, Math.round(s.length * 0.05)); return { avg: a.reduce((x, y) => x + y, 0) / a.length, worst: s.slice(-k).reduce((x, y) => x + y, 0) / k }; }
function benchText() {
  const f = (o) => (o ? o.avg.toFixed(1) + '/' + o.worst.toFixed(1) : 'n/a'), pr = SW2.renderer.getPixelRatio(), k = battleKnobs.get();
  const L_ = ['SW v3 build ' + SW2.BUILD + ' · ' + SW2.backend + ' · ' + SW2.TIER_NAME + ' · fleet x' + G.fleetScale, (SW2.gpuName || 'GPU n/a') + ' · ' + Math.round(innerWidth * pr) + 'x' + Math.round(innerHeight * pr) + ' · aa ' + (k.msaa || 'fxaa'), 'avg / worst 5% (ms)   other = frame - cpu, spent in the browser'];
  for (const r of BENCH.out) {
    const n = r.c.length, a = benchStat(r.f);
    L_.push(r.id.padEnd(10) + (a ? (1000 / a.avg).toFixed(0) : '-').padStart(4) + ' fps  frame ' + f(a) + '  cpu ' + f(benchStat(r.c)) + '  gpu ' + f(benchStat(r.g)) + (a ? '  other ' + (a.avg - benchStat(r.c).avg).toFixed(1) : ''), r.id[0] === ' ' ? null : '  ' + Object.keys(r.seg).map((s) => s + ' ' + (r.seg[s] / n).toFixed(1)).join('  ') + '  | draws ' + r.draws + ' tris ' + (r.tris / 1e6).toFixed(2) + 'M ships ' + r.ships);
  }
  return L_.filter((x) => x).join('\n');
}
const BENCH_STR = { en: ['Benchmark', 'Copy report', 'Copied', 'Back to menu'], zh: ['效能測試', '複製報告', '已複製', '回到選單'], ja: ['ベンチマーク', '結果をコピー', 'コピー済み', 'メニューへ戻る'], ko: ['성능 테스트', '결과 복사', '복사됨', '메뉴로'] };
for (const l in BENCH_STR) STR[l].bench = BENCH_STR[l][0];
function benchReport() {
  const T_ = BENCH_STR[G.lang], txt = benchText(), el = $('#b-bench-l'); if (el) el.remove(); console.info(txt);
  const box = document.createElement('div'); box.id = 'b-bench'; box.style.cssText = 'position:absolute;inset:0;z-index:41;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:14px;background:rgba(5,8,16,.88)';
  const pre = document.createElement('textarea'); pre.readOnly = true; pre.value = txt; pre.style.cssText = 'width:min(94vw,820px);height:min(60vh,340px);font:12px/1.6 "Space Mono",monospace;color:#cfe9ff;background:#0b0f1a;border:1px solid rgba(143,230,255,.3);padding:14px;white-space:pre;resize:none';
  const row = document.createElement('div'); row.className = 'b-grp';
  const mk = (t, fn) => { const b = document.createElement('button'); b.className = 'b-btn'; b.type = 'button'; b.textContent = t; b.onclick = () => fn(b); row.appendChild(b); return b; };
  mk(T_[1], (b) => { pre.select(); (navigator.clipboard ? navigator.clipboard.writeText(txt) : Promise.reject()).catch(() => document.execCommand('copy')).then(() => { b.textContent = T_[2]; }); });
  mk(T_[3], () => { const u = new URL(location.href); u.searchParams.delete('bench'); location.href = u.href; });
  box.append(pre, row); $('#b-root').appendChild(box);
}
(function () { const b = document.createElement('button'); b.className = 'b-btn'; b.type = 'button'; b.id = 'b-benchgo'; b.dataset.i = 'bench'; b.textContent = L().bench; b.onclick = () => { const u = new URL(location.href); u.searchParams.set('bench', '1'); location.href = u.href; }; $('#b-q').after(b); })();
