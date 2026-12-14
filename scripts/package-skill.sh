#!/usr/bin/env bash
# 將 diamondhost skill 打包成可上傳到 Claude.ai 的 zip。
#
# 用法：scripts/package-skill.sh
# 產出：dist/diamondhost-skill.zip（zip 根目錄是 diamondhost/ 資料夾，內含 SKILL.md）
set -euo pipefail

repo_root=$(cd "$(dirname "$0")/.." && pwd)
skills_dir="$repo_root/plugins/diamondhost/skills"
skill_name="diamondhost"
skill_dir="$skills_dir/$skill_name"
dist_dir="$repo_root/dist"
output="$dist_dir/${skill_name}-skill.zip"

if ! command -v zip >/dev/null 2>&1; then
	echo "錯誤：找不到 zip 指令。" >&2
	exit 1
fi

skill_md="$skill_dir/SKILL.md"
if [ ! -f "$skill_md" ]; then
	echo "錯誤：找不到 ${skill_md}。" >&2
	exit 1
fi

# 基本檢查：frontmatter 的 name 必須與資料夾名稱相同，description 不可為空、不可超過 1024 字元、不可含角括號。
if [ "$(head -n 1 "$skill_md")" != "---" ]; then
	echo "錯誤：SKILL.md 第一行必須是 ---。" >&2
	exit 1
fi
frontmatter=$(awk 'NR == 1 { next } /^---$/ { exit } { print }' "$skill_md")
name=$(printf '%s\n' "$frontmatter" | sed -n 's/^name: *//p' | head -n 1)
description=$(printf '%s\n' "$frontmatter" | sed -n 's/^description: *//p' | head -n 1)

if [ "$name" != "$skill_name" ]; then
	echo "錯誤：frontmatter 的 name（${name}）與資料夾名稱（${skill_name}）不同。" >&2
	exit 1
fi
if [ -z "$description" ]; then
	echo "錯誤：frontmatter 缺少 description。" >&2
	exit 1
fi
if command -v python3 >/dev/null 2>&1; then
	description_length=$(printf '%s' "$description" | python3 -c 'import sys; print(len(sys.stdin.read()))')
else
	# 沒有 python3 時以 wc 計算；若系統沒有 UTF-8 語系，會以位元組計算而偏大。
	description_length=$(printf '%s' "$description" | LC_ALL=en_US.UTF-8 wc -m | tr -d ' ')
fi
if [ "$description_length" -gt 1024 ]; then
	echo "錯誤：description 有 ${description_length} 個字元，超過 1024。" >&2
	exit 1
fi
case "$description" in
*"<"* | *">"*)
	echo "錯誤：description 不可包含角括號。" >&2
	exit 1
	;;
esac

mkdir -p "$dist_dir"
rm -f "$output"
(
	cd "$skills_dir"
	zip -r -q -X "$output" "$skill_name" -x '*.DS_Store' -x '*/__pycache__/*'
)

echo "已產生 ${output}（description ${description_length} 字元）："
unzip -l "$output"
