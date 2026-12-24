/* sw-settings.js — v3 build 23：標題／暫停畫面的音量滑桿（音樂、音效、語音），記在瀏覽器 */
'use strict';
(function () {
  const TXT = { en: ['Music', 'Effects', 'Voice', 'Bass'], zh: ['音樂', '音效', '語音', '低頻'], ja: ['音楽', '効果音', 'ボイス', '低音'], ko: ['음악', '효과음', '음성', '저음'] };
  ['en', 'zh', 'ja', 'ko'].forEach((l) => { STR[l].volMusic = TXT[l][0]; STR[l].volSfx = TXT[l][1]; STR[l].volVoice = TXT[l][2]; STR[l].volBass = TXT[l][3]; });
  const row = document.createElement('div'); row.id = 'b-vol'; row.className = 'b-grp'; row.style.cssText = 'gap:6px 22px;flex-wrap:wrap;font-size:12px;';
  for (const [kind, key] of [['music', 'volMusic'], ['sfx', 'volSfx'], ['voice', 'volVoice'], ['bass', 'volBass']]) {
    let v = kind === 'bass' ? 0.55 : 1; try { const s = parseFloat(localStorage.getItem('sw-vol-' + kind)); if (s >= 0 && s <= 1) v = s; } catch (e) {}
    const lab = document.createElement('label'); lab.style.cssText = 'display:flex;align-items:center;gap:8px;';
    const name = document.createElement('span'); name.dataset.i = key;
    const inp = document.createElement('input'); inp.type = 'range'; inp.min = 0; inp.max = 100; inp.step = 5; inp.value = Math.round(v * 100); inp.id = 'b-vol-' + kind; inp.style.cssText = 'width:110px;accent-color:#8fe6ff;';
    const num = document.createElement('b'); num.style.cssText = 'font-family:"Space Mono",monospace;min-width:4ch;text-align:right;'; num.textContent = inp.value + '%';
    inp.addEventListener('input', () => { num.textContent = inp.value + '%'; FPVAudio.volume(kind, inp.value / 100); try { localStorage.setItem('sw-vol-' + kind, inp.value / 100); } catch (e) {} });
    inp.addEventListener('change', () => inp.blur());   // 放開就交還鍵盤，避免方向鍵繼續改音量
    lab.append(name, inp, num); row.appendChild(lab); FPVAudio.volume(kind, v);
  }
  // v3 build 32：畫質檔位（取代舊的高／低切換鈕）
  const QT_ = { en: ['GRAPHICS', 'Low', 'Medium', 'High', 'Ultra'], zh: ['畫質', '低', '中', '高', '極高'], ja: ['画質', '低', '中', '高', '最高'], ko: ['화질', '낮음', '중간', '높음', '최고'] };
  for (const l in QT_) QT_[l].forEach((t, i) => { STR[l]['tier' + i] = t; });
  const qr = document.createElement('div'); qr.className = 'b-grp'; qr.id = 'b-tiersel'; qr.innerHTML = '<label data-i="tier0"></label>' + TIER_NAMES.map((n, i) => `<button class="b-btn" data-v="${n}" data-i="tier${i + 1}" type="button"></button>`).join('');
  qr.addEventListener('click', (e) => { const b = e.target.closest('button'); if (!b) return; try { localStorage.setItem('sw-tier', b.dataset.v); } catch (x) {} window.SW2.TIER_NAME = b.dataset.v; applyTier(TIER_NAMES.indexOf(b.dataset.v)); setSel('#b-tiersel', b.dataset.v); });
  $('#b-keys').before(qr); $('#b-q').style.display = 'none'; setTimeout(() => setSel('#b-tiersel', window.SW2.TIER_NAME));
  $('#b-keys').before(row); applyLang(G.lang); setSel('#b-mode', selMode); setSel('#b-rolesel', selRole); setSel('#b-voicesel', VOICE_SEL);
})();
