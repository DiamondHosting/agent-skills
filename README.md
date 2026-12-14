# 鑽石託管 AI Skill 與 MCP 設定

讓 AI 助理（Claude Code、Cursor、VS Code、Codex CLI 等）直接管理你在[鑽石託管](https://diamondhost.tw)的遊戲伺服器：查詢狀態、讀取日誌、診斷開不起來或卡頓、修改設定、安裝插件與模組、備份與排程、管理玩家。

這個儲存庫包含兩樣東西：

- **`diamondhost` Agent Skill**：教 AI 如何正確、安全地操作鑽石託管伺服器的說明與流程（遵循 [Agent Skills](https://agentskills.io) 格式），附帶在沒有 MCP 時使用的 Client API 小工具。
- **Claude Code 外掛**：一次安裝上述 skill，以及連到鑽石託管遠端 MCP 伺服器的設定。

完整說明文件：https://docs.diamondhost.tw/docs/client-api/ai-assistant

## 檔案結構

```text
.claude-plugin/marketplace.json        Claude Code 外掛市集清單
plugins/diamondhost/
├── .claude-plugin/plugin.json         外掛資訊
├── .mcp.json                          遠端 MCP 伺服器設定（讀取 DIAMONDHOST_API_KEY）
└── skills/diamondhost/                Agent Skill 本體（可單獨複製或打包）
    ├── SKILL.md
    ├── references/workflows.md        排錯與操作流程
    ├── references/client-api.md       Client API 退路參考
    └── scripts/dh-api.sh              Client API 的 curl 包裝
scripts/package-skill.sh               產生 Claude.ai 上傳用的 zip
```

## 第一步：建立 API 金鑰

1. 登入[面板](https://dash.diamondhost.tw)，前往「帳戶設定 → API 金鑰」。
2. 建立金鑰，選擇**權限範圍**（建議見下表），並視需要填寫「允許的 IP」。
3. 金鑰（`ptlc_` 開頭）只會顯示一次，請立即存到安全的地方。

| 範圍 | AI 可以做的事 | 建議用途 |
| --- | --- | --- |
| 唯讀 `read` | 查詢伺服器、資源、TPS、檔案、日誌、備份、排程、玩家、模組 | **先從這個開始**：讓 AI 幫你看狀態與排錯，不會改到任何東西 |
| 可操作 `operate` | 唯讀全部，加上傳送指令、開關機、寫入與搬移檔案、建立備份、建立／修改／執行排程、修改設定與啟動變數、管理白名單/OP/封鎖、從 Modrinth 安裝模組與插件 | **日常管理**：熟悉 AI 的操作方式後使用 |
| 完整 `full` | 與登入面板相同，包含刪除檔案（移到回收桶）與備份、還原備份、重灌伺服器、新增或修改排程裡的工作 | **只在真的需要時**建立，用完即刪除 |

排程裡的工作可以設成刪除檔案或輪替備份，所以新增或修改工作只開放給完整範圍；可操作範圍仍可執行既有排程，AI 會先確認排程裡有哪些工作。權限不足的操作會回傳 HTTP 403，AI 會告訴你需要哪個範圍，不會自行繞過。

接著把金鑰設成環境變數 `DIAMONDHOST_API_KEY`（不要寫進任何會被分享或提交的檔案）：

```bash
# macOS / Linux：寫入 ~/.zshrc 或 ~/.bashrc 後重新開啟終端機
export DIAMONDHOST_API_KEY='ptlc_你的金鑰'
```

```powershell
# Windows PowerShell：設定使用者環境變數後重新開啟終端機與編輯器
[Environment]::SetEnvironmentVariable('DIAMONDHOST_API_KEY', 'ptlc_你的金鑰', 'User')
```

## 安裝 Skill

### Claude Code：外掛市集（儲存庫公開後）

在 Claude Code 內執行：

```text
/plugin marketplace add DiamondHosting/agent-skills
/plugin install diamondhost@diamondhost
```

或在終端機執行：

```bash
claude plugin marketplace add DiamondHosting/agent-skills
claude plugin install diamondhost@diamondhost
```

外掛會同時安裝 skill 與 MCP 設定。啟動 Claude Code 前請先設定好 `DIAMONDHOST_API_KEY`，再用 `/mcp` 確認 `diamondhost` 已連線。

> 儲存庫目前尚未公開，公開前只有具備存取權的 GitHub 帳號能加入這個外掛市集。

### Claude Code：手動複製

```bash
git clone https://github.com/DiamondHosting/agent-skills.git
cp -R agent-skills/plugins/diamondhost/skills/diamondhost ~/.claude/skills/
```

放在 `~/.claude/skills/` 對所有專案生效；只想給單一專案使用時，改放到該專案的 `.claude/skills/`。手動複製不會設定 MCP，請另外依下方「設定 MCP」操作。

### Claude.ai（網頁版）

1. 在本儲存庫執行 `scripts/package-skill.sh`，產生 `dist/diamondhost-skill.zip`（zip 內是 `diamondhost/` 資料夾）。
2. 在 Claude.ai 的「Plugins」（或「Customize → Skills」）選擇上傳，選取這個 zip。需要先在設定中開啟程式碼執行功能。

注意：Claude.ai 網頁版的自訂連接器需要 OAuth 登入，鑽石託管目前**尚未支援，之後會提供**。在那之前，Claude.ai 上的 skill 只能提供排錯建議與操作指引（例如分析你貼上的日誌），無法直接操作伺服器。貼日誌前請先遮蔽 IP、密碼等敏感資訊，**不要把 API 金鑰貼到對話中**。

### 其他支援 SKILL.md 的 AI 代理

`plugins/diamondhost/skills/diamondhost` 是標準的 Agent Skills 資料夾，可以直接複製到其他支援 SKILL.md 的工具所讀取的 skills 資料夾（位置請參考各工具文件）。skill 會優先使用 MCP；沒有 MCP 時，若可執行 shell 且已設定 `DIAMONDHOST_API_KEY`，會改用 `scripts/dh-api.sh` 呼叫 Client API。

## 設定 MCP

遠端 MCP 伺服器：

- 網址：`https://dash.diamondhost.tw/api/mcp`
- 傳輸方式：Streamable HTTP
- 驗證：`Authorization: Bearer <API 金鑰>` 標頭
- 支援 MCP 協定版本 2026-07-28、2025-11-25、2025-06-18、2025-03-26

AI 看得到的工具會依金鑰的權限範圍而不同。以下設定都從環境變數讀取金鑰，不要把金鑰直接寫進設定檔。

### Claude Code

安裝外掛時已包含 MCP 設定。只想單獨設定 MCP 時（注意使用**單引號**，讓 Claude Code 在執行時才讀取環境變數，而不是把金鑰寫進設定檔）：

```bash
claude mcp add --transport http --scope user diamondhost https://dash.diamondhost.tw/api/mcp \
  --header 'Authorization: Bearer ${DIAMONDHOST_API_KEY}'
```

### Cursor

編輯 `~/.cursor/mcp.json`（所有專案）或專案內的 `.cursor/mcp.json`：

```json
{
  "mcpServers": {
    "diamondhost": {
      "url": "https://dash.diamondhost.tw/api/mcp",
      "headers": {
        "Authorization": "Bearer ${env:DIAMONDHOST_API_KEY}"
      }
    }
  }
}
```

### VS Code（GitHub Copilot）

在專案建立 `.vscode/mcp.json`。啟動伺服器時 VS Code 會詢問金鑰並以隱藏方式輸入，不需要把金鑰寫進檔案：

```json
{
  "inputs": [
    {
      "type": "promptString",
      "id": "diamondhost-api-key",
      "description": "鑽石託管 API 金鑰（ptlc_ 開頭）",
      "password": true
    }
  ],
  "servers": {
    "diamondhost": {
      "type": "http",
      "url": "https://dash.diamondhost.tw/api/mcp",
      "headers": {
        "Authorization": "Bearer ${input:diamondhost-api-key}"
      }
    }
  }
}
```

VS Code 文件說明 `.vscode/mcp.json` 屬於即將淘汰的 Local harness，新的 Copilot 設定改用 `~/.copilot/mcp-config.json`（不支援 `inputs`，改讀環境變數）：

```json
{
  "mcpServers": {
    "diamondhost": {
      "type": "http",
      "url": "https://dash.diamondhost.tw/api/mcp",
      "headers": {
        "Authorization": "Bearer ${DIAMONDHOST_API_KEY}"
      }
    }
  }
}
```

### Codex CLI

編輯 `~/.codex/config.toml`：

```toml
[mcp_servers.diamondhost]
url = "https://dash.diamondhost.tw/api/mcp"
bearer_token_env_var = "DIAMONDHOST_API_KEY"
```

或執行：

```bash
codex mcp add diamondhost --url https://dash.diamondhost.tw/api/mcp --bearer-token-env-var DIAMONDHOST_API_KEY
```

### Claude.ai 網頁版、ChatGPT 自訂連接器

這兩者需要 OAuth 登入，目前**尚未支援，之後會提供**。

## MCP 工具一覽

| 權限範圍 | 工具 |
| --- | --- |
| 唯讀 | `list_servers`、`get_server`、`get_server_status`、`get_tps`、`list_files`、`read_file`、`read_console_log`、`scan_logs`、`list_backups`、`list_schedules`、`get_startup`、`get_server_properties`、`list_activity`、`list_allocations`、`list_players`、`list_installed_mods`、`search_mods` |
| 可操作 | 唯讀全部，加上 `send_command`、`set_power_state`、`write_file`、`rename_file`、`create_folder`、`create_backup`、`update_server_properties`、`set_startup_variable`、`run_schedule`、`manage_player`、`install_mod` |
| 完整 | 全部，加上 `delete_files`、`restore_backup`、`delete_backup`、`reinstall_server` |

## 使用範例

- 「幫我看 survival 伺服器為什麼開不起來」
- 「最近玩家說很卡，幫我查 TPS 跟資源用量」
- 「幫我在大廳伺服器裝 LuckPerms」
- 「把 view-distance 改成 8，先給我看差異」
- 「把 Steve 加進白名單」
- 「更新模組前先幫我備份」

skill 會要求 AI 在開關機、覆寫檔案、取代同名檔案、刪除、還原、重灌或執行排程前先向你確認，並在高風險變更前建議備份。`delete_files` 會把檔案移到伺服器的回收桶，可在面板還原；永久刪除只能在面板的回收桶操作。

## 安全提醒

- **不要把 API 金鑰貼到任何對話、議題、截圖或公開儲存庫。** 一律使用環境變數或編輯器的隱藏輸入。
- 只給 AI 需要的權限範圍：先用唯讀，日常用可操作，完整權限只在必要時短期使用。
- 在建立金鑰時設定「允許的 IP」，只允許你自己的電腦或伺服器使用。
- 懷疑金鑰外洩時，立即到「帳戶設定 → API 金鑰」刪除該金鑰，再建立新的。
- AI 可能誤解指示。重要操作前先確認 AI 的說明，並保留備份。

## 維護者說明

- 修改後執行 `claude plugin validate .` 與 `claude plugin validate ./plugins/diamondhost` 檢查清單與外掛。
- 每次發布更新時，同步提高 `plugins/diamondhost/.claude-plugin/plugin.json` 的 `version` 與 `SKILL.md` 的 `metadata.version`；已安裝的使用者要看到新版本號才會更新。
- 執行 `scripts/package-skill.sh` 產生 Claude.ai 上傳用的 zip（`dist/` 不提交）。
- 外掛市集名稱為 `diamondhost`（`agent-skills` 是 Claude Code 保留的市集名稱，不能使用）。

## 授權

本儲存庫以 [MIT 授權條款](LICENSE) 釋出。
