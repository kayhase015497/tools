/* hull-damage.js — v3 build 80：艦體損傷著色（對應 godot/shaders/damage.gdshaderinc，兩邊公式要一起改）
 *
 * 每艘受損的大艦在 HDMG.tex 佔一列：0～7＝彈孔（中心 xyz, 半徑｜出現時刻, 亂數, 最近受熱時刻, 0），8～11＝斷口（中心 xyz, −半徑｜出現時刻, 法線 xyz）。
 * pack＝損傷 d ＋ 4×列號（軍團 +256）。d：0～1 受損、1～2 瀕死（燈光閃滅）、2～3 殘骸（燈光熄滅）。
 * 完整艦由每個實例的 aDmg 帶 pack；炸開後的碎塊是一般網格，由 mesh.userData.wk 帶（材質共用，外觀才會前後一致）。紀錄與規則在 legacy/sw-damage.js */
import * as W from 'three/webgpu';
import { Fn, If, Loop, float, int, ivec2, vec2, vec3, vec4, uniform, attribute, varying, positionGeometry, normalGeometry, positionView, texture, textureLoad, materialColor, materialEmissive, materialRoughness, materialMetalness, abs, min, max, floor, fract, smoothstep, mix, select, clamp, dot, cross, normalize, inverseSqrt, fwidth, dFdx, dFdy, log2, sin, exp, length, step } from 'three/tsl';
import { detailTexture } from './cabin-mat.js';

export const HNB = 6, HNX = 12, HW = 26 + HNB * 3 + HNX * 2, HH = 256;   // 26 欄起＝光束熔痕（build 94），每筆 3 格：起點, 半寬｜終點, 亂數｜開始時刻, 結束時刻, 強度, 0；44 欄起＝超硬大船的淺坑（格式同彈孔），第 24 欄 x＝−1 時才讀
// 24、25 欄＝結構破壞：（遮罩層號＋1, 亂數, 最近被飛彈炸的時刻, 0）（格子原點 xyz, 1／格長）
const data = new Float32Array(HW * HH * 4), tex = new W.DataTexture(data, HW, HH, W.RGBAFormat, W.FloatType); tex.minFilter = tex.magFilter = W.NearestFilter; tex.generateMipmaps = false; tex.needsUpdate = true;
export const HDMG = { data, tex, W: HW, H: HH, NB: HNB, NX: HNX, now: uniform(0) };

/* v3 build 89：結構破壞的遮罩（legacy/sw-struct.js 寫入）。每艘一層，56×32×20 格攤成 4×5 片；R＝缺口場（0.5 是邊界，±1.5 格線性）、G＝淺坑、B＝焦黑 */
export const CL = 64; const cdata = new Uint8Array(224 * 160 * 4 * CL), ctex = new W.DataArrayTexture(cdata, 224, 160, CL); ctex.format = W.RGBAFormat; ctex.type = W.UnsignedByteType; ctex.minFilter = ctex.magFilter = W.LinearFilter; ctex.generateMipmaps = false; ctex.needsUpdate = true;
export const HCARVE = { data: cdata, tex: ctex, W: 224, H: 160, L: CL };
const carveAt = (g, layer) => { const y = clamp(g.y.sub(0.5), 0.0, 18.999), y0 = floor(y), z = clamp(g.z, 0.5, 55.5), x = clamp(g.x, 0.5, 31.5), at = (q) => { const r = floor(q.div(4).add(0.01)); return texture(ctex, vec2(q.sub(r.mul(4)).mul(56).add(z).div(224), r.mul(32).add(x).div(160))).depth(int(layer.add(0.5))).level(0); }; return mix(at(y0), at(y0.add(1)), y.sub(y0)); };
const h3 = Fn(([q]) => { const f = fract(q.mul(vec3(0.1031, 0.1137, 0.0973))).toVar(); f.addAssign(dot(f, f.zyx.add(31.32))); return fract(f.x.add(f.y).mul(f.z)); });
/* 缺口距離（格；正＝已經炸掉）。鋼板一塊一塊缺：大片＋小片兩層方塊亂數，再加細碎的撕裂邊 */
const tearAt = (g, f, det, L, amp) => f.sub(0.5).mul(3).add(h3(floor(g.mul(vec3(1.9, 2.6, 1.5)).add(40))).sub(0.5).mul(1.0).add(h3(floor(g.mul(vec3(5.3, 6.1, 4.3)).add(90))).sub(0.5).mul(0.24)).add(texture(det, g.xz.mul(0.31).add(g.y.mul(0.23))).level(L).w.sub(0.5).mul(0.4)).mul(amp));
/* 王蟲的甲殼（build 100；對應 damage.gdshaderinc 的 tear_bio）：撕裂邊是彎曲的鋸齒弧，沒有方塊 */
const tearBio = (g, f, det, L) => { const w = sin(g.x.mul(2.3).add(sin(g.z.mul(1.9).add(g.y.mul(1.1))).mul(1.4))).mul(sin(g.y.mul(2.7).add(sin(g.x.mul(1.3)).mul(1.6)))), sp = abs(fract(g.x.mul(0.9).add(g.y.mul(0.7)).add(w.mul(0.5))).sub(0.5)).mul(2); return f.sub(0.5).mul(3).add(w.mul(0.32)).add(sp.sub(0.5).mul(0.30)).add(texture(det, g.xy.mul(0.31).add(g.z.mul(0.23))).level(L).w.sub(0.5).mul(0.22)); };
function rowInfo(slot, foe) { const row = int(slot.sub(foe.mul(256)).add(0.5)); return { row, I: textureLoad(HDMG.tex, ivec2(int(24), row), int(0)), O: textureLoad(HDMG.tex, ivec2(int(25), row), int(0)) }; }

