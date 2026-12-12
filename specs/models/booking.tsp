import "@typespec/http";
import "./_shared/common.tsp";
import "./_shared/common-api-patterns.tsp";

using TypeSpec.Http;
using BeautySalon.Models;

namespace BeautySalon.Models {
  @doc("""
    予約ステータス区分 - 予約の進行状態を表す区分。completed・cancelled・no_show からは、どのステータスにも進まない
    
    draft: 下書き - まだ受け付けていない予約。下書きを作るオペレーションはないが、下書きの予約は確定とキャンセルができる
    pending: 確定待ち - 作成した予約の最初のステータス。サロンの確定を待つ
    confirmed: 確定 - サロンが確定した予約
    in_progress: 施術中 - 施術を始めた予約(start で記録する)。顧客は来店しているので、キャンセルも、無断キャンセルの記録もできない
    completed: 完了 - 施術を終えた予約
    cancelled: キャンセル - キャンセルした予約。スタッフの時間を占有しない
    no_show: 無断キャンセル - 顧客が連絡なしに来店しなかった予約(no-show で、開始日時から記録する)。スタッフの時間を占有しない
    """)
  enum BookingStatusType {
    draft,
    pending,
    confirmed,
    in_progress,
    completed,
    cancelled,
    no_show,
  }

  @doc("""
    予約の施術明細レスポンス - 予約に含まれる1つの施術メニューと、その担当スタッフ・時間・料金を表す。
    時間と料金、料金が消費税を含むかどうかは、明細を入れた時点のサービスの写しで、あとでサービスを変えても変わらない
    """)
  model BookingServiceResponse {
    @doc("施術明細を一意に識別するID")
    id: BookingServiceId;

    @doc("予約された施術メニューのID")
    serviceId: ServiceId;

    @doc("この施術を担当するスタッフのID。担当スタッフが決まっていない場合はnull(その施術は、誰の時間も占有しない)")
    staffId: StaffId | null;

    @doc("施術開始予定日時 (UTC)")
    startTime: utcDateTime;

    @doc("施術終了予定日時 (UTC)。startTime に duration を足した日時")
    endTime: utcDateTime;

    @doc("施術時間（分）。明細を入れた時点のサービスの施術時間")
    duration: int32;

    @doc("施術料金。明細を入れた時点のサービスの料金")
    price: int32;

    @doc("施術料金からの割引額。明細を入れた時点の、サービスの料金と割引後料金(discountPrice)の差。割引後料金がないサービスでは0")
    discountAmount: int32;

    @doc("割引適用後の施術料金 (price − discountAmount)")
    finalPrice: int32;

    @doc("施術料金が消費税を含むかどうか。明細を入れた時点のサービスの設定。予約の消費税は明細の追加・削除のたびに算出し直すので、明細が写しを持ち、あとでサービスの設定が変わっても、残る明細の消費税は変わらない。false の明細の finalPrice には、予約の taxAmount の消費税が加わる")
    taxIncluded: boolean;

    @doc("施術が完了したかどうか。予約の完了(complete)が、すべての明細を完了にする")
    isCompleted: boolean;

    @doc("施術が完了した日時。予約の完了(complete)を登録した日時。完了していない場合はnull")
    completedAt: utcDateTime | null;

    @doc("この施術に関するメモ。メモがない場合はnull")
    notes: string | null;

    @doc("予約内での表示順序。予約の作成では services の指定順に0から振り、あとから追加した明細は、最後の明細の次になる。明細を削除しても、残る明細の値は変わらない")
    sortOrder: int32;
  }

  @doc("""
    施術明細の追加リクエスト - 予約の作成リクエストの services の要素でもある。
    終了日時・施術時間・料金・割引額・税込かどうかは、指定したサービスの登録内容から決まる
    """)
  model BookingServiceCreateRequest {
    @doc("予約する施術メニューのID。予約と同じサロンのサービスを指定する。同じサービスを複数の明細に指定できる(2人分、2回分)")
    serviceId: ServiceId;

    @doc("この施術を担当するスタッフのID。予約と同じサロンのスタッフを指定する。担当スタッフを決めない場合はnull(その施術は、誰の時間も占有しない)")
    staffId: StaffId | null;

    @doc("施術開始予定日時 (UTC)。分単位で指定する(秒と小数は0)。過去の日時も、ほかの明細と重なる日時も指定できる(2人のスタッフが同時に施術する)。UTC の日付で 1900-01-01 から 2999-12-31 まで")
    startTime: utcDateTime;

    @doc("この施術に関するメモ（空白だけは指定できない）。メモがない場合はnull")
    notes: string | null;
  }

