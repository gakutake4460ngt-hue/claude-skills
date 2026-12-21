#!/usr/bin/env bash
# 実装者 (Devin1) とテスター (Devin2) を、呼び出し元ペインの下に左右に並べて同時に起動する。
# 使い方: setup.sh [作業フォルダ]
# 出力 (2 行): ROLE=<impl|rev> NAME=<名前> PANE=<ペインID> DIR=<起動先> STATUS=<started|reused|not_ready|failed>
set -euo pipefail

if [ "${HERDR_ENV:-}" != 1 ] || [ -z "${HERDR_PANE_ID:-}" ]; then
  echo "ERROR: herdr の中で動いていません" >&2; exit 1
fi

# 許可の範囲: herdr-devin/permissions.json
devin_cfg=$("$HOME/.claude/skills/herdr-devin/devin-config.sh")
cwd="${1:-$PWD}"
suffix=$(printf '%s' "$HERDR_PANE_ID" | tr '[:upper:]' '[:lower:]' | tr -c 'a-z0-9' '-' | sed 's/-*$//')
impl=$(printf 'impl-%s' "$suffix" | cut -c1-32)
rev=$(printf 'rev-%s' "$suffix" | cut -c1-32)
# テスターの待機場所。壊す番のたびに、この下へ写しを作る
revdir="${TMPDIR:-/tmp}/devin-serial-$suffix"
mkdir -p "$revdir"

find_pane() {
  herdr agent list | jq -r --arg n "$1" '.result.agents[] | select(.name==$n and .agent=="devin") | .pane_id' | head -1
}
split() { herdr pane split "$1" --direction "$2" --cwd "$3" --no-focus | jq -r '.result.pane.pane_id'; }

# start <役割> <名前> <ペイン> <起動先> <モデル>
start() {
  local out status
  if out=$(herdr agent start "$2" --kind devin --pane "$3" --timeout 60000 -- --model "$5" --config "$devin_cfg" --permission-mode accept-edits 2>&1); then
    status=started
  elif printf '%s' "$out" | grep -q agent_not_ready; then
    status=not_ready
  else
    echo "$out" >&2; status=failed
  fi
  echo "ROLE=$1 NAME=$2 PANE=$3 DIR=$4 STATUS=$status"
}

# ペインの分割は順に行い、時間のかかる起動だけを同時に行う
impl_pane=$(find_pane "$impl"); rev_pane=$(find_pane "$rev")
impl_new= ; rev_new=
if [ -z "$impl_pane" ]; then impl_pane=$(split --current down "$cwd"); impl_new=1; fi
if [ -z "$rev_pane" ]; then rev_pane=$(split "$impl_pane" right "$revdir"); rev_new=1; fi

if [ -n "$impl_new" ]; then start impl "$impl" "$impl_pane" "$cwd" swe-2-1-high &
else echo "ROLE=impl NAME=$impl PANE=$impl_pane DIR=$cwd STATUS=reused"; fi
if [ -n "$rev_new" ]; then start rev "$rev" "$rev_pane" "$revdir" swe-2-1-max &
else echo "ROLE=rev NAME=$rev PANE=$rev_pane DIR=$revdir STATUS=reused"; fi
wait
