import "@typespec/http";
import "./auth.tsp";
import "./_shared/common.tsp";

using TypeSpec.Http;
using BeautySalon.Models;

namespace BeautySalon.Models {
  @doc("""
    スタッフ勤務スケジュールの1行 - スタッフがいつ勤務するかを表し、空き枠の算出に使う。リクエストとレスポンスの両方に使う。
    毎週の行(isRecurring が true)は dayOfWeek の曜日に毎週、単日の行(isRecurring が false)は date の日付だけに適用する。
    1人のスタッフが持てるのは、毎週の行が曜日ごとに1つまで、単日の行が日付ごとに1つまで。ある日付に単日の行がある場合は、その日付には単日の行だけを適用する。
    毎週の行がない曜日は、勤務しない日。毎週の休みの行は、行がないのと同じ意味で、備考を付けたいときに置く。
    勤務する行(isAvailable が true)は勤務時刻を持つ。休みの行(isAvailable が false)は、その日に勤務しないことだけを表すので、時刻を持たない。
    時刻は、スタッフのサロンのタイムゾーンでの、その日の時刻(00:00 から 23:59:59 まで)。開店前の準備や閉店後の片付けがあるので、サロンの営業時間の外の時刻も指定できる。
    行は ID を持たない。行を区別するのは、曜日と日付
    """)
  model StaffSchedule {
    @doc("毎週の行が適用される曜日。毎週の行では必須。単日の行ではnull")
    dayOfWeek: DayOfWeekType | null;

    @doc("単日の行が適用される日付。単日の行では必須。毎週の行ではnull。読んだ一覧をそのまま置き換えに送れるように、過去の日付も指定できる")
    date: plainDate | null;

    @doc("勤務開始時刻。HH:mm:ss形式で返す（指定時はHH:mmも可）。勤務する行では必須で、endTimeより前の時刻を指定する(日付をまたぐ勤務は表せない)。休みの行ではnull")
    startTime: string | null;

    @doc("勤務終了時刻。HH:mm:ss形式で返す（指定時はHH:mmも可）。勤務する行では必須。休みの行ではnull")
    endTime: string | null;

    @doc("休憩開始時刻。HH:mm:ss形式で返す（指定時はHH:mmも可）。breakEndTimeと組で、startTimeより後の時刻を指定する(勤務の始まりや終わりに接する休憩は、勤務時間を短くして表す)。1行が持てる休憩は1つ。休憩がない場合と、休みの行ではnull")
    breakStartTime: string | null;

    @doc("休憩終了時刻。HH:mm:ss形式で返す（指定時はHH:mmも可）。breakStartTimeと組で、breakStartTimeより後、endTimeより前の時刻を指定する。休憩がない場合と、休みの行ではnull")
    breakEndTime: string | null;

    @doc("毎週の行かどうか。trueの場合は dayOfWeek の曜日に毎週、falseの場合は date の日付だけに適用する")
    isRecurring: boolean;

    @doc("勤務するかどうか。falseの場合は休み(定休、臨時休みなど)を表す")
    isAvailable: boolean;

    @doc("シフト変更や休みの理由などの備考(空白だけは指定できない)。特記事項がない場合はnull")
    notes: string | null;
  }

  @doc("""
    スタッフ勤務スケジュール更新リクエスト - スタッフの勤務スケジュール全体を置き換える行の一覧。
    ほかの更新リクエストと違い、指定した項目だけを変えるのではなく、一覧の全体を置き換える。空の配列を指定すると、スケジュールは空になる。
    行は、毎週の7行と1年分の単日の366行を合わせた373件まで指定できる
    """)
  @maxItems(373)
  // A model of its own: a `@maxItems` on the `@body` parameter of the operation would not reach the OpenAPI document
  model StaffScheduleUpdateRequest is StaffSchedule[];

  @doc("""
    スタッフ勤務スケジュール一覧リクエスト - 行の並びは list に書く
    """)
  model StaffScheduleSearchRequest {
    @query
    @doc("この日付に適用される行だけを返す。その日付の単日の行があればその行を、なければその曜日の毎週の行を返す。どちらもなければ空配列を返す")
    date?: plainDate;
  }

