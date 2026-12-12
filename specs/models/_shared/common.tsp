import "@typespec/http";

using TypeSpec.Http;

namespace BeautySalon.Models {
  using TypeSpec.OpenAPI;
  @doc("利用者 (顧客、スタッフ、管理者) のアカウントの ID。")
  @format("uuid")
  scalar UserId extends string;

  @doc("ログインセッションの ID。")
  @format("uuid")
  scalar SessionId extends string;

  @doc("サロン (店舗) の ID。")
  @format("uuid")
  scalar SalonId extends string;

  @doc("スタッフの ID。")
  @format("uuid")
  scalar StaffId extends string;

  @doc("スタッフへの招待の ID。")
  @format("uuid")
  scalar StaffInvitationId extends string;

  @doc("サービス (メニュー) の ID。")
  @format("uuid")
  scalar ServiceId extends string;

  @doc("顧客の ID。")
  @format("uuid")
  scalar CustomerId extends string;

  @doc("予約の ID。")
  @format("uuid")
  scalar BookingId extends string;

  @doc("予約の施術明細の ID。")
  @format("uuid")
  scalar BookingServiceId extends string;

  @doc("レビューの ID。")
  @format("uuid")
  scalar ReviewId extends string;

  @doc("レビューの通報の ID。")
  @format("uuid")
  scalar ReviewReportId extends string;

  @doc("サービスカテゴリーの ID。")
  @format("uuid")
  scalar CategoryId extends string;

  @doc("在庫 (サロンの、商品 1 つの 1 ロットの在庫) の ID。")
  @format("uuid")
  scalar InventoryId extends string;

  @doc("商品 (店販品と、施術で使う商材) の ID。")
  @format("uuid")
  scalar ProductId extends string;

  @doc("在庫の移動の記録の ID。")
  @format("uuid")
  scalar InventoryTransactionId extends string;

  @doc("在庫アラートを確認した記録の ID。")
  @format("uuid")
  scalar InventoryAlertAcknowledgementId extends string;

  @doc("発注の ID。")
  @format("uuid")
  scalar OrderId extends string;

  @doc("決済取引 (売上に対する 1 回の支払い) の ID。")
  @format("uuid")
  scalar PaymentId extends string;

  @doc("売上 (1 回の来店の会計) の ID。")
  @format("uuid")
  scalar SaleId extends string;

  @doc("サロンの支払い方法の ID。")
  @format("uuid")
  scalar PaymentMethodId extends string;

  @doc("施術記録の ID。")
  @format("uuid")
  scalar TreatmentRecordId extends string;

  @doc("施術記録の写真の ID。")
  @format("uuid")
  scalar TreatmentPhotoId extends string;

  @doc("カルテの ID。")
  @format("uuid")
  scalar MedicalChartId extends string;

  @doc("顧客のアレルギーの ID。")
  @format("uuid")
  scalar CustomerAllergyId extends string;

  @doc("顧客の版の ID。")
  @format("uuid")
  scalar CustomerVersionId extends string;

  @doc("顧客のデータの削除の依頼の ID。")
  @format("uuid")
  scalar CustomerDeletionRequestId extends string;

  @doc("添付ファイルの ID。")
  @format("uuid")
  scalar AttachmentId extends string;

  @doc("ポイントの増減の記録の ID。")
  @format("uuid")
  scalar PointTransactionId extends string;

  @doc("""
    曜日区分 - 営業日やスケジュール管理で使用される曜日の定義
    
    monday: 月曜日
    tuesday: 火曜日
    wednesday: 水曜日
    thursday: 木曜日
    friday: 金曜日
    saturday: 土曜日
    sunday: 日曜日
    """)
  enum DayOfWeekType {
    monday,
    tuesday,
    wednesday,
    thursday,
    friday,
    saturday,
    sunday,
  }

  @doc("""
    スタッフレベル区分 - スタッフの技術レベルや経験を表す階層
    
    junior: ジュニア - 新人・見習いレベル、基本的な施術が可能
    stylist: スタイリスト - 標準レベル、一般的な施術が可能
    senior: シニア - 上級レベル、高度な技術と経験を保有
    expert: エキスパート - 専門家レベル、特殊技術や指導が可能
    director: ディレクター - 管理職レベル、サロンの技術的な指導を担当
    """)
  enum StaffLevelType {
    junior,
    stylist,
    senior,
    expert,
    director,
  }

  @doc("""
    サービスカテゴリー区分 - サロンで提供される主要なサービスカテゴリーの定義
    
    cut: カット - ヘアカット、トリミング等の切断系サービス
    color: カラー - ヘアカラー、ハイライト等の染色系サービス
    perm: パーマ - パーマネント、デジタルパーマ等のウェーブ形成サービス
    treatment: トリートメント - ヘアトリートメント、ヘアケア等の補修・改善サービス
    spa: スパ - ヘッドスパ、リラクゼーション等の癒し系サービス
    styling: スタイリング - セット、アレンジ等のスタイリングサービス
    extension: エクステンション - ヘアエクステ、増毛等の毛髪追加サービス
    other: その他 - 上記カテゴリーに分類されないサービス
    """)
  enum ServiceCategoryType {
    cut,
    color,
    perm,
    treatment,
    spa,
    styling,
    extension,
    other,
  }