/* 每往內 1 單位深度，視線橫向移動多少（模型座標，無單位）。用螢幕導數求，不需要矩陣 */
export function hullRay(lp) {
  return Fn(() => {
    const vp = positionView, dx = dFdx(vp).toVar(), dy = dFdy(vp).toVar(), lx = dFdx(lp).toVar(), ly = dFdy(lp).toVar(), n0 = normalize(cross(dx, dy)).toVar(), v = normalize(vp).toVar(), n = select(dot(v, n0).lessThan(0.0), n0.negate(), n0).toVar(), t = v.div(max(dot(v, n), 0.25)).sub(n).toVar();
    const a = dot(dx, dx).toVar(), b = dot(dx, dy).toVar(), d = dot(dy, dy).toVar(), e = dot(t, dx).toVar(), f = dot(t, dy).toVar(), k = max(a.mul(d).sub(b.mul(b)), 1e-20);
    return lx.mul(e.mul(d).sub(f.mul(b))).add(ly.mul(f.mul(a).sub(e.mul(b)))).div(k).mul(inverseSqrt(max(dot(lx, lx).div(max(a, 1e-20)), 1e-20)));
  })();
}
const sm = (a, b, x) => smoothstep(float(a), float(b), x), inv = (x) => float(1).sub(x);

/* v3 build 93：假艙室（interior mapping；對應 godot/shaders/damage.gdshaderinc 的 rooms）。
 * 平面上不放任何模型，只算「視線穿過這一點之後，會先碰到房間的哪一面牆」，就有真的視差深度。g＝格座標、D＝視線（每往內 1 格的位移）、N＝表面法線。
 * 回傳（明度, 火光, 燈光與螢幕, 是不是隔牆本身） */
const ROOM = vec3(0.55, 0.40, 0.50);
const rooms = Fn(([g, D, N, T, live]) => {
  const q0 = g.sub(vec3(0.6, 0.2, 0.4)).add(D.mul(0.012)).div(ROOM).toVar(), c = floor(q0).toVar(), q = q0.sub(c).toVar(), d0 = D.div(ROOM).toVar(), d = select(abs(d0).lessThan(vec3(1e-3)), vec3(1e-3), d0).toVar(), t3 = step(vec3(0.0), d).sub(q).div(d).toVar(), t = min(t3.x, min(t3.y, t3.z)).toVar(), h = clamp(q.add(d.mul(t)), 0, 1).toVar();
  const r = h3(c.add(20)).toVar(), r2 = h3(c.mul(1.7).add(51)).toVar(), isY = t3.y.lessThanEqual(t), up = d.y.greaterThan(0.0), uv = select(isY, h.xz, select(t3.x.lessThanEqual(t), h.zy, h.xy)).toVar(), e = min(uv, uv.oneMinus()).toVar(), ao = sm(0.0, 0.22, min(e.x, e.y)).mul(0.6).add(0.4);
  const grate = sm(0.30, 0.42, abs(fract(uv.x.mul(7)).sub(0.5))).mul(0.6).add(0.4), seam = inv(sm(0.42, 0.47, max(abs(fract(uv.x.mul(2)).sub(0.5)), abs(fract(uv.y.mul(3)).sub(0.5))))).mul(0.45).add(0.55), pipe = sm(0.70, 0.74, uv.y).mul(inv(sm(0.86, 0.90, uv.y))), bk = h3(vec3(floor(uv.mul(vec2(7, 6))), r.mul(91)).add(3)).toVar(), desk = sm(0.22, 0.24, uv.y).mul(inv(sm(0.55, 0.57, uv.y))).mul(step(0.45, r2));
  const lum = select(isY, select(up, float(0.55), grate.mul(0.5)), seam.mul(pipe.mul(0.5).add(0.75)).mul(inv(desk.mul(bk.mul(0.6))))).mul(ao).mul(inv(clamp(t.mul(0.75), 0, 0.5)));
  const on = step(0.52, r).mul(live).mul(step(0.22, fract(sin(floor(T.mul(9).add(r.mul(70)))).mul(43758.5)))), strip = select(isY, select(up, inv(sm(0.07, 0.11, abs(uv.x.sub(0.5)))).mul(sm(0.05, 0.1, e.y)), float(0)), desk.mul(step(0.62, bk)).mul(0.55)), lamp = on.mul(strip.add(lum.mul(0.16)));
  const fire = step(r2, 0.40).mul(h.y.oneMinus().mul(0.75).add(0.25)).mul(ao).mul(sin(T.mul(r.mul(5).add(6)).add(r2.mul(60))).mul(0.22).add(0.78)).mul(lum.mul(0.6).add(0.5));
  const f3 = min(q, q.oneMinus()).add(abs(N)), solid = max(inv(sm(0.055, 0.075, min(f3.x, min(f3.y, f3.z)))), step(fract(r.mul(7.31).add(r2)), 0.26));
  return vec4(lum, fire, lamp, solid);
});