  @doc("""
    スタッフ台帳のレスポンス - サロンが雇用主として持つ、スタッフ1人の記録。雇用の情報(基本給、歩合率、雇用形態、入社日)と個人の連絡先を含むので、
    管理者と、そのサロンの owner だけに返す。
    勤務スケジュールは含まない(StaffSchedules の list で取得する)
    """)
  model StaffResponse {
    @doc("スタッフを一意に識別するID")
    id: StaffId;

    @doc("所属サロンのID")
    salonId: SalonId;

    @doc("スタッフがログインに使うユーザーアカウントのID。ログインアカウントと紐づいていない場合はnull。登録と更新のリクエストでは指定できない。招待の受け入れと参加が紐づけ、紐づけの解除が外す")
    userId: UserId | null;

    @doc("名")
    firstName: string;

    @doc("姓")
    lastName: string;

    @doc("名のカナ表記。未設定の場合はnull")
    firstNameKana: string | null;

    @doc("姓のカナ表記。未設定の場合はnull")
    lastNameKana: string | null;

    @doc("顧客向けに表示するスタッフ名")
    displayName: string;

    @doc("連絡用メールアドレス。小文字で保存する。同じサロンの削除されていないスタッフの間で一意")
    email: string;

    @doc("連絡用電話番号")
    phoneNumber: string;

    @doc("予備の電話番号。未設定の場合はnull")
    alternativePhone: string | null;

    @doc("サロン内でスタッフを識別するコード(社員番号など)。同じサロンの削除済みを含むスタッフの間で一意。未設定の場合はnull")
    staffCode: string | null;

    @doc("技術レベル")
    level: StaffLevelType;

    @doc("役職名。未設定の場合はnull")
    position: string | null;

    @doc("得意分野や専門メニューの一覧。ない場合は空配列")
    specialties: string[];

    @doc("自己紹介や経歴の概要 - プロフィール未記入の新人スタッフの場合はnull")
    bio: string | null;

    @doc("プロフィール画像のURL - プロフィール画像未設定の場合はnull")
    imageUrl: string | null;

    @doc("実務経験年数 - 経験年数未記載またはアシスタントスタッフの場合はnull")
    yearsOfExperience: int32 | null;

    @doc("保有資格名の一覧 (テキスト管理)。ない場合は空配列")
    certifications: string[];

    @doc("入社日。未設定の場合はnull")
    hireDate: plainDate | null;

    @doc("雇用形態(full-time など)。未設定の場合はnull")
    employmentType: string | null;

    @doc("基本給。未設定の場合はnull")
    baseSalary: int32 | null;

    @doc("歩合率(%)。未設定の場合はnull")
    commissionRate: float64 | null;

    @doc("顧客からの予約を受け付けるかどうか。在籍しているかどうか(isActive)とは別の値。falseのスタッフ(アシスタントなど)は、空き枠の一覧に出ない")
    canReceiveBookings: boolean;

    @doc("同時に担当できる予約の上限数")
    maxConcurrentBookings: int32;

    @doc("予約の前に確保する準備時間(分)。確保しない場合は0")
    bufferTimeBefore: int32;

    @doc("予約の後に確保する片付け時間(分)。確保しない場合は0")
    bufferTimeAfter: int32;

    @doc("在籍して勤務しているかどうか。falseの間、このスタッフに紐づくログインアカウントはサロンへの権限を持たず、スタッフは顧客に見せるプロフィールと空き枠の一覧に出ない")
    isActive: boolean;

    @doc("レコード作成日時")
    createdAt: utcDateTime;

    @doc("レコード最終更新日時")
    updatedAt: utcDateTime;
  }

