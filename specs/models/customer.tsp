import "@typespec/http";
import "./_shared/common.tsp";
import "./_shared/common-api-patterns.tsp";
import "./auth.tsp";
import "./booking.tsp";
import "./payment.tsp";
import "./review.tsp";
import "./treatment.tsp";

using TypeSpec.Http;
using BeautySalon.Models;

namespace BeautySalon.Models {
  // ============================================================================
  // Enums
  // ============================================================================

  @doc("""
    会員ランク区分 - 顧客の会員ランク。サロンが、顧客の登録と更新で決める値で、システムは、ランクによって割引や特典を付けず、ポイントや利用額でランクを変えない
    
    regular: 一般会員 - 基本ランク
    silver: シルバー会員 - 中級ランク
    gold: ゴールド会員 - 上級ランク
    platinum: プラチナ会員 - 最上級ランク
    vip: VIP会員 - 特別会員
    """)
  enum MembershipTierType {
    regular,
    silver,
    gold,
    platinum,
    vip,
  }

  @doc("""
    顧客ステータス区分 - サロンが、顧客の登録と更新で決める、顧客の状態。inactive と blacklisted の顧客は、自分では予約を入れられず、自分の予約の日時も変えられない(自分の予約を読むことと、キャンセルすることはできる)。サロンが予約台帳に入れる予約は、妨げない
    
    active: アクティブ - 通常の顧客
    inactive: 休眠中 - 長期間利用のない顧客
    vip: VIP - 特別な対応が必要な重要顧客
    blacklisted: ブラックリスト - サロンが、本人からの予約を受けないことにした顧客
    """)
  enum CustomerStatusType {
    active,
    inactive,
    vip,
    blacklisted,
  }

  @doc("""
    髪質タイプ区分 - 顧客の髪のクセや形状を分類、適切な施術提案に使用
    
    straight: ストレート - 直毛、クセがほとんどない髪質
    wavy: ウェービー - 緩やかな波状、S字カーブの髪質
    curly: カーリー - 明確なカール、螺旋状の髪質
    coily: コイリー - 非常に細かいカール、ジグザグ状の髪質
    """)
  enum HairType {
    straight,
    wavy,
    curly,
    coily,
  }

  @doc("""
    髪の太さ区分 - 髪の毛一本の太さを分類、カットやスタイリングの参考に使用
    
    thin: 細毛 - 柔らかく細い髪、ボリュームが出にくい
    medium: 普通毛 - 平均的な太さの髪、扱いやすい
    thick: 太毛 - しっかりとした太い髪、ボリュームが出やすい
    """)
  enum HairThicknessType {
    thin,
    medium,
    thick,
  }

  @doc("""
    頭皮状態区分 - 頭皮の状態を分類、適切なケア方法の選択に使用
    
    normal: 正常 - 健康的な頭皮状態、特別なケア不要
    dry: 乾燥 - 乾燥しやすい頭皮、保湿ケアが必要
    oily: 脂性 - 皮脂分泌が多い頭皮、洗浄力のあるケアが必要
    sensitive: 敏感 - 刺激に弱い頭皮、低刺激の製品使用が必要
    dandruff: フケ - フケが出やすい頭皮、フケ対策のケアが必要
    """)
  enum ScalpConditionType {
    normal,
    dry,
    oily,
    sensitive,
    dandruff,
  }

  @doc("""
    顧客統合時の競合解決方針区分 - 2件の顧客レコードの両方が値を持ち、その値が異なる項目をどちらに合わせるか。片方だけが値を持つ項目(もう片方が null、タグは空の一覧)は、この区分に関わらず、値を持つほうの値を使う
    
    keep_primary: メイン優先 - 統合後も残す顧客(primaryCustomerId)の値を使う
    keep_secondary: サブ優先 - 統合して削除する顧客(secondaryCustomerId)の値を使う
    keep_newest: 新しい方優先 - updatedAt が新しい顧客の値を使う。同じ時刻ならメインの値
    """)
  enum CustomerMergeConflictResolutionType {
    keep_primary,
    keep_secondary,
    keep_newest,
  }

  @doc("""
    顧客の版の操作区分 - 版を作った、顧客台帳への書き込みの種類
    
    baseline: 記録の開始 - 版を記録する前からいた顧客の、記録を始めた時点の値。変更者はない
    create: 登録 - 顧客を登録した(一括登録、顧客本人のプロフィールの作成を含む)
    update: 更新 - 台帳の項目を変えた(一括更新、顧客本人のプロフィールの更新、プロフィールの作成で台帳の顧客を引き継いだときを含む)
    delete: 削除 - 顧客を削除した(一括削除を含む)
    restore: 復元 - 削除した顧客を台帳に戻した
    merge: 統合 - 2人の顧客を1人にまとめた。残した顧客(メイン)の版は統合後の値、統合して削除した顧客(サブ)の版は削除したときの値。紹介元がサブからメインに変わった顧客にも、この版ができる
    erase: 消去 - データの削除の依頼を実行し、個人を特定できる項目を消した。それまでの版はすべて消し、消去したあとの値のこの版だけを残す
    """)
  enum CustomerVersionOperationType {
    baseline,
    create,
    update,
    delete,
    restore,
    merge,
    erase,
  }

  @doc("""
    顧客のデータの削除の依頼の状態
    pending: 進行中 - 受け付けて、まだ実行も取り消しもしていない。1人の顧客に1件まで
    cancelled: 取り消し - 実行する前に取り消した
    completed: 完了 - 実行し、顧客のデータを消去した
    """)
  enum CustomerDeletionRequestStatusType {
    pending,
    cancelled,
    completed,
  }

  // ============================================================================
  // Customers (customers)
  // ============================================================================

  @doc("""
    顧客の基本的な好み - 好みのサービスの種類とメモ。
    指名を希望するスタッフや希望する時間帯は、これとは別の、顧客の好み設定(CustomerPreferencesResponse)が持つ
    """)
  model CustomerBasicPreferences {
    @doc("希望するサービスの種類(サービスカテゴリ)の一覧。同じ種類は繰り返せない。希望がない場合は空配列")
    preferredServices: ServiceCategoryType[];

    @doc("好みや要望に関する備考。空白だけの文字列は指定できない。特記事項がない場合はnull")
    notes: string | null;
  }

