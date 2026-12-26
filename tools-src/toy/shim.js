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

  /* 2. 影片頁的小視窗等處不允許鎖定滑鼠：改成搖桿式操作。游標離畫面中心越遠轉得越快，不會因為游標碰到邊緣而失控；
   *    游標離開畫面自動回正，點到畫面外就暫停。做法是攔下真的 mousemove，每幀送出等效的移動量，遊戲程式不用改（飛行員、砲手、走動、拍照都適用） */
  var TX = { zh: ['小窗模式：光标离中心越远，转向越快', '全屏'], en: ['Window mode: move the cursor away from the center to turn faster', 'Fullscreen'], ja: ['ウィンドウモード：カーソルが中心から離れるほど速く旋回', '全画面'], ko: ['창 모드: 커서가 중심에서 멀수록 빠르게 회전', '전체 화면'] };
  var tx = function () { try { return TX[G.lang] || TX.en; } catch (e) { return TX.zh; } };
  var fake = null, hard = false, ok = false, last = null, req = Element.prototype.requestPointerLock, ex = document.exitPointerLock, D = Object.getOwnPropertyDescriptor(Document.prototype, 'pointerLockElement');
  if (req && D) {
    var real = function () { return D.get.call(document); }, fire = function () { document.dispatchEvent(new Event('pointerlockchange')); };
    var px = 0, py = 0, sx = 0, sy = 0, held = false, t0 = 0, ring = null, tip = null;
    var ui = function (on) {
      if (on && !ring) { ring = document.createElement('div'); ring.style.cssText = 'position:fixed;left:50%;top:50%;width:84vmin;height:84vmin;margin:-42vmin 0 0 -42vmin;border:1px solid rgba(143,230,255,.2);border-radius:50%;pointer-events:none;z-index:4'; tip = document.createElement('div'); tip.style.cssText = 'position:fixed;left:50%;bottom:14%;transform:translateX(-50%);padding:8px 14px;background:rgba(5,10,20,.82);color:#d9f3ff;font-size:14px;line-height:1.5;pointer-events:none;z-index:30;transition:opacity .6s;text-align:center'; document.body.append(ring, tip); }
      if (!ring) return; ring.style.display = on ? '' : 'none'; if (on && !tip.dataset.n) { tip.dataset.n = 1; tip.textContent = tx()[0]; setTimeout(function () { tip.style.opacity = 0; }, 7000); } if (!on) tip.style.opacity = 0;
    };
    var useFake = function (el, h) { hard = hard || h; if (fake || ok || !el) return; fake = el; window.TOY_NOLOCK = true; sx = sy = px = py = 0; t0 = 0; ui(true); fire(); requestAnimationFrame(tick); };
    var curve = function (v) { var a = Math.min(1, Math.max(0, (Math.abs(v) - .06) / .94)); return Math.sign(v) * (a * .35 + a * a * .65); };
    var tick = function (t) {
      if (!fake) return; requestAnimationFrame(tick); var dt = t0 ? Math.min(.05, (t - t0) / 1000) : 0; t0 = t; if (!dt) return;
      var k = 1 - Math.exp(-dt * 14); sx += (px - sx) * k; sy += (py - sy) * k; var role = ''; try { role = G.role; if (G.paused) return; } catch (e) {}
      var v = role === 'gunner' ? 460 : 940, mx = curve(sx) * v * dt, my = curve(sy) * v * dt; if (!mx && !my) return;
      var e = new MouseEvent('mousemove', { movementX: mx, movementY: my, bubbles: true }); if (Math.abs(e.movementX - mx) > .01) { Object.defineProperty(e, 'movementX', { value: mx }); Object.defineProperty(e, 'movementY', { value: my }); }   // 有些瀏覽器會把移動量取整數
      e.toy = 1; fake.dispatchEvent(e);
    };
    addEventListener('mousemove', function (e) {
      if (!fake || e.toy) return; e.stopImmediatePropagation(); var r = .42 * Math.min(innerWidth, innerHeight), x = (e.clientX - innerWidth / 2) / r, y = (e.clientY - innerHeight / 2) / r, l = Math.hypot(x, y) || 1, m = Math.min(1, l) / l; px = x * m; py = y * m;
    }, true);
    document.documentElement.addEventListener('mouseleave', function () { if (!held) px = py = 0; });
    addEventListener('mousedown', function () { held = true; if (fake && !hard) try { var r = req.call(fake); if (r && r.catch) r.catch(function () {}); } catch (e) {} }, true);   // 只是暫時鎖不到的，每次點擊再試一次
    addEventListener('mouseup', function (e) { held = !!e.buttons; if (!held && fake && (e.clientX < 0 || e.clientY < 0 || e.clientX > innerWidth || e.clientY > innerHeight)) px = py = 0; }, true);
    addEventListener('blur', function () { held = false; if (fake) document.exitPointerLock(); });
    Object.defineProperty(document, 'pointerLockElement', { configurable: true, get: function () { return fake || real(); } });
    Element.prototype.requestPointerLock = function () {
      var el = this; last = el; if (hard) { useFake(el, true); return Promise.resolve(); }
      var r; try { r = req.apply(el, arguments); } catch (e) { useFake(el, e && e.name === 'SecurityError'); return Promise.resolve(); }
      return r && r.catch ? r.catch(function (e) { if (e && e.name === 'SecurityError') useFake(el, true); }) : r;
    };
    document.exitPointerLock = function () { if (fake) { fake = null; ui(false); fire(); } else ex.call(document); };
    document.addEventListener('pointerlockchange', function () { if (real()) { ok = true; hard = false; window.TOY_NOLOCK = false; if (fake) { fake = null; ui(false); } } }, true);
    document.addEventListener('pointerlockerror', function () { if (!ok) useFake(last, false); });
    addEventListener('keydown', function (e) { if (e.code === 'Escape' && fake) { e.preventDefault(); e.stopImmediatePropagation(); document.exitPointerLock(); } }, true);
  }
  /* 主選單的全螢幕按鈕（平台允許時才出現） */
  if (document.fullscreenEnabled) { var wait = setInterval(function () { var go = document.querySelector('.m-act'); if (!go) return; clearInterval(wait); var b = document.createElement('button'); b.className = 'b-btn'; b.type = 'button'; b.id = 'toy-fs'; b.onclick = function () { document.fullscreenElement ? document.exitFullscreen() : document.documentElement.requestFullscreen().catch(function () { b.remove(); }); }; var lab = function () { b.textContent = tx()[1]; }; lab(); document.addEventListener('click', function () { setTimeout(lab, 0); }); go.append(b); }, 400); }

  /* 3. 沒有滑鼠的裝置（手機、平板）：先提示，不下載幾十 MB 的素材 */
  window.TOY_READY = new Promise(function (go) {
    if (matchMedia('(any-pointer: fine)').matches) return go();
    var T = { zh: ['请用电脑打开', '这个作品需要键盘和鼠标，手机和平板暂时无法操作。', '仍要进入'], en: ['Open this on a computer', 'It needs a keyboard and mouse. Phones and tablets are not supported yet.', 'Continue anyway'], ja: ['パソコンで開いてください', 'キーボードとマウスが必要です。スマートフォンとタブレットにはまだ対応していません。', 'このまま進む'], ko: ['컴퓨터에서 열어 주세요', '키보드와 마우스가 필요합니다. 휴대폰과 태블릿은 아직 지원하지 않습니다.', '그래도 계속'] };
    var t = T[(navigator.language || 'zh').slice(0, 2)] || T.en, d = document.createElement('div'); d.id = 'toy-pc';
    d.innerHTML = '<h1></h1><p></p><button type="button"></button>'; d.children[0].textContent = t[0]; d.children[1].textContent = t[1]; d.children[2].textContent = t[2];
    d.children[2].onclick = function () { d.remove(); go(); }; document.body.appendChild(d);
  });
})();
