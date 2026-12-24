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
  { const vr = document.createElement('div'); vr.className = 'b-grp'; vr.id = 'b-voxsel'; vr.innerHTML = '<label data-i="vox0"></label><button class="b-btn" data-v="on" data-i="vox1" type="button"></button><button class="b-btn" data-v="off" data-i="vox2" type="button"></button>'; vr.addEventListener('click', (e) => { const b = e.target.closest('button'); if (!b) return; VOX.on = b.dataset.v === 'on'; if (!VOX.on) FPVAudio.radioStop(); try { localStorage.setItem('sw-radio', b.dataset.v); } catch (x) {} setSel('#b-voxsel', b.dataset.v); }); $('#b-keys').before(vr); setTimeout(() => setSel('#b-voxsel', VOX.on ? 'on' : 'off')); }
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
/* v3 build 49：選單整理——主畫面只留模式、角色、出擊；其餘收進「設定」與「操作」兩個分頁 */
(function () {
  const TXT = { en: ['Settings', 'Controls', 'FLEET SIZE', 'DISPLAY', 'SOUND', 'PRESENTATION', 'LANGUAGE'], zh: ['設定', '操作', '艦隊規模', '畫面', '聲音', '演出', '語言'], ja: ['設定', '操作', '艦隊規模', '表示', 'サウンド', '演出', '言語'], ko: ['설정', '조작', '함대 규모', '화면', '소리', '연출', '언어'] };
  for (const l in TXT) TXT[l].forEach((t, i) => { STR[l]['menu' + i] = t; });
  const ti = $('#b-title'), css = document.createElement('style');
  css.textContent = `#b-title{justify-content:safe center;gap:clamp(8px,1.5vh,14px)} #b-tabs{display:flex;gap:10px;flex-wrap:wrap;justify-content:center} .b-panel{display:none;width:min(94vw,980px);background:rgba(10,18,34,.72);border:1px solid var(--line);padding:clamp(12px,2vh,20px) clamp(12px,2vw,26px);border-radius:4px} .b-panel.on{display:block} .b-panel h3{font:700 11px "Space Mono","Noto Sans TC",monospace;letter-spacing:.24em;color:var(--gold);text-align:left;margin:14px 0 8px;border-bottom:1px solid rgba(255,217,138,.18);padding-bottom:5px} .b-panel h3:first-child{margin-top:0} .b-panel .b-grp{justify-content:flex-start;margin:7px 0} .b-panel .b-grp>label:first-child{min-width:96px;text-align:left} .b-panel .b-btn{padding:6px 13px} .b-panel #b-keys{display:grid;margin:0 auto;gap:6px 28px} #b-go{font-size:15px;padding:13px 34px;background:rgba(24,70,120,.85);color:#fff;border-color:rgba(143,230,255,.6)} #b-go:hover{background:rgba(36,98,164,.95)} #b-vol,#b-pov{justify-content:flex-start!important}`; document.head.appendChild(css);
  const mk = (id) => { const p = document.createElement('div'); p.className = 'b-panel'; p.id = id; return p; }, set = mk('b-p-set'), keys = mk('b-p-keys'), h = (k) => { const e = document.createElement('h3'); e.dataset.i = k; set.appendChild(e); }, mv = (...ids) => ids.forEach((q) => { const e = document.querySelector(q); if (e) set.appendChild(e); });
  h('menu3'); mv('#b-tiersel', '#b-scalesel', '#b-boomsel'); h('menu5'); mv('#b-launchsel', '#b-cinesel', '#b-pov'); h('menu4'); mv('#b-vol', '#b-voxsel'); h('menu6'); mv('#b-langsel', '#b-voicesel'); keys.appendChild($('#b-keys')); const fl = document.querySelector('#b-scalesel label'); if (fl) fl.dataset.i = 'menu2';
  const go = $('#b-go').parentElement, tabs = document.createElement('div'); tabs.id = 'b-tabs'; const btn = (k, p) => { const b = document.createElement('button'); b.className = 'b-btn'; b.type = 'button'; b.dataset.i = k; b.addEventListener('click', () => { const on = !p.classList.contains('on'); [set, keys].forEach((q) => q.classList.remove('on')); tabs.querySelectorAll('button').forEach((q) => q.classList.remove('on')); if (on) { p.classList.add('on'); b.classList.add('on'); } }); tabs.appendChild(b); return b; };
  btn('menu0', set); const kb = btn('menu1', keys); $('#b-hint-t').after(go); go.after(tabs); tabs.after(set, keys); const bench = document.getElementById('b-benchgo'); if (bench) tabs.appendChild(bench); else setTimeout(() => { const q = document.getElementById('b-benchgo'); if (q) tabs.appendChild(q); });
  if (innerHeight > 760) kb.click(); applyLang(G.lang); setSel('#b-mode', selMode); setSel('#b-rolesel', selRole); setSel('#b-voicesel', VOICE_SEL);
})();
