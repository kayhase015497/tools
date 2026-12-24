/* sw-radio.js — v3 build 53：僚機無線電語音（build 54：英、中、日、韓，跟著「配音」選的語言）
 *
 * 右側的無線電文字照舊全部顯示；這裡每隔幾秒從中挑一句念出來。每位僚機固定一種聲線（共 6 種），太空站管制另有專屬聲線。
 * 語音檔由 tools-src/audio/build_radio.py 產生（英、中 Kokoro；日、韓 Supertonic 3）。劇情台詞播放時不插話。 */
'use strict';
const VOX = { on: true, next: 0, last: [], VOICES: 6, GAP: [2.8, 6], base: '../assets/space-war/voice/radio/' };
try { VOX.on = localStorage.getItem('sw-radio') !== 'off'; } catch (e) {}
const voxBase = () => VOX.base + (VOICE_SEL === 'follow' ? G.lang : VOICE_SEL) + '/';
const voxOk = () => VOX.on && VOICE_SEL !== 'off' && !FPVAudio.talking;
/* 由 radioSay 呼叫：u＝說話的艦、i＝句序 */
function voxSay(u, cat, i, dist) {
  const now = performance.now() / 1000; if (now < VOX.next || !voxOk()) return; const key = cat + i; if (VOX.last.includes(key)) return;   // 最近 6 句說過的不重複
  if (FPVAudio.radio(voxBase() + key + '_' + (u.id % VOX.VOICES) + '.mp3', 0.85 - 0.3 * clamp(dist / 9000, 0, 1), rnd(-0.35, 0.35))) { VOX.last.push(key); if (VOX.last.length > 6) VOX.last.shift(); VOX.next = now + 2.2 + rnd(VOX.GAP[0], VOX.GAP[1]); }
}
/* 太空站管制（出擊、降落、補給無人機）：優先，會打斷僚機 */
function voxControl(k) { if (!voxOk()) return; FPVAudio.radio(voxBase() + 'ctrl_' + k + '.mp3', 0.95, 0); VOX.next = Math.max(VOX.next, performance.now() / 1000 + 4.5); }
{ const T_ = { en: ['RADIO VOICE', 'On', 'Off'], zh: ['無線電語音', '開', '關'], ja: ['無線音声', 'オン', 'オフ'], ko: ['무전 음성', '켬', '끔'] }; for (const l in T_) T_[l].forEach((t, i) => { STR[l]['vox' + i] = t; }); }
{ const A_ = { en: 'Radio voices are AI-generated (Kokoro, Supertonic 3).', zh: '無線電語音為 AI 合成（Kokoro、Supertonic 3）。', ja: '無線音声は AI 合成です（Kokoro、Supertonic 3）。', ko: '무전 음성은 AI 합성입니다(Kokoro, Supertonic 3).' }; for (const l in A_) STR[l].legal += '<br>' + A_[l]; }
