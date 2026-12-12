import "@typespec/http";
import "./_shared/common.tsp";

using TypeSpec.Http;

namespace BeautySalon.Models {
  @doc("""
    ユーザーロール区分 - アカウントの役割。何を扱えるかは、ロールと、サロンのロール(owner、manager、staff)なら紐づいたスタッフのサロンで決まる。実行できるロールは、オペレーションごとに示してある
    
    customer: 顧客 - 自分のプロフィール、予約、レビューを扱う
    staff: スタッフ - 紐づいたスタッフのサロンのメンバー。日々の記録を扱う
    manager: マネージャー - 紐づいたスタッフのサロンのメンバー。staff の扱うものに加えて、サロンの設定と、記録の削除や取り消しを扱う
    admin: 管理者 - すべてのサロンと、プラットフォームで1つの操作を扱う
    owner: オーナー - 紐づいたスタッフのサロンのメンバー。manager の扱うものに加えて、スタッフ台帳と、スタッフのアカウントを扱う
    """)
  enum UserRoleType {
    customer,
    staff,
    manager,
    admin,
    owner,
  }

  @doc("""
    ユーザーアカウントステータス区分 - アカウントを利用できるかどうか。発行済みのトークンを使えるのは、active と locked のアカウントだけ。ログインできるのは、active のアカウントと、ロックが明けた locked のアカウントだけ
    
    active: アクティブ - 利用できる
    unverified: メール未確認 - 登録して、メールアドレスの確認が済んでいない。確認すると active になる
    locked: ロック - パスワードやコードを続けて誤って、ロックされた。ロックが止めるのは、パスワードとコードの確認(新しいログインなど)。ロックが明けたあとの正しいログイン、パスワードの再設定、管理者によるロックの解除で active に戻る
    """)
  enum UserAccountStatusType {
    active,
    unverified,
    locked,
  }

  @doc("""
    2要素認証ステータス区分 - 2要素認証の設定の状態
    
    disabled: 無効 - 設定していない。ログインにコードは要らない
    pending: 設定中 - 設定を始めて、認証アプリのコードでの確認が済んでいない。ログインにコードは要らない
    enabled: 有効 - ログインにコードが要る
    """)
  enum TwoFactorStatusType {
    disabled,
    pending,
    enabled,
  }

  @doc("""
    ユーザーレスポンス - ログインアカウントを表す。
    パスワード、2要素認証のシークレットとバックアップコード、メールで送ったトークンは含まない
    """)
  model UserResponse {
    @doc("ユーザーを一意に識別するID。")
    id: UserId;

    @doc("ログインに使うメールアドレス。小文字で返す。同じメールアドレスのアカウントは、1つだけ。")
    email: string;

    @doc("アカウントのロール。顧客のアカウントは登録で、サロンのロールのアカウントはスタッフへの招待で作られる。")
    role: UserRoleType;

    @doc("アカウントを利用できるかどうか。")
    status: UserAccountStatusType;

    @doc("メールアドレスが確認済みかどうか。")
    emailVerified: boolean;

    @doc("最後にパスワードを変更した日時。パスワード変更履歴がない場合はnull。")
    lastPasswordChange: utcDateTime | null;

    @doc("2要素認証の設定状態。enabled のとき、ログインにコードが必要。")
    twoFactorStatus: TwoFactorStatusType;

    @doc("パスワードと、2要素認証のコードを、続けて誤った回数。ログイン、パスワードの変更、2要素認証の設定での誤りを、まとめて数える。正しいログイン、パスワードの再設定と変更、管理者によるロックの解除、メールアドレスが未確認のアカウントの登録し直し(register)とスタッフの招待の受け入れ(acceptStaffInvitation)で0に戻る。")
    failedLoginAttempts: int32;

    @doc("ロックが明ける日時。この日時を過ぎると、ロックは明けている。ロックされたことがない場合と、正しいログイン、パスワードの再設定、管理者によるロックの解除、メールアドレスが未確認のアカウントの登録し直し(register)とスタッフの招待の受け入れ(acceptStaffInvitation)のあとはnull。status が locked で、この値が null のアカウントは、管理者が解除するまでロックされている。")
    lockedUntil: utcDateTime | null;

    @doc("直近のログイン日時。一度もログインしていない場合はnull。")
    lastLoginAt: utcDateTime | null;

    @doc("直近ログイン時のIPアドレス。ログイン履歴がない場合はnull。")
    lastLoginIp: string | null;

    @doc("顧客のアカウントがプロフィールにしている、顧客の ID。顧客のアカウントが自分のプロフィールを作るまでと、台帳でその顧客が削除されてから、もう一度作るまではnull。顧客以外のロールのアカウントでもnull。")
    customerId: CustomerId | null;

    @doc("サロンのロール(owner、manager、staff)のアカウントに紐づく、スタッフの ID。アカウントは、このスタッフのサロンのメンバーになる。紐づけを解除されたアカウントと、顧客と管理者のアカウントではnull。")
    staffId: StaffId | null;

    @doc("ユーザーアカウント作成日時。")
    createdAt: utcDateTime;

    @doc("ユーザー情報の最終更新日時。")
    updatedAt: utcDateTime;
  }

