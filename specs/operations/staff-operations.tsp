import "@typespec/http";
import "@typespec/rest";
import "@typespec/openapi3";
import "../models/staff.tsp";
import "../models/_shared/common.tsp";
import "../models/_shared/common-api-patterns.tsp";

using TypeSpec.Http;
using TypeSpec.Rest;
using TypeSpec.OpenAPI;
using BeautySalon.Models;

namespace BeautySalon.Operations {
  @route("/api/v1/salons/{salonId}/staff")
  @tag("Staff")
  namespace StaffOperations {
    interface StaffCrud {
      @doc("サロンのスタッフを一覧取得します。登録日時(createdAt)の古い順(同時刻はIDの昇順)に並び、新しいスタッフは末尾に加わります。無効なスタッフ(isActive が false)も含みます。cursor が削除したスタッフを指すときは、その位置から続けます。台帳は、雇用の情報(基本給、歩合率、雇用形態、入社日)と個人の連絡先を含むので、実行できるのは、管理者と、そのサロンの owner だけです(manager と staff、顧客のアカウントは403)。")
      @summary("List staff members")
      @get
      list(@path salonId: SalonId, ...StaffSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<StaffResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("サロンにスタッフを登録します。実行できるのは、スタッフの一覧と同じ利用者です。登録したスタッフは、ログインアカウントに紐づいていません(userId は null)。アカウントは、招待で紐づけます。メールアドレスが同じサロンの削除されていないスタッフと重なる場合と、スタッフコードが同じサロンのスタッフ(削除したスタッフを含む)と重なる場合は409を返します。")
      @summary("Create staff member")
      @post
      create(@path salonId: SalonId, @body request: StaffCreateRequest):
        | {
            @statusCode statusCode: 201;
            @header("Location") location: string;
            @body response: ApiResponse<StaffResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("IDを指定してスタッフを1件取得します。実行できるのは、スタッフの一覧と同じ利用者です。無効なスタッフ(isActive が false)も取得できます。")
      @summary("Get staff member")
      @get
      get(@path salonId: SalonId, @path id: StaffId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<StaffResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("スタッフを更新します。実行できるのは、スタッフの一覧と同じ利用者です。メールアドレスが同じサロンの削除されていないほかのスタッフと重なる場合と、スタッフコードが同じサロンのほかのスタッフ(削除したスタッフを含む)と重なる場合は409を返します。自分自身のスタッフ情報(リクエストしたユーザーのアカウントが紐づいているスタッフ)の isActive を false にする場合も409を返します(ほかの項目と一緒に指定しても同じです)。isActive を false にすると、このスタッフに紐づくログインアカウントは、次のリクエストからサロンへの権限を失い、スタッフは顧客に見せるプロフィールから外れます。true に戻すと、どちらも戻ります。")
      @summary("Update staff member")
      @patch
      update(
        @path salonId: SalonId,
        @path id: StaffId,
        @body request: StaffUpdateRequest,
      ):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<StaffResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("スタッフを削除します。実行できるのは、スタッフの一覧と同じ利用者です。削除したスタッフは戻せません。メールアドレスは別のスタッフの登録と更新に使えるようになり、スタッフコードは使えないままです。このスタッフに紐づくログインアカウントは、次のリクエストからサロンへの権限を失い、スタッフが持っている招待は使えなくなります。自分自身のスタッフ情報(リクエストしたユーザーのアカウントが紐づいているスタッフ)は削除できず、409を返します。終わっていない予約(ステータスが draft・pending・confirmed・in_progress の予約)の担当スタッフであるか、そのいずれかの施術明細を担当しているスタッフも削除できず、409を返します。先に予約を完了、キャンセル、または削除してください。予約の担当スタッフは、日時の変更でほかのスタッフに替えられます(そのスタッフが担当していた施術明細も付け替わります)。施術明細だけを担当しているときは、ほかのスタッフで明細を追加してから、そのスタッフの明細を削除します。")
      @summary("Delete staff member")
      @delete
      delete(@path salonId: SalonId, @path id: StaffId):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;
    }
  }

  @route("/api/v1/salons/{salonId}/staff/{id}/schedules")
  @tag("Staff")
  namespace StaffScheduleOperations {
    interface StaffSchedules {
      @doc("スタッフの勤務スケジュールの行を一覧取得します。毎週の行を月曜から日曜の順に、続けて単日の行を日付の古い順に返します。date を指定すると、その日付に適用される行だけ(0件か1件)を返します。適用される行が休みの行なら、その行を返します。行の数に上限があるため、ページネーションはありません。無効なスタッフ(isActive が false)のスケジュールも読めます。実行できるのは、管理者と、そのサロンの owner・manager、そして自分のスケジュールに限り、そのサロンの staff です。スケジュールの備考には、休みの理由など、本人とシフトを組む人だけが知ればよいことを書くので、staff がほかのスタッフのIDを指定した場合は、そのスタッフが存在しなくても、クエリが誤っていても403を返します。顧客のアカウントも403です。顧客に見せる予約できる枠は、予約のオペレーションが返します。")
      @summary("List the schedules of a staff member")
      @get
      list(
        @path salonId: SalonId,
        @path id: StaffId,
        ...StaffScheduleSearchRequest,
      ):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<StaffSchedule[]>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("スタッフの勤務スケジュール全体を、指定した行の一覧で置き換えます。行はIDを持たず、行を区別するのは曜日と日付だけなので、ほかの更新と違い、指定しなかった行は残りません(メソッドが PATCH ではなく PUT なのは、このためです)。空の配列を指定すると、スケジュールは空になります。過去の日付の行も、指定しなければ消えます。サーバーが、古い行を消すことはありません。一覧で読んだ data は、そのまま本文にできます。同じ曜日の毎週の行、同じ日付の単日の行は、それぞれ1つまでです。1つでも規則に合わない行があれば、何も変更せずに400を返します。レスポンスは、保存後の行を一覧と同じ順で返します(リクエストに書いた順ではありません)。復帰の前にシフトを組めるように、無効なスタッフ(isActive が false)のスケジュールも置き換えられます。シフトを組むのは店長の仕事なので、実行できるのは、管理者と、そのサロンの owner・manager です。staff は、自分のスケジュールも置き換えられません(403)。")
      @summary("Replace the schedules of a staff member")
      @put
      update(
        @path salonId: SalonId,
        @path id: StaffId,
        @body request: StaffScheduleUpdateRequest,
      ):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<StaffSchedule[]>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | RequestBodyErrors
        | CommonErrors;
    }
  }

  @route("/api/v1/salons/{salonId}/staff/{id}/invitation")
  @tag("Staff")
  namespace StaffInvitationOperations {
    interface StaffInvitations {
      @doc("スタッフが持っている招待を取得します。1人のスタッフが持てる招待は1つまでです。画面が期限切れを示して招待し直せるように、有効期限を過ぎた招待も、置き換えるか取り消すまでは返します(expiresAt が過去の日時になります)。招待がない場合(招待していない、受け入れられたか参加された、取り消した)は404を返します。実行できるのは、スタッフ台帳と同じく、管理者と、そのサロンの owner です(manager と staff、顧客のアカウントは403)。owner は、管理者が作った owner への招待も取得できます。links.self は招待を、links.staff は台帳のスタッフを指します。")
      @summary("Get the invitation of a staff member")
      @get
      get(@path salonId: SalonId, @path id: StaffId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<StaffInvitationResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("スタッフを招待し、台帳のメールアドレスに、1回だけ使えるリンクのメールを送ります。受け取った本人が、パスワードを設定してアカウントを作るか(acceptStaffInvitation)、すでに持っているスタッフのアカウントでログインして参加すると(joinStaffInvitation)、招待のロールのアカウントがスタッフに紐づきます。すでに招待がある場合は、新しい招待で置き換えます(それまでのトークンは使えなくなります)。招待の有効期間は7日です。スタッフが私用のメールを読むのは、休みの日だけのこともあるからです。トークンでできるのは、宛先のアカウントを1つ作ることと、宛先のアカウントにログインしている人がそのアカウントを紐づけることだけで、招待した人は、いつでも取り消せます。応答は、宛先のメールアドレスにアカウントがあるかどうかで変わりません。招待できる人が、台帳に任意のメールアドレスでスタッフを登録して招待し、そのメールアドレスにアカウントがあるかを調べられないようにするためです。アカウントがあることは、トークンを持つ人、つまりそのメールボックスを読める人にだけ、verifyStaffInvitation と acceptStaffInvitation の応答で伝えます。実行できるのは、招待の取得と同じ利用者です。owner のロールを与えられるのは管理者だけで、サロンの owner が指定すると403を返します。スタッフがすでにログインアカウントに紐づいている場合、スタッフが無効(isActive が false)の場合、スタッフが持っている招待のメールから60秒たっていない場合は409を返します(この順に確かめます)。60秒たっていない場合、前の招待はそのまま残ります。60秒の間隔は、二重の送信と、招待し直しの繰り返しを止めるためのものです。有効期限を過ぎた招待は、60秒を待たずに置き換えられます。links は、招待の取得と同じです。")
      @summary("Invite a staff member")
      @post
      create(
        @path salonId: SalonId,
        @path id: StaffId,
        @body request: StaffInvitationCreateRequest,
      ):
        | {
            @statusCode statusCode: 201;
            @header("Location") location: string;
            @body response: ApiResponse<StaffInvitationResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("スタッフが持っている招待を取り消します。メールで送ったトークンは使えなくなります。有効期限を過ぎた招待も取り消せます。取り消したあとは、60秒を待たずに招待し直せます。招待がない場合は404を返します。実行できるのは、招待の取得と同じ利用者です。")
      @summary("Revoke the invitation of a staff member")
      @delete
      delete(@path salonId: SalonId, @path id: StaffId):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;
    }
  }

  @route("/api/v1/salons/{salonId}/staff/{id}/account")
  @tag("Staff")
  namespace StaffAccountOperations {
    interface StaffAccounts {
      @doc("スタッフに紐づいているアカウントを取得します。スタッフのアカウントは、招待の受け入れか参加でそのスタッフに紐づいた、削除されていないユーザーで、1人のスタッフが持てるのは1つまでです。スタッフにアカウントがない場合(招待を受け入れていない、紐づけを外した、アカウントが削除された)は404を返します。無効なスタッフ(isActive が false)のアカウントも取得できます。実行できるのは、スタッフ台帳と同じく、管理者と、そのサロンの owner です(manager と staff、顧客のアカウントは403)。owner は自分のアカウントも取得できますが、manager と staff は、自分のアカウントもこのオペレーションでは取得できません(自分のアカウントは getCurrentUser で取得します)。links.self はアカウントを、links.staff は台帳のスタッフを指します。")
      @summary("Get the account of a staff member")
      @get
      get(@path salonId: SalonId, @path id: StaffId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<StaffAccountResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("スタッフに紐づいているアカウントのロールを変更します。変更は、そのアカウントの次のリクエストから有効で、セッションは無効にしません。いまと同じロールを指定した場合も200を返します。無効なスタッフ(isActive が false)のアカウントのロールも変更できます。実行できるのは、アカウントの取得と同じ利用者です。owner のロールを与えられるのは管理者だけで、サロンの owner が指定すると403を返します。owner のロールを外すことは、そのサロンの owner にもできます。自分のアカウント(リクエストしたユーザーが紐づいているスタッフのアカウント)のロールを変えようとすると409を返します。自分の権限を下げると、自分では戻せないからです。サロンの owner が、自分のアカウントに owner を指定した場合は、409ではなく403です。links は、アカウントの取得と同じです。")
      @summary("Change the role of the account of a staff member")
      @patch
      update(
        @path salonId: SalonId,
        @path id: StaffId,
        @body request: StaffAccountUpdateRequest,
      ):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<StaffAccountResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("スタッフとアカウントの紐づけを外します。アカウントとスタッフは残ります。アカウントは、次のリクエストからサロンへの権限を失います。ログインはでき、ロールは残り、セッションは無効にしません。スタッフは、また招待できるようになり、外したアカウントは、同じスタッフにも、ほかのスタッフにも、招待に参加できます(joinStaffInvitation)。無効なスタッフ(isActive が false)のアカウントの紐づけも外せます。実行できるのは、アカウントの取得と同じ利用者です。自分のアカウント(リクエストしたユーザーが紐づいているスタッフのアカウント)の紐づけを外そうとすると409を返します。")
      @summary("Unlink the account of a staff member")
      @delete
      delete(@path salonId: SalonId, @path id: StaffId):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;
    }
  }

  @route("/api/v1/staff-profiles")
  @tag("Staff")
  namespace StaffProfileOperations {
    interface StaffProfile {
      @doc("顧客に見せるスタッフのプロフィールを一覧取得します。指名するスタッフを選ぶ前に読めるように、認証は要りません。アクセストークンを送っても確かめません。返すのは、在籍して勤務している(isActive が true)、削除されていないスタッフのうち、所属サロンが削除されていないものです。予約を受け付けていないサロンのスタッフと、予約を受け付けないスタッフ(canReceiveBookings が false)も返します。サロンをまたいで、登録日時(createdAt)の古い順(同時刻はIDの昇順)に並びます。1つのサロンのスタッフは salonId で絞り込みます。cursor は位置だけを決めます。見せなくなったスタッフや、絞り込みに合わないスタッフを指していても、その位置から続け、どのスタッフも指さないときだけ400を返します。")
      @summary("List staff profiles")
      @useAuth(NoAuth)
      @get
      list(...StaffProfileSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<StaffProfileResponse>;
          }
        | ProblemResponse<400>
        | PublicErrors;

      @doc("IDを指定して、顧客に見せるスタッフのプロフィールを1件取得します。認証は要らず、アクセストークンを送っても確かめません。対象は、プロフィールの一覧が返すスタッフです。それ以外のスタッフ(在籍していない、削除した、所属サロンが削除された)は、存在しないスタッフと同じ404で、どれに当たるかは応答から分かりません。")
      @summary("Get a staff profile")
      @useAuth(NoAuth)
      @get
      get(@path id: StaffId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<StaffProfileResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | PublicErrors;
    }

    @route("/me")
    interface StaffOwnProfile {
      @doc("ログインしているスタッフが、顧客に見せる自分のプロフィールを取得します。どのスタッフかは、アカウントで決まります(リクエストはスタッフを指定しません)。顧客に見せるのと同じ項目を返し、氏名、連絡先、雇用の情報は、本人にも返しません。実行できるのは、サロンに届いている owner・manager・staff のアカウント(在籍して勤務している、削除されていないスタッフに紐づき、所属サロンが削除されていないもの)だけで、管理者、顧客、サロンに届かないアカウントには403を返します。認証のあとでスタッフが在籍しなくなった、または削除された場合は404を返します。links.self はこのオペレーションを、links.profile は顧客が読むプロフィールを指します。")
      @summary("Get the signed-in staff member's profile")
      @get
      get():
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<StaffProfileResponse>;
          }
        | ProblemResponse<404>
        | CommonErrors;

      @doc("ログインしているスタッフが、顧客に見せる自分のプロフィールを更新します。書き換えられるのは、自己紹介、写真、得意分野、資格、経験年数です。顧客に見せる名前、技術レベル、役職、予約を受け付けるかどうかは、サロンがスタッフ台帳で決めます(このリクエストに指定すると400を返します)。顧客に見せる名前は、本名を見せるかどうかをサロンが決めているので、本人は直せません。技術レベルと役職はサロンが与えるもので、予約を受け付けるかどうかは、予約の受け方の設定です。owner が自分の顧客に見せる名前を変えるのも、スタッフ台帳です。変更は、サロンの承認を待たずに、顧客に見せるプロフィールと台帳に出ます(台帳の updatedAt も進みます)。サロンは、台帳で同じ項目を書き直せます。実行できるのは、自分のプロフィールの取得と同じ利用者です。owner も、このオペレーションで更新できるのは自分のプロフィールだけです。認証のあとでスタッフが在籍しなくなった、または削除された場合は404を返します。links は、自分のプロフィールの取得と同じです。")
      @summary("Update the signed-in staff member's profile")
      @patch
      update(@body request: StaffProfileUpdateRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<StaffProfileResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | RequestBodyErrors
        | CommonErrors;
    }
  }
}
