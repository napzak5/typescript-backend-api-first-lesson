# 環境変数設定ガイド

サーバーが読む変数の意味と、`staging` と `production` で断られる値は、ルートの
[README](../README.md) の "Operating the API Server" にあります。どのファイルが読まれるかは
`backend/packages/config/src/env-loader.ts` が、受け付ける値は
`backend/packages/config/src/app-config.ts` が定めます。

## どのファイルが使われるか

- ローカルの開発に `.env` は要りません。`NODE_ENV` がなければ、サーバーもデータベースのコマンドも
  `.env.localhost` を読み、その値は `make infra-up` が起動する PostgreSQL、Mailpit、SeaweedFS を
  指しています。
- ルートに `.env`（Git で追跡されない）を置くと、サーバーとデータベースのコマンドは
  `.env.<NODE_ENV>` の代わりにそれを読み、Docker Compose も `docker-compose.yml` の `${…}` を
  それで置き換えます。置くなら、`DATABASE_URL`（サーバーとコマンドが読む）と `POSTGRES_*`
  （Compose の `postgres` サービスが読む）が、同じデータベースを指すようにそろえます。
- 1 回だけ別の値を使うときは、コマンドの前に付けます。プロセスの変数が、ファイルより優先されます。

  ```bash
  DATABASE_URL=postgres://<user>:<password>@<host>:5432/<database> pnpm db:migrate
  ```

- テストは、環境ファイルの `DATABASE_URL` を使いません。PostgreSQL は `TEST_DATABASE_URL` で
  受け取ります（README の "Testing"）。
- `.env.development`、`.env.test`、`.env.staging`、`.env.production` は、`NODE_ENV` がその値の
  ときに読まれます。`.env.staging` と `.env.production` の接続先と秘密の値はプレースホルダーで、
  publish されるイメージには、どの環境ファイルも入りません。`.env.example` は記入例、`.env.template` は
  変数名の一覧です。
- どのファイルもサーバーを完全に設定すること、どのコードも読まない変数を置かないこと、手元用の
  ファイルが `docker-compose.yml` の既定値を指すことは、
  `backend/packages/config/src/__tests__/app-config.test.ts` の `environment files` が確かめます。

## サーバーが読む変数

どれも必須で、既定値はコードにありません。足りないか不正な変数があると、サーバーは起動しません。

変数を足すときは、`CLAUDE.md` の "Configuration" の決まり（スキーマ、すべての `.env.*`、
README の表）に加えて、次の 2 つを行います。

1. `app-config.test.ts` の `variables` に足し、変数の数を確かめるテストを直す。
2. デプロイ先には、その変数を読む版を起動する前に設定する
   （[リリースワークフローガイド](./release-workflow.md)）。

`TWO_FACTOR_ENCRYPTION_KEY` は、環境ごとに別の値にします。1 つの環境の鍵が漏れても、ほかの環境の
シークレットは読めないようにするためです。いちど使い始めた値は変えません（環境ファイルのコメントに
理由があります）。

## フロントエンドの環境変数

- `VITE_*` は、各アプリの `.env.<Vite のモード>` から読まれ、ビルドのときにバンドルへ埋め込まれます。
  実行のときには変えられず、値を変えるにはビルドし直します。
- 変数を足すときは、使うアプリのすべての `.env.*` と、`src/vite-env.d.ts` の両方に足します。
- どのテストも確かめない、値どうしの約束があります。
  - バックエンドの `PUBLIC_APP_URL`（メールのリンクが開く画面）と、各アプリの `VITE_PORTAL_APP_URL` は、
    同じ portal のオリジンです。
  - バックエンドの `CORS_ORIGIN` は、3 つのアプリのオリジン（`VITE_*_APP_URL`）をすべて含みます。
    各アプリの `VITE_BACKEND_BASE_URL` は、そのバックエンドのオリジンです。

## 秘密情報の扱い

- リポジトリにある `.env.*` は、どれも Git で追跡されています。本物の秘密情報は書かず、
  デプロイ先ではプロセスの環境変数として渡します。
- 秘密情報は、`DATABASE_URL` のパスワード、`SMTP_PASSWORD`、`TWO_FACTOR_ENCRYPTION_KEY`、
  `STORAGE_SECRET_ACCESS_KEY` です。
- `VITE_*` の値は、ブラウザーに配られるバンドルに入ります。秘密情報を入れてはいけません。
