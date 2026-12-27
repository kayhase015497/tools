/* soft.js — v3 build 78：柔邊粒子。火球與煙靠近艦體表面時逐漸淡出，不再切出一條硬線。
 * 讀目前畫面已畫好的深度（所有材質共用同一份，每幀只複製一次）。概念參考 three.quarks 的 soft particles（MIT），程式自寫。
 * 退回方式：設定裡關閉（uniform 立即生效）；網址加 ?soft=0 則完全不編進著色器。 */
import { uniform, viewportDepthTexture, perspectiveDepthToViewZ, cameraNear, cameraFar, clamp, mix, float } from 'three/tsl';
export const SOFT = { on: true, k: uniform(1) };
let depth = null;
/* vz：這個片段的視空間 z（負值）；radius：粒子半徑（公尺）。只能在片段著色器裡呼叫 */
export function softFade(vz, radius, w = 0.35) {
  if (!SOFT.on) return float(1);
  if (!depth) depth = viewportDepthTexture();
  return mix(float(1), clamp(vz.sub(perspectiveDepthToViewZ(depth.r, cameraNear, cameraFar)).div(radius.mul(w).max(0.05)), 0.0, 1.0), SOFT.k);
}