  @doc("""
    スタッフ新規登録リクエスト - 所属サロンはパスの salonId で決まり、あとから変えられない。
    ログインアカウントとの紐づけ(userId)は指定できない。アカウントは、招待で紐づける
    """)
  model StaffCreateRequest {
    @doc("名(空白だけは指定できない)")
    @minLength(1)
    @maxLength(100)
    firstName: string;

    @doc("姓(空白だけは指定できない)")
    @minLength(1)
    @maxLength(100)
    lastName: string;

    @doc("名のカナ表記(空白だけは指定できない)。未設定の場合はnull")
    @maxLength(100)
    firstNameKana: string | null;

    @doc("姓のカナ表記(空白だけは指定できない)。未設定の場合はnull")
    @maxLength(100)
    lastNameKana: string | null;

    @doc("顧客向けに表示するスタッフ名(空白だけは指定できない)。顧客に見せる名前はこれだけなので、本名を見せるかどうかは、ここに書く名前で決まる")
    @minLength(1)
    @maxLength(255)
    displayName: string;

    @doc("連絡用メールアドレス。小文字にして保存する。同じサロンの削除されていないスタッフの間で一意。招待メールの宛先になる")
    @maxLength(255)
    email: string;

    @doc("連絡用電話番号。数字、空白、-、+、(、) で書き、数字は10桁以上")
    @maxLength(20)
    phoneNumber: string;

    @doc("予備の電話番号。書き方は phoneNumber と同じ。未設定の場合はnull")
    @maxLength(20)
    alternativePhone: string | null;

    @doc("サロン内でスタッフを識別するコード(社員番号など。空白だけは指定できない)。同じサロンの削除済みを含むスタッフの間で一意で、大文字と小文字は区別する。未設定の場合はnull")
    @maxLength(50)
    staffCode: string | null;

    @doc("技術レベル")
    level: StaffLevelType;

    @doc("役職名(空白だけは指定できない)。未設定の場合はnull")
    @maxLength(100)
    position: string | null;

    @doc("得意分野や専門メニューの一覧。ない場合は空配列。空白だけの要素と、同じ要素の繰り返しは指定できない")
    specialties: string[];

    @doc("自己紹介や経歴の概要(空白だけは指定できない) - プロフィール未記入の新人スタッフの場合はnull")
    bio: string | null;

    @doc("プロフィール画像のURL(http か https)。URL を保存するだけで、画像のファイルは受け取らない - プロフィール画像未設定の場合はnull")
    @maxLength(500)
    imageUrl: string | null;

    @doc("実務経験年数 - 経験年数未記載またはアシスタントスタッフの場合はnull")
    @minValue(0)
    @maxValue(100)
    yearsOfExperience: int32 | null;

    @doc("保有資格名の一覧 (テキスト管理)。ない場合は空配列。空白だけの要素と、同じ要素の繰り返しは指定できない")
    certifications: string[];

    @doc("入社日。入社が決まったスタッフを先に登録できるように、未来の日付も指定できる。未設定の場合はnull")
    hireDate: plainDate | null;

    @doc("雇用形態(full-time など。空白だけは指定できない)。未設定の場合はnull")
    @maxLength(50)
    employmentType: string | null;

    @doc("基本給。未設定の場合はnull")
    @minValue(0)
    baseSalary: int32 | null;

    @doc("歩合率(%)。小数第2位まで。未設定の場合はnull")
    @minValue(0)
    @maxValue(100)
    commissionRate: float64 | null;

    @doc("顧客からの予約を受け付けるかどうか。在籍しているかどうか(isActive)とは別の値")
    canReceiveBookings: boolean;

    @doc("同時に担当できる予約の上限数")
    @minValue(1)
    @maxValue(10)
    maxConcurrentBookings: int32;

    @doc("予約の前に確保する準備時間(分)。確保しない場合は0")
    @minValue(0)
    @maxValue(120)
    bufferTimeBefore: int32;

    @doc("予約の後に確保する片付け時間(分)。確保しない場合は0")
    @minValue(0)
    @maxValue(120)
    bufferTimeAfter: int32;

    @doc("在籍して勤務しているかどうか")
    isActive: boolean;
  }

