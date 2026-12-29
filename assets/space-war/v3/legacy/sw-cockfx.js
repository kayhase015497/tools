/* sw-cockfx.js — v3 build 37：艙罩玻璃、艙內火花、受損演出、擊毀前的第一人稱動畫 */
'use strict';
/* ── 近身粒子（座標＝機身座標；沿用 GPU 粒子著色器，只在發射時寫一次資料） ── */
const NFX = (() => {
  const N = 1400, mk = (n) => new THREE.InstancedBufferAttribute(new Float32Array(N * n), n).setUsage(THREE.DynamicDrawUsage), A = { aPos: mk(3), aVel: mk(3), aColor: mk(4), aT: mk(4), aS: mk(2) }; for (let i = 0; i < N; i++) A.aT.array[i * 4] = 1e9;
  const mat = SW2.cabinMat.additive(SW2.nodes.particleMaterial(0.12)), m = new THREE.Mesh(SW2.nodes.quadGeometry(N, A), mat); m.frustumCulled = false; m.renderOrder = 20; m.visible = false; cockScene.add(m); let i = 0, t = 0, last = -9, dirty = false;
  return { emit(x, y, z, vx, vy, vz, r, g, b, size, life, drag, type, grow) { const k = i++ % N; A.aPos.array.set([x, y, z], k * 3); A.aVel.array.set([vx, vy, vz], k * 3); A.aColor.array.set([r, g, b, 1], k * 4); A.aT.array.set([t, life, drag || 0, grow || 0], k * 4); A.aS.array.set([size, type || 0], k * 2); last = Math.max(last, t + life); dirty = true; },
    update(dt) { t += dt; mat.uniforms.uTime.value = t; mat.uniforms.scale.value = H * renderer.getPixelRatio() * GOV.scale / (2 * Math.tan(THREE.MathUtils.degToRad(cockCam.fov) / 2)); m.visible = t < last; if (dirty) { for (const q in A) A[q].needsUpdate = true; dirty = false; } } };
})();
function nfxSparks(x, y, z, n, sp, dx, dy, dz) { for (let i = 0; i < n; i++) { const a = rnd(0, TAU), u = rnd(-1, 1), c = Math.sqrt(1 - u * u), v = sp * rnd(.3, 1); NFX.emit(x, y, z, Math.cos(a) * c * v + (dx || 0), u * v + (dy || 0), Math.sin(a) * c * v + (dz || 0), 3.2, rnd(1.2, 2.4), rnd(.3, .9), rnd(.0025, .006), rnd(.25, .9), 2.2); } NFX.emit(x, y, z, 0, 0, 0, 2.5, 2.2, 1.8, .10, .09, 0, 1); }

/* ── 艙罩玻璃：前擋風與兩側，參數曲面 ── */
const GLASS = { u: null, meshes: [], crackT: 0 };
(function () {
  const mat = SW2.cabinMat.canopyGlass(SW2.cabinMat.crackTexture()); GLASS.u = mat.uniforms;
  const surf = (f, nu, nv) => { const p = [], uv_ = [], ix = []; for (let j = 0; j <= nv; j++) for (let i = 0; i <= nu; i++) { p.push(...f(i / nu, j / nv)); uv_.push(i / nu, j / nv); } for (let j = 0; j < nv; j++) for (let i = 0; i < nu; i++) { const a = j * (nu + 1) + i; ix.push(a, a + 1, a + nu + 1, a + 1, a + nu + 2, a + nu + 1); } const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(p, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(uv_, 2)); g.setIndex(ix); g.computeVertexNormals(); const m = new THREE.Mesh(g, mat); m.frustumCulled = false; m.renderOrder = 15; cockRoot.add(m); GLASS.meshes.push(m); };
  const mix3 = (a, b, t) => [lerp(a[0], b[0], t), lerp(a[1], b[1], t), lerp(a[2], b[2], t)];
  surf((u, v) => { const w = lerp(.62, .34, v), x = lerp(w, -w, u), b = 1 - (x / w) ** 2; return [x, lerp(-.29, .50, v) + b * .012, lerp(.87, .605, v) + b * .10 + Math.sin(v * Math.PI) * .05]; }, 14, 8);
  for (const s of [1, -1]) surf((u, v) => { const a = mix3([s * .625, -.215, .84], [s * .615, -.20, -.60], u), b = mix3([s * .35, .50, .60], [s * .42, .47, -.62], u), p = mix3(a, b, v), k = Math.sin(v * Math.PI) * .10; return [p[0] + s * k, p[1] + k * .35, p[2]]; }, 12, 6);
})();

