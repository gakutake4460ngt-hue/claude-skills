#!/usr/bin/env bash
# repo の写しを 4 つ作り、呼び出し元ペインの下に Devin を 2x2 で起動する。
# 使い方: setup.sh [repo のフォルダ]
# 出力 (4 行): N=<1-4> NAME=<名前> PANE=<ペインID> DIR=<写し> STATUS=<started|not_ready|failed>
set -euo pipefail

if [ "${HERDR_ENV:-}" != 1 ] || [ -z "${HERDR_PANE_ID:-}" ]; then
  echo "ERROR: herdr の中で動いていません" >&2; exit 1
fi

src=$(git -C "${1:-$PWD}" rev-parse --show-toplevel) || { echo "ERROR: git の repo ではありません" >&2; exit 1; }
root=$(mktemp -d "${TMPDIR:-/tmp}/devin-audit.XXXXXX")
suffix=$(printf '%s' "$HERDR_PANE_ID" | tr '[:upper:]' '[:lower:]' | tr -c 'a-z0-9' '-' | sed 's/-*$//')
stamp=$(date +%H%M%S)

# git が無視するファイル (node_modules、手元の秘密の値など) は写さない。鍵らしいものは追跡中でも除く
make_copy() {
  mkdir -p "$1"
  git -C "$src" ls-files -z --cached --others --exclude-standard |
    while IFS= read -r -d '' f; do
      case "/$f" in
        */.env.example) ;;
        */.env|*/.env.*|*.pem|*.key|*.p12|*.pfx|*.keystore|*.jks|*/id_rsa*|*/id_ed25519*|*credentials*.json|*serviceAccount*.json|*/.npmrc) continue ;;
      esac
      if [ -f "$src/$f" ] && [ ! -L "$src/$f" ]; then printf '%s\0' "$f"; fi
    done | tar -C "$src" --null -T - -cf - | tar -C "$1" -xf -
  # 写しの中だけの基準点。Devin が足した・変えたものが git status で分かる
  git -C "$1" init -q
  git -C "$1" add -A -f
  git -C "$1" -c user.name=audit -c user.email=audit@localhost -c commit.gpgsign=false -c core.hooksPath=/dev/null commit -qm snapshot
  mkdir "$1/.audit"
}

# 許可の範囲: herdr-devin/permissions.json
devin_cfg=$("$HOME/.claude/skills/herdr-devin/devin-config.sh")
split() { herdr pane split "$1" --direction "$2" --cwd "$root" --no-focus | jq -r '.result.pane.pane_id'; }

for n in 1 2 3 4; do make_copy "$root/devin-$n"; done

# 2x2: 1 2 / 3 4
p1=$(split --current down)
p2=$(split "$p1" right)
p3=$(split "$p1" down)
p4=$(split "$p2" down)

n=0
for pane in "$p1" "$p2" "$p3" "$p4"; do
  n=$((n+1))
  name=$(printf 'a%s-%s-%s' "$n" "$stamp" "$suffix" | cut -c1-32)
  dir="$root/devin-$n"
  # agent start はペインの今のフォルダで起動する。先に自分の写しへ移る
  herdr pane run "$pane" "cd $(printf '%q' "$dir")" >/dev/null
  sleep 1
  if out=$(herdr agent start "$name" --kind devin --pane "$pane" --timeout 60000 -- --model swe-2-1-max --config "$devin_cfg" --permission-mode accept-edits 2>&1); then
    status=started
  elif printf '%s' "$out" | grep -q agent_not_ready; then
    status=not_ready
  else
    echo "$out" >&2; status=failed
  fi
  echo "N=$n NAME=$name PANE=$pane DIR=$dir STATUS=$status"
done