  @doc("""
    予約レスポンス - 予約と、その施術明細を返す。日時と金額は、施術明細から算出した値。
    サロン内のメモを含むので、顧客本人には返さない(顧客本人には CustomerBookingResponse を返す)
    """)
  model BookingResponse {
    @doc("予約を一意に識別するID")
    id: BookingId;

    @doc("予約番号。電話や店頭で予約を言い表す番号。システムが BK-XXXX-XXXX の形式(X は数字か、I・L・O・U を除く英大文字)で採番し、すべての予約の間で一意。連番は、プラットフォーム全体の予約の件数を番号を見た人に伝えるので、番号は乱数で決め、番号から予約の件数や前後も、ほかの予約の番号も分からない。すでにある番号と重なったときは、別の番号で作り直し、3回続けて重なった場合だけ500を返す")
    bookingNumber: string;

    @doc("予約が紐づくサロンのID")
    salonId: SalonId;

    @doc("予約を行った顧客のID")
    customerId: CustomerId;

    @doc("予約の担当スタッフのID。施術明細の担当スタッフ(services の staffId)とは別の値で、担当スタッフがどの明細も担当していないこともある")
    staffId: StaffId;

    @doc("来店日。startTime をサロンのタイムゾーンで表した日付")
    bookingDate: plainDate;

    @doc("予約の開始予定日時 (UTC)。施術明細の最も早い開始日時")
    startTime: utcDateTime;

    @doc("予約の終了予定日時 (UTC)。施術明細の最も遅い終了日時")
    endTime: utcDateTime;

    @doc("予約全体の所要時間（分）。startTime から endTime までの分数。明細の間に空き時間があれば、明細の duration の合計より長い")
    duration: int32;

    @doc("予約の現在ステータス")
    status: BookingStatusType;

    @doc("小計。施術明細の料金(price)の合計")
    subtotal: int32;

    @doc("割引額の合計。施術明細の割引額(discountAmount)の合計")
    discountAmount: int32;

    @doc("料金に加える消費税額。税抜価格のサービス(taxIncluded が false)の施術明細の割引後料金の合計に、サロンの税率を掛け、1円未満を切り捨てる。端数の処理は予約ごとに1回で、明細ごとに丸めて合計しない(適格請求書の消費税額の端数処理の単位、一の適格請求書につき税率の異なるごとに1回(消費税法基本通達 1-8-15)に合わせる。サロンの税率は1つ)。税込価格のサービスの消費税は料金に含まれており、ここには入らない。税率は、算出した時点のサロンの税率で、施術明細を追加・削除すると、その時点の税率で算出し直す")
    taxAmount: int32;

    @doc("請求金額 (subtotal − discountAmount + taxAmount)")
    totalAmount: int32;

    @doc("事前に受領する内金・デポジット金額。未設定の場合はnull")
    depositAmount: int32 | null;

    @doc("この予約の支払いで利用したポイント数。予約のオペレーションは、この値を記録しない。未設定の場合はnull")
    pointsUsed: int32 | null;

    @doc("この予約で獲得したポイント数。予約のオペレーションは、この値を記録しない。未設定の場合はnull")
    pointsEarned: int32 | null;

    @doc("顧客からの要望や特記事項。要望がない場合はnull")
    customerRequest: string | null;

    @doc("サロン内で共有するメモ。メモがない場合はnull")
    internalNotes: string | null;

    @doc("リマインダーを送信済みかどうか。リマインダーを送る仕組みはなく、予約のオペレーションが入れた予約では常にfalse")
    reminderSent: boolean;

    @doc("リマインダーを送信した日時。送信していない場合はnull。リマインダーを送る仕組みはなく、予約のオペレーションが入れた予約では常にnull")
    reminderSentAt: utcDateTime | null;

    @doc("予約がキャンセルされた日時。キャンセルされていない場合はnull")
    cancelledAt: utcDateTime | null;

    @doc("キャンセルを実行した利用者のID。キャンセルされていない場合と、キャンセルした利用者の記録がない場合はnull")
    cancelledBy: UserId | null;

    @doc("キャンセルが発生した場合の理由。キャンセルされていない場合、または理由が記録されていない場合はnull")
    cancellationReason: string | null;

    @doc("キャンセル料。キャンセルされていない場合はnull。キャンセルされた予約では、料金を決める規則が未定義のため常に0")
    cancellationFee: int32 | null;

    @doc("予約の施術完了を登録した日時。実際の施術終了日時は actualEndTime。完了していない場合はnull")
    completedAt: utcDateTime | null;

    @doc("実際の施術開始日時。施術の開始(start)が操作の日時を、完了(complete)がリクエストの値を記録する。記録されていない場合はnull")
    actualStartTime: utcDateTime | null;

    @doc("実際の施術終了日時。完了(complete)がリクエストの値を記録する。記録されていない場合はnull")
    actualEndTime: utcDateTime | null;

    @doc("予約の受付経路（例: online、phone）。顧客本人が入れた予約では online。未設定の場合はnull")
    source: string | null;

    @doc("施術明細の一覧。sortOrder の昇順で並ぶ。1件以上")
    services: BookingServiceResponse[];

    @doc("レコード作成日時")
    createdAt: utcDateTime;

    @doc("レコード最終更新日時")
    updatedAt: utcDateTime;
  }

