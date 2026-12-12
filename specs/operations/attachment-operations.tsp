import "@typespec/http";
import "@typespec/rest";
import "@typespec/openapi3";
import "../models/attachment.tsp";
import "../models/_shared/common.tsp";
import "../models/_shared/common-api-patterns.tsp";

using TypeSpec.Http;
using TypeSpec.Rest;
using TypeSpec.OpenAPI;
using BeautySalon.Models;

namespace BeautySalon.Operations {
  @route("/api/v1/attachments")
  @tag("Attachments")
  namespace AttachmentOperations {
    interface AttachmentCrud {
      @doc("ファイルを保存先(オブジェクトストレージ)へ直接アップロードするためのURLを発行し、アップロード待ち(pending)の添付ファイルを作ります。ファイルの中身は、API サーバーを通りません。クライアントは、uploadUrl に uploadHeaders のヘッダーを付けて、ファイルの中身を PUT で送り、そのあと complete で完了させます。管理者と、本文のサロンの owner・manager・staff が実行できます(顧客のアカウントは403)。サロンに属さないファイル(salonId が null)を作れるのは管理者だけで、サロンのメンバーには403を返します。発行は保存先に接続しないので、保存先が止まっていても成功します(アップロードは失敗します)。links.list は添付ファイルの一覧を、links.complete はアップロードの完了を指します。")
      @summary("Issue an upload URL")
      @post
      @route("/upload-url")
      getUploadUrl(@body request: AttachmentUploadUrlRequest):
        | {
            @statusCode statusCode: 201;
            @header("Location") location: string;
            @body response: ApiResponse<AttachmentUploadUrlResponse>;
          }
        | ProblemResponse<400>
        | RequestBodyErrors
        | CommonErrors;

