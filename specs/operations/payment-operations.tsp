import "@typespec/http";
import "@typespec/rest";
import "@typespec/openapi3";
import "../models/payment.tsp";
import "../models/_shared/common.tsp";
import "../models/_shared/common-api-patterns.tsp";

using TypeSpec.Http;
using TypeSpec.Rest;
using TypeSpec.OpenAPI;
using BeautySalon.Models;

namespace BeautySalon.Operations {
  @route("/api/v1/sales")
  @tag("Sales")
  namespace SaleOperations {
    interface SaleCrud {
      @doc("絞り込み条件とページネーションを指定して、売上を一覧取得します。会計日時(saleTime)の新しい順(同時刻はIDの降順)に返します。台帳は取り消しも記録として持つので、取り消した売上も含みます。それぞれの売上は、1件の取得(get)と同じ内容です。ページと件数は、同じ時点の値です。実行できるのは、管理者と、サロンのメンバー(owner・manager・staff)です(顧客のアカウントは403)。管理者はすべてのサロンの売上を、サロンのメンバーは自分のサロンの売上を取得できます。サロンのメンバーが salonId にほかのサロンを指定した場合は403を返します。salonId・customerId・bookingId が指すものがなくても400にはせず、一致する売上のない一覧を返します。cursor は、利用者が取得できる売上であれば、絞り込みに一致しない売上を指していてもよく、その売上の位置よりあとを返します。endDate が startDate より前の場合は400を返します。")
      @summary("List sales")
      @get
      list(...SaleSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<SaleResponse>;
          }
        | ProblemResponse<400>
        | CommonErrors;

