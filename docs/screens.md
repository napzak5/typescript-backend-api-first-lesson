# 画面

画面は、3 つのアプリケーションにあります。ポータルは、顧客と、サインインしていない人のものです。管理は、サロンで働く人と管理者のもの、ダッシュボードは、サロンを運営する人と管理者のものです。どのアプリケーションも、データを API だけで読み書きします。

## アプリケーションとロール

```mermaid
flowchart LR
    visitor["サインインしていない人"] -->|"サロンを探す、登録、メールのリンク、共有されたファイル"| portal["ポータル<br/>portal-app"]
    customer["顧客<br/>customer"] --> portal
    member["サロンのメンバー<br/>owner、manager、staff"] --> admin["管理<br/>admin-app"]
    operator["管理者<br/>admin"] --> admin
    member -->|"owner、manager"| dashboard["ダッシュボード<br/>dashboard-app"]
    operator --> dashboard
    portal --> api[("API")]
    admin --> api
    dashboard --> api
```

ロールと、その権限は、[認証と認可](./authentication.md) にあります。画面を見せるかどうかは画面が決め、操作を許すかどうかは、リクエストごとに API が決めます。

## ポータル

顧客が、サロンを探して予約し、自分の予約、レビュー、アカウントを扱います。表の「顧客」は、ロール `customer` のアカウントです。

| アドレス | 画面 | 使える人 | 要件 |
|---|---|---|---|
| `/` | サロンを探す | だれでも。サインインは要りません | [サロン](./salons.md) |
| `/salons/:salonId` | サロンの詳細（紹介、営業時間、メニュー、スタッフ、レビュー） | だれでも。レビューに「参考になった」と通報を送れるのは、プロフィールのある顧客 | [サロン](./salons.md)、[メニュー](./service-menu.md)、[レビュー](./reviews.md) |
| `/salons/:salonId/services/:serviceId/booking` | 予約する | 顧客 | [予約台帳](./bookings.md) |
| `/bookings` | 自分の予約の一覧（これから、これまで） | 顧客 | [予約台帳](./bookings.md) |
| `/bookings/:bookingId` | 予約の内容、キャンセル、来店が済んだ予約のレビュー | 顧客。自分の予約だけ | [予約台帳](./bookings.md) |
| `/bookings/:bookingId/reschedule` | 予約の日時の変更 | 顧客。自分の予約だけ | [予約台帳](./bookings.md) |
| `/bookings/:bookingId/review` | レビューを書く | 顧客。来店が済んだ自分の予約だけ | [レビュー](./reviews.md) |
| `/mypage` | マイページ（会員の情報、お客様の情報、好みの設定） | 顧客 | [顧客台帳](./customers.md) |
| `/mypage/profile` | お客様の情報の登録と変更 | 顧客 | [顧客台帳](./customers.md) |
| `/mypage/preferences` | 好みの設定の変更 | 顧客。プロフィールが要ります | [顧客台帳](./customers.md) |
| `/mypage/reviews` | 自分のレビューの一覧と削除 | 顧客 | [レビュー](./reviews.md) |
| `/mypage/reviews/:reviewId` | レビューの変更 | 顧客。自分のレビューだけ | [レビュー](./reviews.md) |
| `/mypage/security`、`/mypage/security/password`、`/mypage/security/two-factor` | アカウントの安全（サインインしている端末）、パスワードの変更、2 要素認証の設定 | 顧客 | [認証と認可](./authentication.md) |
| `/sign-in` | サインイン | どのロールのアカウントも。サインインしている人は、`from` のパスか `/` へ移ります | [認証と認可](./authentication.md) |
| `/register` | アカウントの登録 | だれでも | [認証と認可](./authentication.md) |
| `/forgot-password` | パスワードの再設定のメールの要求 | だれでも。スタッフと管理者のアカウントも、ここで要求します | [認証と認可](./authentication.md) |
| `/verify-email` | 確認メールのリンク先 | メールのリンクを持つ人 | [認証と認可](./authentication.md) |
| `/reset-password` | 再設定のメールのリンク先 | メールのリンクを持つ人。どのロールのアカウントも | [認証と認可](./authentication.md) |
| `/accept-staff-invitation` | スタッフの招待のリンク先 | メールのリンクを持つ人。アカウントのある人は、サインインして受けます | [スタッフ台帳](./staff.md) |
| `/share` | サロンが共有したファイル | 共有リンクを持つ人。サインインしていても、していなくても同じ | [添付ファイル](./attachments.md) |
| そのほか（`*`） | 存在しないアドレスの画面 | だれでも | |

