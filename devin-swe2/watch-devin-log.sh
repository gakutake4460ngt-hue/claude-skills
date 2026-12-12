#!/bin/bash
# devin -p は終わるまで何も出さないので、devin の CLI のログから「何をしているか」だけを流す。
# 使い方: watch-devin-log.sh [開始時刻 YYYYmmdd-HHMMSS] [ログのパス]
#   ログのパスを省くと、開始時刻より後にできた devin のログのうち、ツールの行があるものを待って追う。
set -u
logdir="$HOME/.local/share/devin/cli/logs"
since=${1:-$(date +%Y%m%d-%H%M%S)}
log=${2:-}

if [ -z "$log" ]; then
  echo "devin のログを待っています ($since 以降)..."
  while [ -z "$log" ]; do
    for f in $(/bin/ls -t "$logdir"/devin_*.log 2>/dev/null); do
      stamp=$(basename "$f" | sed -E 's/^devin_([0-9]{8}-[0-9]{6})_.*/\1/')
      [[ "$stamp" < "$since" ]] && continue
      if grep -q 'toolbox::tools' "$f" 2>/dev/null; then log=$f; break; fi
    done
    [ -z "$log" ] && sleep 2
  done
fi
echo "追っているログ: $log"
echo

tail -n +1 -F "$log" 2>/dev/null | while IFS= read -r line; do
  case "$line" in
    *toolbox::tools::*|*"Permission decision"*Deny*|*"Permission decision"*Reject*|*rejecting*|*ERROR*|*WARN*rate*)
      t=$(printf '%s' "$line" | cut -c12-19 | awk -F: '{printf "%02d:%s:%s", ($1+9)%24, $2, $3}')
      msg=$(printf '%s' "$line" | sed -E 's/^[^ ]+ +[A-Z]+ +//; s/toolbox::tools::([a-z_]+): /[\1] /; s#/private/tmp/[^ ]*/jerly-8e55eed7/##g')
      printf '%s %s\n' "$t" "$msg"
      ;;
  esac
done
