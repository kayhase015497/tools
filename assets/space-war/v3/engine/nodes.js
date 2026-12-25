/* nodes.js — v2 的材質工廠（TSL 節點材質）
 *
 * v1 的每個 `ShaderMaterial`（GLSL）在這裡都有對應的 TSL 版本，介面保持相容：
 *   · 每個材質有 `mat.uniforms`，內容是 uniform 節點（`.value` 可直接讀寫，和 v1 相同）
 *   · 實例化資料沿用 v1 的屬性名稱（aA / aB / aP / aVel / aT / aS / aPos / aD / aC …）
 * 這樣 v1 的模擬與特效程式幾乎不用改，只要把「建立材質」那幾行換成這裡的工廠。
 */
import * as W from 'three/webgpu';
import {
  Fn, float, vec2, vec3, vec4, uniform, attribute, varying, positionLocal, positionGeometry, positionView, normalView, cameraPosition, cameraViewMatrix, cameraProjectionMatrix,
  modelViewMatrix, uv, mix, smoothstep, exp, pow, length, normalize, cross, dot, clamp, max, min, abs, select, sin, cos, acos, asin, atan, fract, floor, mod,
  Discard, If, texture, materialColor, materialEmissive, cubeTexture, oneMinus, fwidth, step, viewportSize
} from 'three/tsl';
import { hash3, fbm3, fbm2, vn2, pointSpriteClip } from './tsl-lib.js';
import { detailTexture } from './cabin-mat.js';

const ADD = W.AdditiveBlending;
function fxMaterial(o) {
  const m = new W.MeshBasicNodeMaterial(Object.assign({ transparent: true, depthWrite: false, blending: ADD, side: W.DoubleSide, fog: false }, o || {}));
  m.toneMapped = false; return m;
}
/** 實例化的公告板幾何：平面 + 一組實例屬性 */
export function quadGeometry(count, attrs) {
  const g = new W.InstancedBufferGeometry(), p = new W.PlaneGeometry(1, 1);
  g.index = p.index; g.setAttribute('position', p.attributes.position); g.setAttribute('uv', p.attributes.uv);
  for (const k in attrs) g.setAttribute(k, attrs[k]);
  g.instanceCount = count; return g;
}

/* ───────── 光束（對應 v1 的 BEAM_VS / BEAM_FS） ───────── */
export function beamMaterial() {
  const aA = attribute('aA', 'vec3'), aB = attribute('aB', 'vec3'), aColor = attribute('aColor', 'vec3'), aP = attribute('aP', 'vec4');
  const uTime = uniform(0);
  const age = uTime.sub(aP.x), u = clamp(age.div(aP.y), 0.0, 1.0);
  const dirRaw = aB.sub(aA), L = length(dirRaw), dir = dirRaw.div(max(L, 1e-4));
  const trav = aP.w.greaterThan(0.0), head = u.mul(L.add(aP.w)), tail = head.sub(aP.w);
  const s = select(trav, aA.add(dir.mul(clamp(tail, 0.0, L))), aA), e = select(trav, aA.add(dir.mul(clamp(head, 0.0, L))), aB);
  const alpha = mix(oneMinus(u).mul(oneMinus(u)), float(1.0), step(1e-6, aP.w));   // 同 particleMaterial：不可把 age 只算在 select 的一個分支裡
  const mid = s.add(e).mul(0.5), toCam = cameraPosition.sub(mid), w = max(aP.z, length(toCam).mul(0.0022));
  const side = normalize(cross(dir, toCam).add(1e-5)).mul(w), v = positionLocal.y.add(0.5);
  const p = mix(s, e, v).add(side.mul(positionLocal.x.mul(2.0)));
  const clip = cameraProjectionMatrix.mul(cameraViewMatrix.mul(vec4(p, 1.0)));
  const m = fxMaterial();
  m.vertexNode = select(age.lessThan(0.0).or(age.greaterThan(aP.y)), vec4(2.0, 2.0, 2.0, 1.0), clip);
  const vU = varying(positionLocal.x.add(0.5), 'vBU'), vV = varying(v, 'vBV'), vCol = varying(aColor, 'vBC'), vA = varying(alpha, 'vBA');
  m.colorNode = Fn(() => {
    const a = abs(vU.sub(0.5)).mul(2.0), core = exp(a.mul(a).mul(-7.0)), glow = exp(a.mul(a).mul(-1.6)).mul(0.55);
    const along = smoothstep(0.0, 0.12, vV).mul(smoothstep(1.0, 0.88, vV));
    const c = mix(vCol, vec3(1.0), core.mul(0.3)).mul(core.mul(1.25).add(glow.mul(0.9))).mul(along).mul(vA);
    return vec4(c, 1.0);
  })();
  m.uniforms = { uTime }; return m;
}

/* ───────── GPU 粒子（對應 v1 的 PART_VS / PART_FS；實例化方形精靈，因為 WebGPU 的點只有 1 像素） ───────── */
export function particleMaterial(nz) {
  const aPos = attribute('aPos', 'vec3'), aVel = attribute('aVel', 'vec3'), aColor = attribute('aColor', 'vec4'), aT = attribute('aT', 'vec4'), aS = attribute('aS', 'vec2');
  const uTime = uniform(0), scale = uniform(500);
  const age = uTime.sub(aT.x), k = oneMinus(age.div(aT.y)), dr = aT.z;
  const travel = select(dr.greaterThan(0.001), oneMinus(exp(dr.negate().mul(age))).div(max(dr, 1e-4)), age);
  const pw = aPos.add(aVel.mul(travel)), size = select(aT.w.greaterThan(0.0), aS.x.mul(float(0.25).add(aT.w.mul(oneMinus(k)))), aS.x.mul(float(0.4).add(k.mul(0.6))));
  const mv = modelViewMatrix.mul(vec4(pw, 1.0)), px = clamp(size.mul(scale).div(max(nz || 1.0, mv.z.negate())), 0.0, 420.0);
  const m = fxMaterial();
  m.vertexNode = select(age.lessThan(0.0).or(age.greaterThan(aT.y)), vec4(2.0, 2.0, 2.0, 1.0), pointSpriteClip(mv.xyz, px, positionLocal.xy));
  const vC = varying(vec4(aColor.rgb, k.mul(mix(k, float(1.0), step(1.5, aS.y)))), 'vPC')   /* 不可用 select：age 會只在其中一個分支裡計算，其餘粒子的年齡恆為 0（build 43～55 的錯誤：火花不動也不熄） */, vT = varying(aS.y, 'vPT');
  m.colorNode = Fn(() => {
    const q = uv().sub(0.5), d = length(q);
    const soft = smoothstep(0.5, 0.0, d), a0 = soft.mul(soft).mul(1.4);
    const core = exp(d.mul(d).mul(-90.0)), hh = exp(abs(q.y).mul(-70.0)).mul(exp(abs(q.x).mul(-8.0))), vv = exp(abs(q.x).mul(-70.0)).mul(exp(abs(q.y).mul(-8.0)));
    const a1 = core.mul(1.5).add(hh).add(vv);
    const r = d.mul(2.0), t = r.sub(0.82), a2 = exp(t.mul(t).mul(-2600.0)).mul(0.45).add(pow(clamp(r.div(0.82), 0.0, 1.0), 9.0).mul(step(r, 0.82)).mul(0.13)).mul(smoothstep(1.0, 0.9, r));   // v3 build 43：細薄的震波殼
    const a = select(vT.lessThan(0.5), a0, select(vT.lessThan(1.5), a1, a2));
    return vec4(vC.rgb.mul(vC.a).mul(a), 1.0);
  })();
  m.uniforms = { uTime, scale }; return m;
}

