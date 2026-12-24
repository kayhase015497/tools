/* sw-radio.js — v3 build 53：僚機無線電語音（目前只有英文）
 *
 * 右側的無線電文字照舊全部顯示；這裡每隔幾秒從中挑一句念出來。每位僚機固定一種聲線（共 6 種），太空站管制另有專屬聲線。
 * 語音檔由 tools-src/audio/build_radio.py 產生（Kokoro-82M，Apache 2.0）。劇情台詞播放時不插話。 */
'use strict';
const VOX = { on: true, next: 0, last: [], VOICES: 6, GAP: [2.8, 6], base: '../assets/space-war/voice/radio/' };
try { VOX.on = localStorage.getItem('sw-radio') !== 'off'; } catch (e) {}
const voxOk = () => VOX.on && VOICE_SEL !== 'off' && !FPVAudio.talking;
/* 由 radioSay 呼叫：u＝說話的艦、i＝句序 */
function voxSay(u, cat, i, dist) {
  const now = performance.now() / 1000; if (now < VOX.next || !voxOk()) return; const key = cat + i; if (VOX.last.includes(key)) return;   // 最近 6 句說過的不重複
  if (FPVAudio.radio(VOX.base + key + '_' + (u.id % VOX.VOICES) + '.mp3', 0.85 - 0.3 * clamp(dist / 9000, 0, 1), rnd(-0.35, 0.35))) { VOX.last.push(key); if (VOX.last.length > 6) VOX.last.shift(); VOX.next = now + 2.2 + rnd(VOX.GAP[0], VOX.GAP[1]); }
}
/* 太空站管制（出擊、降落、補給無人機）：優先，會打斷僚機 */
function voxControl(k) { if (!voxOk()) return; FPVAudio.radio(VOX.base + 'ctrl_' + k + '.mp3', 0.95, 0); VOX.next = Math.max(VOX.next, performance.now() / 1000 + 4.5); }
{ const T_ = { en: ['RADIO VOICE', 'On', 'Off'], zh: ['無線電語音', '開（英文）', '關'], ja: ['無線音声', 'オン（英語）', 'オフ'], ko: ['무전 음성', '켬(영어)', '끔'] }; for (const l in T_) T_[l].forEach((t, i) => { STR[l]['vox' + i] = t; }); }