export function damageize(nm, cutaway) {   // cutaway：受損艦專用版（挖空、淺坑、雙面）；沒受損的艦不用付這個代價
  const own = uniform(0).onObjectUpdate(({ object }) => (object && object.userData && object.userData.wk) || 0), pack = varying(attribute('aDmg', 'float'), 'vDmg').add(own), det = detailTexture(), p = varying(positionGeometry, 'vHdP'), ln = varying(normalGeometry, 'vHdN'), T = HDMG.now;
  const ray = hullRay(p).toVar('hdRay'), fw = fwidth(p), px = max(fw.x, max(fw.y, fw.z)).toVar('hdPx');
  const slot = floor(pack.div(4)).toVar('hdSlot'), d = pack.sub(slot.mul(4)).toVar('hdD'), foe = step(256.0, slot).toVar('hdFoe'), die = clamp(d.sub(1), 0, 1).toVar('hdDie');
 let cv = null; const far = cutaway && cutaway.far;   // far：遠處簡化版（不抽細節貼圖、不跑彈孔迴圈）
  if (cutaway) {   // cv＝（缺口距離, 淺坑, 焦黑, 邊緣餘熱）
    nm.side = cutaway.front ? W.FrontSide : W.DoubleSide;   // 航母的翼膜是正反兩面重疊，只畫正面
    const R = rowInfo(slot, foe), I = R.I.toVar('hcI'), O = R.O.toVar('hcO');
    cv = Fn(() => {
      const o = vec4(-9.0, 0.0, 0.0, px.mul(0.0)).toVar();   // px 先在外層算好：只在分支裡算過的變數，外面讀到的會是 0
      If(I.x.greaterThan(0.5), () => {
        const g = p.sub(O.xyz).mul(O.w).toVar(), C = carveAt(g, I.x.sub(1)).toVar();
        If(C.x.add(C.y).add(C.z).add(I.w).greaterThan(0.002), () => {   // build 92：離破口遠的像素到這裡就結束，不算撕裂邊
          const big = h3(floor(g.mul(vec3(1.9, 2.6, 1.5)).add(40))).toVar(), e = float(-9.0).toVar();
          If(C.x.greaterThan(0.004), () => { e.assign(far ? C.x.sub(0.5).mul(3).add(cutaway.bio ? 0 : big.sub(0.5)) : cutaway.bio ? tearBio(g, C.x, det, max(log2(px.mul(O.w).mul(90)), 0.0)) : tearAt(g, C.x, det, max(log2(px.mul(O.w).mul(90)), 0.0), float(1))); });
          If(I.w.greaterThan(0.5), () => { const dis = clamp(d.sub(2), 0, 1).toVar(); If(dis.greaterThan(0.001), () => { e.assign(max(e, dis.mul(1.15).sub(big.mul(0.6).add(h3(floor(g.mul(vec3(5.3, 6.1, 4.3)).add(90))).mul(0.4))))); }); });   // 脫落塊最後一片片燒光
          o.assign(vec4(e, C.y, C.z, exp(max(T.sub(I.z), 0.0).div(-9.0))));
        });
      });
      return o;
    })().toVar('hcV');
    nm.maskNode = cv.x.lessThan(0.0);
  }
  const st = Fn(() => {   // 回傳 (焦黑, 破口, 破口內明度, 餘火)
    const row = int(slot.sub(foe.mul(256)).add(0.5)).toVar(), sc = px.mul(0.0).toVar() /* px 要在分支外先算好 */, hl = float(0).toVar(), inn = float(0).toVar(), g = float(0).toVar(), gi = float(0).toVar(), n3 = normalize(ln).toVar();
    if (!far) If(cv ? row.greaterThan(int(0)).and(cv.z.greaterThan(0.004).or(d.greaterThanEqual(2.0))) : row.greaterThan(int(0)), () => {   // build 92：受損版只有靠近破口（或已成殘骸、有斷口）的像素才跑這個迴圈
      const nW = cv ? int(12) : select(textureLoad(HDMG.tex, ivec2(int(24), row), int(0)).x.lessThan(-0.5), int(12 + HNX), int(12)).toVar();
      Loop({ start: int(0), end: nW, type: 'int', condition: '<' }, ({ i }) => {
        const col = select(i.lessThan(int(12)), i.mul(int(2)), i.mul(int(2)).add(int(20))).toVar(), A = textureLoad(HDMG.tex, ivec2(col, row), int(0)).toVar();
        If(A.w.notEqual(0.0), () => {
          const B = textureLoad(HDMG.tex, ivec2(col.add(int(1)), row), int(0)).toVar(), age = max(T.sub(B.x), 0.0).toVar(), cut = A.w.lessThan(0.0), r = select(cut, A.w.negate(), A.w.mul(inv(exp(age.mul(-0.8)).mul(0.5)))).toVar(), q = p.sub(A.xyz).div(r).toVar(), d0 = length(q).toVar();
          If(d0.lessThan(1.75), () => {
            const L = max(log2(px.div(r).mul(90.0)), 0.0).toVar(), sd = select(cut, float(0.37), B.y).toVar(), s1 = texture(det, q.xz.mul(0.21).add(q.y.mul(0.13)).add(sd)).level(L).toVar(), s2 = texture(det, q.zy.mul(0.37).add(q.x.mul(0.23)).add(sd.mul(1.7))).level(L).toVar();
            const n = s1.w.add(s2.w).sub(1).mul(0.85).toVar(), m = s1.z.add(s2.z).sub(1).mul(0.55).toVar(), vein = sm(0.80, 1.0, inv(abs(s2.w.sub(0.5)).mul(11.0))).mul(sm(0.42, 0.60, s1.z)).toVar();
            If(cut, () => {   // 斷口：沿切面一圈焦黑，邊緣燒紅後冷卻
              const e = abs(dot(q, B.yzw)).mul(2.4).add(n.mul(0.7)).add(m.mul(0.5)).toVar(), h = exp(age.div(-8.0)).toVar();
              sc.assign(max(sc, inv(sm(0.25, 1.25, e)))); g.addAssign(inv(sm(0.0, 0.10, e)).mul(sm(0.46, 0.62, s1.x.mul(0.35).add(s2.w.mul(0.65)))).mul(0.7).mul(h).add(vein.mul(inv(sm(0.15, 0.6, e))).mul(0.45).mul(h).mul(h)));
            }).Else(() => {
              const e = d0.add(n.mul(0.9)).add(m.mul(0.6)).toVar(), h = exp(max(T.sub(B.z), 0.0).div(-11.0)).toVar(), w = e.sub(0.355).div(0.032).toVar();
              sc.assign(max(sc, inv(sm(0.42, 1.2, e)).mul(cv ? 0.6 : 1))); g.addAssign(exp(w.mul(w).negate()).mul(cv ? 0 : 1).mul(sm(0.34, 0.56, s1.z.mul(0.6).add(s2.x.mul(0.4))).mul(1.1)).mul(h).add(vein.mul(inv(sm(0.36, 0.75, e))).mul(0.32).mul(h).mul(h)));
              const o = cv ? float(0).toVar() : inv(sm(0.31, 0.34, e)).toVar();   // 受損版是真的挖空，不再畫假的破口
              If(o.greaterThan(0.0), () => {   // 破口：先看到撕裂的外殼厚度，再往裡是甲板骨架
                const e1 = length(q.add(ray.mul(0.16))).add(n.mul(0.55)).add(m.mul(0.4)), deep = inv(sm(0.27, 0.32, e1)).toVar();   // build 94：坑底改用假艙室（原本是平面格線）
                const rm = rooms(q.mul(3.4).add(B.y.mul(40)), ray.sub(n3), n3, T, h.mul(0.6).add(0.4)).toVar(), fine = inv(sm(0.02, 0.09, px.div(r))).toVar(), lum = mix(float(0.35), rm.x.mul(inv(rm.w.mul(0.45))), fine), fire = mix(float(0.22), rm.y.mul(inv(rm.w)), fine);
                hl.assign(max(hl, o)); inn.assign(mix(float(0.012), lum.mul(0.11).add(0.004), deep));
                gi.assign(mix(h.mul(h).mul(0.10).mul(sm(0.50, 0.62, s1.w)), fire.mul(h.mul(1.5).add(0.15)).add(rm.z.mul(fine).mul(inv(rm.w)).mul(0.35)).add(die.mul(step(d, 2.0)).mul(0.5).mul(sm(0.55, 0.72, s1.z)).mul(sin(T.mul(19.0).add(B.y.mul(40.0))).mul(0.4).add(0.6))), deep));
              });
            });
          });
        });
      });
    });
    if (!far) If(cv ? row.greaterThan(int(0)).and(cv.z.greaterThan(0.004)) : row.greaterThan(int(0)), () => {   // build 94：光束熔痕——線段上每一點各有自己被燒到的時刻，從白熱、橘紅冷卻到焦黑
      Loop({ start: int(0), end: int(HNB), type: 'int', condition: '<' }, ({ i }) => {
        const c0 = i.mul(int(3)).add(int(26)), A = textureLoad(HDMG.tex, ivec2(c0, row), int(0)).toVar();
        If(A.w.greaterThan(0.0), () => {
          const B = textureLoad(HDMG.tex, ivec2(c0.add(int(1)), row), int(0)).toVar(), C = textureLoad(HDMG.tex, ivec2(c0.add(int(2)), row), int(0)).toVar(), ab = B.xyz.sub(A.xyz).toVar(), v = p.sub(A.xyz).toVar(), u0 = clamp(dot(v, ab).div(max(dot(ab, ab), 1e-9)), 0, 1).toVar(), head = clamp(T.sub(C.x).div(max(C.y.sub(C.x), 0.01)), 0, 1), u = min(u0, head).toVar(), q0 = v.sub(ab.mul(u)).toVar(), n4 = normalize(vec3(ln)).toVar(), q = q0.sub(n4.mul(dot(q0, n4).mul(0.7))).toVar(), dd = length(q).div(A.w).toVar();
          If(dd.lessThan(4.5), () => {
            const age = max(T.sub(mix(C.x, C.y, u)), 0.0).toVar(), L = max(log2(px.div(A.w).mul(60.0)), 0.0).toVar(), k = p.div(A.w).toVar(), t1 = texture(det, k.xz.mul(0.09).add(k.y.mul(0.07)).add(B.w)).level(L).toVar(), t2 = texture(det, k.zy.mul(0.21).add(k.x.mul(0.17))).level(L).toVar(), e = dd.add(t1.w.sub(0.5).mul(1.5)).add(t2.w.sub(0.5).mul(0.9)).toVar();
            const rm = e.sub(1.05).div(0.16).toVar(), hot = exp(age.div(-4.5)).toVar(), wh = exp(age.div(-0.55)).toVar(), core = inv(sm(0.45, 0.95, e)).toVar(), crust = sm(0.40, 0.62, t2.z.mul(0.6).add(t1.x.mul(0.4)).add(hot.mul(0.25)));
            sc.assign(max(sc, inv(sm(0.9, 3.4, e)).mul(exp(age.div(-45.0)).mul(0.45).add(0.5)))); g.addAssign(core.mul(hot.mul(crust.mul(1.1).add(0.25)).add(wh.mul(2.4))).add(inv(sm(0.8, 2.4, e)).mul(wh).mul(0.7)).add(exp(rm.mul(rm).negate()).mul(hot).mul(0.55)));
          });
        });
      });
    });
    return vec4(sc, hl, inn, mix(min(g, 2.8), gi, hl));
  })().toVar('hdSt');
  const fl = step(0.45, fract(sin(floor(T.mul(17.0)).add(floor(p.z.mul(0.35)).mul(3.1))).mul(43758.5))), lamp = select(d.greaterThan(1.0), mix(float(1), fl.mul(0.7), min(die.mul(1.6), 1.0)).mul(clamp(float(3).sub(d), 0, 1)), float(1));
  const base = nm.colorNode || materialColor, k = sm(0.25, 1.1, st.w), hot = mix(mix(vec3(0.60, 0.05, 0.006), vec3(2.0, 0.66, 0.12), k), mix(vec3(0.24, 0.04, 0.55), vec3(1.2, 0.5, 2.0), k), foe);
  if (cv) return cutLook(nm, { bio: cutaway.bio, far, cv, st, base, hot, lamp: lamp.mul(inv(rowInfo(slot, foe).I.w)), p, det, px, T, foe, O: rowInfo(slot, foe).O });
  nm.colorNode = Fn(() => { const c = vec4(base).toVar(); return vec4(mix(c.xyz.mul(inv(st.x.mul(0.90))).add(st.x.mul(0.006)), vec3(st.z), st.y), c.w); })();
  nm.roughnessNode = mix(nm.roughnessNode || materialRoughness, float(0.92), max(st.x.mul(0.9), st.y)); nm.metalnessNode = float(nm.metalnessNode || materialMetalness).mul(inv(max(st.x.mul(0.75), st.y)));
  nm.emissiveNode = vec3(nm.emissiveNode || materialEmissive).mul(lamp).mul(inv(st.x)).mul(inv(st.y)).add(hot.mul(st.w).mul(sin(T.mul(5.0).add(p.z.mul(0.2))).mul(0.12).add(0.88)));
  return nm;
}

