/* Toy 版專用（在遊戲腳本之前執行）：語音音效合併包、滑鼠鎖定備援、手機提示 */
(function () {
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

  /* 2. 平台若把遊戲放在不允許鎖定滑鼠的框架裡：改用一般滑鼠移動量操作，Esc 仍可暫停 */
  var fake = null, ok = false, errs = 0, req = Element.prototype.requestPointerLock, ex = document.exitPointerLock, D = Object.getOwnPropertyDescriptor(Document.prototype, 'pointerLockElement');
  if (req && D) {
    var fire = function () { document.dispatchEvent(new Event('pointerlockchange')); };
    var useFake = function (el) { if (fake || ok) return; fake = el; window.TOY_NOLOCK = true; fire(); };
    Object.defineProperty(document, 'pointerLockElement', { configurable: true, get: function () { return fake || D.get.call(document); } });
    var last = null;
    Element.prototype.requestPointerLock = function () {
      var el = this; last = el; if (window.TOY_NOLOCK) { if (!fake) { fake = el; fire(); } return Promise.resolve(); }
      var r; try { r = req.apply(el, arguments); } catch (e) { useFake(el); return Promise.resolve(); }
      return r && r.catch ? r.catch(function (e) { if (e && e.name === 'SecurityError') useFake(el); }) : r;
    };
    document.exitPointerLock = function () { if (fake) { fake = null; fire(); } else ex.call(document); };
    document.addEventListener('pointerlockchange', function () { if (D.get.call(document)) ok = true; });
    document.addEventListener('pointerlockerror', function () { if (!ok && ++errs >= 2 && last) useFake(last); });
    addEventListener('keydown', function (e) { if (e.code === 'Escape' && fake) { e.preventDefault(); e.stopImmediatePropagation(); document.exitPointerLock(); } }, true);
  }

  /* 3. 沒有滑鼠的裝置（手機、平板）：先提示，不下載幾十 MB 的素材 */
  window.TOY_READY = new Promise(function (go) {
    if (matchMedia('(any-pointer: fine)').matches) return go();
    var T = { zh: ['请用电脑打开', '这个作品需要键盘和鼠标，手机和平板暂时无法操作。', '仍要进入'], en: ['Open this on a computer', 'It needs a keyboard and mouse. Phones and tablets are not supported yet.', 'Continue anyway'], ja: ['パソコンで開いてください', 'キーボードとマウスが必要です。スマートフォンとタブレットにはまだ対応していません。', 'このまま進む'], ko: ['컴퓨터에서 열어 주세요', '키보드와 마우스가 필요합니다. 휴대폰과 태블릿은 아직 지원하지 않습니다.', '그래도 계속'] };
    var t = T[(navigator.language || 'zh').slice(0, 2)] || T.en, d = document.createElement('div'); d.id = 'toy-pc';
    d.innerHTML = '<h1></h1><p></p><button type="button"></button>'; d.children[0].textContent = t[0]; d.children[1].textContent = t[1]; d.children[2].textContent = t[2];
    d.children[2].onclick = function () { d.remove(); go(); }; document.body.appendChild(d);
  });
})();
