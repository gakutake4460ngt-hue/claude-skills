#!/usr/bin/env bash
# 呼び出したペインの下に Devin を「実行役」として起動する (すでにいれば使い回す)。
# 出力: NAME=<エージェント名> PANE=<ペインID> STATUS=<started|reused|not_ready>
set -euo pipefail

if [ "${HERDR_ENV:-}" != 1 ] || [ -z "${HERDR_PANE_ID:-}" ]; then
  echo "ERROR: herdr の中で動いていません" >&2; exit 1
fi

# 呼び出し元ペインごとに一意な名前: w4:pA -> worker-w4-pa
suffix=$(printf '%s' "$HERDR_PANE_ID" | tr '[:upper:]' '[:lower:]' | tr -c 'a-z0-9' '-' | sed 's/-*$//')
name=$(printf 'worker-%s' "$suffix" | cut -c1-32)

# すでに同名の Devin が生きていれば使い回す
existing=$(herdr agent list | jq -r --arg n "$name" '.result.agents[] | select(.name==$n and .agent=="devin") | .pane_id' | head -1)
if [ -n "$existing" ]; then
  echo "NAME=$name PANE=$existing STATUS=reused"; exit 0
fi

# 許可の範囲: herdr-devin/permissions.json
devin_cfg=$("$HOME/.claude/skills/herdr-devin/devin-config.sh")
cwd="${1:-$PWD}"
pane=$(herdr pane split --current --direction down --cwd "$cwd" --no-focus | jq -r '.result.pane.pane_id')

if out=$(herdr agent start "$name" --kind devin --pane "$pane" --timeout 60000 -- --model swe-2-1-high --config "$devin_cfg" --permission-mode accept-edits 2>&1); then
  status=started
else
  if printf '%s' "$out" | grep -q agent_not_ready; then status=not_ready; else echo "$out" >&2; exit 1; fi
fi
echo "NAME=$name PANE=$pane STATUS=$status"