- **スタッフと管理者のアカウントは、顧客の画面を使えません。** 予約は、サロンのスタッフなら、サロンの予約台帳で入れるからです
- **サインインのあとに戻る先（`/sign-in?from=…`）は、このアプリケーションのパスだけです。** アドレスは手で書かれ、人から渡されるので、ほかのサイトのアドレスには進まず、`/` にします
- **アカウントの登録が尋ねるのは、メールアドレスとパスワードだけです。** お客様の情報（氏名、電話番号）は、はじめての予約のときに、予約の画面が尋ねます。API が、プロフィールのある顧客の予約だけを受けるからです。プロフィールのないアカウントには、マイページ、好みの設定、自分のレビューの画面が、登録を案内します
- **メールのリンクのトークンは、読んだらアドレスから消します。** アドレスバーにも履歴にも残さないためです。読み込み直したページにはトークンがないので、受け取ったリンクから開き直すよう伝えます
- **リンクを開いただけでは、何も変えません。** トークンを使い切るリクエストは、ボタンを押したときに送ります。メールのリンクを先に開くソフトウェアが、リンクを使い切らないためです
- **招待を受けたあとは、管理のアプリケーションへのリンクを出し、そこで、あらためてサインインします。** セッションが、アプリケーションごとだからです
- **サロンを探す画面に出るのは、予約を受け付けているサロンだけです。** 顧客がサロンを探すのは、予約するためだからです。受け付けていないサロンも、アドレスを知っていれば詳細は開き、そう伝えます。メニューに出るのは提供中のサービスだけで、予約の画面への入口は、オンラインで予約できるサービスにだけ出ます
- **予約の一覧の「今日」は、ブラウザーのタイムゾーンでの今日です。** 顧客は、タイムゾーンの違うサロンにも予約するからです。予約の日時と料金は、そのサロンのタイムゾーンと通貨で出します
- **共有されたファイルは、ボタンを押したときに 1 回だけ読み込みます。** 表示、別のタブ、保存は、読み込んだファイルから行います。共有リンクが、読み込みを回数に数えるからです

## 管理

サロンで働く人と管理者が、サロンの台帳を扱います。どの画面にも、`owner`、`manager`、`staff`、`admin` のどれかのセッションが要ります。`admin` は、どのサロンにも属さず、どのサロンのアドレスも使えます。表の「使える人」は、次の言葉で書きます。

- **サロンの全員**: アドレスのサロンの `owner`、`manager`、`staff` と、`admin`
- **サロンの責任者**: アドレスのサロンの `owner`、`manager` と、`admin`
- **4 つのロール**: どのサロンの `owner`、`manager`、`staff` も、と `admin`。アドレスのサロンを問いません

