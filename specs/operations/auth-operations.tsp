import "@typespec/http";
import "@typespec/rest";
import "@typespec/openapi3";
import "../models/auth.tsp";
import "../models/staff.tsp";
import "../models/_shared/common.tsp";
import "../models/_shared/common-api-patterns.tsp";

using TypeSpec.Http;
using TypeSpec.Rest;
using TypeSpec.OpenAPI;
using BeautySalon.Models;

namespace BeautySalon.Operations {
  @route("/api/v1/auth")
  @tag("Authentication")
  namespace AuthOperations {
    interface AuthCrud {
      @doc("顧客のアカウントの登録を受け付けます。メールアドレスが登録済みかどうかにかかわらず同じ応答(204)を返し、応答から登録の有無が分からないようにします。値が規則に合わない場合の400も、登録の有無にかかわらず返します。メールアドレスが未登録の場合は、ロール customer、状態 unverified のアカウントを作り、確認メールを送ります。メールアドレスを確認するまで、ログインできません。メールアドレスが未確認のまま登録されている場合は、前回の確認メールから60秒以上たっていれば、パスワードを今回の値に置き換えて、確認メールを送り直します(それまでの確認トークンは使えなくなります)。他人が先に登録していても、メールを受け取れる本人が登録したパスワードが残るようにするためです。60秒以内の場合と、未確認でないアカウントがある場合は、何も変えず、何も送りません。セッションは発行しません。")
      @summary("Register a user")
      @route("/register")
      @useAuth(NoAuth)
      @post
      register(@body request: AuthRegisterRequest):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | RequestBodyErrors
        | PublicErrors;

      @doc("メールアドレスとパスワードで認証し、セッションを作って、アクセストークンとリフレッシュトークンを発行します。メールアドレスは大文字と小文字を区別しません。認証に失敗した場合は、原因(メールアドレスが未登録、パスワードの誤り、ロック中、アカウントの状態が unverified・inactive・suspended)にかかわらず、同じ内容の401(コード 1002)を返します。パスワードを続けて5回誤ると、アカウントを15分間ロックします。ロック中は、正しいパスワードでも失敗し、誤りを数えません。ロックが明けたあとも、誤るたびに15分間ロックします。ログインに成功すると、失敗回数は0に戻り、状態が locked のアカウントは active に戻ります。2要素認証が有効(enabled)なアカウントでは、パスワードが正しくても、twoFactorCode が null の場合、誤っている場合、すでに使われている場合は、401(コード 1007)を返します。コード 1007 は、パスワードが正しいときにだけ返るので、クライアントがコードの入力を求める合図になります。twoFactorCode が null の場合は失敗回数に数えず、誤ったコードは、パスワードの誤りと同じ回数に数えます。パスワードが誤っている場合は、コードが正しくても401(コード 1002)で、そのコードは使ったことになりません。バックアップコードでログインすると、そのコードは使えなくなり、残りの個数をメールで知らせます。links は null です。")
      @summary("Log in")
      @route("/login")
      @useAuth(NoAuth)
      @post
      login(@body request: AuthLoginRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<AuthLoginResponse>;
          }
        | ProblemResponse<400>
        | UnauthenticatedResponse
        | RequestBodyErrors
        | PublicErrors;

      @doc("リフレッシュトークンを確かめ、同じセッションに、新しいアクセストークンとリフレッシュトークンを発行します。使ったリフレッシュトークンと、それまでのアクセストークンは、以後使えません。セッションの有効期限(refreshExpiresAt)は延びません。リフレッシュトークンに当たるセッションがない場合、セッションが終了している場合、アカウントの状態が active でも locked でもない場合は、401(コード 1004)を返します。同じリフレッシュトークンで同時に要求すると、成功するのは1件で、ほかは401です。links は null です。")
      @summary("Refresh the access token")
      @route("/refresh")
      @useAuth(NoAuth)
      @post
      refreshToken(@body request: AuthTokenRefreshRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<AuthLoginResponse>;
          }
        | ProblemResponse<400>
        | UnauthenticatedResponse
        | RequestBodyErrors
        | PublicErrors;

