# 開発ワークフローガイド

前提のツール、初回の手順、コマンドの一覧は [README](../README.md) に、TypeSpec と
データベースを変えるときの決まりは [CLAUDE.md](../CLAUDE.md) の "Development Workflow"
にあります。Makefile のターゲットは `make help` が一覧します。

## 日々の流れ

```mermaid
flowchart TD
    change["変更を決める"] --> what{"何を変えるか"}
    what -->|"テーブル"| schema["スキル database-schema の手順"]
    what -->|"API のコントラクト"| contract["スキル api-contract の手順"]
    schema --> apiDb["pnpm check:api-db"]
    contract --> apiDb
    what -->|"コードだけ"| code["コードとテストを書く（pnpm dev で動かす）"]
    apiDb --> code
    code --> local["pnpm format:fix、pnpm lint、pnpm test。型は pnpm build:dev のあと pnpm typecheck"]
    local --> commit["git commit：生成したファイルも、その原因と同じコミットに"]
    commit --> ciCheck["make ci-check。テーブルを変えたら make db-check も"]
    ciCheck --> push["push：CI が同じ確認をする"]
```

- `pnpm check:api-db` は `schema.ts` と OpenAPI 文書の両方を読みます。テーブルとコントラクトを
  両方変えるときは、両方を生成してから実行します。
- `make ci-check` と `make db-check` は、コミットのあとに実行します。どちらも生成し直したファイルを
  Git の内容と比べるので（`scripts/check-clean.ts`）、まだコミットしていない生成物があると失敗します。
- `make db-check` は、接続先のデータベースを作り直します。そのため `make ci-check` には入っていません。
  消えてよいデータベースに対して実行します。
- コミットのフック（`.husky/pre-commit`、`.lintstagedrc.json`）は、ステージしたファイルを整形し
  lint するだけです。型検査とテストは自分で実行します。
- CI と、そこからイメージができるまでは [リリースワークフローガイド](./release-workflow.md) にあります。

## ビルドが要るとき

ビルドしておく必要があるのは、`pnpm typecheck` と `pnpm start:backend` だけです。型検査は、
ワークスペースのパッケージをビルドした型定義（`dist`）で解決するので、クローンした直後の
`pnpm typecheck` は `@beauty-salon-*` を解決できずに失敗します。`pnpm dev`、`pnpm dev:backend`、
データベースのコマンド、テストは、パッケージをソースから読みます（エクスポート条件
`@beauty-salon-backend/source` と `@beauty-salon-frontend/source`）。依存先のパッケージを変えても、
ビルドし直す必要はありません。

## メールを手元で試す

`pnpm dev` を起動し、portal（<http://localhost:3001/register>）で登録します。確認のメールは、
`make infra-up` が起動する Mailpit（<http://localhost:8025>）に届き、そのリンクが portal の画面を
開きます。

## 依存関係

- 依存関係は、それを使うパッケージに追加します（`pnpm --filter <パッケージ> add <名前>`）。
  使っているのに載っていない依存と、使われていない依存は、`pnpm knip` が報告します。
- `make audit` が、修正版のない勧告で失敗するときは、`pnpm-workspace.yaml` の `audit.ignore` に
  載せます。理由と、外す条件をそこにコメントで書き、イシューで追います。

## バグを直す

不具合を再現するテストを、直す層のテストに先に足し、失敗するのを見てから直します。
失敗するのを見ていないテストは、不具合を捉えているかどうか分かりません。

```bash
pnpm --filter @beauty-salon-backend/domain run test salon.usecase        # ファイル名の一部で絞る
pnpm --filter @beauty-salon-backend/api run test:integration salon       # PostgreSQL が要る
```

テストの書き方は、スキル [backend-testing](../.claude/skills/backend-testing/SKILL.md) と
[frontend-testing](../.claude/skills/frontend-testing/SKILL.md) にあります。
