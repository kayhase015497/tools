/* cabin-mat.js — v3 build 35：近身場景的材質（座艙、手套、機庫）
 *
 * 模型只帶頂點色（R＝環境遮蔽、G＝磨損邊、B＝每件隨機值），漆面顆粒、刮痕、污漬、露出的金屬邊由著色器用
 * 一張執行期產生的 256² 無縫雜訊圖做三平面投影計算：貼再近都不會糊，也沒有貼圖下載量。 */
import * as W from 'three/webgpu';
import { Fn, float, vec2, vec3, vec4, uniform, attribute, texture, uv, positionGeometry, normalGeometry, abs, pow, dot, mix, smoothstep, clamp, max, sin, fract, step, bumpMap, time, exp, oneMinus, positionWorld, cameraPosition, normalWorld, normalize, length, positionLocal, normalView, modelNormalMatrix } from 'three/tsl';
import { fbm2 } from './tsl-lib.js';
import { FLAT, strake, brushed, tread, interior } from './near-detail.js';

let _tex = null;
export function detailTexture() {   // R 細顆粒｜G 刮痕｜B 污漬（低頻）｜A 中頻
  if (_tex) return _tex; const N = 256, D = new Uint8Array(N * N * 4); let s = 12345; const rnd = () => ((s = (s * 16807) % 2147483647) / 2147483647);
  const lat = (n) => { const a = new Float32Array(n * n); for (let i = 0; i < a.length; i++) a[i] = rnd(); return (x, y) => { x *= n / N; y *= n / N; const xi = x | 0, yi = y | 0; let fx = x - xi, fy = y - yi; fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy); const g = (i, j) => a[(j % n) * n + (i % n)]; return (g(xi, yi) * (1 - fx) + g(xi + 1, yi) * fx) * (1 - fy) + (g(xi, yi + 1) * (1 - fx) + g(xi + 1, yi + 1) * fx) * fy; }; };
  const L4 = lat(4), L8 = lat(8), L16 = lat(16), L32 = lat(32), L64 = lat(64), L128 = lat(128), scr = new Float32Array(N * N);
  for (let k = 0; k < 260; k++) { let x = rnd() * N, y = rnd() * N; const a = rnd() < 0.7 ? rnd() * 0.5 - 0.25 : rnd() * 6.28, len = 8 + rnd() * rnd() * 90, v = 0.25 + rnd() * 0.75; for (let i = 0; i < len; i++) { x += Math.cos(a); y += Math.sin(a); const q = ((y | 0) & 255) * N + ((x | 0) & 255); scr[q] = Math.max(scr[q], v * Math.sin(i / len * 3.14)); } }
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) { const i = (y * N + x) * 4; D[i] = 255 * (L128(x, y) * 0.55 + L64(x, y) * 0.45); D[i + 1] = 255 * scr[y * N + x]; D[i + 2] = 255 * (L4(x, y) * 0.5 + L8(x, y) * 0.3 + L16(x, y) * 0.2); D[i + 3] = 255 * (L16(x, y) * 0.4 + L32(x, y) * 0.35 + L64(x, y) * 0.25); }
  _tex = new W.DataTexture(D, N, N, W.RGBAFormat); _tex.wrapS = _tex.wrapT = W.RepeatWrapping; _tex.magFilter = W.LinearFilter; _tex.minFilter = W.LinearMipmapLinearFilter; _tex.generateMipmaps = true; _tex.anisotropy = 4; _tex.needsUpdate = true; return _tex;
}
const tri = (scale) => { const t = detailTexture(), p = positionGeometry.mul(scale), n = pow(abs(normalGeometry), vec3(4.0)), w = n.div(max(dot(n, vec3(1.0)), 1e-4)); return texture(t, p.zy).mul(w.x).add(texture(t, p.xz).mul(w.y)).add(texture(t, p.xy).mul(w.z)); };