/* ── 側壁破口：洞本身露出太空，周圍一圈燒紅、翻起的金屬 ── */
const BREACH = (() => {
  const g = new THREE.Group(), rim = [], P = [];
  let s = 31; const r = () => ((s = (s * 16807) % 2147483647) / 2147483647), nn = 46; let w = .8;
  for (let i = 0; i < nn; i++) { const a = i / nn * TAU; w += (r() - .5) * .42; w = clamp(w, .62, 1.12); const q = .29 * w; rim.push([Math.cos(a) * q * 1.3, Math.sin(a) * q]); }
  P.push(0, 0, 0); rim.forEach((p) => P.push(p[1], 0, p[0])); const ix = []; for (let i = 0; i < nn; i++) ix.push(0, 1 + i, 1 + (i + 1) % nn); const hg = new THREE.BufferGeometry(); hg.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); hg.setIndex(ix); const hole = new THREE.Mesh(hg, SW2.cabinMat.holeMat()); hole.frustumCulled = false; hole.renderOrder = 8; g.add(hole);
  // 撕裂的蒙皮：每段一片往外（艙外）翻、往內捲的薄片，內緣燒紅
  const tp = [], gl = [], quad = (A, B, C, D, ga, gb) => { tp.push(...A, ...B, ...C, ...A, ...C, ...D); gl.push(ga, ga, gb, ga, gb, gb); };
  for (let i = 0; i < nn; i++) { const a = rim[i], b = rim[(i + 1) % nn], k = 1.06 + r() * .16, h1 = r() * .035, h2 = r() * .035, q = (p, f, h) => [p[1] * f, h, p[0] * f]; quad(q(a, .97, h1 + .004), q(b, .97, h2 + .004), q(b, k, .012 + h2), q(a, k, .012 + h1), 1, .12); quad(q(a, k, .012 + h1), q(b, k, .012 + h2), q(b, k + .16, .001), q(a, k + .16, .001), .12, 0);
    if (r() < .45) { const f = .80 + r() * .12, m = [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2]; tp.push(...q(a, .98, .006), ...q(b, .98, .006), ...q(m, f, .03 + r() * .05)); gl.push(.5, .5, 1); } }
  const tg = new THREE.BufferGeometry(); tg.setAttribute('position', new THREE.Float32BufferAttribute(tp, 3)); tg.setAttribute('aGlow', new THREE.Float32BufferAttribute(gl, 1)); tg.computeVertexNormals(); const tm = new THREE.Mesh(tg, SW2.cabinMat.tornMat()); tm.frustumCulled = false; tm.renderOrder = 9; g.add(tm); g.visible = false; cockRoot.add(g);
  return { g, torn: tm, set(side) { g.visible = !!side; if (!side) return; g.position.set(side * .505, -.24, .22); g.rotation.set(0, 0, side * 1.42); g.scale.setScalar(1.05); } };
})();