/* 受損版外觀：缺口邊緣一圈燒黑、撕開的板邊透紅；淺坑磨掉塗裝露出底材；背面（從缺口看到的船殼內側）是暗色內襯 */
function cutLook(nm, { bio, far, cv, st, base, hot, lamp, p, det, px, T, foe, O }) {
  const wall = select(W.TSL.frontFacing, float(0), float(1)).toVar('hcW');
  const K = Fn(() => {   // （焦黑, 露出底材, 板邊透紅, 底材紋理）：沒有損傷的像素直接是 0
    const o = vec4(0.0, 0.0, 0.0, 0.5).toVar();
    If(cv.y.add(cv.z).greaterThan(0.002), () => {
      if (far) { const edge = sm(-0.5, -0.05, cv.x); o.assign(vec4(max(cv.z.mul(0.8), edge.mul(0.9)), sm(0.45, 0.8, cv.y).mul(0.6), edge.mul(cv.w.mul(0.75).add(0.15)), 0.5)); return; }
      const g = p.sub(O.xyz).mul(O.w).toVar(), L = max(log2(px.mul(O.w).mul(200)), 0.0).toVar(), n1 = texture(det, g.xz.mul(0.55).add(g.y.mul(0.41))).level(L).toVar(), n2 = texture(det, g.zy.mul(1.3).add(g.x.mul(0.9))).level(L).toVar(), nz = n1.w.mul(0.65).add(n2.z.mul(0.35)).toVar(), e = cv.x;
      const pit = cv.y.mul(0.9).add(n2.w.mul(0.75).add(n1.z.mul(0.35))).sub(1.02).toVar(), lip = sm(-0.09, 0.0, pit).mul(inv(sm(0.0, 0.07, pit))), soot = max(max(max(cv.z.mul(sm(0.1, 0.9, cv.z.add(nz.mul(0.7)).sub(0.2))).mul(0.9), sm(-0.9, -0.15, e).mul(0.96)), st.x.mul(0.85)), lip.mul(0.5));
      const edge = sm(-0.16, -0.02, e).mul(sm(0.35, 0.6, n2.w.mul(0.6).add(n1.z.mul(0.4)))), fl = sin(T.mul(7.0).add(p.z.mul(3.0)).add(nz.mul(20.0))).mul(0.25).add(0.75);
      o.assign(vec4(soot, sm(0.0, 0.06, pit), edge.mul(cv.w.mul(1.1).add(0.22)).mul(fl), n2.x));
    });
    return o;
  })().toVar('hcK'), soot = max(K.x, st.x.mul(0.85)).mul(bio ? 0.45 : 1) /* 王蟲：保住藍色 */, bare = K.y, glow = K.z;
  nm.colorNode = Fn(() => { const c = vec4(base).toVar(), metal = vec3(0.30, 0.285, 0.27).mul(K.w.mul(0.9).add(0.45)), a = mix(mix(c.xyz, metal, bare), vec3(0.035, 0.034, 0.034), wall); return vec4(a.mul(inv(soot.mul(0.93))).add(soot.mul(0.005)), c.w); })();
  nm.roughnessNode = mix(mix(nm.roughnessNode || materialRoughness, float(0.55), bare), float(0.92), max(soot, wall)); nm.metalnessNode = mix(float(nm.metalnessNode || materialMetalness), float(0.25), bare).mul(inv(max(soot.mul(0.8), wall.mul(0.6))));
  nm.emissiveNode = vec3(nm.emissiveNode || materialEmissive).mul(lamp).mul(inv(soot)).mul(inv(bare)).mul(inv(wall)).add(hot.mul(st.w).mul(inv(wall))).add((bio ? vec3(0.10, 0.85, 2.0) : mix(vec3(1.9, 0.55, 0.10), vec3(1.1, 0.42, 1.9), foe)).mul(glow));
  return nm;
}

