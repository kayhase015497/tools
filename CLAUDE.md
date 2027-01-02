# tools — 自製工具集

各種自製小工具，部署於 GitHub Pages。

## 部署

- **平台**：GitHub Pages，repo: `kayhase015497/tools`
- **上線網址**：`https://kayhase015497.github.io/tools/`
- **觸發條件**：push 到 `main` branch 後，CI 自動部署（約 2~5 分鐘）
- **工作流程**：`.github/workflows/static.yml`（純靜態，無 build step）；部署時會先刪掉 `godot/`、`godot-rift/`、`tools-src/`、`docs/`，網站不可引用這些資料夾

## 目錄結構

```
tools/
├── index.html          # 工具集首頁（列出所有工具的入口）
├── CLAUDE.md           # 本文件
├── gadget/             # 各工具 HTML 檔案放這裡
│   └── ...
├── .github/
│   └── workflows/
│       └── static.yml  # GitHub Pages 部署
└── assets/             # 共用圖片、字體（如有需要）
```

## 開發慣例

### Branch
- 所有新功能在 feature branch 開發，完成後 merge 到 `main`
- Claude Code session 自動分配 branch

### 頁面風格（所有 HTML 都應遵守）
- **語言**：繁體中文（zh-Hant）
- **主題**：深色（背景 `#0b0f1a`）
- **字型**：`Noto Sans TC`（中文）+ `Space Mono`（數字/標籤/code）
- **設計系統**：無框架，純 CSS + Vanilla JS
- **CSS 命名空間**：每個工具 class 加前綴（如 `.mytool-`），防止污染
- **RWD**：行動優先，用 `clamp()` 處理字型大小

### 新增工具 SOP

1. 在 `gadget/` 建立 `<tool-name>.html`
2. 採用深色主題、繁中、Space Mono 標籤
3. CSS class 加工具名稱前綴防衝突
4. 在 `index.html` 的 `#th-grid` 裡新增一張 `.th-card`（`<a>` 標籤）
5. Merge 到 `main` 觸發部署

### index.html 新增卡片範例

```html
<a class="th-card" href="gadget/my-tool.html">
  <div class="th-card-name">工具名稱</div>
  <div class="th-card-desc">一兩句說明這個工具做什麼</div>
  <div class="th-card-tags">
    <span class="th-tag">標籤</span>
  </div>
</a>
```

### 常用外部資源（CDN）
- D3.js v7：`https://cdn.jsdelivr.net/npm/d3@7/dist/d3.min.js`
- Google Fonts：Noto Sans TC / Space Mono