/* ── 擊毀前的第一人稱動畫：'face' 右手遮臉、'both' 雙手護住畫面、'breach' 側壁炸開把人吸出去 ── */
const DYING = { on: false, type: '', t: 0, side: 1, dur: 2.7, n: 0, spin: new THREE.Vector3(), out: false };
Object.assign(HAND_ACTS, {
  dieFace: { side: 'R', dur: 2.7, w: (t) => smooth(clamp((t - .06) / .20, 0, 1)), pose(S, t) { const q = Math.sin(t * 30) * .004; freePose(S, -.135 + q, -.115 + t * .03, .300 - t * .06, [.80, .56, -.12], [-.10, -.16, -.98], 'claw', .10); S.pole = 1.1; } },
  dieFaceL: { side: 'L', dur: 2.7, w: (t) => smooth(clamp((t - .10) / .25, 0, 1)), pose(S, t) { freePose(S, .43, .115, .47, [-.05, .70, .70], [.75, .45, -.45], 'grip', 0); } },   // 左手抓住艙罩把手
  dieBoth: { side: 'RL', dur: 2.7, w: (t) => smooth(clamp((t - .05) / .18, 0, 1)), pose(S, t, s) { const g = s === 'R' ? -1 : 1, j = Math.sin(t * 40 + g) * .004; freePose(S, g * (.150 - t * .03) + j, -.150 + t * .05, .345 - t * .07, [-g * .22, .96, .05], [g * .10, -.02, -1], 'open', .14); } },
  dieBreach: { side: 'RL', dur: 2.7, w: (t) => smooth(clamp((t - .10) / .16, 0, 1)), pose(S, t, s) { const g = s === 'R' ? -1 : 1, D = DYING.side, k = smooth(clamp((t - .15) / .35, 0, 1)); freePose(S, -D * (.10 + k * .10) + g * .14, -.10 + k * .05 + Math.sin(t * 21 + g) * .02, .36 + k * .03, [-D * .62, .35, .70], [g * .3, .75, -.55], 'open', .16); } }
});
function dyingStart() {
  const P = player; if (DYING.on || P.dead) return; const calm = POV.k + POV.shakeK < 0.05;
  if (WALK.on) walkEnd(); DYING.on = true; DYING.type = DYING.force || diePick(calm); DYING.n++; DYING.t = 0; DYING.out = false; DYING.side = Math.random() < .5 ? 1 : -1; DYING.dur = DYING.type === 'breach' ? 5.3 : 2.6; DYING.spin.set(rnd(-.5, .5), rnd(-.4, .4), rnd(.7, 1.3) * (Math.random() < .5 ? -1 : 1)); HANDS.acts.length = 0;
  if (DYING.type === 'face') { HANDS.act('dieFace'); HANDS.act('dieFaceL'); } else if (DYING.type === 'both') HANDS.act('dieBoth'); else if (DYING.type === 'breach') HANDS.act('dieBreach', 1.15);
  dieBegin(); FPVAudio.play('explosion_med', { vol: .9, wet: .1 }); cam.shake = 1.4; hurtK = 1; POV.look.y = POV.look.p = 0;
}
function dyingStep(dt) {   // 由 stepPlayer 呼叫：戰機失控打轉，不接受操作
  const D = DYING, P = player; D.t += dt; const t = D.t; input.mx = input.my = 0; P.boost = false; P.hull = Math.max(1, P.hull); P.shield = 0;
  P.w.lerp(D.spin, Math.min(1, dt * (D.def && D.def.calm ? .5 : 1.6))); QT.setFromEuler(new THREE.Euler(P.w.x * dt, P.w.y * dt, P.w.z * dt)); P.q.multiply(QT).normalize(); P.vel.multiplyScalar(1 - dt * .12); P.pos.addScaledVector(P.vel, dt); const s = P.ship; s.x = P.pos.x; s.y = P.pos.y; s.z = P.pos.z; s.vx = P.vel.x; s.vy = P.vel.y; s.vz = P.vel.z;
  const quiet = D.def && D.def.calm || D.free; cam.shake = Math.max(cam.shake * Math.exp(-dt * 5), quiet ? .06 : .28); HANDS.hit = Math.max(HANDS.hit, quiet ? .12 : .5);
  if (!quiet) { if (Math.random() < dt * 14) nfxSparks(rnd(-.5, .5), rnd(-.5, -.25), rnd(.5, .85), 10, .9); if (Math.random() < dt * 3) { cam.shake = Math.min(1.5, cam.shake + .5); povKick(rnd(-.4, .4), rnd(-.3, .3), rnd(-.3, .2), rnd(-1, 1) * .6, rnd(-1, 1) * .6, rnd(-1, 1)); FPVAudio.play('hit_hull', { vol: .8, wet: .1 }); } }
  if (D.def) D.def.step(t, dt);
  else if (D.type === 'breach') {
    const g = D.side; if (t > .35 && !BREACH.g.visible) { BREACH.set(g); GLASS.crackT = 1; cam.shake = 1.6; hurtK = 1; POV.rumble = 1.4; povKick(-g * .9, .1, -.2, .2, -g * 1.6, g * 1.4); nfxSparks(g * .5, -.2, .25, 90, 2.6, -g * 1.2); fx.emit(P.pos.x, P.pos.y, P.pos.z, 0, 0, 0, 1, .8, .5, 60, .2, 0, 1); FPVAudio.play('explosion_big', { vol: 1, wet: .05 }); FPVAudio.play('decomp', { vol: 1, wet: .05 }); FPVAudio.scene('hush'); }
    if (t > .35) { for (let i = 0; i < 5; i++) { const x = rnd(-.5, .5), y = rnd(-.6, .4), z = rnd(-.1, .8), dx = g * .52 - x, dy = -.24 - y, dz = .22 - z; NFX.emit(x, y, z, dx * 1.7, dy * 1.7, dz * 1.7, .55, .62, .7, rnd(.003, .009), .55, 0, 0); } BREACH.torn.material.uniforms.uHeat.value = 1.0 * Math.exp(-(t - .35) * .7); }
    const k = clamp((t - 1.0) / 1.15, 0, 1), e = k * k * (1.6 - .6 * k); POV.ext = POV.ext || new THREE.Vector3(); POV.ext.set(g * 1.35 * e, -.12 * Math.sin(e * 3) + .12 * e, .10 * e); POV.look.y = g * smooth(clamp((t - .4) / 1.1, 0, 1)) * (1.15 + e * .2) - g * smooth(clamp((t - 2.05) / .7, 0, 1)) * 2.6; POV.look.p = .12 * Math.sin(t * 3); POV.roll = g * e * 1.2;
    if (t > 2.05 && !D.free) pilotOut('wing', { x: g, y: .35, z: .4, dist: 7 });   // 已在艙外：望著自己的戰機從破口那一側散開
  } else { POV.look.p = lerp(POV.look.p, D.type === 'both' ? -.05 : .04, dt * 3); if (t > 1.2 && GLASS.crackT < .8) { GLASS.crackT = .8; FPVAudio.play('glass_crack', { vol: 1, wet: .05 }); } if (t > D.dur - .5) P.fire = 1; }
  pilotOutStep(dt);
  // 在座艙裡被炸的：最後一聲爆炸把人拋出去，看著戰機散架
  if (t >= D.dur && !D.free && !D.coda && D.type !== 'shrapnel' && WRECK.src[s.kind]) { D.coda = true; D.dur = t + 3.2; VISOR.set('heat', 0); FLAMES.set(0, 0); FPVAudio.pilotLoop(null, 0); RING.g.visible = false; FPVAudio.play('explosion_big', { vol: 1, wet: .05 }); cam.shake = 1.5; pilotOut(null, { x: D.side * .8, y: .9, z: .3, dist: 8, flash: 1, col: '#ffe2bd' }); VISOR.set('crack', .5); }
  if (!D.fade && t > D.dur - .8 && (D.free || D.type === 'shrapnel' || !WRECK.src[s.kind])) { D.fade = true; setVeil('#000', 1, .78); }   // 順順淡到全黑，倒數的白字在黑幕上
  if (t >= D.dur) dyingEnd();
}
function dyingEnd() { const D = DYING; if (!D.on) return; D.on = false; BREACH.set(0); const boomed = D.boomed; dieClean(true); if (!D.fade) setVeil('#000', 1, .35); RESP.black = true; playerDie(boomed); player.respawn = 3; POV.look.y = POV.look.p = 0; POV.roll = 0; if (POV.ext) POV.ext.set(0, 0, 0); HANDS.acts.length = 0; POV.rumble = 0; GLASS.crackT = 0; }
function dyingCancel() { if (!DYING.on) return; DYING.on = false; WRECK.clear(); if (DYING.fade) setVeil('#000', 0, .2); BREACH.set(0); dieClean(false); POV.look.y = POV.look.p = 0; POV.roll = 0; if (POV.ext) POV.ext.set(0, 0, 0); HANDS.acts.length = 0; GLASS.crackT = 0; }

