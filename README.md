# claude-skills

自作の [Claude Code](https://claude.com/claude-code) スキル集です。`~/.claude/skills/` に置いて使います。

## スキル一覧

### Devin (SWE-2) との連携

| スキル | 内容 | 起動 |
|---|---|---|
| [devin-swe2](devin-swe2/SKILL.md) | Devin CLI 経由で SWE-2 に、範囲がはっきりした実装タスクを任せる。herdr の中では専用ペインで動かす | 依頼に応じて自動 |
| [herdr-devin](herdr-devin/SKILL.md) | herdr の今のペインの下に Devin を起動し、Claude が指示役、Devin が実行役になる | `/herdr-devin` |
| [herdr-devin-serial](herdr-devin-serial/SKILL.md) | 1 つの worktree で Claude がテストを書き、Devin1 が実装し、Devin2 が壊す。push 前に local CI を通す | `/herdr-devin-serial` |
| [herdr-devin-review](herdr-devin-review/SKILL.md) | Claude が実装した変更を、Devin に写しの上で壊させ、再現できた不具合だけを直す | `/herdr-devin-review` |
| [herdr-devin-audit](herdr-devin-audit/SKILL.md) | Devin を 4 体並列に起動し、プロジェクト全体を監査する (正しさ・セキュリティ・設計・テストと運用) | `/herdr-devin-audit` |
| [herdr-devin-audit-security](herdr-devin-audit-security/SKILL.md) | herdr-devin-audit のセキュリティ部分を security-audit の完全監査の手順で行う | `/herdr-devin-audit-security` |

### Claude Code のサブエージェント

| スキル | 内容 | 起動 |
|---|---|---|
| [subagent-team](subagent-team/SKILL.md) | Agent ツールのサブエージェントで作業を分担する。役割・体数・並列か直列かは Claude がその都度決め、結果は Claude が確かめてから報告する | `/subagent-team` |

### PR

| スキル | 内容 | 起動 |
|---|---|---|
| [pr-gif-embed](pr-gif-embed/SKILL.md) | 画面を変えた PR で、E2E の録画を受入条件の流れごとに GIF にして commit し、PR 本文に貼る | 依頼に応じて自動 |

### Igeta リポジトリで管理しているスキル

次のスキルは [CreaNest/Igeta](https://github.com/CreaNest/Igeta/tree/main/skills) の `skills/` で管理しています。手元ではシンボリックリンクで `~/.claude/skills/` に置いています。

- `create-prd-overview` — アプリ全体の PRD 概要を作る
- `prd-to-basic-design` — PRD から基本設計の一覧 (エンティティ・バッチ・対向システム・帳票) を起案する
- `specify` — PRD から spec.md・e2e.feature・test-manual.md を作る
- `plan-by-feature` — spec.md から Feature 単位の縦切りで実装計画とタスクを作る

## 必要なもの

| スキル | 必要なもの |
|---|---|
| devin-swe2 | Devin CLI (`devin`)。herdr の中で使う場合は herdr |
| herdr-devin* | herdr の中で Claude Code を起動していること (`HERDR_ENV=1`)、Devin CLI |
| herdr-devin-audit-security | 上記に加えて `security-audit` スキル |
| pr-gif-embed | `ffmpeg` (`ffprobe` を含む)、`gh` (ログイン済み)、録画を出せる E2E (Playwright など) |

## インストール

```bash
git clone https://github.com/gakutake4460ngt-hue/claude-skills.git ~/.claude/skills
```

すでに `~/.claude/skills/` がある場合は、使いたいスキルのフォルダだけをコピーするか、シンボリックリンクを張ってください。

```bash
git clone https://github.com/gakutake4460ngt-hue/claude-skills.git ~/src/claude-skills
ln -s ~/src/claude-skills/devin-swe2 ~/.claude/skills/devin-swe2
```

シェルスクリプト (`*.sh`) は実行権限を付けたまま置いてください。
