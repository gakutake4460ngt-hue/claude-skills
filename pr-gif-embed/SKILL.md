---
name: pr-gif-embed
description: Use when 画面の見た目か操作の流れを変えた PR を作る・更新するとき、または pre-pr-checklist から呼ばれたとき。E2E の録画を受入条件の流れごとに GIF にして利用側 repo に commit し、PR 本文に貼り、貼れたことを機械で確かめる。
---

# PR に E2E の GIF を貼る

レビューする人は GIF で動きを確かめる。スクリーンショットでは流れが伝わらない。pack の agent はブラウザを持たず、`gh` にも PR へ画像を添付する手段が無いので、GIF は利用側 repo に commit し、PR 本文からその file を指す。コマンドの全文は `references/gif-commands.md`。

## 起動条件

- 画面の見た目か操作の流れを変えた PR を作るとき、または既存 PR で画面を変えた commit を足したとき
- `pre-pr-checklist` の手順 4 から呼ばれたとき

## 前提

- 利用側 repo の E2E が録画を出せる。Playwright は `video: 'on'` で webm、Maestro は mp4、iOS の simulator は `xcrun simctl io <DEVICE> recordVideo <file>.mov`。録画を切るデモ用の mode を持つ repo では、その mode で撮らない。録画の設定が無ければ、この PR で足すか、足せない理由を PR 本文に書く
- `ffmpeg` (`ffprobe` を含む) と `gh` が使え、`gh auth status` が通る。打つ機械に ffmpeg が無ければ `brew install ffmpeg`。変換は ffmpeg だけを前提にする
- 録画は検証用のデータで撮る。実在の顧客の情報・認証情報・鍵が画面に映った GIF・MP4 は commit しない (REQ-207)
- 利用側 repo に変換の script があればそれを使い、無ければ `references/gif-commands.md` の ffmpeg を使う

## 手順

1. **流れを決める。** PR の受入条件 1 つの流れ = GIF 1 本。受入条件と GIF の対応表を先に書く。流れが受入条件に無い画面だけの変更は、変えた画面を通る流れを 1 本選ぶ
2. **録画する。** 流れごとに E2E を 1 本ずつ走らせて録画を出す。全シナリオも通して 1 本録る。E2E が落ちたら GIF を作らずに直す
3. **変換する。** 流れごとの録画は、先に `ffprobe` で秒数を測る。20 秒を超えたら変換せずに止め、流れを分けて録り直す (長さは fps・幅では縮まない)。測って収まった録画を ffmpeg の 2 パス (palettegen → paletteuse) で GIF にし、全シナリオの録画は h264 の MP4 にする。録画の形式 (webm・mp4・mov) で分けない。上限は会社の上限で、容量を超えたら fps・幅を下げるか流れを分ける

   | 項目 | GIF (流れごと) | MP4 (全シナリオ) |
   |---|---|---|
   | 長さ | 20 秒 | — |
   | 幅 | 800px (元が狭ければ拡大しない)。高さは比率なり | — |
   | fps | 10 | — |
   | 容量 | 1 本 5MB | 1 本 20MB |

4. **中身を目で確かめる。** GIF の先頭・中ほど・末尾のコマを PNG に抜いて読み、流れの始まりと終わりの画面が受入条件どおりかを見る
5. **commit して push する。** 置き場は `docs/demos/<機能名>/` で、GIF は `<連番>-<流れ名>.gif` (例 `docs/demos/item-search/01-search-by-name.gif`)、MP4 は `all-scenarios.mp4`。撮り直しは同じ path に上書きし、古いものを並べて残さない。trailer は REQ-219 に従う
6. **PR 本文に貼る。** URL は file を最後に変えた commit の SHA で作る (形は `references/gif-commands.md`。PR 番号は要らない)。branch 名の URL は branch を消すと切れるので使わない。本文は scratchpad のファイルに書く
   - GIF は受入条件の対応表の中に `![<流れ名>](<URL>)` で埋め込む
   - MP4 は埋め込まずにリンクで置く: `- 全シナリオ: [all-scenarios.mp4](<URL>)`
   - PR がまだ無いときは、GIF の節を入れた本文ファイルを `gh pr create --body-file` に渡す
   - 既にあるときは `gh pr view <N> --json body -q .body` で今の本文を取り、GIF の節を足した全文を書いてから `gh pr edit <N> --body-file` で差し替える。本文は全部置き換わるので、取らずに書くと既存の本文が消える
7. **貼れたことを確かめる。** PR ができてから、`references/gif-commands.md` の「完了条件の検査」を打ち、出力を報告に貼る

## 完了条件

- 本文から抜いた URL の組 (SHA と path) の数 = 対応表の GIF の数 + MP4 1 本
- 抜いた組ごとに、その SHA で `gh api` の contents が成功する (blob URL への curl は検査に使わない)
- 抜いた組ごとに、その SHA の file と PR の head (`headRefOid`) の file に差が無い (撮り直した後に URL を直し忘れていない。ローカルの HEAD とは比べない)
- 各 GIF が 5MB 以内・20 秒以内、MP4 が 20MB 以内 (ffprobe の秒数と容量を報告に貼る)
- 各 file が PR の差分 (`gh pr diff --name-only`) に含まれる
- 手順 4 で抜いたコマの path と、見た結果が報告にある

## 検証者

`eng-review:code-reviewer` が PR の一部として PASS / FIX で裁く。作った本人は合格にしない。
