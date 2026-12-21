#!/usr/bin/env bash
# herdr-devin 系スキルから起動する Devin 用の設定ファイルを作り、そのパスを出す。
# 普段の設定 (~/.config/devin/config.json) に、permissions.json の allow/deny/ask を足した写し。
# devin の --config は普段の設定を置き換えるので、hooks や org_id を残すために写しにする。
# 使い方: cfg=$(~/.claude/skills/herdr-devin/devin-config.sh)
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
user_cfg="${XDG_CONFIG_HOME:-$HOME/.config}/devin/config.json"
out_dir="${XDG_CACHE_HOME:-$HOME/.cache}/herdr-devin"
out="$out_dir/config.json"
mkdir -p "$out_dir"

base='{}'
if [ -f "$user_cfg" ]; then
  base=$(jq . "$user_cfg") || { echo "ERROR: 読めません (JSON のコメントは未対応): $user_cfg" >&2; exit 1; }
fi

tmp=$(mktemp "$out_dir/config.XXXXXX")
printf '%s' "$base" | jq --slurpfile p "$here/permissions.json" '
  .permissions = {
    allow: ((.permissions.allow // []) + $p[0].allow | unique),
    deny:  ((.permissions.deny  // []) + $p[0].deny  | unique),
    ask:   ((.permissions.ask   // []) + $p[0].ask   | unique)
  }' > "$tmp"
mv "$tmp" "$out"
echo "$out"