/* ───────── 體積火球／煙霧（對應 v1 的 VOL_VS / FIRE_FS / SMOKE_FS） ───────── */
/* v2 原版體積火球／煙霧（艦艇爆炸、飛彈火光／煙霧／體積雲都用這個） */
export function puffMaterial(kind) {
  const aPos = attribute('aPos', 'vec3'), aVel = attribute('aVel', 'vec3'), aC = attribute('aC', 'vec3'), aT = attribute('aT', 'vec4'), aS = attribute('aS', 'vec2'), aSeed = attribute('aSeed', 'float');
  const uTime = uniform(0);
  const age = uTime.sub(aT.x), a = clamp(age.div(aT.y), 0.0, 1.0), dr = aT.z;
  const travel = select(dr.greaterThan(0.001), oneMinus(exp(dr.negate().mul(age))).div(max(dr, 1e-4)), age);
  const e = oneMinus(pow(oneMinus(a), 2.2)), size = aS.x.add(aS.y.sub(aS.x).mul(e));
  const dead = age.lessThan(0.0).or(age.greaterThan(aT.y));
  const clipPos = Fn(() => {
    const mv = cameraViewMatrix.mul(vec4(aPos.add(aVel.mul(travel)), 1.0)).toVar(), s = min(size, float(2.2).mul(max(1.0, mv.z.negate())).div(cameraProjectionMatrix.element(1).y));
    mv.xy.addAssign(positionLocal.xy.mul(s).mul(2.0));
    return cameraProjectionMatrix.mul(vec4(mv.xyz, 1.0));
  })();
  const isFire = kind === 'fire';
  const m = fxMaterial({ blending: isFire ? ADD : W.NormalBlending });
  m.vertexNode = select(dead, vec4(2.0, 2.0, 2.0, 1.0), clipPos);
  const vUv = varying(positionLocal.xy.mul(2.0), 'vVU'), vD = varying(vec4(a, size, aSeed, aT.w), 'vVD'), vC = varying(aC, 'vVC');
  m.colorNode = isFire ? Fn(() => {
    const r = length(vUv); If(r.greaterThan(1.0), () => { Discard(); });
    const age = vD.x, q = vUv.mul(1.5).add(vec2(vD.z.mul(13.1), vD.z.mul(7.7)));
    const n = fbm2(q.add(vec2(0.0, age.mul(-1.4)))), n2 = fbm2(q.mul(2.1).sub(age.mul(0.9)).add(4.0)), core = oneMinus(r);
    const dens = smoothstep(0.0, 0.5, n.mul(0.9).add(n2.mul(0.4)).add(core.mul(1.2)).sub(0.5).sub(age.mul(0.6)));
    If(dens.lessThan(0.01), () => { Discard(); });
    const heat = clamp(core.mul(1.15).add(n.mul(0.55)).sub(age.mul(1.15)), 0.0, 1.0);
    const hot = vec3(1.0, 0.9, 0.7).mul(3.3), mid = vC.mul(1.9), cool = vC.mul(vec3(0.55, 0.14, 0.08)).mul(0.8);
    const col = mix(mix(cool, mid, smoothstep(0.1, 0.55, heat)), hot, smoothstep(0.62, 1.0, heat));
    return vec4(col.mul(dens).mul(pow(oneMinus(age), 1.3)).mul(vD.w), 1.0);
  })() : Fn(() => {
    const r = length(vUv); If(r.greaterThan(1.0), () => { Discard(); });
    const age = vD.x, q = vUv.mul(1.3).add(vec2(vD.z.mul(5.3), vD.z.mul(11.9)));
    const n = fbm2(q.sub(age.mul(0.4))), n2 = fbm2(q.mul(2.3).add(3.0));
    const dens = smoothstep(0.05, 0.6, n.mul(0.9).add(n2.mul(0.35)).add(oneMinus(r).mul(0.9)).sub(0.62));
    If(dens.lessThan(0.01), () => { Discard(); });
    const lit = n2.mul(0.8).add(0.6), col = mix(vec3(0.075, 0.07, 0.068).mul(lit), vC.mul(0.42), pow(oneMinus(age), 2.2).mul(oneMinus(r.mul(0.6))));
    return vec4(col, dens.mul(0.78).mul(pow(oneMinus(age), 0.7)).mul(vD.w));
  })();
  m.uniforms = { uTime };
  return m;
}

