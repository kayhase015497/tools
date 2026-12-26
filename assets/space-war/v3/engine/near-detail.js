/* near-detail.js — v3 build 70：貼近才長出來的裝甲細節（對應 godot/shaders/near.gdshaderinc，兩邊公式要一起改）
 *
 * 依「一個像素蓋到幾公尺」逐級加結構：大鋼板 → 小板與焊縫 → 板面起伏 → 拉絲紋。全部由著色器即時算，貼多近都不會糊；
 * 遠看時每一級都淡出，外觀與原貼圖相同。概念參考 Matsynth（MPL-2.0）「依像素足跡加細節」的思路，程式與圖樣是本專案自己寫的。
 * style 0＝聯軍鋼板（整齊拼接、細焊縫、貼近才有拉絲紋，不加髒污刮痕）、1＝軍團甲殼（多層鱗片）、2＝黑塔空間站白色陶瓷（極細接縫＋釉面）。取樣一律指定層級，才能放在條件式裡 */
import * as W from 'three/webgpu';
import { Fn, If, Loop, Break, float, int, vec2, vec3, vec4, uniform, varying, positionGeometry, normalGeometry, positionView, normalView, normalMap, texture, materialColor, materialRoughness, materialMetalness, materialEmissive, abs, min, max, floor, fract, smoothstep, mix, select, clamp, dot, cross, normalize, inverseSqrt, fwidth, dFdx, dFdy, log2, sin, length, step } from 'three/tsl';
import { detailTexture } from './cabin-mat.js';

export const NEAR = uniform(1.0);
const nh = Fn(([p0]) => { const p = fract(p0.mul(vec2(0.1031, 0.1137))).toVar(); p.addAssign(dot(p, p.yx.add(33.33))); return fract(p.x.add(p.y).mul(p.x).mul(7.31).add(p.y)); });