      @doc("保存先のファイルを確かめて、添付ファイルをアップロード済み(uploaded)にします。一覧に出て、ダウンロードと共有ができるのは、ここからです。種類は、クライアントが言う値なので、それだけでは信用しません(保存先が持つ種類も、クライアントが送った値です)。保存先のファイルのサイズが申告と同じで、先頭の12バイトが、申告した種類の形式であることを確かめます。保存先にファイルがない場合は409を返します(アップロード待ちのままなので、アップロードしてから、もう一度実行できます)。サイズや形式が申告と違う場合も409を返し、その添付ファイルを削除して、保存先のファイルを消します(アップロード用URLの発行からやり直します)。すでにアップロード済みの添付ファイルは、保存先を見ずに、そのまま200で返します(応答を受け取れなかったクライアントが、もう一度実行できます)。アップロード用URLの有効期限を過ぎていても、ファイルが保存先にあれば、掃除(purge)が消すまでは完了できます(期限の前に送り終えたアップロードを、期限のあとに完了させることがあるためです)。保存先を読めなかった場合は、何も変えずに500を返します(もう一度実行できます)。申告と違うファイルを保存先から消せなかった場合も500を返し、添付ファイルは削除したままで、残ったファイルは掃除が消します。管理者と、添付ファイルのサロンの owner・manager・staff が実行できます(顧客のアカウントは403)。サロンに属さない添付ファイルは、管理者だけが扱えます。")
      @summary("Complete an upload")
      @post
      @route("/{attachmentId}/complete")
      complete(@path attachmentId: AttachmentId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<AttachmentResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;

      @doc("アップロード済み(uploaded)の添付ファイルを、アップロードを確かめた日時(uploadedAt)の新しい順(同時刻はIDの降順)に一覧します。アップロード待ち(pending)のものは含みません。管理者には、すべてのサロンのファイルと、サロンに属さないファイルを返します。サロンの owner・manager・staff には、自分のサロンのファイルだけを返し、salonId にほかのサロンを指定した場合は403を返します(顧客のアカウントは403)。管理者が salonId に存在しないサロンを指定した場合は、400ではなく、空の一覧を返します。")
      @summary("List attachments")
      @get
      list(...AttachmentSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<AttachmentResponse>;
          }
        | ProblemResponse<400>
        | CommonErrors;

      @doc("添付ファイルを1件取得します。アップロードの途中のクライアントが、状態と期限を確かめられるように、アップロード待ち(pending)のものも返します。実行できるのは、アップロードの完了と同じ利用者です。")
      @summary("Get an attachment")
      @get
      @route("/{attachmentId}")
      get(@path attachmentId: AttachmentId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<AttachmentResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("アップロード済みの添付ファイルを取得するための、5分だけ有効なURLを発行します。inline が true の場合はブラウザーの中で表示するURLを、そうでなければ元のファイル名で保存するURLを発行します。アップロード待ち(pending)の添付ファイルは409を返します。発行は保存先に接続しないので、保存先にファイルがあるかは確かめません。アカウントを持たない人に見せる場合は、このURLを渡さずに、共有リンクを使います。実行できるのは、アップロードの完了と同じ利用者です。links.attachment は、添付ファイルを指します。")
      @summary("Issue a download URL")
      @get
      @route("/{attachmentId}/download-url")
      getDownloadUrl(
        @path attachmentId: AttachmentId,
        ...AttachmentDownloadUrlRequest,
      ):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<AttachmentDownloadUrlResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;

      @doc("添付ファイルを削除します。保存先のファイルを消してから、添付ファイルを削除済みにします。アップロード待ち(pending)のものも削除できます。削除した添付ファイルは、管理者にも、どのオペレーションからも見えず、その共有リンクは、すぐに使えなくなります。管理者と、添付ファイルのサロンの owner・manager が実行できます。アップロードした本人(uploadedBy)も、その添付ファイルを扱えるあいだは、削除できます。サロンの staff が、ほかの人がアップロードしたものを指定した場合は403を返します(顧客のアカウントも403)。保存先のファイルを消せなかった場合は、何も変えずに500を返します(もう一度実行できます)。")
      @summary("Delete an attachment")
      @delete
      @route("/{attachmentId}")
      delete(@path attachmentId: AttachmentId):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("要らなくなった添付ファイルを、保存先にファイルが残っていればそれも含めて消し、消した件数を返します。消すのは、削除した添付ファイルのうち、アップロード用URLの有効期限を過ぎたものと、アップロード待ち(pending)のまま、URLの有効期限から24時間を過ぎたものです。どちらも、URLの有効期限を過ぎてから消します。期限の前は、そのURLでファイルが置かれるかもしれないためです。添付ファイルを消すと、その共有リンクも消えます。すべてのサロンのファイルをまとめて消すので、管理者だけが実行できます(サロンのメンバーと顧客のアカウントは403)。保存先のファイルを消せなかった場合は、そこで止めて500を返します(それまでの分は消してあり、もう一度実行すると、残りを消します)。links は null です。")
      @summary("Purge unfinished uploads and deleted attachments")
      @post
      @route("/purge")
      purge():
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<AttachmentPurgeResponse>;
          }
        | CommonErrors;
    }