/* ───────── 引擎光暈 / 星點 / 太空塵（原本是 Points；改成實例化方形精靈） ───────── */
export function puffMaterial3(kind) {
  const aPos = attribute('aPos', 'vec3'), aVel = attribute('aVel', 'vec3'), aC = attribute('aC', 'vec3'), aT = attribute('aT', 'vec4'), aS = attribute('aS', 'vec2'), aSeed = attribute('aSeed', 'float');
  const aX = attribute('aX', 'vec2'), aCen = attribute('aCen', 'vec3');   // aX：火＝(先橘後紫旗標, 純紫旗標)，煙＝(先橘後紫旗標, 火光影響半徑)；aCen：爆炸中心（煙的受光方向）
  const uTime = uniform(0);
  const age = uTime.sub(aT.x), a = clamp(age.div(aT.y), 0.0, 1.0), dr = aT.z;
  const travel = select(dr.greaterThan(0.001), oneMinus(exp(dr.negate().mul(age))).div(max(dr, 1e-4)), age);
  const e = oneMinus(pow(oneMinus(a), 2.2)), size = aS.x.add(aS.y.sub(aS.x).mul(e));
  const dead = age.lessThan(0.0).or(age.greaterThan(aT.y));
  const wpos = aPos.add(aVel.mul(travel));
  const clipPos = Fn(() => {
    const mv = cameraViewMatrix.mul(vec4(wpos, 1.0)).toVar(), s = min(size, float(2.2).mul(max(1.0, mv.z.negate())).div(cameraProjectionMatrix.element(1).y));
    mv.xy.addAssign(positionLocal.xy.mul(s).mul(2.0));
    return cameraProjectionMatrix.mul(vec4(mv.xyz, 1.0));
  })();
  const isFire = kind === 'fire';
  const m = fxMaterial({ blending: isFire ? ADD : W.NormalBlending });
  m.vertexNode = select(dead, vec4(2.0, 2.0, 2.0, 1.0), clipPos);
  const vUv = varying(positionLocal.xy.mul(2.0), 'vVU'), vD = varying(vec4(a, size, aSeed, aT.w), 'vVD'), vC = varying(aC, 'vVC'), vX = varying(aX, 'vVX');
  const toC = aCen.sub(wpos), dC = length(toC), ldW = toC.div(max(dC, 0.001));
  const vL = varying(cameraViewMatrix.mul(vec4(ldW, 0.0)).xy, 'vVL'), vK = varying(exp(dC.negate().div(max(aX.y, 1.0))), 'vVK');
  m.colorNode = isFire ? Fn(() => {
    /* 火團：移植自 Godot 的 fireball.gdshader（花椰菜泡泡、黃白過曝中心、先橘後紫） */
    const r = length(vUv); If(r.greaterThan(1.0), () => { Discard(); });
    const age = vD.x, q = vUv.mul(1.6).add(vec2(vD.z, vD.z.mul(0.37)));
    const n = fbm2(q.add(vec2(0.0, age.mul(-1.6)))), n2 = fbm2(q.mul(2.3).sub(age.mul(1.1)).add(4.0)), core = oneMinus(r);
    const bubbles = smoothstep(0.35, 0.75, n.mul(0.85).add(n2.mul(0.45)));
    const dens = smoothstep(0.0, 0.45, bubbles.mul(0.9).add(core.mul(1.25)).sub(0.55).sub(age.mul(0.75)));
    If(dens.lessThan(0.01), () => { Discard(); });
    const heat = clamp(core.mul(1.2).add(n.mul(0.6)).sub(age.mul(1.25)), 0.0, 1.0);
    const sh = vX.x.mul(smoothstep(0.12, 0.5, age)), purple = max(vX.y, sh);
    const mid = mix(vC, vec3(0.62, 0.22, 1.0), sh);
    const cool = mid.mul(mix(vec3(0.55, 0.24, 0.5), vec3(0.35, 0.18, 0.45), purple)), hot = mix(vec3(2.2, 2.0, 1.55), vec3(2.0, 1.55, 2.4), purple);
    const col = mix(mix(cool, mid, smoothstep(0.1, 0.55, heat)), hot, smoothstep(0.62, 1.0, heat));
    const fade = pow(clamp(oneMinus(age), 0.0, 1.0), 1.4);
    return vec4(col.mul(dens).mul(fade).mul(1.05).mul(vD.w), 1.0);
  })() : Fn(() => {
    /* 濃煙：移植自 Godot 的 smoke.gdshader（近黑的花椰菜雲：高度場假法線、暗心亮邊、火光只染朝向爆炸中心的一側） */
    const r = length(vUv); If(r.greaterThan(1.0), () => { Discard(); });
    const age = vD.x, q = vUv.mul(1.5).add(vec2(vD.z, vD.z.mul(0.61))).add(vec2(0.0, age.mul(-0.4)));
    const base = oneMinus(r).mul(0.6), hgt = (qq) => smoothstep(0.18, 0.7, fbm2(qq).mul(1.15).add(base)), ee = 0.08;   // 純 JS 展開（不用巢狀 Fn）：WGSL 的子函式不能抓外層片段變數
    const h = hgt(q), hx = hgt(q.add(vec2(ee, 0.0))), hy = hgt(q.add(vec2(0.0, ee)));   // 前向差分：3 次取樣（原本 5 次）
    const gx = hx.sub(h).div(ee), gy = hy.sub(h).div(ee);
    const nrm = normalize(vec3(gx.negate().mul(0.9), gy.negate().mul(0.9), 1.0));
    const r2 = r.add(fbm2(q.mul(1.9).add(5.0)).sub(0.5).mul(0.7));
    const edge = smoothstep(1.0, 0.45, r2);
    const al = clamp(h.mul(1.6), 0.0, 1.0).mul(edge).mul(smoothstep(0.0, 0.05, age)).mul(oneMinus(smoothstep(0.3, 0.95, age))).mul(0.9);
    If(al.lessThan(0.015), () => { Discard(); });
    const facingFire = clamp(dot(nrm, normalize(vec3(vL, 0.55))), 0.0, 1.0);
    const fireT = pow(clamp(oneMinus(age.mul(2.6)), 0.0, 1.0), 1.6).mul(1.15).add(pow(clamp(oneMinus(age), 0.0, 1.0), 4.0).mul(0.12));
    const fire = pow(facingFire, 1.8).mul(fireT).mul(vK).mul(0.55);
    const facingKey = clamp(dot(nrm, normalize(vec3(-0.45, 0.65, 0.6))), 0.0, 1.0);
    const ao = smoothstep(0.0, 0.9, r).mul(0.65).add(0.35);
    const ember = smoothstep(0.88, 0.96, vn2(q.mul(8.0).add(age.mul(2.0)))).mul(oneMinus(age)).mul(2.0).mul(vK.add(0.4));
    const shk = vX.x.mul(smoothstep(0.1, 0.4, age)), fcol = mix(vC, vec3(0.62, 0.25, 1.0), shk);
    const col = vec3(0.012, 0.011, 0.013).mul(h.mul(1.2).add(0.8)).mul(ao).add(vec3(0.30, 0.33, 0.42).mul(pow(facingKey, 2.2)).mul(0.42).mul(smoothstep(0.0, 0.12, age))).add(fcol.mul(fire)).add(mix(vec3(1.0, 0.32, 0.06), vec3(0.62, 0.25, 1.0), shk).mul(ember));
    return vec4(col, al.mul(vD.w));
  })();
  m.uniforms = { uTime };
  return m;
}