  @doc("""
    予約新規作成リクエスト - 誰の予約か、どのサービスをいつ始めるかを指定する。
    作成した予約のステータスは pending になる。予約番号、日時・所要時間、金額は、システムが採番・算出する
    """)
  model BookingCreateRequest {
    @doc("予約対象のサロンID")
    salonId: SalonId;

    @doc("予約を申し込む顧客ID")
    customerId: CustomerId;

    @doc("予約の担当スタッフのID。salonId のサロンのスタッフを指定する。施術明細の担当スタッフ(services の staffId)とは別の値で、どの明細も担当しないスタッフも指定できる")
    staffId: StaffId;

    @doc("事前に受領する内金・デポジット金額。未設定の場合はnull")
    @minValue(0)
    depositAmount: int32 | null;

    @doc("顧客からの要望や特記事項（空白だけは指定できない）。要望がない場合はnull")
    customerRequest: string | null;

    @doc("サロン内で共有するメモ（空白だけは指定できない）。メモがない場合はnull")
    internalNotes: string | null;

    @doc("予約の受付経路（例: online、phone。空白だけは指定できない）。未設定の場合はnull")
    @maxLength(50)
    source: string | null;

    @doc("施術明細の一覧。1件以上20件以下で指定する。指定した順に sortOrder を0から振り、開始日時の順でなくてもよい。予約は1回の来店なので、どの明細も、最も早い明細の開始から24時間以内に始める(1日後に始まる明細は、日付の打ち間違いとして断る)")
    @minItems(1)
    @maxItems(20)
    services: BookingServiceCreateRequest[];
  }

  @doc("""
    予約部分更新リクエスト - サロンが予約に書き留める項目を更新する。
    サロン・顧客は変更できない。日時と担当スタッフは reschedule、ステータスは confirm などの操作で変更する
    """)
  model BookingUpdateRequest {
    @doc("事前に受領する内金・デポジット金額。nullでクリア")
    @minValue(0)
    depositAmount?: int32 | null;

    @doc("顧客からの要望や特記事項（空白だけは指定できない）。nullでクリア")
    customerRequest?: string | null;

    @doc("サロン内で共有するメモ（空白だけは指定できない）。nullでクリア")
    internalNotes?: string | null;

    @doc("予約の受付経路（例: online、phone。空白だけは指定できない）。nullでクリア")
    @maxLength(50)
    source?: string | null;
  }

