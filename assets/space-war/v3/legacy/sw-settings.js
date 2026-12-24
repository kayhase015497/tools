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
  // v3 build 33：鏡頭感三個滑桿＋「減少暈眩」一鍵歸零
  { const pr = document.createElement('div'); pr.id = 'b-pov'; pr.className = 'b-grp'; pr.style.cssText = row.style.cssText; const ins = [];
    [['head', 'k'], ['shake', 'shakeK'], ['fov', 'fovK']].forEach(([key, prop], i) => {
      const lab = document.createElement('label'); lab.style.cssText = 'display:flex;align-items:center;gap:8px;'; const name = document.createElement('span'); name.dataset.i = 'pov' + i;
      const inp = document.createElement('input'); inp.type = 'range'; inp.min = 0; inp.max = 150; inp.step = 10; inp.value = Math.round(POV[prop] * 100); inp.style.cssText = 'width:110px;accent-color:#8fe6ff;';
      const num = document.createElement('b'); num.style.cssText = 'font-family:"Space Mono",monospace;min-width:4ch;text-align:right;'; const set = (v, save) => { inp.value = v; num.textContent = v + '%'; POV[prop] = v / 100; if (save) try { localStorage.setItem('sw-pov-' + key, v / 100); } catch (e) {} };
      set(inp.value); inp.addEventListener('input', () => set(+inp.value, true)); inp.addEventListener('change', () => inp.blur()); lab.append(name, inp, num); pr.appendChild(lab); ins.push(set);
    });
    const b = document.createElement('button'); b.className = 'b-btn'; b.type = 'button'; b.dataset.i = 'pov3'; b.addEventListener('click', () => { const off = POV.k + POV.shakeK + POV.fovK > 0; ins.forEach((f) => f(off ? 0 : 100, true)); }); pr.appendChild(b); $('#b-keys').before(pr); }
  { const lr = document.createElement('div'); lr.className = 'b-grp'; lr.id = 'b-launchsel'; lr.innerHTML = '<label data-i="lnch0"></label>' + ['auto', 'short', 'off'].map((v, i) => `<button class="b-btn" data-v="${v}" data-i="lnch${i + 1}" type="button"></button>`).join('');
    lr.addEventListener('click', (e) => { const b = e.target.closest('button'); if (!b) return; LAUNCH.pref = b.dataset.v; try { localStorage.setItem('sw-launch', b.dataset.v); } catch (x) {} setSel('#b-launchsel', b.dataset.v); }); $('#b-keys').before(lr); setTimeout(() => setSel('#b-launchsel', LAUNCH.pref)); }
  { const T4 = { en: ['EXPLOSIONS', 'Simulated', 'Classic'], zh: ['爆炸', '新版（流體模擬）', '舊版'], ja: ['爆発', '新版（流体）', '旧版'], ko: ['폭발', '신규(유체)', '이전'] }; for (const l in T4) T4[l].forEach((t, i) => { STR[l]['boom' + i] = t; });
    const br = document.createElement('div'); br.className = 'b-grp'; br.id = 'b-boomsel'; br.innerHTML = '<label data-i="boom0"></label><button class="b-btn" data-v="sim" data-i="boom1" type="button"></button><button class="b-btn" data-v="classic" data-i="boom2" type="button"></button>'; let cur = 'sim'; try { cur = localStorage.getItem('sw-boom') || 'sim'; } catch (e) {}
    br.addEventListener('click', (e) => { const b = e.target.closest('button'); if (!b) return; if (fx) fx.sim = b.dataset.v === 'sim'; try { localStorage.setItem('sw-boom', b.dataset.v); } catch (x) {} setSel('#b-boomsel', b.dataset.v); }); $('#b-keys').before(br); setTimeout(() => setSel('#b-boomsel', cur)); }
  { const cr = document.createElement('div'); cr.className = 'b-grp'; cr.id = 'b-cinesel'; cr.innerHTML = '<label data-i="cine0"></label><button class="b-btn" data-v="on" data-i="cine1" type="button"></button><button class="b-btn" data-v="off" data-i="cine2" type="button"></button>'; cr.addEventListener('click', (e) => { const b = e.target.closest('button'); if (!b) return; DIR.pref = b.dataset.v === 'on'; try { localStorage.setItem('sw-cine', b.dataset.v); } catch (x) {} setSel('#b-cinesel', b.dataset.v); }); $('#b-keys').before(cr); setTimeout(() => setSel('#b-cinesel', DIR.pref ? 'on' : 'off')); }
  // v3 build 32：畫質檔位（取代舊的高／低切換鈕）
  const QT_ = { en: ['GRAPHICS', 'Low', 'Medium', 'High', 'Ultra'], zh: ['畫質', '低', '中', '高', '極高'], ja: ['画質', '低', '中', '高', '最高'], ko: ['화질', '낮음', '중간', '높음', '최고'] };
  for (const l in QT_) QT_[l].forEach((t, i) => { STR[l]['tier' + i] = t; });
  const qr = document.createElement('div'); qr.className = 'b-grp'; qr.id = 'b-tiersel'; qr.innerHTML = '<label data-i="tier0"></label>' + TIER_NAMES.map((n, i) => `<button class="b-btn" data-v="${n}" data-i="tier${i + 1}" type="button"></button>`).join('');
  qr.addEventListener('click', (e) => { const b = e.target.closest('button'); if (!b) return; try { localStorage.setItem('sw-tier', b.dataset.v); } catch (x) {} window.SW2.TIER_NAME = b.dataset.v; applyTier(TIER_NAMES.indexOf(b.dataset.v)); setSel('#b-tiersel', b.dataset.v); });
  $('#b-keys').before(qr); $('#b-q').style.display = 'none'; setTimeout(() => setSel('#b-tiersel', window.SW2.TIER_NAME));
  $('#b-keys').before(row); applyLang(G.lang); setSel('#b-mode', selMode); setSel('#b-rolesel', selRole); setSel('#b-voicesel', VOICE_SEL);
  document.getElementById('b-title').addEventListener('click', (e) => { if (e.target.closest('button')) FPVAudio.ui(); });
})();
