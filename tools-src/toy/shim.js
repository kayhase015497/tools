/* Toy 版專用（在遊戲腳本之前執行）：語音音效合併包、滑鼠鎖定備援、手機提示 */
(function () {
  /* 0. 簡繁切換：兩套腳本擇一載入，所以換的時候要重新整理。網址參數優先（影片頁的沙盒存不了 localStorage），其次是上次的選擇，預設簡體 */
  var HK = 'toy-hant', qs = new URLSearchParams(location.search), ls = function (k, v) { try { if (v === undefined) return localStorage.getItem(k); localStorage.setItem(k, v); } catch (e) {} return null; };
  var HT = window.TOY_HANT = qs.has('hant') ? qs.get('hant') === '1' : ls(HK) === '1';
  if (qs.has('hant') && !ls('sw-lang')) try { Object.defineProperty(navigator, 'languages', { configurable: true, get: function () { return ['zh']; } }); } catch (e) {}
  if (HT) { document.documentElement.lang = 'zh-Hant'; document.title = '翁法羅斯終章 · 會戰'; document.querySelectorAll('style').forEach(function (s) { s.textContent = s.textContent.split('Noto Sans SC').join('Noto Sans TC'); }); }
  var hantTip = null, setHant = function (v) {
    ls(HK, v ? '1' : '0'); ls('sw-lang', 'zh'); var u = new URL(location.href); u.searchParams.set('hant', v ? '1' : '0'); var on = false; try { on = !!G.started; } catch (e) {} if (!on) { location.replace(u.href); return; }
    try { history.replaceState(null, '', u.href); } catch (e) {} if (!hantTip) { hantTip = document.createElement('div'); hantTip.id = 'toy-hanttip'; hantTip.style.cssText = 'position:fixed;left:50%;top:72px;transform:translateX(-50%);padding:10px 16px;background:rgba(5,10,20,.92);border:1px solid rgba(143,230,255,.5);color:#dff4ff;font:14px "Noto Sans TC","Noto Sans SC",sans-serif;z-index:98;pointer-events:none;transition:opacity .3s'; document.body.append(hantTip); }
    hantTip.textContent = v ? '繁體中文會在回到主選單後套用，目前的戰鬥不受影響' : '简体中文会在回到主菜单后生效，当前战斗不受影响'; hantTip.style.opacity = 1; clearTimeout(hantTip._t); hantTip._t = setTimeout(function () { hantTip.style.opacity = 0; }, 4500);
  };
  var hw = setInterval(function () {   // 語言選單多一顆：目前這套的中文鈕旁邊放另一套
    var z = document.querySelector('.m-top #b-langsel [data-v=zh]'); if (!z) return; clearInterval(hw); var b = document.createElement('button'); b.className = 'b-btn'; b.type = 'button'; b.id = 'toy-hant'; b.lang = HT ? 'zh-Hans' : 'zh-Hant'; b.textContent = HT ? '简体中文' : '繁體中文'; b.onclick = function () { setHant(!HT); }; if (HT) z.before(b); else z.after(b);
  }, 200);
  /* 1. 合併包：幾百個小 mp3 併成少數 .dat，fetch 時切出來，遊戲程式不用改 */
  var IDX = __INDEX__, BUF = {}, nf = window.fetch.bind(window), base = new URL('./g/', location.href).pathname;
  function pack(n) { return BUF[n] || (BUF[n] = nf('./g/' + n + '.dat').then(function (r) { if (!r.ok) throw new Error('pack ' + n); return r.arrayBuffer(); }).catch(function (e) { delete BUF[n]; throw e; })); }
  /* 模型內嵌貼圖用 fetch(blob:) 讀取，平台的 connect-src 不一定放行 blob: → 直接從記憶體回傳 */
  var BL = new Map(), mk = URL.createObjectURL, rm = URL.revokeObjectURL;
  URL.createObjectURL = function (b) { var u = mk.call(URL, b); if (b instanceof Blob) BL.set(u, b); return u; };
  URL.revokeObjectURL = function (u) { BL.delete(u); return rm.call(URL, u); };
  window.fetch = function (u, o) {
    try {
      var s = typeof u === 'string' ? u : u.url || String(u); if (s.slice(0, 5) === 'blob:' && BL.has(s)) return Promise.resolve(new Response(BL.get(s)));
      var p = new URL(typeof u === 'string' ? u : u.url || u, location.href).pathname;
      if (p.indexOf(base) === 0) { var e = IDX[p.slice(base.length)]; if (e) return pack(e[0]).then(function (b) { return new Response(b.slice(e[1], e[1] + e[2]), { status: 200, headers: { 'Content-Type': /json$/.test(p) ? 'application/json' : 'audio/mpeg' } }); }); }
    } catch (x) {}
    return nf(u, o);
  };
  addEventListener('pointerdown', function () { try { var l = VOICE_SEL === 'follow' ? G.lang : VOICE_SEL; if (l !== 'off') pack('voice-' + l).catch(function () {}); } catch (e) {} }, { once: true });

  /* 2. 影片頁的小視窗等處不允許鎖定滑鼠：改成搖桿式操作。游標離畫面中心越遠轉得越快，不會因為游標碰到邊緣而失控；
   *    游標離開畫面自動回正，點到畫面外就暫停。做法是攔下真的 mousemove，每幀送出等效的移動量，遊戲程式不用改（飛行員、砲手、走動、拍照都適用）
   *    全螢幕時換回原本的滑鼠操作：真的移動量直接交給遊戲；鎖不住的游標碰到螢幕邊緣時，往那一側繼續轉（使用者 2026-12-27 指定）。離開全螢幕回到搖桿式 */
  var TX = { zh: ['小窗模式：光标离中心越远，转向越快 · 按 K 全屏', '全屏 [K]', '全屏模式：移动鼠标转向，碰到屏幕边缘会继续转 · Esc 退出全屏 · P 暂停'], en: ['Window mode: move the cursor away from the center to turn faster · K for fullscreen', 'Fullscreen [K]', 'Fullscreen: move the mouse to steer; holding a screen edge keeps turning · Esc to leave · P to pause'], ja: ['ウィンドウモード：カーソルが中心から離れるほど速く旋回・K で全画面', '全画面 [K]', '全画面モード：マウスの移動で旋回、画面端では回り続けます・Esc で終了・P で一時停止'], ko: ['창 모드: 커서가 중심에서 멀수록 빠르게 회전 · K 전체 화면', '전체 화면 [K]', '전체 화면: 마우스를 움직여 회전, 화면 가장자리에서는 계속 회전 · Esc 종료 · P 일시정지'] };
  if (HT) TX.zh = ['小視窗模式：游標離中心越遠，轉向越快 · 按 K 全螢幕', '全螢幕 [K]', '全螢幕模式：移動滑鼠轉向，碰到螢幕邊緣會繼續轉 · Esc 離開全螢幕 · P 暫停'];
  var tx = function () { try { return TX[G.lang] || TX.en; } catch (e) { return TX.zh; } };
  var isFs = function () { return !!document.fullscreenElement || (innerWidth >= screen.width - 2 && innerHeight >= screen.height - 2); };
  var fsToggle = function () { fsT = performance.now(); if (document.fullscreenElement) document.exitFullscreen().catch(function () {}); else document.documentElement.requestFullscreen().catch(function () {}); }, fsT = -1e9, fsSoon = function () { return performance.now() - fsT < 900; };
  var fake = null, small = false, fs = false, ex0 = 0, ey0 = 0, edge = null, hard = false, ok = false, last = null, req = Element.prototype.requestPointerLock, ex = document.exitPointerLock, D = Object.getOwnPropertyDescriptor(Document.prototype, 'pointerLockElement');
  if (req && D) {
    var real = function () { return D.get.call(document); }, fire = function () { document.dispatchEvent(new Event('pointerlockchange')); };
    var px = 0, py = 0, sx = 0, sy = 0, held = false, t0 = 0, ring = null, tip = null;
    var ui = function (on) {
      if (on && !ring) { ring = document.createElement('div'); ring.style.cssText = 'position:fixed;left:50%;top:50%;width:84vmin;height:84vmin;margin:-42vmin 0 0 -42vmin;border:1px solid rgba(143,230,255,.2);border-radius:50%;pointer-events:none;z-index:4'; tip = document.createElement('div'); tip.style.cssText = 'position:fixed;left:50%;bottom:14%;transform:translateX(-50%);padding:8px 14px;background:rgba(5,10,20,.82);color:#d9f3ff;font-size:14px;line-height:1.5;pointer-events:none;z-index:30;transition:opacity .6s;text-align:center;max-width:86vw';
        edge = document.createElement('div'); edge.style.cssText = 'position:fixed;inset:0;pointer-events:none;z-index:4'; var css = document.createElement('style'); css.textContent = 'body.toy-rel,body.toy-rel *{cursor:none!important}'; document.head.append(css); document.body.append(ring, edge, tip); }
      if (!ring) return; ring.style.display = on && !fs ? '' : 'none'; document.body.classList.toggle('toy-rel', !!(on && fs)); edge.style.boxShadow = 'none'; if (!on) { tip.style.opacity = 0; return; }
      var k = fs ? 2 : 0; if (tip.dataset.k !== String(k)) { tip.dataset.k = k; tip.textContent = tx()[k]; tip.style.opacity = 1; clearTimeout(tip._t); tip._t = setTimeout(function () { tip.style.opacity = 0; }, 7000); }
    };
    var mode = function () { var f = isFs(); if (f === fs) return; fs = f; px = py = sx = sy = ex0 = ey0 = 0; ui(!!fake); };
    var useFake = function (el, h) { hard = hard || h; if (h) ok = false; if (fake || ok || !el) return; fake = el; small = true; fs = isFs(); window.TOY_NOLOCK = true; ex0 = ey0 = sx = sy = px = py = 0; t0 = 0; ui(true); fire(); if (!run) { run = true; requestAnimationFrame(tick); } }, run = false;
    var curve = function (v) { var a = Math.min(1, Math.max(0, (Math.abs(v) - .06) / .94)); return Math.sign(v) * (a * .35 + a * a * .65); };
    var tick = function (t) {
      if (!fake) { run = false; return; } requestAnimationFrame(tick); var dt = t0 ? Math.min(.05, (t - t0) / 1000) : 0; t0 = t; if (!dt) return;
      var k = 1 - Math.exp(-dt * 14); sx += (px - sx) * k; sy += (py - sy) * k; var role = ''; try { role = G.role; if (G.paused) return; } catch (e) {}
      var v = role === 'gunner' ? 460 : 940, mx = curve(sx) * v * dt, my = curve(sy) * v * dt;
      if (fs) { mx = ex0 * v * .5 * dt; my = ey0 * v * .5 * dt; }   // 全螢幕：只有游標頂在邊緣時才補移動量
      if (!mx && !my) return;
      var e = new MouseEvent('mousemove', { movementX: mx, movementY: my, bubbles: true }); if (Math.abs(e.movementX - mx) > .01) { Object.defineProperty(e, 'movementX', { value: mx }); Object.defineProperty(e, 'movementY', { value: my }); }   // 有些瀏覽器會把移動量取整數
      e.toy = 1; fake.dispatchEvent(e);
    };
    addEventListener('mousemove', function (e) {
      if (!fake || e.toy) return;
      if (fs) { ex0 = e.clientX <= 1 ? -1 : e.clientX >= innerWidth - 2 ? 1 : 0; ey0 = e.clientY <= 1 ? -1 : e.clientY >= innerHeight - 2 ? 1 : 0; var c = ' 40px -18px rgba(143,230,255,.75)'; edge.style.boxShadow = ex0 || ey0 ? 'inset ' + -ex0 * 26 + 'px ' + -ey0 * 26 + 'px' + c : 'none'; return; }   // 原本的操作：移動量原封不動交給遊戲
      e.stopImmediatePropagation(); var r = .42 * Math.min(innerWidth, innerHeight), x = (e.clientX - innerWidth / 2) / r, y = (e.clientY - innerHeight / 2) / r, l = Math.hypot(x, y) || 1, m = Math.min(1, l) / l; px = x * m; py = y * m;
    }, true);
    document.documentElement.addEventListener('mouseleave', function () { if (!held && !fs) px = py = 0; });
    document.addEventListener('fullscreenchange', function () { fsT = performance.now(); mode(); setTimeout(mode, 300); }); addEventListener('resize', mode);
    addEventListener('mousedown', function () { held = true; if (fake && !hard) try { var r = req.call(fake); if (r && r.catch) r.catch(function () {}); } catch (e) {} }, true);   // 只是暫時鎖不到的，每次點擊再試一次
    addEventListener('mouseup', function (e) { held = !!e.buttons; if (!held && fake && (e.clientX < 0 || e.clientY < 0 || e.clientX > innerWidth || e.clientY > innerHeight)) px = py = 0; }, true);
    addEventListener('blur', function () { held = false; if (fake && !fsSoon()) document.exitPointerLock(); });
    Object.defineProperty(document, 'pointerLockElement', { configurable: true, get: function () { return fake || real(); } });
    Element.prototype.requestPointerLock = function () {
      var el = this; last = el; if (hard) { useFake(el, true); return Promise.resolve(); }
      var r; try { r = req.apply(el, arguments); } catch (e) { useFake(el, e && e.name === 'SecurityError'); return Promise.resolve(); }
      return r && r.catch ? r.catch(function (e) { if (e && e.name === 'SecurityError') useFake(el, true); }) : r;
    };
    document.exitPointerLock = function () { if (fake) { fake = null; ui(false); fire(); } else ex.call(document); };
    document.addEventListener('pointerlockchange', function () { if (real()) { ok = true; hard = false; window.TOY_NOLOCK = false; if (fake) { fake = null; ui(false); } } else if (small && ok && fsSoon() && last && !fake) { ok = false; useFake(last, false); } }, true);   // 全螢幕中曾真的鎖住，退出後接回搖桿式，不跳暫停
    document.addEventListener('pointerlockerror', function () { if (!ok) useFake(last, false); });
    addEventListener('keydown', function (e) { if (e.code === 'Escape' && (document.fullscreenElement || fsSoon())) { e.stopImmediatePropagation(); return; }   // 這次 Esc 是用來離開全螢幕，不要順便暫停
      if (e.code === 'Escape' && fake) { e.preventDefault(); e.stopImmediatePropagation(); document.exitPointerLock(); } }, true);
  }
  /* 全螢幕：主選單按鈕，遊戲中按 K（平台允許時才有） */
  if (document.fullscreenEnabled) {
    addEventListener('keydown', function (e) { if (e.code === 'KeyK' && !e.repeat && !e.ctrlKey && !e.metaKey && !e.altKey) fsToggle(); });
    var wait = setInterval(function () { var go = document.querySelector('.m-act'); if (!go) return; clearInterval(wait); var b = document.createElement('button'); b.className = 'b-btn'; b.type = 'button'; b.id = 'toy-fs'; b.onclick = fsToggle; var lab = function () { b.textContent = tx()[1]; }; lab(); document.addEventListener('click', function () { setTimeout(lab, 0); }); go.append(b); }, 400);
  }

  /* 3. 沒有滑鼠的裝置（手機、平板）：先提示，不下載幾十 MB 的素材 */
  window.TOY_READY = new Promise(function (go) {
    if (matchMedia('(any-pointer: fine)').matches) return go();
    var T = { zh: ['请用电脑打开', '这个作品需要键盘和鼠标，手机和平板暂时无法操作。', '仍要进入'], en: ['Open this on a computer', 'It needs a keyboard and mouse. Phones and tablets are not supported yet.', 'Continue anyway'], ja: ['パソコンで開いてください', 'キーボードとマウスが必要です。スマートフォンとタブレットにはまだ対応していません。', 'このまま進む'], ko: ['컴퓨터에서 열어 주세요', '키보드와 마우스가 필요합니다. 휴대폰과 태블릿은 아직 지원하지 않습니다.', '그래도 계속'] };
    if (HT || /^zh-(TW|HK|MO|Hant)/i.test(navigator.language || '')) T.zh = ['請用電腦開啟', '這個作品需要鍵盤和滑鼠，手機和平板暫時無法操作。', '仍要進入'];
    var t = T[(navigator.language || 'zh').slice(0, 2)] || T.en, d = document.createElement('div'); d.id = 'toy-pc';
    d.innerHTML = '<h1></h1><p></p><button type="button"></button>'; d.children[0].textContent = t[0]; d.children[1].textContent = t[1]; d.children[2].textContent = t[2];
    d.children[2].onclick = function () { d.remove(); go(); }; document.body.appendChild(d);
  });
})();
