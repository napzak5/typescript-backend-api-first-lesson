import "@typespec/http";
import "./_shared/common.tsp";
import "./_shared/common-api-patterns.tsp";

using TypeSpec.Http;
using BeautySalon.Models;

namespace BeautySalon.Models {
  @doc("サロンレスポンス - サロン(店舗)と、その営業日カレンダーを返す")
  model SalonResponse {
    @doc("サロン ID")
    id: SalonId;

    @doc("公式名称またはブランド名称")
    name: string;

    @doc("名称のカナ表記。未設定の場合はnull")
    nameKana: string | null;

    @doc("サロンの特徴やコンセプトを伝える説明文。未設定の場合はnull")
    description: string | null;

    @doc("郵便番号。未設定の場合はnull")
    postalCode: string | null;

    @doc("都道府県名")
    prefecture: string;

    @doc("市区町村名")
    city: string;

    @doc("町名・番地")
    address: string;

    @doc("建物名・部屋番号。未設定の場合はnull")
    building: string | null;

    @doc("緯度(十進度)。未設定の場合はnull")
    latitude: float64 | null;

    @doc("経度(十進度)。未設定の場合はnull")
    longitude: float64 | null;

    @doc("代表電話番号")
    phoneNumber: string;

    @doc("予備の電話番号。未設定の場合はnull")
    alternativePhone: string | null;

    @doc("問い合わせ用メールアドレス。削除されていないサロンの間で一意(大文字と小文字は区別する)")
    email: string;

    @doc("公式サイトのURL。未設定の場合はnull")
    websiteUrl: string | null;

    @doc("ロゴ画像のURL。未設定の場合はnull")
    logoUrl: string | null;

    @doc("店舗写真や内装画像のURL一覧。保存した順。ない場合は空配列")
    imageUrls: string[];

    @doc("サービスやこだわりポイント等の特徴タグ一覧。保存した順。ない場合は空配列")
    features: string[];

    @doc("Wi-Fi・駐車場などの設備タグ一覧。保存した順。ない場合は空配列")
    amenities: string[];

    @doc("曜日ごとの通常の営業時間。営業日カレンダー(openingHours)に行のない日は、その曜日の設定で営業時間が決まり、設定のない曜日は休業。未設定の場合はnullで、カレンダーに行のある日だけ営業する")
    businessHours: BusinessHours[] | null;

    @doc("サロンのレビューの全体満足度評価(overallRating)の平均を、小数第2位までに丸めた値。レビューの投稿、修正、削除のたびに数え直す。レビューがない場合はnull")
    rating: float32 | null;

    @doc("サロンのレビューの件数。レビューの投稿、修正、削除のたびに数え直す")
    reviewCount: int32;

    @doc("営業時間と、予約の来店日の基準となるIANAタイムゾーンID(例: Asia/Tokyo)")
    timezone: string;

    @doc("料金表示に使用する通貨コード(ISO 4217)")
    currency: string;

    @doc("消費税率(%)。予約と売上の税額の計算に使う")
    taxRate: float64;

    @doc("顧客からの予約を受け付けているかどうか。false のサロンには空き枠がなく、顧客は自分で予約を入れられない。サロンが予約台帳に入れる予約には影響しない")
    isActive: boolean;

    @doc("日付ごとの営業時間(営業日カレンダー)。日付の昇順。行のある日は、曜日ごとの営業時間(businessHours)によらず、その行だけで営業時間が決まる。ない場合は空配列")
    openingHours: OpeningHours[];

    @doc("レコード作成日時")
    createdAt: utcDateTime;

    @doc("レコード最終更新日時。レビューによって rating か reviewCount が変わったときも、その日時になる")
    updatedAt: utcDateTime;
  }

