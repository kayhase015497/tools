/* ao.js — v3 build 78：接觸陰影（螢幕空間環境光遮蔽）。只加「縫隙、轉角、零件交接處」的自然暗部，不是髒污。
 * 半解析度計算＋依深度模糊；取樣半徑隨距離放大（機庫約 1 公尺、戰艦約 20 公尺），遠處自動淡出。
 * 做法：McGuire 等人的 Scalable Ambient Obscurance 公式，程式自寫；法線由深度重建，不需要多畫一次場景。
 * r＝主場景、b＝駕駛艙；g、a 存各自的距離給模糊用。退回方式：設定裡關閉（整段不建立）。 */
import * as W from 'three/webgpu';
import { rtt, uniform, uv, vec2, vec3, vec4, float, Fn, Loop, If, clamp, max, min, abs, dot, cross, normalize, select, fract, sqrt, sin, cos, exp, int, smoothstep, oneMinus, perspectiveDepthToViewZ, screenCoordinate, textureSize } from 'three/tsl';
export function createAO(renderer, sp, cp, uCockOn, o) {
  const size = () => { const p = renderer.getPixelRatio(); return [Math.max(2, (o.width * p) >> 1), Math.max(2, (o.height * p) >> 1)]; };
  let [w, h] = size(); const uCotS = uniform(new W.Vector2(1, 1)), uCotC = uniform(new W.Vector2(1, 1)), uTx = uniform(new W.Vector2(1 / w, 1 / h));
  const layer = (ps, cot, kr, rmax, zmax, N, sigma) => {
    const tex = ps.getTextureNode('depth'), lin = (p) => perspectiveDepthToViewZ(tex.sample(p).r, ps._cameraNear, ps._cameraFar).negate(), pos = (p, l) => vec3(p.mul(2.0).sub(1.0).mul(cot).mul(l), l.negate());
    return Fn(() => {
      const zs = vec2(textureSize(tex, int(0))).toVar(), snap = (p) => p.mul(zs).floor().add(0.5).div(zs);   // 對齊深度貼圖的像素中心：位置與深度必須是同一點，否則和視線平行的牆會出現直紋
      const p0 = snap(uv()).toVar(), l0 = lin(p0).toVar(), res = float(1).toVar();
      If(l0.lessThan(zmax), () => {
        const P = pos(p0, l0).toVar(), dx = vec2(zs.x.reciprocal(), 0), dy = vec2(0, zs.y.reciprocal());
        const xa = lin(p0.add(dx)).toVar(), xb = lin(p0.sub(dx)).toVar(), ya = lin(p0.add(dy)).toVar(), yb = lin(p0.sub(dy)).toVar();
        const ex = select(abs(xa.sub(l0)).lessThan(abs(xb.sub(l0))), pos(p0.add(dx), xa).sub(P), P.sub(pos(p0.sub(dx), xb))), ey = select(abs(ya.sub(l0)).lessThan(abs(yb.sub(l0))), pos(p0.add(dy), ya).sub(P), P.sub(pos(p0.sub(dy), yb)));
        const n0 = normalize(cross(ex, ey)).toVar(), n = n0.mul(select(dot(n0, P).greaterThan(0.0), float(-1), float(1))).toVar();   // 法線一律朝向鏡頭
        const r = (ps === sp ? min(l0.mul(kr), rmax) : max(min(l0.mul(kr), rmax), min(l0.mul(0.055), 3.0))).toVar(), ruv = r.div(l0.mul(cot).mul(2.0)).toVar(), bias = max(l0.mul(0.0012), l0.mul(l0).mul(ps === sp ? 2.4e-7 : 3.0e-6)).div(r).add(0.04).toVar();
        const cx = screenCoordinate.xy.floor().mod(4.0).toVar(), a0 = fract(cx.x.mul(5.0).add(cx.y.mul(7.0)).add(cx.x.mul(cx.y).mul(3.0)).div(16.0)).mul(6.28318).toVar(), sum = float(0).toVar(), cnt = float(0).toVar();
        Loop({ start: int(0), end: int(N), type: 'int', condition: '<' }, ({ i }) => {
          const f = float(i).add(0.5).div(N), a = float(i).mul(2.399963).add(a0), q = p0.add(vec2(cos(a), sin(a)).mul(sqrt(f)).mul(ruv)).toVar(), on = select(q.x.greaterThan(0.0).and(q.y.greaterThan(0.0)).and(q.x.lessThan(1.0)).and(q.y.lessThan(1.0)), float(1), float(0)).toVar();   // 畫面外沒有資料：不計，否則邊緣會出現一條條假陰影
          const qs = snap(q).toVar(), v = pos(qs, lin(qs)).sub(P).div(r).toVar(), vv = dot(v, v).toVar(), k = max(oneMinus(vv), 0.0).mul(on).toVar(); cnt.addAssign(on);
          sum.addAssign(k.mul(k).mul(k).mul(max(dot(v, n).sub(bias), 0.0)).div(vv.add(0.012)));
        });
        const far = oneMinus(smoothstep(zmax * 0.55, zmax, l0)), px = smoothstep(1.5, 5.0, ruv.y.div(uTx.y));   // 太遠、或半徑不到幾個像素時淡出，避免閃爍
        res.assign(clamp(oneMinus(sum.mul(sigma * 5).div(max(cnt, 5.0)).mul(far).mul(px)), 0.0, 1.0));
      });
      return vec2(res, min(l0, 60000.0));
    })();
  };
  const A = layer(sp, uCotS, 0.075, 42, 3200, 14, 2.0), C = layer(cp, uCotC, 0.13, 0.16, 420, 12, 1.3)   /* 近身場景＝座艙（公分級）＋機庫、發射軌道（公尺級） */;
  const raw = rtt(Fn(() => { const c = vec2(1, 0).toVar(); If(uCockOn.greaterThan(0.5), () => { c.assign(C); }); return vec4(A, c); })(), w, h);
  const blur = rtt(Fn(() => {
    const p = uv(), c = raw.sample(p).toVar(), s = vec2(0).toVar(), ws = vec2(0).toVar();
    for (let y = -1; y <= 2; y++) for (let x = -1; x <= 2; x++) { const t = raw.sample(p.add(vec2(x, y).mul(uTx))).toVar(), wg = exp(vec2(abs(t.g.sub(c.g)).div(c.g.mul(0.012).add(0.02)), abs(t.a.sub(c.a)).div(c.a.mul(0.03).add(0.002))).negate()); s.addAssign(vec2(t.r, t.b).mul(wg)); ws.addAssign(wg); }
    const q = s.div(ws.max(1e-4)); return vec4(q.x, q.y, 0, 1);
  })(), w, h);
  for (const t of [raw, blur]) { t.renderTarget.depthBuffer = false; if (t === raw) t.renderTarget.texture.minFilter = t.renderTarget.texture.magFilter = W.NearestFilter; }
  const cot = (u, cam) => u.value.set(1 / cam.projectionMatrix.elements[0], 1 / cam.projectionMatrix.elements[5]);
  return { node: blur, update(cam, ccam) { cot(uCotS, cam); cot(uCotC, ccam); }, setSize(W_, H_) { o.width = W_; o.height = H_; [w, h] = size(); raw.setSize(w, h); blur.setSize(w, h); uTx.value.set(1 / w, 1 / h); }, dispose() { raw.renderTarget.dispose(); blur.renderTarget.dispose(); } };
}