/* v3 build 10：大艦引擎噴焰（面向鏡頭的長條；aA 噴口、aD 方向×長度、aColor、aP=(寬, 相位)） */
export function plumeMaterial() {
  const aA = attribute('aA', 'vec3'), aD = attribute('aD', 'vec3'), aColor = attribute('aColor', 'vec3'), aP = attribute('aP', 'vec2'), uTime = uniform(0);
  const v = positionLocal.y.add(0.5), mid = aA.add(aD.mul(0.4)), toCam = cameraPosition.sub(mid);
  const side = normalize(cross(aD, toCam).add(1e-5)).mul(aP.x).mul(mix(1.0, 0.45, v));
  const p = aA.add(aD.mul(v)).add(side.mul(positionLocal.x.mul(2.0)));
  const m = fxMaterial(); m.vertexNode = cameraProjectionMatrix.mul(cameraViewMatrix.mul(vec4(p, 1.0)));
  const vU = varying(positionLocal.x.mul(2.0), 'vPlU'), vV = varying(v, 'vPlV'), vC = varying(aColor, 'vPlC'), vS = varying(aP.y, 'vPlS');
  m.colorNode = Fn(() => {
    const a = abs(vU), core = exp(a.mul(a).mul(-11.0)), glow = exp(a.mul(a).mul(-3.0));
    const flick = vn2(vec2(vV.mul(9.0).sub(uTime.mul(14.0)).add(vS.mul(17.0)), vU.mul(2.0))).mul(0.55).add(0.72);
    const diamonds = sin(vV.mul(38.0).sub(uTime.mul(3.0))).mul(0.5).add(0.5).pow(3.0).mul(oneMinus(smoothstep(0.1, 0.5, vV)));
    const fall = pow(oneMinus(vV), 1.7).mul(smoothstep(0.0, 0.03, vV));
    const col = vC.mul(glow.mul(0.8).add(core.mul(diamonds.mul(1.4).add(0.6)))).add(vec3(1.0).mul(core).mul(pow(oneMinus(vV), 5.0)).mul(1.6));
    return vec4(col.mul(fall).mul(flick), 1.0);
  })();
  m.uniforms = { uTime }; return m;
}

/* v3 build 16：仙舟無畏艦的城市穹頂——中央幾乎透明、邊緣反光 */
export function glassMaterial() {
  const f = pow(oneMinus(abs(dot(normalize(normalView), normalize(positionView.negate())))), 2.4);
  // 用標準材質：艦體受損／輪廓光會往 emissiveNode 上疊加，Basic 材質沒有 emissive 會讓渲染出錯
  const m = new W.MeshStandardNodeMaterial({ transparent: true, depthWrite: false, roughness: 0.08, metalness: 0.2 });
  m.colorNode = vec4(vec3(0.10, 0.22, 0.30), float(0.05).add(f.mul(0.6)));
  m.emissiveNode = vec3(0.45, 0.85, 1.1).mul(f);
  return m;
}

/* v3 build 18：黑塔空間站艦首導引光束（與 godot/shaders/guide_beam.gdshader 一致） */
export function guideMaterial() {
  const uTime = uniform(0), m = fxMaterial();
  m.colorNode = Fn(() => {
    const u = uv(), a = abs(u.x.sub(0.5)).mul(2.0), core = exp(a.mul(a).mul(-9.0)).add(exp(a.mul(a).mul(-2.0)).mul(0.35));
    const pulse = smoothstep(0.55, 1.0, fract(u.y.mul(3.0).add(uTime.mul(0.7))));
    const fade = smoothstep(0.0, 0.03, u.y).mul(oneMinus(smoothstep(0.7, 1.0, u.y)));
    return vec4(vec3(0.07, 0.60, 1.0).mul(float(0.9).add(pulse.mul(2.0))).add(vec3(pulse.mul(core).mul(0.5))).mul(core).mul(fade), 1.0);
  })();
  m.uniforms = { uTime }; return m;
}