  @doc("""
    予約一覧・検索リクエスト - 絞り込み条件とページネーションを指定する。並びは list に書く
    """)
  model BookingSearchRequest {
    @query
    @doc("1ページあたりの取得件数上限")
    @minValue(1)
    @maxValue(100)
    limit?: int32 = 20;

    @query
    @doc("取得開始位置を示すカーソル")
    cursor?: string;

    @query
    @doc("サロンのIDによる絞り込み(完全一致)")
    salonId?: SalonId;

    @query
    @doc("顧客のIDによる絞り込み(完全一致)")
    customerId?: CustomerId;

    @query
    @doc("スタッフのIDによる絞り込み。予約の担当スタッフ、またはいずれかの施術明細の担当スタッフが一致する予約に一致する")
    staffId?: StaffId;

    @query
    @doc("ステータスによる絞り込み(完全一致)")
    status?: BookingStatusType;

    @query
    @doc("来店日(bookingDate)の範囲の開始日。この日以降の予約に一致する。bookingDateTo より後の日付は指定できない")
    bookingDateFrom?: plainDate;

    @query
    @doc("来店日(bookingDate)の範囲の終了日。この日以前の予約に一致する")
    bookingDateTo?: plainDate;
  }

  @doc("""
    予約キャンセルリクエスト - キャンセル理由を受け取る。いつ、誰がキャンセルしたかと、キャンセル料は、システムが記録する
    """)
  model BookingCancelRequest {
    @doc("キャンセルが発生した場合の理由（空白だけは指定できない）。理由を記録しない場合はnull")
    cancellationReason: string | null;
  }

  @doc("""
    予約完了リクエスト - 実際の施術開始・終了日時を受け取る。記録しない日時は null を指定する。
    実際の日時は、ミリ秒まで記録する(予約の日時と違い、分単位に限らない)。あとから記録できるように、予約の日時や現在の日時との前後は確かめない
    """)
  model BookingCompleteRequest {
    @doc("実際の施術開始日時 (UTC)。nullの場合は、記録済みの日時(start が記録したもの)を残す。UTC の日付で 1900-01-01 から 2999-12-31 まで")
    actualStartTime: utcDateTime | null;

    @doc("実際の施術終了日時 (UTC)。実際の施術開始日時(このリクエストの値、nullの場合は記録済みの値)より後の日時を指定する。nullの場合は、記録済みの日時を残す。UTC の日付で 1900-01-01 から 2999-12-31 まで")
    actualEndTime: utcDateTime | null;
  }

  @doc("""
    予約日時変更リクエスト - 変更後の開始日時と担当スタッフを受け取る。予約台帳の日時の変更と、顧客本人による日時の変更で使う
    """)
  model BookingRescheduleRequest {
    @doc("変更後の予約開始日時 (UTC)。分単位で指定する(秒と小数は0)。UTC の日付で 1900-01-01 から 2999-12-31 まで")
    startTime: utcDateTime;

    @doc("変更後の担当スタッフのID。予約と同じサロンのスタッフを指定する。担当を変えない場合は現在の担当スタッフのIDを指定する")
    staffId: StaffId;
  }

  @doc("""
    顧客本人に返す施術明細 - 施術明細のうち、顧客に見せる項目。
    サロン内のメモ(notes)と、施術の完了の記録(isCompleted、completedAt)は返さない
    """)
  model CustomerBookingServiceResponse {
    @doc("施術明細を一意に識別するID")
    id: BookingServiceId;

    @doc("予約された施術メニューのID")
    serviceId: ServiceId;

    @doc("この施術を担当するスタッフのID。担当スタッフが決まっていない場合はnull")
    staffId: StaffId | null;

    @doc("施術開始予定日時 (UTC)")
    startTime: utcDateTime;

    @doc("施術終了予定日時 (UTC)")
    endTime: utcDateTime;

    @doc("施術時間（分）。明細を入れた時点のサービスの施術時間")
    duration: int32;

    @doc("施術料金。明細を入れた時点のサービスの料金")
    price: int32;

    @doc("施術料金からの割引額。明細を入れた時点のサービスの割引後料金から算出する")
    discountAmount: int32;

    @doc("割引適用後の施術料金 (price − discountAmount)")
    finalPrice: int32;

    @doc("施術料金が消費税を含むかどうか。false の明細の finalPrice には、予約の taxAmount の消費税が加わる")
    taxIncluded: boolean;

    @doc("予約内での表示順序")
    sortOrder: int32;
  }

