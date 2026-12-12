---
name: herdr-devin
description: herdr の中で、今のペインの下に Devin を実行役として起動し、自分 (Claude) は指示役になる。ユーザーが /herdr-devin と打ったときだけ使う。
---

# herdr-devin: Claude が指示し、Devin が実行する

## 1. Devin を下に起動する

最初に一度だけ実行する (作業フォルダは引数。省略すると今のフォルダ):

```bash
~/.claude/skills/herdr-devin/setup.sh "$PWD"
```

- herdr の外では `ERROR` を出して止まる。そのときはユーザーに herdr の中で起動するよう伝えて終わる
- 出力は `NAME=<名前> PANE=<ペインID> STATUS=<started|reused|not_ready>`。以降は **NAME の名前** で Devin を指す (以下 `$W`)
- 名前は呼び出し元ペインごとに決まる (例: `worker-w4-pa`)。同じペインから二度呼んでも、生きている Devin を使い回す (`reused`)
- `not_ready` のときは `herdr agent read $W --source visible --lines 40` で画面を見る。承認・信頼の確認が出ていたら勝手に答えず、ユーザーに聞く。ただの起動待ちなら `herdr agent wait $W --timeout 60000` で待つ

起動できたら、ユーザーに「Devin (`$W`) 起動完了」と短く伝えて、指示を待つ。

## 2. 役割分担

- **自分 (Claude) = 指示役**: 要件の確認、計画、作業の切り分け、結果の確認、ユーザーへの報告
- **Devin = 実行役**: 実装、コマンドの実行、テスト

1 ファイルの小さな修正や、調べものだけで済むことは自分でやってよい。実装・実行の本体は Devin に渡す。

## 3. 指示の出し方

```bash
herdr agent prompt $W "<指示>" --wait --timeout 900000
```

- 指示には、作業フォルダ、やること、完了条件 (通るべきテスト・コマンド)、触ってはいけないもの (commit・push はしない、など) を書く
- 長い作業は Bash の `run_in_background` で回し、終わりの通知を待つ。その間に見に行かない
- `timeout` や `agent_prompt_stalled` が返っても、届いていないとは限らない。同じ指示を送り直す前に `herdr agent get $W` と `herdr agent read $W` で様子を見る

## 4. 結果の確かめ方

```bash
herdr agent read $W --source recent-unwrapped --lines 200
```

- Devin の報告をそのまま信じない。`git diff` を見る、テストを自分でも回すなどして確かめてから、ユーザーに報告する
- 読み切れないときは、結果を Markdown で一時フォルダに書かせ、パスだけ返させて読む

## 5. 守ること

- Devin が `blocked` (承認・質問の画面) になったら、自分で答えずにユーザーに聞く
- commit・push・本番への書き込み・外部への公開は Devin にさせない。必要なら自分がユーザーに確認してから行う
- 自分が作っていないペイン・エージェントは閉じない。Devin のペインを閉じるのも、ユーザーに頼まれたときだけ
