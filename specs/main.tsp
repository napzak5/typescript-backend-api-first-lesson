import "@typespec/http";
import "@typespec/rest";
import "@typespec/openapi";
import "@typespec/openapi3";

// Import all models
// common.tsp is imported by each model file, so we don't need to import it here
import "./models/_shared/common-api-patterns.tsp";
import "./models/auth.tsp";
import "./models/salon.tsp";
import "./models/staff.tsp";
import "./models/service.tsp";
import "./models/customer.tsp";
import "./models/booking.tsp";
import "./models/review.tsp";
import "./models/attachment.tsp";
import "./models/treatment.tsp";
import "./models/payment.tsp";
import "./models/inventory.tsp";

// Import all operations
import "./operations/system-operations.tsp";
import "./operations/auth-operations.tsp";
import "./operations/salon-operations.tsp";
import "./operations/staff-operations.tsp";
import "./operations/service-operations.tsp";
import "./operations/customer-operations.tsp";
import "./operations/booking-operations.tsp";
import "./operations/review-operations.tsp";
import "./operations/attachment-operations.tsp";
import "./operations/treatment-operations.tsp";
import "./operations/payment-operations.tsp";
import "./operations/inventory-operations.tsp";

using TypeSpec.Http;
using TypeSpec.Rest;
using TypeSpec.OpenAPI;

// Where the requirement documents are read. A tag names the document of its domain
const REQUIREMENTS = "https://github.com/napzak5/typescript-backend-api-first-lesson/blob/main/docs";

