#!/usr/bin/env bash
# 今の変更の写しを一時フォルダに作り、そこでレビュー役の Devin を呼び出し元ペインの下に起動する。
# 使い方: setup.sh [repo のフォルダ] [比較元。省略は HEAD]
# 出力: NAME=<名前> PANE=<ペインID> DIR=<写し> STATUS=<started|not_ready>
set -euo pipefail

if [ "${HERDR_ENV:-}" != 1 ] || [ -z "${HERDR_PANE_ID:-}" ]; then
  echo "ERROR: herdr の中で動いていません" >&2; exit 1
fi

src=$(git -C "${1:-$PWD}" rev-parse --show-toplevel) || { echo "ERROR: git の repo ではありません" >&2; exit 1; }
base=${2:-HEAD}
git -C "$src" rev-parse --verify -q "$base^{commit}" >/dev/null || { echo "ERROR: 比較元がありません: $base" >&2; exit 1; }

# SNAPSHOT_DIR を指定すると、そこに写しを作るだけで Devin は起動しない
dir=${SNAPSHOT_DIR:-$(mktemp -d "${TMPDIR:-/tmp}/devin-review.XXXXXX")/repo}
[ ! -e "$dir" ] || { echo "ERROR: すでにあります: $dir" >&2; exit 1; }
# APFS ではクローンになり、node_modules があっても速い
cp -Rc "$src" "$dir" 2>/dev/null || cp -R "$src" "$dir"
# 写しに秘密の値と元の履歴を持ち込まない (.git がファイルの worktree でも、元の repo に触れなくなる)
find "$dir" -name node_modules -prune -o -type f \( -name '.env' -o -name '.env.*' \) ! -name '.env.example' -exec rm -f {} +
rm -rf "$dir/.git" "$dir/.review"

mkdir "$dir/.review"
{
  git -C "$src" diff "$base" -- . ':(exclude,glob)**/.env*'
  git -C "$src" ls-files --others --exclude-standard -- . ':(exclude,glob)**/.env*' |
    while IFS= read -r f; do git -C "$src" diff --no-index -- /dev/null "$f" || true; done
} > "$dir/.review/diff.patch"

# 写しの中だけの基準点。レビュー役が足した・変えたものが git status で分かる
git -C "$dir" init -q
git -C "$dir" add -A
git -C "$dir" -c user.name=review -c user.email=review@localhost -c commit.gpgsign=false -c core.hooksPath=/dev/null commit -qm snapshot

if [ -n "${SNAPSHOT_DIR:-}" ]; then echo "DIR=$dir"; exit 0; fi

# 許可の範囲: herdr-devin/permissions.json
devin_cfg=$("$HOME/.claude/skills/herdr-devin/devin-config.sh")
suffix=$(printf '%s' "$HERDR_PANE_ID" | tr '[:upper:]' '[:lower:]' | tr -c 'a-z0-9' '-' | sed 's/-*$//')
# 毎回新しい Devin にする (前の会話を持ち込まない)
name=$(printf 'rev-%s-%s' "$(date +%H%M%S)" "$suffix" | cut -c1-32)
pane=$(herdr pane split --current --direction down --cwd "$dir" --no-focus | jq -r '.result.pane.pane_id')

if out=$(herdr agent start "$name" --kind devin --pane "$pane" --timeout 60000 -- --model swe-2-1-max --config "$devin_cfg" --permission-mode accept-edits 2>&1); then
  status=started
elif printf '%s' "$out" | grep -q agent_not_ready; then
  status=not_ready
else
  echo "$out" >&2; exit 1
fi
echo "NAME=$name PANE=$pane DIR=$dir STATUS=$status"
