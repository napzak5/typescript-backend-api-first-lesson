import "@typespec/http";
import "./_shared/common.tsp";
import "./_shared/common-api-patterns.tsp";

using TypeSpec.Http;
using BeautySalon.Models;

namespace BeautySalon.Models {
  @doc("""
    レビュー並び順区分 - レビュー一覧の並び順を表す
    
    recent: 新着順 - 投稿日時(createdAt)の新しい順
    rating: 評価順 - 総合評価(overallRating)の高い順
    helpful: 参考になった順 - 参考になった数(helpfulCount)の多い順
    """)
  enum ReviewSortType {
    recent,
    rating,
    helpful,
  }

  @doc("""
    レビュー通報理由区分 - レビューを通報する理由を表す
    
    inappropriate: 不適切な表現 - 暴言、差別的な表現、わいせつな内容
    false_information: 事実と違う内容 - 施術や来店の事実と違う記述
    personal_information: 個人情報 - スタッフやほかの顧客の氏名・連絡先などの記述
    spam: 宣伝・無関係 - 宣伝や、来店と関係のない内容
    other: その他 - ほかのどれにも当たらない理由。何が問題かを details に書く
    """)
  enum ReviewReportReasonType {
    inappropriate,
    false_information,
    personal_information,
    spam,
    other,
  }

  @doc("""
    レビュー通報状態区分 - 通報の処理状態を表す
    
    pending: 未処理 - 運営がまだ確かめていない通報。レビューの reportCount が数える
    dismissed: 却下 - 運営が確かめ、レビューに問題がないと判断した通報。未処理には戻らない
    """)
  enum ReviewReportStatusType {
    pending,
    dismissed,
  }

  @doc("""
    レビューレスポンス - 顧客が、1回の来店(1件の予約)について書いた評価とコメントを返す。
    サロンからの返信と、参考になった数、未処理の通報の件数も持つ
    """)
  model ReviewResponse {
    @doc("レビューを一意に識別するID")
    id: ReviewId;

    @doc("レビュー対象のサロンID")
    salonId: SalonId;

    @doc("レビューを投稿した顧客ID。顧客が削除されても、そのまま残る")
    customerId: CustomerId;

    @doc("紐づく来店予約ID。1件の予約につきレビューは1件")
    bookingId: BookingId;

    @doc("評価対象のスタッフID。予約を担当したスタッフ(予約の担当者か施術明細のスタッフ)。スタッフが削除されても、そのまま残る。スタッフを評価しないレビューの場合はnull")
    staffId: StaffId | null;

    @doc("全体満足度の評価値 (1〜5)")
    overallRating: int32;

    @doc("施術サービスそのものに対する評価値 (1〜5)。個別評価をしない総合評価のみのレビューの場合はnull")
    serviceRating: int32 | null;

    @doc("スタッフの接客・技術に対する評価値 (1〜5)。スタッフ評価を省略した場合と、staffId が null の場合はnull")
    staffRating: int32 | null;

    @doc("店内の雰囲気・居心地に対する評価値 (1〜5)。雰囲気評価を省略したレビューの場合はnull")
    atmosphereRating: int32 | null;

    @doc("店内の清潔さ・衛生面に対する評価値 (1〜5)。清潔さ評価を省略したレビューの場合はnull")
    cleanlinessRating: int32 | null;

    @doc("価格に対する価値・コストパフォーマンス評価値 (1〜5)。価格評価を省略したレビューの場合はnull")
    valueRating: int32 | null;

    @doc("レビュータイトルや要約。タイトル未設定の簡易レビューの場合はnull")
    title: string | null;

    @doc("自由記述のレビューコメント。評価のみでコメントなしのシンプルレビューの場合はnull")
    comment: string | null;

    @doc("レビューに添付された画像のURLの一覧。添付がない場合は空配列")
    imageUrls: string[];

    @doc("実来店が確認済みかを表す検証フラグ。システムが設定する。完了した予約のレビューだけを受け付けるので、APIで投稿したレビューはtrue")
    isVerified: boolean;

    @doc("レビューを「参考になった」と評価した顧客の数。1人の顧客は1回だけ数える。誰が評価したかは返さない")
    helpfulCount: int32;

    @doc("未処理(pending)の通報の件数。運営が却下した通報は数えない。誰が通報したかは返さない")
    reportCount: int32;

    @doc("サロンからの返信。レビューのサロンの owner・manager が書く。返信のないレビューと、返信を取り下げたレビューの場合はnull")
    ownerResponse: string | null;

    @doc("サロンが返信を書いた日時。返信を書き換えると変わり、同じ返信をもう一度指定しても変わらない。返信のないレビューの場合はnull")
    ownerRespondedAt: utcDateTime | null;

    @doc("レコード作成日時（レビュー投稿日時）")
    createdAt: utcDateTime;

    @doc("顧客がレビューを投稿または修正した日時。参考になった、通報、通報の却下、サロンからの返信は、レビューの内容を変えないので、この日時を変えない")
    updatedAt: utcDateTime;
  }