/* o＝(明暗倍率, 粗糙度增量, 傾斜 x, 傾斜 y)。鋼板拼接：沿艦身長軸的長條板列，板長交錯 */
export const FLAT = (v) => { const n = float(v); n.isFlat = true; return n; };   // 不錯位的板列（室內牆板）
export function strake(q, w0, h0, g, px, seed, k, seam, o) {
  const vis = smoothstep(h0 * 0.05, h0 * 0.17, px).oneMinus().mul(k).toVar();
  If(vis.greaterThan(0.0), () => {
    const sz = vec2(w0, h0), cy = q.y.div(h0), row = floor(cy).toVar(), cx = seed.isFlat ? q.x.div(w0) : q.x.div(w0).add(nh(vec2(row, seed)).mul(0.5)).add(fract(row.mul(0.5))), id = vec2(floor(cx), row).toVar(), f = vec2(fract(cx), fract(cy)).toVar(), e = min(f, f.oneMinus()).mul(sz).toVar(), d = min(e.x, e.y), w = max(float(g), px.mul(0.6)).toVar();
    const line = smoothstep(w.mul(0.45), w.mul(1.1), d).oneMinus(), lip = smoothstep(w.mul(0.8), w.mul(1.3), d).mul(smoothstep(w.mul(1.3), w.mul(2.6), d).oneMinus()).toVar(), t = lip.mul(seam * 0.6).mul(vis).toVar();   // 先算好：下面兩個分支共用，留在分支裡會有一支讀到 0
    o.x.mulAssign(vis.mul(nh(id.add(seed)).sub(0.5).mul(0.06).sub(line.mul(seam)).add(lip.mul(seam * 0.35))).add(1.0)); o.y.addAssign(vis.mul(nh(id.yx.add(seed)).sub(0.5).mul(0.08).add(line.mul(0.12))));
    o.zw.addAssign(select(e.x.lessThan(e.y), vec2(select(f.x.lessThan(0.5), t.negate(), t), 0.0), vec2(0.0, select(f.y.lessThan(0.5), t.negate(), t))));
  });
}
function steel(q, px, seed, k, o, det) {
  strake(q, 19.0, 6.4, 0.06, px, seed, k, 0.34, o); strake(q, 6.33, 3.2, 0.028, px, seed.add(5.0), k, 0.20, o);
  const bk = smoothstep(0.08, 0.4, px).oneMinus().mul(k).mul(0.018); o.zw.addAssign(vec2(sin(q.x.mul(6.2832 / 1.583)), sin(q.y.mul(6.2832 / 1.6))).mul(bk));   // 肋骨之間的鋼板微微內凹
  const br = smoothstep(0.004, 0.022, px).oneMinus().mul(k).toVar(), L = (f) => max(log2(px.mul(f * 256.0)), 0.0);   // 拉絲紋：沿長軸極細的橫紋，貼近才有
  If(br.greaterThan(0.0), () => { const s = texture(det, vec2(q.x.mul(0.10), q.y.mul(5.3))).level(L(5.3)).x.add(texture(det, vec2(q.x.mul(0.33).add(0.4), q.y.mul(17.0))).level(L(17.0)).x).sub(1.0).mul(0.6).toVar(); o.x.mulAssign(br.mul(s).mul(0.16).add(1.0)); o.y.addAssign(br.mul(s).mul(0.22)); o.w.addAssign(br.mul(s).mul(0.05)); });
}
function scales(q, s, px, seed, k, o) {   // 一層甲殼鱗片（沃羅諾伊邊界）
  const vis = smoothstep(s * 0.08, s * 0.26, px).oneMinus().mul(k).toVar();
  If(vis.greaterThan(0.0), () => {
    const c = q.div(s).toVar(), ip = floor(c).toVar(), fp = c.sub(ip).toVar(), mg = vec2(0.0).toVar(), mr = vec2(0.0).toVar(), md = float(8.0).toVar(), e = float(8.0).toVar(), en = vec2(0.0).toVar(), pt = (g) => vec2(nh(ip.add(g).add(seed)), nh(ip.yx.add(g.yx).add(seed + 9.1))).mul(0.85).sub(fp).add(g);
    for (let j = -1; j <= 1; j++) for (let i = -1; i <= 1; i++) { const g = vec2(i, j), r = pt(g).toVar(), d = dot(r, r).toVar(); If(d.lessThan(md), () => { md.assign(d); mr.assign(r); mg.assign(g); }); }
    Loop({ start: int(0), end: int(25), type: 'int', condition: '<' }, ({ i }) => { const g = mg.add(vec2(float(i.mod(int(5))).sub(2.0), float(i.div(int(5))).sub(2.0))), r = pt(g).toVar(), t = r.sub(mr).toVar(), l2 = dot(t, t); If(l2.greaterThan(1e-5), () => { const nn = normalize(t).toVar(), d = dot(mr.add(r).mul(0.5), nn).toVar(); If(d.lessThan(e), () => { e.assign(d); en.assign(nn); }); }); });
    const g = max(float(0.018), px.div(s).mul(0.8)), line = smoothstep(g.mul(0.5), g.mul(2.0), e).oneMinus(), dome = smoothstep(0.0, 0.34, e).oneMinus(), h = nh(ip.add(mg).add(seed));
    o.x.mulAssign(vis.mul(h.sub(0.5).mul(0.10).sub(line.mul(0.34)).add(dome.mul(0.05))).add(1.0)); o.y.addAssign(vis.mul(h.sub(0.5).mul(0.18).add(line.mul(0.15)))); o.zw.addAssign(en.mul(dome).mul(0.34).mul(vis));
  });
}
/* 室內近景（機庫、艙內）：拉絲紋（f＝橫向密度）與花紋鋼板；對應 near.gdshaderinc 的 brushed／tread */
export function brushed(q, f, px, k, o) {
  const v = smoothstep(0.12 / f, 0.6 / f, px).oneMinus().mul(k).toVar(), det = detailTexture(), L = (g) => max(log2(px.mul(g * 256.0)), 0.0);
  If(v.greaterThan(0.0), () => { const s = texture(det, vec2(q.x.mul(f * 0.018), q.y.mul(f))).level(L(f)).x.add(texture(det, vec2(q.x.mul(f * 0.05).add(0.4), q.y.mul(f * 2.7))).level(L(f * 2.7)).x).sub(1.0).toVar(); o.x.mulAssign(v.mul(s).mul(0.22).add(1.0)); o.y.addAssign(v.mul(s).mul(0.24)); o.w.addAssign(v.mul(s).mul(0.10)); });
}
export function tread(q, px, k, o) {
  const S = 0.075, v = smoothstep(S * 0.10, S * 0.32, px).oneMinus().mul(k).toVar();
  If(v.greaterThan(0.0), () => {
    const c = q.div(S), id = floor(c), f = fract(c).sub(0.5).toVar(), sw = fract(id.x.add(id.y).mul(0.5)).mul(4.0).sub(1.0).toVar(), r = vec2(f.x.add(f.y.mul(sw)), f.y.sub(f.x.mul(sw))).mul(0.7071).toVar(), d = length(r.mul(vec2(2.1, 6.2))).toVar(), h = smoothstep(0.75, 1.0, d).oneMinus().toVar(), e = smoothstep(0.55, 0.85, d).mul(smoothstep(0.9, 1.1, d).oneMinus()).toVar(), g = normalize(r.mul(vec2(4.4, 38.0)).add(1e-5)).toVar();
    o.x.mulAssign(v.mul(h.mul(0.14).sub(e.mul(0.10))).add(1.0)); o.y.subAssign(v.mul(h).mul(0.12)); o.zw.addAssign(vec2(g.x.sub(g.y.mul(sw)), g.y.add(g.x.mul(sw))).mul(0.7071 * 0.30).mul(e).mul(v));
  });
}
/* 室內材質共用：回傳 { st: (明暗, 粗糙, 傾斜 x, y), tilt(v) }；fn(q, px, o) 自己決定要疊哪些結構 */
export function interior(fn, tag) {
  const p = varying(positionGeometry, 'vInP' + tag), n = varying(normalGeometry, 'vInN' + tag), a = abs(n), tY = a.y.greaterThan(a.x).and(a.y.greaterThan(a.z)), tX = a.x.greaterThan(a.z), q0 = select(tY, p.zx, select(tX, p.zy, p.xy)), fw = fwidth(p), px = max(fw.x, max(fw.y, fw.z)).toVar('inPx' + tag);
  const st = Fn(() => { const q = vec2(q0).toVar(), o = vec4(1.0, 0.0, 0.0, 0.0).toVar(); If(px.lessThan(0.7), () => { fn(q, px, o); }); return o; })().toVar('inO' + tag);
  return { st, tilt: select(tY, vec3(st.w, 0.0, st.z), select(tX, vec3(0.0, st.w, st.z), vec3(st.z, st.w, 0.0))) };   // 回傳模型空間的傾斜
}
export function nearize(nm, style, k0, unit) {   // unit：模型 1 單位＝幾公尺
  if (!nm.isNodeMaterial || nm.userData.near) return nm; nm.userData.near = true; const det = detailTexture();
  const p = varying(positionGeometry.mul(unit || 1), 'vNearP'), n = varying(normalGeometry, 'vNearN'), a = abs(n), tY = a.y.greaterThan(a.x).and(a.y.greaterThan(a.z)), tX = a.x.greaterThan(a.z);
  const q0 = select(tY, p.zx, select(tX, p.zy, p.xy)), side0 = select(tY, float(1.0), select(tX, float(2.0), float(3.0))), fw = fwidth(p), px = max(fw.x, max(fw.y, fw.z)).toVar('nearPx'), dq1 = dFdx(p), dq2 = dFdy(p), flat = (v) => select(tY, v.zx, select(tX, v.zy, v.xy));
  const em = nm.emissiveNode || materialEmissive;
  const st = Fn(() => {
    /* 這三個一定要在任何 If 之前先存成變數：TSL 在「第一次用到的地方」才算，若那裡是條件區塊，區塊外就會讀到 0 */
    const q = vec2(q0).toVar(), side = float(side0).toVar(), o = vec4(1.0, 0.0, 0.0, 0.0).toVar(), k = NEAR.mul(k0).mul(smoothstep(0.15, 0.6, max(em.x, max(em.y, em.z))).oneMinus()).toVar();
    If(k.greaterThan(0.001).and(px.lessThan(4.5)), () => {
      if (style === 0) steel(q, px, side, k, o, det);
      else if (style === 2) strake(q, 34.0, 17.0, 0.05, px, side, k.mul(smoothstep(0.2, 0.6, px).oneMinus()), 0.16, o);
      else {
        const w = q.add(sin(q.yx.mul(0.31).add(sin(q.mul(0.17)).mul(1.7))).mul(0.9)).toVar(); scales(w.mul(vec2(0.55, 1.0)), 9.0, px, 1.0, k.mul(0.32), o); scales(w.mul(vec2(0.6, 1.0)).add(5.0), 1.7, px, 6.0, k.mul(0.45), o); scales(q.add(2.0), 0.26, px, 12.0, k.mul(0.4), o); 
        const S = (uvv, f) => texture(det, uvv).level(max(log2(px.mul(f * 256.0)), 0.0)), d0 = S(q.mul(0.045), 0.045), d1 = S(q.mul(0.21).add(0.3), 0.21), d2 = S(q.yx.mul(0.9).add(0.7), 0.9), d3 = S(q.mul(4.1), 4.1);
        const v = (x, y) => smoothstep(x, y, px).oneMinus().mul(k), v0 = v(0.3, 1.2), v1 = v(0.06, 0.25), v2 = v(0.014, 0.06), v3 = v(0.003, 0.013);
        o.x.mulAssign(v0.mul(d0.z.sub(0.5)).mul(0.34).add(v1.mul(d1.w.sub(0.5).mul(0.30).add(d1.y.mul(0.30)))).add(v2.mul(d2.x.sub(0.5).mul(0.26).add(d2.y.mul(0.34)))).add(v3.mul(d3.x.sub(0.5)).mul(0.22)).add(1.0));
        o.y.addAssign(v0.mul(d0.w.sub(0.5)).mul(0.25).add(v1.mul(d1.x.sub(0.5)).mul(0.2)).sub(v1.mul(d1.y).add(v2.mul(d2.y)).mul(0.22)).add(v3.mul(d3.w.sub(0.5)).mul(0.15)));
      }
    });
    return o;
  })().toVar('nearO');
  let base = nm.colorNode || materialColor, rough = nm.roughnessNode || materialRoughness, cer = null;
  if (style === 2) {   // 白色陶瓷：偏白、低彩度的地方，越近底圖斑駁越淡、釉面越明顯
    const c = vec3(base).toVar(), hi = max(c.x, max(c.y, c.z)), lo = min(c.x, min(c.y, c.z)); cer = smoothstep(0.10, 0.28, lo).mul(smoothstep(0.22, 0.45, hi.sub(lo).div(max(hi, 0.01))).oneMinus()).mul(smoothstep(0.3, 2.4, px).oneMinus()).mul(NEAR).mul(k0).toVar('nearCer');
    base = vec4(mix(c, vec3(0.80, 0.81, 0.80).mul(mix(float(1.0), clamp(dot(c, vec3(0.3, 0.59, 0.11)).div(0.55), 0.6, 1.1), 0.35)), cer.mul(0.85)), 1.0); rough = mix(rough, float(0.16), cer); nm.metalnessNode = (nm.metalnessNode || materialMetalness).mul(cer.oneMinus());
  }
  nm.colorNode = base.mul(vec4(vec3(st.x), 1.0)); nm.roughnessNode = clamp(rough.add(st.y), 0.06, 1.0);
  /* 平面座標 (q.x, q.y) 在畫面空間的切線方向（由偏微分求），傾斜就沿這兩個方向；不必知道實例的旋轉 */
  const nv0 = nm.normalNode || (nm.normalMap ? normalMap(texture(nm.normalMap), nm.normalScale ? vec2(nm.normalScale.x, nm.normalScale.y) : vec2(1, 1)) : normalView);
  const nv = cer ? normalize(mix(nv0, normalView, cer.mul(0.85))) : nv0;
  const u1 = flat(dq1), u2 = flat(dq2), e1 = dFdx(positionView), e2 = dFdy(positionView), c1 = cross(e2, normalView), c2 = cross(normalView, e1), T = c1.mul(u1.x).add(c2.mul(u2.x)), B = c1.mul(u1.y).add(c2.mul(u2.y)), im = inverseSqrt(max(max(dot(T, T), dot(B, B)), 1e-20));
  nm.normalNode = normalize(nv.add(T.mul(im).mul(st.z)).add(B.mul(im).mul(st.w))); return nm;
}
