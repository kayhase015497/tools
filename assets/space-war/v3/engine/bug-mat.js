/* bug-mat.js — v3 build 100：蟲群材質（對應 godot/shaders/bug.gdshader，兩邊公式一起改）
 * 沒有貼圖。每頂點 aA＝(色票, 明暗, 發光, 部位)、aW＝擺動量；每隻 m0～m2＝3×4 矩陣（列）、cu＝(相位, 品種, 閃光, 狀態) */
import * as W from 'three/webgpu';
import { Fn, If, abs, attribute, cameraViewMatrix, clamp, cross, dFdx, dFdy, dot, faceDirection, float, floor, fract, int, ivec2, max, min, mix, mod, normalGeometry, normalize, positionGeometry, positionView, pow, screenCoordinate, sign, sin, smoothstep, step, textureLoad, time, uniform, varying, vec3, vec4, modelWorldMatrix, materialEmissive, normalView, vertexColor } from 'three/tsl';
/* build 102（使用者：太亮，要暗、陰森、有壓迫感）：SH 甲殼、EB 水晶餘燼。俯衝時水晶才亮，最亮的只有眼睛與發光孔；兩個係數同 Godot 的 shell_k／ember_k */
const AL = 1.3, EM = 2.2, SH = 0.40, EB = 0.26;
export function bugMaterial(pals, o = {}) {   // o.king：王蟲的活動零件（一般網格，固定第 5 組色票，膜翅慢得多）
  const D = new Float32Array(8 * pals.length * 4); pals.forEach((p, k) => p.forEach((c, i) => D.set([c[0], c[1], c[2], 1], (k * 8 + i) * 4))); const T = new W.DataTexture(D, 8, pals.length, W.RGBAFormat, W.FloatType); T.needsUpdate = true;
  const uCharge = uniform(0), A = attribute('aA', 'vec4'), w = attribute('aW', 'float'), cu = o.king ? vec4(0.3, 5, 0, 0) : attribute('cu', 'vec4'), rate = o.king ? 0.11 : 1, G = positionGeometry;
  const lp = Fn(() => {
    const p = vec3(G).toVar(), part = A.w, sx = sign(G.x).toVar(), t = time.add(cu.x.mul(40)).toVar(), dive = step(0.5, cu.w).mul(step(cu.w, 1.5)).toVar();
    If(part.greaterThan(0.5).and(part.lessThan(1.5)), () => { const f = sin(t.mul(62 * rate).add(cu.x.mul(9))).mul(w).mul(w).toVar(); p.y.addAssign(f.mul(0.30)); p.x.subAssign(sx.mul(abs(f)).mul(0.05)); })
      .ElseIf(part.greaterThan(1.5).and(part.lessThan(2.5)), () => { const a = sin(t.mul(3.1)).mul(0.10).sub(dive.mul(0.22)).mul(w).toVar(); p.x.addAssign(sx.mul(a).mul(0.35)); p.z.addAssign(a.mul(0.25)); })
      .ElseIf(part.greaterThan(2.5).and(part.lessThan(3.5)), () => { p.z.addAssign(sin(t.mul(4).add(G.z.mul(9)).add(sx)).mul(w).mul(0.035).sub(dive.mul(w).mul(0.10))); })
      .ElseIf(part.greaterThan(3.5).and(part.lessThan(4.5)), () => { p.x.addAssign(sx.mul(sin(t.mul(mix(float(3.6), float(11), dive)))).mul(w).mul(0.02)); });
    return p;
  })();
  const m = new W.MeshStandardNodeMaterial({ side: W.DoubleSide }), N = normalGeometry; m.name = 'bug';
  let wn; if (o.king) { m.positionNode = lp; wn = modelWorldMatrix.mul(vec4(N, 0)).xyz; } else { const a = attribute('m0', 'vec4'), b = attribute('m1', 'vec4'), c = attribute('m2', 'vec4'), q = vec4(lp, 1); m.positionNode = vec3(dot(a, q), dot(b, q), dot(c, q)); wn = vec3(dot(a.xyz, N), dot(b.xyz, N), dot(c.xyz, N)); }
  const vn = varying(normalize(wn), 'vBn'), vA = varying(A, 'vBa'), vC = varying(vec4(cu), 'vBc'), vo = varying(positionGeometry, 'vBo');
  const id = floor(vA.x.add(0.5)), row = int(vC.y.add(0.5)), pal = (i) => textureLoad(T, ivec2(int(i), row), int(0)).xyz, c = mix(pal(id), max(pal(4), pal(6).mul(0.8)), smoothstep(250, 2200, positionView.length()).mul(o.king ? 0 : 1).mul(step(abs(id.sub(5)), 0.1))).toVar('bgC'),   // 遠處的餘燼保留各品種的顏色：橘、紅、洋紅混在一起
      vein5 = pal(5), sh = vA.y, gl = vA.z, wg = step(0.5, vA.w).mul(step(vA.w, 1.5)).toVar('bgW'), isWing = wg.greaterThan(0.5), pick = (a, b) => mix(b, a, wg),   // 不可用 select：只在分支裡算過的變數，外面會讀到 0
     hard = step(abs(id.sub(1)).sub(1).abs(), 0.1);   // 0 或 2
  const n = normalize(cameraViewMatrix.mul(vec4(normalize(vn), 0)).xyz).mul(faceDirection).toVar('bgN'), V = normalize(positionView.negate()), fr = pow(float(1).sub(clamp(dot(n, V), 0, 1)), 3).toVar('bgF'), fc = normalize(cross(dFdx(positionView), dFdy(positionView))).toVar('bgG');
  const veins = float(1).sub(smoothstep(0.012, 0.05, min(abs(fract(vo.z.mul(9).add(vo.x.mul(5))).sub(0.5)), abs(fract(vo.x.mul(11).sub(vo.y.mul(6))).sub(0.5))))).toVar('bgV'), chk = mod(floor(screenCoordinate.x).add(floor(screenCoordinate.y)), 2.0);
  m.maskNode = isWing.and(veins.lessThan(0.5)).and(chk.lessThan(0.5)).not();
  const f = fract(sin(dot(floor(fc.mul(5).add(vo.mul(14))), vec3(12.99, 78.23, 37.72))).mul(43758.5)).toVar('bgS'), line = hard.mul(smoothstep(0.46, 0.5, abs(fract(vo.z.mul(7).add(vo.y.mul(3)).add(sin(vo.x.mul(14)).mul(0.18))).sub(0.5)))).toVar('bgL'), cry = step(abs(id.sub(4)), 0.1).toVar('bgK'), chg = float(1).add(uCharge.mul(cry.mul(4).add(step(abs(id.sub(6)), 0.1).mul(2.5))));
  const dive = step(0.5, vC.w).mul(step(vC.w, 1.5)), farK = smoothstep(250, 2200, positionView.length()).mul(o.king ? 0 : 1), ember = sin(time.mul(1.7).add(vC.x.mul(40))).mul(0.28).add(0.72).mul(dive.mul(2.4).add(farK.mul(9.0).add(smoothstep(2000, 4500, positionView.length()).mul(o.king ? 0 : 9))).add(1)).mul(EB).toVar('bgE'), bone = step(abs(id.sub(3)), 0.1), pat = step(abs(id.sub(5)), 0.1);
  const wingC = mix(c, vein5, veins.mul(0.8)), shellC = c.mul(sh).mul(1.275).mul(smoothstep(-0.25, 0.35, vo.y).mul(0.35).add(0.78)).mul(float(1).sub(line.mul(0.45))).mul(bone.mul(-0.25).add(1)).mul(SH);
  m.colorNode = vec4(pick(wingC.mul(SH), mix(shellC, c.mul(0.16), cry)).mul(AL), 1);   // 網頁的曝光比 Godot 低：反照率、自發光各乘一個係數
   m.normalNode = n; m.metalnessNode = pick(float(0), hard.mul(0.12)); m.roughnessNode = pick(float(0.4), mix(mix(float(0.6), line.mul(0.3).add(0.34), hard), float(0.14), cry));
  const eCry = c.mul(f.mul(f).mul(f).mul(1.05).add(0.10)).mul(gl.mul(0.65).add(0.35)).add(c.mul(fr).mul(0.55).mul(gl)).mul(ember), eSh = c.mul(gl).mul(2.6).mul(mix(float(0.42), ember.mul(1.2), pat)).add(vein5.mul(hard).mul(fr.mul(0.035).add(line.mul(0.03)))).add(c.mul(fr).mul(hard).mul(0.22));
  m.emissiveNode = pick(wingC.mul(veins.mul(0.9).add(0.10)).mul(ember).mul(farK.mul(-0.9).add(1)), mix(eSh, eCry, cry)).mul(o.king ? EM * 0.5 : EM).mul(chg).add(pal(6).mul(vC.z).mul(1.6).mul(mix(float(1), step(3.5, id).mul(step(id, 6.5)).mul(0.97).add(0.03), step(0.5, vC.y).mul(step(vC.y, 1.5))))); m.userData.charge = uCharge; return m;
}
/* 王蟲甲殼：一點自體光與藍色輪廓，背光時仍讀得出藍色（對應 hull_surface.gdshaderinc 的 bio） */
export function kingLit(nm) { const n = normalize(normalView), fr = pow(float(1).sub(clamp(dot(n, normalize(positionView.negate())), 0, 1)), 3); nm.emissiveNode = vec3(nm.emissiveNode || materialEmissive).add(vertexColor().xyz.mul(vec3(0.7, 1.1, 1.6).mul(fr).mul(0.26).add(0.03))); return nm; }
/* 王蟲的水晶球：稜面、亮邊、白熱核心（crystal_orb.gdshader） */
export function orbMaterial() {
  const m = new W.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: W.AdditiveBlending }), n = normalize(cross(dFdx(positionView), dFdy(positionView))), V = normalize(positionView.negate()), f = float(1).sub(abs(dot(n, V))), h = fract(sin(dot(floor(n.mul(6)), vec3(12.9, 78.2, 37.7))).mul(43758.5)), sn = normalize(cameraViewMatrix.mul(modelWorldMatrix.mul(vec4(normalGeometry, 0))).xyz), c = pow(clamp(dot(sn, V), 0, 1), 5);
  m.colorNode = vec3(0.03, 0.28, 0.9).mul(h.mul(0.7).add(0.25).add(f.mul(f).mul(1.6))).add(vec3(1.4, 2.6, 3.4).mul(c).mul(c).mul(sin(time.mul(9)).mul(0.2).add(0.8))); return m;
}
