# Space War — Blender 建模腳本

所有艦艇與 Irontomb 的 GLB 都由這裡的 Python 腳本程序化生成，輸出到 `assets/space-war/models/`。

## 執行
- 無頭（CI／雲端）：`pip install bpy`（Python 3.11），然後
  `python -I build_ships.py --out ../../../assets/space-war/models [frigate cruiser dread xzd ipc hss moon whale butterfly debris irontomb]`
- Blender GUI／Blender MCP：在 Scripting 或透過 MCP `execute_blender_code` 載入 `shiplib.py` 與 `build_ships.py`，呼叫 `BUILDERS[name](out_dir)`。

## 約定
- 建模座標：x 右、y 前、z 上；匯出時繞 Z 轉 180°，使前方 = glTF +Z（與遊戲一致）。
- 錨點以 Empty 匯出：`HP_COCKPIT`、`HP_ENGINE_n`、`HP_GUN_n`、`HP_NAV_n`、`HP_CORE`（Irontomb）。
- 顏色以顯示值撰寫（遊戲不做 sRGB 轉換、無 tone mapping）。
- 新增模型：在 `build_ships.py` 寫 builder → 加進 `BUILDERS` → 在 `sw-assets.js` 的 `MANIFEST` 登記目標長度。

## 精雕（網頁 v3）
`refine_ship.py <模型資料夾> <名稱>…`：其餘八艘（frigate ipc hss xzd ipc_sid whale fighter ipc_fighter），保留原配色；每艘的分件大小、舷窗、砲塔、凸件設定在檔頭 `CFG`。
`refine_cruiser.py`：在既有模型上重繪貼圖（底色／發光／金屬粗糙／法線）並重做細節幾何，不改外形。
保留原 UV 與零件名，爆炸斷片會沿用新貼圖；錨點與前後長度不變。輸出另存 `*_v3.glb`，原檔（v2 使用）不覆蓋。
`moon_build.py <輸出.glb>`：螺絲星（星球級母艦），依官方美術整顆重建（`moon_v3.glb`）。
`make_lod.py <模型資料夾>`：遠距簡化模型 `*_lod.glb`（只有幾何，材質沿用完整模型）。改了 frigate／cruiser／ipc／whale 之後要重跑。