  @doc("""
    顧客レスポンス - 顧客台帳の顧客。スタッフ専用の項目(internalNotes など)を含むので、顧客本人には返さない。
    来店回数と来店日は予約が、ポイントはポイントの取引が決め、リクエストでは変更できない
    """)
  model CustomerResponse {
    @doc("顧客を一意に識別するID。システム内で重複しない識別子")
    id: CustomerId;

    @doc("この顧客をプロフィールにしているログインアカウントのID。本人がプロフィールを作成したとき(台帳の顧客を引き継いだときを含む)に決まり、顧客の登録と更新では変更できない。どのアカウントのプロフィールでもない顧客はnull")
    userId: UserId | null;

    @doc("名")
    firstName: string;

    @doc("姓")
    lastName: string;

    @doc("名のカナ表記。未登録の場合はnull")
    firstNameKana: string | null;

    @doc("姓のカナ表記。未登録の場合はnull")
    lastNameKana: string | null;

    @doc("主要連絡先として利用するメールアドレス。小文字で保存され、削除されていない顧客の間で一意。削除した顧客のメールアドレスは、同じ人がもう一度登録できるように、別の顧客が使える")
    email: string;

    @doc("主要連絡先として利用する電話番号。数字、空白、-、+、(、) で書き、数字は10桁以上")
    phoneNumber: string;

    @doc("緊急連絡用などの予備電話番号。書き方は phoneNumber と同じ。未登録の場合はnull")
    alternativePhone: string | null;

    @doc("郵便番号。未登録の場合はnull")
    postalCode: string | null;

    @doc("都道府県名。未登録の場合はnull")
    prefecture: string | null;

    @doc("市区町村名。未登録の場合はnull")
    city: string | null;

    @doc("町名・番地。未登録の場合はnull")
    address: string | null;

    @doc("建物名・部屋番号。未登録の場合はnull")
    building: string | null;

    @doc("生年月日。未登録または非公開の場合はnull")
    birthDate: plainDate | null;

    @doc("顧客の性別。未登録または非公開の場合はnull")
    gender: CustomerGenderType | null;

    @doc("職業。未登録の場合はnull")
    occupation: string | null;

    @doc("会員ランク。顧客の現在のメンバーシップレベル")
    membershipTier: MembershipTierType;

    @doc("現在のロイヤルティポイント。ポイント取引の結果として更新され、リクエストでは変更できない")
    loyaltyPoints: int32;

    @doc("顧客の好みや要望。未設定の場合はnull")
    preferences: CustomerBasicPreferences | null;

    @doc("顧客に関する備考。メモがない場合はnull")
    notes: string | null;

    @doc("スタッフ専用の内部メモ。顧客本人に見せることを想定しない情報。メモがない場合はnull")
    internalNotes: string | null;

    @doc("分類用タグ。顧客をグループ化するためのラベル。タグがない場合は空配列")
    tags: string[];

    @doc("紹介元顧客ID。登録や更新の時点の事実として保存するので、紹介元の顧客があとで削除されても値は残る。2人が互いを紹介元にするような循環は確かめない。紹介ではない場合はnull")
    referredBy: CustomerId | null;

    @doc("この顧客が他の顧客を紹介するときに使う紹介コード。削除された顧客を含む、すべての顧客の間で一意。人に配ったあとも出回るので、顧客を削除しても、別の顧客には使えない。未発行の場合はnull")
    referralCode: string | null;

    @doc("マーケティング配信を許可するかどうか")
    allowMarketing: boolean;

    @doc("SMSでの連絡を許可するかどうか")
    allowSms: boolean;

    @doc("メールでの連絡を許可するかどうか")
    allowEmail: boolean;

    @doc("初回来店日。完了(completed)した予約の来店日のうち最も早い日。来店がない場合はnull")
    firstVisitDate: plainDate | null;

    @doc("最終来店日。完了(completed)した予約の来店日のうち最も遅い日。来店がない場合はnull")
    lastVisitDate: plainDate | null;

    @doc("総来店回数。完了(completed)した予約の数。どのサロンの予約も数える")
    visitCount: int32;

    @doc("無断キャンセル回数。顧客が来店しなかった(no_show)予約の数。どのサロンの予約も数える")
    noShowCount: int32;

    @doc("キャンセル回数。キャンセル(cancelled)された予約の数。どのサロンの予約も数える")
    cancellationCount: int32;

    @doc("アクティブな顧客かどうか。customerStatus とは独立した値。false の顧客は、customerStatus が inactive・blacklisted の顧客と同じく、自分では予約を入れられない")
    isActive: boolean;

    @doc("髪質タイプ。髪のクセや形状の分類。未登録の場合はnull")
    hairType: HairType | null;

    @doc("髪の太さ。一本あたりの毛髪の太さ。未登録の場合はnull")
    hairThickness: HairThicknessType | null;

    @doc("頭皮の状態。健康状態やケア必要性の分類。未登録の場合はnull")
    scalpCondition: ScalpConditionType | null;

    @doc("顧客ステータス")
    customerStatus: CustomerStatusType;

    @doc("レコード作成日時(顧客の登録日時)")
    createdAt: utcDateTime;

    @doc("レコード最終更新日時")
    updatedAt: utcDateTime;
  }