/* 全域參數：強調色（星槎青／IPC 橘）、通電程度、警示、受損 */
export const CABU = { accent: uniform(new W.Vector3(0.16, 0.82, 1.0)), power: uniform(1), alarm: uniform(0), damage: uniform(0), tint: uniform(new W.Vector3(1, 1, 1)) };
// 名稱: [r,g,b, 粗糙, 金屬, 磨損強度, 細節尺度]
const P = {
  c_paint: [0.034, 0.039, 0.054, 0.50, 0.30, 1.0, 2.2], c_panel: [0.095, 0.107, 0.135, 0.44, 0.45, 0.8, 2.2], c_ivory: [0.60, 0.57, 0.50, 0.40, 0.05, 0.7, 2.2], c_gold: [0.60, 0.37, 0.11, 0.30, 1.0, 0.3, 3],
  c_rubber: [0.013, 0.013, 0.015, 0.74, 0.0, 0.0, 5], c_fabric: [0.040, 0.046, 0.064, 0.93, 0.0, 0.0, 6], c_metal: [0.42, 0.43, 0.46, 0.30, 1.0, 0.2, 4], c_btn: [0.30, 0.31, 0.33, 0.48, 0.0, 0.5, 6], c_red: [0.42, 0.018, 0.014, 0.42, 0.0, 0.7, 4],
  g_armor: [0.165, 0.190, 0.160, 0.52, 0.08, 0.22, 7], g_plate: [0.060, 0.066, 0.076, 0.46, 0.25, 0.22, 7], g_under: [0.030, 0.032, 0.038, 0.80, 0.0, 0.0, 9],
  h_wall: [0.5, 0.53, 0.58, 0.42, 0.08, 0.15, 0.16], h_wall2: [0.3, 0.32, 0.36, 0.46, 0.1, 0.1, 0.16], h_white: [0.66, 0.68, 0.71, 0.36, 0.05, 0.15, 0.3], h_navy: [0.1, 0.132, 0.22, 0.46, 0.25, 0.2, 0.16], h_navy2: [0.06, 0.104, 0.19, 0.6, 0.05, 0.1, 0.3], h_teal: [0.035, 0.17, 0.23, 0.4, 0.2, 0.2, 0.3], h_teal2: [0.08, 0.216, 0.288, 0.58, 0.05, 0.1, 0.3], h_orange: [0.4, 0.18, 0.06, 0.45, 0.2, 0.1, 0.3], h_orange2: [0.225, 0.112, 0.054, 0.5, 0.1, 0.1, 0.16], h_leaf: [0.07, 0.23, 0.05, 0.55, 0.0, 0.0, 0.5], h_leafr: [0.34, 0.05, 0.12, 0.55, 0.0, 0.0, 0.5], h_dark: [0.093, 0.102, 0.128, 0.48, 0.45, 0.7, 0.2], h_floor: [0.14, 0.154, 0.188, 0.5, 0.35, 0.6, 0.12], h_gold: [0.46, 0.27, 0.085, 0.36, 0.9, 0.4, 0.3], h_metal: [0.34, 0.35, 0.38, 0.36, 1.0, 0.3, 0.3], h_hazard: [0.50, 0.27, 0.025, 0.55, 0.0, 0.8, 0.25]
};
const cache = new Map();
export function cabinMat(name, o) {
  o = o || {}; const key = name + (o.skin ? 's' : ''); if (cache.has(key)) return cache.get(key); let m;
  const vc = attribute('color', 'vec4'), ao = vc.x, wearV = vc.y, rv = vc.z;
  if (name === 'c_neon' || name === 'c_warn' || name === 'h_neon') {
    m = new W.MeshBasicNodeMaterial({ fog: false }); m.toneMapped = false;
    m.colorNode = name === 'c_warn' ? mix(vec3(0.05, 0.02, 0.005), vec3(2.6, 0.85, 0.12), CABU.alarm.mul(float(0.55).add(sin(time.mul(9.0).add(rv.mul(3.0))).mul(0.45)))) : CABU.accent.mul(CABU.power).mul(float(1.5).sub(CABU.damage.mul(step(0.5, fract(time.mul(7.3).add(rv.mul(5.0))))).mul(1.1)));
  } else if (name === 'c_screen') {   // 側面小螢幕：會捲動的讀數線條
    m = new W.MeshBasicNodeMaterial({ fog: false }); m.toneMapped = false; const u = uv(), row = u.y.mul(7.0).floor(), len = fract(sin(row.mul(12.98).add(time.mul(0.6).floor().mul(0.37))).mul(437.5)), bar = step(u.x, len.mul(0.8).add(0.1)).mul(step(0.25, fract(u.y.mul(7.0)))).mul(step(0.04, u.x));
    m.colorNode = mix(vec3(0.004, 0.012, 0.016), CABU.accent.mul(0.55), bar.mul(0.8)).mul(CABU.power);
  } else if (name === 'c_decal' || name === 'h_decal') {
    m = new W.MeshStandardNodeMaterial({ transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 }); const t = new W.TextureLoader().load(new URL('../tex/decals.png', import.meta.url).href); t.flipY = false; t.anisotropy = 8;
    const a = texture(t, uv()).a, wear = smoothstep(0.16, 0.34, tri(name === 'h_decal' ? 0.4 : 9).a); m.colorNode = name === 'h_decal' ? vec3(0.42, 0.42, 0.44) : vec3(0.55, 0.56, 0.58); m.opacityNode = a.mul(wear).mul(0.85); m.roughness = 0.6; m.metalness = 0;
  } else {
    const q = P[name] || P.c_paint, metalBase = q[4], d = tri(q[6]), dust = tri(q[6] * 0.31);
    m = new W.MeshStandardNodeMaterial(); const base = vec3(q[0], q[1], q[2]).mul(name === 'c_paint' || name === 'c_panel' ? CABU.tint : vec3(1));
    const chip = q[5] > 0 ? smoothstep(0.52, 0.62, wearV.mul(0.42 * Math.min(1, q[5]) + 0.1).add(d.w.mul(0.62)).add(wearV.mul(0.02))).mul(wearV) : float(0), scratch = d.y.mul(q[5] > 0 ? 0.14 : 0.0).mul(smoothstep(0.35, 0.7, dust.z)), bare = clamp(chip.mul(0.45).add(scratch.mul(0.45)), 0, 1).mul(metalBase >= 1 ? 0.0 : 1.0);
    let col = base.mul(float(0.82).add(rv.mul(0.22)).add(dust.z.sub(0.5).mul(0.10)).add(d.x.sub(0.5).mul(0.07)));   // build 71：乾淨許多，只在常碰的稜角留一點磨亮
    const br = name === 'c_metal' || name === 'c_gold' ? 1.0 : name === 'g_plate' ? 0.35 : 0, pl = name === 'c_paint' || name === 'c_panel' || name === 'c_ivory' ? 1.0 : 0; let inn = null;
    if ((br || pl) && !o.skin) { inn = interior((nq, px, O) => { if (br) brushed(nq, 95.0, px, br, O); if (pl) { strake(nq, 0.36, 0.24, 0.0009, px, FLAT(3.0), float(1.0), 0.22, O); } }, 'C'); col = col.mul(inn.st.x); }
    let bump = null;
    if (name === 'c_fabric' || name === 'g_under') { const g = uniform(name === 'c_fabric' ? 900 : 1500), pw = positionGeometry.mul(g), wv = sin(pw.x.add(pw.y)).mul(sin(pw.z.sub(pw.y))); col = col.mul(float(0.85).add(wv.mul(0.18))); }
    m.colorNode = mix(col, vec3(0.30, 0.31, 0.33), bare).mul(mix(float(0.42), float(1), ao));
    m.roughnessNode = clamp(float(q[3]).add(dust.z.sub(0.5).mul(0.12)).add(d.x.sub(0.5).mul(0.07)).sub(bare.mul(0.12)).add(inn ? inn.st.y : float(0)), 0.12, 1.0); if (inn) m.normalNode = normalize(normalView.add(modelNormalMatrix.mul(inn.tilt))); m.metalnessNode = mix(float(metalBase), float(1.0), bare); m.aoNode = ao;
    if (window.SW2.envTex) { m.envMap = window.SW2.envTex; m.envMapIntensity = o.env != null ? o.env : name[0] === 'h' ? 0.12 : 0.55; }
  }
  m.name = name; m.vertexColors = false; cache.set(key, m); return m;
}
/* 螢幕：畫布貼圖直接當發光面，加掃描線與邊緣暗角 */
export function screenMat(canvasTex) {
  const m = new W.MeshBasicNodeMaterial({ fog: false }); m.toneMapped = false; const u = uv(), c = texture(canvasTex, u).rgb, e = u.sub(0.5), vg = oneMinus(dot(e, e).mul(0.7));
  const nz = fract(sin(dot(u.mul(vec2(91.7, 57.3)).add(time.mul(3.1).floor()), vec2(12.9898, 78.233))).mul(43758.5)), glitch = CABU.damage.mul(step(0.93, fract(time.mul(1.7).add(u.y.mul(2.0).floor().mul(0.31)))));
  m.colorNode = c.mul(1.25).add(vec3(0.004, 0.010, 0.014)).mul(float(0.93).add(sin(u.y.mul(700.0)).mul(0.07))).mul(vg).mul(CABU.power).mul(oneMinus(glitch.mul(0.7))).add(CABU.accent.mul(nz.mul(glitch).mul(0.35))); return m;
}

