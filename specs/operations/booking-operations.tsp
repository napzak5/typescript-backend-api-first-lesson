import "@typespec/http";
import "@typespec/rest";
import "@typespec/openapi3";
import "../models/booking.tsp";
import "../models/_shared/common.tsp";
import "../models/_shared/common-api-patterns.tsp";

using TypeSpec.Http;
using TypeSpec.Rest;
using TypeSpec.OpenAPI;
using BeautySalon.Models;

namespace BeautySalon.Operations {
  @route("/api/v1/bookings")
  @tag("Bookings")
  namespace BookingOperations {
    interface BookingCrud {
      @doc("サロン・顧客・スタッフ・ステータス・来店日の条件で、予約を施術明細とともに一覧取得します。開始日時(startTime)の早い順、同じ開始日時はIDの昇順に返します。実行できるのは admin と、サロンの owner / manager / staff です。レスポンスはサロン内のメモ(internalNotes)を含むので、顧客のアカウントには、自分の予約についても403を返します(顧客は /api/v1/customers/me/bookings を使います)。サロンのメンバーには自分のサロンの予約だけを返し、salonId にほかのサロンを指定した場合は403を返します。customerId や staffId に、存在しないIDや、ほかのサロンのスタッフのIDを指定しても、エラーにはせず、一致する予約がないだけです。cursor は、利用者に見える予約のIDであれば、絞り込みに一致しない予約でもよく、その予約の次から返します。")
      @summary("List bookings")
      @get
      list(...BookingSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<BookingResponse>;
          }
        | ProblemResponse<400>
        | CommonErrors;

