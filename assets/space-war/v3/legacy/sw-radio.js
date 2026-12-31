/* sw-radio.js — v3 build 53（63 重寫台詞與演出）：僚機無線電語音（英、中、日、韓，跟著「配音」選的語言）
 *
 * 右側的無線電文字照舊全部顯示；這裡每隔幾秒從中挑一句念出來。每位僚機固定一種聲線（共 5 種），太空站管制另有專屬聲線。
 * 語音檔由 tools-src/audio/build_radio.py 產生（Qwen3-TTS，Apache 2.0；台詞與演出指示在 radio_lines.py）。劇情台詞播放時不插話。 */
'use strict';
const VOX = { on: true, next: 0, nextFinal: 0, last: [], VOICES: 5, GAP: [2.8, 6], base: '../assets/space-war/voice/radio/' };
try { VOX.on = localStorage.getItem('sw-radio') !== 'off'; } catch (e) {}
const voxBase = () => VOX.base + (VOICE_SEL === 'follow' ? G.lang : VOICE_SEL) + '/';
const voxOk = () => VOX.on && VOICE_SEL !== 'off' && !FPVAudio.talking && !DYING.on;   // 玩家自己快死的時候，頻道安靜下來
/* 由 radioSay 呼叫：u＝說話的艦、i＝句序。陣亡句可以打斷一般通話，但至少隔 11 秒才有一次，慘叫太密集反而麻木 */
function voxSay(u, cat, i, dist) {
  const now = performance.now() / 1000, fin = cat === 'final'; if (!voxOk() || (fin ? now < VOX.nextFinal || now < VOX.next - 5 : now < VOX.next)) return; const key = cat + i; if (VOX.last.includes(key)) return;   // 最近 8 句說過的不重複
  const near = 1 - clamp(dist / 9000, 0, 1); if (!FPVAudio.radio(voxBase() + key + '_' + (u.id % VOX.VOICES) + '.mp3', (fin ? 0.9 : cat === 'hit' ? 0.8 : 0.7) * (0.7 + 0.3 * near), rnd(-0.35, 0.35))) return;
  VOX.last.push(key); if (VOX.last.length > 8) VOX.last.shift(); VOX.next = now + (fin ? 7.4 : 2.6) + rnd(VOX.GAP[0], VOX.GAP[1]); if (fin) VOX.nextFinal = now + 11 + rnd(0, 5);
}
/* build 106：蟲群任務專屬台詞（使用者提供）——公司戰機＝存護、星槎＝仙舟雲騎。句子長，頻道空著才說；每類洗牌輪流。規則同 battle.gd 的 _swarm_line */
const SWV = { bag: {}, next: 0, side: 0 };
function voxSwarm(u, cat, dist) {
  if (!isFgtKind(u.kind) || !RADIO.swarm) return null; const now = performance.now() / 1000, must = cat === 'launch', ok = voxOk();
  if (!must) { if (now < SWV.next || Math.random() > ({ hit: .7, final: .8 }[cat] || .6)) return null; if (ok && now < (cat === 'final' ? VOX.nextFinal : VOX.next)) return null; }
  const f = u.kind === 'ifgt' ? 'ipc' : 'xz', L = RADIO.swarm[f]; let c = { lock: 'fight', pursue: 'fight', kill: 'fight' }[cat] || cat; if (c === 'fight' && L.king && SWARM.kingAlive() && Math.random() < .4) c = 'king';
  const b = SWV.bag[f + c] || (SWV.bag[f + c] = []); if (!b.length) { b.push(...L[c].keys()); b.sort(() => Math.random() - .5); } const i = b.pop(), line = L[c][i], near = 1 - clamp(dist / 9000, 0, 1), dur = 2 + line[1].length * .2;
  if (ok && FPVAudio.radio(voxBase() + `sw_${f}_${c}${i}_${u.id % 2}.mp3`, (must || c === 'final' ? .9 : .8) * (.7 + .3 * near), rnd(-.3, .3))) { VOX.next = now + dur + rnd(2.5, 5); if (c === 'final') VOX.nextFinal = now + dur + rnd(6, 10); }
  SWV.next = now + dur + rnd(4, 9); return { cat: c === 'final' || c === 'hit' ? c : 'lock', line };
}
function swarmRally(sec) {   // 開場與每波增援：兩個陣營輪流喊出擊詞
  fx.later(sec, () => { SWV.side = 1 - SWV.side; const want = SWV.side ? 'fgt' : 'ifgt', p = player.pos; let best = null, bd = Infinity; for (const a of allies) { if (a.dead || a.isPlayer || a.hidden || a.kind !== want) continue; const d = (a.x - p.x) ** 2 + (a.y - p.y) ** 2 + (a.z - p.z) ** 2; if (d < bd) { bd = d; best = a; } } if (best && !player.dead) radioSay(best, 'launch', true); });
}
/* 太空站管制（出擊、降落、補給無人機）：優先，會打斷僚機 */
function voxControl(k) { if (!voxOk()) return; FPVAudio.radio(voxBase() + 'ctrl_' + k + '.mp3', 0.95, 0); VOX.next = Math.max(VOX.next, performance.now() / 1000 + 4.5); }
{ const T_ = { en: ['RADIO VOICE', 'On', 'Off'], zh: ['無線電語音', '開', '關'], ja: ['無線音声', 'オン', 'オフ'], ko: ['무전 음성', '켬', '끔'] }; for (const l in T_) T_[l].forEach((t, i) => { STR[l]['vox' + i] = t; }); }
{ const A_ = { en: 'Radio voices are AI-generated (Qwen3-TTS).', zh: '無線電語音為 AI 合成（Qwen3-TTS）。', ja: '無線音声は AI 合成です（Qwen3-TTS）。', ko: '무전 음성은 AI 합성입니다(Qwen3-TTS).' }; for (const l in A_) STR[l].legal += '<br>' + A_[l] + (l === 'zh' ? '<br>© 米哈遊版權所有。《崩壞：星穹鐵道》素材的權利歸米哈遊所有，其他內容的相關權利、利益均歸各自所有者享有。' : '<br>© All rights reserved by miHoYo. Other properties and any right, title, and interest thereof and therein (intellectual property rights included) not derived from Honkai: Star Rail belong to their respective owners.'); }   // 《崩壞：星穹鐵道》同人創作指引（大陸版 V2.0／國際版 V1.0）要求的聲明，原文照放
/* build 74：關閉配音時，字幕仍照語音的節奏走（原本長度變成 0，連續對話每句只閃半秒） */
{ const base = applyCueLang; applyCueLang = function (l) { if (VOICE_SEL !== 'off') return base(l); VOICE_SEL = 'follow'; try { base(l); } finally { VOICE_SEL = 'off'; } CUES.forEach((c) => { c.voice = null; }); }; }
