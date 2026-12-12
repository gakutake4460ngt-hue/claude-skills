---
name: devin-swe2
description: Devin CLI 経由で SWE-2 (Cognition のコーディングモデル) に、範囲がはっきりした実装タスクを任せる。ユーザーが SWE-2 や Devin に頼むよう言ったとき、または仕様の固まった重めの実装を外に出したいときに使う。
---

# SWE-2 (Devin CLI) に実装を任せる

## 呼び出し方 (herdr の中: 既定)

herdr の中 (`HERDR_ENV=1`) では、devin を私の Bash の中で直に動かさない。直に動かすと devin が私のペインの中に隠れて、herdr に devin の状態が出ない。devin の hook も、私のペインに devin のセッションを付けてしまう。代わりに、同梱の `run-in-herdr.sh` で専用のペインに出す:

```bash
~/.claude/skills/devin-swe2/run-in-herdr.sh <作業ディレクトリ> <短い名前> -- \
  -p --model swe-2-1-high --permission-mode accept-edits --respect-workspace-trust false \
  --prompt-file <FILE>
```

- 今のペインの下に「SWE-2: <名前>」というペインを割り、そこで devin を動かす。`PANE=`・`LOG=`・`EXIT=` をすぐに返す (フォーカスは移さない)
- 動いている間、herdr はそのペインを devin・working と出す。終わるとペインの名前に「(終了)」か「(失敗 (exit N))」が付く
- 終わるのを待つときは、Bash の `run_in_background` で `herdr pane wait-output --regex '__DEVIN_SWE2_DONE__ [0-9]+' <PANE>` を回す。終わると通知が来るので、その間に見に行かない。結果は LOG (`~/.cache/devin-swe2/`) を読み、終了コードは EXIT で見る
- 続き (`-c`) も同じスクリプトで渡す。終わったペインは、読み終えてから `herdr pane close <PANE>` で閉じる
- herdr の外では、同じスクリプトがその場で devin を動かし、終わるまで待つ

## 呼び出し方 (直に)

herdr の外では、対象リポジトリのディレクトリで Bash から直に実行してもよい (timeout は長めに。例: 600000):

```bash
devin -p --model swe-2-1-high --permission-mode accept-edits --respect-workspace-trust false -- "<タスク>"
```

- `-p`: 非対話モード。1回だけ実行し、最後の返答を標準出力に出して終了する
- モデル: 常に `swe-2-1-high` (SWE-2.1 High、無料) を使う。タスクの軽重で変えない (2026-11-25 にユーザーが swe-2-high から切り替えた。前は 2026-11-08 の指示で swe-2-high。無料の期間が終わったら見直す)。`*-lightning` は有料なので、ユーザーに頼まれたときだけ使う
- 長いタスクは一時ファイルに書いておき、`--prompt-file <FILE>` で渡す

## 知っておくべき制約

- `accept-edits` で自動承認されるのはファイルの読み書きだけ。シェルコマンド (テスト・ビルド・git など) は拒否される
  → プロンプトに「シェルは使わず、ファイル編集ツールだけで作業すること」と書く。テストやビルドは、終わったあと Claude Code 側で回す
- `--permission-mode dangerous` (すべて自動承認) は、ユーザーが明示的に許可したときだけ使う
- commit・push は SWE-2 にさせない (CLAUDE.md の方針)

## 手順

1. タスクを自己完結した指示にまとめる。対象ファイル・期待する動作・制約・「シェル禁止」を入れる
2. 上のコマンドで実行する (herdr の中なら run-in-herdr.sh)
3. `git diff` などで変更を自分で確かめ、テストを回してからユーザーに報告する。SWE-2 の自己申告をそのまま伝えない