  @doc("""
    レビュー作成リクエスト - 1回の来店(1件の予約)についての評価と、コメント、画像を受け取る。
    検証フラグ、参考になった数、通報の件数、サロンからの返信は、システムやほかの操作が決めるので指定できない
    """)
  model ReviewCreateRequest {
    @doc("レビュー対象のサロンID。bookingId の予約のサロンを指定する。削除されたサロンは指定できない")
    salonId: SalonId;

    @doc("レビューを投稿する顧客のID。自分の顧客IDを指定する。ほかの顧客のIDは403")
    customerId: CustomerId;

    @doc("レビューする来店の予約ID。自分の予約で、ステータスが completed のものを指定する。1件の予約につきレビューは1件まで")
    bookingId: BookingId;

    @doc("評価対象スタッフのID。bookingId の予約を担当したスタッフ(予約の担当者か施術明細のスタッフ)で、削除されていないスタッフを指定する。担当していないスタッフの評価が、スタッフの集計に入らないようにするため。スタッフを評価しない場合はnull")
    staffId: StaffId | null;

    @doc("全体満足度の評価値")
    @minValue(1)
    @maxValue(5)
    overallRating: int32;

    @doc("サービス品質に対する評価値。個別評価をしない総合評価のみのレビューの場合はnull")
    @minValue(1)
    @maxValue(5)
    serviceRating: int32 | null;

    @doc("スタッフ対応に対する評価値。スタッフ評価を省略する場合はnull。staffId が null の場合は、評価するスタッフがいないので、nullしか指定できない")
    @minValue(1)
    @maxValue(5)
    staffRating: int32 | null;

    @doc("店内の雰囲気・居心地に対する評価値。雰囲気評価を省略したレビューの場合はnull")
    @minValue(1)
    @maxValue(5)
    atmosphereRating: int32 | null;

    @doc("清潔さ・衛生状態に対する評価値。清潔さ評価を省略したレビューの場合はnull")
    @minValue(1)
    @maxValue(5)
    cleanlinessRating: int32 | null;

    @doc("価格に見合う価値の評価値。価格評価を省略したレビューの場合はnull")
    @minValue(1)
    @maxValue(5)
    valueRating: int32 | null;

    @doc("レビュータイトル。空白だけの文字列は指定できない。タイトル未設定の簡易レビューの場合はnull")
    @maxLength(255)
    title: string | null;

    @doc("自由記述のコメント。空白だけの文字列は指定できない。評価のみでコメントなしのシンプルレビューの場合はnull")
    comment: string | null;

    @doc("添付画像のURL(http または https、500文字まで)の一覧。画像は受け取らず、すでにどこかにある画像のURLを指定する。添付がない場合は空配列。同じURLの繰り返しは指定できない")
    @maxItems(10)
    imageUrls: string[];
  }

  @doc("""
    レビュー部分更新リクエスト - 値の規則は投稿と同じ。
    どの来店のレビューか(サロン、顧客、予約、スタッフ)と検証フラグは、投稿したときに決まり、変更できない
    """)
  model ReviewUpdateRequest {
    @doc("更新後の全体満足度評価")
    @minValue(1)
    @maxValue(5)
    overallRating?: int32;

    @doc("更新後のサービス品質評価。nullでクリア")
    @minValue(1)
    @maxValue(5)
    serviceRating?: int32 | null;

    @doc("更新後のスタッフ評価。nullでクリア。staffId が null のレビューには、評価するスタッフがいないので、null 以外を指定できない。スタッフが削除されていても、レビューに staffId があれば指定できる")
    @minValue(1)
    @maxValue(5)
    staffRating?: int32 | null;

    @doc("更新後の雰囲気評価。nullでクリア")
    @minValue(1)
    @maxValue(5)
    atmosphereRating?: int32 | null;

    @doc("更新後の清潔さ評価。nullでクリア")
    @minValue(1)
    @maxValue(5)
    cleanlinessRating?: int32 | null;

    @doc("更新後の価格価値評価。nullでクリア")
    @minValue(1)
    @maxValue(5)
    valueRating?: int32 | null;

    @doc("更新後のレビュータイトル。空白だけの文字列は指定できない。nullでクリア")
    @maxLength(255)
    title?: string | null;

    @doc("更新後のコメント本文。空白だけの文字列は指定できない。nullでクリア")
    comment?: string | null;

    @doc("画像のURL(http または https、500文字まで)の一覧。指定した一覧全体で置き換える。空配列でクリア。同じURLの繰り返しは指定できない")
    @maxItems(10)
    imageUrls?: string[];
  }

