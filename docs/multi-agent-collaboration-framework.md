# Multi-Agent Collaboration Framework

Claude Code のサブエージェントは `.claude/agents/` に定義されています。どのエージェントが何を
持つかと、1 つの機能を作る順序は [AGENTS.md](../AGENTS.md) が一覧し、報告の前に実行する確認
（"Before you report"）と報告に書くこと（"Your report"）は、各定義が定めます。

## 受け渡しの仕組み

- エージェント同士は、直接やり取りしません。呼び出すのはメインのセッションです。各エージェントは
  呼び出し元の会話を知らずに始まり、最後の報告だけを返します。次のエージェントが知るのは、
  呼び出し元がその報告から依頼に写したことだけです。
- 1 つのファイルを変えるエージェントは 1 つです。担当の外に問題を見つけたエージェントは、自分で
  直さず、報告に書いて担当へ戻します。2 つのエージェントが同じファイルを直すと、どちらの判断が
  残ったのか分からなくなるからです。

## 順序と戻り先

```mermaid
flowchart TD
    business["salon-business-expert：要件"] --> design["database-schema-architect と typespec-api-architect：テーブルとコントラクトを合わせて決める"]
    design --> generate["生成：schema.ts と OpenAPI 文書、それから pnpm check:api-db"]
    generate --> earlyReview["design-review-architect：スキーマとコントラクトだけのレビュー（任意）"]
    generate --> backend["backend-typescript-architect：バックエンドとそのテスト"]
    earlyReview --> backend
    backend --> ui["senior-ui-designer：画面の設計"]
    ui --> frontend["senior-frontend-architect：画面の実装"]
    frontend --> review["design-review-architect：層をまたぐレビュー"]
    review --> docs["documentation-specialist：変更で事実でなくなった記述"]
    backend -.->|"カラムかプロパティが足りない"| design
    frontend -.->|"コントラクトに項目かオペレーションがない"| design
    review -.->|"指摘"| design
    review -.->|"指摘"| backend
    review -.->|"指摘"| frontend
```

- `pnpm check:api-db` は `schema.ts` と OpenAPI 文書の両方を読むので、両方の生成が済んでから
  実行します。バックエンドは、それが通ってから始めます。
- スキーマとコントラクトだけのレビューは、生成の直後に頼めます。実装の前に見つけた不一致のほうが、
  直す範囲が小さいからです。
- 下流の層で回避しません。マッパーでの名前の付け替え、null の既定値への置き換え、フロントエンドでの
  型の手書きは、不一致を隠すだけです。見つけた担当は、報告に書いて上流へ戻します。
- 戻した問題が直ったら、戻った工程から先の確認をやり直します。

## 差し戻し

| 見つかった問題 | 戻す先 |
|---|---|
| API のプロパティに対応するカラムがない、NULL 可否が違う | カラムを変えるなら `database-schema-architect`、コントラクトを直すなら `typespec-api-architect` |
| `pnpm check:db-schema` が失敗する | `database-schema-architect` |
| `pnpm check:generated` が失敗する | `typespec-api-architect` |
| 画面に要る項目やオペレーションがコントラクトにない | `typespec-api-architect`。新しいデータなら、先に `database-schema-architect` |
| コントラクトにあるオペレーションに、サーバーが答えない | `backend-typescript-architect` |
| 実装が `CLAUDE.md` の規約に反している | その層の実装の担当 |
| 文書がコードと違う | `documentation-specialist` |
| コードのほうが誤っているように見える | その層の実装の担当。文書の側で合わせない |

## 関連

- [CLAUDE.md](../CLAUDE.md)：規約と、Salon の参照実装
- [AGENTS.md](../AGENTS.md)：エージェントの一覧と、作業の順序
- [アーキテクチャの概要](./architecture-overview.md)：型がどう作られるか
- スキル [database-schema](../.claude/skills/database-schema/SKILL.md)、
  [api-contract](../.claude/skills/api-contract/SKILL.md)、
  [backend-domain](../.claude/skills/backend-domain/SKILL.md)、
  [frontend-ui](../.claude/skills/frontend-ui/SKILL.md)：各層の作り方
