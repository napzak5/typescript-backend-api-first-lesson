import "@typespec/http";
import "@typespec/rest";
import "@typespec/openapi3";
import "../models/customer.tsp";
import "../models/_shared/common.tsp";
import "../models/_shared/common-api-patterns.tsp";

using TypeSpec.Http;
using TypeSpec.Rest;
using TypeSpec.OpenAPI;
using BeautySalon.Models;

namespace BeautySalon.Operations {
  @route("/api/v1/customers")
  @tag("Customers")
  namespace CustomerOperations {
    interface CustomerCrud {
      @doc("絞り込み条件とページネーションを指定して顧客を一覧取得します。登録日時(createdAt)の新しい順(同時刻はIDの降順)に並び、削除された顧客は含みません。cursor が削除された顧客を指すときは、その顧客の位置から続けます。registeredFrom と registeredTo は、登録日時を、レスポンスと同じミリ秒までの値で比べます。レスポンスの createdAt を指定すると、その顧客も一致します。registeredTo が registeredFrom より前の場合は400を返します。admin と、どのサロンの owner・manager・staff も実行できます(顧客台帳はプラットフォームで1つで、サロンごとに分かれていません)。レスポンスはスタッフ専用の項目を含むので、顧客のアカウントには、自分の顧客についても403を返します。")
      @summary("List customers")
      @get
      list(...CustomerSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<CustomerResponse>;
          }
        | ProblemResponse<400>
        | CommonErrors;