  @doc("""
    スタッフ部分更新リクエスト - 所属サロンと、ログインアカウントとの紐づけ(userId)は変更できない
    """)
  model StaffUpdateRequest {
    @doc("名(空白だけは指定できない)")
    @minLength(1)
    @maxLength(100)
    firstName?: string;

    @doc("姓(空白だけは指定できない)")
    @minLength(1)
    @maxLength(100)
    lastName?: string;

    @doc("名のカナ表記(空白だけは指定できない)。nullでクリア")
    @maxLength(100)
    firstNameKana?: string | null;

    @doc("姓のカナ表記(空白だけは指定できない)。nullでクリア")
    @maxLength(100)
    lastNameKana?: string | null;

    @doc("顧客向けに表示するスタッフ名(空白だけは指定できない)。顧客に見せる名前はこれだけなので、本名を見せるかどうかは、ここに書く名前で決まる")
    @minLength(1)
    @maxLength(255)
    displayName?: string;

    @doc("連絡用メールアドレス。小文字にして保存する。同じサロンの削除されていないスタッフの間で一意。変更すると、変更の前に送った招待は使えなくなる(元に戻すと、また使える)")
    @maxLength(255)
    email?: string;

    @doc("連絡用電話番号。数字、空白、-、+、(、) で書き、数字は10桁以上")
    @maxLength(20)
    phoneNumber?: string;

    @doc("予備の電話番号。書き方は phoneNumber と同じ。nullでクリア")
    @maxLength(20)
    alternativePhone?: string | null;

    @doc("サロン内でスタッフを識別するコード(社員番号など。空白だけは指定できない)。同じサロンの削除済みを含むスタッフの間で一意で、大文字と小文字は区別する。nullでクリア")
    @maxLength(50)
    staffCode?: string | null;

    @doc("技術レベル")
    level?: StaffLevelType;

    @doc("役職名(空白だけは指定できない)。nullでクリア")
    @maxLength(100)
    position?: string | null;

    @doc("得意分野や専門メニューの一覧。指定した一覧で置き換える。空白だけの要素と、同じ要素の繰り返しは指定できない")
    specialties?: string[];

    @doc("自己紹介や経歴の概要(空白だけは指定できない)。nullでクリア")
    bio?: string | null;

    @doc("プロフィール画像のURL(http か https)。URL を保存するだけで、画像のファイルは受け取らない。nullでクリア")
    @maxLength(500)
    imageUrl?: string | null;

    @doc("実務経験年数。nullでクリア")
    @minValue(0)
    @maxValue(100)
    yearsOfExperience?: int32 | null;

    @doc("保有資格名の一覧 (テキスト管理)。指定した一覧で置き換える。空白だけの要素と、同じ要素の繰り返しは指定できない")
    certifications?: string[];

    @doc("入社日。未来の日付も指定できる。nullでクリア")
    hireDate?: plainDate | null;

    @doc("雇用形態(full-time など。空白だけは指定できない)。nullでクリア")
    @maxLength(50)
    employmentType?: string | null;

    @doc("基本給。nullでクリア")
    @minValue(0)
    baseSalary?: int32 | null;

    @doc("歩合率(%)。小数第2位まで。nullでクリア")
    @minValue(0)
    @maxValue(100)
    commissionRate?: float64 | null;

    @doc("顧客からの予約を受け付けるかどうか。在籍しているかどうか(isActive)とは別の値")
    canReceiveBookings?: boolean;

    @doc("同時に担当できる予約の上限数")
    @minValue(1)
    @maxValue(10)
    maxConcurrentBookings?: int32;

    @doc("予約の前に確保する準備時間(分)。確保しない場合は0")
    @minValue(0)
    @maxValue(120)
    bufferTimeBefore?: int32;

    @doc("予約の後に確保する片付け時間(分)。確保しない場合は0")
    @minValue(0)
    @maxValue(120)
    bufferTimeAfter?: int32;

    @doc("在籍して勤務しているかどうか。自分自身のスタッフ情報では、falseにできない")
    isActive?: boolean;
  }