/* 內部骨架（對應 godot/shaders/hull_guts.gdshader）：甲板、隔艙、樑柱，跟船殼讀同一份遮罩。頂點色 R＝耐炸（樑比板多撐一截，所以缺口裡會伸出樑）、G＝每塊亂數、B＝深度 */
export function gutsMaterial() {
  const m = new W.MeshStandardNodeMaterial({ side: W.DoubleSide }), own = uniform(0).onObjectUpdate(({ object }) => (object && object.userData && object.userData.wk) || 0), clip = uniform(0).onObjectUpdate(({ object }) => (object && object.userData && object.userData.clip) || 0), pack = varying(attribute('aDmg', 'float'), 'vDmg').add(own), det = detailTexture(), p = varying(positionGeometry, 'vHgP'), vc = varying(attribute('color', 'vec4'), 'vHgC'), T = HDMG.now;
  const slot = floor(pack.div(4)).toVar('hgSlot'), d = pack.sub(slot.mul(4)).toVar('hgD'), foe = step(256.0, slot).toVar('hgFoe'), R = rowInfo(slot, foe), I = R.I.toVar('hgI'), O = R.O.toVar('hgO'), fw = fwidth(p), px = max(fw.x, max(fw.y, fw.z)).toVar('hgPx');
  const g = p.sub(O.xyz).mul(O.w).toVar('hgG'), L = max(log2(px.mul(O.w).mul(90)), 0.0), C = carveAt(g, max(I.x.sub(1), 0.0)).toVar('hgC'), e = tearAt(g.add(vc.y.mul(3.0)), C.x, det, L, float(0.55)).sub(vc.x.mul(0.95).add(0.18)).toVar('hgE');
  { const vp = attribute('aDmg', 'float').add(own), vs = floor(vp.div(4)), vf = step(256.0, vs), vr = int(vs.sub(vf.mul(256)).add(0.5)), VI = textureLoad(HDMG.tex, ivec2(int(24), vr), int(0)), VO = textureLoad(HDMG.tex, ivec2(int(25), vr), int(0));   // build 92：離破口遠的整片在頂點階段就收成一點，不再送去逐像素丟棄（遮罩 A＝破口附近）
const vg = attribute('aC', 'vec3').sub(VO.xyz).mul(VO.w), vl = max(VI.x.sub(1), 0.0), near = carveAt(vg, vl).w.add(...[[2, 0], [-2, 0], [0, 2], [0, -2]].map(([a, b]) => carveAt(vg.add(vec3(a, 0, b)), vl).x));   // 自己在破口附近，或前後左右兩格內有缺口
    m.positionNode = select(VI.x.greaterThan(0.5).and(near.greaterThan(0.004)), W.TSL.positionLocal, vec3(0.0)); }
  m.maskNode = Fn(() => {   // 碎塊只留斷口這一側的骨架（clip：每個斷口兩位元，1＝留正面、2＝留背面）
    const ok = I.x.greaterThan(0.5).and(C.z.greaterThan(0.03)).and(C.x.lessThan(0.004).or(e.lessThan(0.0))).and(I.w.lessThan(0.5).or(clamp(d.sub(2), 0, 1).mul(1.2).lessThan(vc.y.add(0.05)))).toVar();
    If(clip.greaterThan(0.5), () => { let c = floor(clip.add(0.5)); for (let i = 0; i < 3; i++) { const q = floor(c.div(4)), b = c.sub(q.mul(4)); c = q; const A = textureLoad(HDMG.tex, ivec2(int(16 + i * 2), R.row), int(0)), B = textureLoad(HDMG.tex, ivec2(int(17 + i * 2), R.row), int(0)), s = dot(p.sub(A.xyz), B.yzw).mul(O.w); ok.assign(ok.and(b.lessThan(0.5).or(select(b.lessThan(1.5), s.greaterThan(0.0), s.lessThan(0.0))))); } });
    return ok;
  })();
  const n1 = texture(det, g.xz.mul(0.7).add(g.y.mul(0.53))).level(L).toVar('hgN'), open = sm(0.02, 0.45, C.x).toVar('hgO2'), soot = max(sm(-1.3, -0.1, e), C.z.mul(0.7)), rib = sm(0.40, 0.46, abs(fract(g.x.add(g.z).mul(3.0)).sub(0.5))).mul(inv(vc.x)).mul(inv(sm(0.1, 0.5, px.mul(O.w).mul(3.0))));
  const nG = varying(normalGeometry, 'vHgN'), live = select(d.lessThan(2.0), float(1), clamp(float(3).sub(d), 0, 1).mul(0.7).add(0.3)), rk = step(vc.x, 0.5).mul(inv(sm(0.03, 0.12, px.mul(O.w)))).toVar('hgK'), rm = rooms(g, hullRay(p).add(select(W.TSL.frontFacing, nG.negate(), nG)), nG, T, live).toVar('hgRm'), hole = rk.mul(inv(rm.w)).toVar('hgH');   // hole＝看得進艙室的程度：樑、隔牆、太遠都是 0
  m.colorNode = vec4(mix(mix(vec3(0.115, 0.105, 0.098), mix(vec3(0.20, 0.19, 0.18), vec3(0.15, 0.12, 0.17), foe), vc.x).mul(n1.x.mul(0.8).add(0.6)).mul(inv(rib.mul(0.45))).mul(inv(soot.mul(0.82))), mix(vec3(0.17, 0.165, 0.155), vec3(0.12, 0.10, 0.16), foe).mul(rm.x).mul(inv(soot.mul(0.55))), hole), 1); m.roughnessNode = float(0.8); m.metalnessNode = float(0.35);
  /* 艙內還在燒：火光在各艙室間明滅；偶爾整個艙室被電弧照亮 */
  const room = h3(floor(g.mul(vec3(1.1, 1.6, 0.8)).add(20))).toVar('hgR'), burn = sm(0.30, 0.72, texture(det, g.zy.mul(0.085).add(g.x.mul(0.06)).add(vec2(T.mul(0.012), T.mul(-0.02)))).level(max(L.sub(1), 0.0)).z).mul(room.mul(0.75).add(0.25)).mul(n1.x.mul(0.7).add(0.45)).mul(inv(rib.mul(0.5))).mul(inv(soot.mul(0.55))).mul(sin(T.mul(room.mul(5.0).add(5.0)).add(room.mul(40.0))).mul(0.25).add(0.75)), rim = sm(mix(float(-0.13), float(-0.35), vc.x), -0.02, e).mul(sm(0.4, 0.62, n1.z)), heat = exp(max(T.sub(I.z), 0.0).div(-14.0)).mul(0.75).add(0.25);
  const zap = step(0.93, fract(sin(floor(T.mul(16.0)).mul(12.99).add(floor(room.mul(13.0)).mul(78.2))).mul(43758.5)));
  m.emissiveNode = mix(vec3(1.7, 0.46, 0.07), vec3(0.95, 0.32, 1.7), foe).mul(mix(burn.mul(0.85).mul(open), rm.y.mul(0.95).mul(sm(0.0, 0.25, C.z)).add(burn.mul(open).mul(rm.x).mul(0.45)), hole).add(rim)).mul(heat).add(mix(vec3(0.35, 0.65, 1.3), vec3(0.6, 0.3, 1.3), foe).mul(zap).mul(open).mul(mix(n1.x.mul(0.5).add(0.25), rm.x.mul(0.8), hole))).add(mix(vec3(1.0, 0.86, 0.62), vec3(0.62, 0.42, 1.25), foe).mul(rm.z).mul(hole).mul(0.75)).mul(live);
  return m;
}

