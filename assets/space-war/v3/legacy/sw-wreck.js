/* sw-wreck.js — v3 build 88：玩家戰機散架（星槎／公司戰機各用自己的模型）＋甩出艙外的鏡頭＋黑幕倒數
 *
 * 零件檔 fgt_wreck.glb／ifgt_wreck.glb（tools-src/blender/space-war/build_fighter_wreck.py）：外皮與完整戰機相同，斷口有隔艙、縱樑與管線。
 * 一開始所有零件是同一個剛體（看起來就是完整的戰機），散架方案依時間把零件一組一組拆下來；拆下時沿用原本的速度與轉動，再加爆炸的推力。
 * Godot 版是 godot/scripts/fighter_wreck.gd，方案與數值要一起改。 */
'use strict';
/* [時間, 拆下的零件（'*'＝全部散開；X＝被打中的那側、Y＝另一側）, 推力, 爆炸大小] */
const WRECK_PLANS = {
  waist: { fgt: [[0, ['bow', 'canF'], 3.4, 5], [.85, ['tail'], 3, 3], [1.35, ['canR'], 4, 4], [2.0, '*', 6, 8]], ifgt: [[0, ['tip', 'neck'], 3.4, 5], [.8, ['wX', 'wXt'], 4, 4], [1.45, ['wYt'], 3, 2.5], [2.0, '*', 6, 8]] },   // 攔腰折斷
  wing: { fgt: [[.10, ['hullX'], 4.2, 5], [.95, ['canF'], 3, 3], [1.5, ['bow'], 3, 3], [2.0, '*', 6, 8]], ifgt: [[.10, ['wX', 'wXt'], 4.6, 5], [.9, ['wYt'], 3, 2.5], [1.45, ['tip'], 3, 3], [2.0, '*', 6, 8]] },        // 單側炸飛
  peel: { fgt: [[.05, ['canF'], 3.6, 3], [.4, ['canR'], 4, 4], [1.0, ['tail'], 3, 3], [1.4, ['hullX'], 3.6, 4], [2.0, '*', 6, 8]], ifgt: [[.05, ['wXt'], 3.4, 2.5], [.35, ['wYt'], 3.4, 2.5], [.8, ['wX'], 4, 4], [1.15, ['wY'], 4, 4], [1.6, ['tip'], 3, 3], [2.05, '*', 6, 8]] },   // 一層一層剝落
  burst: { fgt: [[.12, '*', 6.5, 9]], ifgt: [[.12, '*', 6.5, 9]] },   // 整架炸開
  drift: { fgt: [[1.0, ['tail'], 2.6, 3], [2.1, ['hullX'], 3.2, 4], [3.5, '*', 7, 10]], ifgt: [[1.0, ['wXt'], 2.6, 2.5], [2.1, ['wY', 'wYt'], 3.4, 4], [3.5, '*', 7, 10]] }   // 漂流時遠遠看著它解體
};
const WRECK = { src: {}, on: null, heat: null, last: '' };
WRECK.load = function () {
  WRECK.heat = SW2.cabinMat.tornMat(); const V_ = new THREE.Vector3();
  return Promise.all(['fgt', 'ifgt'].map((k) => new Promise((res) => new THREE.GLTFLoader().load(CABIN_BASE + k + '_wreck.glb?b=' + SW2.BUILD, (g) => {
    const P = {}; g.scene.updateMatrixWorld(true);
    for (const n of g.scene.children.length === 1 && !g.scene.children[0].isMesh && !/^(bow|can|hull|tail|tip|neck|core|w[LR])/.test(g.scene.children[0].name) ? g.scene.children[0].children : g.scene.children) {
      const c = n.getWorldPosition(new THREE.Vector3()), q = { c, skin: null, inner: null, hot: [], r: 1 };
      n.traverse((m) => { if (!m.isMesh) return; const geo = m.geometry.clone().applyMatrix4(m.matrixWorld); geo.translate(-c.x, -c.y, -c.z); if (/skin/.test(m.material.name)) { q.skin = geo; geo.computeBoundingSphere(); q.r = geo.boundingSphere.radius; } else { const C = geo.attributes.color, p = geo.attributes.position, G_ = new Float32Array(p.count); for (let i = 0; i < p.count; i++) { G_[i] = C.getX(i); if (G_[i] > .7 && i % 7 === 0) q.hot.push(V_.fromBufferAttribute(p, i).clone()); } geo.deleteAttribute('color'); geo.setAttribute('aGlow', new THREE.BufferAttribute(G_, 1)); q.inner = geo; } });
      if (q.skin) P[n.name] = q;
    }
    WRECK.src[k] = P; res();
  }, undefined, (e) => { console.warn('戰機殘骸載入失敗', k, e); res(); }))));
};
/* 近看用的材質：原貼圖，不帶戰場上的藍色輪廓光與程序化接縫 */
function wreckMat(kind) { const a = assets[kind === 'ifgt' ? 'ipcfighter' : 'fighter']; return a && a.parts[0] ? shipCloneMat(a.parts[0].material) : new THREE.MeshStandardMaterial({ color: 0x8a8f98 }); }
/* 產生：plan 省略＝隨機（不連續重複）；side＝被打中的那側 */
WRECK.spawn = function (ship, vel, w, plan, side) {
  const src = WRECK.src[ship.kind]; if (!src) return null; WRECK.clear(); if (!plan) { const L_ = ['waist', 'wing', 'peel', 'burst'].filter((n) => n !== WRECK.last); plan = pick(L_); } WRECK.last = plan;
  const X = side > 0 ? 'L' : 'R', Y = side > 0 ? 'R' : 'L', names = (l) => (l === '*' ? l : l.map((n) => n.replace('X', X).replace('Y', Y))), q = ship.q ? ship.q.clone() : new THREE.Quaternion();
  const W_ = WRECK.on = { t: 0, plan, ev: WRECK_PLANS[plan][ship.kind].map((e) => [e[0], names(e[1]), e[2], e[3]]), bodies: [], root: new THREE.Group(), c: new THREE.Vector3(ship.x, ship.y, ship.z), kind: ship.kind, src }; scene.add(W_.root);
  WRECK.heat.uniforms.uHeat.value = 1; const mat = wreckMat(ship.kind); W_.mesh = {}; for (const n in src) { const g = W_.mesh[n] = new THREE.Group(), a = new THREE.Mesh(src[n].skin, mat); a.frustumCulled = false; g.add(a); if (src[n].inner) { const b = new THREE.Mesh(src[n].inner, WRECK.heat); b.frustumCulled = false; g.add(b); } }
  wreckBody(W_, Object.keys(src), new THREE.Vector3(ship.x, ship.y, ship.z), q, vel.clone(), w.clone().applyQuaternion(q)); return W_;
};
/* 一個剛體：pos＝機身原點（不是質心）換算後的質心；零件相對質心擺放 */
function wreckBody(W_, list, org, q, v, w) {
  const com = new THREE.Vector3(); let m = 0; for (const n of list) { const s = W_.src[n], k = s.r * s.r; com.addScaledVector(s.c, k); m += k; } com.multiplyScalar(1 / m);
  const g = new THREE.Group(), pos = com.clone().applyQuaternion(q).add(org); for (const n of list) { const h = W_.mesh[n]; h.position.copy(W_.src[n].c).sub(com); g.add(h); } g.position.copy(pos); g.quaternion.copy(q); W_.root.add(g); const b = { g, list, com, pos, q: q.clone(), v, w, m, a: [0, 0, 0], tr: rnd(.6, 1.3) }; W_.bodies.push(b); return b;
}
const _wo = new THREE.Vector3(), _wd = new THREE.Vector3(), _wh = new THREE.Vector3(), _wqq = new THREE.Quaternion();
function wreckSplit(W_, b, sets, force, boom) {   // sets：[[零件…],…]；沒列到的留在原剛體
  const org = _wo.copy(b.com).negate().applyQuaternion(b.q).add(b.pos).clone(), out = []; W_.root.remove(b.g); W_.bodies.splice(W_.bodies.indexOf(b), 1); const rest = b.list.filter((n) => !sets.some((s) => s.includes(n))); if (rest.length) sets = [...sets, rest];
  for (const s of sets) { const n = wreckBody(W_, s, org, b.q, b.v.clone(), b.w.clone()), r = n.pos.clone().sub(b.pos); n.v.add(_wd.crossVectors(b.w, r)); r.addScaledVector(V.set(rnd(-1, 1), rnd(-1, 1), rnd(-1, 1)), .35); if (r.lengthSq() < 1e-4) r.set(0, 1, 0); r.normalize(); const k = force * Math.min(1.5, Math.sqrt(9 / (n.m + 2))) * rnd(.75, 1.2); n.v.addScaledVector(r, k); n.w.addScaledVector(V.set(rnd(-1, 1), rnd(-1, 1), rnd(-1, 1)).normalize(), Math.min(2.6, k * .42)); out.push(n); }
  const a = out[0], c = out.length > 1 ? _wd.copy(a.pos).lerp(out[out.length - 1].pos, .5) : _wd.copy(a.pos); wreckBoom(c.x, c.y, c.z, b.v, boom);
}
function wreckBoom(x, y, z, v, s) {
  fx.explode3(x, y, z, s, 0, -1, { noChain: true, flameOnly: true }); fx.emit(x, y, z, v.x, v.y, v.z, 1, .85, .6, s * 2.4, .14, 0, 0, 1); boomLight(x, y, z, Math.min(5, s * .35), [1, .7, .4]);
  for (let i = 0, n = 16 + s * 4; i < n; i++) { V.set(rnd(-1, 1), rnd(-1, 1), rnd(-1, 1)).normalize().multiplyScalar(rnd(4, 16 + s * 1.4)); fx.emit(x, y, z, v.x + V.x, v.y + V.y, v.z + V.z, 1, rnd(.4, .8), rnd(.1, .3), rnd(.08, .22), rnd(.5, 1.8), .5); }
}
WRECK.step = function (dt) {
  const W_ = WRECK.on; if (!W_ || !(dt > 0)) return; W_.t += dt; WRECK.heat.uniforms.uHeat.value = .45 + .55 * Math.exp(-W_.t * .22);
  while (W_.ev.length && W_.t >= W_.ev[0][0]) {
    const [, l, f, boom] = W_.ev.shift(); if (l === '*') { const big = W_.bodies.reduce((a, b) => (b.m > a.m ? b : a)); for (const b of W_.bodies.slice()) if (b.list.length > 1) wreckSplit(W_, b, b.list.map((n) => [n]), f, b === big ? boom : boom * .35); else b.v.addScaledVector(_wd.copy(b.pos).sub(W_.c).normalize(), f * .4); W_.boom = true; if (WRECK.onBoom) WRECK.onBoom(boom); }
    else for (const b of W_.bodies.slice()) { const s = l.filter((n) => b.list.includes(n)); if (s.length && s.length < b.list.length) { wreckSplit(W_, b, [s], f, boom); if (WRECK.onBoom) WRECK.onBoom(boom); break; } }
  }
  let n = 0; W_.c.set(0, 0, 0);
  for (const b of W_.bodies) {
    if (b.follow) b.follow(b); else { b.pos.addScaledVector(b.v, dt); const w = b.w.length(); if (w > 1e-4) b.q.premultiply(_wqq.setFromAxisAngle(_wd.copy(b.w).divideScalar(w), w * dt)).normalize(); }
    b.g.position.copy(b.pos); b.g.quaternion.copy(b.q); W_.c.addScaledVector(b.pos, b.m); n += b.m; if (b.g.visible === false) continue;
    const hot = []; for (const k of b.list) if (W_.src[k].hot.length) hot.push(k); if (!hot.length) continue; const burn = Math.exp(-W_.t * .28) * b.tr, open = b.list.length < Object.keys(W_.src).length ? 1 : .35;
    const at = () => { const k = hot[Math.random() * hot.length | 0], h = W_.src[k].hot; return _wh.copy(h[Math.random() * h.length | 0]).add(W_.src[k].c).sub(b.com).applyQuaternion(b.q).add(b.pos); };
    b.a[0] += dt * 85 * burn * open; while (b.a[0] > 1) { b.a[0]--; const p = at(); fx.fire(p.x, p.y, p.z, b.v.x * .92 + rnd(-1, 1), b.v.y * .92 + rnd(-1, 1), b.v.z * .92 + rnd(-1, 1), .10, rnd(.28, .62), rnd(.22, .5), [1, .45, .1], 1.2, .55, {}); }
    b.a[1] += dt * 7 * open; while (b.a[1] > 1) { b.a[1]--; const p = at(); fx.smoke(p.x, p.y, p.z, b.v.x * .85, b.v.y * .85, b.v.z * .85, .35, rnd(1.4, 2.8), rnd(1.6, 3), [.9, .34, .08], .5, .5, { radius: 6, cx: b.pos.x, cy: b.pos.y, cz: b.pos.z }); }
    b.a[2] += dt * 22 * burn * open; while (b.a[2] > 1) { b.a[2]--; const p = at(); fx.emit(p.x, p.y, p.z, b.v.x + rnd(-4, 4), b.v.y + rnd(-4, 4), b.v.z + rnd(-4, 4), 1, rnd(.45, .8), .2, rnd(.05, .13), rnd(.4, 1.3), .4); }
  }
  if (n) W_.c.multiplyScalar(1 / n);
  if (DYING.free) { const p = BL[bli % 3]; if (p.k < .4) { p.l.position.copy(camera.position).lerp(W_.c, .45); p.l.position.y += 5; p.l.color.setRGB(1, .80, .62); p.k = .42 + .14 * Math.random(); p.size = 1; p.l.distance = 300; } }   // 火光映在朝向駕駛的那一面：背光時也看得清楚機身
};
WRECK.clear = function () { if (WRECK.on) { scene.remove(WRECK.on.root); WRECK.on = null; } };
/* ── 甩出艙外：主相機留在太空中翻滾、望著自己的戰機散架，近身相機只畫雙手 ── */
function pilotOut(plan, o) {
  const D = DYING, P = player; if (D.free) return; o = o || {}; const s = P.ship; D.out = D.free = true; D.t0 = D.t; D.dist = o.dist || 8; D.wp = camera.position.clone(); V.set(o.x != null ? o.x : D.side, o.y != null ? o.y : .35, o.z != null ? o.z : -.25).normalize().applyQuaternion(P.q); D.wp.addScaledVector(V, D.dist); D.wv = P.vel.clone().addScaledVector(V, o.speed || 3); D.look = new THREE.Vector3(s.x, s.y, s.z); D.tum = o.tumble == null ? 1 : o.tumble;
  if (WRECK.on && o.keep) { for (const b of WRECK.on.bodies) { b.follow = null; b.g.visible = true; for (const n of b.list) WRECK.on.mesh[n].visible = true; } } else WRECK.spawn(s, P.vel, P.w, plan, D.side); s.hidden = !!WRECK.on; D.boomed = !!WRECK.on; WRECK.onBoom = (k) => { cam.shake = Math.max(cam.shake, Math.min(1, k * .07)); FPVAudio.play(k > 8 ? 'explosion_big' : 'explosion_med', { vol: Math.min(1, .35 + k * .05), wet: .1, cutoff: 900 }); cockFlash.color.setRGB(1, .72, .45); cockFlash.position.set(0, .3, 3); cockFlash.intensity = Math.min(16, 3 + k); };
  HANDS.acts.length = 0; cockScene.add(HANDS.root); HANDS.act('dAdrift', 1); FPVAudio.scene('vacuum'); BITS.clear(); if (o.flash !== 0) flashVeil(o.col || '#fff', o.flash || .5, .5); D.spin.multiplyScalar(.55);
}
const _oq = new THREE.Quaternion(), _om = new THREE.Matrix4(), _oe = new THREE.Euler();
function pilotOutStep(dt) { const D = DYING; if (!D.free) return; D.wp.addScaledVector(D.wv, dt); const c = WRECK.on ? WRECK.on.c : player.pos; D.look.addScaledVector(player.vel, dt).lerp(c, Math.min(1, dt * 3)); cockFlash.intensity *= Math.exp(-dt * 3); if (D.t - D.t0 < 2 && Math.random() < dt * 14) NFX.emit(rnd(-.4, .4), rnd(-.3, .3), .9, rnd(-.1, .1), rnd(-.1, .1), rnd(.3, .9), .5, .56, .62, rnd(.002, .006), 2.4, 0, 0); }
function driftCamera() {   // 由 povApply 呼叫
  const D = DYING, u = D.t - D.t0, up = V.set(0, 1, 0).applyAxisAngle(V2.set(.3, .2, 1).normalize(), u * .13), w = Math.max(0, 1 - u / .75) * D.tum, sh = Math.min(1, cam.shake) * POV.shakeK * .02; camera.position.copy(D.wp); _om.lookAt(D.wp, D.look, up); _oq.setFromRotationMatrix(_om).multiply(QT.setFromEuler(_oe.set(Math.sin(u * .6) * .05 + w * w * 1.9 + povNoise(POV.t * 23, 3) * sh, Math.sin(u * .43) * .07 + w * w * .9 * D.side + povNoise(POV.t * 21, 5) * sh, w * w * 1.6))); camera.quaternion.copy(_oq);
  const b = Math.sin(D.t * 1.9) * .004; cockCam.position.set(0, b, 0); cockCam.quaternion.copy(POV_FLIP); HANDS.root.position.set(0, 0, 0); HANDS.root.quaternion.identity();
}
/* 機頭折斷時，真正的機鼻跟著座艙前半一起飛走（座艙裡看得到自己的機鼻離開） */
function noseWreck() {
  const s = player.ship, W_ = WRECK.spawn(s, player.vel, player.w, 'waist', DYING.side); if (!W_) return; const front = W_.ev.shift()[1], b0 = W_.bodies[0]; wreckSplit(W_, b0, [front], 0, 0.01); const a = fleet.kinds[s.kind].anchors.HP_COCKPIT, lift = s.kind === 'fgt' ? new THREE.Vector3(0, .75, 1.6) : new THREE.Vector3(0, .1, .25), hold = W_.ev; W_.ev = []; W_.held = hold;
  const lp = new THREE.Vector3(), base = (b) => { b.v.copy(player.vel); b.w.copy(player.w).applyQuaternion(player.q); };
  for (const b of W_.bodies) { const isF = b.list.includes(front[0]); b.g.visible = isF; if (isF) for (const n of b.list) if (n === 'canF') W_.mesh[n].visible = false; b.follow = isF ? (b) => { const N = NOSE.g; b.q.copy(player.q).multiply(N.quaternion); lp.copy(b.com).sub(a).add(lift).applyQuaternion(N.quaternion).add(N.position).add(a); b.pos.copy(lp).applyQuaternion(player.q).add(player.pos); base(b); b.v.addScaledVector(V.set(0, 0, 1).applyQuaternion(player.q), 2.2); } : (b) => { b.q.copy(player.q); b.pos.copy(b.com).applyQuaternion(player.q).add(player.pos); base(b); }; b.follow(b); }
}
function noseRelease() { const W_ = WRECK.on; if (W_ && W_.held) { W_.ev = W_.held.map((e) => [e[0] + W_.t - .45, e[1], e[2], e[3]]); W_.held = null; } }
/* ── 黑幕倒數：畫面順順淡到全黑，白字倒數，重生後淡入 ── */
const RESP = { on: false, el: null, n: -1 };
RESP.el = (() => { const d = document.createElement('div'); d.style.cssText = 'position:absolute;inset:0;z-index:21;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:14px;pointer-events:none;opacity:0;transition:opacity .45s;color:#fff;font-family:"Space Mono",monospace;text-align:center'; d.innerHTML = '<span style="font-size:clamp(11px,1.3vw,15px);letter-spacing:.55em;text-indent:.55em;opacity:.72">RESPAWN IN</span><b style="font-size:clamp(44px,7vw,84px);font-weight:400;line-height:1"></b>'; veil.after(d); return d; })();
const respWait = () => G.started && G.role === 'pilot' && player.dead && !(G.impacted || G.fpEnd || G.doom > 0) && !(G.mode === 'clash' && CLASH.result);
function respawnUi() {   // 每幀（drawHud）
  const R_ = RESP, k = player.respawn; if (!respWait()) { if (R_.on) { R_.on = false; R_.n = -1; R_.el.style.opacity = 0; WRECK.clear(); if (!LAUNCH.on && !(G.doom > 0)) setVeil('#000', 0, .9); } return; }
  if (!R_.on && k <= 3.75) { R_.on = true; if (!R_.black) setVeil('#000', 1, .75); R_.black = false; } const n = Math.ceil(Math.max(0, k)); if (R_.on && k <= 3 && n !== R_.n && n > 0) { R_.n = n; const b = R_.el.lastChild; b.textContent = n; b.style.transition = 'none'; b.style.opacity = 1; void b.offsetWidth; b.style.transition = 'opacity .95s ease-in'; b.style.opacity = .25; R_.el.style.opacity = 1; }
}
