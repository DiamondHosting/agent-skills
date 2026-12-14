#!/usr/bin/env bash
# 鑽石託管 Client API 的精簡 curl 包裝。
#
# 用法：dh-api.sh METHOD PATH [BODY]
#   METHOD  GET、POST、PUT、PATCH 或 DELETE
#   PATH    相對於 API 基礎網址的路徑，例如 /servers/1a2b3c4d/resources
#   BODY    選填。JSON 字串；或 @檔案路徑（從檔案讀取）；或 -（從標準輸入讀取）
#
# 環境變數：
#   DIAMONDHOST_API_KEY  必填，API 金鑰（ptlc_ 開頭）。本腳本不會輸出金鑰。
#   DIAMONDHOST_API_URL  選填，預設 https://panel.diamondhost.tw/api/client
#   DH_CONTENT_TYPE      選填，有本文時的 Content-Type，預設 application/json
#                        （寫入檔案時用 text/plain）
#
# 回應本文輸出到標準輸出；HTTP 狀態不是 2xx 時，在標準錯誤說明原因並以 1 結束。
set -euo pipefail

usage() {
	echo "用法：dh-api.sh METHOD PATH [BODY]" >&2
	echo "範例：dh-api.sh GET /servers/1a2b3c4d/resources" >&2
	exit 2
}

if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
	usage
fi

method=$(printf '%s' "$1" | tr '[:lower:]' '[:upper:]')
path=$2
body=${3-}

case "$method" in
GET | POST | PUT | PATCH | DELETE) ;;
*)
	echo "錯誤：不支援的 HTTP 方法「$1」。" >&2
	usage
	;;
esac

case "$path" in
/*) ;;
*) path="/$path" ;;
esac

if [ -z "${DIAMONDHOST_API_KEY:-}" ]; then
	echo "錯誤：未設定環境變數 DIAMONDHOST_API_KEY。" >&2
	echo "請在面板「帳戶設定 → API 金鑰」建立金鑰，並在自己的終端機設定環境變數；不要把金鑰貼到對話中。" >&2
	exit 3
fi

base=${DIAMONDHOST_API_URL:-https://panel.diamondhost.tw/api/client}
base=${base%/}
case "$base" in
https://* | http://localhost:* | http://localhost/* | http://127.0.0.1:* | http://127.0.0.1/*) ;;
*)
	echo "錯誤：DIAMONDHOST_API_URL 必須使用 https://（本機測試可用 http://localhost 或 http://127.0.0.1）。" >&2
	exit 2
	;;
esac

if ! command -v curl >/dev/null 2>&1; then
	echo "錯誤：找不到 curl。" >&2
	exit 2
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

curl_args=(
	--silent --show-error
	--request "$method"
	--header "Accept: application/json"
	--dump-header "$tmp/headers"
	--output "$tmp/body"
	--write-out '%{http_code}'
	--max-time 120
)

if [ -n "$body" ]; then
	curl_args+=(--header "Content-Type: ${DH_CONTENT_TYPE:-application/json}")
	case "$body" in
	-) curl_args+=(--data-binary @-) ;;
	@*) curl_args+=(--data-binary "$body") ;;
	*)
		printf '%s' "$body" >"$tmp/request"
		curl_args+=(--data-binary "@$tmp/request")
		;;
	esac
fi

# 金鑰以 process substitution 交給 curl（--header @檔案），不會出現在命令列參數或輸出中。
status=$(curl "${curl_args[@]}" \
	--header @<(printf 'Authorization: Bearer %s\n' "$DIAMONDHOST_API_KEY") \
	"$base$path") || {
	echo "錯誤：無法連線到 ${base}。" >&2
	exit 1
}

if [ -s "$tmp/body" ]; then
	cat "$tmp/body"
	# 確保輸出以換行結尾，方便後續處理。
	if [ -n "$(tail -c 1 "$tmp/body")" ]; then echo; fi
fi

case "$status" in
2??) exit 0 ;;
esac

retry_after=$(awk -F': *' 'tolower($1) == "retry-after" { gsub(/\r/, "", $2); value = $2 } END { print value }' "$tmp/headers")

case "$status" in
401) echo "HTTP 401：金鑰無效、已刪除，或目前 IP 不在金鑰的允許清單內。" >&2 ;;
403) echo "HTTP 403：權限不足。可能是金鑰權限範圍（唯讀／可操作／完整）不夠、副使用者權限不足，或伺服器不屬於此帳戶。請勿重試或繞過。" >&2 ;;
404) echo "HTTP 404：找不到伺服器或資源，請確認識別碼與路徑。" >&2 ;;
429) echo "HTTP 429：請求過於頻繁。請等待 ${retry_after:-5} 秒後再試。" >&2 ;;
*) echo "HTTP ${status}：請求失敗。" >&2 ;;
esac
exit 1
