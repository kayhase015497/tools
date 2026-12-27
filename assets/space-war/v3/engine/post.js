/* post.js — v2 後處理管線（TSL RenderPipeline）
 *
 *   主場景 → 駕駛艙疊層 → 泛光 → 電影感（體積光＋橫向拉絲光＋鏡頭鬼影，1/4 解析度）→ 最終合成
 *   最終合成：色差 → ACES → 色彩分級 → 暈邊 → 受傷紅暈 → 底片顆粒 → sRGB 編碼
 *
 * 介面與 v1 的 FPVPost.create 相同（battle-render 幾乎不用改）：
 *   post.composer.render() / post.cockpit.enabled / post.bloom.enabled / post.cinema.enabled / post.cinema.u.* / post.u.* / post.setSize(W,H)
 */
import { fxaa } from 'three/addons/tsl/display/FXAANode.js';
import * as W from 'three/webgpu';
import { pass, rtt, uniform, uv, vec2, vec3, vec4, float, Fn, Loop, mix, smoothstep, clamp, max, min, abs, exp, dot, length, pow, step, fract, select, oneMinus, viewportSize, luminance, If, perspectiveDepthToViewZ } from 'three/tsl';
import { createAO } from './ao.js';
import { bloom as bloomNode } from 'three/addons/tsl/display/BloomNode.js';

const LUMW = vec3(0.3, 0.55, 0.15);
const aces = Fn(([x]) => { const a = 2.51, b = 0.03, c = 2.43, d = 0.59, e = 0.14; return clamp(x.mul(x.mul(a).add(b)).div(x.mul(x.mul(c).add(d)).add(e)), 0.0, 1.0); });
const enc = Fn(([c_]) => { const c = max(c_, 0.0); return mix(c.mul(12.92), pow(c, vec3(1.0 / 2.4)).mul(1.055).sub(0.055), step(0.0031308, c)); });
const hash = Fn(([p_]) => { const p = fract(p_.mul(vec2(443.897, 441.423))).toVar(); p.addAssign(dot(p, p.yx.add(19.19))); return fract(p.x.add(p.y).mul(p.x)); });