/* 斷面（對應 godot/shaders/ship_break.gdshader）：船艙剖面——水平甲板＋交錯的隔艙，艙室往內凹、幾乎全黑；少數艙室還在燒，各自在不同時間熄滅 */
const h2 = Fn(([p0]) => { const p = fract(p0.mul(vec2(0.1031, 0.1137))).toVar(); p.addAssign(dot(p, p.yx.add(33.33))); return fract(p.x.add(p.y).mul(p.x).mul(7.31).add(p.y)); });
const decks = Fn(([q, aa]) => {
  const row = floor(q.y).toVar(), x = q.x.mul(0.45).add(h2(vec2(row, 3.0)).mul(7.0)).toVar(), col = floor(x).toVar(), f = abs(vec2(fract(x), fract(q.y)).sub(0.5)).toVar();
  const dk = smoothstep(float(0.36).sub(aa), aa.add(0.42), f.y), wl = smoothstep(float(0.45).sub(aa.mul(0.5)), aa.mul(0.5).add(0.475), f.x).mul(step(0.3, h2(vec2(col, row.add(9.0))))); return vec3(max(dk, wl), h2(vec2(col, row)), 0.0);
});
export function breakMaterial(ember) {
  const uBurn = uniform(1.0), uLen = uniform(200).onObjectUpdate(({ object }) => (object && object.userData && object.userData.len) || 200), m = new W.MeshStandardNodeMaterial({ side: W.DoubleSide }), det = detailTexture(), p = varying(positionGeometry, 'vBkP'), K = float(64).div(uLen).toVar('bkK'), pq = vec2(p.x.add(p.z.mul(0.7)), p.y).mul(K).toVar('bkPq');   // 縱深也算進去：朝側面的斷面才有艙室格線
  const ray = hullRay(p).toVar('bkRay'), fw = fwidth(p).mul(K), px = max(fw.x, max(fw.y, fw.z)).toVar('bkPx'), b = clamp(uBurn, 0, 1), far = sm(0.35, 1.1, px).toVar('bkFar'), s = texture(det, pq.mul(0.045)).toVar('bkS'), s2 = texture(det, pq.mul(0.16).add(p.z.mul(K).mul(0.05))).toVar('bkS2'), q = pq.add(s.wz.sub(0.5).mul(1.1)).toVar('bkQ');
  const nB = varying(normalGeometry, 'vBkN'), rk = inv(sm(0.08, 0.30, px.mul(0.8))).mul(sm(0.50, 0.57, s.z.mul(0.7).add(s2.w.mul(0.3)))).toVar('bkRk'), rm = rooms(p.mul(float(24).div(uLen)).add(s.wzx.sub(0.5).mul(0.30)), ray.add(select(W.TSL.frontFacing, nB.negate(), nB)), nB, HDMG.now, clamp(b.mul(1.4).sub(0.4), 0, 1)).toVar('bkRm'), hole = rk.mul(inv(rm.w)).toVar('bkH');   // build 93：斷面零散幾處看得進艙室；鋪滿會像磚牆
  const aa = px.mul(0.6), a = decks(q, aa).toVar('bkA'), c = decks(q.add(vec2(ray.x.add(ray.z.mul(0.7)), ray.y).mul(0.9)), aa).toVar('bkC');
  const fire = sm(0.80, 0.86, c.y).mul(clamp(b.mul(2.2).sub(c.y.mul(6.0)).add(4.6), 0, 1)), edge = sm(0.56, 0.80, s2.w.mul(0.6).add(s.z.mul(0.5))).mul(b).mul(b), bar = mix(max(a.x, c.x.mul(0.45)), float(0.35), far);
  m.colorNode = vec4(mix(vec3(0.075, 0.070, 0.066).mul(bar).mul(s2.x.mul(0.8).add(0.6)).add(0.004), vec3(0.085, 0.080, 0.075).mul(rm.x).mul(s2.x.mul(0.6).add(0.6)), hole), 1); m.roughnessNode = float(0.85); m.metalnessNode = bar.mul(0.35);
  const g = mix(mix(a.x.mul(edge).mul(1.1).add(inv(a.x).mul(inv(c.x)).mul(fire).mul(sm(0.42, 0.74, s2.w.mul(0.5).add(s2.z.mul(0.5))).mul(0.85).add(0.05))), rm.y.mul(b).mul(0.62).mul(sm(0.40, 0.62, s.w)).add(edge.mul(rm.w).mul(0.5)), hole), b.mul(b).mul(0.20), far).mul(sin(HDMG.now.mul(6.0).add(c.y.mul(40.0))).mul(0.15).add(0.85)).toVar('bkG'), ec = vec3(ember[0], ember[1], ember[2]);
  m.emissiveNode = mix(ec.mul(vec3(1.0, 0.55, 0.5)), mix(ec, vec3(1.0, 0.8, 0.6), 0.18), sm(0.2, 1.0, g)).mul(g).add(vec3(1.0, 0.86, 0.66).mul(rm.z).mul(hole).mul(0.6));
  m.uniforms = { uBurn }; return m;
}
