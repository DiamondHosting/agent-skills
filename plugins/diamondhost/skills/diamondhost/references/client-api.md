# Client API 退路參考

沒有 MCP 工具時，用 `scripts/dh-api.sh METHOD PATH [BODY]` 呼叫 Client API。以下路徑都相對於基礎網址 `https://panel.diamondhost.tw/api/client`（可用環境變數 `DIAMONDHOST_API_URL` 覆寫），`{server}` 是伺服器短識別碼或 UUID。完整文件：https://docs.diamondhost.tw/docs/client-api

「範圍」欄是 API 金鑰最低需要的權限範圍：唯讀 `read`、可操作 `operate`、完整 `full`。

## 驗證與請求格式

- 標頭：`Authorization: Bearer <金鑰>`、`Accept: application/json`；有 JSON 本文時加 `Content-Type: application/json`。`dh-api.sh` 會自動處理，金鑰只從環境變數 `DIAMONDHOST_API_KEY` 讀取。
- 金鑰格式為 `ptlc_` 開頭、共 48 個字元。
- 回應大多是 `{ "object": ..., "attributes": {...} }` 或 `{ "object": "list", "data": [...] }` 的結構；伺服器識別碼通常在 `attributes.identifier`。

## 伺服器與電源

| 操作 | 對應 MCP 工具 | 方法與路徑 | 本文 | 範圍 |
| --- | --- | --- | --- | --- |
| 列出伺服器 | `list_servers` | `GET /` | | read |
| 伺服器詳細資料 | `get_server` | `GET /servers/{server}` | | read |
| 資源與電源狀態 | `get_server_status` | `GET /servers/{server}/resources` | | read |
| 活動紀錄 | `list_activity` | `GET /servers/{server}/activity` | | read |
| 傳送控制台指令 | `send_command` | `POST /servers/{server}/command` | `{"command":"say hello"}` | operate |
| 電源操作 | `set_power_state` | `POST /servers/{server}/power` | `{"signal":"restart"}`（`start`、`stop`、`restart`、`kill`） | operate |
| 讀取啟動設定 | `get_startup` | `GET /servers/{server}/startup` | | read |
| 修改啟動變數 | `set_startup_variable` | `PUT /servers/{server}/startup/variable` | `{"key":"SERVER_JARFILE","value":"server.jar"}` | operate |
| 連接埠清單 | `list_allocations` | `GET /servers/{server}/network/allocations` | | read |

控制台指令透過 API 送出後不會直接回傳輸出；需要結果時，稍等幾秒再讀 `logs/latest.log`。`GET /servers/{server}/websocket`（即時控制台）在唯讀範圍下不可用。

## 檔案

路徑前綴：`/servers/{server}/files`

| 操作 | 對應 MCP 工具 | 方法與路徑 | 本文 | 範圍 |
| --- | --- | --- | --- | --- |
| 列出目錄 | `list_files` | `GET /list?directory=/plugins` | | read |
| 讀取檔案 | `read_file` | `GET /contents?file=/server.properties` | | read |
| 讀取控制台日誌 | `read_console_log` | `GET /contents?file=/logs/latest.log` | | read |
| 讀取 server.properties | `get_server_properties` | `GET /contents?file=/server.properties` | | read |
| 寫入（覆寫）檔案 | `write_file`、`update_server_properties` | `POST /write?file=/server.properties` | 純文字檔案內容（`DH_CONTENT_TYPE=text/plain`） | operate |
| 重新命名或移動 | `rename_file` | `PUT /rename` | `{"root":"/","files":[{"from":"a.txt","to":"b.txt"}]}` | operate |
| 複製 | | `POST /copy` | `{"location":"/config.yml"}` | operate |
| 建立資料夾 | `create_folder` | `POST /create-folder` | `{"root":"/","name":"plugins"}` | operate |
| 壓縮 | | `POST /compress` | `{"root":"/","files":["world"]}` | operate |
| 解壓縮 | | `POST /decompress` | `{"root":"/","file":"backup.zip"}` | operate |
| 刪除（無法復原） | `delete_files` | `POST /delete` | `{"root":"/","files":["old.txt"]}` | full |

- 查詢參數中的路徑若含空白或特殊字元，要先做 URL 編碼（例如空白寫成 `%20`）。
- `contents` 讀大型檔案（例如很長的 latest.log）會回傳整個檔案，只取需要的結尾部分分析，不要整份貼給使用者。
- 取得上傳網址（`GET /upload`）在唯讀範圍下不可用。

## 備份

路徑前綴：`/servers/{server}/backups`

| 操作 | 對應 MCP 工具 | 方法與路徑 | 本文 | 範圍 |
| --- | --- | --- | --- | --- |
| 列出備份 | `list_backups` | `GET /` | | read |
| 建立備份 | `create_backup` | `POST /` | `{"name":"更新前備份","ignored":"","is_locked":false}` | operate |
| 還原備份（覆蓋目前檔案） | `restore_backup` | `POST /{backup}/restore` | `{"truncate":false}`（`true` 會先清除現有檔案） | full |
| 刪除備份 | `delete_backup` | `DELETE /{backup}` | | full |