  @doc("レビュー一覧・検索リクエスト - 絞り込み条件・並び順とページネーションを指定する。並びは ReviewCrud の list に書く")
  model ReviewSearchRequest {
    @query
    @doc("1ページあたりの取得件数上限")
    @minValue(1)
    @maxValue(100)
    limit?: int32 = 20;

    @query
    @doc("取得開始位置を示すカーソル")
    cursor?: string;

    @query
    @doc("レビュー対象のサロンIDによる絞り込み(完全一致)")
    salonId?: SalonId;

    @query
    @doc("評価対象のスタッフIDによる絞り込み(完全一致)")
    staffId?: StaffId;

    @query
    @doc("レビューを投稿した顧客IDによる絞り込み(完全一致)")
    customerId?: CustomerId;

    @query
    @doc("紐づく来店予約IDによる絞り込み(完全一致)")
    bookingId?: BookingId;

    @query
    @doc("実来店確認済みかどうかによる絞り込み")
    isVerified?: boolean;

    @query
    @doc("全体満足度評価(overallRating)の下限による絞り込み。指定値以上のレビューに一致する。maxRating より大きい値は指定できない")
    @minValue(1)
    @maxValue(5)
    minRating?: int32;

    @query
    @doc("全体満足度評価(overallRating)の上限による絞り込み。指定値以下のレビューに一致する")
    @minValue(1)
    @maxValue(5)
    maxRating?: int32;

    @query
    @doc("並び順")
    sortBy?: ReviewSortType = ReviewSortType.recent;
  }

  @doc("参考になった評価の結果 - 評価したあとの参考になった数を返す")
  model ReviewHelpfulResponse {
    @doc("評価したあとの、レビューを「参考になった」と評価した顧客の数")
    helpfulCount: int32;
  }

  @doc("サロンからの返信リクエスト - レビューへのサロンの返信を書く、置き換える、取り下げる")
  model ReviewRespondRequest {
    @doc("サロンからの返信。空白だけの文字列は指定できない。null を指定すると返信を取り下げる。admin が指定できるのは null だけ")
    ownerResponse: string | null;
  }

  @doc("レビュー通報リクエスト - レビューが規則に反すると考える理由を受け取る")
  model ReviewReportRequest {
    @doc("通報の理由")
    reason: ReviewReportReasonType;

    @doc("通報内容の詳細。空白だけの文字列は指定できない。reason が other の場合は、何が問題かを運営が分かるように、必ず書く。ほかの理由で補足がない場合はnull")
    @maxLength(2000)
    details: string | null;
  }

  @doc("レビュー通報レスポンス - レビューへの通報1件と、その処理状態を返す")
  model ReviewReportResponse {
    @doc("通報を一意に識別するID")
    id: ReviewReportId;

    @doc("通報されたレビューのID")
    reviewId: ReviewId;

    @doc("通報したアカウントのユーザーID。顧客もサロンも、アカウントで通報する")
    reportedBy: UserId;

    @doc("通報の理由")
    reason: ReviewReportReasonType;

    @doc("通報内容の詳細。補足がない場合はnull")
    details: string | null;

    @doc("通報の処理状態")
    status: ReviewReportStatusType;

    @doc("通報を却下した管理者のユーザーID。未処理の場合はnull")
    resolvedBy: UserId | null;

    @doc("通報を却下した日時。未処理の場合はnull")
    resolvedAt: utcDateTime | null;

    @doc("通報を受け付けた日時")
    createdAt: utcDateTime;

    @doc("通報を最後に更新した日時")
    updatedAt: utcDateTime;
  }

  @doc("レビュー通報の一覧・検索リクエスト - 絞り込み条件とページネーションを指定する。並びは ReviewReportCrud の list に書く")
  model ReviewReportSearchRequest {
    @query
    @doc("1ページあたりの取得件数上限")
    @minValue(1)
    @maxValue(100)
    limit?: int32 = 20;

    @query
    @doc("取得開始位置を示すカーソル")
    cursor?: string;

    @query
    @doc("通報の処理状態による絞り込み")
    status?: ReviewReportStatusType;

    @query
    @doc("通報されたレビューのIDによる絞り込み(完全一致)")
    reviewId?: ReviewId;

    @query
    @doc("通報されたレビューのサロンIDによる絞り込み(完全一致)")
    salonId?: SalonId;
  }

  @doc("レビュー集計レスポンス - サロンまたはスタッフのレビューの、平均評価、件数、評価値ごとの件数を返す")
  model ReviewSummaryResponse {
    @doc("全体満足度評価(overallRating)の平均値。小数第2位に四捨五入する。レビューが1件もない場合はnull")
    averageRating: float32 | null;

    @doc("レビュー総件数")
    totalReviews: int32;

    @doc("全体満足度評価(overallRating)の値ごとのレビュー件数分布。キーは評価値の\"1\"〜\"5\"で、5つのキーを常に含む(該当するレビューがない評価値は0)")
    ratingDistribution: Record<int32>;
  }
}
