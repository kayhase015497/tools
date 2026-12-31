/* boot.js — Space War Battle v3 啟動器（v2 + 新爆炸／斷裂殘骸）
 *
 *  1. 建立 WebGPURenderer（瀏覽器不支援 WebGPU 時自動退回 WebGL2；`?r=gl` 可強制退回，`?r=gpu` 強制 WebGPU）
 *  2. 把新版 Three.js 包成 v1 看得懂的 `THREE`（相容層），讓 v1 的模擬／UI 程式幾乎原封不動
 *  3. 載入 v1 腳本（v2/legacy/）；其中所有「著色器」已換成 TSL 節點材質（v2/engine/）
 *
 * 相容層處理的差異（r128 → r186）：
 *   · 色彩管理：關閉 ColorManagement（v1 自己處理 sRGB↔線性）
 *   · 燈光單位：r155 起是物理單位，v1 的強度要 ×π（點光源距離衰減指數設 0，只保留截止距離）
 *   · *BufferGeometry 改名、renderer.outputEncoding、BufferAttribute.updateRange
 */
import * as W from 'three/webgpu';
import { GLTFLoader as BaseGLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { MeshoptDecoder } from './vendor/meshopt_decoder.module.js';
import * as nodes from './engine/nodes.js';
import { HDMG, HCARVE } from './engine/hull-damage.js';
import * as cabinMat from './engine/cabin-mat.js';
import { boomMaterial } from './engine/boom-mat.js';
import { bugMaterial, orbMaterial, kingLit } from './engine/bug-mat.js';
import { nearize, NEAR } from './engine/near-detail.js';
import { createPost } from './engine/post.js';
import { SOFT } from './engine/soft.js';
import { batchWrites, mergeRanges, freshOnly } from './engine/batch-writes.js';

W.ColorManagement.enabled = false;
/* v3 build 48：模型改用 meshopt 壓縮＋量化（models/pack/）。載入後還原成浮點座標並烘進網格，既有程式（合併、投影、三平面材質）都不用改 */
function dequantize(root) {
  const done = new Map(); root.traverse((o) => {
    if (!o.isMesh || o.isSkinnedMesh) return; const g = o.geometry, P = g.attributes.position; if (P && P.array instanceof Float32Array) return; o.updateMatrix(); const key = o.matrix.elements.map((v) => v.toFixed(7)).join(); let v = done.get(g); if (v && v.key !== key) { o.geometry = v.src.clone(); }
    const src = v ? v.src : g.clone(), t = o.geometry; for (const n in t.attributes) { const a = t.attributes[n]; if (a.array instanceof Float32Array || (n === 'color' && a.normalized && !a.isInterleavedBufferAttribute)) continue; const f = new Float32Array(a.count * a.itemSize); for (let i = 0; i < a.count; i++) for (let c = 0; c < a.itemSize; c++) f[i * a.itemSize + c] = a.getComponent(i, c); t.setAttribute(n, new W.BufferAttribute(f, a.itemSize)); }
    if (!v || v.key !== key) { t.applyMatrix4(o.matrix); if (!v) done.set(g, { key, src }); } t.computeBoundingBox(); t.computeBoundingSphere(); o.position.set(0, 0, 0); o.quaternion.identity(); o.scale.set(1, 1, 1); o.updateMatrix();
  }); return root;
}
class GLTFLoader extends BaseGLTFLoader { constructor(m) { super(m); this.setMeshoptDecoder(MeshoptDecoder); } load(u, ok, pr, er) { const L = window.SW2.load; L.total++; return super.load(u, (g) => { L.done++; try { dequantize(g.scene); g.scene.updateMatrixWorld(true); } catch (e) { if (er) return er(e); throw e; } ok(g); }, pr, er); } }
const Q = new URLSearchParams(location.search), coarse = matchMedia('(pointer: coarse)').matches;
const TIER_NAMES = ['low', 'medium', 'high', 'ultra'];
let TIER_NAME = Q.get('q'); try { TIER_NAME = TIER_NAME || localStorage.getItem('sw-tier'); } catch (e) {}
if (!TIER_NAMES.includes(TIER_NAME)) TIER_NAME = coarse ? 'low' : 'high';
const QUALITY = TIER_NAME === 'low' ? 'low' : 'high';   // 既有程式只分兩級；四級的差異在 sw-gov.js
SOFT.on = Q.get('soft') !== '0' && TIER_NAME !== 'low'; try { SOFT.k.value = localStorage.getItem('sw-soft') === 'off' ? 0 : 1; } catch (e) {}
const wantGPU = Q.get('r') === 'gl' ? false : !!navigator.gpu;

const canvas = document.getElementById('b-canvas');
let renderer = new W.WebGPURenderer({ canvas, antialias: false, forceWebGL: !wantGPU, powerPreference: 'high-performance', trackTimestamp: Q.get('bench') === '1' });
try { await renderer.init(); } catch (e) {
  console.warn('WebGPU 初始化失敗，改用 WebGL2 備援', e);
  if (wantGPU) { const u = new URL(location.href); u.searchParams.set('r', 'gl'); location.replace(u.href); await new Promise(() => {}); }
}
const isGPU = !!(renderer.backend && renderer.backend.isWebGPUBackend);
let WB = null, FRESH = null;
if (Q.get('fresh') !== '0') try { FRESH = freshOnly(renderer, W.NodeBuilder); } catch (e) { console.warn('重複上傳過濾未啟用', e); }   // ?fresh=0：關掉比較用
if (isGPU && renderer.backend.device) {
  try { mergeRanges(renderer.backend); WB = batchWrites(renderer.backend.device, Q.get('wb') === '1'); } catch (e) { console.warn('寫入合併未啟用', e); }
  renderer.backend.device.lost.then((info) => {   // 顯示卡裝置遺失（驅動崩潰等）：自動改用 WebGL2 重新載入一次
    console.error('WebGPU device lost:', info.message);
    const u = new URL(location.href); if (u.searchParams.get('r') !== 'gl') { u.searchParams.set('r', 'gl'); location.replace(u.href); }
  });
}

const PI = Math.PI;
// 注意：不能用 class extends——渲染器依「建構子」查燈光節點，子類別會找不到。改成工廠函式，回傳原生的燈光物件。
const DirectionalLight = function (c, i) { return new W.DirectionalLight(c, (i == null ? 1 : i) * PI); };
const HemisphereLight = function (a, b, i) { return new W.HemisphereLight(a, b, (i == null ? 1 : i) * PI); };
const AmbientLight = function (c, i) { return new W.AmbientLight(c, (i == null ? 1 : i) * PI); };
const PointLight = function (c, i, d) { return new W.PointLight(c, (i == null ? 1 : i) * PI, d || 0, 0); };   // decay 0：沿用 v1 的「只有截止距離」衰減
// 舊版寫法 `attr.updateRange.offset = a; attr.updateRange.count = b; attr.needsUpdate = true` → 新版 addUpdateRange
Object.defineProperty(W.BufferAttribute.prototype, 'updateRange', { get() { return this._urProxy || (this._urProxy = { offset: 0, count: -1 }); }, configurable: true });
const _nu = Object.getOwnPropertyDescriptor(W.BufferAttribute.prototype, 'needsUpdate');
Object.defineProperty(W.BufferAttribute.prototype, 'needsUpdate', {
  set(v) { if (v && this._urProxy && this._urProxy.count >= 0) { this.clearUpdateRanges(); this.addUpdateRange(this._urProxy.offset, this._urProxy.count); this._urProxy.count = -1; } _nu.set.call(this, v); },
  get() { return _nu.get ? _nu.get.call(this) : undefined; }, configurable: true
});

const THREE = Object.assign({}, W, {
  DirectionalLight, HemisphereLight, AmbientLight, PointLight,
  PlaneBufferGeometry: W.PlaneGeometry, RingBufferGeometry: W.RingGeometry, SphereBufferGeometry: W.SphereGeometry, CylinderBufferGeometry: W.CylinderGeometry, BoxBufferGeometry: W.BoxGeometry,
  sRGBEncoding: 3001, LinearEncoding: 3000, GLTFLoader
});
window.THREE = THREE;
window.SW2 = { W, THREE, renderer, WB, FRESH, QUALITY, TIER_NAME, isGPU, backend: isGPU ? 'WebGPU' : 'WebGL2', nodes: Object.assign({}, nodes, { boomMaterial, bugMaterial, orbMaterial, kingLit, nearize, NEAR }), SOFT, HDMG, HCARVE, load: { done: 0, total: 0 }, cabinMat, createPost, envTex: null, skyTex: null };
window.hyp = (x, y, z = 0) => Math.sqrt(x * x + y * y + z * z);   // 取代 Math.hypot（多了溢位保護，慢好幾倍）
window.FPVPost = { create: (...a) => createPost(...a) };
console.info('[v3] backend:', window.SW2.backend, '· quality:', QUALITY);

const BASE3 = new URL('./legacy/', import.meta.url).href, BASE2 = new URL('../v2/legacy/', import.meta.url).href;   // v3 只放有改的檔案，其餘沿用 v2
const V3_FILES = new Set(['sw-hud', 'sw-ax', 'sw-damage', 'sw-struct', 'sw-menu', 'sw-flak', 'sw-death', 'sw-radio-lines', 'sw-radio', 'sw-director', 'sw-traffic', 'sw-dock', 'sw-gait', 'sw-walk', 'sw-wreck', 'sw-cockfx', 'sw-hands', 'sw-mfd', 'sw-hangar', 'sw-launch', 'sw-cabin', 'sw-pov', 'sw-gov', 'sw-bench', 'sw-settings', 'sw-fleet', 'sw-gunner', 'sw-rts', 'sw-clash', 'sw-swarm', 'sw-fx', 'sw-breakup', 'fpv-audio', 'battle-render', 'sw-trails', 'sw-plumes', 'sw-scenery', 'battle-sim', 'battle-ui', 'battle-main']);
const BUILD = 106;   // F3 面板顯示的版號；同時當作腳本網址參數，避免瀏覽器讀到舊快取
window.SW2.BUILD = BUILD;
const FILES = ['sw-assets', 'sw-env', 'sw-fx', 'sw-ax', 'sw-fleet', 'sw-damage', 'sw-struct', 'sw-breakup', 'fpv-audio', 'battle-core', 'battle-render', 'sw-trails', 'sw-plumes', 'sw-scenery', 'sw-cabin', 'sw-pov', 'battle-sim', 'sw-flak', 'battle-ui', 'sw-radio-lines', 'sw-radio', 'sw-hangar', 'sw-mfd', 'sw-hands', 'sw-cockfx', 'sw-death', 'sw-launch', 'sw-dock', 'sw-gait', 'sw-walk', 'sw-wreck', 'sw-traffic', 'sw-rts', 'sw-clash', 'sw-swarm', 'sw-gunner', 'sw-director', 'sw-gov', 'sw-settings', 'sw-hud', 'sw-bench', 'sw-menu', 'battle-main'];
/* build 68：同時下載、依序執行（async = false）。原本一支載完才要下一支，三十幾次來回白等 */
const BOOT = window.BOOT || { set() {}, done() {}, fail() {} }; BOOT.set(0.1); let fileN = 0;
await Promise.all(FILES.map((f) => new Promise((res, rej) => { const s = document.createElement('script'); s.async = false; s.src = (V3_FILES.has(f) ? BASE3 : BASE2) + f + '.js?b=' + BUILD; s.onload = () => { BOOT.set(0.1 + 0.15 * ++fileN / FILES.length); res(); }; s.onerror = () => rej(new Error('載入失敗：' + f)); document.body.appendChild(s); }))).catch((e) => { BOOT.fail(); throw e; });

// 標題選單：艦隊規模 ×1–5（原本只能在 F3 面板按 F9 切換）
(function () {
  const role = document.getElementById('b-rolesel'); if (!role) return;
  const row = document.createElement('div'); row.className = 'b-grp'; row.id = 'b-scalesel';
  row.innerHTML = '<label data-i="menu2">' + STR[window.G.lang].menu2 + '</label>' + [1, 2, 3, 4, 5].map((n) => `<button class="b-btn" data-v="${n}" type="button">×${n}</button>`).join('');
  role.after(row);
  const paint = () => row.querySelectorAll('button').forEach((b) => b.classList.toggle('on', +b.dataset.v === window.G.fleetScale));
  row.addEventListener('click', (e) => { const b = e.target.closest('button'); if (!b) return; window.G.fleetScale = +b.dataset.v; try { localStorage.setItem('sw2-scale', b.dataset.v); } catch (x) {} paint(); });
  addEventListener('keyup', (e) => { if (e.code === 'F9') paint(); });
  paint();
})();
menuLayout();   // v3 build 61：主選單版面（sw-menu.js）

// 測試用：WebGPU 畫布無法被一般截圖擷取，這個函式在同一個工作週期內渲染一幀並複製成圖片
window.SW2.snap = () => {
  window.__frameOnce();
  const c = document.getElementById('b-canvas'), h = document.getElementById('b-hud'), o = document.createElement('canvas'); o.width = c.width; o.height = c.height;
  const g = o.getContext('2d'); g.drawImage(c, 0, 0); g.drawImage(h, 0, 0, c.width, c.height); return o.toDataURL('image/png');
};

// F3：效能面板（後端、幀數、解析度、顯卡、粒子數）——截圖貼給我就能判斷問題
(function () {
  const el = document.createElement('div');
  el.style.cssText = 'position:fixed;left:8px;bottom:8px;z-index:60;font:11px/1.5 "Space Mono",monospace;color:#9fe;background:rgba(0,10,20,.78);padding:6px 9px;border:1px solid rgba(143,230,255,.3);display:none;white-space:pre;pointer-events:none';
  document.body.appendChild(el);
  let on = false, n = 0, t0 = performance.now(), fps = 0, gpuName = '';
  navigator.gpu && navigator.gpu.requestAdapter().then((a) => { if (a) gpuName = (a.info && (a.info.description || a.info.vendor + ' ' + a.info.architecture)) || ''; window.SW2.gpuName = gpuName; }).catch(() => {});
  const RES = [0.75, 1, 1.25, 1.5, 2];
  addEventListener('keydown', (e) => {
    const K = window.battleKnobs; if (e.code === 'F3') { e.preventDefault(); on = !on; el.style.display = on ? 'block' : 'none'; return; }
    if (!on || !K) return;
    if (e.code === 'F4') { e.preventDefault(); K.set('res', RES[(RES.indexOf(K.get().res) + 1) % RES.length] || 1); }
    else if (e.code === 'F5') { e.preventDefault(); K.set('msaa', K.get().msaa ? 0 : 4); }
    else if (e.code === 'F6') { e.preventDefault(); K.set('bloom', !K.get().bloom); }
    else if (e.code === 'F7') { e.preventDefault(); K.set('cinema', !K.get().cinema); }
    else if (e.code === 'F10') { e.preventDefault(); K.set('shadow', !K.get().shadow); }
    else if (e.code === 'F9') { e.preventDefault(); const g = window.G; g.fleetScale = g.fleetScale % 5 + 1; try { localStorage.setItem('sw2-scale', g.fleetScale); } catch (x) {} }
    else if (e.code === 'F8') { e.preventDefault(); K.set('fx', !!window.G.lite); }
  });
  (function loop() {
    requestAnimationFrame(loop); n++; const t = performance.now();
    if (t - t0 > 500) { fps = n * 1000 / (t - t0); n = 0; t0 = t; if (on) {
      const D = window.battleDebug, r = window.SW2.renderer, ps = r.getPixelRatio();
      el.textContent = `v3 build ${BUILD} · ${window.SW2.backend} · ${window.SW2.TIER_NAME}\n${fps.toFixed(1)} fps · ${(1000 / Math.max(fps, 1)).toFixed(1)} ms · cpu ${window.swPerf ? window.swPerf.cpu.toFixed(1) + ' ms (' + Object.entries(window.swPerf.seg).map(([k, v]) => k + ' ' + v.toFixed(1)).join(' ') + ')' : ''}\n${Math.round(innerWidth * ps)}×${Math.round(innerHeight * ps)} (×${ps})${window.swGov ? ' · 3D ' + Math.round(window.swGov.scale * 100) + '%' + (window.swGov.lodK < 1 ? ' · LOD ' + window.swGov.lodK : '') : ''}\n${gpuName || 'GPU: n/a'}\nships ${D ? D.allies.length + D.enemies.length : 0} · particles ${D && D.fx ? D.fx.particleCount : 0}\nsounds ${window.FPVAudio.stats.voices}/${window.FPVAudio.stats.max} (peak ${window.FPVAudio.stats.peak})\n` + (window.battleKnobs ? (k => `[F4] 解析度比例 ×${k.res}   [F5] 抗鋸齒 ${k.msaa ? k.msaa + '×' : '關'}\n[F6] 泛光 ${k.bloom ? '開' : '關'}   [F7] 體積光 ${k.cinema ? '開' : '關'}   [F8] 護盾/損傷特效 ${window.G.lite ? '關' : '開'}\n[F9] 艦隊規模 ×${window.G.fleetScale}（增援即時生效；初始艦隊需重新開始）\n[F10] 即時陰影 ${k.shadow ? '開' : '關'}`)(window.battleKnobs.get()) : '');
    } }
  })();
})();