  @doc("サロン新規登録リクエスト - 評価(rating)とレビューの件数(reviewCount)は、レビューから数える値で、指定できない")
  model SalonCreateRequest {
    @doc("公式名称またはブランド名称。空白だけの文字列は指定できない")
    @minLength(1)
    @maxLength(255)
    name: string;

    @doc("名称のカナ表記。空文字と空白だけの文字列は指定できない。未設定の場合はnull")
    @maxLength(255)
    nameKana: string | null;

    @doc("サロン紹介文。空文字と空白だけの文字列は指定できない。未設定の場合はnull")
    description: string | null;

    @doc("郵便番号。空文字と空白だけの文字列は指定できない。未設定の場合はnull")
    @maxLength(10)
    postalCode: string | null;

    @doc("都道府県名。空白だけの文字列は指定できない")
    @minLength(1)
    @maxLength(50)
    prefecture: string;

    @doc("市区町村名。空白だけの文字列は指定できない")
    @minLength(1)
    @maxLength(100)
    city: string;

    @doc("町名・番地。空白だけの文字列は指定できない")
    @minLength(1)
    @maxLength(255)
    address: string;

    @doc("建物名・部屋番号。空文字と空白だけの文字列は指定できない。未設定の場合はnull")
    @maxLength(255)
    building: string | null;

    @doc("緯度(十進度)。小数第8位までを保存する。未設定の場合はnull")
    @minValue(-90)
    @maxValue(90)
    latitude: float64 | null;

    @doc("経度(十進度)。小数第8位までを保存する。未設定の場合はnull")
    @minValue(-180)
    @maxValue(180)
    longitude: float64 | null;

    @doc("代表電話番号。数字、空白、ハイフン、+、丸括弧で書き、数字を10個以上含む")
    @maxLength(20)
    phoneNumber: string;

    @doc("予備の電話番号。数字、空白、ハイフン、+、丸括弧で書き、数字を10個以上含む。未設定の場合はnull")
    @maxLength(20)
    alternativePhone: string | null;

    @doc("問い合わせ用メールアドレス。削除されていないサロンの間で一意(大文字と小文字は区別する)。削除されたサロンのアドレスは指定できる")
    @maxLength(255)
    email: string;

    @doc("公式サイトのURL(http か https で、ホスト名がドメイン名の URL に限る)。未設定の場合はnull")
    @maxLength(500)
    websiteUrl: string | null;

    @doc("ロゴ画像のURL(http か https で、ホスト名がドメイン名の URL に限る)。未設定の場合はnull")
    @maxLength(500)
    logoUrl: string | null;

    @doc("店舗写真や内装画像のURL(http か https で、ホスト名がドメイン名の URL に限る)の一覧。指定した順に保存する。ない場合は空配列")
    imageUrls: string[];

    @doc("サービスやこだわりポイント等の特徴タグ一覧(空白だけの文字列は指定できない)。指定した順に保存する。ない場合は空配列")
    features: string[];

    @doc("Wi-Fi・駐車場などの設備タグ一覧(空白だけの文字列は指定できない)。指定した順に保存する。ない場合は空配列")
    amenities: string[];

    @doc("曜日ごとの通常の営業時間。同じ曜日は1件まで。時間帯(operatingSlots、breakSlots)は、終了時刻が開始時刻より後でなければならない(日付をまたぐ営業は書けない)。休業(isClosed が true)の曜日は operatingSlots を空配列にする。effectivePeriod の終了日時は、開始日時以降。未設定の場合はnull")
    businessHours: BusinessHours[] | null;

    @doc("営業時間と、予約の来店日の基準となるIANAタイムゾーンID(例: Asia/Tokyo)。タイムゾーンの名前として認識できない値と、+09:00 のようなオフセットは400。オフセットは、いまの時計のずれを表すだけで、夏時間のある地域では季節によって変わるため")
    @maxLength(50)
    timezone: string;

    @doc("料金表示に使用する通貨コード(ISO 4217)。形だけを確かめ、実在する通貨のコードかどうかは確かめない")
    @pattern("^[A-Z]{3}$")
    @minLength(3)
    @maxLength(3)
    currency: string;

    @doc("消費税率(%)。小数は2桁まで")
    @minValue(0)
    @maxValue(100)
    taxRate: float64;

    @doc("顧客からの予約を受け付けるかどうか")
    isActive: boolean;

    @doc("日付ごとの営業時間(営業日カレンダー)。同じ日付は1件まで。閉店時刻は、開店時刻より後でなければならない(日付をまたぐ営業は書けない)。指定した順によらず、日付の昇順に返す。ない場合は空配列")
    openingHours: OpeningHours[];
  }