## 排程

路徑前綴：`/servers/{server}/schedules`

| 操作 | 對應 MCP 工具 | 方法與路徑 | 本文 | 範圍 |
| --- | --- | --- | --- | --- |
| 列出排程 | `list_schedules` | `GET /` | | read |
| 建立排程 | | `POST /` | 見下方 | operate |
| 更新排程 | | `POST /{schedule}` | 同建立 | operate |
| 立即執行 | `run_schedule` | `POST /{schedule}/execute` | | operate |
| 新增任務 | | `POST /{schedule}/tasks` | 見下方 | operate |
| 更新任務 | | `POST /{schedule}/tasks/{task}` | 同新增 | operate |

建立排程本文：

```json
{
  "name": "每日重啟",
  "minute": "0",
  "hour": "5",
  "day_of_month": "*",
  "month": "*",
  "day_of_week": "*",
  "is_active": true,
  "only_when_online": false
}
```

新增任務本文（`action` 為 `command`、`power` 或 `backup`；`time_offset` 是距離上一個任務的延遲秒數）：

```json
{
  "action": "command",
  "payload": "say 伺服器將在 5 分鐘後重新啟動",
  "time_offset": 0,
  "continue_on_failure": false
}
```

刪除排程或任務屬於刪除操作，執行前要先取得使用者明確同意。

## 玩家管理（Minecraft）

路徑前綴：`/extensions/minecraftplayermanager/servers/{server}`

| 操作 | 對應 `manage_player` 動作 | 方法與路徑 | 本文 | 範圍 |
| --- | --- | --- | --- | --- |
| 玩家、OP、白名單與封鎖清單 | （`list_players`） | `GET /` | | read |
| 加入白名單 | `whitelist_add` | `PUT /whitelist` | `{"name":"Steve"}` | operate |
| 移出白名單 | `whitelist_remove` | `DELETE /whitelist` | `{"uuid":"<玩家 UUID>"}` | operate |
| 給予 OP | `op` | `PUT /op` | `{"name":"Steve"}` | operate |
| 移除 OP | `deop` | `DELETE /op` | `{"uuid":"<玩家 UUID>"}` | operate |
| 踢出 | `kick` | `POST /kick` | `{"uuid":"<玩家 UUID>","reason":"維護"}` | operate |
| 封鎖 | `ban` | `PUT /ban` | `{"name":"Steve","reason":"破壞"}` | operate |
| 解除封鎖 | `unban` | `DELETE /ban` | `{"uuid":"<玩家 UUID>"}` | operate |
| 開關白名單 | | `POST /whitelist/status` | `{"enabled":true}` | operate |

移除類動作要用玩家 UUID，先從 `GET /` 的結果找出對應的 UUID。

## 只能透過 MCP 或面板的功能

以下功能沒有公開文件的 REST 端點，API 退路無法使用，請改用 MCP 或請使用者在面板操作：

- `get_tps`（TPS／MSPT）
- `scan_logs`（日誌分析；退路請自行讀取 `logs/latest.log` 判斷）
- `list_installed_mods`（退路可用 `GET /files/list?directory=/mods` 或 `/plugins` 代替）
- `search_mods`、`install_mod`（Modrinth 搜尋與安裝）
- `reinstall_server`

## 錯誤處理

| 狀態碼 | 意義 | 做法 |
| --- | --- | --- |
| 400 / 422 | 參數格式錯誤或缺少欄位 | 對照本文件修正請求，不要盲目重送。 |
| 401 | 金鑰無效或已刪除 | 停止，請使用者檢查金鑰是否正確、是否已被刪除。 |
| 403 | 金鑰權限範圍不足、來源 IP 不在金鑰的允許清單內、副使用者權限不足，或伺服器不屬於此帳戶 | 不要重試也不要繞過；依上表告訴使用者需要哪個範圍，或請使用者檢查 IP 允許清單。 |
| 404 | 伺服器、檔案或資源不存在 | 確認識別碼與路徑（先 `GET /` 或 `files/list`）。 |
| 409 | 狀態衝突（例如伺服器正在安裝或備份中） | 稍後再試，或先查詢狀態。 |
| 429 | 請求過於頻繁 | 依回應標頭 `Retry-After` 的秒數等待後再試；沒有該標頭時等待 5 秒。最多重試 2 次，之後停止並告知使用者。同一帳戶的所有 API 請求共用額度，不要用迴圈密集輪詢。 |
| 5xx | 面板或節點錯誤 | 等待後重試一次；仍失敗就停止並告知使用者，可能需要聯絡客服。 |

錯誤回應的格式通常為：

```json
{
  "errors": [
    { "code": "NotFoundHttpException", "status": "404", "detail": "The requested resource could not be found." }
  ]
}
```