/* ── v3 build 37：近身場景的疊加混色。近身緩衝是「預乘 alpha」：加色材質只能加顏色、不能動 alpha，否則會擋掉後面的戰場 ── */
export function additive(m) { m.transparent = true; m.depthWrite = false; m.blending = W.CustomBlending; m.blendEquation = W.AddEquation; m.blendSrc = W.OneFactor; m.blendDst = W.OneFactor; m.blendSrcAlpha = W.ZeroFactor; m.blendDstAlpha = W.OneFactor; return m; }
/* 挖洞：把近身緩衝清成透明，露出後面真正的太空 */
export function holeMat() { const m = new W.MeshBasicNodeMaterial({ side: W.DoubleSide, fog: false }); m.colorNode = vec3(0); m.opacityNode = float(0); m.transparent = true; m.blending = W.NoBlending; m.depthWrite = true; return m; }
export function tornMat() {   // 撕裂的金屬：內緣燒紅，往外很快冷卻成焦黑
  const m = new W.MeshStandardNodeMaterial({ side: W.DoubleSide }), uHeat = uniform(1), k = attribute('aGlow', 'float'), d = tri(6), h = clamp(k.mul(0.75).add(d.w.sub(0.5).mul(0.9)).mul(uHeat), 0, 1); m.colorNode = vec3(0.05, 0.05, 0.055).mul(float(0.5).add(d.w)); m.roughness = 0.55; m.metalness = 0.7;
  m.emissiveNode = mix(vec3(0.9, 0.10, 0.01), vec3(3.2, 1.5, 0.45), h).mul(pow(h, 2.2)); m.uniforms = { uHeat }; return m;
}
/* 艙罩玻璃：平常幾乎看不見；逆光時才顯現刮痕與髒污，邊緣有淡淡反光；受損時出現裂紋 */
export function canopyGlass(crackTex) {
  const m = additive(new W.MeshBasicNodeMaterial({ side: W.DoubleSide, fog: false })); m.toneMapped = false; const u = { uSun: uniform(new W.Vector3(0, 1, 0)), uSunK: uniform(1), uCrack: uniform(0), uFlash: uniform(new W.Vector3(0, 0, 0)) };
  const v = normalize(positionWorld.sub(cameraPosition)), t = detailTexture(), d = texture(t, uv().mul(vec2(5.0, 3.0))), d2 = texture(t, uv().mul(vec2(1.7, 1.1))), s = max(dot(v, normalize(u.uSun)), 0.0), glint = pow(s, 40.0).mul(0.9).add(pow(s, 7.0).mul(0.16)).mul(u.uSunK);
  const off = smoothstep(0.10, 0.55, length(v.xy)), dirt = d.y.mul(0.9).add(pow(d2.z, 3.0).mul(0.5)), f = pow(oneMinus(abs(dot(normalize(normalWorld), v))), 4.0);
  const cr = texture(crackTex, uv()).r, crack = smoothstep(oneMinus(u.uCrack.mul(0.95)), oneMinus(u.uCrack.mul(0.95)).add(0.08), cr).mul(step(0.01, u.uCrack));
  m.colorNode = vec4(vec3(1.0, 0.93, 0.82).mul(dirt.mul(glint).mul(mix(float(0.35), float(1.0), off))).add(vec3(0.05, 0.09, 0.13).mul(f).mul(0.8)).add(CABU.accent.mul(f).mul(0.05).mul(CABU.power)).add(vec3(0.55, 0.65, 0.75).mul(crack).mul(float(0.10).add(glint.mul(1.6)))).add(u.uFlash.mul(dirt.mul(0.35).add(crack.mul(0.8)))), 1.0); m.uniforms = u; return m;
}
export function crackTexture() {   // 亮度＝裂紋出現的先後（越亮越早出現）
  const c = document.createElement('canvas'); c.width = 1024; c.height = 512; const g = c.getContext('2d'); g.fillStyle = '#000'; g.fillRect(0, 0, 1024, 512); let s = 77; const r = () => ((s = (s * 16807) % 2147483647) / 2147483647); g.lineCap = 'round';
  for (const [cx, cy, R, b0] of [[250, 170, 330, 255], [800, 300, 260, 190], [560, 80, 200, 130]]) {
    const n = 15, an = []; for (let i = 0; i < n; i++) an.push(i / n * 6.283 + (r() - .5) * .3); const pts = an.map((a) => { const o = [[cx, cy]]; let x = cx, y = cy, q = a; const L = R * (.4 + r() * .6); for (let k = 0; k < 9; k++) { q += (r() - .5) * .5; x += Math.cos(q) * L / 9; y += Math.sin(q) * L / 9; o.push([x, y]); } return o; });
    pts.forEach((p) => { for (let k = 1; k < p.length; k++) { const b = Math.max(40, b0 * (1 - k / 13)) | 0; g.strokeStyle = `rgb(${b},${b},${b})`; g.lineWidth = Math.max(.7, 2.6 - k * .22); g.beginPath(); g.moveTo(...p[k - 1]); g.lineTo(...p[k]); g.stroke(); } });
    for (let k = 1; k < 5; k++) for (let i = 0; i < n; i++) if (r() < .72 - k * .1) { const a = pts[i][k], d = pts[(i + 1) % n][k], b = (b0 * (.9 - k * .13)) | 0; g.strokeStyle = `rgb(${b},${b},${b})`; g.lineWidth = 1.1; g.beginPath(); g.moveTo(...a); g.lineTo(...d); g.stroke(); }
  }
  const t = new W.CanvasTexture(c); t.anisotropy = 4; return t;
}