/* 每幀：玻璃光照、裂紋、低血量火花 */
const cockFire = new THREE.PointLight(0xff5a20, 0, 3); cockFire.position.set(.3, -.55, .5); cockScene.add(cockFire);
let sparkT = 2;
function cockFxUpdate(dt) {
  const P = player, U = GLASS.u, low = 1 - clamp(P.hull / P.hullMax / .4, 0, 1), inside = LAUNCH.on ? .12 : 1; U.uSun.value.copy(cockKey.position).sub(cockKey.target.position).normalize(); U.uSunK.value = inside; const c = Math.max(GLASS.crackT, low > .05 ? .35 + low * .4 : 0); U.uCrack.value += (c - U.uCrack.value) * Math.min(1, dt * (c > U.uCrack.value ? 14 : 3)); U.uFlash.value.set(cockFlash.color.r, cockFlash.color.g, cockFlash.color.b).multiplyScalar(Math.min(.5, cockFlash.intensity * .08));
  GLASS.meshes.forEach((m, i) => { m.visible = (TIER > 0 || U.uCrack.value > .02) && !(i === 0 && GLASS.broken); }); if (G.started) pilotLoad(); BITS.update(running3() ? dt : 0); if (DYING.on && DYING.out) cockRoot.visible = false;
  if (DYING.free) { cockFire.intensity = 0; NFX.update(running3() ? dt : 0); return; }
  cockFire.intensity = DYING.on ? (2.4 + povNoise(POV.t * 23, 2) * 1.2) * Math.PI * clamp(DYING.t, 0, 1) : low * (.5 + .4 * povNoise(POV.t * 9, 4));
  if (low > .25 && !DYING.on && running3()) { sparkT -= dt; if (sparkT < 0) { sparkT = rnd(.8, 3) / (.4 + low); nfxSparks(rnd(-.55, .55), rnd(-.5, -.3), rnd(.6, .85), 16, .8); } }
  muzzleUpdate(dt); NFX.update(running3() ? dt : 0);
}
const running3 = () => G.started && !G.paused;