  @doc("""
    顧客本人に返す予約 - 予約のうち、顧客に見せる項目と、施術明細を返す。値は BookingResponse の同じ名前のプロパティと同じ。
    サロン内のメモ(internalNotes)、サロンの記録(source、reminderSent、reminderSentAt、actualStartTime、actualEndTime)、
    誰がキャンセルしたかとその理由(cancelledBy、cancellationReason)は返さない。スタッフが書いた理由は、顧客に向けた文とは限らないためで、
    顧客が自分で書いた理由も返さない。customerId は、本人のものなので返さない
    """)
  model CustomerBookingResponse {
    @doc("予約を一意に識別するID")
    id: BookingId;

    @doc("予約番号。BK-XXXX-XXXX の形式で、サロンへの問い合わせに使う")
    bookingNumber: string;

    @doc("予約したサロンのID")
    salonId: SalonId;

    @doc("予約の担当スタッフのID")
    staffId: StaffId;

    @doc("来店日。startTime をサロンのタイムゾーンで表した日付")
    bookingDate: plainDate;

    @doc("予約の開始予定日時 (UTC)。施術明細の最も早い開始日時")
    startTime: utcDateTime;

    @doc("予約の終了予定日時 (UTC)。施術明細の最も遅い終了日時")
    endTime: utcDateTime;

    @doc("予約全体の所要時間（分）。startTime から endTime までの分数")
    duration: int32;

    @doc("予約の現在ステータス。本人が入れた予約は pending で始まり、サロンが確定(confirmed)する。確定済みの予約の日時を本人が変えると pending に戻る")
    status: BookingStatusType;

    @doc("小計。施術明細の料金(price)の合計")
    subtotal: int32;

    @doc("割引額の合計。施術明細の割引額(discountAmount)の合計")
    discountAmount: int32;

    @doc("料金に加える消費税額。税込価格のサービスの消費税は料金に含まれており、ここには入らない")
    taxAmount: int32;

    @doc("請求金額 (subtotal − discountAmount + taxAmount)")
    totalAmount: int32;

    @doc("事前に受領する内金・デポジット金額。未設定の場合はnull")
    depositAmount: int32 | null;

    @doc("この予約の支払いで利用したポイント数。未設定の場合はnull")
    pointsUsed: int32 | null;

    @doc("この予約で獲得したポイント数。未設定の場合はnull")
    pointsEarned: int32 | null;

    @doc("予約のときに伝えた要望や特記事項。要望がない場合はnull")
    customerRequest: string | null;

    @doc("予約がキャンセルされた日時。キャンセルされていない場合はnull")
    cancelledAt: utcDateTime | null;

    @doc("キャンセル料。キャンセルされていない場合はnull。キャンセルされた予約では、料金を決める規則が未定義のため常に0")
    cancellationFee: int32 | null;

    @doc("予約の施術が完了した日時。完了していない場合はnull")
    completedAt: utcDateTime | null;

    @doc("施術明細の一覧。sortOrder の昇順で並ぶ。1件以上")
    services: CustomerBookingServiceResponse[];

    @doc("レコード作成日時")
    createdAt: utcDateTime;

    @doc("レコード最終更新日時")
    updatedAt: utcDateTime;
  }

  @doc("""
    顧客本人の予約作成リクエスト - 空き枠の一覧が返した枠を1つ指定する。
    予約するのは1つのサービスで、施術時間・料金はサービスの登録内容から決まる。作成した予約のステータスは pending になる。
    予約は、アカウントの顧客のものになる(customerId は指定できない)
    """)
  model CustomerBookingCreateRequest {
    @doc("予約するサロンのID")
    salonId: SalonId;

    @doc("予約する施術メニューのID。salonId のサロンのサービスを指定する")
    serviceId: ServiceId;

    @doc("担当するスタッフのID。空き枠の staffId を指定する")
    staffId: StaffId;

    @doc("開始日時 (UTC)。空き枠の startTime を指定する。分単位(秒と小数は0)。UTC の日付で 1900-01-01 から 2999-12-31 まで")
    startTime: utcDateTime;

    @doc("サロンに伝える要望や特記事項（空白だけは指定できない）。要望がない場合はnull")
    customerRequest: string | null;
  }