      @doc("顧客を新規登録します。実行できるのは、顧客の一覧(list)と同じ利用者です。birthDate が今日より後の場合と、referredBy に存在しない顧客か削除された顧客を指定した場合は400を、メールアドレスが削除されていない顧客と重複する場合と、紹介コードがほかの顧客(削除された顧客を含む)と重複する場合は409を返します。")
      @summary("Create a customer")
      @post
      create(@body request: CustomerCreateRequest):
        | {
            @statusCode statusCode: 201;
            @header("Location") location: string;
            @body response: ApiResponse<CustomerResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("IDを指定して顧客を1件取得します。実行できるのは、顧客の一覧(list)と同じ利用者です。顧客が存在しない、または削除されている場合は404を返します。")
      @summary("Get a customer")
      @get
      get(@path id: CustomerId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("顧客を更新します。実行できるのは、顧客の一覧(list)と同じ利用者です。birthDate が今日より後の場合と、referredBy にこの顧客自身、存在しない顧客、削除された顧客を指定した場合は400を、顧客が存在しない、または削除されている場合は404を、メールアドレスが削除されていないほかの顧客と重複する場合と、紹介コードがほかの顧客(削除された顧客を含む)と重複する場合は409を返します。")
      @summary("Update a customer")
      @patch
      update(@path id: CustomerId, @body request: CustomerUpdateRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("顧客を削除します。削除した顧客は、復元(restore)するまで、存在しない顧客と同じ答えになります。変更履歴と版、復元、削除の依頼の確認と取り消しだけは、削除した顧客も扱います。削除した顧客のメールアドレスは、別の顧客が使えるようになり、その顧客をプロフィールにしていたアカウントは、プロフィールのないアカウントに戻ります。admin と、どのサロンの owner・manager も実行できます(staff と顧客のアカウントは403)。顧客が存在しない、またはすでに削除されている場合は404を、顧客に終わっていない予約(ステータスが draft・pending・confirmed・in_progress の予約。どのサロンの予約でも)がある場合は409を返します。先に、予約を完了、キャンセル、または削除します。")
      @summary("Delete a customer")
      @delete
      delete(@path id: CustomerId):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;

      @doc("複数の顧客IDをまとめて取得し、一覧画面の遅延読み込みや外部連携に利用します。顧客は、リクエストの ids と同じ順に並びます。実行できるのは、顧客の一覧(list)と同じ利用者です。同じIDを2回指定した場合は400を、指定した顧客のいずれかが存在しない、または削除されている場合は404を返します。404の detail は、ids の順で最初に見つからなかった顧客を伝えます。links.list は、顧客の一覧を指します。")
      @summary("Batch get customers")
      @post
      @route("/batch/get")
      batchGet(@body request: CustomerBatchGetRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerResponse[]>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | RequestBodyErrors
        | CommonErrors;

      @doc("複数の顧客を一括登録します。1件でも登録できない場合は、どの顧客も登録しません。各項目の規則と、実行できる利用者は、1件の登録(create)と同じです。referredBy に指定できるのは、すでにいる、削除されていない顧客です(同じリクエストで登録する顧客は指定できません)。そうでない referredBy は、すべての項目のものを400で返します。メールアドレスまたは紹介コードが、すでにいる顧客か、リクエストの中のほかの顧客と重複する場合は409を返します。顧客をリクエストの順に1人ずつ登録するので、リクエストの中の重複は、あとの項目で断ります。409の detail は、断った値を伝えます。複数の顧客を登録するので、Location ヘッダーは返さず、links.list が顧客の一覧を指します。")
      @summary("Bulk create customers")
      @post
      @route("/bulk")
      bulkCreate(@body request: CustomerBulkCreateRequest):
        | {
            @statusCode statusCode: 201;
            @body response: ApiResponse<CustomerBulkCreateResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("複数の顧客を、それぞれの更新内容で一括更新します。1件でも更新できない場合は、どの顧客も更新しません。各項目の規則と、実行できる利用者は、1件の更新(update)と同じです。同じ顧客を2回指定した場合は400を、指定した顧客のいずれかが存在しない、または削除されている場合は404を、referredBy に存在しない顧客か削除された顧客を指定した場合は400を、メールアドレスまたは紹介コードが重複する場合は409を返します。404の detail は、リクエストの順で最初に見つからなかった顧客を、409の detail は、断った値を伝えます。顧客をリクエストの順に1人ずつ更新するので、2人のメールアドレスを入れ替える更新は409です。入れ替えるときは、一方を別のアドレスにする更新を、先に送ります。links.list は、顧客の一覧を指します。")
      @summary("Bulk update customers")
      @patch
      @route("/bulk")
      bulkUpdate(@body request: CustomerBulkUpdateRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerBulkUpdateResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("複数の顧客を一括で削除します。1人でも削除できない場合は、どの顧客も削除しません。顧客ごとに、1件の削除(delete)と同じことを行い、実行できる利用者も同じです。同じIDを2回指定した場合は400を、指定した顧客のいずれかが存在しない、または削除されている場合は404を、いずれかの顧客に終わっていない予約(draft・pending・confirmed・in_progress。どのサロンの予約でも)がある場合は409を返します。404と409の detail は、リクエストの順で最初の、見つからなかった顧客と、終わっていない予約のある顧客の ID を伝えます。links.list は、顧客の一覧を指します。")
      @summary("Bulk delete customers")
      @delete
      @route("/bulk")
      bulkDelete(@body request: CustomerBulkDeleteRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerBulkDeleteResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("一覧(list)と同じ絞り込み条件に一致する顧客を、1人を1行にした CSV ファイルとして返します。条件の意味と行の順は一覧と同じで、ページには分けません(limit と cursor は指定できません)。削除された顧客は出しません。台帳の全件を持ち出せるので、実行できるのは、顧客の削除(delete)と同じ利用者です。1行目は列名で、列は顧客のレスポンス(CustomerResponse)のプロパティを、その順に並べます。値は顧客のレスポンスと同じで、null は空のセル、真偽値は true / false、数値はそのまま、tags と preferences は JSON の文字列です。カンマ、ダブルクォート、CR、LF を含む値はダブルクォートで囲み、中のダブルクォートは2つにします。=、+、-、@、タブ、CR で始まる文字列の値には、表計算ソフトが式として実行しないように、先頭に ' を付けます(+ で始まる電話番号にも付きます)。ファイルを読み込んで台帳と照らし合わせるときは、この ' を取ります。文字コードは BOM 付きの UTF-8(表計算ソフトが UTF-8 として読むため)、改行は CRLF です(RFC 4180)。ファイルは保存せず、応答の本文として返します。送る前にすべて作るので、失敗したときは、途中までのファイルではなく、エラーを返します。そのために、1つのファイルは10,000人までです。すべての行は、同じ時点の台帳の値です。registeredTo が registeredFrom より前の場合は400を、一致する顧客が10,000人を超える場合は409を返します。409の detail は、一致した人数を伝えるので、条件を絞って、もう一度出力します。")
      @summary("Export customers as CSV")
      @get
      @route("/export")
      export(...CustomerExportRequest):
        | {
            @statusCode statusCode: 200;
            @header contentType: "text/csv";

            @doc("attachment; filename=customers-<出力した日(UTC)、YYYY-MM-DD>.csv")
            @header
            contentDisposition: string;

            @body file: string;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | CommonErrors;

      @doc("顧客の変更履歴(顧客台帳への書き込みごとの版)を、新しい版から順に一覧取得し、変更者、日時、前の版から変わった項目を返します。削除を確かめて復元できるように、削除した顧客の履歴も取得できます。データを消去した顧客の履歴は、消去(erase)の版だけです。ページと件数は、同じ時点の値です。実行できるのは、顧客の削除(delete)と同じ利用者です。cursor がその顧客の版を指していない場合は400を、顧客が存在しない場合は404を返します。")
      @summary("Get the history of a customer")
      @get
      @route("/{id}/history")
      getHistory(@path id: CustomerId, ...CustomerVersionSearchRequest):
        | {
            @statusCode statusCode: 200;

            @body
            response: CursorPaginationResponse<CustomerHistoryEntryResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("顧客の 1 つの版を取得し、その時点の顧客台帳の項目の値を返します。削除した顧客の版も取得できます。実行できるのは、顧客の削除(delete)と同じ利用者です。顧客か、その番号の版が存在しない場合は404を返します。links.self はこの版を、links.history はその顧客の変更履歴を指します。")
      @summary("Get a version of a customer")
      @get
      @route("/{id}/versions/{version}")
      getVersion(
        @path id: CustomerId,

        @doc("取得するバージョン番号")
        @path
        @minValue(1)
        version: int32,
      ):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerVersionResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("削除した顧客を台帳に戻し、戻した顧客を返します。好み設定、カルテ、アレルギーも、また読めるようになります。アカウントとの紐づけは戻しません(userId は null)。そのアカウントが、削除のあとに新しいプロフィールを作っていることがあるからです。本人がプロフィールを作ると、メールアドレスで、この顧客を引き継ぎます。実行できるのは、顧客の削除(delete)と同じ利用者です。顧客が存在しない場合は404を返します。削除されていない顧客、顧客の統合(merge)で削除した顧客(持っていたものは、メインに移っています)、データを消去した顧客(データは消えています)を指定した場合と、削除のあとに同じメールアドレスの顧客が登録されている場合(そのアカウントが新しいプロフィールを作っていれば、そのプロフィールが同じメールアドレスを持ちます)は409を返します。どちらかのメールアドレスを変えてから、復元します。紹介コードは、削除した顧客とも重ならない値なので、復元でぶつかることはありません。")
      @summary("Restore a deleted customer")
      @post
      @route("/{id}/restore")
      restore(@path id: CustomerId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;

      @doc("顧客の、salonId のサロンでの、期間の予約と売上を集計します(来店の頻度、利用金額、よく受けるサービスと担当スタッフ、キャンセルの割合)。予約は予約日(bookingDate)で、売上は売上日(saleDate)で期間に入れます。どちらもサロンのタイムゾーンの日付で、期間は両端を含みます。支払いが済んでいない売上も数え、返金は、返金した決済取引の売上の売上日の側で数えます。集計はリクエストのたびに予約台帳と売上台帳から行い、記録しません。予約と売上は、同じ時点の台帳から数えます。顧客がサロンで使った金額を見せるので、そのサロンの売上台帳を扱える利用者が実行できます。admin と、salonId のサロンの owner・manager・staff です(顧客のアカウントは403)。ほかのサロンを指定したサロンのメンバーには、そのサロンが存在するかにかかわらず403を返します。endDate が startDate より前の場合、期間が366日を超える場合、salonId のサロンが存在しない、または削除されている場合は400を、顧客が存在しない、または削除されている場合は404を返します。links.self は、このリクエストを指します。")
      @summary("Get customer statistics")
      @get
      @route("/{id}/statistics")
      getStatistics(@path id: CustomerId, ...CustomerStatisticsGetRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerStatisticsResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("顧客の好み設定(指名を希望するスタッフ、避けたいスタッフ、希望する時間帯、スタイルの好み、接客の好み、特別なリクエスト)を取得します。好み設定は、顧客がいればあるものです。何も設定していない顧客には、404ではなく、空の好み設定(一覧は空配列、ほかはnull)を返します。実行できるのは、顧客の一覧(list)と同じ利用者です。顧客のアカウントには、自分の顧客の ID を指定しても403を返します。顧客が存在しない、または削除されている場合は404を返します。links.self は好み設定を、links.customer はその顧客を指します。")
      @summary("Get customer preferences")
      @get
      @route("/{id}/preferences")
      getPreferences(@path id: CustomerId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerPreferencesResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("顧客の好み設定を更新します。何も設定していない顧客では、書かなかった項目は空(一覧は空配列、ほかはnull)のままです。実行できるのは、顧客の一覧(list)と同じ利用者です。preferredStaffId や avoidStaffIds に、存在しないスタッフか、削除されたスタッフ(サロンが削除されたスタッフを含む)を指定した場合と、指名を希望するスタッフが、更新したあとの避けたいスタッフに含まれる場合は400を返します。片方だけを書いた更新は、保存されているもう片方と照らします。顧客が存在しない、または削除されている場合は404を返します。links は、好み設定の取得(getPreferences)と同じです。")
      @summary("Update customer preferences")
      @patch
      @route("/{id}/preferences")
      updatePreferences(
        @path id: CustomerId,
        @body request: CustomerPreferencesUpdateRequest,
      ):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerPreferencesResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | RequestBodyErrors
        | CommonErrors;

      @doc("重複して登録された2人の顧客を1人にまとめ、統合後の、残す顧客(メイン)を返します。統合は、統合する顧客(サブ)を削除するので、実行できるのは、顧客の削除(delete)と同じ利用者です。断るときは、何も変えません。台帳の項目は、両方が同じ値ならその値、片方だけが値を持つならその値、両方が違う値なら conflictResolution で決めます。null にできない項目(氏名、メールアドレス、会員ランク、連絡の可否など)は、2人とも値を持つので、違えば conflictResolution で決まります。preferences(好みのサービスの種類とメモ)は、1つの値として比べます。メインは、サブのメールアドレスも受け継げます(サブは削除されるので、重なりません)。どちらかの顧客を指す紹介元は、統合すると自分自身を紹介元にすることになるので、値がないものとして扱い、サブを紹介元にしていた、削除されていないほかの顧客は、メインを紹介元にします。紹介コードは、削除した顧客とも重ならない値なので、1人だけが持ちます。メインがサブの紹介コードを受け継ぐときは、サブの紹介コードを外し、受け継がないときは、サブが持ったまま削除され、そのコードは、ほかの顧客に使えないままです。サブの予約・売上・施術記録・レビューはメインのものになり、来店・キャンセル・無断キャンセルの回数と来店日は、2人とも予約から数え直します(サブは、回数が0、来店日が null になります)。サブだけがアカウントのプロフィールなら、そのアカウントをメインに紐づけます。サブのポイント残高は、移行(transferred)の取引で、使われずに残っているポイントを、同じ有効期限でメインに移します。好み設定は、サブだけにあれば移し、両方にあれば、conflictResolution で選んだほうの値をまとめて残します。カルテは、サブだけにあれば移し、両方にあれば、conflictResolution によらず、何も落とさずに合わせます(施術歴と製品の一覧は、メインのもののあとに、メインにないサブのものを続け、既往歴とメモは、値が違えば、メインの値、空行、サブの値の順につなぐ)。アレルギーは、サブにだけあるアレルゲンを移し、両方にあるアレルゲン(allergenName が完全に同じもの)は、重篤度の重いほう(mild < moderate < severe < life_threatening の順に重い)の記録を、同じ重篤度ならメインの記録を残します。統合で、スタッフへの警告が軽くなることはありません。サブの「参考になった」の評価はメインのものにし、統合でメイン自身のレビューへの評価になるものと、メインも評価していたレビューへのサブの評価は消して、そのレビューの helpfulCount を数え直します。2人と、紹介元がメインに変わった顧客に、版(merge)を記録します。同じ顧客を2回指定した場合と、存在しない顧客か削除された顧客を指定した場合は400を返します(顧客をパスではなく本文で指定するので、404ではありません)。2人が別々のアカウントのプロフィールである場合、どちらかの顧客に進行中のデータの削除の依頼がある場合(依頼の対象のデータが、別の顧客に移ってしまうからです。detail は、その顧客の ID を伝えます。依頼を取り消してから、統合します)、2人のポイント残高の合計が 2,147,483,647 を超える場合、2人のカルテを合わせると施術歴か製品の一覧が、リクエストで書ける件数(50件)を超える場合(どちらかのカルテを短くしてから、統合します)は409を返します。links.self は統合後のメインを、links.list は顧客の一覧を指します。")
      @summary("Merge customer records")
      @post
      @route("/merge")
      merge(@body request: CustomerMergeRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("顧客について保有しているデータ(台帳、紐づいたアカウント、好み設定、カルテ、アレルギー、予約、売上、ポイント取引、書いたレビュー、参考になったと評価したレビュー、施術記録、台帳の版)を、1つの JSON ファイルとして返します。個人情報保護法の、保有個人データの開示の請求(第33条)に、電磁的記録の提供で応えるためのものです。本人の確認と、請求に応じるかの判断は、サロンが行います。1人の顧客について持っているすべてのデータを持ち出せるので、実行できるのは、顧客の削除(delete)と同じ利用者です(顧客本人のアカウントは403)。すべての値は、同じ時点のものです。ファイルは保存せず、応答の本文として、人が読めるように2文字で字下げして返します。顧客が存在しない、または削除されている場合は404を返します。顧客の統合(merge)で削除した顧客のデータは、メインに移っているので、メインを出力します。")
      @summary("Export the data of a customer")
      @get
      @route("/{id}/export")
      exportData(@path id: CustomerId):
        | {
            @statusCode statusCode: 200;
            @header contentType: "application/json";

            @doc("attachment; filename=customer-<顧客の ID>.json")
            @header
            contentDisposition: string;

            @body file: CustomerDataExportResponse;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("顧客のデータの削除の依頼(個人情報保護法の利用停止等の請求)を受け付けて記録し、受け付けた依頼を返します。依頼したのが本人かどうかは、サロンが確かめます。実行できるのは、顧客の削除(delete)と同じ利用者です(顧客本人のアカウントは403)。消去は、受け付けた時刻の14日後(scheduledAt)から実行でき(executeDeletionRequests)、それまでは取り消せます。依頼を受け付けても、消去を実行するまで、顧客のデータは何も変わらず、顧客はいつもどおり扱えます。顧客が存在しない、または削除されている場合は404を返します(削除した顧客の依頼は、復元してから受け付けます)。その顧客に進行中の依頼がある場合は409を返し、detail で進行中の依頼の ID を伝えます。取り消した依頼と、実行した依頼は、新しい依頼を妨げません。links.self は依頼の確認(getDeletionRequest)を、links.customer は顧客を指します。")
      @summary("Request the deletion of the data of a customer")
      @post
      @route("/{id}/deletion-request")
      requestDeletion(
        @path id: CustomerId,
        @body request: CustomerDeletionRequestCreateRequest,
      ):
        | {
            @statusCode statusCode: 202;
            @body response: ApiResponse<CustomerDeletionRequestResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("顧客のデータの削除の依頼のうち、最新のものを、状態(進行中、取り消し、完了)によらず返します。サロンが、消去が終わったことを確かめて本人に通知できるように、削除した顧客と、データを消去した顧客の依頼も返します。実行できるのは、顧客の削除(delete)と同じ利用者です。顧客が存在しない場合と、依頼がない場合は404を返します。links は、依頼の受け付け(requestDeletion)と同じです。")
      @summary("Get the deletion request of a customer")
      @get
      @route("/{id}/deletion-request")
      getDeletionRequest(@path id: CustomerId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerDeletionRequestResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("顧客の進行中のデータの削除の依頼を取り消し、取り消した依頼を返します。消去を実行する前なら、予定日時を過ぎていても取り消せます。削除した顧客の依頼も取り消せます。実行できるのは、顧客の削除(delete)と同じ利用者です。顧客が存在しない場合と、進行中の依頼がない場合(依頼がない、取り消した、実行した)は404を返します。links は、依頼の受け付け(requestDeletion)と同じです。")
      @summary("Cancel the deletion request of a customer")
      @delete
      @route("/{id}/deletion-request")
      cancelDeletionRequest(@path id: CustomerId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerDeletionRequestResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("予定日時(scheduledAt)を過ぎた進行中のデータの削除の依頼を、予定日時の順にすべて実行し、実行した依頼を、その順に返します(なければ空の一覧)。消去は、どのサロンから見える顧客のデータも変え、プラットフォーム全体についてまとめて行うので、ポイントの失効と同じく、admin だけが実行できます(サロンのメンバーと顧客のアカウントは403)。依頼ごとに、顧客の氏名・連絡先・住所などの個人を特定できる項目を消して、顧客を削除した状態にし、顧客のアカウントを削除済みにしてセッションを消し(前に削除した顧客のアカウントが、そのあと新しいプロフィールを作っていた場合は、アカウントを残します)、好み設定・カルテ・アレルギー・書いたレビュー・参考になったの評価・施術記録の記述と写真・予約の要望とメモを消し、ポイントの残高を失効させ、それまでの版を消して消去(erase)の版を記録します。売上と予約は、帳簿書類の保存義務(7年)のために残します。削除した顧客もデータを持っているので、依頼のあとに削除した顧客の依頼も実行します。同時に取り消された依頼は、実行しません。途中の依頼で失敗して500を返した場合も、それまでの依頼の消去は残り、もう一度実行すると、残りを実行します。決まった時刻に実行する仕組みはなく、管理者が実行します。links は null です。")
      @summary("Execute the deletion requests that are due")
      @post
      @route("/deletion-requests/execute")
      executeDeletionRequests():
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerDeletionRequestResponse[]>;
          }
        | CommonErrors;
    }

    @route("/me")
    interface CustomerProfile {
      @doc("ログインしている顧客のプロフィール(顧客台帳の中の、自分の顧客)を取得します。どの顧客かは、アカウントだけで決まります。実行できるのは、ロール customer のアカウントだけです。admin とサロンのメンバーは、顧客を台帳で扱うので、403を返します。スタッフ用の項目は、レスポンスに含みません。プロフィールをまだ作っていない場合と、顧客が台帳から削除された場合は404を返します。")
      @summary("Get the signed-in customer's profile")
      @get
      get():
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerProfileResponse>;
          }
        | ProblemResponse<404>
        | CommonErrors;

      @doc("ログインしている顧客のプロフィールを作成します。実行できるのは、プロフィールの取得(get)と同じ利用者です。メールアドレスは、アカウントのものを使います。台帳に、同じメールアドレスの、削除されていない顧客がいて、どのアカウントのプロフィールでもない場合は、新しい顧客を登録せず、その顧客をプロフィールにします(引き継ぎ)。顧客の ID、来店歴、ポイント、スタッフの記録は、そのまま残ります。リクエストで値を書いた項目は台帳の値を置き換え、null にした項目は台帳の値を残します(台帳の値を消すには、作成のあとで更新します)。姓名、電話番号、3つの連絡の可否は、null にできないので、必ず置き換わります。isActive と customerStatus がどの値の顧客も引き継ぎます。新しい顧客は、スタッフが何も指定せずに登録したときと同じで、membershipTier が regular、customerStatus が active、isActive が true、タグは空、ほかのスタッフ用の項目は null です。すでにプロフィールがある場合、アカウントのメールアドレスを確認していない場合(引き継ぎの根拠は、そのメールアドレスの持ち主であることです。登録の流れでは、確認が済むまでログインできないので、通常の利用で、この409になることはありません)、同じメールアドレスの顧客がほかのアカウントのプロフィールである場合は409を返します。")
      @summary("Create the signed-in customer's profile")
      @post
      create(@body request: CustomerProfileCreateRequest):
        | {
            @statusCode statusCode: 201;
            @header("Location") location: string;
            @body response: ApiResponse<CustomerProfileResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("ログインしている顧客のプロフィールを更新します。実行できるのは、プロフィールの取得(get)と同じ利用者です。birthDate が今日より後の場合は400を、プロフィールをまだ作っていない場合と、顧客が台帳から削除された場合は404を返します。")
      @summary("Update the signed-in customer's profile")
      @patch
      update(@body request: CustomerProfileUpdateRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerProfileResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | RequestBodyErrors
        | CommonErrors;

      @doc("ログインしている顧客の好み設定を取得します。台帳の好み設定の取得(CustomerCrud の getPreferences)と同じものを返し、何も設定していない場合は、空の好み設定(一覧は空配列、ほかはnull)です。実行できるのは、プロフィールの取得(get)と同じ利用者です。プロフィールをまだ作っていない場合と、顧客が台帳から削除された場合は404を返します。links.self は好み設定を、links.customer はプロフィールを指します。")
      @summary("Get the signed-in customer's preferences")
      @get
      @route("/preferences")
      getPreferences():
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerPreferencesResponse>;
          }
        | ProblemResponse<404>
        | CommonErrors;

      @doc("ログインしている顧客の好み設定を更新します。項目の規則と400は、台帳の好み設定の更新(CustomerCrud の updatePreferences)と同じです。実行できるのは、プロフィールの取得(get)と同じ利用者です。プロフィールをまだ作っていない場合と、顧客が台帳から削除された場合は404を返します。links は、好み設定の取得(getPreferences)と同じです。")
      @summary("Update the signed-in customer's preferences")
      @patch
      @route("/preferences")
      updatePreferences(@body request: CustomerPreferencesUpdateRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerPreferencesResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | RequestBodyErrors
        | CommonErrors;
    }
  }
}