      @doc("1回の会計を、売上として登録します。予約の会計は、bookingId を指定します。売上番号・売上日・小計・値引額・消費税額・合計金額はシステムが決め、支払い状態(paymentStatus)は pending、決済取引(payments)は空で登録します。実行できるのは、管理者と、salonId のサロンのメンバーです(顧客のアカウントは403)。salonId のサロンがない場合、customerId・staffId・bookingId・明細の staffId・明細の itemId が指すものがない場合、小計か合計金額が 2,147,483,647 を超える場合は400を返します。スタッフ・予約・サービス・商品は salonId のサロンのものでなければ、予約は customerId の顧客のものでなければ、ないものと同じです。サロンがない場合は、そのサロンのものかを確かめられないので、salonId と customerId だけを確かめます。サロンのタイムゾーンが読めず、売上日を決められない場合と、bookingId の予約に取り消していない売上がすでにある場合は409を返します。links.self は登録した売上を、links.list は売上の一覧を指します。")
      @summary("Create a sale")
      @post
      create(@body request: SaleCreateRequest):
        | {
            @statusCode statusCode: 201;
            @header("Location") location: string;
            @body response: ApiResponse<SaleResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("IDを指定して売上を1件取得します。明細と決済取引を含み、売上・明細・決済取引は、同じ時点の値です(支払い状態と決済取引が食い違うことはありません)。取り消した売上も取得できます。実行できるのは、管理者と、売上のサロンのメンバーです(顧客のアカウントは403)。links.self は売上を、links.list は売上の一覧を指します。")
      @summary("Get a sale")
      @get
      get(@path id: SaleId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<SaleResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("売上を更新します。details を指定した場合は、明細の全体を置き換え、小計・値引額・消費税額・合計金額を新しい明細から計算し直します。指定しなければ、明細も金額も変わりません。saleTime を指定した場合は、売上日を、サロンのいまのタイムゾーンで決め直します。売上はほかのサロンに移らないので、サロンは変えられません。値が変わらない更新も、updatedAt を書き換えます。実行できるのは、売上の取得(get)と同じ利用者です。取り消した売上は、取り消しの記録なので変えられず、409を返します。支払い状態が pending でない売上に details を指定した場合も409を返します(支払いが始まった売上の金額は、返金と取り消しで扱います)。明細でない項目は、支払い状態にかかわらず変えられます。指すものがあるかを確かめるのは、リクエストに書いた ID だけで、値がいまと同じでも確かめます(担当スタッフが削除された売上も、備考や会計日時は直せます。削除されたスタッフをもう一度書くと400なので、変えない項目は書きません。明細を置き換えるときは、新しい明細のスタッフ、サービス、商品をすべて確かめるので、削除されたサービスを指す明細を残すには、その明細の itemId を null にします)。書かなかった項目はいまの値のまま、更新後の売上が登録と同じ規則に合うことを確かめます。customerId・staffId・bookingId・明細の staffId・明細の itemId が指すものがない場合、更新後の売上の予約が、売上のサロンの、更新後の売上の顧客の予約でない場合、更新後の売上が顧客を持たずにポイントを持つ場合、小計か合計金額が 2,147,483,647 を超える場合は400を返します。saleTime を指定したときに、サロンのタイムゾーンが読めず、売上日を決められない場合と、bookingId の予約にほかの取り消していない売上がある場合は409を返します。links は、取得(get)と同じです。")
      @summary("Update a sale")
      @patch
      update(@path id: SaleId, @body request: SaleUpdateRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<SaleResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("売上を取り消します。isVoid を true にし、取り消した日時(voidedAt)と理由(voidReason)を記録します。明細・金額・支払い状態・予約の参照は変えません。取り消した売上は台帳に残り、取得と一覧で読めます。取り消した売上の予約は、もう一度会計できます。売上をサロンの売上から外し、予約をもう一度会計できるようにする操作なので、実行できるのは、管理者と、売上のサロンの owner・manager です(staff と顧客のアカウントは403)。取り消した売上は、もう一度取り消せず、409を返します(最初の取り消しの日時と理由は変わりません)。返金していない支払いのある売上(status が completed か partial_refund の決済取引がある売上)も409を返します。売上の paymentStatus ではなく、決済取引で確かめます。links は、取得(get)と同じです。")
      @summary("Void a sale")
      @route("/{id}/void")
      @post
      voidSale(@path id: SaleId, @body request: SaleVoidRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<SaleResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("売上に対して受け取った1回の支払いを、status が completed の決済取引として記録します。管理者と、売上のサロンのメンバーが実行できます。決済代行会社とは接続していないので、支払いを受け取ったあとに呼び出します。支払いは分けて記録でき、amount は未払い残額(totalAmount から、これまでに受け取った金額を引いた額。返金しても増えない)以下で指定します。取消済みの売上、返金のある売上、未払い残額のない売上(支払いが済んだ売上と、合計金額が 0 の売上)は409を返します。paymentMethodId に売上のサロンの有効な支払い方法ではないIDを指定した場合、amount が未払い残額を超える場合、amount が支払い方法の minimumAmount 未満または maximumAmount 超の場合、区分が credit_card でも debit_card でもない支払い方法に cardLastFour または cardBrand を指定した場合は400を返します。売上の paymentStatus は、受け取った金額の合計が totalAmount に達すると completed に、達しなければ processing になります。links.sale が、支払いを受けた売上を指します。")
      @summary("Record a payment for a sale")
      @route("/{id}/process")
      @post
      process(@path id: SaleId, @body request: SaleProcessRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<PaymentResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("支払いを受け取った売上のレシートを、明細と決済取引を含めて作成します。レシートは保存せず、呼び出すたびに、その時点の売上から作ります(再発行も、同じ呼び出しです)。実行できるのは、売上の取得(get)と同じ利用者です。取り消した売上と、受け取った金額が合計金額(totalAmount)に達していない売上は409を返します。受け取った金額は、status が completed・partial_refund・refunded の決済取引の amount の合計で、売上の paymentStatus ではなく、決済取引で確かめます。返金は差し引かないので、全額を受け取ったあとに返金した売上も、レシートを作成できます(返金の金額と日時は、sale.payments にあります)。totalAmount が0の売上は、支払いがなくてもレシートを作成できます。links.self はレシートを、links.sale は売上を指します。")
      @summary("Get the receipt of a sale")
      @route("/{id}/receipt")
      @get
      getReceipt(@path id: SaleId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<SaleReceiptResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;

      @doc("売上を登録する前に、予約の施術明細と、加えるサービスから、請求金額を試算します。何も記録しません。読み取りと同じく、進行中の書き込みを待たず、確定している値で計算します。予約の施術明細は、予約のときに写した金額で、加えるサービスは、いまのメニューの金額で数えます。消費税は、サロンのいまの税率で、税込みでない明細の割引後の金額の合計に対して1回だけ計算します(1円未満は切り捨て)。予約のステータス、サービスが有効かどうか(isActive)、予約がすでに会計されているかは確かめません。売上の登録は、試算の結果と比べません。実行できるのは、管理者と、salonId のサロンのメンバーです(顧客のアカウントは403)。salonId のサロンがない場合、bookingId が salonId のサロンの予約でない場合、services に salonId のサロンの削除されていないサービスでない ID がある場合、予約の施術明細と services を合わせて1件もない場合、小計か合計金額が 2,147,483,647 を超える場合は400を返します。サロンがない場合は、そのサロンのものかを確かめられないので、salonId だけを確かめます。試算には自分の URL がないので、links.self はこのオペレーションを、links.list は売上の一覧を指します。")
      @summary("Calculate the amount of a sale")
      @route("/calculate")
      @post
      calculate(@body request: SaleCalculateRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<SaleCalculateResponse>;
          }
        | ProblemResponse<400>
        | RequestBodyErrors
        | CommonErrors;
    }
  }

  @route("/api/v1/salons/{salonId}/payment-methods")
  @tag("Payment Methods")
  namespace PaymentMethodOperations {
    interface PaymentMethodCrud {
      @doc("サロンの支払い方法を、絞り込み条件とページネーションを指定して一覧取得します。表示順(sortOrder)の昇順、同じ表示順ならIDの昇順に返します。使っていない支払い方法(isActive が false)も含みます。実行できるのは admin と、パスのサロンの owner / manager / staff です。それ以外のユーザー(ほかのサロンのメンバー、顧客)には403を返します。cursorの支払い方法が、前のページを取得したあとに削除されていた場合は400を返すので、最初のページから読み直します。")
      @summary("List payment methods")
      @get
      list(@path salonId: SalonId, ...PaymentMethodSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<PaymentMethodResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("サロンに支払い方法を登録します。実行できるのは admin と、パスのサロンの owner / manager です(staff には403を返します)。カード端末が2台あるサロンや、決済代行会社を2社使うサロンのために、区分(method)、表示名、表示順が同じ支払い方法を、いくつでも登録できます。minimumAmount が maximumAmount を超える場合は400を返します。")
      @summary("Create payment method")
      @post
      create(
        @path salonId: SalonId,
        @body request: PaymentMethodCreateRequest,
      ):
        | {
            @statusCode statusCode: 201;
            @header("Location") location: string;
            @body response: ApiResponse<PaymentMethodResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | RequestBodyErrors
        | CommonErrors;

      @doc("サロンの支払い方法を1件取得します。実行できるのは、支払い方法の一覧と同じ利用者です。使っていない支払い方法(isActive が false)も取得できます。")
      @summary("Get payment method")
      @get
      get(@path salonId: SalonId, @path id: PaymentMethodId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<PaymentMethodResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("支払い方法を更新します。実行できるのは、支払い方法の登録と同じ利用者です。使っていない支払い方法も、決済取引が指している支払い方法も更新できます。区分(method)は変更できません。決済取引は支払い方法を指して記録するので、区分を変えると、すでに受け取った支払いの区分も変わってしまうためです。更新後の minimumAmount が maximumAmount を超える場合は400を返します(片方だけを指定した場合は、もう片方の現在の値と比べます。片方を null にすれば、もう片方はどの値でもかまいません)。値が変わらない更新でも、updatedAt は更新した時刻になります。")
      @summary("Update payment method")
      @patch
      update(
        @path salonId: SalonId,
        @path id: PaymentMethodId,
        @body request: PaymentMethodUpdateRequest,
      ):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<PaymentMethodResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | RequestBodyErrors
        | CommonErrors;

      @doc("支払い方法を削除します。実行できるのは、支払い方法の登録と同じ利用者です。使っていない支払い方法も削除できます。決済取引が指している支払い方法は削除できず、409を返します。決済取引は、どの手段で支払ったかの記録なので、その状態は問いません。支払いに使った支払い方法をやめるときは、削除せずに isActive を false にします。")
      @summary("Delete payment method")
      @delete
      delete(@path salonId: SalonId, @path id: PaymentMethodId):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;
    }
  }

  @route("/api/v1/payments")
  @tag("Payments")
  namespace PaymentOperations {
    interface PaymentCrud {
      @doc("決済取引を返金します。決済代行会社とは接続していないので、お金を返したあとに呼び出します。決済取引は、売上の支払いの記録で作ったもので、その ID は売上の payments にあります。お金を返す操作なので、売上の取り消しと同じく、実行できるのは admin と、決済取引の売上のサロンの owner / manager です(staff と顧客には403を返します)。返金できるのは status が completed の決済取引だけで、それ以外(返金済みを含む)は409を返します。1つの決済取引に対する返金は1回だけで、一部を返金した決済取引の残りは返金できません。取り消した売上の決済取引も、使うのをやめた支払い方法で受け取った決済取引も返金できます(お金を返す操作は、断りません。取り消しは、返金していない支払いがある売上を断るので、API で記録した売上では、取り消した売上の決済取引が completed であることは起きません)。refundAmount が amount を超える場合は400を返します。返金後の決済取引の status は全額返金なら refunded、部分返金なら partial_refund になり、amount と processedAt は変わりません。売上の paymentStatus は、受け取った全額を返金していれば refunded に、そうでなければ partial_refund になります。決済取引を1件取得するオペレーションはないため、links.sale が、その売上を指します。")
      @summary("Refund a payment")
      @route("/{id}/refund")
      @post
      refund(@path id: PaymentId, @body request: PaymentRefundRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<PaymentResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;
    }
  }

  @route("/api/v1/sales-reports")
  @tag("Sales Reports")
  namespace SalesReportOperations {
    interface SalesReportCrud {
      @doc("サロンの、取り消していない売上のうち、売上日が期間内のものを集計します。売上は売った記録なので、支払いが済んでいない売上も数えます。返金は、返金した日ではなく、返金した決済取引の売上の売上日の側で数えます(11月の売上を12月に返金すると、11月のレポートの返金に入ります)。売上のない期間は、すべての値が0で、内訳の配列が空のレポートを返します。管理者と、salonId のサロンのオーナー・マネージャーが実行できます(スタッフと顧客は403)。endDate が startDate より前の場合と、期間が366日を超える場合は400を返します。")
      @summary("Get a sales report")
      @get
      get(...SalesReportGetRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<SalesReportResponse>;
          }
        | ProblemResponse<400>
        | CommonErrors;

      @doc("サロンの、売上日が date の、取り消していない売上を集計します。startDate と endDate がどちらも date の期間のレポート(get)と同じ売上を数えます。売上のない日は、すべての値が0です。実行できるのは、期間のレポート(get)と同じ利用者です。")
      @summary("Get daily sales")
      @route("/daily")
      @get
      getDaily(...DailySalesGetRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<DailySalesResponse>;
          }
        | ProblemResponse<400>
        | CommonErrors;

      @doc("期間内の売上の明細を、担当スタッフ別に集計します。数える売上は、期間のレポート(get)と同じです。担当した明細の合計金額の多い順(同じならスタッフ ID の順)に、明細を担当したスタッフだけを、ページには分けずにすべて返します。実行できるのは、期間のレポート(get)と同じ利用者です。endDate が startDate より前の場合と、期間が366日を超える場合は400を返します。")
      @summary("Get sales by staff")
      @route("/by-staff")
      @get
      getByStaff(...SalesReportGetRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<SalesByStaffResponse[]>;
          }
        | ProblemResponse<400>
        | CommonErrors;

      @doc("期間内の売上のサービスの明細を、サービスのカテゴリーの区分別に集計します。数える売上は、期間のレポート(get)と同じで、同じ期間のレポートの salesByCategory と同じ値を返します。金額の多い順(同じなら区分の名前の順)に、明細のある区分だけを返します。実行できるのは、期間のレポート(get)と同じ利用者です。endDate が startDate より前の場合と、期間が366日を超える場合は400を返します。")
      @summary("Get sales by service category")
      @route("/by-category")
      @get
      getByCategory(...SalesReportGetRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<SalesByCategoryResponse[]>;
          }
        | ProblemResponse<400>
        | CommonErrors;

      @doc("期間内の売上の推移を、日・週(月曜日始まり)・月のいずれかの単位で区切って集計します。数える売上は、期間のレポート(get)と同じです。実行できるのは、期間のレポート(get)と同じ利用者です。endDate が startDate より前の場合と、期間が366日を超える場合は400を返します。")
      @summary("Get sales trends")
      @route("/trends")
      @get
      getTrends(...SalesTrendsGetRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<SalesTrendsResponse>;
          }
        | ProblemResponse<400>
        | CommonErrors;

      @doc("期間の売上を、1日を1行にした CSV ファイルとして返します。会計ソフトや表計算ソフトに取り込むためのファイルです。売上のない日も0で載せ、日付の順に並べます。列は date、sales、tax、discounts、transactions、refunds、net で、数え方は期間のレポートと同じです(列ごとの合計は、同じ期間のレポートの totalSales、totalTax、totalDiscounts、transactionCount、totalRefunds、netSales に一致し、1日の行は、getDaily の値に、その日の売上の消費税額(tax)と値引額(discounts)の合計を加えたものです)。合計の行はありません(表計算ソフトで合計すると二重になり、取り込むときに日付でない行が混じるためです)。文字コードは UTF-8(BOM なし)、改行は CRLF で(RFC 4180。最後の行も CRLF で終わります)、1行目は列名です。列名は英語で、値は日付と整数だけなので、引用符で囲む値はなく、ファイルは ASCII の文字だけです(Shift_JIS で開く表計算ソフトでも文字化けしません)。ファイルは保存せず、応答の本文として返します(本文がファイルそのもので、data・meta・links の包みはありません)。実行できるのは、期間のレポート(get)と同じ利用者です。endDate が startDate より前の場合と、期間が366日を超える場合は400を返します。")
      @summary("Export a sales report as CSV")
      @route("/export")
      @get
      export(...SalesReportGetRequest):
        | {
            @statusCode statusCode: 200;
            @header contentType: "text/csv";

            @doc("attachment; filename=sales-report-<startDate>-<endDate>.csv")
            @header
            contentDisposition: string;

            @body file: string;
          }
        | ProblemResponse<400>
        | CommonErrors;
    }
  }

  @route("/api/v1/points")
  @tag("Points")
  namespace PointOperations {
    interface PointCrud {
      @doc("顧客の現在のポイント残高を取得します。顧客の loyaltyPoints と同じ値で、最新のポイント取引の残高と等しく、取引のない顧客は0です。管理者と、どのサロンの owner・manager・staff も実行できます(顧客のアカウントは403)。customerId の顧客が存在しない、または削除されている場合は404を返します。links.balance と links.transactions は、その顧客の残高と履歴を指します。")
      @summary("Get the point balance of a customer")
      @route("/customer/{customerId}/balance")
      @get
      getBalance(@path customerId: CustomerId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<PointBalanceResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("顧客のポイント取引の履歴を、発生日時(createdAt)の新しい順(同時刻はIDの降順)に一覧取得します。startDate と endDate は、発生日時を、レスポンスと同じミリ秒までの値で比べます。レスポンスの createdAt を指定すると、その取引も一致します。ページと件数は、同じ時点の値です。管理者と、どのサロンの owner・manager・staff も実行できます(顧客のアカウントは403)。customerId の顧客が存在しない、または削除されている場合は404を、endDate が startDate より前の場合は400を返します。")
      @summary("List the point transactions of a customer")
      @route("/customer/{customerId}/transactions")
      @get
      listTransactions(
        @path customerId: CustomerId,
        ...PointTransactionSearchRequest,
      ):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<PointTransactionResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("顧客にポイントを付与し、種別 earned のポイント取引を登録して、顧客の残高(loyaltyPoints)を更新します。管理者と、どのサロンの owner・manager・staff も実行できます(顧客のアカウントは403)。customerId の顧客が存在しない、または削除されている場合と、referenceId にその顧客のものではない記録や、サロンのメンバーが自分のサロンのものではない記録を指定した場合は400を返します。参照した売上を取り消している、または予約のステータスが draft・cancelled・no_show の場合、その記録にすでに付与している場合、付与の後の残高が 2,147,483,647 を超える場合は409を返します。ポイント取引を1件取得するオペレーションはないため、links.balance と links.transactions が、その顧客の残高と履歴を指します。")
      @summary("Earn points")
      @route("/earn")
      @post
      earn(@body request: PointEarnRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<PointTransactionResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("顧客のポイントを利用し、種別 used のポイント取引を登録して、顧客の残高(loyaltyPoints)を更新します。管理者と、どのサロンの owner・manager・staff も実行できます(顧客のアカウントは403)。customerId の顧客が存在しない、または削除されている場合と、referenceId にその顧客のものではない記録や、サロンのメンバーが自分のサロンのものではない記録を指定した場合は400を返します。残高が不足する場合、参照した売上を取り消している、または予約のステータスが draft・cancelled・no_show の場合、その記録ですでに利用している場合は409を返します。links は、付与と同じです。")
      @summary("Use points")
      @route("/use")
      @post
      use(@body request: PointUseRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<PointTransactionResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("顧客のポイントを手動で増減し、種別 adjusted のポイント取引を登録して、顧客の残高(loyaltyPoints)を更新します。誤った付与や利用は、調整で打ち消します。管理者と、どのサロンの owner・manager も実行できます。付与や利用と違い、会計や来店の記録によらずにポイントを動かすので、サロンの staff には403を返します(顧客のアカウントも403)。customerId の顧客が存在しない、または削除されている場合、points が0の場合、referenceId にその顧客のものではない記録や、サロンのメンバーが自分のサロンのものではない記録を指定した場合は400を、調整後の残高が負になる場合と 2,147,483,647 を超える場合は409を返します。links は、付与と同じです。")
      @summary("Adjust points")
      @route("/adjust")
      @post
      adjust(@body request: PointAdjustRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<PointTransactionResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("顧客の、有効期限が今日(UTC)から days 日後まで(その日を含む)の獲得ポイント(顧客の統合で、有効期限ごと移したものを含む)のうち、使われずに残っているポイントを集計します。失効させるまでは使えるので、有効期限を過ぎて、まだ失効させていないポイントも含みます。管理者と、どのサロンの owner・manager・staff も実行できます(顧客のアカウントは403)。customerId の顧客が存在しない、または削除されている場合は404を返します。links.self はこのリクエストを、links.balance と links.transactions はその顧客の残高と履歴を指します。")
      @summary("Get the expiring points of a customer")
      @route("/customer/{customerId}/expiring")
      @get
      getExpiring(
        @path customerId: CustomerId,

        @doc("集計する期間の日数")
        @query
        @minValue(1)
        @maxValue(365)
        days?: int32 = 30,
      ):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<PointExpiringResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("有効期限が processBefore より前の獲得ポイント(顧客の統合で、有効期限ごと移したものを含む)のうち、使われずに残っているポイントを失効させます。失効させるポイントのある顧客ごとに、種別 expired のポイント取引を1件登録し、同時に顧客の残高を減らします。この取引の description・referenceType・referenceId は null です。失効させるポイントのない顧客には何も登録せず、processedCount にも数えません。どのサロンで貯めたポイントも、すべての顧客についてまとめて減らすので、管理者だけが実行できます(サロンのメンバーと顧客のアカウントは403)。processBefore が昨日(UTC)より後の日付の場合と、customerId に存在しない、または削除された顧客を指定した場合は400を返します。失効させたポイントは残っていないものとして数えるので、同じ processBefore で何度実行しても、2回目からは何も登録しません。customerId が null の場合は、顧客を1人ずつ処理します。途中で失敗して500を返した場合も、それまでに処理した顧客の失効は残り、もう一度実行すると、残りの顧客を処理します。links は null です。")
      @summary("Expire points")
      @route("/expire")
      @post
      expire(@body request: PointExpireRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<PointExpireResponse>;
          }
        | ProblemResponse<400>
        | RequestBodyErrors
        | CommonErrors;
    }
  }
}
