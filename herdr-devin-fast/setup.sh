#!/usr/bin/env bash
# 実装者 (Devin1) だけを、呼び出し元ペインの下に起動する。壊す役は最後に breakers.sh で起動する。
# 使い方: setup.sh [作業フォルダ]
# 出力: ROLE=impl NAME=<名前> PANE=<ペインID> DIR=<起動先> STATUS=<started|reused|not_ready|failed>
set -euo pipefail

if [ "${HERDR_ENV:-}" != 1 ] || [ -z "${HERDR_PANE_ID:-}" ]; then
  echo "ERROR: herdr の中で動いていません" >&2; exit 1
fi

# 許可の範囲: herdr-devin/permissions.json
devin_cfg=$("$HOME/.claude/skills/herdr-devin/devin-config.sh")
cwd="${1:-$PWD}"
suffix=$(printf '%s' "$HERDR_PANE_ID" | tr '[:upper:]' '[:lower:]' | tr -c 'a-z0-9' '-' | sed 's/-*$//')
# herdr-devin-serial と同じ名前。同じペインから呼べば、生きている実装者を使い回す
impl=$(printf 'impl-%s' "$suffix" | cut -c1-32)

pane=$(herdr agent list | jq -r --arg n "$impl" '.result.agents[] | select(.name==$n and .agent=="devin") | .pane_id' | head -1)
if [ -n "$pane" ]; then
  echo "ROLE=impl NAME=$impl PANE=$pane DIR=$cwd STATUS=reused"; exit 0
fi

pane=$(herdr pane split --current --direction down --cwd "$cwd" --no-focus | jq -r '.result.pane.pane_id')
if out=$(herdr agent start "$impl" --kind devin --pane "$pane" --timeout 60000 -- --model swe-2-1-high --config "$devin_cfg" --permission-mode accept-edits 2>&1); then
  status=started
elif grep -q agent_not_ready <<<"$out"; then
  status=not_ready
else
  echo "$out" >&2; status=failed
fi
echo "ROLE=impl NAME=$impl PANE=$pane DIR=$cwd STATUS=$status"