  @doc("""
    セッションレスポンス - ログインして始まり、ログアウト、無効化、有効期限で終わる、1つのログインを表す。
    トークンは含まない。トークンを返すのは、発行したログインとトークン再発行のレスポンスだけ
    """)
  model SessionResponse {
    @doc("セッションを一意に識別するID。")
    id: SessionId;

    @doc("セッション所有者のユーザーID。")
    userId: UserId;

    @doc("ログインしたときの接続元IPアドレス。")
    ipAddress: string;

    @doc("ログインしたときの User-Agent ヘッダーの値。ヘッダーがなかった場合はnull")
    userAgent: string | null;

    @doc("現在のアクセストークンの有効期限。発行から15分後で、セッションの有効期限(refreshExpiresAt)が先に来る場合は、その日時。")
    expiresAt: utcDateTime;

    @doc("セッションそのものの有効期限。ログイン時に、ログインの rememberMe で決まり、トークンを再発行しても延びない。この日時を過ぎると、アクセストークンも使えず(401、コード 1004)、再発行もできない。")
    refreshExpiresAt: utcDateTime;

    @doc("最後にトークンを発行した(ログインまたは再発行した)日時。リクエストのたびには変わらない。")
    lastActivityAt: utcDateTime;

    @doc("セッション作成日時(ログインした日時)。")
    createdAt: utcDateTime;

    @doc("このリクエストを認証したセッションなら true。クライアントはセッションの ID を知らないので、画面は、この値で「この端末」を示す。")
    current: boolean;
  }

