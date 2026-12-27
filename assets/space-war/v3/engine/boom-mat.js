/* boom-mat.js — v3 build 43：爆炸序列圖（tools-src/fx/sim_explosion.py 以流體模擬烘出，6×6 格、兩套）
 * R＝左方來光、G＝上方來光、B＝熱度、A＝不透明度。一張公告板就有完整的翻騰火球→濃煙，受太陽方向打光。 */
import * as W from 'three/webgpu';
import { softFade } from './soft.js';
import { Fn, attribute, uniform, varying, vec2, vec3, vec4, float, texture, positionLocal, cameraProjectionMatrix, cameraViewMatrix, select, exp, max, min, pow, mix, clamp, smoothstep, oneMinus, floor, fract, sin, cos, If, Discard, step } from 'three/tsl';
const load = (n) => { const t = new W.TextureLoader().load(new URL('../tex/' + n, import.meta.url).href); t.colorSpace = W.NoColorSpace; t.wrapS = t.wrapT = W.ClampToEdgeWrapping; t.minFilter = W.LinearMipmapLinearFilter; t.anisotropy = 2; return t; };
export function boomMaterial(sunDir) {
  const A = load('boom_a.webp'), B = load('boom_b.webp'), uTime = uniform(0), uSun = uniform(sunDir);
  const aPos = attribute('aPos', 'vec3'), aVel = attribute('aVel', 'vec3'), aT = attribute('aT', 'vec4'), aS = attribute('aS', 'vec4');   // aT＝(出生, 壽命, 阻力, 亮度)；aS＝(半徑, 旋轉, 哪一套, 陣營 0 橘 1 紫 0.5 先橘後紫)
  const age = uTime.sub(aT.x), a = clamp(age.div(aT.y), 0, 1), dr = aT.z, travel = select(dr.greaterThan(0.001), oneMinus(exp(dr.negate().mul(age))).div(max(dr, 1e-4)), age), dead = age.lessThan(0.0).or(age.greaterThan(aT.y));
  const clip = Fn(() => { const mv = cameraViewMatrix.mul(vec4(aPos.add(aVel.mul(travel)), 1.0)).toVar(), s = min(aS.x.mul(a.mul(0.22).add(1.0)), float(2.4).mul(max(1.0, mv.z.negate())).div(cameraProjectionMatrix.element(1).y)); mv.xy.addAssign(positionLocal.xy.mul(s).mul(2.0)); return cameraProjectionMatrix.mul(vec4(mv.xyz, 1.0)); })();
  const m = new W.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, side: W.DoubleSide, fog: false }); m.toneMapped = false; m.blending = W.CustomBlending; m.blendEquation = W.AddEquation; m.blendSrc = W.OneFactor; m.blendDst = W.OneMinusSrcAlphaFactor; m.blendSrcAlpha = W.ZeroFactor; m.blendDstAlpha = W.OneMinusSrcAlphaFactor; m.blendSrcAlpha = W.OneFactor; m.blendDstAlpha = W.OneMinusSrcAlphaFactor;
  m.vertexNode = select(dead, vec4(2.0, 2.0, 2.0, 1.0), clip);
  const vU = varying(positionLocal.xy, 'vBoU'), vD = varying(vec4(a, aS.y, aS.z, aS.w), 'vBoD'), vA = varying(aT.w, 'vBoA'), vZ = varying(vec2(cameraViewMatrix.mul(vec4(aPos.add(aVel.mul(travel)), 1.0)).z, aS.x), 'vBoZ'), vS = varying(cameraViewMatrix.mul(vec4(uSun, 0.0)).xyz, 'vBoS');
  m.colorNode = Fn(() => {
    const c = cos(vD.y), s = sin(vD.y), p = vec2(vU.x.mul(c).add(vU.y.mul(s)), vU.y.mul(c).sub(vU.x.mul(s))).add(0.5), l = vec3(vS.x.mul(c).add(vS.y.mul(s)), vS.y.mul(c).sub(vS.x.mul(s)), vS.z);
    If(p.x.lessThan(0.004).or(p.x.greaterThan(0.996)).or(p.y.lessThan(0.004)).or(p.y.greaterThan(0.996)), () => { Discard(); });
    const f = pow(vD.x, 0.80).mul(34.99), f0 = floor(f), k = fract(f), cell = (i) => vec2(i.mod(6.0), float(5.0).sub(floor(i.div(6.0)))).add(p).div(6.0);
    const u0 = cell(f0), u1 = cell(min(f0.add(1.0), 35.0)), dx = p.dFdx().div(6.0), dy = p.dFdy().div(6.0);
    const ta = mix(texture(A, u0).grad(dx, dy), texture(A, u1).grad(dx, dy), k), tb = mix(texture(B, u0).grad(dx, dy), texture(B, u1).grad(dx, dy), k), t = mix(ta, tb, step(0.5, vD.z));
    const lx = mix(oneMinus(t.r).mul(0.9).add(0.05), t.r, smoothstep(0.35, -0.35, l.x)), ly = mix(oneMinus(t.g).mul(0.9).add(0.05), t.g, smoothstep(-0.35, 0.35, l.y)), wx = l.x.mul(l.x), wy = l.y.mul(l.y), wz = max(l.z, 0.0).mul(max(l.z, 0.0)), lit = lx.mul(wx).add(ly.mul(wy)).add(t.r.add(t.g).mul(0.5).mul(wz)).add(0.02);
    const fade = oneMinus(smoothstep(0.62, 1.0, vD.x)), al = t.a.mul(fade), hot = max(t.b.sub(0.025), 0.0).mul(1.28).mul(smoothstep(0.01, 0.08, t.a)), pur = clamp(select(vD.w.greaterThan(0.75), float(1.0), select(vD.w.greaterThan(0.25), smoothstep(0.05, 0.30, vD.x), float(0.0))), 0, 1);
    const orange = vec3(hot.mul(2.9), pow(hot, 1.75).mul(1.75), pow(hot, 3.0).mul(1.05)), violet = vec3(pow(hot, 1.35).mul(1.9), pow(hot, 2.5).mul(1.15), hot.mul(3.0)), fire = mix(orange, violet, pur).mul(vA);
    const smoke = mix(vec3(0.062, 0.054, 0.050), vec3(0.052, 0.042, 0.072), pur).mul(vec3(1.0, 0.92, 0.80).mul(lit).mul(2.1).add(vec3(0.10, 0.14, 0.24)));
    const sf = softFade(vZ.x, vZ.y); return vec4(smoke.mul(al).add(fire.mul(fade)).mul(sf), al.mul(sf));
  })();
  m.uniforms = { uTime, uSun }; return m;
}