| アドレス | 画面 | 使える人 | 要件 |
|---|---|---|---|
| `/` | 始まり。`admin` はサロンを選び、メンバーは自分のサロンの予約の一覧へ移ります | 4 つのロール | [サロン](./salons.md) |
| `/salons/new` | サロンを登録する | `admin` | [サロン](./salons.md) |
| `/users/:userId` | 利用者のログインアカウント（状態、ロックの解除、2 要素認証のリセット） | `admin` | [認証と認可](./authentication.md) |
| `/operations` | 運用（システムの状態、ポイントの失効、消去の依頼の実行、ファイルの掃除） | `admin` | [ポイント台帳](./points.md)、[顧客台帳](./customers.md)、[添付ファイル](./attachments.md) |
| `/salons/:salonId/bookings` | その日の予約の一覧 | サロンの全員 | [予約台帳](./bookings.md) |
| `/salons/:salonId/bookings/new` | 電話や店頭で受けた予約を入れる（お客様を探して選び、予約を書く） | サロンの全員 | [予約台帳](./bookings.md) |
| `/salons/:salonId/bookings/:bookingId` | 予約の内容、ステータスの操作、会計と施術記録への入口、削除 | サロンの全員。削除はサロンの責任者 | [予約台帳](./bookings.md) |
| `/salons/:salonId/bookings/:bookingId/edit` | 受付の記録（経路、予約金、要望、メモ）を変える | サロンの全員 | [予約台帳](./bookings.md) |
| `/salons/:salonId/bookings/:bookingId/reschedule` | 日時と担当を変える | サロンの全員 | [予約台帳](./bookings.md) |
| `/salons/:salonId/bookings/:bookingId/services/new` | 施術明細を追加する | サロンの全員 | [予約台帳](./bookings.md) |
| `/salons/:salonId/bookings/:bookingId/services/:lineId` | 施術明細の内容と、明細を外すこと | サロンの全員 | [予約台帳](./bookings.md) |
| `/salons/:salonId/bookings/:bookingId/checkout` | 予約の会計を入れる | サロンの全員 | [売上台帳](./sales.md) |
| `/salons/:salonId/bookings/:bookingId/treatment/new` | 予約の施術記録を書く | サロンの全員 | [施術記録](./treatments.md) |
| `/salons/:salonId/sales` | 売上台帳（会計日の範囲と支払い状態で絞る） | サロンの全員 | [売上台帳](./sales.md) |
| `/salons/:salonId/sales/:saleId` | 売上の内容、支払い、レシートとポイントへの入口、取り消し | サロンの全員。取り消しはサロンの責任者 | [売上台帳](./sales.md) |
| `/salons/:salonId/sales/:saleId/payments/new` | 支払いを記録する | サロンの全員 | [支払い](./payments.md) |
| `/salons/:salonId/sales/:saleId/payments/:paymentId/refund` | 支払いを返金する | サロンの責任者 | [支払い](./payments.md) |
| `/salons/:salonId/sales/:saleId/receipt` | レシートと、その印刷 | サロンの全員 | [売上台帳](./sales.md) |
| `/salons/:salonId/sales/:saleId/edit` | 売上を直す（会計の担当、会計日時、メモ） | サロンの全員 | [売上台帳](./sales.md) |
| `/salons/:salonId/customers` | 顧客台帳（探す、選んだお客様にまとめてタグを付けて外す、まとめて削除する、CSV に出力する） | 4 つのロール。まとめての削除と CSV の出力は `owner`、`manager`、`admin` | [顧客台帳](./customers.md) |
| `/salons/:salonId/customers/new` | お客様を登録する | 4 つのロール | [顧客台帳](./customers.md) |
| `/salons/:salonId/customers/import` | CSV ファイルのお客様をまとめて登録する | 4 つのロール | [顧客台帳](./customers.md) |
| `/salons/:salonId/customers/:customerId` | お客様の台帳（記録、来店とポイント、好み設定、このサロンでの利用、ご本人からの請求、台帳の管理） | 4 つのロール。「このサロンでの利用」はサロンの全員。削除、データの出力、消去の依頼、削除されたお客様の表示と台帳に戻すことは `owner`、`manager`、`admin`。ログインアカウントは `admin` | [顧客台帳](./customers.md) |
| `/salons/:salonId/customers/:customerId/edit` | 台帳を直す | 4 つのロール | [顧客台帳](./customers.md) |
| `/salons/:salonId/customers/:customerId/preferences` | 好み設定を直す | 4 つのロール | [顧客台帳](./customers.md) |
| `/salons/:salonId/customers/:customerId/history` | 台帳の変更履歴 | `owner`、`manager`、`admin` | [顧客台帳](./customers.md) |
| `/salons/:salonId/customers/:customerId/history/:version` | 台帳の版と、前の版から変えた項目 | `owner`、`manager`、`admin` | [顧客台帳](./customers.md) |
| `/salons/:salonId/customers/:customerId/merge` | 同じお客様の 2 つの記録を 1 つにまとめる | `owner`、`manager`、`admin` | [顧客台帳](./customers.md) |
| `/salons/:salonId/customers/:customerId/points` | ポイントの残高、期限が近いポイント、履歴 | 4 つのロール | [ポイント台帳](./points.md) |
| `/salons/:salonId/customers/:customerId/points/new` | ポイントを記録する（付与、利用、調整） | 4 つのロール。調整は `owner`、`manager`、`admin` | [ポイント台帳](./points.md) |
| `/salons/:salonId/customers/charts` | カルテを探す（キーワード、アレルギーの記録の有無） | 4 つのロール | [カルテ](./medical-charts.md) |
| `/salons/:salonId/customers/:customerId/chart` | カルテとアレルギー | 4 つのロール。アレルギーの削除は `owner`、`manager`、`admin` | [カルテ](./medical-charts.md) |
| `/salons/:salonId/customers/:customerId/chart/new` | カルテを作る | 4 つのロール | [カルテ](./medical-charts.md) |
| `/salons/:salonId/customers/:customerId/chart/edit` | カルテを直す | 4 つのロール | [カルテ](./medical-charts.md) |
| `/salons/:salonId/customers/:customerId/chart/allergies/new` | アレルギーを記録する | 4 つのロール | [カルテ](./medical-charts.md) |
| `/salons/:salonId/customers/:customerId/chart/allergies/:allergyId/edit` | アレルギーを直す | 4 つのロール | [カルテ](./medical-charts.md) |
| `/salons/:salonId/treatments` | 施術記録を探す（担当、お客様、書いた日） | サロンの全員 | [施術記録](./treatments.md) |
| `/salons/:salonId/treatments/statistics` | 施術の統計 | サロンの全員 | [施術記録](./treatments.md) |
| `/salons/:salonId/treatments/:treatmentId` | 施術記録の内容と施術写真、削除 | サロンの全員。削除はサロンの責任者 | [施術記録](./treatments.md) |
| `/salons/:salonId/treatments/:treatmentId/edit` | 施術記録を直す | サロンの全員 | [施術記録](./treatments.md) |
| `/salons/:salonId/treatments/:treatmentId/photos/new` | 施術写真を足す | サロンの全員 | [施術記録](./treatments.md) |
| `/salons/:salonId/staff` | スタッフ台帳 | アドレスのサロンの `owner` と、`admin` | [スタッフ台帳](./staff.md) |
| `/salons/:salonId/staff/new` | スタッフを登録する | スタッフ台帳と同じ | [スタッフ台帳](./staff.md) |
| `/salons/:salonId/staff/:staffId` | スタッフの内容と削除 | スタッフ台帳と同じ。自分のスタッフ情報は削除できません | [スタッフ台帳](./staff.md) |
| `/salons/:salonId/staff/:staffId/edit` | スタッフ情報を直す、無効にする | スタッフ台帳と同じ | [スタッフ台帳](./staff.md) |
| `/salons/:salonId/staff/:staffId/account` | スタッフのログインアカウント（招待、ロールの変更、紐づけの解除） | スタッフ台帳と同じ。自分のアカウントのロールの変更と紐づけの解除はできません | [スタッフ台帳](./staff.md) |
| `/salons/:salonId/shifts` | 1 週間のシフト | サロンの全員。`staff` には自分の行だけ | [スタッフ台帳](./staff.md) |
| `/salons/:salonId/shifts/:staffId` | スタッフの勤務スケジュール | サロンの全員。`staff` は自分のものだけ | [スタッフ台帳](./staff.md) |
| `/salons/:salonId/shifts/:staffId/edit` | 勤務スケジュールを直す | サロンの責任者 | [スタッフ台帳](./staff.md) |
| `/account/profile` | 自分のプロフィール（お客様に見せる紹介）を読み、直す | スタッフに紐づいた `owner`、`manager`、`staff`。`admin` には、プロフィールがないことを言います | [スタッフ台帳](./staff.md) |
| `/salons/:salonId/menu` | メニュー（カテゴリーとサービス） | 4 つのロール | [メニュー](./service-menu.md) |
| `/salons/:salonId/menu/services/new` | サービスを足す | サロンの責任者 | [メニュー](./service-menu.md) |
| `/salons/:salonId/menu/services/bulk` | サービスをまとめて変える | サロンの責任者 | [メニュー](./service-menu.md) |
| `/salons/:salonId/menu/services/:serviceId` | サービスの内容 | 4 つのロール | [メニュー](./service-menu.md) |
| `/salons/:salonId/menu/services/:serviceId/edit` | サービスを直す、削除する | サロンの責任者 | [メニュー](./service-menu.md) |
| `/salons/:salonId/menu/categories/new` | カテゴリーを足す | サロンの責任者 | [メニュー](./service-menu.md) |
| `/salons/:salonId/menu/categories/:categoryId/edit` | カテゴリーを直す、削除する | サロンの責任者 | [メニュー](./service-menu.md) |
| `/salons/:salonId/settings` | サロンの設定（情報、営業時間、営業日カレンダー）と、サロンの削除 | 4 つのロール。削除はアドレスのサロンの `owner` と、`admin` | [サロン](./salons.md) |
| `/salons/:salonId/settings/edit` | サロンの情報を直す | サロンの責任者 | [サロン](./salons.md) |
| `/salons/:salonId/settings/hours` | 営業時間と営業日カレンダーを直す | サロンの責任者 | [サロン](./salons.md) |
| `/salons/:salonId/settings/payment-methods` | 支払い方法の一覧 | サロンの全員 | [支払い](./payments.md) |
| `/salons/:salonId/settings/payment-methods/new` | 支払い方法を足す | サロンの責任者 | [支払い](./payments.md) |
| `/salons/:salonId/settings/payment-methods/:paymentMethodId` | 支払い方法の内容 | サロンの全員 | [支払い](./payments.md) |
| `/salons/:salonId/settings/payment-methods/:paymentMethodId/edit` | 支払い方法を直す、削除する | サロンの責任者 | [支払い](./payments.md) |
| `/salons/:salonId/products` | 商品台帳を探す | サロンの全員 | [商品](./products.md) |
| `/salons/:salonId/products/new` | 商品を足す | サロンの責任者 | [商品](./products.md) |
| `/salons/:salonId/products/:productId` | 商品の内容 | サロンの全員 | [商品](./products.md) |
| `/salons/:salonId/products/:productId/edit` | 商品を直す、削除する | サロンの責任者 | [商品](./products.md) |
| `/salons/:salonId/inventory` | 在庫の行（すべて、在庫僅少、期限切れ間近） | サロンの全員 | [在庫](./inventory.md) |
| `/salons/:salonId/inventory/new` | 在庫の行を足す | サロンの責任者 | [在庫](./inventory.md) |
| `/salons/:salonId/inventory/count` | 棚卸し | サロンの責任者 | [在庫](./inventory.md) |
| `/salons/:salonId/inventory/value` | 在庫評価額 | サロンの責任者 | [在庫](./inventory.md) |
| `/salons/:salonId/inventory/alerts` | 在庫のアラートと、確認済みにすること | サロンの全員 | [在庫のアラート](./inventory-alerts.md) |
| `/salons/:salonId/inventory/:inventoryId` | 在庫の行の内容 | サロンの全員 | [在庫](./inventory.md) |
| `/salons/:salonId/inventory/:inventoryId/edit` | 在庫の行を直す、削除する | サロンの責任者 | [在庫](./inventory.md) |
| `/salons/:salonId/inventory/:inventoryId/movements` | 在庫の移動の履歴 | サロンの全員 | [在庫](./inventory.md) |
| `/salons/:salonId/inventory/:inventoryId/movements/new` | 在庫の移動を記録する | サロンの全員。在庫の調整、廃棄、サロン間の移動はサロンの責任者 | [在庫](./inventory.md) |
| `/salons/:salonId/purchase-orders` | 発注を探す | サロンの全員 | [発注](./purchase-orders.md) |
| `/salons/:salonId/purchase-orders/new` | 発注を作る（提案の数量から始めることも） | サロンの全員 | [発注](./purchase-orders.md) |
| `/salons/:salonId/purchase-orders/suggestions` | 発注の提案（仕入先ごと） | サロンの全員 | [発注](./purchase-orders.md) |
| `/salons/:salonId/purchase-orders/:purchaseOrderId` | 発注の内容と、ステータスを進めること | サロンの全員。承認と取り消しはサロンの責任者 | [発注](./purchase-orders.md) |
| `/salons/:salonId/purchase-orders/:purchaseOrderId/edit` | 納品予定日とメモを直す | サロンの全員 | [発注](./purchase-orders.md) |
| `/salons/:salonId/purchase-orders/:purchaseOrderId/receive` | 入荷を記録する | サロンの全員 | [発注](./purchase-orders.md) |
| `/salons/:salonId/reviews` | レビューと評価のまとめ | 4 つのロール | [レビュー](./reviews.md) |
| `/salons/:salonId/reviews/reports` | レビューへの通報と、その却下 | `admin` | [レビュー](./reviews.md) |
| `/salons/:salonId/reviews/:reviewId` | レビューの内容、返信の取り下げ、運営への通報 | 4 つのロール。返信の取り下げはサロンの責任者、運営への通報はアドレスのサロンの `owner`、`manager`。通報の却下とレビューの削除は `admin` | [レビュー](./reviews.md) |
| `/salons/:salonId/reviews/:reviewId/response` | サロンからの返信を書く、直す | アドレスのサロンの `owner`、`manager` | [レビュー](./reviews.md) |
| `/salons/:salonId/files` | ファイルの一覧とアップロード | サロンの全員 | [添付ファイル](./attachments.md) |
| `/salons/:salonId/files/:attachmentId` | ファイルを開く、保存する、削除する。その共有リンクの一覧 | サロンの全員。削除はサロンの責任者とアップロードした本人。共有リンクはサロンの責任者 | [添付ファイル](./attachments.md) |
| `/salons/:salonId/files/:attachmentId/share-links/new` | 共有リンクを発行する | サロンの責任者 | [添付ファイル](./attachments.md) |
| `/salons/:salonId/files/:attachmentId/share-links/:shareLinkId` | 共有リンクと、その取り消し | サロンの責任者 | [添付ファイル](./attachments.md) |
| `/account/security`、`/account/security/password`、`/account/security/two-factor` | アカウントの安全（サインインしている端末）、パスワードの変更、2 要素認証の設定 | 4 つのロール | [認証と認可](./authentication.md) |
| そのほか（`*`） | 存在しないアドレスの画面 | 4 つのロール | |