  @doc("""
    顧客新規登録リクエスト - ログインアカウントとの紐づけ(userId)と、予約やポイントの取引が決める値(来店回数、来店日、ポイント)は指定できない。
    文字列は、タグの1つずつも含めて、空白だけにできない
    """)
  model CustomerCreateRequest {
    @doc("名")
    @minLength(1)
    @maxLength(100)
    firstName: string;

    @doc("姓")
    @minLength(1)
    @maxLength(100)
    lastName: string;

    @doc("名のカナ表記。未登録の場合はnull")
    @maxLength(100)
    firstNameKana: string | null;

    @doc("姓のカナ表記。未登録の場合はnull")
    @maxLength(100)
    lastNameKana: string | null;

    @doc("主要連絡先として利用するメールアドレス。小文字にそろえて保存する。削除されていない顧客の間で一意")
    @maxLength(255)
    email: string;

    @doc("主要連絡先として利用する電話番号。数字、空白、-、+、(、) で書き、数字は10桁以上")
    @maxLength(20)
    phoneNumber: string;

    @doc("緊急連絡用などの予備電話番号。書き方は phoneNumber と同じ。未登録の場合はnull")
    @maxLength(20)
    alternativePhone: string | null;

    @doc("郵便番号。未登録の場合はnull")
    @maxLength(10)
    postalCode: string | null;

    @doc("都道府県名。未登録の場合はnull")
    @maxLength(50)
    prefecture: string | null;

    @doc("市区町村名。未登録の場合はnull")
    @maxLength(100)
    city: string | null;

    @doc("町名・番地。未登録の場合はnull")
    @maxLength(255)
    address: string | null;

    @doc("建物名・部屋番号。未登録の場合はnull")
    @maxLength(255)
    building: string | null;

    @doc("生年月日。今日より後の日付は指定できない。日付はタイムゾーンを持たないため、どのタイムゾーンの今日も指定できるように、UTC の今日の翌日までを受け付ける。未登録の場合はnull")
    birthDate: plainDate | null;

    @doc("顧客の性別。未登録または非公開の場合はnull")
    gender: CustomerGenderType | null;

    @doc("職業。未登録の場合はnull")
    @maxLength(100)
    occupation: string | null;

    @doc("会員ランク。顧客の現在のメンバーシップレベル")
    membershipTier: MembershipTierType;

    @doc("顧客の好みや要望。未設定の場合はnull")
    preferences: CustomerBasicPreferences | null;

    @doc("顧客に関する備考。メモがない場合はnull")
    notes: string | null;

    @doc("スタッフ専用の内部メモ。顧客本人に見せることを想定しない情報。メモがない場合はnull")
    internalNotes: string | null;

    @doc("分類用タグ。顧客をグループ化するためのラベル。同じタグは繰り返せない。タグがない場合は空配列")
    tags: string[];

    @doc("紹介元顧客ID。削除されていない顧客を指定する。紹介ではない場合はnull")
    referredBy: CustomerId | null;

    @doc("この顧客が他の顧客を紹介するときに使う紹介コード。削除済みを含むすべての顧客の間で一意。未発行の場合はnull")
    @maxLength(50)
    referralCode: string | null;

    @doc("マーケティング配信を許可するかどうか")
    allowMarketing: boolean;

    @doc("SMSでの連絡を許可するかどうか")
    allowSms: boolean;

    @doc("メールでの連絡を許可するかどうか")
    allowEmail: boolean;

    @doc("アクティブな顧客かどうか")
    isActive: boolean;

    @doc("髪質タイプ。髪のクセや形状の分類。未登録の場合はnull")
    hairType: HairType | null;

    @doc("髪の太さ。一本あたりの毛髪の太さ。未登録の場合はnull")
    hairThickness: HairThicknessType | null;

    @doc("頭皮の状態。健康状態やケア必要性の分類。未登録の場合はnull")
    scalpCondition: ScalpConditionType | null;

    @doc("顧客ステータス")
    customerStatus: CustomerStatusType;
  }

  @doc("""
    顧客部分更新リクエスト - ログインアカウントとの紐づけ(userId)と、予約やポイントの取引が決める値(来店回数、来店日、ポイント)は変更できない。
    文字列は、タグの1つずつも含めて、空白だけにできない
    """)
  model CustomerUpdateRequest {
    @doc("名")
    @minLength(1)
    @maxLength(100)
    firstName?: string;

    @doc("姓")
    @minLength(1)
    @maxLength(100)
    lastName?: string;

    @doc("名のカナ表記。nullでクリア")
    @maxLength(100)
    firstNameKana?: string | null;

    @doc("姓のカナ表記。nullでクリア")
    @maxLength(100)
    lastNameKana?: string | null;

    @doc("主要連絡先として利用するメールアドレス。小文字にそろえて保存する。削除されていない顧客の間で一意")
    @maxLength(255)
    email?: string;

    @doc("主要連絡先として利用する電話番号。数字、空白、-、+、(、) で書き、数字は10桁以上")
    @maxLength(20)
    phoneNumber?: string;

    @doc("緊急連絡用などの予備電話番号。書き方は phoneNumber と同じ。nullでクリア")
    @maxLength(20)
    alternativePhone?: string | null;

    @doc("郵便番号。nullでクリア")
    @maxLength(10)
    postalCode?: string | null;

    @doc("都道府県名。nullでクリア")
    @maxLength(50)
    prefecture?: string | null;

    @doc("市区町村名。nullでクリア")
    @maxLength(100)
    city?: string | null;

    @doc("町名・番地。nullでクリア")
    @maxLength(255)
    address?: string | null;

    @doc("建物名・部屋番号。nullでクリア")
    @maxLength(255)
    building?: string | null;

    @doc("生年月日。今日より後の日付は指定できない(UTC の今日の翌日までを受け付ける)。nullでクリア")
    birthDate?: plainDate | null;

    @doc("顧客の性別。nullでクリア")
    gender?: CustomerGenderType | null;

    @doc("職業。nullでクリア")
    @maxLength(100)
    occupation?: string | null;

    @doc("会員ランク。顧客の現在のメンバーシップレベル")
    membershipTier?: MembershipTierType;

    @doc("顧客の好みや要望。指定すると丸ごと置き換える。nullでクリア")
    preferences?: CustomerBasicPreferences | null;

    @doc("顧客に関する備考。nullでクリア")
    notes?: string | null;

    @doc("スタッフ専用の内部メモ。顧客本人に見せることを想定しない情報。nullでクリア")
    internalNotes?: string | null;

    @doc("分類用タグ。指定するとタグの一覧を丸ごと置き換える。同じタグは繰り返せない。空配列でクリア")
    tags?: string[];

    @doc("紹介元顧客ID。削除されていない、この顧客以外の顧客を指定する。nullでクリア")
    referredBy?: CustomerId | null;

    @doc("この顧客が他の顧客を紹介するときに使う紹介コード。削除済みを含むすべての顧客の間で一意。nullでクリア")
    @maxLength(50)
    referralCode?: string | null;

    @doc("マーケティング配信を許可するかどうか")
    allowMarketing?: boolean;

    @doc("SMSでの連絡を許可するかどうか")
    allowSms?: boolean;

    @doc("メールでの連絡を許可するかどうか")
    allowEmail?: boolean;

    @doc("アクティブな顧客かどうか")
    isActive?: boolean;

    @doc("髪質タイプ。髪のクセや形状の分類。nullでクリア")
    hairType?: HairType | null;

    @doc("髪の太さ。一本あたりの毛髪の太さ。nullでクリア")
    hairThickness?: HairThicknessType | null;

    @doc("頭皮の状態。健康状態やケア必要性の分類。nullでクリア")
    scalpCondition?: ScalpConditionType | null;

    @doc("顧客ステータス")
    customerStatus?: CustomerStatusType;
  }