/* ── v3 build 45：開火時砲口閃光照亮座艙與雙手；高速時有微塵掠過艙罩 ── */
const MUZ = { k: 0, side: 0, c: [0.3, 0.8, 1.4] };
function muzzleFx(gun, kind) {
  if (!cockpitVisible() || LAUNCH.on) return; const a = fleet.kinds[kind].anchors.HP_COCKPIT; if (!gun) { MUZ.k = 1.3; MUZ.c = [1.6, .9, .45]; MUZ.side = 0; for (let i = 0; i < 14; i++) NFX.emit(rnd(-.3, .3), -2.4, 3 + rnd(0, 2), rnd(-3, 3), rnd(-2, 2), rnd(10, 40), .35, .3, .26, rnd(.4, .9), rnd(.3, .7), 2, 0, 1.4); return; }
  V.set(gun.x - player.pos.x, gun.y - player.pos.y, gun.z - player.pos.z).applyQuaternion(QT.copy(player.q).invert()).sub(a); const c = kind === 'ifgt' ? [1.9, .55, .25] : [.4, 1.2, 2.0]; MUZ.c = c; MUZ.k = Math.min(1, MUZ.k + .55); MUZ.side = V.x; const z = Math.max(V.z, .8) + 1.2;
  NFX.emit(V.x, V.y, z, 0, 0, 0, c[0], c[1], c[2], rnd(.8, 1.3), .055, 0, 1); NFX.emit(V.x, V.y, z + .5, 0, 0, 60, c[0] * .6, c[1] * .6, c[2] * .6, .55, .05, 0, 0);
}
let mDust = 0;
function muzzleUpdate(dt) {
  MUZ.k *= Math.exp(-dt * 22); if (MUZ.k > .02) { const k = Math.min(1.2, MUZ.k); cockFlash.color.setRGB(MUZ.c[0], MUZ.c[1], MUZ.c[2]); cockFlash.position.set(MUZ.side * .8, .15, 2.2); cockFlash.intensity = Math.max(cockFlash.intensity, k * 2.2); }
  const v = player.vel.length(); if (v > 120 && !LAUNCH.on && !DYING.on && running3()) { mDust += dt * Math.min(46, v * .11); while (mDust > 1) { mDust--; const a = rnd(0, TAU), r = rnd(1.3, 7); NFX.emit(Math.cos(a) * r, Math.sin(a) * r, 42, 0, 0, -v * .55, .22, .25, .32, rnd(.012, .035), 1.1, 0, 0); } }
}
