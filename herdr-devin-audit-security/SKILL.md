---
name: herdr-devin-audit-security
description: herdr で Devin を 4 体並列に起動してプロジェクト全体を監査し、セキュリティ部分は既存の security-audit の完全監査の手順で行う。ユーザーが /herdr-devin-audit-security と打ったときだけ使う。
---

# herdr-devin-audit-security: 全体監査 + security-audit

最初に Skill ツールで `security-audit` を読み込み、`~/.claude/skills/herdr-devin-audit/SKILL.md` も読む。このスキルを打つことは、security-audit の **Full audit mode** の依頼にあたる。

- セキュリティ: **security-audit の決まりが優先**。6 つの段階、網羅の台帳、`findings.json`、検証スクリプト、3 つの報告書をそのまま作る。profile は `deep`
- それ以外 (正しさ、設計と Igeta 準拠、テストと運用): herdr-devin-audit に従う

## 役の対応

| security-audit の役 | このスキルでの担当 |
|---|---|
| Parent (共有ファイルを書く唯一の役) | Claude |
| 偵察の 4 件、hunter | Devin 4 体 (`~/.claude/skills/herdr-devin-audit/setup.sh`) |
| critic | 新しく起動した Devin |
| verifier | 発見に関わっていない、新しく起動した Devin。`confirmed` は Claude もコードを読んで確かめる |

## Devin に渡すときの決まり

- security-audit の該当する指示文 (HUNTING.md などの固定の文面を含む) は、要約せず写して渡す。スキルのファイルは写しの外にあるので、必要な部分を `DIR/.audit/` に置いてから指示する
- Devin は**ソースを読むだけ**。対象コードの実行、ビルド、テスト、通信はしない。security-audit が求める隔離を Devin では保証できないため
- 書くのは自分の写しの `.audit/` の中だけ。共有ファイルは Claude が書く
- 実行して確かめる必要があるものは、security-audit の隔離の条件をすべて満たせる場合に Claude が行う。満たせなければ `needs_validation` にする

## 順番

1. security-audit の準備 (出力先は repo の外の `~/security-audit-skill/<repo名>/run-<N>/`)
2. セキュリティの 6 段階を進める。hunter の波は 4 件ずつ
3. 同じ 4 体で、正しさ・設計・テストと運用を回す (4 体目は読んでいないまとまりの埋め合わせ)。指摘は `GENERAL-REPORT.md` に分けて書く
4. 一般の監査で出たセキュリティの指摘は、security-audit の候補として検証に回す
5. 両方の結論を短くまとめて報告し、未監査の範囲を書く

コードは直さない。結果は commit も公開もしない。