- **顧客台帳とカルテは、どのサロンのアドレスで開いても同じです。** 顧客台帳が、プラットフォームで 1 つだからです（[顧客台帳](./customers.md)）。アドレスのサロンは、日時と「このサロンでの利用」の集計にだけ使います。ほかのサロンのメンバーには、集計の部分にだけ、見られないことを出します
- **メニュー、サロンの設定、レビューは、ほかのサロンのメンバーも見られます。** API が、だれにでも見せる情報だからです。変える操作は、送ったときに API が断ります
- **ロールが使えない操作は、ボタンとリンクを出さず、できる人を伝えます。** アドレスで開いても、API を呼ばずに同じことを言います。API が断る前に、だれに頼むかを知らせるためです
- **運用の 3 つの操作（ポイントの失効、消去の依頼の実行、ファイルの掃除）は、`admin` が、運用の画面で実行します。** システムには、決まった時刻に操作を動かす仕組みがないからです（掃除を定期的に呼ぶ仕組みは、システムの外に用意します。[リリースワークフローガイド](./release-workflow.md)）。どの操作も、そのとき期限の来たものをすべて扱い、同じものを 2 度は扱いません
- **状態が許さない操作は、リンクを出さず、アドレスで開くと、理由と戻る先を出します。** 動かせない予約、取り消した売上、返金できない支払い、会計の入った予約の会計が、これに当たります。API が断るとわかっている操作に、進ませないためです
- **台帳から削除されたお客様は、`owner`、`manager`、`admin` には、同じアドレスで、削除されたときの台帳と、台帳に戻す操作を出します。** `staff` には、いないお客様と同じです。変更履歴を読めるのが、その 3 つのロールだからです