/* ── v3 build 38：機庫材質。光照已烘進頂點色 A，這裡只做：依區域／軌道燈開關調光、面材細節、地板的燈帶倒影 ── */
export const HGU = { uRoot: uniform(new W.Vector3()), uLit: uniform(-400), uWave: uniform(-400), uStart: uniform(1), uBay: uniform(1), uRed: uniform(0), uRot: uniform(new W.Vector2(1, 0)) };
const toRail = Fn(([v]) => vec3(v.x.mul(HGU.uRot.x).add(v.z.mul(HGU.uRot.y)), v.y, v.z.mul(HGU.uRot.x).sub(v.x.mul(HGU.uRot.y))));   // 近身座標 → 軌道方向（降落時機身是掉頭的）
const HP = Fn(() => toRail(positionWorld.sub(HGU.uRoot)));
const lampOn = Fn(([p]) => { const rail = smoothstep(HGU.uLit.add(1.0), HGU.uLit.sub(3.0), p.z); return mix(mix(rail, HGU.uStart, step(p.z, -286.0)), HGU.uBay, step(p.y, -7.0)); });
const waveAt = Fn(([z]) => exp(pow(z.sub(HGU.uWave).div(13.0), 2.0).negate()));
const LAMPC = vec3(0.92, 0.97, 1.0);
const lampTint = (t) => mix(mix(vec3(1.0, 0.64, 0.34), LAMPC, clamp(t.mul(2.0), 0.0, 1.0)), vec3(0.34, 0.86, 1.0), clamp(t.mul(2.0).sub(1.0), 0.0, 1.0));   // 頂點色 B＝燈色：0 琥珀、.5 冷白、1 青藍
const HEM = { h_neon: [.12, .72, 1, 1], h_blue: [.16, .42, 1.7, .5], h_amb: [1.5, .86, .36, 0], h_purp: [.72, .26, 1.5, 0], h_line: [.06, .26, .34, 0] }, HSG = { h_sign: [.22, 1.25, 1.05], h_signo: [1.7, .78, .18] }, HPT = { h_paint: [.045, .17, .72], h_paintw: [.55, .57, .60], h_goldp: [.62, .42, .09] };   // 與 godot/scripts/hangar.gd 相同
let signT = null; const signTex = () => { if (!signT) { signT = new W.TextureLoader().load(new URL('../tex/signs.png', import.meta.url).href); signT.anisotropy = 8; signT.flipY = false; } return signT; };
export function hangarMat(name) {
  if (cache.has(name)) return cache.get(name); let m; const p = HP();
  if (name === 'h_decal') m = cabinMat(name, {});
  else if (HSG[name]) {   // 招牌與螢幕
    m = new W.MeshBasicNodeMaterial({ fog: false }); m.toneMapped = false; const k = texture(signTex(), uv()).a, e = HSG[name]; m.colorNode = vec3(0.004, 0.006, 0.009).add(vec3(e[0], e[1], e[2]).mul(float(0.02).add(k.mul(k))).mul(float(0.04).add(lampOn(p))));
  } else if (HPT[name]) {   // 塗裝
    m = new W.MeshBasicNodeMaterial({ fog: false, transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 }); m.toneMapped = false; const c = HPT[name]; m.colorNode = vec3(c[0], c[1], c[2]).mul(lampOn(p).mul(0.42).add(0.02)); m.opacityNode = texture(signTex(), uv()).a.mul(0.95);
  } else if (name === 'h_lamp' || HEM[name] || name === 'h_red') {
    m = new W.MeshBasicNodeMaterial({ fog: false }); m.toneMapped = false;
    m.colorNode = name === 'h_red' ? vec3(3.2, 0.12, 0.05).mul(float(0.08).add(HGU.uRed.mul(pow(sin(time.mul(5.0).add(p.x.mul(0.2))).mul(0.5).add(0.5), 3.0)))) : name === 'h_lamp' ? LAMPC.mul(float(0.02).add(lampOn(p).mul(1.7))) : (HEM[name] ? vec3(HEM[name][0], HEM[name][1], HEM[name][2]).mul(float(0.05).add(lampOn(p)).add(waveAt(p.z).mul(step(-7.0, p.y)).mul(4.5 * HEM[name][3]))) : null);
  } else {
    const q = P[name] || P.h_wall, vc = attribute('color', 'vec4'), ao = vc.x, d = tri(q[6]), dust = tri(q[6] * 0.23), n0 = toRail(normalize(normalWorld)), v = toRail(normalize(positionWorld.sub(cameraPosition))), on = lampOn(p);
    m = new W.MeshBasicNodeMaterial({ fog: false }); m.toneMapped = false;
    const chip = smoothstep(0.50, 0.60, vc.y.mul(0.40 * q[5] + 0.02).add(d.w.mul(0.54))).mul(vc.y).mul(0.6), grime = float(1.0).sub(oneMinus(ao).mul(0.35)).mul(float(0.95).add(dust.z.mul(0.10)));
    // build 71：乾淨的室內材質——艙壁整齊板縫、地板花紋鋼板、金屬拉絲（同 godot/shaders/hangar.gdshader）
    const inn = interior((nq, px, O) => { if (name === 'h_floor') { strake(nq, 3.0, 1.5, 0.010, px, float(2.0), float(1.0), 0.42, O); tread(nq, px, 1.0, O); } else if (name === 'h_metal' || name === 'h_gold') brushed(nq, 26.0, px, 1.0, O); else { strake(nq, 3.6, 4.2, 0.010, px, FLAT(1.0), float(1.0), 0.24, O); brushed(nq, 34.0, px, 0.3, O); } }, 'H'), n = normalize(n0.add(toRail(inn.tilt).mul(0.35)));
    const alb = mix(vec3(q[0], q[1], q[2]).mul(0.97).mul(grime).mul(float(0.98).add(d.x.sub(0.5).mul(0.05))).mul(inn.st.x), vec3(0.32, 0.33, 0.35), chip);
    const lt = vc.w.mul(vc.w).mul(4.0).mul(on), amb = ao.mul(ao).mul(float(0.018).add(on.mul(mix(float(0.24), float(0.46), step(p.y, -7.0))))), wv = waveAt(p.z).mul(step(-7.0, p.y)).mul(ao).mul(0.30);
    const LC = lampTint(vc.z); let col = alb.mul(LC.mul(lt.mul(0.44)).add(vec3(0.62, 0.78, 1.0).mul(amb)).add(vec3(0.10, 0.55, 0.85).mul(wv)).add(vec3(1.0, 0.10, 0.04).mul(HGU.uRed.mul(pow(sin(time.mul(5.0)).mul(0.5).add(0.5), 3.0)).mul(ao).mul(0.22))));
    const R = v.sub(n.mul(dot(v, n).mul(2.0))), F = pow(oneMinus(max(dot(v.negate(), n), 0.0)), 5.0).mul(0.9).add(q[4] > 0.6 ? 0.30 : 0.045), gl = clamp(float(1.0).sub(q[3]).sub(dust.z.sub(0.5).mul(0.16)).sub(inn.st.y), 0.05, 1.0);
    if (['h_floor', 'h_metal', 'h_gold', 'h_wall2', 'h_orange2'].includes(name)) {   // 倒影：反射線打到側牆燈帶、頂燈、地面霓虹的解析近似
      const tx = float(17.8).sub(p.x.mul(step(0.0, R.x).mul(2.0).sub(1.0))).div(max(abs(R.x), 1e-3)), ty = select2(R.y, p.y), t = min2(tx, ty), h = p.add(R.mul(t)), bl = clamp(t.mul(0.022).add(0.35), 0.35, 1.6);
      const wall = exp(pow(h.y.sub(5.2).div(bl), 2.0).negate()).mul(step(16.5, abs(h.x))), ceil = exp(pow(h.x.div(3.2), 4.0).negate()).mul(smoothstep(0.35, 0.95, sin(h.z.mul(0.6545).add(1.45)).mul(0.5).add(0.5))).mul(step(13.0, h.y)), rail = step(-7.0, p.y);
      col = col.add(LAMPC.mul(wall.mul(1.5).add(ceil.mul(1.2))).mul(lampOn(h)).mul(rail).mul(F.add(0.05)).mul(gl).mul(1.6)).add(vec3(0.12, 0.72, 1.0).mul(waveAt(h.z)).mul(wall.add(ceil)).mul(rail).mul(F.add(0.04)).mul(1.5));
      const bayR = step(p.y, -7.0), hz = p.add(R.mul(float(-9.4).sub(p.y).div(max(R.y, 0.05)))), g = smoothstep(0.62, 0.98, sin(hz.x.mul(0.5712).add(0.4)).mul(0.5).add(0.5)).mul(smoothstep(0.62, 0.98, sin(hz.z.mul(0.3927).add(1.1)).mul(0.5).add(0.5))).mul(step(0.05, R.y)).mul(step(abs(hz.x), 34.0)).mul(step(abs(hz.z.add(326.0)), 28.0)).mul(exp(length(hz.xz.sub(p.xz)).mul(-0.045))); col = col.add(LAMPC.mul(g).mul(bayR).mul(HGU.uBay).mul(F.add(0.03)).mul(gl).mul(1.3));
    }
    col = col.add(LC.mul(lt.mul(F).mul(gl).mul(q[4] > 0.6 ? 0.9 : 0.35)).mul(q[4] > 0.6 ? vec3(q[0], q[1], q[2]).mul(1.6) : vec3(1)));
    m.colorNode = col;
  }
  m.name = name; cache.set(name, m); return m;
}
const min2 = (a, b) => mix(b, a, step(a, b)), select2 = (ry, py) => mix(float(400.0), float(14.6).sub(py).div(max(ry, 1e-3)), step(1e-3, ry));
/* 薄霧光錐：便宜的加色面片，沿光軸淡出、斜看時變淡 */
export function shaftMat() { const m = additive(new W.MeshBasicNodeMaterial({ side: W.DoubleSide, fog: false })); m.toneMapped = false; const p = HP(), n = normalize(normalWorld), v = normalize(positionWorld.sub(cameraPosition)), u = uv(), nz = texture(detailTexture(), vec2(p.x.add(p.z).mul(0.03), p.y.mul(0.02).add(time.mul(0.006)))).z; m.colorNode = vec4(LAMPC.mul(pow(abs(dot(n, v)), 2.0)).mul(pow(oneMinus(u.y), 1.6)).mul(smoothstep(0.0, 0.08, u.y)).mul(nz.mul(0.9).add(0.25)).mul(lampOn(p)).mul(0.085), 1.0); return m; }
/* 進場航道的發光框：亮光往艦首（z 變小）跑 */
export function gateMat() { const m = new W.MeshBasicNodeMaterial({ transparent: true, depthWrite: false, blending: W.AdditiveBlending, fog: false }); m.toneMapped = false; const u = { uK: uniform(0), uOk: uniform(0), uT: uniform(0) }, z = positionLocal.z, w = pow(fract(z.div(944.0).add(u.uT.mul(0.45))), 6.0); m.colorNode = mix(vec3(0.10, 0.70, 1.0), vec3(0.15, 1.0, 0.45), u.uOk).mul(float(0.35).add(w.mul(2.6))).mul(u.uK); m.uniforms = u; return m; }
/* 降落用的力場門：不透明的光幕（擋住後面的實心艦首），六角紋＋向外擴散的波紋 */
export function fieldMat(uK) {
  const m = new W.MeshBasicNodeMaterial({ transparent: true, side: W.DoubleSide, fog: false }); m.toneMapped = false; const q = uv().sub(0.5).mul(vec2(34.0, 22.0)), r = length(q.mul(vec2(0.62, 1.0))), e = max(abs(q.x).div(17.0), abs(q.y).div(11.0));
  const g = vec2(q.x.mul(0.9), q.y.mul(0.9).add(step(1.0, q.x.mul(0.9).mod(2.0)).mul(0.5))), c = abs(fract(g).sub(0.5)), hex = smoothstep(0.40, 0.49, max(c.x, c.y)), wv = pow(sin(r.mul(1.1).sub(time.mul(5.0))).mul(0.5).add(0.5), 4.0), lane = exp(abs(q.x).mul(-0.16)).mul(exp(abs(q.y.add(3.5)).mul(-0.22)));
  m.colorNode = vec3(0.015, 0.06, 0.09).add(vec3(0.10, 0.62, 0.95).mul(hex.mul(0.35).add(wv.mul(0.28)).add(lane.mul(0.85)))).add(vec3(0.6, 1.3, 1.6).mul(smoothstep(0.94, 0.985, e))); m.opacityNode = uK.mul(smoothstep(1.0, 0.99, e)); return m;
}
export function holoMat() { const m = additive(new W.MeshBasicNodeMaterial({ fog: false })); m.toneMapped = false; const v = normalize(positionWorld.sub(cameraPosition)), f = pow(oneMinus(abs(dot(normalize(normalWorld), v))), 1.5); m.colorNode = vec4(vec3(1.0).mul(float(0.45).add(f.mul(1.1))).mul(float(0.88).add(sin(positionWorld.y.mul(260.0).add(time.mul(9.0))).mul(0.12))), 1.0); return m; }
/* 交通艇：小型外部船隻，標準受光材質＋發光窗與噴口 */
export function tugMat(name) {
  const k = 'tug_' + name; if (cache.has(k)) return cache.get(k); const C = { t_hull: [.42, .41, .38, .5, .1], t_dark: [.045, .05, .062, .5, .4], t_gold: [.45, .26, .07, .4, .7] }[name]; let m; const vc = attribute('color', 'vec4');
  if (!C) { m = new W.MeshBasicNodeMaterial({ fog: false }); m.toneMapped = false; m.colorNode = name === 't_win' ? vec3(1.5, 1.05, 0.55) : vec3(0.5, 1.5, 2.6); }
  else { m = new W.MeshStandardNodeMaterial(); m.colorNode = vec3(C[0], C[1], C[2]).mul(mix(float(0.35), float(1), vc.x)).mul(float(0.85).add(vc.z.mul(0.3))); m.roughness = C[3]; m.metalness = C[4]; if (window.SW2.envTex) { m.envMap = window.SW2.envTex; m.envMapIntensity = 0.35; } }
  cache.set(k, m); return m;
}

