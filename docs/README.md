# Documentation Index

The conventions every change follows are in [CLAUDE.md](../CLAUDE.md); set-up,
commands and the operation of the API server are in the
[README](../README.md).

A fact is written once, in the place that changes with it:

| Fact | Place |
|------|-------|
| The rule of one property or one operation | The contract (`specs/`), read as the [API reference](https://napzak5.github.io/typescript-backend-api-first-lesson/) |
| A rule every operation shares | The description of the service, the first page of the API reference |
| A rule across the operations of a domain, and its reason | The document of the domain, below |
| How to work | A skill (`.claude/skills/`) |
| Why code is as it is | A comment at that code |

The skill [requirements-docs](../.claude/skills/requirements-docs/SKILL.md)
says how a document and a text of the contract are written. When a document
disagrees with the code, the document is wrong: fix it in the same change.

## The System

- [Architecture Overview](./architecture-overview.md): the parts, the direction of the dependencies, how the types are made, the path of a request
- [画面](./screens.md): the addresses of the three applications, and who uses each

## Requirements of the Domains

Each is in Japanese and says what belongs to what, who handles it and why,
the order of the checks, the rules across operations, and what is
deliberately not there.

- [認証と認可](./authentication.md)
- [サロン](./salons.md)
- [サービスメニュー](./service-menu.md)
- [顧客台帳](./customers.md)
- [スタッフ台帳](./staff.md)
- [予約台帳](./bookings.md)
- [売上台帳](./sales.md)
- [支払い](./payments.md)
- [売上レポート](./sales-reports.md)
- [ポイント台帳](./points.md)
- [レビュー](./reviews.md)
- [商品](./products.md)
- [在庫](./inventory.md)
- [発注](./purchase-orders.md)
- [在庫のアラート](./inventory-alerts.md)
- [施術記録](./treatments.md)
- [カルテ](./medical-charts.md)
- [添付ファイル](./attachments.md)
- [メール](./email.md)
- [多言語](./i18n.md)

## Development

- [開発ワークフローガイド](./development-workflow.md): set-up, the daily loop, the checks before a commit
- [環境変数設定ガイド](./env-configuration.md): the environment files and what goes into them
- [リリースワークフローガイド](./release-workflow.md): CI, the images, what a release needs
- [Multi-Agent Collaboration Framework](./multi-agent-collaboration-framework.md): which AI agent owns what, and the hand-overs

## Skills

| Skill | Read it before |
|-------|----------------|
| [requirements-docs](../.claude/skills/requirements-docs/SKILL.md) | writing a document here or a `@doc` of the contract |
| [api-contract](../.claude/skills/api-contract/SKILL.md) | changing a model or an operation in TypeSpec |
| [database-schema](../.claude/skills/database-schema/SKILL.md) | changing a table |
| [backend-domain](../.claude/skills/backend-domain/SKILL.md) | adding or changing a domain of the backend |
| [type-safety](../.claude/skills/type-safety/SKILL.md) | reaching for `any`, a type assertion, a type guard or a `throw` |
| [backend-testing](../.claude/skills/backend-testing/SKILL.md) | writing a backend test |
| [i18n](../.claude/skills/i18n/SKILL.md) | adding a text that is told in more than one language |
| [frontend-ui](../.claude/skills/frontend-ui/SKILL.md) | adding or changing a component, a form, a stylesheet or a screen |
| [frontend-api](../.claude/skills/frontend-api/SKILL.md) | calling the API from the frontend |
| [frontend-testing](../.claude/skills/frontend-testing/SKILL.md) | writing a frontend test |