## ダッシュボード

サロンを運営する人と管理者が、売上レポートを見ます。どの画面にも、`owner`、`manager`、`admin` のどれかのセッションが要ります。`staff` は使えません。レポートが、経営の情報だからです（[売上レポート](./sales-reports.md)）。

| アドレス | 画面 | 使える人 | 要件 |
|---|---|---|---|
| `/` | 始まり。`admin` はサロンを選び、`owner` と `manager` は自分のサロンの売上レポートへ移ります | `owner`、`manager`、`admin` | [サロン](./salons.md) |
| `/salons/:salonId/reports` | 売上レポート（期間の合計、支払い方法別、区分別、スタッフ別の上位 5 人、CSV の出力） | アドレスのサロンの `owner`、`manager` と、`admin` | [売上レポート](./sales-reports.md) |
| `/salons/:salonId/reports/trends` | 売上の推移（日、週、月の区切り） | 売上レポートと同じ | [売上レポート](./sales-reports.md) |
| `/salons/:salonId/reports/daily` | 1 日の売上 | 売上レポートと同じ | [売上レポート](./sales-reports.md) |
| `/salons/:salonId/reports/staff` | スタッフ別の売上 | 売上レポートと同じ | [売上レポート](./sales-reports.md) |
| `/salons/:salonId/reports/categories` | 区分別の売上 | 売上レポートと同じ | [売上レポート](./sales-reports.md) |
| `/account/security`、`/account/security/password`、`/account/security/two-factor` | アカウントの安全、パスワードの変更、2 要素認証の設定 | `owner`、`manager`、`admin` | [認証と認可](./authentication.md) |
| そのほか（`*`） | 存在しないアドレスの画面 | `owner`、`manager`、`admin` | |