/* v3 build 56：座艙內的火舌（公告板；uv.y 由下往上）。雜訊往上捲、邊緣撕裂，底部白熱、頂端暗紅 */
export function flameMat() {
  const m = additive(new W.MeshBasicNodeMaterial({ side: W.DoubleSide, fog: false })); m.toneMapped = false; const u = { uK: uniform(0), uT: uniform(0) }, sd = attribute('aSeed', 'float');
  m.colorNode = Fn(() => {
    const q = uv(), x = q.x.sub(0.5), y = q.y, t = u.uT, sway = fbm2(vec2(y.mul(1.7).add(sd), t.mul(1.1).add(sd))).sub(0.47).mul(y).mul(0.9), X = x.add(sway);
    const n = fbm2(vec2(X.mul(5.0).add(sd.mul(7.3)), y.mul(2.6).sub(t.mul(2.3)))), n2 = fbm2(vec2(X.mul(11.0).sub(sd.mul(3.1)), y.mul(5.0).sub(t.mul(3.6)))), h = y.div(u.uK.mul(0.85).add(0.08));
    const w = oneMinus(smoothstep(0.10, 0.48, abs(X).mul(float(0.85).add(y.mul(0.8))))), f = clamp(n.mul(1.25).add(n2.mul(0.55)).add(0.18).sub(h.mul(0.95)), 0.0, 1.0).mul(w).mul(smoothstep(0.0, 0.05, y)).mul(oneMinus(smoothstep(0.62, 0.98, y))), e = smoothstep(0.05, 0.55, f);
    const c = mix(vec3(0.55, 0.05, 0.0), vec3(2.3, 0.62, 0.07), smoothstep(0.05, 0.40, f)), c2 = mix(c, vec3(3.4, 2.2, 0.85), smoothstep(0.42, 0.85, f)); return vec4(c2.mul(e).mul(smoothstep(0.0, 0.12, u.uK)), 1.0);
  })(); m.uniforms = u; return m;
}
