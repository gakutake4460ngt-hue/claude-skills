# pr-gif-embed のコマンド

`<OWNER>/<REPO>` は利用側 repo、`<N>` は PR 番号、`<P>` は `docs/demos/<機能名>/<連番>-<流れ名>.gif`、`<M>` は `docs/demos/<機能名>/all-scenarios.mp4`。数は SKILL.md の上限表 (会社の上限) に合わせる。ffmpeg の入力は webm・mp4・mov のどれでも同じコマンドで通る。

## 長さを測る (手順 3 の最初)

```bash
ffprobe -v error -show_entries format=duration -of csv=p=0 <録画>
```

20 を超えたら変換せずに止め、流れを分けて録り直す。

## GIF にする (ffmpeg 2 パス、手順 3)

```bash
ffmpeg -y -i <録画> -vf "fps=10,scale='min(800,iw)':-2:flags=lanczos,palettegen=stats_mode=diff" <scratchpad>/palette.png
ffmpeg -y -i <録画> -i <scratchpad>/palette.png \
  -lavfi "fps=10,scale='min(800,iw)':-2:flags=lanczos[x];[x][1:v]paletteuse=dither=bayer:bayer_scale=5" <P>
```

元が 800px 未満なら拡大しない。縦長は幅 800 のまま高さが比率なりになるので、それでも 5MB を超えたら流れを分ける。palette は scratchpad に置き、repo に入れない。

## MP4 にする (全シナリオ、手順 3)

```bash
ffmpeg -y -i <全シナリオの録画> -c:v libx264 -pix_fmt yuv420p \
  -vf "scale=trunc(iw/2)*2:trunc(ih/2)*2" -movflags +faststart -an <M>
```

## コマを抜いて目で見る (手順 4)

```bash
ffmpeg -y -i <P> -vf "select='eq(n\,0)'" -frames:v 1 <scratchpad>/first.png
ffmpeg -y -sseof -0.1 -i <P> -frames:v 1 <scratchpad>/last.png
```

中ほどは `-ss <秒>` で 1 コマ抜く。抜いた PNG を Read で開く。

## URL (手順 6)

```text
https://github.com/<OWNER>/<REPO>/blob/<SHA>/<path>?raw=true
```

`<SHA>` は push 済みの `git log -1 --format=%H -- <path>`。private repo でも、ログイン中の閲覧者の PR 本文に描画される。`raw.githubusercontent.com` の形は使わない (private repo では期限付き token の付く URL になる)。

この URL に curl + API token を付けても 404 になる。存在の確認は必ず下の `gh api` の contents で行い、blob URL への curl を検査に使わない。

## 完了条件の検査 (手順 7、PR ができてから)

SHA は手で入れず、PR の head と本文から抜く。比べる相手はローカルの HEAD ではなく PR の head。

```bash
git fetch origin
HEAD_SHA=$(gh pr view <N> --json headRefOid -q .headRefOid)
PAIRS=$(gh pr view <N> --json body -q .body | grep -o 'blob/[0-9a-f]\{40\}/docs/demos/[^)?]*' | sort -u)

# 組の数 = GIF の数 + MP4 1 本。内訳も出す (GIF の数 = 対応表の行数、MP4 = 1)
echo "$PAIRS" | grep -c .
echo "$PAIRS" | grep -c '\.gif$'
echo "$PAIRS" | grep -c '/all-scenarios\.mp4$'

# 組ごとに: 取得できる / PR の head と差が無い / 容量
echo "$PAIRS" | while read -r pair; do
  sha=${pair#blob/}; sha=${sha%%/*}
  file=${pair#blob/$sha/}
  gh api "repos/<OWNER>/<REPO>/contents/$file?ref=$sha" --silent && echo "fetch ok $file" || echo "NG fetch $file"
  git diff --quiet "$sha" "$HEAD_SHA" -- "$file" && echo "same $file" || echo "NG stale $file"
  echo "bytes $(git cat-file -s "$HEAD_SHA:$file") $file"
done

# GIF の長さ (各 20 以下)
ffprobe -v error -show_entries format=duration -of csv=p=0 <P>

# PR の差分に含まれる
gh pr diff <N> --name-only | grep "^docs/demos/"
```

zsh では `for x in $VAR` が語に割れず、変数 `path` は `PATH` と連動して壊れるので、上の `while read` と `file` の形を崩さない。容量の上限は GIF 5MB = 5242880 バイト、MP4 20MB = 20971520 バイト。`NG` が 1 行でも出たら直してから打ち直す。token を echo しない・本文やログに書かない。
