/* sw-hands.js — v3 build 36：看得見的雙手與身體（分節裝甲手套）
 *
 * 手的局部座標（與 build_hands.py 相同）：原點＝手腕，+Z 指尖、+Y 手背、+X 拇指側（右手）。左手全部是鏡像。
 * 每幀：決定手腕姿態與各指彎曲 → 前向運動學 → 雙骨反向運動學接到肩膀 → 直接寫入骨頭矩陣。
 * 平時握著操縱桿／油門；HANDS.act(名稱) 可疊加動作（撥開關、按飛彈鈕、遮臉…），以權重混合，不會跳。 */
'use strict';
const H_F = [[[.0430, .002, .096], [.049, .032, .028]], [[.0142, .005, .101], [.054, .035, .029]], [[-.0150, .004, .097], [.049, .032, .028]], [[-.0428, -.001, .088], [.041, .027, .026]]];
const H_T = [[.040, -.014, .026], [.049, .040, .033]], H_TD = new THREE.Vector3(.66, -.28, .70).normalize(), H_TU = new THREE.Vector3(.55, .80, -.20);
const ARM_U = 0.31, ARM_F = 0.27;
/* 彎曲角（弧度）：[食,中,無名,小]×[根,中,末]，拇指 [屈,中,末,外展] */
const CURL = {
  grip:  [.85, 1.15, .75, .85, 1.15, .75, .88, 1.15, .75, .95, 1.2, .75, .30, .55, .45, 0],
  trig:  [.40, .95, .45, .85, 1.15, .75, .88, 1.15, .75, .95, 1.2, .75, .30, .55, .45, 0],
  fire:  [.52, 1.15, .62, .88, 1.15, .75, .90, 1.15, .75, .97, 1.2, .75, .30, .55, .45, 0],
  thumb: [.40, .95, .45, .85, 1.15, .75, .88, 1.15, .75, .95, 1.2, .75, .48, .40, .70, 0],
  open:  [.12, .18, .12, .08, .15, .10, .12, .18, .12, .20, .25, .15, -.05, .10, .05, .25],
  relax: [.35, .50, .30, .42, .55, .35, .50, .60, .38, .55, .65, .40, .15, .25, .20, .05],
  point: [.05, .10, .08, 1.35, 1.5, .9, 1.4, 1.5, .9, 1.4, 1.5, .9, .55, .70, .55, 0],
  fist:  [1.45, 1.6, 1.0, 1.45, 1.6, 1.0, 1.45, 1.6, 1.0, 1.45, 1.6, 1.0, .75, .85, .6, 0],
  claw:  [.45, .85, .65, .40, .80, .60, .45, .85, .65, .55, .9, .7, .20, .55, .45, .20]
};
const HANDS = { ready: false, root: new THREE.Group(), body: null, bones: {}, F0: {}, side: {}, acts: [], hit: 0, vis: 1 };
cockRoot.add(HANDS.root);
const M4 = () => new THREE.Matrix4(), V3n = (x, y, z) => new THREE.Vector3(x || 0, y || 0, z || 0), Qn = () => new THREE.Quaternion();
function handFrame(x, y, z, zd, up) { const X = V3n().crossVectors(up, zd).normalize(), Y = V3n().crossVectors(zd, X); return M4().makeBasis(X, Y, zd).setPosition(x, y, z); }
const MIR = M4().makeScale(-1, 1, 1), mir = (m) => M4().copy(MIR).multiply(m).multiply(MIR);
function handsInit() {
  const chain = (p, zd, up, Ls) => { const out = [], b = handFrame(p[0], p[1], p[2], zd, up); let at = V3n(p[0], p[1], p[2]); for (const L_ of Ls) { out.push(b.clone().setPosition(at)); at = at.clone().addScaledVector(zd, L_); } return out; };
  const R = {}; H_F.forEach((f, i) => chain(f[0], V3n(.03 * (1.5 - i) * .6, 0, 1).normalize(), V3n(0, 1, 0), f[1]).forEach((m, j) => { R['f' + i + '_' + j] = m; })); chain(H_T[0], H_TD, H_TU.clone(), H_T[1]).forEach((m, j) => { R['t_' + j] = m; });
  for (const s of ['R', 'L']) for (const k in R) HANDS.F0[s + '_' + k] = s === 'L' ? mir(R[k]) : R[k];
  return Promise.all([CABIN.load('hands_v3.glb', HANDS.root, { skin: true }), CABIN.load('body_v3.glb', cockRoot, { shadow: true })]).then(([h, b]) => {
    HANDS.body = b.scene; let sk = null; h.scene.traverse((m) => { if (m.isSkinnedMesh) { sk = sk || m.skeleton; m.frustumCulled = false; m.receiveShadow = true; m.castShadow = true; m.bindMode = 'attached'; m.bindMatrix.identity(); } });   // attached：抵消自己的世界矩陣。build 86 以前是 detached，離座後 HANDS.root 的位置被套兩次，手臂畫到兩倍遠
    h.scene.updateMatrixWorld(true); const inv = {}; sk.bones.forEach((bn, i) => { inv[bn.name] = M4().copy(sk.boneInverses[i]).invert(); }); sk.bones.forEach((bn) => { HANDS.root.add(bn); bn.matrixAutoUpdate = false; });
    for (const bn of sk.bones) { const f = HANDS.F0[bn.name]; HANDS.bones[bn.name] = { b: bn, k: f ? M4().copy(f).invert().multiply(inv[bn.name]) : inv[bn.name] }; }
    for (const s of ['R', 'L']) HANDS.side[s] = { cur: CURL.relax.slice(), pos: V3n(), q: Qn(), W: M4(), E: V3n() }; HANDS.ready = true;
  });
}
const setBone = (n, D) => { const b = HANDS.bones[n]; if (b) { b.b.matrix.multiplyMatrices(D, b.k); b.b.matrixWorldNeedsUpdate = true; } };
const _hm = M4(), _hm2 = M4(), _hx = V3n(), _hy = V3n(), _hz = V3n(), _hp = V3n(), _ha = V3n(), _hb2 = V3n(), _hq = Qn(), _hq2 = Qn(), _one = V3n(1, 1, 1);
/* 由指尖方向 z、手背方向 y 組成姿態 */
function handQuat(z, y, out) { _hz.copy(z).normalize(); _hx.crossVectors(y, _hz).normalize(); _hy.crossVectors(_hz, _hx); return out.setFromRotationMatrix(_hm.makeBasis(_hx, _hy, _hz)); }
/* 握把姿態：grip＝握把中心（機身座標）、ax＝握把朝上的軸 */
function gripPose(s, grip, ax, yaw, dev, out) {
  const sg = s === 'R' ? 1 : -1; _ha.set(Math.sin(yaw) * sg, 0, Math.cos(yaw)); _ha.addScaledVector(ax, -_ha.dot(ax)).normalize();   // 指尖方向：垂直於握把
  _hx.copy(ax); if (sg < 0) _hx.negate(); _hy.crossVectors(_ha, _hx); _hq.setFromRotationMatrix(_hm.makeBasis(_hx, _hy, _ha)); _hq2.setFromAxisAngle(AXY, dev * sg); out.q.copy(_hq).multiply(_hq2);
  _hp.set(0, -.0535, .083).applyQuaternion(out.q); out.pos.copy(grip).sub(_hp); return out;
}
function solveArm(s, S) {
  const sg = s === 'R' ? -1 : 1, W_ = S.W.compose(S.pos, S.q, _one); setBone(s + '_hand', W_);
  // 手指
  const c = S.cur; for (let i = 0; i < 5; i++) { let D = M4().copy(W_); for (let j = 0; j < 3; j++) { const n = i < 4 ? s + '_f' + i + '_' + j : s + '_t_' + j, F = HANDS.F0[n]; if (j === 0) { D.multiply(F); if (i < 4) D.multiply(_hm2.makeRotationY((1.5 - i) * (S.splay || 0) * -sg * -1)); else D.multiply(_hm2.makeRotationZ(c[15] * -sg)); } else D.multiply(_hm2.makeTranslation(0, 0, (i < 4 ? H_F[i][1] : H_T[1])[j - 1])); D.multiply(_hm2.makeRotationX(c[i * 3 + j])); setBone(n, D); } }
  // 肩 → 肘 → 腕
  const sh = _ha.set(sg * .205, -.265, -.05).add(HANDS.shoulder || _hb2.set(0, 0, 0)); if (S.pv && WALK.on) { const ty = WALK.g.torsoYaw; sh.x -= sg * .205 * (1 - Math.cos(ty)); sh.z -= sg * .205 * Math.sin(ty); } const d = _hb2.copy(S.pos).sub(sh), L_ = d.length(), st = Math.max(1, L_ / (ARM_U + ARM_F - .004)), u = ARM_U * st, f = ARM_F * st; d.divideScalar(L_ || 1);
  const a = clamp((u * u + L_ * L_ - f * f) / (2 * u * L_), -1, 1), pole = S.pv && WALK.on ? _hp.copy(S.pv) : _hp.set(sg * (S.pole != null ? S.pole : .55), -1, -.15); pole.addScaledVector(d, -pole.dot(d)).normalize(); S.E.copy(sh).addScaledVector(d, u * a).addScaledVector(pole, u * Math.sqrt(1 - a * a));
  _hz.copy(S.pos).sub(S.E).normalize(); _hy.set(0, 1, 0).applyQuaternion(S.q).lerp(_hx.copy(pole).negate(), .35); _hy.addScaledVector(_hz, -_hy.dot(_hz)).normalize(); _hx.crossVectors(_hy, _hz); setBone(s + '_fore', _hm.makeBasis(_hx, _hy, _hz.multiplyScalar(st)).setPosition(S.pos));
  _hz.copy(S.E).sub(sh).normalize(); _hy.copy(pole).negate().lerp(_hx.set(sg, .3, 0), .5); _hy.addScaledVector(_hz, -_hy.dot(_hz)).normalize(); _hx.crossVectors(_hy, _hz); setBone(s + '_upper', _hm.makeBasis(_hx, _hy, _hz.multiplyScalar(st)).setPosition(S.E));
}
/* ── 動作：{ side, dur, keys(t01, S) 直接改寫目標；w(t01) 權重 } ── */
const bell = (t, a, b) => smooth(clamp(t / a, 0, 1)) * (1 - smooth(clamp((t - b) / (1 - b), 0, 1)));
const freePose = (S, x, y, z, zd, yd, cur, splay) => { S.pos.set(x, y, z); handQuat(_ha.set(...zd), _hb2.set(...yd), S.q); S.cur = CURL[cur]; S.splay = splay || 0; };
const HAND_ACTS = {
  // 左手離開油門，去撥儀表板上的開關
  flip: { side: 'L', dur: 1.5, w: (t) => bell(t, .30, .62), pose(S, t) { const dn = smooth(clamp((t - .38) / .10, 0, 1)); freePose(S, .165, -.470 - dn * .012, .640 + dn * .008, [-.38, -.22, .9], [.15, .95, .28], 'point'); } },
  // 按飛彈鈕：右手拇指
  missile: { side: 'R', dur: .45, w: (t) => bell(t, .25, .45), pose(S) { S.cur = CURL.thumb; } },
  // 中彈：雙手一緊
  brace: { side: 'RL', dur: .5, w: (t) => bell(t, .12, .3) * .6, pose(S) { S.cur = CURL.fist; } }
};
HANDS.act = function (name, k) { const A = HAND_ACTS[name]; if (!A) return; for (const s of A.side) { if (HANDS.acts.some((q) => q.s === s && q.name === name)) continue; HANDS.acts.push({ name, A, s, t: 0, dur: A.dur * (k || 1) }); } };
const _hs1 = { pos: V3n(), q: Qn(), cur: null, splay: 0 }, _grip = V3n(), _gax = V3n();
function handsUpdate(dt) {
  if (!HANDS.ready) return; const N = CABIN.nodes, P = player; if (!N.Stick) return; N.Stick.updateMatrix(); N.Throttle.updateMatrix(); HANDS.hit *= Math.exp(-dt * 5);
  for (const s of ['R', 'L']) {
    const S = HANDS.side[s], nd = s === 'R' ? N.Stick : N.Throttle; _grip.set(s === 'R' ? -.013 : .009, s === 'R' ? .149 : .125, s === 'R' ? -.016 : .009).applyMatrix4(nd.matrix); _gax.set(s === 'R' ? -.087 : .07, .99, s === 'R' ? -.104 : .07).normalize().transformDirection(nd.matrix);
    const T_ = gripPose(s, _grip, _gax, s === 'R' ? .30 : .34, .16, _hs1); let cur = s === 'R' ? CURL.trig : CURL.grip, spl = 0; const want = new Array(16);
    if (s === 'R') { const a = CTRL.tr; for (let i = 0; i < 16; i++) want[i] = lerp(CURL.trig[i], CURL.fire[i], a); } else for (let i = 0; i < 16; i++) want[i] = cur[i];
    let pos = _hs1.pos.clone(), q = _hs1.q.clone();
    for (let i = HANDS.acts.length - 1; i >= 0; i--) {
      const A = HANDS.acts[i]; if (A.s !== s) continue; A.t += dt; const t = A.t / A.dur; if (t >= 1) { HANDS.acts.splice(i, 1); continue; }
      _hs1.pos.copy(pos); _hs1.q.copy(q); _hs1.cur = null; _hs1.splay = 0; A.A.pose(_hs1, t, s); const w = A.A.w(t); pos.lerp(_hs1.pos, w); q.slerp(_hs1.q, w); if (_hs1.cur) for (let j = 0; j < 16; j++) want[j] = lerp(want[j], _hs1.cur[j], w); spl = lerp(spl, _hs1.splay, w);
    }
    if (HANDS.hit > .01) { const n = HANDS.hit * POV.shakeK; pos.x += povNoise(POV.t * 47, s === 'R' ? 3 : 8) * .006 * n; pos.y += povNoise(POV.t * 53, s === 'R' ? 5 : 9) * .007 * n; }
    if (DYING.on && dt > 0) { const d = pos.distanceTo(S.pos), m = 3.6 * dt; if (d > m) { const k = m / d; pos.lerpVectors(S.pos, pos, k); q.slerpQuaternions(S.q, q, Math.max(k, .25)); } }   // 動作銜接時手不會瞬移
    S.pos.copy(pos); S.q.copy(q); S.splay = spl; const a = 1 - Math.exp(-dt * 28); for (let i = 0; i < 16; i++) S.cur[i] += (want[i] - S.cur[i]) * a; solveArm(s, S);
  }
}
