/* fpv-audio.js — FPV 版音效引擎：取樣播放＋3D 空間化＋殘響匯流排＋程序化引擎聲
 *
 * v3 build 8：同時發聲 160（滿了搶掉最不重要的，不再丟掉新音效）；音效與台詞各走各的壓縮器（台詞不壓低音效）；
 *             尾端軟削波防破音；掠過都卜勒、駕駛艙低通。
 *
 * 取樣檔由 tools-src/audio/build_sfx.py 合成（多層疊加的好萊塢式音效），放在 assets/space-war/fpv/sfx/*.mp3。
 * 想換成 Freesound／Sonniss 的真實素材：以相同檔名覆蓋即可，遊戲端不需修改。
 *
 *   FPVAudio.init(musicSrc, sfxBase)        使用者第一次互動後呼叫
 *   FPVAudio.listener(camera)               每幀更新聆聽者（位置與朝向）
 *   FPVAudio.play(name, { pos, vol, rate, ref, delay, wet })
 *   FPVAudio.fire(kind, pos) / explode(size, pos) / cannon(pos) / hit() / shield() / missile() / lance() / alarm()
 *   FPVAudio.lock(acquired) / boost() / flyby(pos) / respawn()
 *   FPVAudio.engine(speed01, boost)         每幀更新引擎聲
 *   FPVAudio.music(on) / mute(m) / suspend(s)
 *
 * 空間化：聲音距離 → 音量（反比）、低通濾波（越遠越悶）、聲速延遲（爆炸從遠處傳來會晚一點，電影式誇張）、
 *        左右聲道依據聲源相對於相機的方向。
 */