export function createPost(renderer, scene, camera, cockScene, cockCam, o) {
  o = o || {};
  const u = {
    uTime: uniform(0), uExposure: uniform(1.0), uCA: uniform(0.0011), uVig: uniform(0.42), uGrain: uniform(0.03), uSpeed: uniform(0), uHurt: uniform(0), uSat: uniform(1.12), uContrast: uniform(1.07), uGradeK: uniform(0), uGradeTint: uniform(new W.Vector3(1, 1, 1)), uCinema: uniform(o.cinema ? 1 : 0), uDof: uniform(0), uFocus: uniform(1000)
  };
  const uCockOn = uniform(1);
  // v3 build 9：爆炸衝擊波的畫面扭曲（4 槽）：(螢幕 x, y, 半徑, 強度)
  const shocks = [0, 1, 2, 3].map(() => uniform(new W.Vector4(0, 0, 0, 0))), uAsp = uniform(1.7);
  const warp = (p) => {
    let q = p; for (const sh of shocks) {
      const dv = p.sub(sh.xy).mul(vec2(uAsp, 1.0)), r = length(dv), band = exp(pow(r.sub(sh.z).div(0.028), 2.0).negate());
      q = q.sub(dv.div(max(r, 1e-4)).mul(band).mul(sh.w).div(vec2(uAsp, 1.0)));
    } return q;
  };
  const sp = pass(scene, camera, { samples: o.samples || 0 }), cp = pass(cockScene, cockCam);
  const cpUpdate = cp.updateBefore.bind(cp), _cc = new W.Color(); cp.updateBefore = (f) => {   // 不在座艙時完全不畫近身場景
    if (!(uCockOn.value > 0)) return; const r = f.renderer; r.getClearColor(_cc); const al = r.getClearAlpha();
    r.setClearColor(0x000000, 0); cpUpdate(f); r.setClearColor(_cc, al);   // 泛光／FXAA 會把清除色改成不透明黑，必須在這裡強制透明，否則座艙外全黑（build 30 的錯誤）
  };
  const sceneTex = sp.getTextureNode('output'), cockTex = cp.getTextureNode('output');
  const baseAt = (uvN) => { const s = sceneTex.sample(uvN), c = cockTex.sample(uvN); return s.rgb.mul(oneMinus(c.a.mul(uCockOn))).add(c.rgb.mul(uCockOn)); };

  // v3 build 78：接觸陰影。只壓環境光為主的區域：亮處（自發光、火光、航母裂紋）與煙霧覆蓋的地方不壓
  const uAO = uniform(o.aoK != null ? o.aoK : 0.85), ao = o.ao && !o.samples ? createAO(renderer, sp, cp, uCockOn, { width: o.width || innerWidth, height: o.height || innerHeight }) : null;
  const aoAt = (p) => { if (!ao) return null; const t = ao.node.sample(p), s = sceneTex.sample(p), c = cockTex.sample(p), k = (v, col, m) => mix(float(1), v, uAO.mul(m).mul(oneMinus(smoothstep(1.4, 4.5, dot(col, LUMW)))).mul(oneMinus(smoothstep(0.8, 1.7, max(col.r, max(col.g, col.b)).sub(min(col.r, min(col.g, col.b))))))); return vec2(k(t.x, s.rgb, clamp(s.a, 0.0, 1.0)), k(t.y, c.rgb.div(max(c.a, 0.05)), float(1))).toVar(); };

  // ── 泛光：v1 的泛光暫存是 8-bit（亮度夾在 0~1），先沿用 → 階段 C 再改成 HDR ──
  const bThr = uniform(o.threshold != null ? o.threshold : 0.9);
  let bloomPass = null, bloomTexNode = vec3(0);
  if (o.bloom !== false) {
    const b0 = baseAt(uv()), lum = dot(b0, LUMW);
    if (o.hdrBloom) {   // HDR 泛光：直接用場景的 HDR 色彩做高亮篩選（threshold 為線性亮度），爆炸與光束的「超過 1.0」的能量會真的暈開
      bloomPass = bloomNode(vec4(b0, 1.0), o.strength != null ? o.strength : 0.5, o.radius != null ? o.radius : 0.6, o.threshold != null ? o.threshold : 1.0);
    } else {
    const bright = b0.mul(smoothstep(bThr, bThr.add(0.01), lum)).min(1.0);
    bloomPass = bloomNode(vec4(bright, 1.0), o.strength != null ? o.strength : 0.75, o.radius != null ? o.radius : 0.7, 0.0);
    }
    bloomTexNode = bloomPass.rgb;
  }
  const bloomStrength = bloomPass ? bloomPass.strength : null;

  // ── 電影感：全部在 1/4 解析度的小圖上算，最後以雙線性放大疊回 ──
  const cu = { uLight: uniform(new W.Vector2(0.5, 0.5)), uInt: uniform(0), uStreak: uniform(o.streak || 0), uGhost: uniform(o.ghost || 0), uThrG: uniform(4.5), uThrS: uniform(2.6), uThrR: uniform(1.3), uTint: uniform(new W.Vector3(1.0, 0.35, 0.5)) };
  let small = null, cinRtt = null, cinNode = vec3(0);
  const useStreak = (o.streak || 0) > 0, useGhost = (o.ghost || 0) > 0;   // 兩者預設 0＝不編譯、不執行
  const cinemaState = { enabled: !!o.cinema, u: cu };
  if (o.cinema) {
    const px = renderer.getPixelRatio(), qw = Math.max(1, ((o.width || innerWidth) * px / 4) | 0), qh = Math.max(1, ((o.height || innerHeight) * px / 4) | 0);
    small = rtt(Fn(() => { const t = vec2(1.5).div(viewportSize); const g = (a, b) => baseAt(uv().add(vec2(a, b).mul(t))); return vec4(min(g(-1, -1).add(g(1, -1)).add(g(-1, 1)).add(g(1, 1)).mul(0.25), 40.0), 1.0); })(), qw, qh);
    const bt = (uvN, t) => { const c = small.sample(uvN).rgb, l = dot(c, LUMW); return c.mul(smoothstep(t, t.add(2.0), l)); };
    const aspect = uniform((o.width || innerWidth) / (o.height || innerHeight)), texS = uniform(new W.Vector2(1 / qw, 1 / qh));
    cinemaState.texS = texS; cinemaState.aspect = aspect;
    const cin = Fn(() => {
      const add = vec3(0).toVar(), vUv = uv();
      // 體積光：朝光源方向做徑向取樣
      const d = cu.uLight.sub(vUv), dist = length(d), stp = d.div(28.0).mul(0.92), p = vUv.toVar(), w = float(1.0).toVar(), acc = vec3(0).toVar();
      Loop(28, () => { p.addAssign(stp); acc.addAssign(bt(p, cu.uThrR).mul(w)); w.mulAssign(0.93); });
      add.addAssign(cu.uTint.mul(dot(acc.div(28.0), LUMW)).mul(2.2).mul(cu.uInt).mul(exp(dist.mul(-1.6))));
      if (useStreak) {   // 藍色橫向拉絲光（預設關閉：會在畫面上留下大片模糊光團）
        const s = vec3(0).toVar(), ws = float(0).toVar();
        Loop({ start: -12, end: 13, type: 'int', condition: '<' }, ({ i }) => { const f = float(i), wg = exp(abs(f).mul(-0.2)); s.addAssign(bt(vUv.add(vec2(f.mul(texS.x).mul(1.5), 0.0)), cu.uThrS).mul(wg)); ws.addAssign(wg); });
        s.divAssign(ws); add.addAssign(vec3(0.35, 0.6, 1.0).mul(dot(s, LUMW)).add(s.mul(0.35)).mul(cu.uStreak).mul(2.2));
      }
      if (useGhost) {   // 鏡頭鬼影（預設關閉：看起來像座艙玻璃上的反光，非常擋畫面）
        const c = vUv.sub(0.5), g = vec3(0).toVar();
        const cols = [vec3(0.5, 0.7, 1.0), vec3(1.0, 0.5, 0.45), vec3(0.5, 1.0, 0.7)];
        for (let i = 1; i <= 3; i++) { const uvg = vec2(0.5).add(c.mul(-0.4 * i)), edge = smoothstep(0.55, 0.15, length(uvg.sub(0.5).mul(vec2(aspect, 1.0)))); g.addAssign(bt(uvg, cu.uThrG).mul(cols[i - 1]).mul(edge).mul(0.55 / i)); }
        add.addAssign(g.mul(cu.uGhost).mul(1.4));
      }
      return vec4(add, 1.0);
    })();
    cinRtt = rtt(cin, qw, qh); cinNode = cinRtt.rgb;
    cinemaState.rtts = [small, cinRtt];
  }

  // ── 最終合成 ──
  const rp = new W.RenderPipeline(renderer); rp.outputColorTransform = false;
  const finalNode = Fn(() => {
    const vUv = warp(uv()), c = vUv.sub(0.5), r2 = dot(c, c), ca = u.uCA.mul(float(0.35).add(r2.mul(3.2))).mul(float(1.0).add(u.uHurt.mul(2.5)));
    const aoF = aoAt(vUv), at = (p) => { if (!aoF) return baseAt(p); const s = sceneTex.sample(p), k = cockTex.sample(p); return s.rgb.mul(aoF.x).mul(oneMinus(k.a.mul(uCockOn))).add(k.rgb.mul(aoF.y).mul(uCockOn)); };
    const acc = vec3(at(vUv.sub(c.mul(ca))).r, at(vUv).g, at(vUv.add(c.mul(ca))).b).toVar();
    // v3 build 47：電影鏡頭的淺景深（只有 DIR 播放時才取樣）
    If(u.uDof.greaterThan(0.01), () => {
      const z = max(perspectiveDepthToViewZ(sp.getTextureNode('depth').sample(vUv), sp._cameraNear, sp._cameraFar).negate(), 1.0), coc = clamp(abs(z.sub(u.uFocus)).div(z.max(u.uFocus)).sub(0.25), 0.0, 1.0).mul(u.uDof).mul(0.0075), s = vec3(0).toVar();
      for (let i = 0; i < 14; i++) { const a = i * 2.39996, q = Math.sqrt((i + 0.5) / 14); s.addAssign(baseAt(vUv.add(vec2(Math.cos(a) * q, Math.sin(a) * q).mul(vec2(coc.div(uAsp), coc))))); }
      acc.assign(mix(acc, s.div(14.0), smoothstep(0.0003, 0.0012, coc)));
    });
    acc.addAssign(bloomTexNode); if (o.cinema) acc.addAssign(cinNode.mul(u.uCinema));
    const col = aces(acc.mul(u.uExposure)).toVar(), l = dot(col, vec3(0.2126, 0.7152, 0.0722));
    col.assign(mix(col, col.mul(vec3(0.90, 1.0, 1.12)), oneMinus(smoothstep(0.0, 0.45, l))));
    col.assign(mix(col, col.mul(vec3(1.07, 1.0, 0.92)), smoothstep(0.45, 1.0, l)));
    col.assign(mix(vec3(l), col, u.uSat));
    col.assign(mix(col, col.mul(u.uGradeTint), u.uGradeK));   // 劇情分段調色
    col.assign(col.sub(0.5).mul(u.uContrast).add(0.5));
    const rr = length(c).mul(1.28);
    col.mulAssign(oneMinus(u.uVig.mul(smoothstep(0.3, 1.0, rr))));
    col.addAssign(vec3(0.30, 0.02, 0.04).mul(u.uHurt).mul(smoothstep(0.3, 1.0, rr)));
    col.addAssign(hash(vUv.mul(viewportSize).add(fract(u.uTime).mul(91.7))).sub(0.5).mul(u.uGrain));
    if (ao && o.aoView) { const t = ao.node.sample(uv()); return vec4(vec3(mix(t.x, t.y, cockTex.sample(uv()).a.mul(uCockOn))), 1.0); }   // ?aov=1：只看陰影圖（除錯用）
    return vec4(enc(col), 1.0);
  })();
  rp.outputNode = o.fxaa ? fxaa(finalNode) : finalNode;   // v3 build 30：後製反鋸齒，取代耗效能的 4× MSAA

  const post = {
    shocks, uAsp,
    setScale(v) { sp.setResolutionScale(v); cp.setResolutionScale(Math.max(v, 0.75)); },   // 動態解析度：只縮 3D 場景，最終合成與 HUD 維持全解析度
    composer: { render() { if (ao) ao.update(camera, cockCam); rp.render(); } }, uAO, ao, dispose() { if (ao) ao.dispose(); },
    bloom: { get enabled() { return bloomStrength ? bloomStrength.value > 0 : false; }, set enabled(v) { if (bloomStrength) bloomStrength.value = v ? (o.strength != null ? o.strength : 0.75) : 0; } },
    cockpit: { get enabled() { return uCockOn.value > 0; }, set enabled(v) { uCockOn.value = v ? 1 : 0; } },
    cinema: { get enabled() { return cinemaState.enabled; }, set enabled(v) { cinemaState.enabled = v; u.uCinema.value = v ? 1 : 0; }, u: cu },
    final: { uniforms: u }, u,
    setSize(Wd, Hd) {
      if (ao) ao.setSize(Wd, Hd);
      if (!small) return; const pr = renderer.getPixelRatio(), qw = Math.max(1, (Wd * pr / 4) | 0), qh = Math.max(1, (Hd * pr / 4) | 0);
      cinemaState.rtts.forEach((t) => t.setSize(qw, qh)); cinemaState.texS.value.set(1 / qw, 1 / qh); cinemaState.aspect.value = Wd / Hd;
    }
  };
  if (!o.cinema) post.cinema = null;
  return post;
}