## 太空戰專案目標（使用者 2026-10-24 指定，務必記住）
- **以網頁 v2 版（`gadget/space-war-battle-v2.html`）為基礎，大幅提升畫面品質。** 玩法、劇本、UI 以 v2 為基礎。
- **2026-12-24 起主線是網頁 v3**（`gadget/space-war-battle-v3.html`），`docs/space-war/ROADMAP-AAA.md` 的 30 批已完成（build 49），目前 build 108（75、91、94、96、98～100、103 跳過）。**2026-12-25 使用者下令 Godot 版（`godot/`）跟上並推到 3A 上限**：G1～G9 已完成（目前 Godot build 108），見 `docs/space-war/GODOT-AAA-PLAN.md`；兩版都等試玩回饋。
- **鐵墓是靜止的、沒有肢體語言**，只有末日毀滅全場時雙手舉劍、屈肘（80～90 度）握拳往下捅（使用者 2026-12-25／26 指定）；不要替它加其他動作。靜止時手指放鬆微彎（固定姿勢，不可伸直）。姿勢在網頁 `battle-render.js` 的 `poseTombArms` 與 `battle.gd` 的 `_pose_tomb_arms`，兩邊一起改。
- **材質方向**（使用者 2026-12-26 指定）：黑塔空間站要乾淨俐落、白色部分越近越像潔淨陶瓷；人類聯軍是乾淨的金屬板拼接，貼近才有拉絲紋（海軍艦艇感）；軍團航母的甲殼質感維持不動。**不要加髒污、刮痕、雜亂板塊。** 近距離細節在 `godot/shaders/near.gdshaderinc` 與 `assets/space-war/v3/engine/near-detail.js`，兩邊公式要一起改；改完跑 `wgsl.js`＋`shader-scope.js`。
- **黑塔空間站內裝**（build 83）：發射軌道要全封閉、不要窗戶（使用者 2026-12-28 指定）。`tools-src/blender/space-war/build_hangar.py`（加 `hi`＝Godot 虛擬幾何用），招牌圖集 `make_signs.py`；改完要更新 `pack/hangar_v3.glb`、`godot/assets/models/hangar.glb` 與 `godot/data/vgeo/hangar.vg`（`build_vgeo.mjs 名稱=檔案#節點`）。材質表在 `cabin-mat.js` 與 `cabin.gd`／`hangar.gd`，網頁的暗色刻意調亮。Godot 的靜態場景優先用虛擬幾何（使用者指定）。
- **接觸陰影與柔邊爆炸**（網頁 `engine/ao.js`、`engine/soft.js`；Godot `contact_ao.gd`／`.glsl`）：兩邊公式要一起改；使用者要求保留退回空間，設定選單的開關不可拿掉。陰影不可壓到發光處與煙火。改完跑 `tools-src/test/space-war/post.js`。
- **船艦毀損**（使用者 2026-12-27 指定）：不可再整艘發橘，炸開前後的外觀必須連續。彈孔紀錄在網頁 `legacy/sw-damage.js`／Godot `hull_damage.gd`，著色在 `engine/hull-damage.js`／`damage.gdshaderinc`＋`ship_break.gdshader`，兩邊一起改；換斷片模型後重跑 `tools-src/damage/frag_cuts.py`。
- **艦體結構破壞**（build 89，使用者 2026-12-29 指定；試作：軍團航母、公司巡洋艦、仙舟巡洋艦＝「競鋒級」，黑塔空間站與仙舟無畏級先不動）：飛彈真的炸掉結構、越炸越深；雷射與快砲只磨淺坑、永不打穿；缺口燃燒＋頻繁電弧；最後接上現有斷裂。燒熔亮度以使用者認可的截圖為準（只在缺口與艙內亮，不要調暗）。競鋒級纖瘦，`TOUGH` 參數讓它較堅固。規則在 `sw-struct.js`／`hull_struct.gd`，著色在 `hull-damage.js`（`cutLook`、`gutsMaterial`）／`hull_surface.gdshaderinc`、`hull_guts.gdshader`，兩邊一起改。換這三艘的模型後要重跑 `tools-src/blender/space-war/build_struct.py`，更新 `pack/guts/`、`godot/assets/models/guts/`、`godot/data/hull_struct.json`；改完跑 `struct.js`。
- **粒子砲（光束）**（build 95，使用者 2026-12-30 回報 Godot 看起來變少）：Godot 原本只能同時畫 24 條，艦隊加倍後（build 31 起）超過的只算傷害、畫面看不到；現在用 MultiMesh 一次畫完（`beam_mm`，上限 192）。大會戰同時最多約 80 條，改艦隊規模或砲數時要確認 `visible_instance_count` 跟得上。**build 108 才找到真正原因**：網頁的光束保證最少約 4 像素寬，Godot 照實際寬度畫、遠處不到 1 像素被反鋸齒抹掉；現在用 `ship_beam.gdshader`（公式同 `nodes.js` 的 `beamMaterial`，兩邊一起改），每發兩道、從不同砲口射出。使用者要的是「漫天細長紅藍光束」，不可再變細或變少。
- **光束熔痕**（build 95）：命中點沿船殼拖行，留下白熱→橘紅→焦黑的熔痕。紀錄在損傷貼圖 26 欄起（每艘 6 道），`sw-damage.js` 的 `track`／`burn`、`hull_damage.gd` 同名函式；著色在 `hull-damage.js`／`damage.gdshaderinc`，兩邊一起改。
- **黑塔空間站、仙舟無畏級的毀損**（build 95，使用者指定超硬、只能淺淺挖掉一點）：不走格子挖空（一格 70 公尺，試過會挖出懸空碎塊），改在表面開淺坑、坑裡是假艙室（`skin`，44 欄起、最多 12 個）；同一處再打不會更深。公司巡洋艦比照競鋒級加硬（`TOUGH`／`BULK`）；軍團航母不調，保留打下去缺一塊的手感。
- **假艙室**（build 93，使用者 2026-12-30 提議的 interior mapping）：缺口與斷裂面的甲板、隔牆用著色器算出一間間有視差的艙室，不放模型；結構破壞本身仍是真的立體破壞（挖空、垮塌、斷開），只有表面細節是視覺技巧。公式在 `hull-damage.js` 的 `rooms`／`damage.gdshaderinc` 的 `rooms`，兩邊一起改；斷裂面只零散露出幾間（鋪滿會像磚牆）。真的甲板因此抽疏（`build_struct.py` 的 `Dk`）。這個做法之後也可用在城市、空間站內部與新關卡。
- **軍團航母的飛彈只打聯軍大艦，不可攻擊玩家戰機**（使用者 2026-12-29 指定，難度維持現狀）；傷害是從光束撥過來的，總火力不變。
- Godot 著色器讀大編號不可用「＋0.5 再取整」：超過 838 萬會進位錯，航母曾因此破面（build 89 修正）。
- **效能原則**（build 92，使用者 2026-12-30：加功能要同時顧 FPS，優化先量再改、畫面不能變）：網頁艦隊在 `sw-fleet.js` 逐艘視野剔除；受損版著色器離破口遠的像素提早結束、遠處用 `__cutFar`；骨架在頂點階段就收掉看不到的片（遮罩 A＝破口附近）；座艙遮板（`COCKMASK`／`cabin.gd` 的 `_mask_step`）讓座艙後面不重畫。改這些要用 `perf_fleet.js`／`godot/tools/perf_fleet.gd` 量改前改後並比對截圖。單行程式中間不要插 `//` 註解（會吃掉後半行，已中招三次）。
- **Godot 的 CPU 優化**（build 94）：駕駛員模式的小艦照班表思考（`battle.gd` 的 `due`），沒輪到的 `pos` 停在 `t_ai` 那一刻，由 `battle_core.cpp` 的 `sync` 推算；要畫標記用 `combat_hud.gd` 的 `at(e)`，不要直接拿 `e.pos`。艦隊名單有增減要加 `spawn_n`。找目標用 `near_of`／`rand_big`（C++），掃大艦用 `bigs()`，不要每幀掃整個艦隊。出擊時的戰場遮板在 `cabin.gd` 的 `_hangar_mask`（出口尺寸寫在 `MOUTH`，改機庫模型要一起改）。量測：`tools-src/godot/perf/cpu_frame.gd`（無畫面、約 5 秒）、平衡對照 `balance.gd`，用 `--headless --fixed-fps 30 -- --dev=<絕對路徑> --demo-cam --auto-start=clash` 跑；一定要新舊版交替比，單看一次會被雜訊騙。實機紀錄在 `docs/space-war/BENCH-LOG.md`。
- **主角飛行員的聲音**（使用者 2026-12-28 指定）：只有呼吸、用力聲、嗆咳，不要慘叫、哀號或台詞；同一時間只能有一個聲音。男聲要像男聲（用音高驗收，中位數約 300 Hz 以下）。網頁 `sw-death.js` 的 `pv`＋`FPVAudio.breath`，Godot `death.gd` 的 `_say`，兩邊一起改。
- **主角戰機散架**（使用者 2026-12-29 指定）：陣亡要看得到自己那架（星槎／公司戰機）散開，不可只飄一片座艙。零件 `build_fighter_wreck.py`，方案表在 `sw-wreck.js`／`fighter_wreck.gd`，兩邊一起改。結束順順淡到全黑＋白字 RESPAWN IN 倒數，不用紅字。
- **抬頭顯示器**（使用者 2026-12-29 指定）：四款樣式（預設「簡潔」，原本那套「全息戰術」要保留）＋四種鎖定框，設定頁要有即時展示。`sw-hud.js`／`combat_hud.gd` 的 STYLES 表兩邊一起改；顯示的數字必須是遊戲真的規則；準心、鎖定框、前置點不吃視差。
- **戰鬥 HUD 訊息**（build 90，使用者 2026-12-29 指定要有帶入感）：做成飛控電腦的儀表，不是跳字——提示卡（展開線、逐字解碼、`[L]` 自動畫成鍵帽）、進場隧道、飛彈掛架、警告箭頭。短訊固定在準心上方、儀表固定在下方。左側擊殺通知與任務、右側無線電、劇情台詞使用者說不用調整。畫法在 `sw-hud.js` 的 `hprompts`／`combat_hud.gd` 的 `_prompts`，兩邊一起改；新訊息走 `hudNote`／`note`，不要另外直接畫字。
- **下機走路的步態**（build 87）：鏡頭、手臂、雙腿、腳步聲都由 `sw-gait.js`／`gait.gd` 的同一個相位推出，兩邊公式要一起改；改完跑 `gait.js --dump <檔>` 與 `godot/tools/gait_parity.gd`。身體模型 `build_walker.py`（關節高度與步態常數要一致）。
- **防空快砲的甩動只能來自追瞄**（使用者 2026-12-26 指定）：砲塔慣性＋轉速上限，戰機急轉、掠過、換目標時自然拉出弧線；不要另外加亂甩。改砲塔參數後要重新對齊命中量，不可偷偷改變難度。
- **會戰模式的聯軍增援**（build 97，使用者 2026-12-31 指定）：直接折躍到黑塔空間站或仙舟無畏級身邊（`_rally_point`／`rallyPoint`），不可再去螺絲星（太遠，趕不到戰場）；自由與故事模式維持原樣。使用者回報巡洋艦掉得比以前快、連輸三場，但指定**先不要調數值**，等試玩新進場方式再說。整場戰況模擬：`tools-src/godot/perf/war.gd`（環境變數 SD＝種子）。
- **蟲群任務**（build 100，使用者 2026-12-31 指定，規則與現況見 `docs/space-war/SWARM-PLAN.md`）：選單第四個（最後一個）模式 `swarm`，場景沿用會戰（判斷場景用 `clashy()`，不要只寫 `game_mode == "clash"`）。規則在 `swarm.hpp`，網頁是 `legacy/sw-swarm.js`，兩邊一起改；平衡參數是 `swarm.gd` 的 `t_*`，改完跑 `perf/swarm_war.gd`（1x～4x、多個種子；目標：沒有玩家也守得住空間站）。**量測腳本不可多呼叫 `swarm_step`**（build 104 前這樣把平衡測錯，實機 2x 一分鐘就輸）。次蟄蟲撞空間站用獨立的 `t_kami`。**build 105（使用者 2026-12-31 指定，目的是「整個畫面都是蟲」）**：真蟄蟲每 10 秒分裂（`t_breed`，常駐到上限的 65%），每 42 秒增援照舊；王蟲每次繁殖把活著的蟲全部翻倍（`swarm_twice`，每 45 秒）；上限 3.2 萬（高）／2.4 萬（平衡）／1.2 萬（低），依艦隊規模打折；蟲群關卡不放螺絲星。剛分裂或攻擊完的蟲會先盤旋（狀態 4，`swirl`），畫面才會鋪滿。難度目標：沒有玩家時險勝（空間站剩 17～49%）。網頁與 Toy 從 build 108 起也有分裂與翻倍（上限 2500／6000／8000／10000，參數 `SWT`，模擬用 `test/space-war/swarm_war.js`；遠處的蟲要放大並亮起餘燼，不然有幾千隻也看不到）。配樂是〈Eyes In The Void〉（Scott Buckley，CC-BY 4.0，標題畫面的版權說明必須保留作者、授權與網址）；曲子起伏大，檔案已拉平響度並比主題曲大一點（使用者回報太小聲）；Toy 不放、沿用主題曲。蟲不在 `enemies` 裡，要當目標時用 `swarm.ref_of(編號)` 拿替身。王蟲藍色、不可改紫。**色調基準**（使用者 2026-12-31 認可為「心目中的完美色調」，build 102）：深藍行星逆光、王蟲近乎剪影只露青光、近處的蟲是黑影、遠處是橘紅洋紅混色的細小餘燼；蟲只有眼睛、發光孔與水晶亮，俯衝時水晶才亮起，王蟲蓄力時才大亮。參數在 `bug.gdshader`（`shell_k`／`ember_k`／`far_k`）、`bug-mat.js`、`_gloom_step`（天空 0.72，王蟲登場 0.52），兩邊一起改，不要再調亮。官方參考圖不可提交進公開 repo。
- **陸戰 FPS〈格拉默的餘燼〉已獨立成 `godot-rift/` 專案**（使用者 2027-01-01 要求拆分；太空戰 `godot/` 不再含陸戰，兩邊互不引用，各自有 `project.godot` 與 C++ 擴充）。**第二輪（R38～R65，目標 DOOM Eternal）已完成（2027-01-02），紀錄在 `docs/rift/ROADMAP-2.md`**，之後依試玩與 F4 結果做；第一輪 `ROADMAP-AAA.md` 已完成；舊設計在 `docs/rift/RIFT-PLAN.md`。重點：
  - **R1～R30 已完成（2027-01-02，R36 實機兩場景平均 101～116、1% 低點 76 以上，見 `docs/rift/BENCH-LOG.md`）**，之後依試玩回饋做。**網頁版與 Toy 先不要放。**
  - 場景兩個（`RiftGame.level`：plains／forest）；任務 `rift_field.gd`、支援 `rift_support.gd`、首領 `rift_boss.gd`、蟲的碎塊與貼花 `rift_debris.gd`、工事分階段碎裂 `rift_break.gd`（碎塊由 `tools-src/rift/fracture.py` 預切成 `data/rift/frag.bin`，改 `models.py` 的工事外形後要重跑；截圖驗證用 `tools/break_view.gd`）、隊友語音 `rift_vox.gd`、配樂 `rift_music.gd`。首領用 `core.boss(id, 護甲)`：只能處決、不會被打死。
  - 素材管線在 `tools-src/rift/`：`sfx/`（CC0 錄音）、`tex/`（CC0 掃描材質）、`music/score.py`、`squad_lines.py`、`forest.py`、`veg.py`；來源記在 `docs/rift/*-CREDITS.md`，新增素材要補。材質陣列由 `RiftKit.pbr()` 讀 `assets/pbr/`。
  - **移動與動作**（使用者 2027-01-02 試玩 R35 後指定）：主角與隊友的移動速度＝**一般人**（R96，使用者試玩 R95 後改的：主角小跑 3.8、全力跑 6.6；隊友最高約 6 公尺／秒），推進器衝刺、突進、連段追擊也等比例放慢約六成，不可再調快，走跑一律用 Ajian Motion 的真人動作。全員低姿態起跑與跨欄都試過，使用者覺得醜，不要再做；**壓低上半身衝刺只混給部分隊友**（R43，使用者提供漫畫草圖指定：不要看起來很單一），另有單手撐地落地（`x_hero`）、飛身拳（`fly_punch`）。高機動力只表現在閃避、QTE 連段與隊友連段。
  - **隊友會自動連段**（同日指定，要熱鬧）：rift.hpp 的狀態 9（`chain_`），招式由 `RiftMotion.moves()` 在啟動時從 `rift_moves.gd` 取樣；同時人數 `set_chain`。玩家連段中按跳躍鍵可收招。
  - **QTE 不可有連打**（2027-01-02：鍵盤太吵）：一律用按住蓄力（`hold`）。F 肉搏依情況挑招（`rift_duel.gd` 的 HIGH／DASH／NEAR），拳頭不可佔多數；新招要過 `contact_test.gd`（擊中瞬間拳腳要貼到蟲）。**招式以真人武術為主**（R41，使用者同意導入 CMU 動捕）：`tools-src/rift/motion/kungfu.py` 的 `PICK` 挑片段 → `data/rift/kungfu.bin`，名稱 `k_` 開頭；先用 `find` 看人偶圖再挑；授權說明在 `MOTION-CREDITS.md`，原始 BVH 不可提交。真人動作的角度要用四元數融合（`RiftSam._mix`），直接內插會亂甩。
  - **薩姆裝甲款式**（R47，使用者 2027-01-02 指定並提供參考圖）：0＝Type-IV（原本普通常見的薩姆，`sam.py`）、1＝重裝甲型、2＝Firefly Type-V（最新型，鋼灰＋紅面罩金角紅飾帶）、3＝肩砲型（左肩大砲，平時收在背後、開火才架到肩上）。後三款在 `tools-src/rift/sam2.py`，色票在 `RiftSam.SKIN_PAL`；骨架共用，新動作不必另外處理。隊友配置在 rift.hpp `army_add` 的 `a.sk`（重砲手一律肩砲型；重裝甲減傷、Type-V 較會連段），數量上限 `CP` 與 `rift_army.gd` 要一致。改完用 `tools/skin_view.gd` 看轉面圖。參考圖（官方與同人）不可提交。
  - **站姿要配合地形**（R42，使用者 2027-01-02 指定：斜坡上不可浮空立正或空中跑步）：隊友與第一人稱的腿在 rift.hpp 的 `feet_`，QTE 中的主角在 `RiftSam.feet`；地面著色器的頂點要對準高度圖像素中心（`rift_terrain.gdshader` 的 +0.5），否則畫面與物理地面會差幾公分。改完跑 `slope_test.gd`（`SLOPE OK`）。
  - **慣性**（R48，使用者 2027-01-02 指定：折返、急停的慣性反應對玩家視覺回饋很重要）：隊友不可瞬間變向，高速變向要播折返／切步／急停片段，**戰鬥中也要看得到**；上半身用彈簧甩動、轉身頭先轉。規則在 `ROADMAP-2.md`「慣性規則」，之後蟲與新動作都照做。
  - **處決與特寫**（R48，使用者要更多超近距離特寫）：處決串在 `rift_moves.gd` 的 `FINISH`，特寫在 `rift_duel.gd` 的 `_close`；特寫要短、打完馬上切回，小蟲只在大收尾與反擊用，免得暈。手砲三模式用 1／2／3 或滾輪。機制改完跑 `mech_test.gd`（`MECH OK`）。
  - **隊友繪製**（R51）：整台機甲一個網格、零件編號放 UV.x，矩陣放貼圖，列號藏在實例位移 x（上下兩半張輪流寫，TAA 的動態向量才對）；`rift_army.gdshader` 和 `rift_prop.gdshader` 共用 `rift_prop_body.gdshaderinc`。加裝甲款式不會再增加四倍批次。
  - **戰場佈景**（R57、R58）：`rift_scape.gd`。彈坑與壕溝在地形、物理、擺放物件之前就挖進高度圖；劇情任務不挖（`world.scape`）。墜毀艦與天邊艦隊的模型由 `tools-src/rift/wreck/build.py` 從太空戰的艦模減面產生。
  - **鏡頭衝擊**（R59）：`rift_lens.gd`，選單可調到 0，不可拿掉這個選項。
  - **音效第二版**（R97，使用者要求誇張、慢動作要有低頻變音）：`build2.py`＋`pack2.sh`，播放規則在 `docs/rift/ROADMAP-4.md`；慢動作變音在 `rift_slowmo.gd`、蟲翅膀在 `rift_wings.gd`。
  - **聲音**（R60～R63）：新音效加在 `tools-src/rift/sfx/build.py` 的 S 表，原始錄音用 `fetch.py` 重抓；配樂第四層「重型」要設環境變數 `SFXRAW`。濾波後要重新拉滿音量（`hi()`），不然高頻層聽不見。匯入新音檔要一分鐘以上，不可用短時限中斷。
  - **第三輪（T1～，2027-01-02 起，目標畫面 DOOM Eternal／Anthem、打擊感 快打旋風 6／魔物獵人）**：計畫與審查紀錄在 `docs/rift/ROADMAP-3.md`；每 5 項給審查 agent 看截圖再調整（使用者指定）。
  - **第四輪（R95～，2027-01-02 起）**：計畫與規則在 `docs/rift/ROADMAP-4.md`。使用者指定：受傷時 HUD 不可晃動或歪斜（會妨礙叫支援）；QTE 按鍵提示一律固定在**畫面左手邊**（R96 改，取代原本跟著接觸點的做法）；**接招與等按鍵時主角和周圍都慢動作，按下去恢復正常，下一次接招再慢**（`rift_duel.gd` 的 `slk`／`waiting()`、`rift.gd` 的 `want`）；選單有簡易模式（只按 F 或長按 F，`RiftQte.easy`）；衝刺路徑上的蟲一併撞死（難度略降沒關係）；連段要像快打旋風 6／DOA6，**換招不可回到預備姿勢或插入飛撲**，腰部以上要有扭轉和側傾。換 `kungfu.bin` 後重跑 `tools-src/rift/motion/links.py`；改招式、銜接、鏡頭跑 `flow_test.gd`（`FLOW OK`）。坡上腳步的公式在 rift.hpp 的 `feet_`，隊友與第一人稱的腿共用。效能優化等使用者開口再做。
  - **天上的裝飾蟲**（使用者 2027-01-02 指定）：用正式蟲模型＋虛擬幾何（`flock.vg`、`vg_flock_cull.glsl`）；改 `bugs.py` 後要重跑 `tools-src/rift/flock.py`＋`build_vgeo.mjs`。
  - 第三輪新增的檢查，每批都跑：`terrain_test.gd`（`TERRAIN OK`）、`frame_test.gd`（`FRAME OK`）、`rider_test.gd`（`RIDER OK`）。改地形後用 `field_bot.gd` 多種子和上一版比受傷量。
  - **飛踢處決**（R80，`rift_rider.gd`）：大蟲收尾時至少隔 20 秒播一次完整分鏡，跳躍鍵跳過；改完跑 `tools/rider_test.gd`（`RIDER OK`）。停格期間不可移動主角位置（`_touch` 的鎖定），否則特效會和拳腳分家。
  - **平原＝森林那顆星球的末期**（使用者 2027-01-02 指定）：空曠、大峽谷式岩層與方山、墜毀戰艦保留；廢墟都低矮（3 公尺以下）、半埋，不可放高樓。大型景物由 `tools-src/rift/sculpt/` 雕刻，擺放在 `rift_land.gd`，碰撞只放柱腳、河床與主路要淨空。
  - **太陡的坡**（R44，使用者指定）：往下用棒球盜壘姿勢滑（`steal`、`steal_hand` 側身撐地、`steal_squat` 半蹲，隨機混用，**都要腳先到，不可頭朝前撲壘**；rift.hpp 狀態 10、`rift_player.gd` 的 `slide`）＋揚塵（`RiftGame.slide_dust`）；往上隊友開噴射飛上去，不可在陡坡上用走的。
  - **打擊感是第二輪的主軸**（2027-01-02 指定）：規格在 `ROADMAP-2.md`「重點：打擊感」，做任何招式、受擊、音效都要對照；細則是同檔的「打擊感規則」（R45，使用者提供的 Capcom 規格），改完跑 `feel_test.gd`（`FEEL OK`）。
  - **隊友要主動接敵**，不可站著等（同日指定）；機器人會印「發呆」「近戰」比例。
  - **隊友語音**（同日指定）：編號用無線電呼號（洞么兩三四五六拐八勾），不圍著主角轉，語氣是「大家都是砲灰」。台詞在 `tools-src/rift/squad_lines.py`；改台詞要重錄四語，沒錄好的語言不要列進 `rift_vox.gd` 的 `READY`（目前四語都已錄好）。
  - **蟲量**（R96，使用者指定縮到三分之一，取代先前「蟲要多」）：`DIFF` 的 alive 147／220／293（上限 417），劇情任務也除以三；隊友槍法同步收斂，把怪留給玩家。**大小蟲平常都用飛的，偶爾才落地**（rift.hpp 的 `ld`／`nl`、`hov`），靠近獵物壓低到胸口高；飛行與落地後的速度都是原本一半（`SLOW`）。霰射是一槍一發重砲、小蟲一槍斃命，貫穿砲一槍穿整排。
  - **第一人稱手砲**收在右下角、斜斜指向準心，左手在左下角（參考毀滅巫師的構圖，使用者指定），不可整隻伸直；第三人稱演出時兩隻手臂要隱藏。
  - 人體動作庫（R33，使用者 2027-01-02 指定導入）：Ajian Motion 200 段（MIT，`docs/rift/MOTION-CREDITS.md` 的授權全文要保留；「阿笺」角色是非商業授權，不可放進來）。`tools-src/rift/motion/bake.py` 轉到鐵騎骨架 → `data/rift/motion.bin`；遊戲用哪幾段在 `rift_motion.gd` 的 `ACTS`（順序＝rift.hpp 的 `A_*`）；改完跑 `tools/motion_test.gd`（`MOTION OK`），截圖用 `motion_view.gd`。
  - 岩石走虛擬幾何（`rift_vgeo.gd`、`vg_rock.gdshader`，外觀與 `rift_prop.gdshader` 的岩石同一套，兩邊一起改；`--no-vg`／`--no-occ` 可關）。改 `rock()` 外形要重跑 `rocks_hi.py`＋`build_vgeo.mjs`。**實機 FPS 看使用者按 F4（或暫停選單「效能測試」）的結果**，拿到後記進 `docs/rift/ROADMAP-AAA.md`。
  - `KaijuC_Ref/`（使用者要的參考 repo，只在本機、已忽略）沒有授權，只學做法，筆記在 `docs/rift/KAIJU-NOTES.md`。
  - `RiftGame.opt` 只讀得到預設字典裡有的鍵，新增設定一定要補預設值（難度曾因此沒生效）。無限連段會擋住劇情，推進條件要寫進 `cut_chain()`。
  - **QTE 連段**（使用者覺得很好玩，是核心）：`rift_duel.gd`。按鍵只用 QWER／ASDF；幼蟄蟲、次蟄蟲、蝕蟲一鍵一隻，真蟄蟲維持四拍；打完自動衝向下一隻；逾時只是結束、按錯才受傷。
  - 隊友 AI 在 `tools-src/rift-native/src/rift.hpp` 的 `army_step`（班、職責、打法、繞路、噴射脫困）；編譯 `tools-src/rift-native/build.sh <暫存夾> all`。
  - 參考樣板：DOOM Eternal、DOOM: The Dark Ages、Starship Troopers: Extermination、Helldivers 2（機制）；只取機制與感覺。陸戰的材質要有磨損髒污（太空戰「乾淨」的規則不適用）。手砲平時放下的規則不變。
  - **使用者用 Godot 4.8**：雲端也抓 4.8（github.com/godotengine/godot-builds 的 4.8-stable）跑一次有畫面的 `err_scan.gd`；4.7 測不到的錯誤已經漏過一次。用副本跑，不要讓 4.8 改寫 repo 裡的匯入檔。
  - 每批都跑：`field_bot.gd`（平原戰機器人：死亡、連段、隊友卡住比例要 <1%）、`rift_scene_test.gd`（`RIFT SCENE OK`）、`rift_anim_test.gd`（`ANIM OK`）、`load_all.gd`（0 警告）、`story_flow.gd`（`STORY OK`）、`quit_stress.sh`（0 異常）、`err_scan.gd`（輸出裡的 ERROR 要 0 條；R36 就是只看 SCRIPT ERROR，漏掉引擎錯誤洗版）。森林加 `--rift-level=forest`，首領加 `--rift-test=boss|king`。上線前 `build.sh <夾> all`。官方影片、設定圖、拆包模型不可提交。