      @doc("新しい予約を、施術明細とともに予約台帳に入れます。実行できるのは admin と、本文の salonId のサロンの owner / manager / staff です(サロンのメンバーがほかのサロンを指定した場合は403)。作成した予約のステータスは pending で、予約番号、日時、所要時間、金額は、システムが決めます。施術明細の時間と金額は、作成の時点のサービスの写しです。確かめるのは、指すものがあることと、スタッフの占有だけです。営業時間、勤務スケジュール、サロン・スタッフ・サービス・顧客の有効・無効や受付の設定は確かめず、過去の日時の予約も作成できます(電話や店頭で受けた予約や、来店のあとの記録を、サロンの判断で入れられます)。salonId・customerId・staffId・serviceId が存在しない(削除済みを含む)場合や、スタッフ・サービスが salonId のサロンのものではない場合は400を返し、見つからなかったものをすべて挙げます。サロンが見つからない場合は、属するサロンがないスタッフとサービスは確かめず、サロンと顧客だけを挙げます。小計(subtotal)か請求金額(totalAmount)が 2,147,483,647 を超える場合も400を返します。施術明細を担当するスタッフが、同時に受けられる数(maxConcurrentBookings)を超えてほかの予約と重なる場合は409を返します。重なりは、スタッフの準備時間と片付け時間(bufferTimeBefore・bufferTimeAfter)を加えて確かめ、cancelled と no_show の予約は数えません。サロンのタイムゾーン(timezone)が名前として読めない場合も、来店日を決められないので409を返します。links.self は作成した予約を、links.list は予約の一覧(/api/v1/bookings)を指します。")
      @summary("Create booking")
      @post
      create(@body request: BookingCreateRequest):
        | {
            @statusCode statusCode: 201;
            @header("Location") location: string;
            @body response: ApiResponse<BookingResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("予約を1件、施術明細とともに取得します。実行できるのは、予約の一覧と同じ利用者で、サロンのメンバーが取得できるのは、自分のサロンの予約です。links.self は予約を、links.list は予約の一覧を指します。")
      @summary("Get booking")
      @get
      get(@path id: BookingId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<BookingResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("サロンが予約に書き留める項目(内金、顧客の要望、サロン内のメモ、受付経路)を更新します。実行できるのは、予約の取得と同じ利用者です。どのステータスの予約も更新できます(来店のあとでメモを書き足せます)。日時と担当スタッフは reschedule で、ステータスは confirm・cancel・start・complete・no-show で、施術明細は明細の追加と削除で変更します。サロン、顧客、予約番号、金額は変更できません。links は、取得と同じです。")
      @summary("Update booking")
      @patch
      update(@path id: BookingId, @body request: BookingUpdateRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<BookingResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | RequestBodyErrors
        | CommonErrors;

      @doc("予約台帳にあるべきでない予約(誤って入れた予約、重複した予約)を、施術明細とともに取り除きます。削除した予約は、読めなくなります。行われない予約は、削除ではなく、キャンセルします。実行できるのは admin と、予約のサロンの owner / manager です。削除は、予約の記録を消し、顧客の来店回数を変えるので、サロンの staff には403を返します。どのステータスの予約も削除できます。completed・cancelled・no_show の予約を削除した場合は、顧客の来店回数・キャンセル回数・無断キャンセル回数と初回・最終来店日を、顧客の予約から数え直します。削除した予約が占有していたスタッフの時間は、空きます。売上(取り消した売上を含む)、施術記録、レビューのどれかが参照している予約は削除できず、409を返します。売上と施術記録は行われた来店の記録で、レビューは顧客の声なので、予約と一緒に消さないためです。409の detail は、参照しているもの(売上、施術記録、レビュー)をすべて挙げます。")
      @summary("Delete booking")
      @delete
      delete(@path id: BookingId):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;

      @doc("draft または pending の予約を確定(confirmed)します。実行できるのは、予約の取得と同じ利用者です。予約は作成の時点からスタッフの時間を占有しているので、確定で変わるのはステータスだけです。それ以外のステータスの予約には409を返します。links は、取得と同じです。")
      @summary("Confirm booking")
      @route("/{id}/confirm")
      @post
      confirm(@path id: BookingId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<BookingResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;

      @doc("draft・pending・confirmed の予約をキャンセル(cancelled)し、理由を記録します。実行できるのは、予約の取得と同じ利用者です。開始日時の前でも後でもキャンセルできます(来店しないと連絡があった予約は、開始日時を過ぎていてもキャンセルです)。キャンセル日時(cancelledAt)とキャンセルした利用者(cancelledBy)はシステムが記録します。キャンセル料(cancellationFee)は、料金を決める規則が未定義のため、常に0です。キャンセルした予約は、スタッフの時間を占有しません。顧客のキャンセル回数(cancellationCount)を、顧客の予約から数え直します。施術を始めた予約(in_progress)を含め、それ以外のステータスの予約には409を返します。links は、取得と同じです。")
      @summary("Cancel booking")
      @route("/{id}/cancel")
      @post
      cancel(@path id: BookingId, @body request: BookingCancelRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<BookingResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("confirmed の予約の施術を開始(in_progress)し、実際の施術開始日時(actualStartTime)に操作の日時を記録します。実行できるのは、予約の取得と同じ利用者です。予約の開始日時より前でも開始できます(早く来店した顧客)。開始の記録は任意で、開始を記録せずに confirmed の予約を完了にできます。それ以外のステータスの予約には409を返します。links は、取得と同じです。")
      @summary("Start booking")
      @route("/{id}/start")
      @post
      start(@path id: BookingId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<BookingResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;

      @doc("confirmed または in_progress の予約の施術完了(completed)を登録します。実行できるのは、予約の取得と同じ利用者です。完了日時(completedAt)に操作の日時を記録し、まだ完了していない施術明細をすべて完了にします(施術明細を1件ずつ完了にするオペレーションはありません)。actualStartTime・actualEndTime は、null でない値を記録し、null の場合は記録済みの値を残します。actualEndTime に操作の日時は入らず、指定しなければ null のままです。顧客の来店回数(visitCount)と初回・最終来店日を、顧客の予約から数え直します。リクエストの終了日時が開始日時より後でない場合は400を返します。それ以外のステータスの予約と、リクエストの終了日時が記録済みの開始日時より後でない場合は409を返します(リクエストだけでは分からない誤りで、両方の日時を指定すれば直せます)。links は、取得と同じです。")
      @summary("Complete booking")
      @route("/{id}/complete")
      @post
      complete(@path id: BookingId, @body request: BookingCompleteRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<BookingResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("pending または confirmed の予約に、顧客が連絡なしに来店しなかったこと(no_show)を記録します。実行できるのは、予約の取得と同じ利用者です。記録できるのは、予約の開始日時(startTime)からです。まだ始まっていない予約に、来なかった顧客はいないので、それより前は409を返します(来ないと分かった予約はキャンセルします)。開始日時の何分後から記録するかは決めておらず、サロンが判断します。無断キャンセルを記録した予約は、スタッフの時間を占有しません。顧客の無断キャンセル回数(noShowCount)を、顧客の予約から数え直します。施術を始めた予約(in_progress)を含め、それ以外のステータスの予約には409を返します。links は、取得と同じです。")
      @summary("Record no-show")
      @route("/{id}/no-show")
      @post
      noShow(@path id: BookingId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<BookingResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;

      @doc("draft・pending・confirmed の予約の開始日時と担当スタッフを変更します。実行できるのは、予約の取得と同じ利用者です。予約の終了日時と、すべての施術明細の日時を、同じ時間だけ前か後ろにずらします。明細の順序、間隔、施術時間は変わりません。変更前の担当スタッフが担当していた施術明細は、新しい担当スタッフに付け替えます。ほかのスタッフが担当する明細と、担当を決めていない明細の担当は変わりません(明細ごとに担当を変えるには、新しい明細を追加して、古い明細を削除します)。所要時間・金額・ステータスは変わりません。来店日(bookingDate)は、新しい開始日時をサロンのタイムゾーンで表した日付にします。作成と同じく、営業時間、勤務スケジュール、過去の日時かどうかは確かめません。いまと同じ日時と担当スタッフへの変更も200で、updatedAt だけが変わります。施術を始めた予約と閉じた予約(in_progress・completed・cancelled・no_show)には409を返します。staffId が予約のサロンのスタッフではない(削除済みを含む)場合は400を返します。削除されたスタッフがいまの担当スタッフである場合も同じで、ほかのスタッフに替えます。施術明細を担当したままのスタッフは、削除されていても確かめません。変更後の施術明細を担当するスタッフが、同時に受けられる数(maxConcurrentBookings)を超えてほかの予約と重なる場合と、サロンのタイムゾーンが名前として読めない場合は409を返します。重なりは作成と同じ規則で確かめ、この予約自身の変更前の施術明細は数えません。links は、取得と同じです。")
      @summary("Reschedule booking")
      @route("/{id}/reschedule")
      @post
      reschedule(@path id: BookingId, @body request: BookingRescheduleRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<BookingResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;
    }
  }

  @route("/api/v1/bookings/{bookingId}/services")
  @tag("Bookings")
  namespace BookingServiceOperations {
    interface BookingServiceCrud {
      @doc("終わっていない予約(ステータスが draft・pending・confirmed・in_progress の予約)に施術明細を追加し、予約の日時と金額を、すべての明細から算出し直します。実行できるのは、予約の取得と同じ利用者です。施術の途中(in_progress)でも追加できます。明細の時間と金額、料金が消費税を含むかどうかは、追加の時点のサービスの写しです。明細は、いまの最後の明細の次に並びます。予約の作成と同じく、営業時間、勤務スケジュール、過去の日時かどうかは確かめません。completed・cancelled・no_show の予約、すでに20件の明細がある予約、追加後の明細が最も早い明細の開始から24時間以内に収まらない場合は409を返します(本文だけでは分からない誤りなので、予約の作成と違い、400ではありません)。serviceId や staffId が予約のサロンのものではない(削除済みを含む)場合は400を返し、両方が見つからなければ両方を挙げます。明細のスタッフが同時に受けられる数(maxConcurrentBookings)を超えてほかの予約と重なる場合、サロンのタイムゾーンが名前として読めない場合、算出し直した金額が 2,147,483,647 を超える場合は409を返します。重なりは予約の作成と同じ規則で、追加する明細のスタッフについて確かめ、この予約自身のほかの明細は数えません。links.self は明細を、links.booking は予約を指します。どちらも、リクエストのパスに書いたとおりのパスです。")
      @summary("Add booking service")
      @post
      create(
        @path bookingId: BookingId,
        @body request: BookingServiceCreateRequest,
      ):
        | {
            @statusCode statusCode: 201;
            @header("Location") location: string;
            @body response: ApiResponse<BookingServiceResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("予約の施術明細を1件取得します。実行できるのは、予約の取得と同じ利用者です。どのステータスの予約の明細も取得できます。その予約のものではない明細には404を返します。links は、明細の追加と同じです。明細の一覧はなく、予約の取得が、すべての明細を返します。")
      @summary("Get booking service")
      @get
      get(@path bookingId: BookingId, @path id: BookingServiceId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<BookingServiceResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("終わっていない予約(ステータスが draft・pending・confirmed・in_progress の予約)から施術明細を削除し、予約の日時と金額を、残る明細から算出し直します。実行できるのは、予約の取得と同じ利用者です。予約の削除と違い、予約の記録も顧客の来店回数も変えないので、サロンの staff も実行できます。削除した明細が占有していたスタッフの時間は、空きます。残る明細の sortOrder は変わりません。明細を更新するオペレーションはなく、明細の担当スタッフや開始日時を変えるには、新しい明細を追加してから古い明細を削除します。その予約のものではない明細には404を返します。completed・cancelled・no_show の予約、予約に残る最後の明細(明細のない予約は作れません。行われない予約はキャンセルします)、サロンのタイムゾーンが名前として読めない場合、算出し直した金額が 2,147,483,647 を超える場合は409を返します(残る明細の消費税は、削除の時点のサロンの税率で算出し直すので、税率が上がったあとは、明細を削除しても金額が上限を超えることがあります)。")
      @summary("Remove booking service")
      @delete
      delete(@path bookingId: BookingId, @path id: BookingServiceId):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;
    }
  }

  @route("/api/v1/salons/{salonId}/available-slots")
  @tag("Bookings")
  namespace AvailabilityOperations {
    interface AvailableSlotCrud {
      @doc("指定日に、顧客がサービスを予約できる枠(1人のスタッフがそのサービスを始められる開始日時)を、営業時間、スタッフの勤務スケジュール、すでにある予約から算出して返します。枠があるかどうかだけを返し、どの予約のことも返さないので、サインインしている利用者なら誰でも実行できます。枠は、サロンの営業時間帯(営業日カレンダーにその日付の設定があればその時刻、なければ曜日別の営業時間から休憩を除いたもの)と、スタッフの勤務時間帯(休憩を除く)の重なりの中に、時間帯の始まりから30分ごとに作ります。施術の全体が時間帯に収まり、スタッフが占有されておらず(予約台帳と同じ規則。前後の空け時間と同時に受けられる数を含む)、現在より後に始まる枠だけを返します。施術時間は duration、指定がなければサービスの duration です。次の場合は、その枠を返しません(エラーにはしません)。サロンが予約受付中でない(isActive が false)。サービスが予約できない(isActive が false、serviceStatus が active 以外、allowOnlineBooking が false、availability がその日の曜日に合わない、bookingRequirements に advance_booking_required があり当日である、その日の明細が maxBookingsPerDay に達している)。スタッフが予約を受けない(isActive または canReceiveBookings が false、level が requiredStaffLevel に満たない、その日に勤務しない)。曜日と当日は、サロンのタイムゾーンでの日付で決めます。並びは startTime の昇順、同じ日時は staffId の昇順です。何も書かず、枠を押さえることもしないので、答えはその時点のものです。serviceId や staffId がサロンのものではない(削除済みを含む)場合は400を返し、両方が見つからなければ両方を挙げます。サロンのタイムゾーンを名前として読めない場合は、営業時間の時刻を日時に直せないので、409を返します。")
      @summary("List available slots")
      @get
      list(@path salonId: SalonId, ...AvailableSlotSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<AvailableSlotResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;

      @doc("スタッフが、希望する日時からサービスの施術時間(duration)のあいだ、占有されていないかを答えます。予約台帳への作成・日時の変更・明細の追加が、スタッフの占有を理由に409になるかどうかを、何も書かずに確かめる操作です。重なっている予約のIDを返すので、実行できるのは admin と、パスのサロンの owner / manager / staff です(顧客のアカウントと、ほかのサロンのメンバーには403)。確かめるのは占有だけです。営業時間、勤務スケジュール、サービスやスタッフの受付の設定、過去の日時かどうかは確かめません(予約台帳が確かめないものは確かめません)。答えはその時点のもので、あとの作成が409になることはあります。serviceId や staffId がサロンのものではない(削除済みを含む)場合は400を返し、両方が見つからなければ両方を挙げます。links.self はこの確認を、links.list はそのサロンの空き枠の一覧を指します。")
      @summary("Check availability")
      @route("/check")
      @post
      check(@path salonId: SalonId, @body request: AvailableSlotCheckRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<AvailableSlotCheckResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | RequestBodyErrors
        | CommonErrors;
    }
  }

  @route("/api/v1/customers/me/bookings")
  @tag("Bookings")
  namespace CustomerBookingOperations {
    interface CustomerBookings {
      @doc("ログインしている顧客の予約を、施術明細とともに一覧取得します。並びは、予約台帳の一覧と同じです(開始日時の早い順、同じ開始日時はIDの昇順)。実行できるのは、ロールが customer の利用者だけです。admin とサロンのメンバーには403を返します(予約台帳を使います)。プロフィール(自分の顧客レコード)をまだ作っていないアカウントには、クエリや本文、IDを確かめる前に404を返します。顧客レコードが削除されたアカウントにも404を返します。返すのは自分の予約だけで、どのステータスの予約も、どのサロンの予約も、サロンが予約台帳に入れた予約も含みます。サロン内のメモは、レスポンスに含みません。cursor は、自分の予約のIDであれば、絞り込みに一致しない予約でもよく、その予約の次から返します。")
      @summary("List the signed-in customer's bookings")
      @get
      list(...CustomerBookingSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<CustomerBookingResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("空き枠を1つ指定して、予約を入れます。実行できるのは、自分の予約の一覧と同じ利用者です。予約は、アカウントの顧客のものになります。空き枠の一覧がサービスを1つしか受け取らないので、1つの予約にサービスは1つです(複数のメニューを1回で受けるには、サロンがパッケージのサービス(isPackage)を用意します)。施術明細は1件で、その担当は staffId のスタッフです(入れたあとで、サロンは予約台帳から明細を足せます)。作成した予約のステータスは pending で、サロンが予約台帳で確定します。受付経路(source)は online で、内金とサロン内のメモは null です。システムが決めるほかの値は、予約台帳の作成と同じです。入れられるのは、空き枠の一覧(GET /api/v1/salons/{salonId}/available-slots)が、その時点で返す枠だけです。staffId と startTime が、そのサービスの、その日(サロンのタイムゾーンでの startTime の日付)の空き枠でない場合は409を返します(サロンの営業時間、スタッフの勤務、サロン・サービス・スタッフの受付の設定、現在より後であること、スタッフの占有を、空き枠の一覧と同じ規則で確かめます。施術時間は、サービスの duration です)。空き枠でない理由は、区別して返しません。顧客レコードが予約を受け付けられない状態(isActive が false、customerStatus が inactive か blacklisted)の場合と、自分のほかの予約(cancelled と no_show を除く。どのサロンの予約も、サロンが予約台帳に入れた予約も含む)と時間が重なる場合も409を返します。受け付けられない状態は、サロンが顧客について記録したもので、本人には見せていないので、その理由は返しません。salonId・serviceId・staffId が存在しない(削除済みを含む)場合や、サービス・スタッフが salonId のサロンのものではない場合は400を返します(サロンがなければ salonId だけを、あれば、サービスとスタッフをまとめて挙げます)。サロンのタイムゾーンを名前として読めない場合は409を返します。links.self は入れた予約を、links.list は自分の予約の一覧(/api/v1/customers/me/bookings)を指します。")
      @summary("Book an available slot as the signed-in customer")
      @post
      create(@body request: CustomerBookingCreateRequest):
        | {
            @statusCode statusCode: 201;
            @header("Location") location: string;
            @body response: ApiResponse<CustomerBookingResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("ログインしている顧客の予約を1件、施術明細とともに取得します。実行できるのは、自分の予約の一覧と同じ利用者です。サロンが予約台帳に入れた自分の予約も取得できます。ほかの顧客の予約には404を返します。links.self は予約を、links.list は自分の予約の一覧を指します。")
      @summary("Get one of the signed-in customer's bookings")
      @get
      get(@path id: BookingId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerBookingResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("ログインしている顧客の、draft・pending・confirmed の予約をキャンセル(cancelled)します。実行できるのは、自分の予約の取得と同じ利用者です。キャンセルできるのは、予約の開始日時より前だけです。開始日時になった予約と、それ以外のステータスの予約には409を返します(来店しなかった予約は、サロンが、キャンセルか無断キャンセルとして記録します)。何時間前までという締め切りはありません。記録する値は、予約台帳のキャンセルと同じで、キャンセルした利用者は顧客本人です。キャンセル料は、料金を決める規則が未定義のため、常に0です。キャンセルした予約は、スタッフの時間を占有せず、その時間は空き枠に戻ります。顧客のキャンセル回数(cancellationCount)を、顧客の予約から数え直します。links は、取得と同じです。")
      @summary("Cancel one of the signed-in customer's bookings")
      @route("/{id}/cancel")
      @post
      cancel(@path id: BookingId, @body request: BookingCancelRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerBookingResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("ログインしている顧客の、draft・pending・confirmed の予約の開始日時と担当スタッフを変更します。実行できるのは、自分の予約の取得と同じ利用者です。変更できるのは、予約の開始日時より前で、施術明細が1件、その担当が予約の担当スタッフである予約だけです(サロンが施術明細を足した予約と、明細の担当がほかのスタッフか決まっていない予約は、サロンが予約台帳で変更します)。移せる先は、予約のサービスの空き枠だけです。空き枠は、予約を入れるときと同じ規則で、その時点の受付の設定と、予約の施術時間(予約を入れたときのサービスの写し)について確かめます。この予約自身は、ないものとして数えます(スタッフを占有せず、サービスの1日の上限にも数えません。10:00 からの1時間の予約を、10:30 からに移せます)。予約を入れたあとで、サービスがオンラインの受付を止めた、スタッフが予約を受けなくなった、などの場合は、顧客はその予約を自分では移せません(キャンセルはできます)。staffId と startTime が空き枠でない場合、顧客レコードが予約を受け付けられない状態の場合、自分のほかの予約(cancelled と no_show を除く)と時間が重なる場合、開始日時になった予約、それ以外のステータスの予約、施術明細が上の形でない予約には409を返します。staffId が予約のサロンのスタッフではない(削除済みを含む)場合は400を、サロンのタイムゾーンを名前として読めない場合は409を返します。所要時間と金額は変わりません。サービスは変更できません。confirmed の予約は、サロンが確定したのが変更前の日時と担当なので、サロンがもう一度確定するまで pending に戻ります(サロンは、予約台帳の一覧を status=pending で読んで見つけ、確定し直します)。draft と pending の予約は、ステータスが変わりません。担当も開始日時もいまと同じリクエストは、何も変更せずに、いまの予約を返します(updatedAt は変わらず、confirmed の予約は confirmed のままです)。送り直したリクエストが、サロンが確定し直した予約を、もう一度 pending に戻さないためです。links は、取得と同じです。")
      @summary("Reschedule one of the signed-in customer's bookings")
      @route("/{id}/reschedule")
      @post
      reschedule(@path id: BookingId, @body request: BookingRescheduleRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerBookingResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;
    }
  }
}
