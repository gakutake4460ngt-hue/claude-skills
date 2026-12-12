#!/bin/bash
# SWE-2 (devin -p) を herdr の専用ペインで動かし、herdr にその状態を出す。
#
# 使い方: run-in-herdr.sh <作業ディレクトリ> <名前> -- <devin の引数...>
#   例: run-in-herdr.sh ~/repo audit -- -p --model swe-2-1-high --permission-mode accept-edits \
#         --respect-workspace-trust false --prompt-file /path/prompt.md
#
# herdr の中 (HERDR_ENV=1) なら:
#   - 今のペインの下にペインを割り (フォーカスは移さない)、そこで devin を動かしてすぐ戻る
#   - ペインの名前を「SWE-2: <名前>」にし、状態を working → 終わったら idle (終了コードつき) で報告する
#   - 出力は LOG に、終了コードは EXIT に書く。終わるとペインに「__DEVIN_SWE2_DONE__ <コード>」が出る
#   - 標準出力に PANE=・LOG=・EXIT= を出す。待つときは
#       herdr pane wait-output --regex '__DEVIN_SWE2_DONE__ [0-9]+' <PANE>
#     または EXIT ができるまで待つ
# herdr の外なら、その場で devin を動かして終わるまで待つ (出力は LOG にも残す)。
set -euo pipefail

if [ "$#" -lt 3 ] || [ "$2" = "--" ] || [ "$3" != "--" ]; then
  echo "usage: $0 <workdir> <name> -- <devin args...>" >&2
  exit 2
fi

workdir=$(cd "$1" && pwd)
name=$2
shift 3

stamp=$(date +%Y%m%d-%H%M%S)
logdir="$HOME/.cache/devin-swe2"
mkdir -p "$logdir"
base="$logdir/$stamp-$(printf '%s' "$name" | tr -c 'A-Za-z0-9._-' '_')"
log="$base.log"
exitfile="$base.exit"
inner="$base.sh"

if [ "${HERDR_ENV:-}" != "1" ] || ! command -v herdr >/dev/null 2>&1; then
  echo "LOG=$log"
  echo "EXIT=$exitfile"
  set +e
  (cd "$workdir" && devin "$@") 2>&1 | tee "$log"
  code=${PIPESTATUS[0]}
  echo "$code" >"$exitfile"
  exit "$code"
fi

# ペインの中で動かす中身。引数は %q で崩れないように埋める
{
  echo '#!/bin/bash'
  echo 'src=claude:devin-swe2'
  echo 'seq() { python3 -c "import time; print(time.time_ns())"; }'
  printf 'cd %q\n' "$workdir"
  printf 'title=%q\n' "SWE-2: $name"
  echo 'herdr pane rename "$HERDR_PANE_ID" "$title" >/dev/null 2>&1 || true'
  echo 'herdr pane report-agent --source "$src" --agent devin --state working --message "$title" --seq "$(seq)" "$HERDR_PANE_ID" >/dev/null 2>&1 || true'
  printf 'devin'
  for a in "$@"; do printf ' %q' "$a"; done
  printf ' 2>&1 | tee %q\n' "$log"
  echo 'code=${PIPESTATUS[0]}'
  printf 'echo "$code" > %q\n' "$exitfile"
  echo 'if [ "$code" = 0 ]; then st=idle; msg="終了"; else st=blocked; msg="失敗 (exit $code)"; fi'
  echo 'herdr pane report-agent --source "$src" --agent devin --state "$st" --message "$title: $msg" --seq "$(seq)" "$HERDR_PANE_ID" >/dev/null 2>&1 || true'
  echo 'herdr pane rename "$HERDR_PANE_ID" "$title ($msg)" >/dev/null 2>&1 || true'
  echo 'echo "__DEVIN_SWE2_DONE__ $code"'
} >"$inner"
chmod +x "$inner"

pane=$(herdr pane split "$HERDR_PANE_ID" --direction down --ratio 0.35 --no-focus --cwd "$workdir" |
  python3 -c 'import json,sys; d=json.load(sys.stdin); r=d.get("result",d); p=r.get("pane",r); print(p["pane_id"])')

herdr pane run "$pane" "bash $(printf '%q' "$inner")" >/dev/null

# devin -p は終わるまで何も出さないので、横にログの動きを流すペインを開く
watch=$(herdr pane split "$pane" --direction right --ratio 0.5 --no-focus --cwd "$workdir" |
  python3 -c 'import json,sys; d=json.load(sys.stdin); r=d.get("result",d); p=r.get("pane",r); print(p["pane_id"])')
herdr pane rename "$watch" "SWE-2: $name の動き" >/dev/null 2>&1 || true
herdr pane run "$watch" "bash $(printf '%q' "$(dirname "$0")/watch-devin-log.sh") $stamp" >/dev/null

echo "PANE=$pane"
echo "WATCH=$watch"
echo "LOG=$log"
echo "EXIT=$exitfile"
