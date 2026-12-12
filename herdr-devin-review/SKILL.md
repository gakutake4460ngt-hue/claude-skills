---
name: herdr-devin-review
description: Claude が実装した変更を、herdr で起動した Devin に写しの上で壊させ、再現できた不具合だけを直す。Igeta の docs と検査に合わせる。ユーザーが /herdr-devin-review と打ったときだけ使う。
---

# herdr-devin-review: Claude が実装し、Devin は壊す

実装と修正は Claude がする。Devin は**写し**の上で失敗するテストか再現手順を出すだけで、元の作業フォルダには触れない。

## 1. 始める前

- 実装が終わり、テストと検査が通っていること。まだなら先に済ませる
- 根拠の文書を決める。無ければユーザーに受け入れ条件を聞く
  - Igeta の repo: PBI の鍵と tasks (RED の検証観点・DoD)、`spec.md`、`e2e.feature` やテスト仕様 (`docs/ai/specs/`)、上流の `docs/person/`
- 比較元を決める。未 commit の変更だけなら `HEAD`、ブランチ全体なら宛先との分岐点

## 2. 起動する

```bash
~/.claude/skills/herdr-devin-review/setup.sh "$PWD" <比較元>
```

- 出力は `NAME=<名前> PANE=<ペインID> DIR=<写し> STATUS=<started|not_ready>`
- 写しには差分が `.review/diff.patch` にある。`.env*` は入らない (`.env.example` は残る)
- `not_ready` は `herdr agent read <名前> --source visible --lines 40` で画面を見る。承認・信頼の確認なら勝手に答えず、ユーザーに聞く

## 3. 指示を出す

```bash
herdr agent prompt <名前> "<指示>" --wait --timeout 900000
```

Bash の `run_in_background` で回し、終わりの通知を待つ。指示には次を書く。**Claude の説明、考え方、自信のある所は書かない。**

- 役割: `.review/diff.patch` の変更を、根拠の文書に反する動きで壊す。実装は直さない
- 根拠の文書のパス (写しの中の相対パス)
- 見る観点: 受け入れ条件の漏れ、境界値、異常系、冪等性と排他、認可と他テナント (404 / 0 件)、契約 (OpenAPI) とのずれ、レイヤ・境界違反
- 指摘 1 件ごとに: 失敗するテストか再現手順、実行したコマンドと出力、反している文書の箇所。再現できないものは「未確認」に分ける
- テストは新しいファイルに書く。実装、既存のテスト、設定、文書は変えない
- 本番や外部サービスにつながない。commit・push をしない
- 結果は `.review/findings.md` に書き、パスだけ返す

## 4. 判定する

指摘ごとに、次をすべて満たすものだけ採用する。

1. 根拠の文書に反している (好みや提案は採用しない)
2. 元の作業フォルダにテストを自分で移して実行し、**修正前に失敗する**
3. 失敗の理由が指摘どおりである (環境やテストの誤りではない)

- 写しで `git status --short` を見て、新しいテスト以外が変わっていたら、その指摘は疑ってかかる
- Devin の書いたテストは、移す前に中身を読んでから実行する
- 文書が曖昧、または文書どうしが食い違うときは、直さずにユーザーに聞く
- 契約や上流の公開面の不足は、辻褄を合わせず契約の手順 (Step 1) に戻る

## 5. 直して確かめる

- 直すのは Claude。採用したテストは残し、repo のテストの置き場と命名に合わせる
- 全テストと型チェックを回す。Igeta の repo では `check:domain-drift`、`check:deps`、`docs:check` のうち、その repo にあるものも回す
- レビューは 1 回。もう一度回すのはユーザーに頼まれたときだけ (そのときは新しい写しで起動し直す)
- commit・push・PR はユーザーに確認してから。merge の前は `git fetch origin` の後に `igeta approval-scope --base origin/<宛先>` を実行し、`human` か検査不能なら人に渡す

## 6. 報告

指摘の数、再現して直した数、採用しなかった数と理由、未確認、検査の結果、写しのパスを書く。
Devin のペインと写しは残る。閉じる・消すのは、ユーザーに頼まれたときだけ。