- **期間を指定しないと、レポート、スタッフ別、区分別は、サロンの今月の 1 日から今日までを数えます。** 推移は今月までの 12 か月、1 日の売上はサロンの今日です。API が期間に既定値を持たず、「今月」と「今日」が、サロンのタイムゾーンで決まるからです。推移の最初の月は、その月の 1 日から数えます。どの月も、まるごと比べるためです
- **1 日の売上は、今日より後の日へ進みません。** その日の売上は、まだ入っていないからです

## すべての画面に共通の規則

- **サインインが要る画面は、セッションのない人に、そのアドレスのまま、サインインの画面を出します。** サインインすると、開こうとしていた画面が、そのまま出ます。管理とダッシュボードは、存在しないアドレスの画面まで、どの画面にもサインインが要り、サインインのアドレスを持ちません
- **アプリケーションのロールでないアカウントには、このアカウントでは使えないことと、サインアウトのボタンを出します。** アプリケーションは、使う人のロールで分かれているからです
- **セッションは、アプリケーションごとです。** ブラウザーが、セッションをアプリケーション（オリジン）ごとに持つからです。同じアプリケーションのタブは同じセッションで、1 つのタブでサインアウトすると、どのタブもサインアウトします。ほかのアプリケーションには、あらためてサインインします
- **サイトのデータを保存させないブラウザーでは、サインインできません。サインインの要らない画面は、使えます。** セッションを、ブラウザーに保存するからです
- **メールのリンクを開く画面は、ポータルにだけあります。** API がメールに書くアドレスが、1 つのアプリケーションのものだからです。スタッフと管理者も、パスワードの再設定と招待の受け入れは、ポータルで行います。管理とダッシュボードのサインインの画面は、ポータルの `/forgot-password` へ案内します
- **ヘッダーには、そのロールが使える画面へのリンクだけが出ます。** 使えない画面へ案内しないためです。ポータルのリンクは顧客に、管理の「スタッフ」は `owner` と `admin` に、「運用」は `admin` に、「プロフィール」はサロンのメンバーに出ます
- **管理とダッシュボードの `/` で、`admin` はサロンを選び、サロンのメンバーは、自分のサロンの画面へ移ります。** メンバーが属するサロンは、1 つだからです（[認証と認可](./authentication.md)）。サロンのロールを持ち、どのサロンにも属さないアカウント（紐づけを解除された、スタッフ情報を削除された）には、そのことだけを出します。管理の顧客台帳とカルテの画面、予約を入れる画面と、お客様を探して選ぶところも、このアカウントには、お客様やカルテの代わりに、同じことだけを出します。台帳とカルテは、どのサロンのメンバーも読めるので、読めないのは、どのサロンにも属さないときだけだからです
- **サロンのアドレスの画面は、そのサロンの記録だけを出します。** ほかのサロンの予約、売上、施術記録、在庫の行、発注、レビュー、ファイルの ID は、`admin` にも、見つからない記録です。アドレスのサロンの記録ではないからです
- **メンバーが、ほかのサロンのアドレスで、そのサロンの記録を開くと、見られないことと、自分のサロンへの入口を出します。** 予約、売上、支払い方法、商品、在庫、発注、シフト、施術記録、施術の統計、ファイル、スタッフ台帳、売上レポートの画面です。どのサロンにも属さなくなったアカウントにも、同じことを出します
- **サロンの画面の日付と時刻は、ブラウザーのタイムゾーンによらず、サロンのタイムゾーンで出し、入れます。金額は、サロンの通貨です。** 予約も売上も、サロンでの日と時刻のものだからです。その日の予約と売上台帳はサロンの今日で、シフトはサロンの今週で、施術の統計と売上レポートはサロンの今月で開きます。どのサロンのものでもない画面（アカウントの安全、ログインアカウント、運用）は、端末のタイムゾーンで出します。アカウントは、どのサロンのものでもないからです
- **ページの言語の決まりは、[i18n](./i18n.md) にあります。**