export function glowPointMaterial() {   // 艦隊引擎光暈：屬性 aPos / aSize / aColor
  const aPos = attribute('aPos', 'vec3'), aSize = attribute('aSize', 'float'), aColor = attribute('aColor', 'vec3'), scale = uniform(500);
  const mv = modelViewMatrix.mul(vec4(aPos, 1.0)), px = clamp(aSize.mul(scale).div(max(1.0, mv.z.negate())), 1.0, 160.0);
  const m = fxMaterial(); m.vertexNode = pointSpriteClip(mv.xyz, px, positionLocal.xy);
  const vC = varying(aColor, 'vGC');
  m.colorNode = Fn(() => { const d = length(uv().sub(0.5)), a0 = smoothstep(0.5, 0.0, d), a = a0.mul(a0).mul(1.3).add(exp(d.mul(d).mul(-120.0)).mul(0.8)); return vec4(vC.mul(a), 1.0); })();
  m.uniforms = { scale }; return m;
}
export function starMaterial() {        // 屬性 aPos / aCol / aSize；深度壓到遠平面，只畫在「沒有東西」的地方
  const aPos = attribute('aPos', 'vec3'), aCol = attribute('aCol', 'vec3'), aSize = attribute('aSize', 'float'), uPR = uniform(1), uPlanet = uniform(0);
  const mv = modelViewMatrix.mul(vec4(aPos, 1.0)), clip = pointSpriteClip(mv.xyz, aSize.mul(uPR), positionLocal.xy);
  const m = fxMaterial({ depthTest: true }); const behind = dot(normalize(aPos), vec3(PL_DIR.x, PL_DIR.y, PL_DIR.z)).greaterThan(Math.cos(PL_R)).and(uPlanet.greaterThan(0.5));
  m.vertexNode = select(behind, vec4(2.0, 2.0, 2.0, 1.0), vec4(clip.x, clip.y, clip.w.mul(0.99999), clip.w));   // 行星背後的星星不畫
  const vC = varying(aCol, 'vSC');
  m.colorNode = Fn(() => { const d = length(uv().sub(0.5)), a = smoothstep(0.5, 0.0, d); return vec4(vC.mul(a).mul(a), 1.0); })();
  m.uniforms = { uPR, uPlanet }; return m;
}
export function dustMaterial() {        // 屬性 aPos（0~1 的隨機位置）；uniforms: uCam / uBox / uScale
  const aPos = attribute('aPos', 'vec3'), uCam = uniform(new W.Vector3()), uBox = uniform(700), uScale = uniform(500);
  const p = mod(aPos.mul(uBox).sub(uCam), uBox).sub(uBox.mul(0.5)), mv = cameraViewMatrix.mul(vec4(p.add(uCam), 1.0));
  const vA = varying(smoothstep(uBox.mul(0.5), uBox.mul(0.15), length(p)), 'vDA'), px = clamp(uScale.mul(1.1).div(max(1.0, mv.z.negate())), 1.0, 3.2);
  const m = fxMaterial(); m.vertexNode = pointSpriteClip(mv.xyz, px, positionLocal.xy);
  m.colorNode = Fn(() => { const d = length(uv().sub(0.5)); return vec4(vec3(0.75, 0.85, 1.0).mul(smoothstep(0.5, 0.1, d)).mul(vA).mul(0.8), 1.0); })();
  m.uniforms = { uCam, uBox, uScale }; return m;
}

/* ───────── 天空：烘焙成立方體貼圖（只算一次），遊戲中每幀只做一次取樣 ───────── */
// v3：深空天空——扭曲星雲、塵埃暗帶、銀河星團（只在啟動時烘焙一次）。戰場附近沒有星球（使用者指定）
const PL_DIR = new W.Vector3(-0.66, -0.2, -0.72).normalize(), PL_R = 0.27;
const PL_AXIS = new W.Vector3(0.28, 0.93, 0.2).normalize(), SUN = new W.Vector3(0.55, 0.7, 0.4).normalize();
const makeSkyColor = (planet) => Fn(([d]) => {
  const col = mix(vec3(0.006, 0.009, 0.024), vec3(0.020, 0.012, 0.046), d.y.mul(0.5).add(0.5)).toVar();
  const warp = vec3(fbm3(d.mul(2.3)), fbm3(d.mul(2.3).add(5.2)), fbm3(d.mul(2.3).add(9.7))).sub(0.5);
  const q = d.mul(1.6).add(warp.mul(1.5));
  const n1 = fbm3(q), n2 = fbm3(q.mul(2.4).add(7.3)), n3 = fbm3(q.mul(5.5).add(1.9));
  const cloud = smoothstep(0.42, 0.82, n1).mul(smoothstep(0.25, 0.85, n2));
  const fil = pow(oneMinus(abs(n3.mul(2.0).sub(1.0))), 5.0).mul(smoothstep(0.38, 0.7, n1));
  const nc = mix(vec3(0.36, 0.08, 0.52), vec3(0.85, 0.14, 0.30), smoothstep(0.35, 0.75, fbm3(d.mul(1.4).add(3.0)))).toVar();
  nc.assign(mix(nc, vec3(0.05, 0.34, 0.80), smoothstep(0.5, 0.78, fbm3(d.mul(1.1).add(11.0)))));
  col.addAssign(nc.mul(cloud).mul(0.72));
  col.addAssign(mix(nc, vec3(1.0, 0.72, 0.55), 0.55).mul(fil).mul(0.42));
  const dustLane = smoothstep(0.5, 0.72, fbm3(q.mul(3.3).add(21.0)));
  col.mulAssign(oneMinus(dustLane.mul(0.6)));
  const bt = dot(d, normalize(vec3(0.3, 0.8, 0.5))).mul(4.2), band = exp(bt.mul(bt).negate());
  const grain = vn2(d.xz.mul(310.0).add(d.y.mul(137.0))), clus = smoothstep(0.5, 0.8, fbm3(d.mul(7.0).add(2.0)));
  col.addAssign(vec3(0.55, 0.48, 0.72).mul(band).mul(float(0.07).add(clus.mul(0.22))).mul(oneMinus(dustLane.mul(0.7))));
  col.addAssign(vec3(0.9, 0.92, 1.0).mul(smoothstep(0.87, 0.99, grain)).mul(band.mul(0.22)));
  if (planet) {   // 會戰模式：帶環氣態行星＋更濃的星雲（劇情／自由模式的戰場附近沒有星球）
  col.addAssign(nc.mul(smoothstep(0.3, 0.75, n1)).mul(0.16));
  // 行星
  const pd = vec3(PL_DIR.x, PL_DIR.y, PL_DIR.z), ax = vec3(PL_AXIS.x, PL_AXIS.y, PL_AXIS.z), sun = vec3(SUN.x, SUN.y, SUN.z);
  const sr = float(Math.sin(PL_R)), cosA = dot(d, pd), off = d.sub(pd.mul(cosA)), rr = length(off).div(sr), front = step(0.0, cosA);
  const z = max(oneMinus(rr.mul(rr)), 0.0).sqrt(), n = normalize(off.div(sr).sub(pd.mul(z)));
  const lit = smoothstep(-0.12, 0.75, dot(n, sun));
  const lat = dot(n, ax), swirl = fbm3(n.mul(3.2)), bands = fbm3(vec3(lat.mul(9.0).add(swirl.mul(1.6)), swirl.mul(0.6), lat.mul(3.0)));
  const storm = smoothstep(0.55, 0.8, fbm3(n.mul(8.0).add(swirl.mul(3.0))));
  const surf = mix(mix(vec3(0.07, 0.09, 0.22), vec3(0.30, 0.22, 0.46), smoothstep(0.35, 0.55, bands)), vec3(0.66, 0.55, 0.62), smoothstep(0.55, 0.72, bands)).add(storm.mul(0.09));
  const body = surf.mul(lit.mul(0.82).add(0.025)).add(vec3(0.18, 0.42, 0.95).mul(pow(clamp(rr, 0.0, 1.0), 6.0)).mul(lit.add(0.12)).mul(0.75));
  const disk = smoothstep(1.006, 0.994, rr).mul(front);
  col.assign(mix(col, body, disk));
  col.addAssign(vec3(0.20, 0.45, 1.0).mul(exp(max(rr.sub(1.0), 0.0).mul(-22.0))).mul(smoothstep(0.99, 1.01, rr)).mul(front).mul(smoothstep(-0.3, 0.6, dot(normalize(off), sun))).mul(0.6));
  // 行星環
  const denom = dot(d, ax), t = dot(pd, ax).div(select(abs(denom).lessThan(1e-4), float(1e-4), denom)), hit = d.mul(t).sub(pd), hr = length(hit).div(sr);
  const ringMask = smoothstep(1.35, 1.45, hr).mul(smoothstep(2.35, 2.15, hr)).mul(step(0.0, t));
  const nearSide = oneMinus(disk).add(disk.mul(step(t, cosA.sub(z.mul(sr))))).min(1.0);
  const rings = fbm2(vec2(hr.mul(14.0), 0.5)).mul(0.9).add(vn2(vec2(hr.mul(60.0), 1.5)).mul(0.35));
  const shadow = oneMinus(smoothstep(0.0, 0.25, dot(hit, sun).negate()).mul(smoothstep(1.15, 0.85, length(hit.sub(sun.mul(dot(hit, sun)))).div(sr))).mul(0.85));
  col.assign(mix(col, vec3(0.62, 0.54, 0.60).mul(rings).mul(shadow), ringMask.mul(nearSide).mul(clamp(rings, 0.0, 1.0)).mul(0.85)));
  }
  return pow(col, vec3(2.2)).mul(1.25);   // 線性管線：顯示色 → 線性
});
export const PLANET = { dir: PL_DIR, radius: PL_R };
export function bakeSkyCube(renderer, size, planet) {
  const m = new W.MeshBasicNodeMaterial({ side: W.BackSide, fog: false }); m.toneMapped = false; m.colorNode = makeSkyColor(!!planet)(normalize(positionLocal));
  const s = new W.Scene(); s.add(new W.Mesh(new W.SphereGeometry(10, 48, 32), m));
  const rt = new W.CubeRenderTarget(size, { type: W.HalfFloatType }), cc = new W.CubeCamera(0.1, 100, rt);
  const prev = [renderer.getRenderTarget(), renderer.autoClear]; cc.update(renderer, s); renderer.setRenderTarget(prev[0]);
  return rt.texture;
}
export function skyMaterial(cubeTex) {
  const uDoom = uniform(0), uTime = uniform(0), c = cubeTexture(cubeTex, normalize(positionLocal));
  const m = new W.MeshBasicNodeMaterial({ side: W.BackSide, depthWrite: false, fog: false }); m.toneMapped = false;
  m.colorNode = vec4(mix(c.rgb, c.rgb.mul(vec3(1.7, 0.45, 0.55)).add(vec3(0.07, 0.0, 0.02)), uDoom), 1.0);
  m.uniforms = { uDoom, uTime }; m.userData.cube = c; return m;
}