      @doc("このリクエストを認証したセッションを終了します。そのアクセストークンとリフレッシュトークンは、以後使えません。")
      @summary("Log out")
      @route("/logout")
      @post
      logout():
        | {
            @statusCode statusCode: 204;
          }
        | SessionErrors;

      @doc("ログイン中のユーザーのアカウントを取得します。links.self は、このオペレーションの URL です。")
      @summary("Get the current user")
      @route("/me")
      @get
      getCurrentUser():
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<UserResponse>;
          }
        | SessionErrors;

      @doc("パスワード再設定メールの送信を要求します。アカウントの有無にかかわらず、同じ応答(204)を返します。メールを送るのは、メールアドレスのアカウントがあり、状態が active か unverified の場合と、期限のあるロック(状態が locked で、lockedUntil が null でない)の場合だけです。再設定トークンの有効期間は30分で、1回だけ使えます。もう一度要求すると、それまでのトークンは使えなくなります。同じアカウントへの送信は60秒に1通までで、それより短い間隔の要求では、何も送りません。要求しただけでは、アカウントは何も変わりません(ロックもしません)。")
      @summary("Request a password reset")
      @route("/forgot-password")
      @useAuth(NoAuth)
      @post
      forgotPassword(@body request: AuthPasswordForgotRequest):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | RequestBodyErrors
        | PublicErrors;

      @doc("パスワード再設定トークンが、まだ使えるかどうかを確かめます。新しいパスワードを尋ねる前に、画面がそれを示せるようにするためのもので、トークンは消費しません。使える場合は204を返します。使えない場合(存在しない、使用済み、有効期限切れ、新しいトークンで置き換えられた、アカウントがパスワードを再設定できる状態でなくなった)は、理由を区別せずに400を返します。トークンが URL やアクセスログに残らないよう、本文で受け取ります。")
      @summary("Verify a password reset token")
      @route("/reset-password/verify")
      @useAuth(NoAuth)
      @post
      verifyResetToken(@body request: AuthPasswordResetVerifyRequest):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | RequestBodyErrors
        | PublicErrors;

      @doc("メールで受け取った再設定トークンで、新しいパスワードを設定します。成功すると、トークンは使えなくなり、そのユーザーのすべてのセッションを終了します。ログインの失敗回数とロックを解除し、メールアドレスが未確認の場合は確認済みにします(トークンをメールで受け取れたことが、メールアドレスの確認になるため。状態が unverified のアカウントは active になります)。2要素認証の設定は変えないので、有効にしているアカウントは、再設定のあとも、ログインにコードが要ります。セッションは発行しません。パスワードが変わったことを、メールで知らせます。トークンが使えない場合(verifyResetToken と同じ場合)と、新しいパスワードが規則に合わない場合は、400を返します。")
      @summary("Reset the password")
      @route("/reset-password")
      @useAuth(NoAuth)
      @post
      resetPassword(@body request: AuthPasswordResetConfirmRequest):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | RequestBodyErrors
        | PublicErrors;

      @doc("メールアドレスの確認メールの送信を要求します。アカウントの有無や、確認が済んでいるかどうかにかかわらず、同じ応答(204)を返します。メールを送るのは、メールアドレスのアカウントがあり、メールアドレスが未確認の場合だけです。確認トークンの有効期間は24時間で、送るたびに、それまでのトークンは使えなくなります。同じアカウントへの送信は60秒に1通までで、それより短い間隔の要求では、何も送りません。メールアドレスが未確認のアカウントはログインできないので、認証なしで呼べます。")
      @summary("Send a verification email")
      @route("/verify-email/send")
      @useAuth(NoAuth)
      @post
      sendEmailVerification(@body request: AuthEmailVerificationSendRequest):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | RequestBodyErrors
        | PublicErrors;

      @doc("メールで受け取った確認トークンで、メールアドレスの確認を完了します。emailVerified を true にし、状態が unverified のアカウントを active にします(ほかの状態は変えません)。トークンは1回だけ使えます。トークンが使えない場合(存在しない、使用済み、有効期限切れ、新しいトークンで置き換えられた)は、理由を区別せずに400を返します。")
      @summary("Confirm the email address")
      @route("/verify-email/confirm")
      @useAuth(NoAuth)
      @post
      confirmEmailVerification(
        @body request: AuthEmailVerificationConfirmRequest,
      ):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | RequestBodyErrors
        | PublicErrors;