  @doc("""
    サロン内スタッフ一覧リクエスト - ページネーションを指定する。並びは list に書く
    """)
  model StaffSearchRequest {
    @query
    @doc("1ページあたりの取得件数上限")
    @minValue(1)
    @maxValue(100)
    limit?: int32 = 20;

    @query
    @doc("取得開始位置を示すカーソル")
    cursor?: string;
  }

  @doc("""
    スタッフプロフィールのレスポンス - 顧客に見せるスタッフの情報。スタッフ台帳の項目のうち、顧客が指名するスタッフを選ぶための項目だけを持ち、値は台帳と同じ。
    本名とその読み、連絡先、雇用の情報(基本給、歩合率、雇用形態、入社日)、予約の受け方の設定(同時に担当できる数、前後に確保する時間)、紐づいたアカウント、在籍しているかどうか、作成と更新の日時は含まない。
    それらはスタッフ台帳(StaffResponse)が返す
    """)
  model StaffProfileResponse {
    @doc("スタッフを一意に識別するID")
    id: StaffId;

    @doc("所属サロンのID")
    salonId: SalonId;

    @doc("顧客向けに表示するスタッフ名。プロフィールが返す名前は、これだけ")
    displayName: string;

    @doc("技術レベル")
    level: StaffLevelType;

    @doc("役職名。未設定の場合はnull")
    position: string | null;

    @doc("得意分野や専門メニューの一覧。ない場合は空配列")
    specialties: string[];

    @doc("自己紹介や経歴の概要 - プロフィール未記入の新人スタッフの場合はnull")
    bio: string | null;

    @doc("プロフィール画像のURL - プロフィール画像未設定の場合はnull")
    imageUrl: string | null;

    @doc("実務経験年数 - 経験年数未記載またはアシスタントスタッフの場合はnull")
    yearsOfExperience: int32 | null;

    @doc("保有資格名の一覧 (テキスト管理)。ない場合は空配列")
    certifications: string[];

    @doc("顧客からの予約を受け付けるかどうか。falseのスタッフ(アシスタントなど)も返すので、予約を受け付けるスタッフだけを並べるかどうかは、画面が決める")
    canReceiveBookings: boolean;
  }

  @doc("""
    スタッフ本人によるプロフィールの部分更新リクエスト - 書き換えられるのは、本人を紹介する項目だけ。値の規則は、スタッフ台帳(StaffUpdateRequest)の同じ項目と同じ。
    顧客に見せる名前、技術レベル、役職、予約を受け付けるかどうかは、サロンがスタッフ台帳(StaffUpdateRequest)で決める
    """)
  model StaffProfileUpdateRequest {
    @doc("得意分野や専門メニューの一覧。指定した一覧で置き換える。空白だけの要素と、同じ要素の繰り返しは指定できない")
    specialties?: string[];

    @doc("自己紹介や経歴の概要(空白だけは指定できない)。nullでクリア")
    bio?: string | null;

    @doc("プロフィール画像のURL(http か https)。URL を保存するだけで、画像のファイルは受け取らない。nullでクリア")
    @maxLength(500)
    imageUrl?: string | null;

    @doc("実務経験年数。nullでクリア")
    @minValue(0)
    @maxValue(100)
    yearsOfExperience?: int32 | null;

    @doc("保有資格名の一覧 (テキスト管理)。指定した一覧で置き換える。空白だけの要素と、同じ要素の繰り返しは指定できない")
    certifications?: string[];
  }

  @doc("""
    スタッフプロフィール一覧リクエスト - 全サロンのスタッフを対象に、絞り込み条件とページネーションを指定する。対象と並びは list に書く
    """)
  model StaffProfileSearchRequest {
    @query
    @doc("1ページあたりの取得件数上限")
    @minValue(1)
    @maxValue(100)
    limit?: int32 = 20;

    @query
    @doc("取得開始位置を示すカーソル")
    cursor?: string;

    @query
    @doc("所属サロンの ID による絞り込み。存在しないサロンと、削除されたサロンを指定した場合は、エラーではなく空の一覧を返す")
    salonId?: SalonId;

    @query
    @doc("得意分野による絞り込み(空白だけは指定できない)。specialties のどれかの要素が、指定した値と完全に一致するスタッフに一致する。大文字と小文字、前後の空白も区別する")
    @minLength(1)
    specialty?: string;

    @query
    @doc("所属サロンの市区町村名(サロンの city)による絞り込み(完全一致。空白だけは指定できない)")
    @minLength(1)
    @maxLength(100)
    city?: string;
  }