/* ───────── 護盾泡泡（六角格 + 命中漣漪） ───────── */
const hexd = Fn(([p_]) => { const p = abs(p_); return max(dot(p, normalize(vec2(1.0, 1.7320508))), p.x); });
const hexLine = Fn(([uv_]) => {
  const r = vec2(1.0, 1.7320508), h = r.mul(0.5), a = mod(uv_, r).sub(h), b = mod(uv_.sub(h), r).sub(h);
  const gv = select(dot(a, a).lessThan(dot(b, b)), a, b);
  return oneMinus(smoothstep(0.0, 0.085, float(0.5).sub(hexd(gv))));
});
export function shieldMaterial() {
  const uCol = uniform(new W.Vector3(0.3, 0.6, 1)), uTime = uniform(0), uFade = uniform(0), uBreak = uniform(0);
  const uH0 = uniform(new W.Vector4(0, 0, 1, -1)), uH1 = uniform(new W.Vector4(0, 0, 1, -1)), uH2 = uniform(new W.Vector4(0, 0, 1, -1));
  const vObj = varying(positionLocal, 'vShO'), vN = varying(normalView, 'vShN'), vV = varying(positionView.negate(), 'vShV');
  const ripple = Fn(([n, hh]) => {
    const age = uTime.sub(hh.w), d = acos(clamp(dot(n, hh.xyz), -1.0, 1.0));
    const ring = exp(pow(d.sub(age.mul(2.2)).mul(5.5), 2.0).negate()).mul(oneMinus(age.div(1.2))), flash = exp(d.mul(d).mul(-9.0)).mul(max(0.0, oneMinus(age.div(0.45))));
    return select(hh.w.lessThan(0.0).or(age.lessThan(0.0)).or(age.greaterThan(1.2)), float(0.0), ring.mul(1.6).add(flash.mul(2.2)));
  });
  const m = fxMaterial();
  m.colorNode = Fn(() => {
    const n = normalize(vObj), fres = pow(oneMinus(abs(dot(normalize(vN), normalize(vV)))), 2.2);
    const uvh = vec2(atan(n.z, n.x).div(6.2832).mul(46.0), asin(clamp(n.y, -1.0, 1.0)).div(3.1416).mul(23.0)), hx = hexLine(uvh);
    const rp = ripple(n, uH0).add(ripple(n, uH1)).add(ripple(n, uH2));
    const e = fres.mul(0.55).add(hx.mul(float(0.12).add(rp.mul(1.6)))).add(rp.mul(0.5)).add(uBreak.mul(float(0.6).add(fres.mul(1.5))));
    const col = uCol.mul(e).mul(uFade);
    return vec4(mix(col, vec3(1.0).mul(e).mul(uFade), clamp(uBreak, 0.0, 1.0).mul(0.5)), 1.0);
  })();
  m.uniforms = { uCol, uTime, uFade, uBreak, uH0, uH1, uH2 }; return m;
}