## 持たないもの

- **複数のサービスをまとめた予約、オプションの選択、予約の一覧の並び順と状態での絞り込み（ポータル）。** サロンが、予約台帳で明細を足します
- **サロンが明細を足した予約の、顧客による日時の変更。** 画面は、サロンに問い合わせるよう伝えます
- **顧客によるメールアドレスの変更。** サロンが、顧客台帳で直します
- **サロンごとの好みの設定と、曜日ごとの希望の時間帯。** API にありません
- **画像のアップロード（ポータル）。** 写真と参考の画像は URL で伝え、画面はリンクとして出して、読み込みません
- **サロンのスタッフの写真（ポータル）。**
- **スタッフと管理者のための、ポータルのアカウントの安全の画面。** それぞれのアプリケーションの `/account/security` を使います
- **予約のない会計（店頭の物販、飛び込みの来店）を入れる画面。** API は受け付けますが、会計の入口は予約の内容だけです
- **売上の明細と金額を直す画面。** 直せるのは、会計の担当、会計日時、メモです。誤りは、`owner` か `manager` が、全額を返金して売上を取り消し、予約から会計を入れ直します
- **施術明細を変える画面。** 担当や時刻を変えるときは、新しい明細を足してから、もとの明細を外します
- **予約を入れる画面での、お客様の登録。** 登録は顧客台帳の画面で行い、登録したお客様の台帳から、そのお客様を選んだ予約の画面に戻ります
- **お客様の画面での、ポイントの失効と、消去の依頼の実行。** `admin` が、運用の画面（`/operations`）で実行します
- **売上台帳の、お客様の名前。**
- **利用者を探す画面。** API が利用者を探さないので、ログインアカウントの画面へは、お客様の台帳とスタッフのログインアカウントの画面から移ります

## 関連

- 画面が使う操作の権限と応答: コントラクトと、表の「要件」の文書
- 画面の作り方、API の呼び方、そのテスト: スキル `frontend-ui`、`frontend-api`、`frontend-testing`
- ページの言語と、値の書き方: [i18n](./i18n.md)