@service(#{ title: "Beauty Salon API" })
@info(#{ version: "1.0" })
@server("https://api.beauty-salon.com", "Production API Server")
@server("https://api-staging.beauty-salon.com", "Staging API Server")
@server("http://localhost:3000", "Local Development Server")
@useAuth(BearerAuth)
// What each group of operations is, in the order the API reference lists them. A new tag is added here
@tagMetadata(#[
  #{
    name: "System",
    description: "稼働の監視に使うオペレーションです。プロセスが生きているか、リクエストを受けられるか、依存先の状態を答えます。監視の仕組みが呼ぶので、認証は要りません。",
  },
  #{
    name: "Authentication",
    description: "登録、ログインとログアウト、パスワードの再設定、メールアドレスの確認、2 要素認証、セッションを扱います。",
    externalDocs: #{
      url: "${REQUIREMENTS}/authentication.md",
      description: "認証と認可の要件",
    },
  },
  #{
    name: "Admin - Authentication",
    description: "管理者が、ユーザーのアカウントを読み、ロックを解除し、2 要素認証をリセットします。",
    externalDocs: #{
      url: "${REQUIREMENTS}/authentication.md",
      description: "認証と認可の要件",
    },
  },
  #{
    name: "Salons",
    description: "サロン（店舗）と、その営業時間を扱います。",
    externalDocs: #{
      url: "${REQUIREMENTS}/salons.md",
      description: "サロンの要件",
    },
  },
  #{
    name: "Staff",
    description: "サロンのスタッフ台帳、勤務スケジュール、招待、ログインアカウントと、顧客に見せるプロフィールを扱います。",
    externalDocs: #{
      url: "${REQUIREMENTS}/staff.md",
      description: "スタッフ台帳の要件",
    },
  },
  #{
    name: "Services",
    description: "サロンのメニュー（サービス）と、そのカテゴリーを扱います。",
    externalDocs: #{
      url: "${REQUIREMENTS}/service-menu.md",
      description: "サービスメニューの要件",
    },
  },
  #{
    name: "Customers",
    description: "顧客台帳と、顧客本人のプロフィール、好みの設定を扱います。",
    externalDocs: #{
      url: "${REQUIREMENTS}/customers.md",
      description: "顧客台帳の要件",
    },
  },
  #{
    name: "Bookings",
    description: "サロンの予約台帳、予約の施術明細、空き枠と、顧客本人の予約を扱います。",
    externalDocs: #{
      url: "${REQUIREMENTS}/bookings.md",
      description: "予約台帳の要件",
    },
  },
  #{
    name: "Reviews",
    description: "レビューと、その通報、サロンとスタッフごとの集計を扱います。",
    externalDocs: #{
      url: "${REQUIREMENTS}/reviews.md",
      description: "レビューの要件",
    },
  },
  #{
    name: "Attachments",
    description: "添付ファイル（施術の写真や書類）と、その共有リンクを扱います。",
    externalDocs: #{
      url: "${REQUIREMENTS}/attachments.md",
      description: "添付ファイルの要件",
    },
  },
  #{
    name: "Share",
    description: "共有リンクを受け取った人が、ファイルを読みます。",
    externalDocs: #{
      url: "${REQUIREMENTS}/attachments.md",
      description: "添付ファイルの要件",
    },
  },
  #{
    name: "Treatments",
    description: "施術記録と、施術で使った商材、施術写真、施術の統計を扱います。",
    externalDocs: #{
      url: "${REQUIREMENTS}/treatments.md",
      description: "施術記録の要件",
    },
  },
  #{
    name: "Medical Charts",
    description: "カルテと、顧客のアレルギーを扱います。",
    externalDocs: #{
      url: "${REQUIREMENTS}/medical-charts.md",
      description: "カルテの要件",
    },
  },
  #{
    name: "Sales",
    description: "来店ごとの会計（売上）と、その明細、支払いの記録、レシート、請求額の試算を扱います。",
    externalDocs: #{
      url: "${REQUIREMENTS}/sales.md",
      description: "売上台帳の要件",
    },
  },
  #{
    name: "Payment Methods",
    description: "サロンが会計で使う支払い方法を扱います。",
    externalDocs: #{
      url: "${REQUIREMENTS}/payments.md",
      description: "支払いの要件",
    },
  },
  #{
    name: "Payments",
    description: "売上の決済取引の返金を扱います。",
    externalDocs: #{
      url: "${REQUIREMENTS}/payments.md",
      description: "支払いの要件",
    },
  },
  #{
    name: "Sales Reports",
    description: "売上を集計したレポートを扱います。",
    externalDocs: #{
      url: "${REQUIREMENTS}/sales-reports.md",
      description: "売上レポートの要件",
    },
  },
  #{
    name: "Points",
    description: "顧客のポイントの付与、利用、調整、失効と、残高、履歴を扱います。",
    externalDocs: #{
      url: "${REQUIREMENTS}/points.md",
      description: "ポイント台帳の要件",
    },
  },
  #{
    name: "Products",
    description: "サロンの商品の台帳を扱います。",
    externalDocs: #{
      url: "${REQUIREMENTS}/products.md",
      description: "商品の要件",
    },
  },
  #{
    name: "Inventory",
    description: "商品の在庫と、在庫の移動を扱います。",
    externalDocs: #{
      url: "${REQUIREMENTS}/inventory.md",
      description: "在庫の要件",
    },
  },
  #{
    name: "Purchase Orders",
    description: "仕入先への発注と、その承認、取り消し、入荷、発注の提案を扱います。",
    externalDocs: #{
      url: "${REQUIREMENTS}/purchase-orders.md",
      description: "発注の要件",
    },
  },
  #{
    name: "Inventory Alerts",
    description: "在庫のアラートと、その確認を扱います。",
    externalDocs: #{
      url: "${REQUIREMENTS}/inventory-alerts.md",
      description: "在庫のアラートの要件",
    },
  }
])
@doc("""
  美容サロンの店舗、スタッフ、メニュー、顧客、予約、会計、在庫、施術の記録を扱う API です。
  
  オペレーションやプロパティの説明が、次の規則と違うことを言うときは、その説明に従います。
  
  # 認証
  
  `Authorization: Bearer <アクセストークン>` で認証します。アクセストークンは、ログインの応答にあります。認証の要らないオペレーションは、それぞれに示してあります。認証の要らないオペレーションは、`Authorization` ヘッダーを見ません。無効なアクセストークンが付いていても、答えは同じです。
  
  # 確認の順序
  
  リクエストは、次の順に確かめ、最初に合わなかったところで答えます。
  
  1. リクエストの数が、上限を超えていないか（429）
  2. パスのパラメーターを読めるか（400）。本文を定義しているオペレーションでは、本文が JSON か（415）、大きすぎないか（413）、JSON として読めるか（400）
  3. アクセストークンが有効か（401）
  4. 利用者に権限があるか（403）
  5. パスの ID が、正しい形か（400）
  6. クエリと本文が、規則に合うか（400）
  7. 対象と、リクエストが指すものがあるか（404、400）。保存されている状態が、その操作を許すか（409）
  
  - 1 と 2 は、認証より前です。稼働の監視は、1 から 4 を確かめません。
  - 権限は、判定に要る値がそろったところで確かめます。ロールだけで決まる権限は 4 で確かめるので、権限のない利用者には、ID や本文が誤っていても 403 を返します。パスのサロンで決まる権限は、その ID の形を確かめた直後に確かめます。クエリや本文のサロンで決まる権限は 6 のあとに、保存されている値で決まる権限は対象を読んだあとに確かめます。
  - 400 は、1 つの段階で見つかった違反をすべて返します。別の段階の違反は混ぜません。
  - 7 の中の順序は領域ごとに決まっていて、領域の要件にあります。
  
  # リクエスト
  
  - 本文は JSON です（`Content-Type: application/json`）。本文があるのに、`Content-Type` がない、JSON でない、文字コードが Unicode でない（`charset=shift_jis` など）ときは 415 です。圧縮した本文は、gzip、deflate、br を受け付け、ほかの `Content-Encoding` は 415 です。
  - パスのパラメーターの `%` の書き方が誤っていて読めないときは 400 です。
  - クエリと本文に、定義にないキーがあると 400 です（`unrecognized_keys`）。`id` や `createdAt` のようにサーバーが決める値も、リクエストに書けば同じです。クエリのパラメーターを定義していないオペレーションはクエリを、本文を定義していないオペレーションは本文を読みません。そこに何を書いても、答えは変わりません。
  - クエリの同じパラメーターを 2 回書くと 400 です（`invalid_type`。列挙と真偽値のパラメーターでは `invalid_value`）。配列のパラメーターは、繰り返して書けます。
  - 作成のリクエストには、すべてのプロパティを書きます。値のないプロパティは null です。
  - 更新は `PATCH` で、書いたプロパティだけを変えます。null は値を消します。プロパティを 1 つも書かない更新は 400 です（`custom`。`field` は空文字）。
  - ID は UUID です。英字は大文字でも小文字でも同じ ID で、レスポンスでは小文字です。UUID でない ID は 400 です（`invalid_format`）。
  - 日時は UTC の ISO 8601 です。リクエストは、秒まで書いて `Z` で終えます（`2026-11-20T03:40:00Z`。秒の小数は、書いても書かなくても構いません）。レスポンスはミリ秒まで書きます（`2026-11-20T03:40:00.000Z`）。
  - 日付は `YYYY-MM-DD` です。
  - リクエストの日付と日時は、1900-01-01 から 2999-12-31 までです。日時は、UTC の日付で数えます。
  - 金額は、リクエストでもレスポンスでも、サロンの通貨（`currency`）での額で、小数のない数です。
  - 文字列は、書いたとおりに保存します。前後の空白も除きません。文字数は、Unicode のコードポイントで数えます。空白だけの文字列を指定できないプロパティには、空文字列も指定できません。
  - URL は `http` か `https` で、ホストはドメイン名です。IP アドレスと `localhost` は指定できません。前後に空白のある値と、途中にタブや改行のある値は、URL として受け付けません。
  - クエリの真偽値は、`true` か `false` です。
  
  # 一覧
  
  ページに分かれた一覧は、先へだけ進みます。
  
  - 次のページは、`meta.nextCursor` の値を `cursor` に書いて読みます。`cursor` は、一覧の中の位置を、項目で指します。
  - `cursor` の値は、項目の ID です。UUID でない値は 400 です（`invalid_format`）。別の形の `cursor` を使う一覧は、その形をオペレーションが言います。
  - `cursor` が指す項目は、絞り込みの条件に合わなくても構いません。その項目の位置の次から返します。
  - `cursor` が、利用者がその一覧で読めるどの項目も指さないときは 400 です（`not_found`）。一覧に載らない項目を指す `cursor` にも続きを返す一覧（在庫の少ないものの一覧など）は、どの項目がそうかを、オペレーションが言います。
  - 前のページを読んだあとに削除された項目を `cursor` が指すときは、その項目の位置がまだ分かる一覧は、位置の次から返します。分からない一覧は 400 を返します（`not_found`）。400 のときは、最初のページから読み直します。
  - ページと `meta.total` は、同じ時点のものです。
  - 並びは、オペレーションごとに決まっています。日時の順は、保存している日時の順です。保存している日時はマイクロ秒までで、レスポンスの日時はミリ秒までなので、レスポンスでは同じ日時の項目が、ID の順に並ぶとは限りません。
  - 文字列の順は、Unicode のコードポイントの順です（`A10`、`a-1`、`a2` の順）。
  - 絞り込みの条件を複数書くと、すべてに合う項目を返します。
  - 日時による絞り込みは、保存している日時を、レスポンスと同じミリ秒までの値にして比べます。レスポンスの日時を条件に書けば、その項目も合います。
  - ID による絞り込み（`salonId`、`customerId` など）は、一覧の項目を選ぶだけで、ID が指すものがあるかは確かめません。指すものがなければ、合う項目がないので、空のページを返します。クエリの ID のうち、何についての一覧かを決めるもの（省略できない `salonId` など）は違い、指すものがなければ 400 です（`not_found`）。どの ID がそうかは、オペレーションが言います。
  
  # レスポンス
  
  - 成功の本文は `{ data, meta, links }` です。本文のない成功（204）、ファイルを返すオペレーション、`/api/system` のオペレーションは違います。
  - ファイルを返すオペレーションは、ファイルの名前を `Content-Disposition` ヘッダーに書きます。CORS で許可したオリジンのページも、このヘッダーを読めます。
  - 値のないプロパティは null です。空文字や既定値には置き換えません。
  - `createdAt` は作成した日時、`updatedAt` は最後に書き込んだ日時です。作成の直後は、2 つは同じ値です。
  - 作成の応答の `Location` ヘッダーは、`links.self` と同じ URL です。
  - `links` と `Location` の URL は、リクエストのパスから作ります。応答が表すものの ID と番号は、サーバーの書き方です（ID は小文字。`001` と書いた版の番号は `1`）。それより前の部分は、リクエストに書いたとおりの綴りです（`/salons/{salonId}/services/{id}` の `salonId` を大文字で書けば、大文字のままで、`id` は小文字です）。大文字でも小文字でも、同じものを指します。
  - 本文のあるレスポンスの `Content-Type` には、`charset=utf-8` が付きます（`application/json; charset=utf-8`、`application/problem+json; charset=utf-8`、`text/csv; charset=utf-8`）。
  - `ETag` と `Last-Modified` は返しません。条件付きのリクエスト（`If-None-Match`、`If-Modified-Since`）にも、全体を返します。
  - リクエストの数の上限は、クライアントのアドレスごとに、サーバーのインスタンスごとに数えます。稼働の監視と、`OPTIONS` のリクエスト（CORS のプリフライト）は数えません。それ以外のレスポンスには、上限と残りを言う `RateLimit`、`RateLimit-Policy` ヘッダーがあります。
  - どのレスポンスにも `X-Request-Id` ヘッダーがあります。値は、リクエストの `X-Request-Id`（英数字と `_`、`.`、`:`、`-` の 128 文字まで）か、なければ新しい UUID です。本文の `correlationId` も同じ値です。
  - 読み取りは、進行中の書き込みを待たず、確定している値だけを返します。返す値（`data`、ファイルの中身）は、どれも同じ時点のものです。権限、指すものがあるか、「今日」を決めるサロンのタイムゾーンは、その前に確かめます。
  
  # エラー
  
  エラーの本文は、問題の詳細（RFC 9457。`application/problem+json`）です。稼働の監視の 503 だけは、監視の結果を返します。
  
  - エラーのレスポンスは、キャッシュに保存させません（`Cache-Control: no-store`）。
  - 文（`title`、`detail`、`errors[].message`）は、`Accept-Language` から選んだ言語で書きます（下の「エラーの言語」）。`code`、`field`、`rule` は、言語で変わりません。成功のレスポンスも、言語で変わりません。
  - パスが指すものがなければ 404、クエリ、本文、`cursor` が指すものがなければ 400（`not_found`）です。一覧の、ID による絞り込みだけは違います（上の「一覧」）。
  - 権限の届かないもの（ほかのサロンのレコードなど）と、削除したものは、存在しないものと区別しません。削除したものを扱うオペレーション（復元など）と、一覧の `cursor`（上の「一覧」）は違います。
  - 規則に合わない値は 400 で、`errors` に 1 件ずつ入ります。画面は、`field` と `rule` で分岐します。
  
  `rule` の値は、次のとおりです。これ以外の `rule` は、領域の要件にあります。
  
  - `invalid_type`: 型が違う。必須のキーがない。null にできない値が null。整数でない
  - `invalid_format`: UUID、日付、日時、時刻、メールアドレス、URL、決まった書式の文字列の形でない。空白だけの文字列と、空文字列。数値でないクエリの値
  - `invalid_value`: 列挙にない値。`true` でも `false` でもない、クエリの真偽値
  - `too_small`、`too_big`: 数、長さ、件数、日付が範囲の外
  - `not_multiple_of`: 小数が 2 桁を超える
  - `unrecognized_keys`: 定義にないキー
  - `not_found`: クエリ（一覧の絞り込みを除く）、本文、`cursor` が指すものがない
  - `custom`: 型、書式、範囲では表せない規則に合わない（複数の値にまたがる規則、電話番号の数字の数など）
  
  # エラーの言語
  
  エラーの文は、日本語か英語です。リクエストの `Accept-Language`（RFC 9110 の 12.5.4）から、次のように選びます。
  
  1. ヘッダーを `,` で分け、1 つずつ、言語の範囲と重み（`;q=`）として読みます。重みは 0 から 1 で、小数は 3 桁までです。書いていなければ 1 です。文法に合わない要素は、ないものとします。
  2. 重みが 0 より大きい範囲を、重みの大きい順に、同じ重みなら書いてある順に試します。日本語か英語を言う最初の範囲で決まります。
  3. 範囲が言う言語は、タグの最初の部分で決めます。`ja-JP` も `ja-Jpan-JP` も日本語です。大文字と小文字は区別しません。`*` は、言語を言いません。
  4. 重みが 0 の範囲は、その言語を受け取らないという意味で、何も決めません。
  5. どの範囲でも決まらないときは、英語です。英語を受け取らないリクエスト（`en;q=0`）には日本語、どちらも受け取らないリクエストには英語です。
  
  | `Accept-Language` | 言語 |
  |---|---|
  | （なし） | 英語 |
  | `ja-JP,ja;q=0.9,en;q=0.8` | 日本語 |
  | `en;q=0.5,ja;q=0.6` | 日本語 |
  | `fr-FR,fr;q=0.9` | 英語 |
  | `*` | 英語 |
  | `en;q=0` | 日本語 |
  | `ja_JP`（文法に合わない） | 英語 |
  
  合う言語がないリクエストも、406 にはしません。エラーのレスポンスは、選んだ言語を `Content-Language` ヘッダーに書き、`Vary` に `Accept-Language` を加えます。成功のレスポンスには、どちらも付けません。
  """)
namespace BeautySalon {

}