/* ───────── 莫比烏斯環（光帶本體 / 外圈光暈） ───────── */
export function mobiusMaterial(halo) {
  const uTime = uniform(0), vUv = varying(uv(), 'vMU'), vD = varying(length(positionView), 'vMD');
  const m = fxMaterial();
  m.colorNode = Fn(() => {
    const a = abs(vUv.y), u = vUv.x;
    const flow = pow(sin(u.mul(6.2832 * 7.0).sub(uTime.mul(0.7))).mul(0.5).add(0.5), 6.0), flow2 = pow(sin(u.mul(6.2832 * 3.0).add(uTime.mul(0.35))).mul(0.5).add(0.5), 4.0);
    const fade = smoothstep(300.0, 2200.0, vD);
    if (halo) return vec4(vec3(0.45, 0.3, 1.0).mul(float(0.7).add(flow2.mul(0.5))).mul(exp(a.mul(a).mul(-2.2))).mul(0.11).mul(fade), 1.0);
    const edge = smoothstep(0.9, 0.99, a).add(smoothstep(0.6, 0.9, a).mul(0.25)), core = exp(a.mul(a).mul(-40.0));
    const col = mix(vec3(0.22, 0.2, 0.9), vec3(0.55, 0.3, 0.95), a).mul(float(0.3).add(flow2.mul(0.35))).add(vec3(0.9, 1.25, 2.3).mul(edge).mul(float(0.8).add(flow.mul(0.7)))).add(vec3(0.4, 0.3, 0.7).mul(core).mul(0.35));
    return vec4(col.mul(fade), 1.0);
  })();
  m.uniforms = { uTime }; return m;
}

/* ───────── 菲涅爾球殼（末日衝擊波 / 螺絲咕姆爆炸殼） ───────── */
export function fresnelShellMaterial(kind) {
  const uA = uniform(1), vN = varying(normalView, 'vFN'), vV = varying(positionView.negate(), 'vFV');
  const m = fxMaterial();
  m.colorNode = Fn(() => {
    const f = pow(oneMinus(abs(dot(normalize(vN), normalize(vV)))), kind === 'wave' ? 2.2 : 2.0);
    if (kind === 'wave') return vec4(mix(vec3(4.0, 0.7, 1.0), vec3(8.0, 7.0, 7.0), f).mul(float(0.05).add(f.mul(1.1))).mul(uA), 1.0);
    return vec4(vec3(5.0, 3.6, 1.0).mul(float(0.06).add(f)).mul(uA), 1.0);
  })();
  m.uniforms = { uA }; return m;
}

/* ───────── 標準材質的擴充（面板接縫 / 艦體損傷 / 鐵墓輪廓光） ───────── */
const _conv = new Map();
export function toNode(renderer, m) {   // 把 GLB 載入的標準材質轉成節點材質（同一個只轉一次）
  if (_conv.has(m)) return _conv.get(m);
  const nm = m.isNodeMaterial ? m : renderer.library.fromMaterial(m);
  _conv.set(m, nm); return nm;
}
export function panelize(nm, panelK) {
  if (!panelK) return nm;
  const pq = positionLocal.mul(panelK), pd = vec3(0.5).sub(abs(fract(pq).sub(0.5))), pw = fwidth(pq);
  const pm = oneMinus(smoothstep(vec3(0.0), vec3(0.03).add(pw.mul(1.5)), pd));
  const pl = max(pm.x, max(pm.y, pm.z)).mul(oneMinus(smoothstep(0.25, 0.55, max(pw.x, max(pw.y, pw.z)))));
  const ph = hash3(floor(pq.add(0.001))), shade = float(0.86).add(ph.mul(0.28)).mul(oneMinus(pl.mul(0.5)));
  nm.colorNode = (nm.colorNode || materialColor).mul(vec4(shade, shade, shade, 1.0));
  return nm;
}
export function rimize(nm) {   // v3 build 9：艦艇輪廓光（上緣冷藍、下緣緋紅，呼應星雲與鐵墓），讓艦影從背景跳出來
  if (!nm.isNodeMaterial || nm.userData.rim) return nm; nm.userData.rim = true;
  const nv = normalize(normalView), f = pow(oneMinus(clamp(dot(nv, normalize(positionView.negate())), 0.0, 1.0)), 3.2);
  const tint = mix(vec3(0.55, 0.08, 0.16), vec3(0.16, 0.42, 0.85), smoothstep(-0.5, 0.6, nv.y));
  nm.emissiveNode = (nm.emissiveNode || materialEmissive).add(tint.mul(f).mul(0.55));
  return nm;
}
const dmgTime = uniform(0);
export const damageTime = dmgTime;
export function damageize(nm) {   // v3 build 44：每個實例的 aDmg。0～1＝受損程度（焦痕→熔融裂縫→大片燃燒），1～2＝瀕死（燈光閃滅、內部透光）
  const dmg = attribute('aDmg', 'float'), vDmg = varying(dmg, 'vDmg'), t = detailTexture(), pl = positionGeometry;
  const st = Fn(() => {   // 回傳 (變暗, 裂縫光, 燈光倍率, 內部透光)；未受損直接跳過取樣
    const o = vec4(1.0, 0.0, 1.0, 0.0).toVar();
    If(vDmg.greaterThan(0.02), () => {
      const s1 = texture(t, pl.xz.mul(0.030).add(pl.y.mul(0.021))).level(0), s2 = texture(t, pl.zy.mul(0.017).add(pl.x.mul(0.023))).level(0), k = min(vDmg, 1.0), n = s1.w.mul(0.55).add(s2.z.mul(0.45));
      const scorch = smoothstep(oneMinus(k).mul(0.62).add(0.18), oneMinus(k).mul(0.62).add(0.36), n), ridge = oneMinus(abs(s2.w.mul(2.0).sub(1.0))), crack = smoothstep(0.93, 1.0, ridge.add(s1.x.mul(0.05))).mul(smoothstep(0.30, 0.75, k)), core = smoothstep(oneMinus(k).mul(0.55).add(0.52), oneMinus(k).mul(0.55).add(0.70), n.add(s1.y.mul(0.05))).mul(smoothstep(0.45, 0.9, k));
      const die = max(vDmg.sub(1.0), 0.0), fl = step(0.45, fract(sin(floor(dmgTime.mul(17.0)).add(floor(pl.z.mul(0.35)).mul(3.1))).mul(43758.5)));
      o.assign(vec4(oneMinus(scorch.mul(0.86)), crack.mul(1.1).add(core.mul(0.6).mul(sin(dmgTime.mul(6.0).add(pl.z.mul(0.9)).add(n.mul(20.0))).mul(0.3).add(0.7))), mix(float(1.0), fl.mul(oneMinus(die.mul(0.85))), step(0.001, die)), die.mul(smoothstep(0.42, 0.75, s2.z)).mul(sin(dmgTime.mul(23.0).add(pl.z.mul(0.5))).mul(0.4).add(0.6))));
    });
    return o;
  })();
  nm.colorNode = (nm.colorNode || materialColor).mul(vec4(vec3(st.x), 1.0));
  nm.emissiveNode = (nm.emissiveNode || materialEmissive).mul(st.z).add(vec3(2.1, 0.46, 0.07).mul(st.y)).add(vec3(3.0, 1.1, 0.3).mul(st.w));
  return nm;
}
export function tombize(nm, albedoK) {   // 鐵墓：本體壓暗，只留一圈紅色菲涅爾輪廓光
  const rim = pow(oneMinus(clamp(dot(normalize(normalView), normalize(positionView.negate())), 0.0, 1.0)), 3.4);
  nm.colorNode = (nm.colorNode || materialColor).mul(vec4(albedoK, albedoK, albedoK, 1.0));
  nm.emissiveNode = (nm.emissiveNode || vec3(0)).add(vec3(3.0, 0.12, 0.24).mul(rim).mul(0.85));
  return nm;
}

