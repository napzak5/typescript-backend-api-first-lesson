# リリースワークフローガイド

リポジトリが自動で行うのは、チェックに通ったコミットのイメージを GitHub Container Registry に
push するところまでです。環境変数の設定、データベースのマイグレーション、イメージの展開、
ロールバック、監視は自動化されておらず、運用者が行います。各ジョブが何をするかは
`.github/workflows/` のワークフローに、イメージの中身は `Dockerfile.backend` と
`Dockerfile.frontend` にあります。

## push からイメージまで

```mermaid
flowchart TD
    pr["プルリクエスト"] --> ci["ci.yml：チェック、テスト、カバレッジ、ブラウザーのテスト、4 つの環境のビルド、監査"]
    pr -->|"Dockerfile かソースを変えるとき"| docker["docker-validation.yml：4 つのイメージをビルドし、起動して確かめる。push はしない"]
    ci -->|"ジョブ Coverage が通ったら"| merge["main にマージ"]
    merge --> ciMain["main の ci.yml"]
    ciMain -->|"監査（security）以外のジョブが通ったら"| staging["publish-images.yml：staging のイメージ"]
    merge -->|"specs/ などを変えたとき"| pages["api-reference.yml：API リファレンスを GitHub Pages に公開"]
    manual["Actions の画面から手で実行"] --> chosen["publish-images.yml：staging か production のイメージ"]
    staging --> operator["運用者の作業"]
    chosen --> operator
```

プルリクエストは、`ci.yml` のジョブ Coverage が通らなければ、`main` にマージできません（リポジトリの
ルールセット `main-protection`）。このジョブは、テストが通ったあと、テストしたパッケージの
カバレッジを測り、どれかが 100% に届かなければ失敗します。結果は、プルリクエストのコメントに
書きます。パッケージごとの表で、`main` での前回の計測との差が付きます。マージしたブランチは、
GitHub が消します。

## 運用者が行う作業

次の順に行います。

1. **イメージのコミットを確かめる。** 手で実行した `publish-images.yml` は CI を待たず、選んだ
   ブランチの先頭からイメージを作ります。そのコミットの CI が通っていることは、実行する人が
   確かめます。フロントエンドのイメージは、各アプリの `.env.staging` か `.env.production` の
   `VITE_*` を埋め込むので、イメージを作る前に、それがリリース先に合っていることを確かめます。
   `production` の GitHub Environment に承認などの保護ルールを付けるなら、最初に `production` で
   実行する前に、リポジトリの設定で作ります。ない Environment は、最初の実行で GitHub が
   保護なしに作ります。
2. **環境変数を設定する。** サーバーは、足りない変数があると起動しません。新しい版が足した変数
   （`app-config.ts` の差分）を、その版を起動する前に設定します（[環境変数設定ガイド](./env-configuration.md)）。
   添付ファイルのオブジェクトストレージは、リポジトリの外で用意します。バケット（サーバーは作らない）、
   バケットの CORS、使うストレージに対するストレージのテスト（`TEST_STORAGE_*`。実行のしかたは
   `s3-file-storage.integration.test.ts` の先頭のコメント）、`POST /api/v1/attachments/purge` を
   `admin` のアクセストークンで定期的に呼ぶ仕組みです（[添付ファイル](./attachments.md)）。
3. **データベースをマイグレーションする。** 新しい版はそのスキーマを前提にするので、イメージを
   入れ替える前に行います。本番イメージはソースも開発用の依存も持たないので、リリースする
   コミットをチェックアウトして `pnpm install` を済ませた場所から実行します。

   ```bash
   DATABASE_URL=<対象のデータベースの接続 URL> pnpm db:migrate
   ```

   `DATABASE_URL` は、必ずコマンドに付けます。付けなければ `.env` か `.env.<NODE_ENV>` の値に
   向かいます。マイグレーションは前にしか進まず、取り消すスクリプトはありません。
4. **イメージを展開する。** 手順はデプロイ先のプラットフォームによります。サーバーの振る舞い
   （プローブ、`SIGTERM` での終わり方、ログ）は、README の "Operating the API Server" にあります。
5. **確かめる。** `GET /api/system/ready` が 200 を返すことと、メールが 1 通届くことを確かめます。
   サーバーは SMTP サーバーを、起動のときにもプローブでも確かめないからです。

## ロールバックと監視

どちらも、リポジトリに手順も設定もありません。前の版のイメージは、コミットの短縮 SHA を含む
タグで選べますが、データベースは戻りません。前の版に戻すときは、その版が、適用したマイグレーションの
あとのスキーマで動くことを確かめます。