(function (global) {
  'use strict';
  const VER = (document.currentScript && new URL(document.currentScript.src).search) || '';   // 版號：音檔換了就不會沿用瀏覽器快取
  let ctx = null, master = null, sfxBus = null, cineBus = null, quiet = false, rvSend = null, buffers = {}, loading = null, eng = null, mus = null;
  let musGain = 1, musicOn = true, muted = false, voices = 0, refScale = 1;
  const perName = {}, lastT = {}; let vSrc = null, tSrc = null, rSrc = null, rTok = 0, pBus = null, pLoop = null, br = []; const pLoad = {}, pLive = new Set(); const vBuf = {};
  const L = { x: 0, y: 0, z: 0, q: null };
  const MAX_VOICES = 160, CAP_K = 5;       // 總上限；各音效上限＝原值 × CAP_K
  const PRI = { kill_confirm: 9, hit_tick: 8, capital_death: 8, beam_fire: 5, lance: 9, respawn: 9, alarm: 9, lock_acquired: 9, lock_tick: 8, hit_hull: 8, explosion_big: 8, afterburner: 7, explosion_med: 6, missile_launch: 5, shield_hit: 5, cannon: 5, explosion_small: 4, flyby: 4, blaster: 2, enemy_blaster: 1 };
  const live = new Set(); let peak = 0, stolen = 0, dropped = 0;
  let extBus = null, extLp = null, extHi = null, spaces = null, tap = null, sceneMode = 'space', sceneT = -99, hrtf = 0; const loops = {};
  /* v3 build 46：三種空間的殘響。太空＝長而寬的電影殘響、座艙＝極短、機庫＝大而亮的金屬空間；依所在地交叉淡化 */
  function makeRoom(sec, bright, early) { const n = Math.floor(ctx.sampleRate * sec), ir = ctx.createBuffer(2, n, ctx.sampleRate); for (let c = 0; c < 2; c++) { const d = ir.getChannelData(c); let v = 0; for (let i = 0; i < n; i++) { const t = i / n; v += (Math.random() * 2 - 1 - v) * (bright - bright * 0.75 * t); d[i] = v * Math.pow(1 - t, 3) * 2.2; } for (let k = 0; k < early; k++) { const j = Math.floor(ctx.sampleRate * (0.004 + Math.random() * 0.075 * sec)); if (j < n) d[j] += (Math.random() < .5 ? -1 : 1) * (0.9 - k / early * 0.6); } } return ir; }
  let voiceBus = null, cockLp = null, amb = null, act = 0, actT = 0;
  const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
  const SPEED = 1100;                      // 誇張的「聲速」(m/s)：1 km 約延遲 0.9 s
  const VARIANTS = { blaster: 3, enemy_blaster: 2, cannon: 3, hit_hull: 3, switch: 3, step: 4, steam: 2, breath: 2, creak: 2, near_miss: 2, ui: 3, shield_hit: 2, flyby: 2, missile_launch: 3, swarm_die: 3 };

  /* 爆炸：10 種性格 × 3 種大小＝30 個檔案，洗牌輪播，全部播過才會重複 */
  const BOOMS = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10], bags = {}; let lastBoom = 0, boomT = -9, boomG = 0;
  function pickBoom(name) {
    let b = bags[name]; if (!b || !b.length) { b = bags[name] = BOOMS.slice(); for (let i = b.length - 1; i > 0; i--) { const j = (Math.random() * (i + 1)) | 0; [b[i], b[j]] = [b[j], b[i]]; } }
    let i = b.length - 1; if (b[i] === lastBoom && i > 0) i--; lastBoom = b.splice(i, 1)[0]; return name + '_' + lastBoom;   // 不同大小之間也不連續出現同一種性格
  }
  const lastVar = {};
  function pickVar(name) {   // 隨機挑變化版，避開上一次用過的那個
    const n = VARIANTS[name]; let i = 1 + ((Math.random() * n) | 0); if (i === lastVar[name]) i = 1 + (i % n); lastVar[name] = i; return name + '_' + i;
  }

  function makeIR(sec) {
    const n = Math.floor(ctx.sampleRate * sec), ir = ctx.createBuffer(2, n, ctx.sampleRate);
    for (let c = 0; c < 2; c++) { const d = ir.getChannelData(c); let lpv = 0; for (let i = 0; i < n; i++) { const t = i / n; lpv += (Math.random() * 2 - 1 - lpv) * (0.5 - 0.42 * t); d[i] = lpv * Math.pow(1 - t, 2.4) * 3.2; } }
    return ir;
  }

  function init(musicSrc, base, gain) {
    if (gain) musGain = gain;   // 每首曲子的響度補償
    if (ctx) { if (ctx.state === 'suspended') ctx.resume(); return loading; }
    const AC = global.AudioContext || global.webkitAudioContext; if (!AC) return null;
    ctx = new AC();
    master = ctx.createGain(); master.gain.value = 0.85 * VOL.sfx;
    const mkComp = () => { const c = ctx.createDynamicsCompressor(); c.threshold.value = -14; c.knee.value = 12; c.ratio.value = 5; c.attack.value = 0.004; c.release.value = 0.22; return c; };
    // 尾端軟削波（瞬時作用，不會像壓縮器那樣互相壓低）：±0.8 以內原樣通過
    const clipIn = ctx.createGain(); clipIn.gain.value = 0.5; const ws = ctx.createWaveShaper(), curve = new Float32Array(4097);
    for (let i = 0; i < curve.length; i++) { const y = (i / (curve.length - 1) * 2 - 1) * 2, a = Math.abs(y); curve[i] = a < 0.8 ? y : Math.sign(y) * (0.8 + 0.2 * Math.tanh((a - 0.8) / 0.2)); }
    ws.curve = curve; ws.oversample = '2x'; clipIn.connect(ws); ws.connect(ctx.destination);
    const comp = mkComp(), vComp = mkComp();
    cockLp = ctx.createBiquadFilter(); cockLp.type = 'lowpass'; cockLp.frequency.value = 20000; cockLp.Q.value = 0.5;
    shelf = ctx.createBiquadFilter(); shelf.type = 'lowshelf'; shelf.frequency.value = 150; shelf.gain.value = bassDb();
    master.connect(shelf); shelf.connect(cockLp); cockLp.connect(comp); comp.connect(clipIn);
    voiceBus = ctx.createGain(); voiceBus.gain.value = 0.85 * VOL.voice; voiceBus.connect(vComp); vComp.connect(clipIn);
    sfxBus = ctx.createGain(); sfxBus.gain.value = 1; sfxBus.connect(master);
    extBus = ctx.createGain(); extLp = ctx.createBiquadFilter(); extLp.type = 'lowpass'; extLp.frequency.value = 20000; extHi = ctx.createBiquadFilter(); extHi.type = 'highshelf'; extHi.frequency.value = 2600; extHi.gain.value = 0; extBus.connect(extHi); extHi.connect(extLp); extLp.connect(sfxBus);   // 艙外（有位置的）聲音；在機庫裡會被悶住
    cineBus = ctx.createGain(); cineBus.gain.value = 1; cineBus.connect(master);   // 劇情演出的音效（巨劍、衝擊）走這條，不受 battleFade 影響
    const conv = ctx.createConvolver(); conv.buffer = makeIR(2.4); const rvOut = ctx.createGain(); rvOut.gain.value = 0.7; conv.connect(rvOut); rvOut.connect(master);
    rvSend = ctx.createBiquadFilter(); rvSend.type = 'highpass'; rvSend.frequency.value = 120; spaces = { space: ctx.createGain(), cockpit: ctx.createGain(), hangar: ctx.createGain() }; spaces.space.gain.value = 1; spaces.cockpit.gain.value = spaces.hangar.gain.value = 0; for (const k in spaces) rvSend.connect(spaces[k]); spaces.space.connect(conv);
    for (const [k, sec, br, e] of [['cockpit', 0.28, 0.6, 14], ['hangar', 3.0, 0.42, 26]]) { const c = ctx.createConvolver(); c.buffer = makeRoom(sec, br, e); spaces[k].connect(c); c.connect(rvOut); }
    tap = ctx.createAnalyser(); tap.fftSize = 16384; tap.smoothingTimeConstant = 0; ws.connect(tap);
    // 引擎：低通雜訊＋次低頻鋸齒＋渦輪嘶聲
    const nb = ctx.createBuffer(1, ctx.sampleRate * 3, ctx.sampleRate), d = nb.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
    const mk = (type, f, q) => { const s = ctx.createBufferSource(); s.buffer = nb; s.loop = true; const fl = ctx.createBiquadFilter(); fl.type = type; fl.frequency.value = f; fl.Q.value = q || 0.7; s.connect(fl); s.start(); return fl; };
    const rumble = mk('lowpass', 150), hiss = mk('bandpass', 1400, 0.8);
    const g = ctx.createGain(), hg = ctx.createGain(); g.gain.value = 0; hg.gain.value = 0; rumble.connect(g); hiss.connect(hg);
    const o = ctx.createOscillator(); o.type = 'sawtooth'; o.frequency.value = 40; const og = ctx.createGain(); og.gain.value = 0.02; const olp = ctx.createBiquadFilter(); olp.type = 'lowpass'; olp.frequency.value = 160; o.connect(olp); olp.connect(og); og.connect(g); o.start();
    const ag = ctx.createGain(); ag.gain.value = 0; mk('bandpass', 120, 0.9).connect(ag); ag.connect(extBus); amb = ag;   // 遠方戰場底噪（音量隨爆炸密度）
    g.connect(master); hg.connect(master); eng = { g, hg, rumble, hiss, o, og };
    if (musicSrc) { mus = new Audio(musicSrc); mus.loop = true; mus.volume = Math.min(1, 0.3 * musGain * VOL.music); mus.preload = 'auto'; if (musicOn) mus.play().catch(() => {}); }
    base = base || '../assets/space-war/fpv/sfx3/';   // v3 build 20：電影感音效（tools-src/audio/build_sfx3.py）；v2 仍用 sfx/
    loading = fetch(base + 'manifest.json' + VER).then((r) => r.json()).then((man) => Promise.all(Object.keys(man).map((n) =>
      fetch(base + n + '.mp3' + VER).then((r) => r.arrayBuffer()).then((ab) => new Promise((res) => { const p = ctx.decodeAudioData(ab, (b) => { buffers[n] = b; res(); }, () => res()); if (p && p.catch) p.catch(() => res()); }))))).catch((e) => console.warn('音效載入失敗', e));
    return loading;
  }

  function listener(camera) {
    L.x = camera.position.x; L.y = camera.position.y; L.z = camera.position.z; L.q = camera.quaternion;
    if (!ctx) return; const t = ctx.currentTime, dt = clamp(t - actT, 0, 0.2); actT = t; act *= Math.exp(-dt / 4);
    const cock = typeof global.cockpitVisible === 'function' && global.cockpitVisible();
    // 艙內的聲音永遠清楚；艙外的聲音依處境變悶：座艙隔著玻璃與艦體、機庫裡更悶、離艦後先靜再湧入
    const inside = sceneMode === 'inside', since = t - sceneT, hush = sceneMode === 'hush' ? (since < 0.55 ? 0 : Math.min(1, (since - 0.55) / 1.7)) : sceneMode === 'vacuum' ? 0.02 : 1; if (sceneMode === 'hush' && since > 2.4) sceneMode = 'space';
    extBus.gain.setTargetAtTime((inside ? 0.22 : cock ? 0.92 : 1) * hush, t, hush < 1 ? 0.03 : 0.15); extLp.frequency.setTargetAtTime((inside ? 420 : cock ? 15000 : 20000) * Math.max(0.03, hush * hush), t, 0.12); extHi.gain.setTargetAtTime(inside ? -5 : cock ? -1.5 : 0, t, 0.15);
    const walk = typeof WALK !== 'undefined' && WALK.on && WALK.mode === 'bay', hg = inside ? (walk ? 1 : 0.45) : 0; spaces.hangar.gain.setTargetAtTime(hg, t, 0.3); spaces.cockpit.gain.setTargetAtTime(cock && !walk ? 1 : 0, t, 0.3); spaces.space.gain.setTargetAtTime(inside ? 0.05 : cock ? 0.55 : 1, t, 0.3);
    if (amb) amb.gain.setTargetAtTime(muted || quiet ? 0 : Math.min(0.1, act * 0.005), t, 0.6);
  }

  /** 以聲源位置計算：距離、左右平衡、是否在身後 */
  const _v = typeof THREE !== 'undefined' ? new THREE.Vector3() : null, _q = typeof THREE !== 'undefined' ? new THREE.Quaternion() : null;
  function spatial(pos) {
    _v.set(pos.x - L.x, pos.y - L.y, pos.z - L.z); const dist = _v.length() || 1;
    if (L.q) { _q.copy(L.q).invert(); _v.applyQuaternion(_q); }
    return { dist, pan: clamp(_v.x / dist * 1.5, -1, 1), behind: _v.z > 0, x: _v.x / dist, y: _v.y / dist, z: _v.z / dist };   // 相機朝 -Z，+Z 在身後
  }

  function play(name, o) {
    if (!ctx || muted || ctx.state !== 'running') return null;
    o = o || {}; if (quiet && !o.cinema) return null;   // 末日轉場後：戰鬥音效全部停止
    const boom = name.startsWith('explosion_'); if (boom && (perName[name] || 0) >= (o.max || 4)) { dropped++; return null; }
    const key = boom ? pickBoom(name) : VARIANTS[name] ? pickVar(name) : name;
    const buf = buffers[key]; if (!buf) return null;
    if ((perName[name] || 0) >= (o.max || 8) * CAP_K) { dropped++; return null; }
    let gain = o.vol != null ? o.vol : 1, pan = o.pan || 0, cutoff = 20000, delay = 0, behind = false, dir = null;
    if (o.pos) {
      const sp = spatial(o.pos), ref = (o.ref || 150) * refScale;
      gain *= 1 / (1 + Math.pow(sp.dist / ref, 1.15)); pan = sp.pan; behind = sp.behind; if (!isFinite(sp.x + sp.dist)) return null; if (refScale === 1 && sp.dist < 900 && hrtf < 14) dir = sp;   // 近處音源用真正的方位定位（耳機聽得出前後上下），名額有限
      cutoff = clamp(16000 / (1 + sp.dist / (ref * 2.2)), 600, 16000); if (behind) cutoff *= 0.55;
      if (o.floor) cutoff = Math.max(cutoff, o.floor);   // 爆炸保留高頻，十種性格才分得出來
      if (o.delay !== false && refScale === 1) delay = Math.min(o.dmax || 1.8, Math.max(0, sp.dist - 60) / SPEED);
    }
    if (o.cutoff) cutoff = Math.min(cutoff, o.cutoff);
    delay += o.extra || 0;
    if (gain < 0.012) return null;
    const score = (PRI[name] || 3) + Math.min(1.5, gain) * 4 + (o.pos ? 0 : 5) + (o.cinema ? 20 : 0);
    if (voices >= MAX_VOICES) {
      let low = null; for (const v of live) if (!low || v.score < low.score) low = v;
      if (!low || low.score >= score) { dropped++; return null; }
      release(low); stolen++;
      const tn = ctx.currentTime; low.g.gain.setTargetAtTime(0, tn, 0.01); try { low.src.stop(tn + 0.05); } catch (e) {}
    }
    const t0 = ctx.currentTime + delay, src = ctx.createBufferSource(); src.buffer = buf; src.playbackRate.value = (o.rate || 1) * (1 + (Math.random() - 0.5) * (o.jitter || 0.08));
    const lpf = ctx.createBiquadFilter(); lpf.type = 'lowpass'; lpf.frequency.value = cutoff;
    const g = ctx.createGain(); g.gain.value = gain; let pn; if (dir) { pn = ctx.createPanner(); pn.panningModel = 'HRTF'; pn.distanceModel = 'linear'; pn.rolloffFactor = 0; if (pn.positionX) { pn.positionX.value = dir.x; pn.positionY.value = dir.y; pn.positionZ.value = dir.z; } else pn.setPosition(dir.x, dir.y, dir.z); hrtf++; g.gain.value *= 1.25; } else { pn = ctx.createStereoPanner ? ctx.createStereoPanner() : null; if (pn) pn.pan.value = pan; }
    src.connect(lpf); lpf.connect(g); const bus = o.cinema ? cineBus : o.pos ? extBus : sfxBus; if (pn) { g.connect(pn); pn.connect(bus); } else g.connect(bus);
    const wet = o.wet != null ? o.wet : 0.2; if (wet > 0) { const w = ctx.createGain(); w.gain.value = wet; g.connect(w); w.connect(rvSend); }
    const v = { src, g, name, score, done: false, h: !!dir };
    voices++; perName[name] = (perName[name] || 0) + 1; live.add(v); if (voices > peak) peak = voices;
    src.onended = () => release(v);
    if (o.sweep) { const r = src.playbackRate.value, dur = buf.duration / r; src.playbackRate.setValueAtTime(r * 1.18, t0); src.playbackRate.linearRampToValueAtTime(r * 0.8, t0 + dur); }
    src.start(t0); if (o.tail && buf.duration > o.tail + 0.5) { g.gain.setTargetAtTime(0, t0 + o.tail, 0.35); src.stop(t0 + o.tail + 1.6); } return src;
  }
  function release(v) { if (v.done) return; v.done = true; if (v.h) hrtf--; live.delete(v); voices--; perName[v.name]--; }

  function rate(name, minGap) { const t = ctx ? ctx.currentTime : 0; if (t - (lastT[name] || -9) < minGap) return false; lastT[name] = t; return true; }

  /* 大艦航行的低鳴：離鏡頭最近的 3 艘各掛一條循環音源；大艦音高低，接近／遠離時有都卜勒 */
  const hums = [0, 1, 2].map(() => ({ ship: null, src: null, g: null, pn: null, d: 0, rate: 1 }));
  let humT = 0;
  function hum(a, b) {
    if (!ctx || ctx.state !== 'running' || !buffers.hum_capital) return;
    const t = ctx.currentTime, dt = t - humT; if (dt < 0.08) return; humT = t;
    const near = [];
    if (!muted && !quiet) for (const list of [a, b]) for (const s of list) {
      if (s.dead || s.hidden || !s.d || s.d.hp <= 1000) continue;
      const d = Math.hypot(s.x - L.x, s.y - L.y, s.z - L.z), ref = clamp((s.rad || 200) * 2.2, 350, 4200) * (refScale > 1 ? 2.5 : 1), g = 0.38 / (1 + Math.pow(d / ref, 2));
      if (g > 0.01) near.push({ s, d, g });
    }
    near.sort((x, y) => y.g - x.g); near.length = Math.min(near.length, 3);
    for (const h of hums) if (h.ship && !near.some((n) => n.s === h.ship)) { h.g.gain.setTargetAtTime(0, t, 0.25); h.src.stop(t + 1.2); h.ship = h.src = null; }
    for (const n of near) {
      let h = hums.find((x) => x.ship === n.s);
      if (!h) {
        h = hums.find((x) => !x.ship); if (!h) continue;
        h.ship = n.s; h.d = n.d; h.src = ctx.createBufferSource(); h.src.buffer = buffers.hum_capital; h.src.loop = true; h.src.loopStart = 0.2; h.src.loopEnd = 10.2;
        h.g = ctx.createGain(); h.g.gain.value = 0; h.pn = ctx.createStereoPanner ? ctx.createStereoPanner() : null; h.src.connect(h.g); if (h.pn) { h.g.connect(h.pn); h.pn.connect(extBus); } else h.g.connect(extBus);
        h.src.start(t, 0.2 + Math.random() * 9);
      }
      const closing = clamp((h.d - n.d) / Math.max(dt, 0.05), -600, 600); h.d = n.d;
      const base = (n.s.rad || 200) > 600 ? 0.72 : (n.s.rad || 200) > 180 ? 0.95 : 1.2;
      h.src.playbackRate.setTargetAtTime(base * (1 + closing / 1700), t, 0.2); h.g.gain.setTargetAtTime(n.g, t, 0.25);
      if (h.pn) h.pn.pan.setTargetAtTime(spatial(n.s).pan * 0.8, t, 0.2);
    }
  }

  const VOL = { music: 1, sfx: 1, voice: 1, bass: 0.55 };   // 使用者音量（0～1），乘在原本的混音值上
  const bassDb = () => -18 + VOL.bass * 24;   // 滑桿 0～100%：-18～+6 dB（預設 55% ≈ -5 dB）
  let shelf = null;
  function applyVol() { if (shelf) shelf.gain.value = bassDb(); if (master) { master.gain.value = muted ? 0 : 0.85 * VOL.sfx; voiceBus.gain.value = muted ? 0 : 0.85 * VOL.voice; } if (mus) mus.volume = Math.min(1, 0.3 * musGain * VOL.music); }

  const A = {
    hum,
    /* 艙外聲音的處境：'inside' 隔著艦體（小聲、很悶）、'hush' 剛離艦的寂靜後慢慢湧入、'space' 正常 */
    scene(mode) { sceneMode = mode; sceneT = ctx ? ctx.currentTime : 0; },
    get tap() { return tap; },
    /* 循環音（循環區間 0.2～長度-0.2）：每幀呼叫，vol=0 會淡出並釋放 */
    loop(name, vol, rate_) { if (!ctx || ctx.state !== 'running') return; let l = loops[name]; const t = ctx.currentTime; if (!l) { if (!(vol > 0.001) || !buffers[name]) return; l = loops[name] = { s: ctx.createBufferSource(), g: ctx.createGain() }; l.s.buffer = buffers[name]; l.s.loop = true; l.s.loopStart = 0.2; l.s.loopEnd = buffers[name].duration - 0.2; l.g.gain.value = 0; l.s.connect(l.g); l.g.connect(sfxBus); l.s.start(t, 0.2); }
      l.g.gain.setTargetAtTime(muted || quiet ? 0 : vol, t, 0.12); if (rate_) l.s.playbackRate.setTargetAtTime(rate_, t, 0.1); if (vol <= 0.001) { l.s.stop(t + 0.8); delete loops[name]; } },
    volume(kind, v) { if (kind in VOL) { VOL[kind] = clamp(v, 0, 1); applyVol(); } },
    init, listener, play,
    fire(kind, pos) {
      if (kind === 'player') return play('blaster', { vol: 0.9, wet: 0.12, pan: pos && pos.pan || 0, max: 10 });
      if (!rate('f_' + kind, 0.02)) return;
      return play(kind === 'enemy' ? 'enemy_blaster' : 'blaster', { pos, vol: kind === 'enemy' ? 0.7 : 0.5, ref: 160, max: 6 });
    },
    cannon(pos) { if (rate('cannon', 0.3)) play('cannon', { pos, vol: 0.8, ref: 600, max: 2, wet: 0.1 }); },
    /* build 51：mine＝玩家親手擊毀，一定播、立刻播、不受距離衰減；其他爆炸依「到耳音量」決定，太小聲的不播，不再隨機丟掉近處的爆炸 */
    explode(size, pos, mine) {
      const kind = size < 2 ? 'small' : size < 8 ? 'med' : 'big';
      if (!pos) return play('explosion_' + kind, { vol: 1, wet: 0.06, max: 4, cinema: size >= 14 });
      act += kind === 'big' ? 3 : kind === 'med' ? 1 : 0.35;
      if (mine) {
        const k = kind === 'small' && Math.random() < 0.6 ? 'med' : kind; play('explosion_' + k, { pos, ref: 6000, delay: false, wet: 0.06, jitter: 0.06, floor: 16000, vol: kind === 'big' ? 1.9 : 1.6, max: 14 });
        if (kind === 'big') play('explosion_med', { pos, ref: 6000, delay: false, wet: 0.06, jitter: 0.06, floor: 16000, vol: 1.1, max: 14, extra: 0.45 + Math.random() * 0.3 });
        return;
      }
      const ref = kind === 'small' ? 520 : kind === 'med' ? 1000 : 2400, base = kind === 'big' ? 1.6 : 1.2, g = base / (1 + Math.pow(Math.hypot(pos.x - L.x, pos.y - L.y, pos.z - L.z) / (ref * refScale), 1.15)), t = ctx ? ctx.currentTime : 0;
      if (kind === 'big' && g < base * 0.5 && rate('far', 2)) play('explosion_big', { pos, vol: 0.5, ref: ref * 2.5, rate: 0.75, wet: 0.5, max: 6, cutoff: 900, extra: 0.3 });   // 遠方大爆炸：晚一點到的低沉回響
      if (g < 0.09 || (t - boomT < 0.16 && g < boomG * 1.3)) return; boomT = t; boomG = g;   // 同一瞬間只留最大聲的，避免糊成一片
      play('explosion_' + kind, { pos, ref, wet: 0.06, jitter: 0.06, floor: 9000, dmax: 0.35, vol: base, max: 6, tail: kind === 'big' ? 2.2 : kind === 'med' ? 1.3 : 0.9 });   // 背景爆炸提早淡出，長餘響才不會疊成一片；玩家擊毀的完整播完
    },
    hit() { play('hit_hull', { vol: 1, wet: 0.15 }); }, shield() { play('shield_hit', { vol: 1, wet: 0.2 }); },
    missile(pos) { if (!pos) return play('missile_launch', { vol: 1, wet: 0.12 }); if (rate('msl', 0.12)) play('missile_launch', { pos, vol: 0.8, ref: 260, wet: 0.12, max: 2 }); },   // 有位置＝艦隊的飛彈，依距離衰減
    lance(pos) { play('lance', { vol: 1, wet: 0.45, max: 2, cinema: true }); },
    battleFade(sec) {   // 把戰鬥音效（砲火、爆炸、引擎…）在 sec 秒內淡出並停止，只留音樂與台詞；劇情演出音效不受影響
      if (!ctx || quiet) return; quiet = true; A.radioStop(); A.themeStop(); const t = ctx.currentTime; sfxBus.gain.cancelScheduledValues(t); sfxBus.gain.setValueAtTime(sfxBus.gain.value, t); sfxBus.gain.linearRampToValueAtTime(0, t + (sec || 1.5));
    },
    alarm() { if (rate('alarm', 1.4)) play('alarm', { vol: 0.5, wet: 0.08 }); },
    lock(acquired) { play(acquired ? 'lock_acquired' : 'lock_tick', { vol: 0.8, wet: 0.1 }); },
    boost() { play('afterburner', { vol: 0.7, wet: 0.15, max: 2 }); },
    flyby(pos) { play('flyby', { pos, vol: 1.1, ref: 90, delay: false, wet: 0.1, max: 3, sweep: true }); },
    respawn() { play('respawn', { vol: 0.7, max: 1 }); },
    get talking() { return !!vSrc; },
    /* 駕駛自己的喘息、驚呼（頭盔內，不分距離）；cut 用來在爆炸瞬間硬切 */
    pilotLoad(url) { if (!ctx || vBuf[url] || pLoad[url]) return pLoad[url]; return (pLoad[url] = fetch(url + VER).then((r) => r.arrayBuffer()).then((ab) => ctx.decodeAudioData(ab)).then((b) => { vBuf[url] = b; }).catch(() => { delete pLoad[url]; })); },
    pilot(url, vol, delay) {
      if (!ctx || ctx.state !== 'running' || muted || quiet) return; if (!vBuf[url]) { A.pilotLoad(url); return; } if (pBus === null) { pBus = ctx.createGain(); pBus.connect(voiceBus); } const t = ctx.currentTime;
      const s = ctx.createBufferSource(), g = ctx.createGain(); s.buffer = vBuf[url]; s.playbackRate.value = 0.97 + Math.random() * 0.06; g.gain.value = vol; s.connect(g); g.connect(pBus); s.start(t + (delay || 0)); pLive.add(s); s.onended = () => pLive.delete(s);
    },
    /* 駕駛的聲音：同一時間只有一個。cut＝到點時蓋掉前一個（倒抽氣、用力、嗆咳、最後一口氣）；否則（急喘、漸弱）接在前一個後面，若前面還要喘很久就略過 */
    breath(url, vol, delay, cut) {
      if (!ctx || ctx.state !== 'running' || muted || quiet) return; if (!vBuf[url]) { A.pilotLoad(url); return; } if (pBus === null) { pBus = ctx.createGain(); pBus.connect(voiceBus); } let t = ctx.currentTime + (delay || 0); br = br.filter((b) => b.end > ctx.currentTime);
      if (cut) { for (const b of br) if (b.end > t) { b.g.gain.setTargetAtTime(0, Math.max(t, b.start), .05); try { b.s.stop(Math.max(t, b.start) + .25); } catch (e) {} b.end = t; } } else { const e = br.reduce((m, b) => Math.max(m, b.end), 0); if (e > t + 1.8) return; t = Math.max(t, e + .04); }
      const s = ctx.createBufferSource(), g = ctx.createGain(), r = 0.97 + Math.random() * 0.06; s.buffer = vBuf[url]; s.playbackRate.value = r; g.gain.value = vol; s.connect(g); g.connect(pBus); s.start(t); pLive.add(s); s.onended = () => pLive.delete(s); br.push({ s, g, start: t, end: t + s.buffer.duration / r }); return t - ctx.currentTime;
    },
    pilotCut(sec) { if (!ctx || !pBus) return; br = []; const t = ctx.currentTime, b = pBus; b.gain.setTargetAtTime(0, t, Math.max(0.01, sec / 3)); for (const s of pLive) { try { s.stop(t + sec + 0.05); } catch (e) {} } pLive.clear(); pBus = ctx.createGain(); pBus.connect(voiceBus); },
    pilotLoop(url, vol) { if (!ctx) return; if (!url) { if (pLoop) { pLoop.g.gain.setTargetAtTime(0, ctx.currentTime, 0.05); try { pLoop.s.stop(ctx.currentTime + 0.3); } catch (e) {} pLoop = null; } return; } if (!vBuf[url] || muted) return; if (!pLoop) { pLoop = { s: ctx.createBufferSource(), g: ctx.createGain() }; pLoop.s.buffer = vBuf[url]; pLoop.s.loop = true; pLoop.g.gain.value = 0; pLoop.s.connect(pLoop.g); pLoop.g.connect(sfxBus); pLoop.s.start(); } pLoop.g.gain.setTargetAtTime(vol, ctx.currentTime, 0.1); },
    radioStop() { rTok++; if (rSrc) { rSrc.g.gain.setTargetAtTime(0, ctx.currentTime, 0.03); try { rSrc.s.stop(ctx.currentTime + 0.15); } catch (e) {} rSrc = null; } },
    /* 主題台詞專用頻道（build 107）：與太空站管制同級、可重疊，管制與劇情台詞都不會切斷它（劇情台詞響起時只壓低）。on(秒數)＝開始念、on(0)＝念完或失敗 */
    theme(url, vol, pan, on) {
      if (!ctx || ctx.state !== 'running' || muted || quiet) return false;
      const go = (buf) => { if (quiet) return on(0); const s = ctx.createBufferSource(), g = ctx.createGain(), p = ctx.createStereoPanner ? ctx.createStereoPanner() : null; s.buffer = buf; g.gain.value = vSrc ? vol * .35 : vol; s.connect(g); if (p) { p.pan.value = pan || 0; g.connect(p); p.connect(voiceBus); } else g.connect(voiceBus); const me = tSrc = { s, g, vol }; s.onended = () => { if (tSrc === me) tSrc = null; on(0); }; s.start(); on(buf.duration); };
      if (vBuf[url]) go(vBuf[url]); else fetch(url + VER).then((r) => r.arrayBuffer()).then((ab) => ctx.decodeAudioData(ab)).then((b) => { vBuf[url] = b; go(b); }).catch((e) => { console.warn('主題台詞載入失敗', url, e); on(0); }); return true;
    },
    themeDuck(k) { if (tSrc) tSrc.g.gain.setTargetAtTime(tSrc.vol * k, ctx.currentTime, .12); },
    themeStop() { if (tSrc) { tSrc.g.gain.setTargetAtTime(0, ctx.currentTime, .3); try { tSrc.s.stop(ctx.currentTime + 1.2); } catch (e) {} } },
    /* 無線電通話：走台詞匯流排（語音滑桿、不受爆炸壓縮影響）；一次只有一句 */
    radio(url, vol, pan) {
      if (!ctx || ctx.state !== 'running' || muted || quiet || vSrc) return false; A.radioStop(); const tok = rTok;
      const go = (buf) => { if (tok !== rTok || vSrc || quiet) return; const s = ctx.createBufferSource(), g = ctx.createGain(), p = ctx.createStereoPanner ? ctx.createStereoPanner() : null; s.buffer = buf; g.gain.value = vol; s.connect(g); if (p) { p.pan.value = pan || 0; g.connect(p); p.connect(voiceBus); } else g.connect(voiceBus); const me = rSrc = { s, g }; s.onended = () => { if (rSrc === me) rSrc = null; }; s.start(); };
      if (vBuf[url]) go(vBuf[url]); else fetch(url + VER).then((r) => r.arrayBuffer()).then((ab) => ctx.decodeAudioData(ab)).then((b) => { vBuf[url] = b; go(b); }).catch((e) => console.warn('無線電語音載入失敗', url, e)); return true;
    },
    voice(url) {   // 台詞（人聲）：不經空間化，直接進主匯流排
      if (!ctx) return; A.radioStop(); const go = (buf) => {
        if (vSrc) { try { vSrc.stop(); } catch (e) {} }
        const src = ctx.createBufferSource(), g = ctx.createGain(); src.buffer = buf; g.gain.value = 1.15; src.connect(g); g.connect(voiceBus); vSrc = src; A.themeDuck(.35);
        src.onended = () => { if (vSrc === src) { vSrc = null; A.themeDuck(1); } }; src.start();
      };
      if (vBuf[url]) return go(vBuf[url]);
      fetch(url).then((r) => r.arrayBuffer()).then((ab) => ctx.decodeAudioData(ab)).then((b) => { vBuf[url] = b; go(b); }).catch((e) => console.warn('台詞載入失敗', url, e));
    },
    /* 三層引擎：怠速（一直在）、推進（隨油門）、加力（只在加力時），由取樣循環交叉淡化；舊的合成轟鳴只留一點墊底 */
    engine(speed01, boost, thr) {
      if (!ctx || !eng) return; const t = ctx.currentTime, k = muted || quiet ? 0 : 1, on = speed01 > 0 || thr > 0 ? 1 : 0, th = thr == null ? speed01 : thr, has = !!buffers.eng_idle;
      A.loop('eng_idle', on * (0.20 - 0.10 * th), 0.85 + 0.3 * th); A.loop('eng_thrust', on * 0.30 * Math.pow(th, 1.3), 0.72 + 0.5 * speed01); A.loop('eng_ab', boost ? 0.42 : 0, 0.9 + 0.25 * speed01);
      const m = has ? 0.35 : 1; eng.g.gain.setTargetAtTime(k * on * m * (0.07 + 0.15 * speed01 + (boost ? 0.1 : 0)), t, 0.12); eng.rumble.frequency.setTargetAtTime(110 + 520 * speed01 + (boost ? 380 : 0), t, 0.12);
      eng.hg.gain.setTargetAtTime(k * on * m * (0.012 + 0.05 * speed01 + (boost ? 0.1 : 0)), t, 0.1); eng.hiss.frequency.setTargetAtTime(900 + 1800 * speed01 + (boost ? 1400 : 0), t, 0.1); eng.o.frequency.setTargetAtTime(38 + 34 * speed01 + (boost ? 22 : 0), t, 0.15);
    },
    ui(i) { play('ui', { vol: 0.45, wet: 0.05, max: 2 }); },
    setScale(k) { refScale = k; },
    musicSeek(sec) { if (mus) { try { mus.currentTime = sec; } catch (e) {} } },
    music(on) { musicOn = on; if (mus) { if (on) mus.play().catch(() => {}); else mus.pause(); } },
    get stats() { return { voices, peak, stolen, dropped, max: MAX_VOICES, state: ctx ? ctx.state : 'none', loaded: Object.keys(buffers).length }; },
    mute(m) { muted = m; applyVol(); if (mus) mus.muted = m; },
    suspend(s) { if (!ctx) return; if (s) { ctx.suspend(); if (mus) mus.pause(); } else { ctx.resume(); if (mus && musicOn) mus.play().catch(() => {}); } },
    get ready() { return !!ctx && Object.keys(buffers).length > 0; }
  };
  global.FPVAudio = A;
})(window);
