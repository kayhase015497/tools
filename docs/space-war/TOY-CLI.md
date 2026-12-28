# Bilibili Toy 指令速查（使用者在自己電腦的 PowerShell 執行）

作品：https://www.bilibili.com/toy/Amphoreusfinale/index.html
Toy 編號：推測是 `70440781352960`（取自正式頁面的遊戲網址，未經 `toy mylist` 核對）

| 要做什麼 | 指令 |
|---|---|
| 登入（過期就重跑） | `toy login` |
| 看我的作品與編號 | `toy mylist` |
| 看我的影片與 BV 號（只列已過審） | `toy video mine` |
| **把影片綁到 Toy** | `toy video bind BV號`（會列出作品讓你選），或 `toy video bind BV號 --toy 編號` |
| 看這個 Toy 綁了哪些影片 | `toy video list`（參數見 `--help`） |
| 解除綁定 | `toy video unbind`（參數見 `--help`） |
| 更新遊戲（先預覽） | `toy update 編號 "C:\路徑\檔案.zip"`，確認後同一行加 `--yes` 送審 |
| 看流量 | `toy stats 編號` |
| 查任何指令的用法 | 後面加 `--help` |

## `toy update [編號] [路徑]` 可用參數（2026-12-26 截圖）
`--title` 名稱、`--poster` 封面、`--icon` 圖標（≤512KB、≤1024px）、`--category` 分類（GAME 等）、`--theme dark|light`、`--visibility link-only|password|public`、`--access-password`、`--watermark`／`--watermark=false`、`--app-only`／`--app-only=false`、`--activity 活動代碼`（`--activity ""` 取消參加）、`--yes` 直接送審。不傳的項目維持線上現狀。
- **沒有「支持边看边玩」的開關**，要改只能到網頁的更新頁。
- 直接打 `toy update` 不加參數，會一步步引導選作品和要改的內容。

## 注意
- 影片可填 BV 號，或 av 號的純數字。
- 綁定即時生效，不用審核。一個 Toy 可綁多支影片；一支影片只能綁一個 Toy，已綁別的要先在那邊 unbind。重複綁定不會出錯。
- `accepts 1 arg(s), received 0`＝指令後面漏填 BV 號。
- Deploy Token、密碼等憑證不要寫進這份文件（repo 是公開的）。

來源：`toy video bind --help`（使用者 2026-12-26 截圖）、github.com/bilibili/toy 的 `skills/toy/SKILL.md`。

## 更新 Godot 專案時 `git pull` 說會覆蓋本機變更
原因：Godot 編輯器會自動改寫 `.import`、`project.godot`。先關掉 Godot，再執行（改動會收進 stash，不會刪掉；不要 `git stash pop`，重開 Godot 會自動重新匯入）：
```
git stash
git pull
```