/* v3 build 58：鐵墓精雕版材質。骨面有縱向裂紋與凹蝕、遮蔽來自頂點色；邊緣紅色逆光；往下半身漸漸沒入紅霧；掌心與胸腔的紫光隨心跳起伏 */
const TOMBC = { armor: [.040, .026, .036, .15, .60], bone: [.115, .080, .096, .05, .62], dark: [.004, .002, .004, 0, .9], thorn: [.085, .036, .040, .1, .6], glow: [.05, .03, .16, 0, .35], core: [.6, .5, .8, 0, .3], hand: [.10, .06, .20, 0, .4] };
const TOMBE = { glow: [.42, .20, 1.45], core: [3.4, 2.2, 3.4], hand: [.62, .22, 1.10] };
export function tombMaterial(name) {
  const q = TOMBC[name] || TOMBC.bone, e = TOMBE[name], m = new W.MeshStandardNodeMaterial(); m.name = name; const p = positionGeometry, t = detailTexture(), ao = attribute('color', 'vec4').x;
  const d = texture(t, vec2(p.x.add(p.z).mul(0.055), p.y.mul(0.018))), f = texture(t, vec2(p.x.sub(p.z).mul(0.21), p.y.mul(0.13))), crack = smoothstep(0.80, 0.97, oneMinus(abs(d.w.mul(2.0).sub(1.0)))), pit = smoothstep(0.55, 0.75, f.z);
  const occ = ao.mul(ao).mul(0.85).add(0.15); m.colorNode = vec3(q[0], q[1], q[2]).mul(float(0.72).add(d.z.mul(0.5))).mul(oneMinus(crack.mul(e ? 0 : 0.55))).mul(oneMinus(pit.mul(e ? 0 : 0.28))).mul(occ); m.metalness = q[3]; m.roughnessNode = clamp(float(q[4]).add(d.x.sub(0.5).mul(0.25)), 0.2, 1.0);
  const nv = clamp(dot(normalize(normalView), normalize(positionView.negate())), 0.0, 1.0), rim = pow(oneMinus(nv), 2.8), mist = smoothstep(30.0, -115.0, p.y), beat = pow(sin(dmgTime.mul(1.15)).mul(0.5).add(0.5), 3.0).mul(0.45).add(0.72);
  let em = vec3(2.6, 0.13, 0.24).mul(rim).mul(0.80).mul(occ).add(vec3(0.105, 0.012, 0.030).mul(mist)); if (e) em = em.mul(0.35).add(vec3(e[0], e[1], e[2]).mul(beat).mul(float(0.55).add(d.x.mul(0.35)).add(rim.mul(0.8))).mul(occ.mul(0.6).add(0.4)));
  m.emissiveNode = em; m.envMapIntensity = 0.22; if (window.SW2.envTex) m.envMap = window.SW2.envTex; return m;
}

/* ───────── v3：艦艇斷面熔融材質（對應 Godot 的 ship_break.gdshader 熔融部分）：近黑底＋餘燼熱點自發光，uBurn 由 1 降到 0 ───────── */
export function breakMaterial(ember) {
  const uBurn = uniform(1.0);
  const m = new W.MeshStandardNodeMaterial({ color: 0x120f0e, roughness: 0.95, metalness: 0.25, side: W.DoubleSide });
  const n = fbm3(positionLocal.mul(0.9).add(vec3(3.1, 1.7, 5.3))), n2 = fbm3(positionLocal.mul(2.6).add(vec3(8.0, 8.0, 8.0)));
  const hot = smoothstep(0.42, 0.78, n.mul(0.7).add(n2.mul(0.4)));
  const flick = float(0.88).add(sin(damageTime.mul(7.0).add(n.mul(25.0))).mul(0.12));
  m.emissiveNode = vec3(ember[0], ember[1], ember[2]).mul(float(0.25).add(hot.mul(2.4))).mul(flick).mul(uBurn).mul(2.2);
  m.uniforms = { uBurn };
  return m;
}

/* v3 build 34：發射軌道燈——沿 Z（軌道座標，出口＝0）由近到遠點亮，並有往出口跑的充能脈衝 */
export function railLightMaterial(color, gain) {
  const m = new W.MeshBasicNodeMaterial({ fog: false }); m.toneMapped = false;
  const uLit = uniform(-400), uWave = uniform(-400), uK = uniform(1), z = positionLocal.z;
  const on = smoothstep(uLit.add(1.0), uLit.sub(3.0), z), wave = exp(pow(z.sub(uWave).div(16.0), 2.0).negate());
  m.colorNode = vec3(color[0], color[1], color[2]).mul(float(0.015).add(on.mul(0.55)).add(wave.mul(1.6).mul(on)).mul(uK).mul(gain || 3.0));
  m.uniforms = { uLit, uWave, uK }; return m;
}