  @doc("""
    顧客本人の予約一覧リクエスト - 自分の予約の絞り込み条件とページネーションを指定する。並びは list に書く
    """)
  model CustomerBookingSearchRequest {
    @query
    @doc("1ページあたりの取得件数上限")
    @minValue(1)
    @maxValue(100)
    limit?: int32 = 20;

    @query
    @doc("取得開始位置を示すカーソル")
    cursor?: string;

    @query
    @doc("ステータスによる絞り込み(完全一致)")
    status?: BookingStatusType;

    @query
    @doc("来店日(bookingDate)の範囲の開始日。この日以降の予約に一致する。bookingDateTo より後の日付は指定できない")
    bookingDateFrom?: plainDate;

    @query
    @doc("来店日(bookingDate)の範囲の終了日。この日以前の予約に一致する")
    bookingDateTo?: plainDate;
  }

  @doc("""
    空き枠検索リクエスト - サロンの指定日に、サービスを予約できる枠を算出する条件とページネーションを指定する。
    serviceId と date は必須。枠の決め方と並びは list に書く
    """)
  model AvailableSlotSearchRequest {
    @query
    @doc("1ページあたりの取得件数上限")
    @minValue(1)
    @maxValue(100)
    limit?: int32 = 20;

    @query
    @doc("取得開始位置を示すカーソル。前回レスポンスの `meta.nextCursor` を指定する。枠にはIDがないので、ページの最後の枠を表す `<startTime>_<staffId>` の形で、その枠より後の枠から返す。その枠が、前のページを読んだあとに埋まっていても、続きを返す。この形でない値は400(`custom`)")
    cursor?: string;

    @query
    @doc("空き枠を探すスタッフのID。パスのサロンのスタッフを指定する。指定しない場合はサロンのすべてのスタッフの空き枠を返す")
    staffId?: StaffId;

    @query
    @doc("予約したい施術メニューのID。パスのサロンのサービスを指定する")
    serviceId: ServiceId;

    @query
    @doc("空き枠を探す日付。サロンのタイムゾーンでの日付。過去の日付には空の一覧を返す")
    date: plainDate;

    @query
    @doc("必要な施術時間（分）。指定しない場合はサービスの施術時間を使う")
    @minValue(1)
    @maxValue(1440)
    duration?: int32;
  }

  @doc("""
    空き枠レスポンス - 1人のスタッフがサービスを始められる開始日時と、その施術が終わる日時を表す。
    保存した値ではなく、リクエストのたびに、営業時間・スタッフの勤務スケジュール・予約から算出する
    """)
  model AvailableSlotResponse {
    @doc("対象スタッフのID")
    staffId: StaffId;

    @doc("空き枠の開始日時 (UTC)")
    startTime: utcDateTime;

    @doc("空き枠の終了日時 (UTC)。開始日時に施術時間を足した日時")
    endTime: utcDateTime;
  }

  @doc("""
    空き状況確認リクエスト - 希望する日時・スタッフ・施術メニューの組み合わせを受け取る。
    希望する時間は、startTime から、サービスの施術時間(duration)のあいだ
    """)
  model AvailableSlotCheckRequest {
    @doc("担当を希望するスタッフのID。パスのサロンのスタッフを指定する")
    staffId: StaffId;

    @doc("予約したい施術メニューのID。パスのサロンのサービスを指定する")
    serviceId: ServiceId;

    @doc("希望する施術開始日時 (UTC)。分単位で指定する(秒と小数は0)。UTC の日付で 1900-01-01 から 2999-12-31 まで")
    startTime: utcDateTime;
  }

  @doc("""
    空き状況確認レスポンス - 希望した時間にスタッフが占有されていないかどうかと、重なっている予約を返す
    """)
  model AvailableSlotCheckResponse {
    @doc("スタッフが占有されていないかどうか。予約台帳への作成が、スタッフの占有を理由に断られないこと")
    isAvailable: boolean;

    @doc("希望した時間(スタッフの前後の空け時間を含む)に、施術明細(同じく空け時間を含む)が重なっている予約のID一覧。早く始まる明細の予約から並び、1つの予約は1回だけ入る。同時に複数の予約を受けられるスタッフでは、重なりがあっても isAvailable が true のことがある。重なりがない場合は空配列")
    conflicts: BookingId[];
  }
}