  @doc("サロン部分更新リクエスト - 値の規則は、新規登録と同じ。一覧の項目(URL、タグ、businessHours、openingHours)は、指定した一覧全体で置き換える。評価(rating)とレビューの件数(reviewCount)は指定できない")
  model SalonUpdateRequest {
    @doc("公式名称またはブランド名称。空白だけの文字列は指定できない")
    @minLength(1)
    @maxLength(255)
    name?: string;

    @doc("名称のカナ表記。空文字と空白だけの文字列は指定できない。nullでクリア")
    @maxLength(255)
    nameKana?: string | null;

    @doc("サロン紹介文。空文字と空白だけの文字列は指定できない。nullでクリア")
    description?: string | null;

    @doc("郵便番号。空文字と空白だけの文字列は指定できない。nullでクリア")
    @maxLength(10)
    postalCode?: string | null;

    @doc("都道府県名。空白だけの文字列は指定できない")
    @minLength(1)
    @maxLength(50)
    prefecture?: string;

    @doc("市区町村名。空白だけの文字列は指定できない")
    @minLength(1)
    @maxLength(100)
    city?: string;

    @doc("町名・番地。空白だけの文字列は指定できない")
    @minLength(1)
    @maxLength(255)
    address?: string;

    @doc("建物名・部屋番号。空文字と空白だけの文字列は指定できない。nullでクリア")
    @maxLength(255)
    building?: string | null;

    @doc("緯度(十進度)。小数第8位までを保存する。nullでクリア")
    @minValue(-90)
    @maxValue(90)
    latitude?: float64 | null;

    @doc("経度(十進度)。小数第8位までを保存する。nullでクリア")
    @minValue(-180)
    @maxValue(180)
    longitude?: float64 | null;

    @doc("代表電話番号。数字、空白、ハイフン、+、丸括弧で書き、数字を10個以上含む")
    @maxLength(20)
    phoneNumber?: string;

    @doc("予備の電話番号。数字、空白、ハイフン、+、丸括弧で書き、数字を10個以上含む。nullでクリア")
    @maxLength(20)
    alternativePhone?: string | null;

    @doc("問い合わせ用メールアドレス。削除されていないサロンの間で一意(大文字と小文字は区別する)。そのサロンのいまのアドレスと、削除されたサロンのアドレスは指定できる")
    @maxLength(255)
    email?: string;

    @doc("公式サイトのURL(http か https で、ホスト名がドメイン名の URL に限る)。nullでクリア")
    @maxLength(500)
    websiteUrl?: string | null;

    @doc("ロゴ画像のURL(http か https で、ホスト名がドメイン名の URL に限る)。nullでクリア")
    @maxLength(500)
    logoUrl?: string | null;

    @doc("店舗写真や内装画像のURL(http か https で、ホスト名がドメイン名の URL に限る)の一覧。指定した場合は全件を置き換える。空配列でクリア")
    imageUrls?: string[];

    @doc("サービスやこだわりポイント等の特徴タグ一覧(空白だけの文字列は指定できない)。指定した場合は全件を置き換える。空配列でクリア")
    features?: string[];

    @doc("Wi-Fi・駐車場などの設備タグ一覧(空白だけの文字列は指定できない)。指定した場合は全件を置き換える。空配列でクリア")
    amenities?: string[];

    @doc("曜日ごとの通常の営業時間。指定した場合は全件を置き換える。値の規則は、新規登録と同じ。nullでクリア")
    businessHours?: BusinessHours[] | null;

    @doc("営業時間と、予約の来店日の基準となるIANAタイムゾーンID(例: Asia/Tokyo)。タイムゾーンの名前として認識できない値と、+09:00 のようなオフセットは400")
    @maxLength(50)
    timezone?: string;

    @doc("料金表示に使用する通貨コード(ISO 4217)。形だけを確かめ、実在する通貨のコードかどうかは確かめない")
    @pattern("^[A-Z]{3}$")
    @minLength(3)
    @maxLength(3)
    currency?: string;

    @doc("消費税率(%)。小数は2桁まで。変更しても、すでに算出した予約と売上の金額は変わらない")
    @minValue(0)
    @maxValue(100)
    taxRate?: float64;

    @doc("顧客からの予約を受け付けるかどうか")
    isActive?: boolean;

    @doc("日付ごとの営業時間(営業日カレンダー)。指定した場合は全件を置き換える。値の規則は、新規登録と同じ。空配列でクリア")
    openingHours?: OpeningHours[];
  }

  @doc("サロン一覧・検索リクエスト - 絞り込み条件とページネーションを指定する。並びとカーソルの扱いは list に書く")
  model SalonSearchRequest {
    @query
    @doc("1ページあたりの取得件数上限")
    @minValue(1)
    @maxValue(100)
    limit?: int32 = 20;

    @query
    @doc("取得開始位置を示すカーソル。前のページの最後のサロンのID")
    cursor?: string;

    @query
    @doc("名称と説明文に対する部分一致キーワード(大文字と小文字を区別しない。% と _ は、ただの文字として扱う)。名称のカナは検索しない。空白だけの文字列は指定できない")
    @minLength(1)
    @maxLength(100)
    keyword?: string;

    @query
    @doc("都道府県名による絞り込み(完全一致)。空文字と空白だけの文字列は指定できない")
    @minLength(1)
    @maxLength(50)
    prefecture?: string;

    @query
    @doc("市区町村名による絞り込み(完全一致)。空文字と空白だけの文字列は指定できない")
    @minLength(1)
    @maxLength(100)
    city?: string;

    @query
    @doc("顧客からの予約を受け付けているかどうか(isActive)による絞り込み")
    isActive?: boolean;

    @query
    @doc("評価(rating)がこの値以上のサロンに一致する。評価のないサロンは除外される")
    @minValue(0)
    @maxValue(5)
    minRating?: float32;

    @query(#{ explode: true })
    @doc("特徴タグ(features)による絞り込み。指定したタグをすべて持つサロンに一致する。タグは完全一致で比べる。空白だけの文字列は指定できない")
    features?: string[];
  }
}
