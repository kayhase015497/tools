# Space War 自動化測試腳本

在 repo 根目錄先啟動靜態伺服器：`python3 -m http.server 8765`，再於本目錄執行（需要 Node + Playwright、Python + Pillow/numpy）。

| 腳本 | 用途 |
|---|---|
| `v2t.js [low\|high] [頁面名]` | 開頁面、等遊戲就緒，回報 JS 錯誤／警告 |
| `parity.js <low\|high> <v1\|v2>` | 以固定亂數種子拍 6 個固定場景（`par/` 目錄），用來比對 v1 與 v2 的畫面一致性 |
| `pdiff.py <low\|high>` | 比對 `par/` 內 v1 與 v2 的截圖：平均差異、亮度，並輸出並排圖 `cmp_*.png` |
| `gpu.js` | 檢查無頭瀏覽器能否使用 WebGPU（SwiftShader 軟體後端，慢但可用） |

> v1 頁面使用 CDN 的 Three.js r128；沙盒連不到 CDN 時，需自備 `three.min.js` 並用 Playwright 的 `route` 提供（參考 parity.js 內 v1 分支）。

## WebGPU 驗證（v3 build 48 起）
雲端容器有軟體版 WebGPU，但一輸出到畫布就會崩潰，畫到離屏目標則正常。
- `node wgsl.js`：逐一編譯網頁 v3 的 46 個材質與後處理（WebGPU 與 WebGL2 各一次），改材質後必跑。需先在 repo 根目錄開 `python3 -m http.server 8765`。

## 步態（v3 build 87 起）
- `node gait.js [--dump 檔案]`：九種移動方式 × 30／60／144 fps，檢查腳滑、腿長、關節上限、關節跳動、循環與步頻，不需要瀏覽器。
- `node struct.js clash`：結構破壞整場對戰（軍團飛彈對象、各艦缺損、每步耗時）；Godot 對應 `godot/tools/struct_sim.gd`（無畫面可跑）。
- `godot --headless --path godot -s tools/gait_parity.gd -- <dump 檔>`：Godot 版逐幀對照。

## 陣亡演出（v3 build 88 起）
- `node death_flow.js`：十種陣亡 × 兩種機型，檢查散架零件數、黑幕、倒數、重生後清除（共用 `pw.js`，會停用滑鼠鎖定：無頭瀏覽器鎖定滑鼠會無限吃記憶體）。
- Godot：`KIND=fgt,ifgt godot --headless --path godot --fixed-fps 30 -- --dev=<絕對路徑>/godot/tools/death_flow.gd --demo-cam --auto-start=clash`。