- **主題無線電**（build 106，使用者 2026-12-31 提供台詞與四語譯名，聲線已認可「完美」，不要改）：蟲群與鐵墓篇（故事、自由、會戰共用）各一套，分存護（公司艦）與仙舟（仙舟艦）兩陣營，每陣營男女各一聲線；僚機與友艦都會說。台詞只改 `tools-src/audio/radio_lines.py` 的 `SWARM`／`TOMB`，再用 `build_radio.py` 的 `say`／`mix`／`text`／`godot` 產生。標記 m＝要有螺絲星、t＝要有已現身的鐵墓（會戰沒有）、s＝大艦也能說；規則在 `battle.gd` 的 `_theme_line`／`sw-radio.js` 的 `voxTheme`，兩邊一起改。劇情台詞優先，快到劇情台詞時不開口。通用句刪到剩 22 句（使用者指定刪沒有主題感的），標 'w' 的蟲群也用。**主題台詞優先、通用句只填空檔**（至少隔 5 秒、同一句 60 秒內不重複，主題句 90 秒），改規則後要實際跑一段看台詞流，不能只測函式。**主題台詞有專屬頻道**（build 107，使用者 2027-01-01 指定）：與太空站管制（彈射、發射、補給）同級、可重疊，任何訊息都不可切斷它，劇情台詞響起時只壓低；右側字幕要等語音真的播完才退場，也不可被其他訊息擠掉（`theme_p`／`_radio_trim`、`FPVAudio.theme`／`radioTrim`）。Toy 只放中文主題語音（24 kbps），英日韓只有字幕。
- **戰鬥體驗以網頁 v2 為標準**（使用者 2026-12-26 指定）：敵軍密度、手感要與 v2 相當。改敵軍數量、防空火力、AI 或平衡後，用 `tools-src/test/space-war/presence.js` 對照 v2／v3；難度問題不要靠減少敵軍來解。
- 分工：Claude 自行實作、驗證、合併，使用者只負責試玩並回饋（記在 `docs/space-war/FEEDBACK-CHECKLIST.md`）；版號看 F3 面板的 `v3 build N`（Godot 看 HUD 右上）。
- 網頁 v3 改模型後要重新打包：`tools-src/pack/pack_glb.mjs` → `models/pack/`；改材質後跑 `tools-src/test/space-war/wgsl.js` 驗證 WebGPU。改實例化或資料上傳後跑 `gpu-sync.js`（bad 要全空）。
- **聯軍六艘大艦（build 82 起）由 `tools-src/blender/allied/ship_*.py` 程序建模**，不再用 TRIPO 模型；改完跑同資料夾的 `install.sh`（見該處 README），會一併更新網頁、Godot 與 `ships.vg`。使用者指定：仙舟無畏級沒有大綠球；不要加橫桿式天線（無畏級完全沒有，空間站只留官方圖上的長桿）；公司戰機不動；空間站白殼要大片陶瓷、極少接縫。無畏級的穹頂城市在 `city.py`，`AX_HI=1` 輸出 `xzd_hi.glb` 給 Godot 虛擬幾何用。
- Godot 改艦艇模型後要跑 `tools-src/godot/sync_models.sh`，再用 `tools-src/vgeo/build_vgeo.mjs` 重建 `godot/data/vgeo/ships.vg`；雲端測試用 `godot/tools/dev_run.sh`。新增 `class_name` 後要先 `--import` 一次。
- **上線前後都要跑 `tools-src/test/space-war/load_smoke.js`**（無快取冷啟動；上線後對正式網址再跑一次）。build 68 就是漏了這步，線上整個打不開。importmap 必須在任何 modulepreload／module script 之前。
- **Godot 用到 `WorkerThreadPool` 的地方，都要在 `battle.gd` 的 `_exit_tree` 等它結束**（build 96：船艦破壞的背景計算沒等，關遊戲或回主選單約四成機率當機）。改完跑 `tools-src/godot/perf/quit_stress.sh`（異常要是 0）。
- **Godot 要維持 0 條腳本警告**（build 98 清掉 80 條，免得真正的錯誤被淹沒）：`yes c | godot -d --headless --path godot -- --dev=<載入全部腳本的 .gd>` 會列出來。刻意的寫法用檔頭的 `@warning_ignore_start`；不要改 `project.godot`（編輯器會改寫它，使用者 git pull 會被擋）。
- 新增 Godot 腳本要連 `.uid` 一起提交（漏了會讓使用者 git pull 被擋）。改末日或故事模式後跑有畫面的 `godot/tools/doom_flow.gd`（要印 `DOOM OK`）。
- **Godot 每次上線前要跑有畫面的 `godot/tools/launch_flow.gd`**（出擊、停機坪、降落各階段；最後要印 `LAUNCH OK` 且沒有 SCRIPT ERROR）。build 89／90 就是只測自動開局，漏掉停機坪，開局直接當機。改 `vgeo.gd` 時 `hangar_vg.gd` 要一起改。
- Godot 的重計算在 C++（`tools-src/godot-native/`，`build.sh` 編出 `godot/native/bin/`；載入失敗自動退回 GDScript，`--no-native` 可強制）。改公式時 `battle.gd` 與 `battle_core.cpp` 要一起改，再跑 `native_parity.gd` 對照。
- **Bilibili Toy 上傳包**：`tools-src/toy/`（`npm i` 後 `node build_toy.mjs <輸出夾>`，再跑 `test_toy.mjs`）。上限 50 MB。劇情角色配音與音樂都放（使用者 2026-12-26 決定，非營利）；官方若要求移除，用 `--no-story-voice`／`--no-bgm` 重新出包。不得加入收費功能；`node_modules` 不要提交。
  - **已上架**（2026-12-26）：`https://www.bilibili.com/toy/Amphoreusfinale/index.html`，後綴 `Amphoreusfinale` 不可改。更新由使用者在自己電腦跑 `toy update <編號> <zip>`（官方 CLI，說明在 github.com/bilibili/toy），不要新建作品。使用者上傳的檔名是 b75、內容為 build 74，所以從 **build 76** 起，每包都要換新版號。最近一包是 build 108（2027-01-02，49.0 MB，幾乎到上限；再加東西前要先瘦身；不放蟲群配樂，使用者指定）。包內有簡繁兩套腳本（預設簡體，語言選單可換繁體，使用者 2026-12-29 指定），換的時候會重新整理，戰鬥中則等回主選單才套用；改完跑 `test_hant.mjs`。影片頁小視窗不能鎖滑鼠，操作走 `shim.js`：小視窗＝搖桿式，全螢幕＝原本滑鼠操作（碰邊續轉），Esc 離開全螢幕換回搖桿式（使用者 2026-12-27 指定；`test_toy.mjs nolock` 測）。
  - 使用者忘記 toy 指令時，查 `docs/space-war/TOY-CLI.md` 回答（綁影片、更新、看流量）。
- **iPad 平板模式**（陀螺儀操作戰機）：只有構想，使用者 2027-01-01 說先不做、存著；等使用者開口再動工，見 `docs/space-war/TABLET-PLAN.md`。
- 規劃與進度：`docs/space-war/ROADMAP-AAA.md`（Godot：`GODOT-AAA-PLAN.md`）；網頁 v2 凍結為基準，不改動。

## 專用 Agents（`.claude/agents/`）
- `godot-specialist`、`technical-artist`、`performance-analyst`：改寫自 Claude Code Game Studios（MIT），已移除「每次寫檔先問」流程，沿用本專案「Claude 自行實作、驗證、合併」的工作方式。Godot／畫質／效能相關任務可交給它們。
