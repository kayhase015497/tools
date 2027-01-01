/* sw-radio.js — v3 build 53（63 重寫台詞與演出）：僚機無線電語音（英、中、日、韓，跟著「配音」選的語言）
 *
 * 右側的無線電文字照舊全部顯示；這裡每隔幾秒從中挑一句念出來。每位僚機固定一種聲線（共 5 種），太空站管制另有專屬聲線。
 * 語音檔由 tools-src/audio/build_radio.py 產生（Qwen3-TTS，Apache 2.0；台詞與演出指示在 radio_lines.py）。劇情台詞播放時不插話。 */
'use strict';
const VOX = { on: true, next: 0, nextFinal: 0, last: [], VOICES: 5, GAP: [2.8, 6], base: '../assets/space-war/voice/radio/' };
try { VOX.on = localStorage.getItem('sw-radio') !== 'off'; } catch (e) {}
const voxBase = () => VOX.base + (VOICE_SEL === 'follow' ? G.lang : VOICE_SEL) + '/';
const voxOk = () => VOX.on && VOICE_SEL !== 'off' && !FPVAudio.talking && !DYING.on;   // 玩家自己快死的時候，頻道安靜下來
/* 由 radioSay 呼叫（主題台詞講話時不插話）：u＝說話的艦、i＝句序。陣亡句可以打斷一般通話，但至少隔 11 秒才有一次，慘叫太密集反而麻木 */
function voxSay(u, cat, i, dist) {
  const now = performance.now() / 1000, fin = cat === 'final'; if (!voxOk() || now < THV.busy || (fin ? now < VOX.nextFinal || now < VOX.next - 5 : now < VOX.next)) return; const key = cat + i; if (VOX.last.includes(key)) return;   // 最近 8 句說過的不重複
  const near = 1 - clamp(dist / 9000, 0, 1); if (!FPVAudio.radio(voxBase() + key + '_' + (u.id % VOX.VOICES) + '.mp3', (fin ? 0.9 : cat === 'hit' ? 0.8 : 0.7) * (0.7 + 0.3 * near), rnd(-0.35, 0.35))) return;
  THV.gen = now + (fin ? 7.4 : 2.6); VOX.gen = true; VOX.last.push(key); if (VOX.last.length > 8) VOX.last.shift(); VOX.next = now + (fin ? 7.4 : 2.6) + rnd(VOX.GAP[0], VOX.GAP[1]); if (fin) VOX.nextFinal = now + 11 + rnd(0, 5);
}
/* build 106：主題台詞（使用者提供）——蟲群一套、鐵墓篇（故事、自由、會戰）一套，各分存護（公司）與仙舟（雲騎）。句子長，頻道空著才說；每類洗牌輪流。
 * 標記：m＝要有螺絲星、t＝要有已現身的鐵墓、s＝大艦也能說。規則同 battle.gd 的 _theme_line，兩邊一起改 */