  @doc("""
    サロンロール区分 - サロンに属するアカウントのロール。スタッフへの招待で与え、スタッフのアカウントの操作で変える
    
    owner: オーナー - サロンの所有者。スタッフ台帳を扱い、スタッフを招待できる
    manager: マネージャー - サロンの管理業務を担当する
    staff: スタッフ - 施術を提供するサロン従業員
    """)
  enum SalonRoleType {
    owner,
    manager,
    staff,
  }

  @doc("""
    スタッフ招待作成リクエスト - 宛先は、スタッフ台帳のメールアドレス(スタッフの email)で、リクエストでは指定できない。
    招待のロールを変えるときは、招待し直す
    """)
  model StaffInvitationCreateRequest {
    @doc("招待を受け入れるか、招待に参加したアカウントが持つロール。owner を指定できるのは管理者だけ")
    role: SalonRoleType;
  }

  @doc("""
    スタッフへの招待 - スタッフが、自分のログインアカウントをスタッフに紐づけるための招待。
    1人のスタッフが持てる招待は1つまで。受け入れられた招待、参加された招待、取り消された招待は残らない。
    メールで送ったトークンは返さない
    """)
  model StaffInvitationResponse {
    @doc("招待を一意に識別するID。招待し直すたびに変わる")
    id: StaffInvitationId;

    @doc("招待されたスタッフのID")
    staffId: StaffId;

    @doc("招待メールの宛先。招待した時点の、台帳のメールアドレス。受け入れると、このメールアドレスのアカウントが作られる")
    email: string;

    @doc("招待を受け入れるか、招待に参加したアカウントが持つロール")
    role: SalonRoleType;

    @doc("招待の有効期限 (UTC)。招待してから7日後。この日時から、招待は使えない")
    expiresAt: utcDateTime;

    @doc("招待した日時 (UTC)")
    createdAt: utcDateTime;
  }

  @doc("""
    スタッフのアカウント - スタッフに紐づいているログインアカウントのうち、サロンの側に見せる項目。
    招待したスタッフがログインできているか、2要素認証を設定しているかを、サロンが確かめるためのもの。1人のスタッフが持てるアカウントは1つまで。
    認証に使う値(パスワード、2要素認証のシークレットなど)と、ログインの記録(失敗回数、IPアドレス)は返さない。
    status、twoFactorStatus、lastLoginAt は読むだけで、ロックの解除と2要素認証のリセットは、管理者のオペレーションで行う
    """)
  model StaffAccountResponse {
    @doc("アカウント(ユーザー)を一意に識別するID。台帳のスタッフの userId と同じ値")
    id: UserId;

    @doc("ログインに利用するメールアドレス。招待の宛先だったメールアドレスで、そのあと台帳のメールアドレスを変えても変わらない。サロンの側からは変更できない")
    email: string;

    @doc("アカウントのロール。サロンに対してできることを決める")
    role: SalonRoleType;

    @doc("アカウントの稼働状態")
    status: UserAccountStatusType;

    @doc("2要素認証の設定状態。enabled のとき、ログインにコードが必要")
    twoFactorStatus: TwoFactorStatusType;

    @doc("直近のログイン日時 (UTC)。一度もログインしていない場合はnull")
    lastLoginAt: utcDateTime | null;

    @doc("アカウントの作成日時 (UTC)")
    createdAt: utcDateTime;

    @doc("アカウントの最終更新日時 (UTC)")
    updatedAt: utcDateTime;
  }

  @doc("""
    スタッフのアカウントの更新リクエスト - 変えられるのはロールだけ
    """)
  model StaffAccountUpdateRequest {
    @doc("新しいロール。owner を指定できるのは管理者だけ")
    role?: SalonRoleType;
  }
}