  @doc("""
    セッション一覧リクエスト - ページネーションを指定する。対象と並びは getSessions に書く
    """)
  model SessionSearchRequest {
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
    新規ユーザー登録リクエスト。
    登録したアカウントのロールは customer になる。ロールは、リクエストで指定できない
    """)
  model AuthRegisterRequest {
    @doc("登録に使用するメールアドレス。大文字と小文字を区別せず、小文字にして扱う")
    @format("email")
    @maxLength(255)
    email: string;

    @doc("""
      設定するパスワード。文字種の組み合わせは求めない。同じ文字を別のコードポイントの並びで入力しても同じパスワードになるように、NFC に正規化して扱い、長さも、正規化したあとのコードポイントの数で数える(ログインなどで確かめるパスワードも同じ)。
      NIST SP 800-63B-4 (3.1.1.2) と OWASP Authentication Cheat Sheet に従い、パスワードが唯一の認証要素になる場合の最小の長さを15文字とし、64文字以上のパスワードも受け付ける。
      推測されやすいパスワードは指定できない(400。rule は blocklisted)。比べるのはパスワードの全体で、一部に含むだけなら指定できる。指定できないのは、次のもの。
      - メールアドレスそのものと、メールアドレスの @ より前(大文字と小文字、空白、記号の違いは無視する)
      - 同じ文字の繰り返しと、8文字以下の並びの繰り返し(aaaaaaaaaaaaaaaa、abc123abc123abc123)
      - 連続した文字の並び(123456789012345、abcdefghijklmnop。Unicode の符号位置で隣り合う文字の、昇順と降順で、かなや、基本多言語面の外の文字も同じ)と、キーボードの並び(qwertyuiopasdfgh)
      - 長いパスワードの例として広く知られているもの(correct horse battery staple など)
      - password という語そのものと、そのあとに数字だけを続けたもの(password1234567890、Passw0rd 2026 1118。大文字と小文字、空白、記号の違いを無視し、o を 0 に替えたものも含む)。ほかの語と組み合わせたもの(password of the salon など)は指定できる
      """)
    @minLength(15)
    @maxLength(128)
    password: string;
  }

  @doc("ログインリクエスト。")
  model AuthLoginRequest {
    @doc("ログインに使用するメールアドレス。大文字と小文字を区別しない。")
    @format("email")
    @maxLength(255)
    email: string;

    @doc("""
      ログインのパスワード。
      パスワードを設定するときの規則(15文字以上で、推測されやすくないこと)は、登録、再設定、変更、招待の受け入れで確かめ、ログインでは確かめない。規則より前に設定したパスワードでも、ログインできる
      """)
    @minLength(1)
    @maxLength(128)
    password: string;

    @doc("セッションを長く保つかどうか。false の場合はログインから8時間、true の場合は30日でセッションが終わる。")
    rememberMe: boolean;

    @doc("2要素認証が有効(enabled)なアカウントで指定する、認証アプリのコードか、バックアップコード。6桁の数字は認証アプリのコードとして、それ以外はバックアップコードとして確かめる。バックアップコードは、大文字と小文字、ハイフン、空白を区別しない。2要素認証が有効でないアカウントでは、値を無視する。コードがない場合はnull")
    @minLength(1)
    @maxLength(64)
    twoFactorCode: string | null;
  }

  @doc("""
    ログインレスポンス - ログインとトークン再発行で発行したトークンと、ユーザー情報を返す。
    トークンはこのレスポンスでのみ返し、ほかのレスポンスには含めない
    """)
  model AuthLoginResponse {
    @doc("API呼び出しに利用するアクセストークン。Authorization ヘッダーに Bearer として指定する。ランダムに生成した不透明な値で、クライアントは内容を解釈しない")
    accessToken: string;

    @doc("アクセストークン再発行に使用するリフレッシュトークン。不透明な値で、再発行に使用すると以後は使用できない")
    refreshToken: string;

    @doc("トークン種別。常にBearer。")
    token: "Bearer";

    @doc("アクセストークンが有効な残り時間(秒)。アクセストークンの有効期限(SessionResponse.expiresAt)までの秒数。")
    expiresIn: int32;

    @doc("ログインしたユーザーの情報。")
    user: UserResponse;
  }

  @doc("アクセストークンを再発行するためのリクエスト。")
  model AuthTokenRefreshRequest {
    @doc("ログインまたは前回の再発行で受け取ったリフレッシュトークン。")
    @minLength(1)
    @maxLength(255)
    refreshToken: string;
  }

  @doc("パスワード再設定メールの送信を要求するリクエスト。")
  model AuthPasswordForgotRequest {
    @doc("対象アカウントのメールアドレス。")
    @format("email")
    @maxLength(255)
    email: string;
  }

  @doc("パスワード再設定トークンが有効かどうかを確認するリクエスト。")
  model AuthPasswordResetVerifyRequest {
    @doc("メールで受け取った再設定トークン。")
    @minLength(1)
    @maxLength(255)
    token: string;
  }

  @doc("パスワード再設定を確定するためのリクエスト。")
  model AuthPasswordResetConfirmRequest {
    @doc("メールで受け取った再設定トークン。")
    @minLength(1)
    @maxLength(255)
    token: string;

    @doc("新しいパスワード。規則は登録時のパスワード(AuthRegisterRequest.password)と同じ")
    @minLength(15)
    @maxLength(128)
    newPassword: string;
  }

  @doc("スタッフへの招待のトークンが使えるかどうかを確認するリクエスト。")
  model AuthStaffInvitationVerifyRequest {
    @doc("メールで受け取った招待トークン。")
    @minLength(1)
    @maxLength(255)
    token: string;
  }

  @doc("ログインしているアカウントで、スタッフへの招待に参加するためのリクエスト。")
  model AuthStaffInvitationJoinRequest {
    @doc("メールで受け取った招待トークン。")
    @minLength(1)
    @maxLength(255)
    token: string;
  }

  @doc("スタッフへの招待を受け入れて、ログインアカウントを作るためのリクエスト。")
  model AuthStaffInvitationAcceptRequest {
    @doc("メールで受け取った招待トークン。")
    @minLength(1)
    @maxLength(255)
    token: string;

    @doc("設定するパスワード。規則は登録時のパスワード(AuthRegisterRequest.password)と同じ")
    @minLength(15)
    @maxLength(128)
    password: string;
  }

  @doc("メールアドレス確認メールの送信を要求するリクエスト。")
  model AuthEmailVerificationSendRequest {
    @doc("確認メールの送信先となるアカウントのメールアドレス。")
    @format("email")
    @maxLength(255)
    email: string;
  }

  @doc("メールアドレス確認を完了させるリクエスト。")
  model AuthEmailVerificationConfirmRequest {
    @doc("メールに記載された確認トークン。")
    @minLength(1)
    @maxLength(255)
    token: string;
  }

  @doc("ログイン中ユーザーがパスワードを変更するためのリクエスト。")
  model AuthPasswordChangeRequest {
    @doc("本人を確かめるための、現在のパスワード。")
    @minLength(1)
    @maxLength(128)
    currentPassword: string;

    @doc("変更後の新しいパスワード。規則は登録時のパスワード(AuthRegisterRequest.password)と同じ。現在のパスワードと同じ値は指定できない")
    @minLength(15)
    @maxLength(128)
    newPassword: string;
  }

  @doc("2要素認証を有効化する際の認証リクエスト。")
  model AuthTwoFactorEnableRequest {
    @doc("本人を確かめるための、現在のパスワード。")
    @minLength(1)
    @maxLength(128)
    password: string;
  }

  @doc("""
    2要素認証の設定情報を返すレスポンス。
    シークレットとバックアップコードはこのレスポンスでのみ返し、ほかのレスポンスには含めない
    """)
  model AuthTwoFactorSetupResponse {
    @doc("認証アプリに登録するための otpauth:// の URI。QRコードにして表示する。シークレットと、コードの方式を含む。方式は、認証アプリが前提にしている既定値(TOTP。SHA-1、6桁、30秒)で、ほかの値を無視するアプリでも使える。")
    qrCodeUrl: string;

    @doc("手で登録するためのシークレット(Base32 の32文字)。")
    secret: string;

    @doc("復旧用バックアップコード一覧(10個)。XXXX-XXXX-XXXX-XXXX の形で、認証アプリのコードの代わりに、それぞれ1回だけ使える。")
    backupCodes: string[];
  }

  @doc("2要素認証の設定を確定するリクエスト。")
  model AuthTwoFactorVerifyRequest {
    @doc("認証アプリが表示したコード。バックアップコードは指定できない。")
    @pattern("^[0-9]{6}$")
    code: string;
  }

  @doc("バックアップコードを再発行する際の確認リクエスト。")
  model AuthTwoFactorBackupCodesRequest {
    @doc("認証アプリが表示したコード(6桁の数字)か、バックアップコード。確かめ方は、ログインの twoFactorCode と同じ。")
    @minLength(1)
    @maxLength(64)
    code: string;
  }

  @doc("2要素認証を無効化する際の確認リクエスト。")
  model AuthTwoFactorDisableRequest {
    @doc("本人を確かめるための、現在のパスワード。")
    @minLength(1)
    @maxLength(128)
    password: string;

    @doc("認証アプリが表示したコード(6桁の数字)か、バックアップコード。確かめ方は、ログインの twoFactorCode と同じ。")
    @minLength(1)
    @maxLength(64)
    code: string;
  }

  @doc("""
    バックアップコード再発行のレスポンス。
    バックアップコードはこのレスポンスでのみ返し、ほかのレスポンスには含めない
    """)
  model AuthTwoFactorBackupCodesResponse {
    @doc("新しく発行した復旧用バックアップコード一覧(10個)。それまでのバックアップコードは使用できない。")
    backupCodes: string[];
  }
}
