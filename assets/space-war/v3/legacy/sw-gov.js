/* sw-gov.js — v3 build 32：畫質檔位＋動態解析度
 *
 * 目標 60 fps：畫面跟不上時一級一級降低「3D 場景的內部解析度」（HUD 與文字維持原解析度），穩定後再試著升回來；
 * 升級失敗就把下次嘗試的等待時間加倍，所以不會來回跳。若降解析度沒有幫助（瓶頸在 CPU），改為把遠處艦艇提早換成簡化模型。 */
'use strict';
const TIER_NAMES = ['low', 'medium', 'high', 'ultra'];
const TIERS = [
  { res: 1, min: 0.5, bloom: false, shadow: false, lod: 0.6 },
  { res: 1, min: 0.55, bloom: true, shadow: false, lod: 0.8 },
  { res: 1.5, min: 0.6, bloom: true, shadow: false, lod: 1 },
  { res: 2, min: 0.7, bloom: true, shadow: true, lod: 1.4 }
];
const GOV = { scale: 1, min: 0.6, ema: 16.7, bad: 0, good: 0, hold: 0, wait: 4, upAt: -99, t: 0, before: 0, tries: 0, cpuBound: false, lodK: 1 };
function govReset(g, min) { Object.assign(g, { scale: 1, min, ema: 16.7, bad: 0, good: 0, hold: 1.5, wait: 4, upAt: -99, before: 0, tries: 0, cpuBound: false, lodK: 1 }); }
/* 純函式（方便離線測試）：raw＝幀間隔 ms。回傳 true＝解析度或 lodK 有變 */
function govStep(g, raw) {
  if (!(raw > 0) || raw > 400) return false;   // 切分頁、載入卡頓不算
  const dt = raw / 1000; g.t += dt; g.ema += (Math.min(raw, 100) - g.ema) * Math.min(1, dt * 3);
  if (g.hold > 0) { g.hold -= dt; return false; }
  const slow = g.ema > 18.6, fine = g.ema < 17.3;
  g.bad = slow ? g.bad + dt : 0; g.good = fine ? g.good + dt : 0;
  if (g.bad > 0.6) {
    g.bad = 0; g.good = 0;
    const failed = g.t - g.upAt < 6; if (failed) { g.wait = Math.min(120, g.wait * 2.5); g.upAt = -99; }   // 剛升級就撐不住：退回原級，下次等久一點
    if (g.cpuBound) { g.hold = 20; g.cpuBound = false; return false; }
    if (g.tries >= 2 && g.ema > g.before * 0.95) {   // 連降兩級都沒變快：瓶頸在 CPU，還原解析度，改讓遠處艦艇提早用簡化模型
      g.hold = g.lodK > 0.5 ? 1.5 : 60; g.tries = 0; g.cpuBound = true; g.lodK = 0.5; g.scale = 1; return true;
    }
    if (g.scale <= g.min + 1e-3) return false;
    if (!g.tries) g.before = g.ema; g.tries++;
    const step = g.ema > 26 && !failed ? 0.2 : 0.1; g.scale = Math.max(g.min, Math.round((g.scale - step) * 20) / 20); g.hold = 0.8; return true;
  }
  if (g.good > 0.5) g.tries = 0;
  if (g.good > g.wait && (g.scale < 1 || g.lodK < 1)) {
    g.good = 0; g.upAt = g.t; g.hold = 0.8; if (g.scale < 1) g.scale = Math.min(1, Math.round((g.scale + 0.1) * 20) / 20); else g.lodK = Math.min(1, g.lodK + 0.25); return true;
  }
  if (g.wait > 4 && fine) g.wait = Math.max(4, g.wait - dt * 0.15);
  return false;
}
function governor(raw) {
  if (!G.started || G.paused || document.hidden || Q.get('gov') === '0') return;
  if (govStep(GOV, raw)) govApply();
}
function govApply() { if (post && post.setScale) post.setScale(GOV.scale); starMat.uniforms.uPR.value = renderer.getPixelRatio() * GOV.scale; window.__lodK = TIERS[TIER].lod * GOV.lodK; }
/* 套用檔位（可在遊戲中切換；貼圖與天空解析度維持載入時的設定） */
function applyTier(i) {
  TIER = i; const t = TIERS[i]; window.SW2.TIER = i; govReset(GOV, t.min);
  knobs.res = t.res; knobs.bloom = t.bloom; knobs.msaa = 0; renderer.setPixelRatio(Math.min(devicePixelRatio || 1, t.res));
  if (knobs.shadow !== t.shadow) { knobs.shadow = t.shadow; setupShadows(t.shadow); }
  if (assets) { resize(); rebuildPost(); }
}
let TIER = Math.max(0, TIER_NAMES.indexOf(window.SW2.TIER_NAME));
GOV.min = TIERS[TIER].min;