    interface ShareLinkCrud {
      @doc("アップロード済みの添付ファイルを、アカウントを持たない人(顧客、取引先)に見せるための共有リンクを発行します。リンクのトークンは、このレスポンスにだけ含まれます(サーバーはハッシュだけを保存するので、あとから読むことはできません)。1つの添付ファイルに、いくつでも発行できます。相手ごとに発行すると、相手ごとに失効できます。サロンの外にファイルを出すので、管理者と、添付ファイルのサロンの owner・manager だけが実行でき、staff には、自分がアップロードしたファイルでも403を返します(顧客のアカウントも403)。サロンに属さない添付ファイルの共有リンクを扱えるのは、管理者だけです。アップロード待ち(pending)の添付ファイルは409を返します。レスポンスは Cache-Control: no-store です。links.list は、その添付ファイルの共有リンクの一覧を、links.attachment は添付ファイルを指します。")
      @summary("Create a share link")
      @post
      @route("/{attachmentId}/share-links")
      create(
        @path attachmentId: AttachmentId,
        @body request: ShareLinkCreateRequest,
      ):
        | {
            @statusCode statusCode: 201;
            @header("Location") location: string;
            @body response: ApiResponse<ShareLinkCreateResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("添付ファイルの共有リンクを、発行の新しい順(createdAt の降順。同時刻はIDの降順)に一覧します。何を、いつまで共有したかを確かめられるように、有効期限を過ぎたものと、ダウンロード回数の上限に達したものも含みます(失効したものは含みません)。アップロード待ち(pending)の添付ファイルには、空の一覧を返します。実行できるのは、共有リンクの発行と同じ利用者です。")
      @summary("List share links")
      @get
      @route("/{attachmentId}/share-links")
      list(@path attachmentId: AttachmentId, ...ShareLinkSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<ShareLinkResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("共有リンクを1件取得し、有効期限、ダウンロード回数、パスワードで保護しているかを確認します。有効期限を過ぎたものと、ダウンロード回数の上限に達したものも返します。実行できるのは、共有リンクの発行と同じ利用者です。添付ファイルを削除している共有リンクと、届かないサロンの添付ファイルの共有リンクは404を返します。links は、共有リンクの発行と同じです。")
      @summary("Get a share link")
      @get
      @route("/share-links/{shareLinkId}")
      get(@path shareLinkId: ShareLinkId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<ShareLinkResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("共有リンクを失効します。そのトークンは、次のリクエストから、何も開けません(404)。失効の前に発行したダウンロード用URLは、その有効期限(最長5分)まで使えます(URLは、保存先が署名だけで受け付けるためです)。有効期限を過ぎた共有リンクも失効できます。実行できるのは、共有リンクの発行と同じ利用者です。404を返す条件は、共有リンクの取得と同じで、失効した共有リンクも404を返します。")
      @summary("Delete a share link")
      @delete
      @route("/share-links/{shareLinkId}")
      delete(@path shareLinkId: ShareLinkId):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;
    }
  }

  @route("/api/v1/share")
  @tag("Share")
  @useAuth(NoAuth)
  namespace ShareOperations {
    interface SharedFileCrud {
      @doc("共有リンクのトークンと、保護されていればパスワードを確かめて、ファイルの名前、種類、サイズを返します。ダウンロードの回数には数えません。アカウントを持たない閲覧者が使うので、認証は要りません。Authorization ヘッダーは見ないので、ログインしていても、無効なアクセストークンを付けていても、同じ応答です。トークンとパスワードをURLに残さないために、GET ではなく POST で、本文で受け取ります。トークンで何も開けない場合は、理由を区別せずに、同じ404を返します。そのトークンの共有リンクがない(失効したものを含む)、有効期限を過ぎた、ダウンロード回数の上限に達した、添付ファイルが削除された、のどれかの場合です。この404は、パスワードを見る前に返し、送られたパスワードを誤りに数えません。パスワードで保護している共有リンクで、パスワードがない(null)か、一致しない場合は403を返します。一致しないパスワードが5回続くと、共有リンクを15分のあいだロックし、そのあいだは、正しいパスワードでも同じ403を返し、誤りにも数えません。パスワードのないリクエストは、誤りに数えません。レスポンスは、成功もエラーも Cache-Control: no-store です。links は null です。")
      @summary("Get a shared file")
      @post
      @route("/file")
      get(@body request: SharedFileGetRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<SharedFileResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<403>
        | ProblemResponse<404>
        | RequestBodyErrors
        | PublicErrors;

      @doc("共有リンクのトークンとパスワードを確かめて、ファイルを取得するためのURLを発行し、共有リンクのダウンロード回数(downloadCount)を1増やします。URLは、発行の5分後か、共有リンクの有効期限の、早いほうまで有効です。inline が true の場合はブラウザーの中で表示するURLを、false の場合は元のファイル名で保存するURLを発行します。数えるのはURLの発行で、保存先からファイルを実際に取得したかは数えません。URLを発行できなかった場合は、回数を使いません。同時に届いたリクエストにも、上限を超えてURLを発行することはなく、数えられなかったリクエストには404を返します。認証が要らないことと、404と403を返す条件、Cache-Control は、共有ファイルの取得と同じです。links は null です。")
      @summary("Issue a download URL for a shared file")
      @post
      @route("/download-url")
      getDownloadUrl(@body request: SharedFileDownloadUrlRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<AttachmentDownloadUrlResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<403>
        | ProblemResponse<404>
        | RequestBodyErrors
        | PublicErrors;
    }
  }
}