      @doc("メールで受け取ったスタッフへの招待のトークンが使えるかどうかを確かめ、招待の内容を返します。パスワードを入力する画面が、入力の前に、招待の宛先(作られるアカウントのメールアドレス)とロールを表示するためのものです。アカウントをまだ持たない人が使うので、認証なしで呼べます。トークンは消費しません。トークンが存在しない、すでに使われた、有効期限が切れている、取り消された、新しい招待で置き換えられた、スタッフが招待できる状態でない(削除された、無効になった、アカウントに紐づいた、台帳のメールアドレスが招待の宛先と違う)、サロンが削除された場合は、理由を区別せずに400を返します。レスポンスの links は、招待の受け方を示します。宛先のメールアドレスにアカウントがない(または、未確認の登録だけがある)場合は accept(パスワードを設定してアカウントを作る)、宛先のメールアドレスに、サロンのロール(owner、manager、staff)を持ち、どのサロンにも属していないアカウントがある場合は join(そのアカウントでログインして参加する)です。宛先のメールアドレスに、それ以外のアカウント(顧客、管理者、サロンに属しているスタッフ)がある場合は409(コード 3002)を返します。")
      @summary("Verify a staff invitation token")
      @route("/staff-invitation/verify")
      @useAuth(NoAuth)
      @post
      verifyStaffInvitation(@body request: AuthStaffInvitationVerifyRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<StaffInvitationResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | PublicErrors;

      @doc("メールで受け取ったトークンで、スタッフへの招待を受け入れ、ログインアカウントを作ります。アカウントのメールアドレスは招待メールの宛先、ロールは招待のロールで、招待されたスタッフに紐づきます。トークンを受け取れたことがメールアドレスの確認になるので、アカウントは確認済み(active)で作られます。宛先のメールアドレスに、削除されたアカウントだけがある場合も、アカウントを作ります。宛先のメールアドレスで登録され、メールアドレスが未確認のままのアカウント(顧客にもスタッフにも紐づいていないもの)がある場合は、そのアカウントを招待のアカウントにします(パスワードを置き換えます。それまでの確認メールとパスワード再設定のトークンは使えなくなり、ロックは解除され、そのアカウントのセッションは終了します)。成功すると、招待は消え、トークンは使えなくなります。セッションは発行しないので、利用者は、このあとログインします。ログインの規則(2要素認証、試行回数の制限)を1か所に保つためで、パスワードの再設定と同じです。トークンが使えない場合(verifyStaffInvitation と同じ場合)と、パスワードが規則に合わない場合は、400を返します。パスワードが規則に合わなかった場合、招待は残ります。宛先のメールアドレスに、未確認でないアカウントがすでにある場合は409(コード 3002)を返し、招待は残ります。招待に参加できるアカウントでも同じです。招待のトークンは、すでにあるアカウントのパスワードの代わりにならないからです。そのアカウントは、ログインして joinStaffInvitation を使います。")
      @summary("Accept a staff invitation")
      @route("/staff-invitation/accept")
      @useAuth(NoAuth)
      @post
      acceptStaffInvitation(@body request: AuthStaffInvitationAcceptRequest):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | PublicErrors;

      @doc("ログインしているアカウントで、メールで受け取ったスタッフへの招待に参加します。アカウントを、招待されたスタッフに紐づけ、ロールを招待のロールにします。それまで紐づいていたスタッフからは外れ、前のロールは引き継ぎません(前のサロンの owner も、staff として招待されれば staff になります)。前のスタッフが無効だった場合、そのスタッフはアカウントのないスタッフに戻り、在籍に戻せば、また招待できます。パスワード、2要素認証、セッションは変わりません。発行済みのアクセストークンのまま、次のリクエストから、招待のサロンのメンバーとして扱います。成功すると、招待は消え、トークンは使えなくなります。参加できるのは、サロンのロール(owner、manager、staff)を持ち、どのサロンにも属していないアカウント(紐づけを外された、紐づいているスタッフが削除された・無効になった、そのサロンが削除された)です。顧客と管理者のアカウントには403を返します。サロンに属しているアカウントと、招待の宛先がアカウントのメールアドレスでない場合は409(コード 3003)を返し、招待は残ります。宛先が違う場合、応答に宛先は出さず、宛先のアカウントは、そのあとも参加できます。トークンが使えない場合(verifyStaffInvitation と同じ場合)は、理由を区別せずに400を返します。")
      @summary("Join a staff invitation with the signed-in account")
      @route("/staff-invitation/join")
      @post
      joinStaffInvitation(@body request: AuthStaffInvitationJoinRequest):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("現在のパスワードで本人を確かめ、新しいパスワードに変えます。成功すると、そのユーザーのほかのセッションを終了し(このリクエストのセッションは続きます)、発行済みのパスワード再設定トークンを使えなくし、パスワードが変わったことをメールで知らせます。2要素認証の設定は変えません。現在のパスワードの誤りは、ログインと同じ失敗回数に数え、ログインと同じようにロックします(ロック中は、正しいパスワードでも確認できません)。現在のパスワードを確認できない場合、新しいパスワードが現在のパスワードと同じ場合、新しいパスワードが規則に合わない場合は、400を返します。401ではないので、セッションは続きます。")
      @summary("Change the password")
      @route("/change-password")
      @post
      changePassword(@body request: AuthPasswordChangeRequest):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | RequestBodyErrors
        | SessionErrors;

      @doc("2要素認証の設定を始めます。パスワードで本人を確かめ、認証アプリに登録するシークレットと、バックアップコード(10個)を発行して返し、状態を pending にします。シークレットとバックアップコードを返すのは、このレスポンスだけです。設定は、verifyTwoFactor で認証アプリのコードを確かめると有効になり、それまでは、ログインにコードは要りません。設定中にもう一度呼ぶと、新しいシークレットとバックアップコードに置き換わります。パスワードを確認できない場合は400を、2要素認証がすでに有効な場合は409を返します。パスワードを先に確かめるので、有効なアカウントでも、パスワードが誤っていれば400です。パスワードの誤りは、ログインと同じ失敗回数に数えます。セッションは変わりません。links は null です。")
      @summary("Start two-factor authentication setup")
      @route("/2fa/enable")
      @post
      enableTwoFactor(@body request: AuthTwoFactorEnableRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<AuthTwoFactorSetupResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | SessionErrors;

      @doc("認証アプリが表示したコードを確かめ、設定中(pending)の2要素認証を有効(enabled)にします。認証アプリがシークレットを持っていることを確かめるためのものなので、バックアップコードは使えません。有効にしたことを、メールで知らせます。セッションは変わりません。設定中の2要素認証がない場合は、コードにかかわらず409を返します。コードを確認できない場合は400を返します。誤ったコードは、ログインと同じ失敗回数に数えます。")
      @summary("Confirm two-factor authentication setup")
      @route("/2fa/verify")
      @post
      verifyTwoFactor(@body request: AuthTwoFactorVerifyRequest):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | SessionErrors;

      @doc("パスワードと、コード(認証アプリのコードか、バックアップコード)で本人を確かめ、2要素認証を無効(disabled)にします。シークレットとバックアップコードは消え、無効にしたことをメールで知らせます。セッションは変わりません。認証アプリを使えなくなった利用者は、バックアップコードで無効にしてから、設定し直します。パスワード、2要素認証の状態、コードの順に確かめ、パスワードかコードを確認できない場合は400を、2要素認証が有効でない場合は409を返します。誤りは、ログインと同じ失敗回数に数えます。")
      @summary("Disable two-factor authentication")
      @route("/2fa/disable")
      @post
      disableTwoFactor(@body request: AuthTwoFactorDisableRequest):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | SessionErrors;

      @doc("コード(認証アプリのコードか、バックアップコード)で本人を確かめ、バックアップコード(10個)を発行し直します。それまでのバックアップコードは、使えなくなります。新しいバックアップコードを返すのは、このレスポンスだけで、発行し直したことをメールで知らせます。2要素認証が有効でない場合は409を、コードを確認できない場合は400を返します。誤ったコードは、ログインと同じ失敗回数に数えます。links は null です。")
      @summary("Regenerate backup codes")
      @route("/2fa/backup-codes")
      @post
      generateBackupCodes(@body request: AuthTwoFactorBackupCodesRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<AuthTwoFactorBackupCodesResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | SessionErrors;

      @doc("ログイン中のユーザーのすべてのセッション(このリクエストを認証したセッションを含む)を終了します。")
      @summary("Log out of all sessions")
      @route("/logout-all")
      @post
      logoutAll():
        | {
            @statusCode statusCode: 204;
          }
        | SessionErrors;
    }

    interface SessionCrud {
      @doc("ログイン中のユーザーの、終了していないセッションを、作成日時の新しい順(同時刻はIDの降順)に一覧取得します。利用者が、自分のアカウントがどこでログインしているかを確かめるためのものです。セッションの有効期限(refreshExpiresAt)を過ぎたセッションは含みません。アクセストークンの有効期限が切れていても、再発行できる間のセッションは含みます。ほかのユーザーのセッションは含みません。meta.total は、終了していないセッションの数です。このリクエストを認証したセッションは、current が true です。無効にしたセッションは一覧から消えるので、cursor がそれを指す場合は400(not_found)を返します。その場合は、先頭から読み直します。")
      @summary("List sessions")
      @route("/sessions")
      @get
      getSessions(...SessionSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<SessionResponse>;
          }
        | ProblemResponse<400>
        | SessionErrors;

      @doc("ログイン中のユーザーのセッションを1件無効にします。離れた場所にある端末を、ログアウトさせるためのものです。無効にしたセッションのアクセストークンとリフレッシュトークンは、すぐに使えなくなります。このリクエストを認証したセッション自身も指定できます(ログアウトと同じ結果になります)。指定したセッションが存在しない場合、ほかのユーザーのセッションの場合、すでに終了している場合は、区別せずに404を返します。無効にしたことを、メールでは知らせません。")
      @summary("Revoke a session")
      @route("/sessions/{sessionId}")
      @delete
      revokeSession(@path sessionId: SessionId):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | SessionErrors;
    }
  }

  @route("/api/v1/admin/auth")
  @tag("Admin - Authentication")
  namespace AdminAuthOperations {
    interface AdminAuthCrud {
      @doc("IDを指定して、ユーザーのアカウントを1件取得します。管理者(ロール admin)だけが実行できます(ほかの利用者は403)。管理者自身のアカウントも指定できます。ユーザーが存在しない場合と、削除されている場合は、404を返します。")
      @summary("Get a user")
      @route("/users/{userId}")
      @get
      getUser(@path userId: UserId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<UserResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("ロックされたアカウントのロックを解除します。利用者が、ロックが明けるのを待たずにログインできるようにするためのものです。実行できるのは、ユーザーの取得と同じく、管理者だけです。lockedUntil を null、failedLoginAttempts を0にし、状態が locked の場合は active に戻します(suspended など、ほかの状態は変えません)。利用者のパスワード、2要素認証、セッションは変えません。ロックされていないアカウント(状態が locked でなく、lockedUntil が現在より後でもない)を指定した場合は、409を返します。ロックの期限が過ぎても、状態が locked のままのアカウントは、解除できます。ユーザーが存在しない場合と、削除されている場合は、404を返します。管理者自身のアカウントは、ロックされているかどうかにかかわらず、指定できません(403)。")
      @summary("Unlock a user account")
      @route("/unlock/{userId}")
      @post
      unlockAccount(@path userId: UserId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<UserResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;

      @doc("ユーザーの2要素認証を無効(disabled)にします。認証アプリとバックアップコードの両方を失った利用者が、パスワードだけでログインして、設定し直せるようにするための操作です。実行できるのは、ユーザーの取得と同じく、管理者だけです。シークレットとバックアップコードを消し、利用者にメールで知らせます。本人の依頼でなかったときに、利用者が気づけるようにするためです。利用者のパスワードとセッションは変えません。2要素認証が有効(enabled)でないアカウントを指定した場合は409を返し、設定中(pending)の設定も変えません。ユーザーが存在しない場合と、削除されている場合は、404を返します。管理者自身のアカウントは指定できません(403)。")
      @summary("Reset two-factor authentication of a user")
      @route("/reset-two-factor/{userId}")
      @post
      resetTwoFactor(@path userId: UserId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<UserResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;
    }
  }
}