  @doc("顧客一覧・検索リクエスト - 絞り込み条件とページネーションを指定する。並びと日時の比べ方は list に書く")
  model CustomerSearchRequest {
    @query
    @doc("1ページあたりの取得件数上限")
    @minValue(1)
    @maxValue(100)
    limit?: int32 = 20;

    @query
    @doc("取得開始位置を示すカーソル")
    cursor?: string;

    @query
    @doc("顧客名(姓・名とそのカナ表記)、メールアドレスに対する部分一致キーワード(大文字小文字を区別しない)。% と _ は、ただの文字として比べる。数字・空白・-+()だけでできていて数字を含むキーワードは、数字だけを取り出して、電話番号(phoneNumber)の数字の並びとも比べる。090-1234、090 1234 5678、09012345678 は、どれも 090-1234-5678 の顧客に一致する。国際表記(+81-90-…)と国内表記(090-…)の違いは吸収しない")
    @minLength(1)
    @maxLength(100)
    search?: string;

    @query(#{ explode: true })
    @doc("タグによる絞り込み。指定したタグをすべて持つ顧客に一致する。タグは、大文字と小文字も含めて、全体が同じものだけが一致する")
    tags?: string[];

    @query
    @doc("登録日時(createdAt)の下限による絞り込み。この日時以降に登録された顧客に一致する。UTC の日付で 1900-01-01 から 2999-12-31 まで")
    registeredFrom?: utcDateTime;

    @query
    @doc("登録日時(createdAt)の上限による絞り込み。この日時以前に登録された顧客に一致する。registeredFromより前の日時は指定できない。UTC の日付で 1900-01-01 から 2999-12-31 まで")
    registeredTo?: utcDateTime;

    @query
    @doc("顧客ステータスによる絞り込み(完全一致)")
    customerStatus?: CustomerStatusType;

    @query
    @doc("会員ランクによる絞り込み(完全一致)")
    membershipTier?: MembershipTierType;
  }

  // ============================================================================
  // The customer's own profile (customers, as the customer sees it)
  // ============================================================================

  @doc("""
    顧客本人のプロフィールのレスポンス - 顧客台帳の顧客のうち、本人に見せる項目だけを返す。
    スタッフ用の項目(internalNotes、notes、tags、customerStatus、isActive、referredBy、
    noShowCount、cancellationCount)と userId は含まない。台帳に項目が増えても、ここに加えるまでは、本人には見せない
    """)
  model CustomerProfileResponse {
    @doc("顧客を一意に識別するID")
    id: CustomerId;

    @doc("名")
    @minLength(1)
    @maxLength(100)
    firstName: string;

    @doc("姓")
    @minLength(1)
    @maxLength(100)
    lastName: string;

    @doc("名のカナ表記。未登録の場合はnull")
    @maxLength(100)
    firstNameKana: string | null;

    @doc("姓のカナ表記。未登録の場合はnull")
    @maxLength(100)
    lastNameKana: string | null;

    @doc("メールアドレス。プロフィールを作成したときは、アカウントのメールアドレス。そのあとは台帳の値で、スタッフが台帳で変えると、その値になる(アカウントのメールアドレスは変わらない)。プロフィールからは変更できない")
    @maxLength(255)
    email: string;

    @doc("主要連絡先として利用する電話番号。数字、空白、-、+、(、) で書き、数字は10桁以上")
    @maxLength(20)
    phoneNumber: string;

    @doc("緊急連絡用などの予備電話番号。書き方は phoneNumber と同じ。未登録の場合はnull")
    @maxLength(20)
    alternativePhone: string | null;

    @doc("郵便番号。未登録の場合はnull")
    @maxLength(10)
    postalCode: string | null;

    @doc("都道府県名。未登録の場合はnull")
    @maxLength(50)
    prefecture: string | null;

    @doc("市区町村名。未登録の場合はnull")
    @maxLength(100)
    city: string | null;

    @doc("町名・番地。未登録の場合はnull")
    @maxLength(255)
    address: string | null;

    @doc("建物名・部屋番号。未登録の場合はnull")
    @maxLength(255)
    building: string | null;

    @doc("生年月日。未登録の場合はnull")
    birthDate: plainDate | null;

    @doc("性別。未登録または非公開の場合はnull")
    gender: CustomerGenderType | null;

    @doc("職業。未登録の場合はnull")
    @maxLength(100)
    occupation: string | null;

    @doc("会員ランク。本人は変更できない")
    membershipTier: MembershipTierType;

    @doc("現在のロイヤルティポイント")
    loyaltyPoints: int32;

    @doc("好みや要望。未設定の場合はnull")
    preferences: CustomerBasicPreferences | null;

    @doc("ほかの人を紹介するときに使う紹介コード。未発行の場合はnull")
    @maxLength(50)
    referralCode: string | null;

    @doc("初回来店日。完了(completed)した予約の来店日のうち最も早い日。来店がない場合はnull")
    firstVisitDate: plainDate | null;

    @doc("最終来店日。完了(completed)した予約の来店日のうち最も遅い日。来店がない場合はnull")
    lastVisitDate: plainDate | null;

    @doc("総来店回数。完了(completed)した予約の数")
    visitCount: int32;

    @doc("マーケティング配信を許可するかどうか")
    allowMarketing: boolean;

    @doc("SMSでの連絡を許可するかどうか")
    allowSms: boolean;

    @doc("メールでの連絡を許可するかどうか")
    allowEmail: boolean;

    @doc("髪質タイプ。サロンが記録する。未登録の場合はnull")
    hairType: HairType | null;

    @doc("髪の太さ。サロンが記録する。未登録の場合はnull")
    hairThickness: HairThicknessType | null;

    @doc("頭皮の状態。サロンが記録する。未登録の場合はnull")
    scalpCondition: ScalpConditionType | null;

    @doc("レコード作成日時(顧客の登録日時)")
    createdAt: utcDateTime;

    @doc("レコード最終更新日時")
    updatedAt: utcDateTime;
  }

  @doc("""
    顧客本人のプロフィールの作成リクエスト - ログインしているアカウントの、台帳の顧客を作る。
    メールアドレスはアカウントのものを使うので、リクエストには含めない。
    会員ランク、ポイント、スタッフ用の項目は指定できない。項目の規則は、台帳の顧客の登録(CustomerCreateRequest)と同じ
    """)
  model CustomerProfileCreateRequest {
    @doc("名")
    @minLength(1)
    @maxLength(100)
    firstName: string;

    @doc("姓")
    @minLength(1)
    @maxLength(100)
    lastName: string;

    @doc("名のカナ表記。未登録の場合はnull")
    @maxLength(100)
    firstNameKana: string | null;

    @doc("姓のカナ表記。未登録の場合はnull")
    @maxLength(100)
    lastNameKana: string | null;

    @doc("主要連絡先として利用する電話番号。数字、空白、-、+、(、) で書き、数字は10桁以上")
    @maxLength(20)
    phoneNumber: string;

    @doc("緊急連絡用などの予備電話番号。書き方は phoneNumber と同じ。未登録の場合はnull")
    @maxLength(20)
    alternativePhone: string | null;

    @doc("郵便番号。未登録の場合はnull")
    @maxLength(10)
    postalCode: string | null;

    @doc("都道府県名。未登録の場合はnull")
    @maxLength(50)
    prefecture: string | null;

    @doc("市区町村名。未登録の場合はnull")
    @maxLength(100)
    city: string | null;

    @doc("町名・番地。未登録の場合はnull")
    @maxLength(255)
    address: string | null;

    @doc("建物名・部屋番号。未登録の場合はnull")
    @maxLength(255)
    building: string | null;

    @doc("生年月日。今日より後の日付は指定できない(UTC の今日の翌日までを受け付ける)。未登録の場合はnull")
    birthDate: plainDate | null;

    @doc("性別。未登録または非公開の場合はnull")
    gender: CustomerGenderType | null;

    @doc("職業。未登録の場合はnull")
    @maxLength(100)
    occupation: string | null;

    @doc("好みや要望。未設定の場合はnull")
    preferences: CustomerBasicPreferences | null;

    @doc("マーケティング配信を許可するかどうか")
    allowMarketing: boolean;

    @doc("SMSでの連絡を許可するかどうか")
    allowSms: boolean;

    @doc("メールでの連絡を許可するかどうか")
    allowEmail: boolean;
  }

  @doc("""
    顧客本人のプロフィールの部分更新リクエスト - メールアドレス、会員ランク、ポイント、スタッフ用の項目は変更できない。
    項目の規則は、台帳の顧客の更新(CustomerUpdateRequest)と同じ
    """)
  model CustomerProfileUpdateRequest {
    @doc("名")
    @minLength(1)
    @maxLength(100)
    firstName?: string;

    @doc("姓")
    @minLength(1)
    @maxLength(100)
    lastName?: string;

    @doc("名のカナ表記。未登録の場合はnull")
    @maxLength(100)
    firstNameKana?: string | null;

    @doc("姓のカナ表記。未登録の場合はnull")
    @maxLength(100)
    lastNameKana?: string | null;

    @doc("主要連絡先として利用する電話番号。数字、空白、-、+、(、) で書き、数字は10桁以上")
    @maxLength(20)
    phoneNumber?: string;

    @doc("緊急連絡用などの予備電話番号。書き方は phoneNumber と同じ。未登録の場合はnull")
    @maxLength(20)
    alternativePhone?: string | null;

    @doc("郵便番号。未登録の場合はnull")
    @maxLength(10)
    postalCode?: string | null;

    @doc("都道府県名。未登録の場合はnull")
    @maxLength(50)
    prefecture?: string | null;

    @doc("市区町村名。未登録の場合はnull")
    @maxLength(100)
    city?: string | null;

    @doc("町名・番地。未登録の場合はnull")
    @maxLength(255)
    address?: string | null;

    @doc("建物名・部屋番号。未登録の場合はnull")
    @maxLength(255)
    building?: string | null;

    @doc("生年月日。今日より後の日付は指定できない(UTC の今日の翌日までを受け付ける)。未登録の場合はnull")
    birthDate?: plainDate | null;

    @doc("性別。未登録または非公開の場合はnull")
    gender?: CustomerGenderType | null;

    @doc("職業。未登録の場合はnull")
    @maxLength(100)
    occupation?: string | null;

    @doc("好みや要望。未設定の場合はnull")
    preferences?: CustomerBasicPreferences | null;

    @doc("マーケティング配信を許可するかどうか")
    allowMarketing?: boolean;

    @doc("SMSでの連絡を許可するかどうか")
    allowSms?: boolean;

    @doc("メールでの連絡を許可するかどうか")
    allowEmail?: boolean;
  }

  // ============================================================================
  // Customer preferences (customer_preferences)
  // ============================================================================

  @doc("スタイルの好み - 一覧は null にならない。1つもない場合は空配列")
  model StylePreference {
    @doc("希望の髪の長さ。特に希望がない場合はnull。空白だけの文字列は指定できない")
    preferredLength: string | null;

    @doc("希望のカラーの一覧。希望がない場合は空配列。空白だけの要素と、同じ要素の繰り返しは指定できない")
    preferredColors: string[];

    @doc("避けたいスタイルの一覧。ない場合は空配列。空白だけの要素と、同じ要素の繰り返しは指定できない")
    avoidStyles: string[];

    @doc("参考画像のURL(http または https、500文字まで)の一覧。ない場合は空配列。同じURLの繰り返しは指定できない")
    inspirationImages: string[];
  }

  @doc("""
    顧客の好み設定レスポンス - 予約や接客のときに参考にする、顧客の希望。顧客ごとに1つで、スタッフ専用の項目はなく、台帳と顧客本人に同じものを返す。
    何も設定していない顧客の好み設定は、一覧が空配列で、ほかは null。一覧は null にならない
    """)
  model CustomerPreferencesResponse {
    @doc("指名を希望するスタッフのID。指名がない場合はnull。保存したあとで削除されたスタッフのIDも、そのまま返す")
    preferredStaffId: StaffId | null;

    @doc("希望する時間帯の一覧。時間帯は曜日を持たず、どの日でもこの時間帯がよい、という意味。希望がない場合は空配列")
    preferredTimeSlots: TimeSlot[];

    @doc("避けたいスタッフのIDの一覧。ない場合は空配列。保存したあとで削除されたスタッフのIDも、そのまま返す")
    avoidStaffIds: StaffId[];

    @doc("スタイルの好み。設定がない場合はnull")
    stylePreferences: StylePreference | null;

    @doc("会話の多さなど、接客時のコミュニケーションの好み。特に希望がない場合はnull")
    communicationStyle: string | null;

    @doc("特別なリクエスト。特にない場合はnull")
    specialRequests: string | null;
  }

  @doc("""
    顧客の好み設定の部分更新リクエスト - 一覧は、空配列でクリアする。
    何も設定していない顧客では、指定しなかった項目は空(一覧は空配列、ほかは null)のまま
    """)
  model CustomerPreferencesUpdateRequest {
    @doc("指名を希望するスタッフのID。削除されていないスタッフを指定する。どのサロンのスタッフも、無効のスタッフや予約を受けないスタッフも指定できる。避けたいスタッフ(avoidStaffIds)は指定できない。nullでクリア")
    preferredStaffId?: StaffId | null;

    @doc("希望する時間帯の一覧。指定した一覧で置き換え、送った順のまま保存する。各時間帯は開始が終了より前で、互いに重ならない(終了と開始が同じ時刻で接するのはよい)")
    preferredTimeSlots?: TimeSlot[];

    @doc("避けたいスタッフのIDの一覧。指定した一覧で置き換える。削除されていないスタッフを指定する(preferredStaffId と同じ)。同じIDの繰り返しと、指名を希望するスタッフ(preferredStaffId)は指定できない")
    avoidStaffIds?: StaffId[];

    @doc("スタイルの好み。指定した内容で、まとまりごと置き換えるので、4つの項目をすべて書く。nullでクリア")
    stylePreferences?: StylePreference | null;

    @doc("会話の多さなど、接客時のコミュニケーションの好み。空白だけの文字列は指定できない。nullでクリア")
    @maxLength(100)
    communicationStyle?: string | null;

    @doc("特別なリクエスト。空白だけの文字列は指定できない。nullでクリア")
    specialRequests?: string | null;
  }

  // ============================================================================
  // Bulk operations
  // ============================================================================

  @doc("""
    顧客一括取得リクエスト - 複数の顧客IDを指定してまとめて取得する
    """)
  model CustomerBatchGetRequest {
    @doc("取得する顧客のID一覧。1件以上100件以下で指定する。同じ ID を複数回指定できない")
    @minItems(1)
    @maxItems(100)
    ids: CustomerId[];
  }

  @doc("顧客一括登録リクエスト - 複数の顧客をまとめて登録する。1件でも登録できない場合は、どの顧客も登録しない")
  model CustomerBulkCreateRequest {
    @doc("登録する顧客の一覧。1件以上100件以下で指定する")
    @minItems(1)
    @maxItems(100)
    items: CustomerCreateRequest[];
  }

  @doc("顧客一括登録の結果 - 登録した顧客の ID 一覧を返す")
  model CustomerBulkCreateResponse {
    @doc("登録した顧客の ID 一覧。リクエストの items と同じ順序で並ぶ")
    created: CustomerId[];
  }

  @doc("顧客一括更新の1件分 - 更新対象の顧客 ID と更新内容")
  model CustomerBulkUpdateItem {
    @doc("更新対象の顧客 ID")
    id: CustomerId;

    @doc("この顧客に適用する更新内容。指定した項目だけを更新する")
    updates: CustomerUpdateRequest;
  }

  @doc("顧客一括更新リクエスト - 複数の顧客をそれぞれの更新内容で更新する。1件でも更新できない場合は、どの顧客も更新しない")
  model CustomerBulkUpdateRequest {
    @doc("更新対象と更新内容の一覧。1件以上100件以下で指定する。同じ顧客 ID を複数回指定できない")
    @minItems(1)
    @maxItems(100)
    items: CustomerBulkUpdateItem[];
  }

  @doc("顧客一括更新の結果 - 更新した顧客の ID 一覧を返す")
  model CustomerBulkUpdateResponse {
    @doc("更新した顧客の ID 一覧。リクエストの items と同じ順序で並ぶ")
    updated: CustomerId[];
  }

  @doc("顧客一括削除リクエスト - 複数の顧客をまとめて削除する。1件でも削除できない場合は、どの顧客も削除しない")
  model CustomerBulkDeleteRequest {
    @doc("削除する顧客の ID 一覧。1件以上100件以下で指定する。同じ ID を複数回指定できない")
    @minItems(1)
    @maxItems(100)
    ids: CustomerId[];
  }

  @doc("顧客一括削除の結果 - 削除した顧客の ID 一覧を返す")
  model CustomerBulkDeleteResponse {
    @doc("削除した顧客の ID 一覧。リクエストの ids と同じ順序で並ぶ")
    deleted: CustomerId[];
  }

  // ============================================================================
  // Actions
  // ============================================================================

  @doc("""
    顧客統合リクエスト - 重複登録された2件の顧客レコードを1件に統合する
    """)
  model CustomerMergeRequest {
    @doc("統合後も残すメイン顧客ID。削除していない顧客")
    primaryCustomerId: CustomerId;

    @doc("統合して削除するサブ顧客ID。削除していない顧客で、primaryCustomerId と異なる顧客を指定する")
    secondaryCustomerId: CustomerId;

    @doc("台帳の項目のうち、2件の顧客の両方が値を持ち、その値が異なる項目の優先ルール。好み設定が両方にあるときは、どちらの好み設定を残すかにも使う(希望するスタッフと避けるスタッフが別々の顧客から来ないように、まとめて選ぶ。keep_newest は、好み設定を最後に書いた時刻で比べる)。カルテとアレルギーには使わない")
    conflictResolution: CustomerMergeConflictResolutionType;
  }

  @doc("""
    顧客のデータの削除の依頼の受け付け - 個人情報保護法の利用停止等(消去)の請求を、サロンが本人を確かめてから記録する
    """)
  model CustomerDeletionRequestCreateRequest {
    @doc("依頼の理由(本人が述べた理由など)。空白だけの文字列は指定できない")
    @minLength(1)
    @maxLength(1000)
    reason: string;
  }

  @doc("""
    顧客のデータの削除の依頼 - 受け付けた時刻の14日後に、消去を実行できるようになる。14日は、誤った依頼や本人の撤回に応じるための猶予期間
    """)
  model CustomerDeletionRequestResponse {
    @doc("依頼の ID")
    id: CustomerDeletionRequestId;

    @doc("データを消去する顧客の ID")
    customerId: CustomerId;

    @doc("依頼の理由")
    reason: string;

    @doc("依頼の状態")
    status: CustomerDeletionRequestStatusType;

    @doc("依頼を受け付けたユーザーの ID")
    requestedBy: UserId;

    @doc("依頼を受け付けた日時")
    requestedAt: utcDateTime;

    @doc("消去を実行できるようになる日時。受け付けた日時(requestedAt)の、ちょうど336時間後")
    scheduledAt: utcDateTime;

    @doc("依頼を取り消したユーザーの ID。取り消していなければnull")
    cancelledBy: UserId | null;

    @doc("依頼を取り消した日時。取り消していなければnull")
    cancelledAt: utcDateTime | null;

    @doc("消去を実行したユーザーの ID。実行していなければnull")
    completedBy: UserId | null;

    @doc("消去を実行した日時。実行していなければnull")
    completedAt: utcDateTime | null;
  }

  @doc("顧客台帳の CSV 出力の条件 - 一覧と同じ絞り込み条件で、ページはない。条件の意味と行の順は export に書く")
  model CustomerExportRequest {
    ...OmitProperties<CustomerSearchRequest, "limit" | "cursor">;
  }

  @doc("""
    顧客のデータの出力 - 顧客について保有しているデータのすべて。すべてのプロパティがあり、ないものは null か空の一覧。一覧は作成日時の古い順(同じ日時なら ID の順)で、版は番号の順。それぞれの値は、その API のレスポンスと同じ形
    """)
  model CustomerDataExportResponse {
    @doc("出力した日時")
    exportedAt: utcDateTime;

    @doc("台帳の顧客(スタッフ専用の項目を含む)")
    customer: CustomerResponse;

    @doc("顧客をプロフィールにしているログインアカウント(顧客の userId のアカウント)。パスワードやトークンは含まない。なければnull")
    account: UserResponse | null;

    @doc("好み設定。好み設定の取得は、何も設定していない顧客にも空の好み設定を返すが、出力は、保有していないことを null で表す")
    preferences: CustomerPreferencesResponse | null;

    @doc("カルテ。カルテがない場合はnull")
    medicalChart: MedicalChartResponse | null;

    @doc("アレルギー")
    allergies: CustomerAllergyResponse[];

    @doc("予約(明細を含む)")
    bookings: BookingResponse[];

    @doc("売上(明細と支払いを含む)")
    sales: SaleResponse[];

    @doc("ポイント取引")
    pointTransactions: PointTransactionResponse[];

    @doc("顧客が書いたレビュー")
    reviews: ReviewResponse[];

    @doc("顧客が参考になったと評価したレビューの ID")
    helpfulReviewIds: ReviewId[];

    @doc("施術記録(使った商材と、写真の情報を含む。写真は URL で、ファイルは含まない)")
    treatmentRecords: TreatmentRecordResponse[];

    @doc("台帳の版(変更履歴)")
    versions: CustomerVersionResponse[];
  }

  // ============================================================================
  // Statistics (bookings, booking_services, sales and payment_transactions,
  // counted at every request; no table of their own)
  // Amounts are integers in the currency of the salon (salons.currency)
  // ============================================================================

  @doc("顧客統計の集計条件 - サロンと期間を指定する。期間に入る予約と売上は getStatistics に書く")
  model CustomerStatisticsGetRequest {
    @query
    @doc("集計対象のサロン ID")
    salonId: SalonId;

    @query
    @doc("期間の最初の日。サロンのタイムゾーンの日付")
    startDate: plainDate;

    @query
    @doc("期間の最後の日。startDate 以降で、期間は startDate を含めて366日まで")
    endDate: plainDate;
  }

  @doc("""
    顧客統計レスポンス - 顧客の、1つのサロンでの、期間の予約と売上を集計した結果。リクエストのたびに予約台帳と売上台帳から数え、記録しない
    """)
  model CustomerStatisticsResponse {
    @doc("対象の顧客 ID")
    customerId: CustomerId;

    @doc("対象サロン ID")
    salonId: SalonId;

    @doc("期間の最初の日")
    startDate: plainDate;

    @doc("期間の最後の日")
    endDate: plainDate;

    @doc("期間の予約の数。ステータスを問わない")
    totalBookings: int32;

    @doc("期間の、取り消していない売上の合計金額(totalAmount)の合計から、その決済取引の返金額(refundAmount)の合計を引いた額")
    totalSpent: int64;

    @doc("totalSpent のうち予約の会計(bookingId のある売上)の額を、その売上の件数で割った額(1円未満を切り捨て)。予約の会計がなければ0")
    averageBookingValue: int64;

    @doc("期間の完了(completed)した予約のうち、最後の予約の開始日時。なければnull")
    lastVisit: utcDateTime | null;

    @doc("期間の完了した予約の施術明細のサービスの上位5件。bookingCount の多い順、同じならサービス ID の順。削除したサービスも含む")
    favoriteServices: CustomerStatisticsServiceResponse[];

    @doc("期間の完了した予約の担当スタッフの上位5人。bookingCount の多い順、同じならスタッフ ID の順。削除したスタッフも含む")
    favoriteStaff: CustomerStatisticsStaffResponse[];

    @doc("顧客のいまのポイントの残高。サロンと期間によらない")
    loyaltyPoints: int32;

    @doc("顧客を台帳に登録した日時")
    customerSince: utcDateTime;

    @doc("cancelled の予約の数を totalBookings で割った百分率(小数第1位に四捨五入)。予約がなければ0")
    cancellationRate: float32;

    @doc("no_show の予約の数を totalBookings で割った百分率(小数第1位に四捨五入)。予約がなければ0")
    noShowRate: float32;
  }

  @doc("顧客統計のサービス - 期間の完了した予約で受けたサービス")
  model CustomerStatisticsServiceResponse {
    @doc("サービス ID")
    serviceId: ServiceId;

    @doc("サービスのいまの名前")
    name: string;

    @doc("そのサービスを施術明細に含む、期間の完了した予約の数")
    bookingCount: int32;
  }

  @doc("顧客統計のスタッフ - 期間の完了した予約の担当スタッフ")
  model CustomerStatisticsStaffResponse {
    @doc("スタッフ ID")
    staffId: StaffId;

    @doc("スタッフのいまの表示名")
    displayName: string;

    @doc("そのスタッフが担当した(予約の staffId)、期間の完了した予約の数")
    bookingCount: int32;
  }

  // ============================================================================
  // Versions (customer_versions)
  // ============================================================================

  @doc("顧客の変更履歴の一覧リクエスト - ページネーションを指定する。並びは getHistory に書く")
  model CustomerVersionSearchRequest {
    @query
    @doc("1ページあたりの取得件数上限")
    @minValue(1)
    @maxValue(100)
    limit?: int32 = 20;

    @query
    @doc("取得開始位置を示すカーソル(その顧客の版の ID)")
    cursor?: string;
  }

  @doc("変更履歴の 1 項目の変更内容 - 前の版と値の違う台帳の項目と、変更前後の値")
  model CustomerVersionChangeResponse {
    @doc("台帳の項目の名前(顧客のレスポンスのプロパティ名)")
    field: string;

    @doc("前の版の値。顧客のレスポンスと同じ表し方。値がなかった場合はnull")
    oldValue: unknown | null;

    @doc("この版の値。顧客のレスポンスと同じ表し方。値がなくなった場合はnull")
    newValue: unknown | null;
  }

  @doc("""
    顧客の変更履歴の 1 項目 - 1 つの版の、誰がいつどの操作をしたかと、前の版から変わった項目
    """)
  model CustomerHistoryEntryResponse {
    @doc("版の ID")
    id: CustomerVersionId;

    @doc("顧客 ID")
    customerId: CustomerId;

    @doc("版の番号。顧客ごとに 1 から、書き込んだ順に、欠けも重なりもなく数える")
    version: int32;

    @doc("版を作った操作")
    operation: CustomerVersionOperationType;

    @doc("操作したユーザーの ID。顧客本人がプロフィールを作成・更新した版では、本人のアカウント。記録を始める前の値(baseline)の場合はnull")
    changedBy: UserId | null;

    @doc("操作した日時。書き込んだあとの顧客の updatedAt と同じで、版の番号の順と日時の順は一致する")
    changedAt: utcDateTime;

    @doc("前の版と値の違う台帳の項目(顧客のレスポンスのプロパティの順)。update と merge の版のときだけ返し、値を変えなかった更新では空配列。ほかの操作と、前の版がない版の場合はnull")
    changes: CustomerVersionChangeResponse[] | null;
  }

  @doc("""
    顧客の版 - 顧客台帳への 1 回の書き込みのあとの、台帳の 30 項目(顧客の登録リクエストの項目)の値。
    来店回数やポイントなど、予約やポイントが変える値と、アカウントとの紐づけ(userId)は、台帳の項目ではないので含まず、それらが変わっても版はできない。断った書き込みも、版を作らない
    """)
  model CustomerVersionResponse {
    @doc("版の ID")
    id: CustomerVersionId;

    @doc("顧客 ID")
    customerId: CustomerId;

    @doc("版の番号。顧客ごとに 1 から、書き込んだ順に、欠けも重なりもなく数える")
    version: int32;

    @doc("版を作った操作")
    operation: CustomerVersionOperationType;

    @doc("操作したユーザーの ID。顧客本人がプロフィールを作成・更新した版では、本人のアカウント。記録を始める前の値(baseline)の場合はnull")
    changedBy: UserId | null;

    @doc("操作した日時。書き込んだあとの顧客の updatedAt と同じで、版の番号の順と日時の順は一致する")
    changedAt: utcDateTime;

    ...PickProperties<
      CustomerResponse,
      | "firstName"
      | "lastName"
      | "firstNameKana"
      | "lastNameKana"
      | "email"
      | "phoneNumber"
      | "alternativePhone"
      | "postalCode"
      | "prefecture"
      | "city"
      | "address"
      | "building"
      | "birthDate"
      | "gender"
      | "occupation"
      | "membershipTier"
      | "preferences"
      | "notes"
      | "internalNotes"
      | "tags"
      | "referredBy"
      | "referralCode"
      | "allowMarketing"
      | "allowSms"
      | "allowEmail"
      | "isActive"
      | "hairType"
      | "hairThickness"
      | "scalpCondition"
      | "customerStatus"
    >;
  }
}
