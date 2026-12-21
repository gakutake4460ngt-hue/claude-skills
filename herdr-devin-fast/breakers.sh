#!/usr/bin/env bash
# 今の変更の写しを N 個 (1〜4) 作り、それぞれで壊す役の Devin を呼び出し元ペインの下に並べて起動する。
# 写しの作り方は herdr-devin-review/setup.sh と同じ (差分は各写しの .review/diff.patch、.env* は入らない)。
# 使い方: breakers.sh <repo のフォルダ> <比較元> [N。省略は 4]
# 出力 (N 行): N=<番号> NAME=<名前> PANE=<ペインID> DIR=<写し> STATUS=<started|not_ready|failed>
set -euo pipefail

if [ "${HERDR_ENV:-}" != 1 ] || [ -z "${HERDR_PANE_ID:-}" ]; then
  echo "ERROR: herdr の中で動いていません" >&2; exit 1
fi

src="${1:?repo のフォルダを指定してください}"
base="${2:?比較元を指定してください}"
count="${3:-4}"
case "$count" in 1|2|3|4) ;; *) echo "ERROR: N は 1〜4: $count" >&2; exit 1 ;; esac

root=$(mktemp -d "${TMPDIR:-/tmp}/devin-fast.XXXXXX")
for n in $(seq 1 "$count"); do
  SNAPSHOT_DIR="$root/rev-$n" "$HOME/.claude/skills/herdr-devin-review/setup.sh" "$src" "$base" >/dev/null
done

# 許可の範囲: herdr-devin/permissions.json
devin_cfg=$("$HOME/.claude/skills/herdr-devin/devin-config.sh")
suffix=$(printf '%s' "$HERDR_PANE_ID" | tr '[:upper:]' '[:lower:]' | tr -c 'a-z0-9' '-' | sed 's/-*$//')
stamp=$(date +%H%M%S)
split() { herdr pane split "$1" --direction "$2" --cwd "$3" --no-focus | jq -r '.result.pane.pane_id'; }

# 並べ方: 1 2 / 3 4
panes=()
panes[1]=$(split --current down "$root/rev-1")
[ "$count" -ge 2 ] && panes[2]=$(split "${panes[1]}" right "$root/rev-2")
[ "$count" -ge 3 ] && panes[3]=$(split "${panes[1]}" down "$root/rev-3")
[ "$count" -ge 4 ] && panes[4]=$(split "${panes[2]}" down "$root/rev-4")

# start <番号>: 時間のかかる起動だけを同時に行う
start() {
  local n=$1 name out status
  name=$(printf 'r%s-%s-%s' "$n" "$stamp" "$suffix" | cut -c1-32)
  if out=$(herdr agent start "$name" --kind devin --pane "${panes[$n]}" --timeout 60000 -- --model swe-2-1-max --config "$devin_cfg" --permission-mode accept-edits 2>&1); then
    status=started
  elif grep -q agent_not_ready <<<"$out"; then
    status=not_ready
  else
    echo "$out" >&2; status=failed
  fi
  echo "N=$n NAME=$name PANE=${panes[$n]} DIR=$root/rev-$n STATUS=$status"
}
for n in $(seq 1 "$count"); do start "$n" & done
wait