  @doc("""
    発注ステータス区分 - 発注の進み具合を表す区分
    
    draft: 下書き - 発注の内容を作っている状態
    pending: 承認待ち - 発注の内容が決まり、承認を待っている状態
    approved: 承認済み - 発注が承認された状態。仕入先には、まだ発注していない
    ordered: 発注済み - 仕入先に発注した状態
    shipped: 出荷済み - 仕入先が商品を出荷した状態
    delivered: 納品済み - 入荷を記録した状態
    cancelled: 取り消し - 発注を取り消した状態
    """)
  enum OrderStatusType {
    draft,
    pending,
    approved,
    ordered,
    shipped,
    delivered,
    cancelled,
  }

  @doc("""
    性別区分 - 顧客の性別を表す区分（多様性に配慮した選択肢を含む）
    
    male: 男性
    female: 女性
    other: その他 - 男性・女性以外の性自認を持つ方
    prefer_not_to_say: 回答しない - 性別の回答を希望しない方
    """)
  enum CustomerGenderType {
    male,
    female,
    other,
    prefer_not_to_say,
  }

  @doc("""
    施術タイプ区分 - サロンで提供される具体的な施術の種類
    
    cut: カット - ヘアカット、レイヤーカット等の切断技術
    color: カラー - ヘアカラー、白髪染め、ハイライト等の染色技術
    perm: パーマ - コールドパーマ、デジタルパーマ等のウェーブ技術
    treatment: トリートメント - ダメージケア、栄養補給等の毛髪改善技術
    head_spa: ヘッドスパ - 頭皮マッサージ、スカルプケア等の頭皮ケア技術
    styling: スタイリング - セット、アレンジ等のスタイリング技術
    extension: エクステンション - ヘアエクステ、増毛等の毛髪追加技術
    nail: ネイル - マニキュア、ジェルネイル等の爪装飾技術
    eyelash: まつげ - まつげエクステ、まつげパーマ等のまつげ装飾技術
    other: その他 - 上記に分類されない施術
    """)
  enum TreatmentType {
    cut,
    color,
    perm,
    treatment,
    head_spa,
    styling,
    extension,
    nail,
    eyelash,
    other,
  }

  @doc("特定の日付の営業時間（営業日カレンダーの1日分）を表すモデル。時刻は、サロンのtimezoneでの時刻。")
  model OpeningHours {
    @doc("dateの曜日。dateと一致している必要がある")
    dayOfWeek: DayOfWeekType;

    @doc("日付。1900-01-01 から 2999-12-31 まで")
    date: plainDate;

    @doc("開店時刻。HH:mm:ss形式で返す（指定時はHH:mmも可）。終日休業の場合はnull。時刻がある日は、isHolidayがtrueでも、その時刻のあいだ営業する")
    @pattern("^([01][0-9]|2[0-3]):[0-5][0-9](:[0-5][0-9])?$")
    openTime: string | null;

    @doc("閉店時刻。HH:mm:ss形式で返す（指定時はHH:mmも可）。終日休業の場合はnull")
    @pattern("^([01][0-9]|2[0-3]):[0-5][0-9](:[0-5][0-9])?$")
    closeTime: string | null;

    @doc("祝日・休業日かどうかを示すフラグ。trueのときだけ、開店時刻と閉店時刻を省いて終日休業にできる。時刻を指定した場合は、祝日の営業を表す")
    isHoliday: boolean;

    @doc("祝日名称や社内呼称など、祝日・休業日の理由。空白だけの文字列は指定できない。通常営業日または理由不要の場合はnull")
    @minLength(1)
    @maxLength(100)
    holidayName: string | null;

    @doc("備考や注意事項。空白だけの文字列は指定できない。特記事項がない場合はnull")
    @minLength(1)
    notes: string | null;
  }

  @doc("期間指定や有効期間に利用する共通レンジ型。")
  model DateRange {
    @doc("期間の開始日時。")
    startDate: utcDateTime;

    @doc("期間の終了日時。")
    endDate: utcDateTime;
  }

  @doc("営業時間や休憩時間を表現する単一の時間帯スロット。")
  model TimeSlot {
    @doc("開始時刻（HH:mm形式、24時間表記）。")
    startTime: string;

    @doc("終了時刻（HH:mm形式、24時間表記）。")
    endTime: string;
  }

  @doc("曜日単位で管理する営業スケジュール設定。時刻は、サロンのtimezoneでの時刻。")
  model BusinessHours {
    @doc("設定の対象となる曜日。")
    dayOfWeek: DayOfWeekType;

    @doc("営業時間帯の一覧。複数設定で分割営業に対応。")
    operatingSlots: TimeSlot[];

    @doc("休憩時間や中断時間帯の一覧。休憩がない場合はnull")
    breakSlots: TimeSlot[] | null;

    @doc("当該曜日を休業扱いとする場合のフラグ。既定値はfalse。")
    isClosed: boolean = false;

    @doc("季節営業などの適用期間。通年有効の場合はnull")
    effectivePeriod: DateRange | null;
  }
}