const THV = { gen: 0, genNext: 0, bag: {}, said: {}, next: 0, side: Math.random() < .5 ? 1 : 0, busy: 0, rally: 0, ship: 30, F: { ifgt: 'ipc', ipc: 'ipc', fgt: 'xz', cruis: 'xz', frig: 'xz', xzd: 'xz' } };
const thOk = (tag, big) => !(big && !tag.includes('s')) && !(tag.includes('m') && (!moonShip || moonShip.dead)) && (!tag.includes('t') || G.mode === 'free' || (G.mode === 'script' && G.revealed));
const cueSoon = (sec) => G.mode === 'script' && CUES.some((c) => c.voice && c.t - G.t > -.5 && c.t - G.t < sec);   // 故事模式：劇情台詞快來了就不開口
function voxTheme(u, cat, dist) {
  const f = THV.F[u.kind]; if (!f || !RADIO.theme) return null; const now = performance.now() / 1000, must = cat === 'launch', ok = voxOk();
  if (now < THV.busy || (!must && (now < THV.next || (VOX.on && VOICE_SEL !== 'off' && (!ok || now < THV.gen))))) return null;
  if (cueSoon(6)) return null;
  const st = SWARM.on ? 'swarm' : 'tomb', big = !isFgtKind(u.kind), L = RADIO.theme[st][f]; let c = { lock: 'fight', pursue: 'fight', kill: 'fight' }[cat] || cat; if (c === 'fight' && L.king && SWARM.on && SWARM.kingAlive() && (big || Math.random() < .4)) c = 'king';
  const A = L[c], key = st + f + c, b = THV.bag[key + big] || (THV.bag[key + big] = []), pick = () => { const k = b.findIndex((n) => thOk(A[n][2], big) && (must || !(now - THV.said[key + n] < 90)));   /* 同一句 90 秒內不重複 */ return k < 0 ? -1 : b.splice(k, 1)[0]; };
  let i = pick(); if (i < 0) { b.length = 0; b.push(...A.keys()); for (let k = b.length - 1; k > 0; k--) { const r = (Math.random() * (k + 1)) | 0; [b[k], b[r]] = [b[r], b[k]]; } i = pick(); } if (i < 0) return null;
  const line = A[i], near = 1 - clamp(dist / 9000, 0, 1), dur = 2 + line[1].length * .2;
  if (cueSoon(dur * 1.35)) { b.push(i); return null; } THV.said[key + i] = now;   // 講不完就留到下次，不和劇情台詞撞在一起
  const o = { cat: c === 'final' || c === 'hit' ? c : 'lock', line, life: Math.max(9, dur + 2.5), voiced: false, done: null }, plan = (sec) => { const t = performance.now() / 1000; THV.next = t + sec + rnd(4, 9); return t; };
  plan(dur); const hold = (sec) => { const t = plan(sec); THV.busy = t + sec; VOX.next = t + sec + rnd(2.5, 5); if (c === 'final') VOX.nextFinal = t + sec + rnd(6, 10); };
  if (ok && (!THV.only || voxBase().endsWith('/' + THV.only + '/'))) { if (VOX.gen) FPVAudio.radioStop(); o.voiced = FPVAudio.theme(voxBase() + `${SWARM.on ? 'sw' : 'tb'}_${f}_${c}${i}_${u.id % 2}.mp3`, .95 * (.8 + .2 * near), rnd(-.3, .3), (sec) => { if (sec) hold(sec); else { THV.busy = Math.min(THV.busy, performance.now() / 1000); if (o.done) o.done(); } }); if (o.voiced) hold(dur * 1.35); }   // 先用估計值，開始念之後換成實際長度
  return o;
}
function thTalker(f, big) { const p = player.pos; let best = null, bd = Infinity; for (const a of allies) { if (a.dead || a.isPlayer || a.hidden || THV.F[a.kind] !== f || isFgtKind(a.kind) === big) continue; const d = (a.x - p.x) ** 2 + (a.y - p.y) ** 2 + (a.z - p.z) ** 2; if (d < bd) { bd = d; best = a; } } return best; }
function themeRally(sec) {   // 開場與增援：僚機（三次有一次是大艦）喊出擊詞，兩個陣營輪流，至少隔 40 秒
  fx.later(sec, () => {
    if (!G.started || G.doom > 0 || player.dead || CLASH.result || G.t < THV.rally || (G.mode === 'script' && !G.revealed)) return;
    if (performance.now() / 1000 < THV.busy || FPVAudio.talking || cueSoon(6)) return themeRally(3);
    THV.rally = G.t + 40; THV.side = 1 - THV.side; const a = thTalker(THV.side ? 'xz' : 'ipc', Math.random() < .33); if (a) radioSay(a, 'launch', true);
  });
}
function shipTalk() { if (G.t < THV.ship || !G.started || G.role !== 'pilot') return; THV.ship = G.t + rnd(18, 32); const a = thTalker(Math.random() < .5 ? 'ipc' : 'xz', true); if (a) radioSay(a, 'fight'); }   // 友艦平常也會開口
/* 太空站管制（出擊、降落、補給無人機）：優先，會打斷僚機的通用句；與主題台詞同級，可重疊 */
function voxControl(k) { if (!voxOk()) return; VOX.gen = false; THV.gen = 0; FPVAudio.radio(voxBase() + 'ctrl_' + k + '.mp3', 0.95, 0); VOX.next = Math.max(VOX.next, performance.now() / 1000 + 4.5); }
{ const T_ = { en: ['RADIO VOICE', 'On', 'Off'], zh: ['無線電語音', '開', '關'], ja: ['無線音声', 'オン', 'オフ'], ko: ['무전 음성', '켬', '끔'] }; for (const l in T_) T_[l].forEach((t, i) => { STR[l]['vox' + i] = t; }); }
{ const A_ = { en: 'Radio voices are AI-generated (Qwen3-TTS).', zh: '無線電語音為 AI 合成（Qwen3-TTS）。', ja: '無線音声は AI 合成です（Qwen3-TTS）。', ko: '무전 음성은 AI 합성입니다(Qwen3-TTS).' }; for (const l in A_) STR[l].legal += '<br>' + A_[l] + (l === 'zh' ? '<br>© 米哈遊版權所有。《崩壞：星穹鐵道》素材的權利歸米哈遊所有，其他內容的相關權利、利益均歸各自所有者享有。' : '<br>© All rights reserved by miHoYo. Other properties and any right, title, and interest thereof and therein (intellectual property rights included) not derived from Honkai: Star Rail belong to their respective owners.'); }   // 《崩壞：星穹鐵道》同人創作指引（大陸版 V2.0／國際版 V1.0）要求的聲明，原文照放
/* build 74：關閉配音時，字幕仍照語音的節奏走（原本長度變成 0，連續對話每句只閃半秒） */
{ const base = applyCueLang; applyCueLang = function (l) { if (VOICE_SEL !== 'off') return base(l); VOICE_SEL = 'follow'; try { base(l); } finally { VOICE_SEL = 'off'; } CUES.forEach((c) => { c.voice = null; }); }; }
