import "@typespec/http";
import "./_shared/common.tsp";

using TypeSpec.Http;
using BeautySalon.Models;

namespace BeautySalon.Models {
  @doc("添付ファイルの共有リンクを識別するブランド付きUUID。")
  @format("uuid")
  scalar ShareLinkId extends string;

  @doc("""
    添付ファイルの種類(Content-Type)。受け付けるのは、この4つだけ。HTML や SVG のように、ブラウザーが実行しうる種類は受け付けない。
    ファイル名は、種類に対応する拡張子で終わる。アップロードの完了(complete)は、保存先のファイルの先頭が、種類の形式であることを確かめる
    
    image/jpeg: JPEG 画像 - 拡張子は .jpg か .jpeg。先頭は FF D8 FF
    image/png: PNG 画像 - 拡張子は .png。先頭は 89 50 4E 47 0D 0A 1A 0A
    image/webp: WebP 画像 - 拡張子は .webp。先頭は RIFF、4バイトの長さ、WEBP
    application/pdf: PDF 文書 - 拡張子は .pdf。先頭は %PDF-
    """)
  enum AttachmentContentType {
    jpeg: "image/jpeg",
    png: "image/png",
    webp: "image/webp",
    pdf: "application/pdf",
  }

  @doc("""
    添付ファイルの状態
    
    pending: アップロード待ち - アップロード用のURLを発行し、アップロードをまだ確かめていない。一覧に含まれず、ダウンロードも共有もできない
    uploaded: アップロード済み - 保存先のファイルを確かめた(complete)。一覧に含まれ、ダウンロードと共有ができる。pending には戻らない
    """)
  enum AttachmentStatusType {
    pending,
    uploaded,
  }

  @doc("""
    添付ファイル - サロンが扱うファイル1つについて、分かっていること(名前、種類、サイズ、状態)。
    ファイルの中身は含まない。保存先での場所は、サーバーが決める値で、これも含まない
    """)
  model AttachmentResponse {
    @doc("添付ファイルの ID")
    id: AttachmentId;

    @doc("ファイルが属するサロンの ID。サロンに属さないファイル(管理者だけが扱える)はnull")
    salonId: SalonId | null;

    @doc("アップロードした元のファイル名。ダウンロードするときの名前になる")
    filename: string;

    @doc("ファイルの種類")
    contentType: AttachmentContentType;

    @doc("ファイルのサイズ(バイト)")
    size: int32;

    @doc("添付ファイルの状態")
    status: AttachmentStatusType;

    @doc("アップロード用のURLを発行したユーザーの ID")
    uploadedBy: UserId;

    @doc("アップロード用のURLの有効期限。発行の15分後")
    uploadExpiresAt: utcDateTime;

    @doc("アップロードを確かめた日時。アップロード待ち(pending)のあいだはnull")
    uploadedAt: utcDateTime | null;

    @doc("アップロード用のURLを発行した日時")
    createdAt: utcDateTime;

    @doc("最後に更新した日時")
    updatedAt: utcDateTime;
  }

  @doc("添付ファイル一覧・検索リクエスト - 絞り込み条件とページネーションを指定する。並びと、だれにどのサロンのファイルを返すかは list に書く")
  model AttachmentSearchRequest {
    @query
    @doc("1ページあたりの取得件数上限")
    @minValue(1)
    @maxValue(100)
    limit?: int32 = 20;

    @query
    @doc("取得開始位置を示すカーソル")
    cursor?: string;

    @query
    @doc("ファイルが属するサロンIDによる絞り込み(完全一致)。省略した場合はサロンで絞り込まない")
    salonId?: SalonId;
  }

  @doc("アップロード用URLの発行リクエスト - アップロードするファイルの名前、種類、サイズと、ファイルが属するサロンを申告する")
  model AttachmentUploadUrlRequest {
    @doc("アップロードするファイルの名前。制御文字(C0、DEL、C1)と / と \\ を含められない。種類(contentType)に対応する拡張子で終わり(大文字と小文字は区別しない)、拡張子の前に1文字以上が要る。拡張子は名前の最後だけを見るので、a.png.html は、種類が image/png でも受け付けない。保存先での場所には使わず、ダウンロードするときの名前にだけ使う")
    @minLength(1)
    @maxLength(255)
    filename: string;

    @doc("アップロードするファイルの種類")
    contentType: AttachmentContentType;

    @doc("アップロードするファイルのサイズ(バイト)。上限は 10 MiB。アップロードする本文は、このサイズちょうどでなければならない")
    @minValue(1)
    @maxValue(10485760)
    size: int32;

    @doc("ファイルが属するサロンの ID。サロンに属さないファイル(管理者だけが作れる)はnull")
    salonId: SalonId | null;
  }

  @doc("""
    アップロード用URLの発行の結果 - アップロード待ち(pending)の添付ファイルと、ファイルの中身を送る先。
    uploadUrl に、uploadHeaders のヘッダーを付けて、申告したサイズちょうどの本文を PUT で送る
    """)
  model AttachmentUploadUrlResponse {
    @doc("作成した、アップロード待ち(pending)の添付ファイル")
    attachment: AttachmentResponse;

    @doc("ファイルの中身を PUT で送るURL。送り先は保存先(オブジェクトストレージ)で、API サーバーではない。attachment.uploadExpiresAt まで有効で、切れるのは、その時刻より早くはならず、遅くても1秒以内。申告した種類とサイズを署名に含むので、種類や長さの違う本文は、保存先が拒否する(403)。受け付けるのは1回だけで、ファイルがあるあいだ、2回目の PUT は保存先が拒否する(412)。完了のあとに、同じURLでファイルを差し替えることはできない")
    uploadUrl: string;

    @doc("PUT のリクエストに付けるヘッダー(名前と値)。Content-Type と If-None-Match で、すべてを、そのままの値で付ける。署名に含まれているので、1つでも欠けたり値が違ったりすると、保存先が拒否する。Content-Length は、本文を送れば決まるので、ここにはない")
    uploadHeaders: Record<string>;
  }

  @doc("ダウンロード用URLの発行リクエスト - 発行するURLが、ファイルを表示するか、保存するかを指定する")
  model AttachmentDownloadUrlRequest {
    @query
    @doc("trueの場合はブラウザーの中で表示するためのURLを、falseの場合は元のファイル名で保存するためのURLを発行する")
    inline?: boolean = false;
  }

  @doc("ダウンロード用URLの発行の結果 - ファイルを取得するURLと、その有効期限")
  model AttachmentDownloadUrlResponse {
    @doc("ファイルを GET で取得するURL。送り先は保存先(オブジェクトストレージ)で、API サーバーではない。expiresAt まで有効で、そのあいだ、URLを知っている人は、認証なしでファイルを取得できる。保存先は、添付ファイルの種類(contentType)を Content-Type として返し、元のファイル名を Content-Disposition に2通りで返す(RFC 6266)。ASCII の名前(filename。ASCII でない文字と \" と \\ と % は _ に置き換える)と、UTF-8 の名前(filename*。RFC 8187)")
    downloadUrl: string;

    @doc("downloadUrl の有効期限。発行の5分後。共有リンクで発行したURLでは、発行の5分後か、共有リンクの有効期限の、早いほう")
    expiresAt: utcDateTime;
  }

  @doc("完了しなかったアップロードと、削除した添付ファイルの掃除の結果")
  model AttachmentPurgeResponse {
    @doc("消した添付ファイルの数。消すものがなければ 0")
    purgedCount: int32;
  }

  @doc("""
    共有リンク - アップロード済みの添付ファイルを、アカウントを持たない人に、期限まで見せるためのリンク。
    トークンとパスワードは含まない(トークンが出るのは、発行のレスポンスの1度だけ)。パスワードの誤りの回数と、ロックされているかも含まない
    """)
  model ShareLinkResponse {
    @doc("共有リンクの ID。トークンではない")
    id: ShareLinkId;

    @doc("共有する添付ファイルの ID")
    attachmentId: AttachmentId;

    @doc("共有リンクの有効期限。この日時から、リンクは使えない")
    expiresAt: utcDateTime;

    @doc("ダウンロード用URLを発行できる回数の上限。制限なしの場合はnull")
    maxDownloads: int32 | null;

    @doc("これまでにダウンロード用URLを発行した回数。保存先からファイルを実際に取得したかは、サーバーからは見えないので、数えない。上限に達すると、リンクは使えない")
    downloadCount: int32;

    @doc("パスワードで保護しているか")
    hasPassword: boolean;

    @doc("共有リンクを発行したユーザーの ID")
    createdBy: UserId;

    @doc("共有リンクを発行した日時")
    createdAt: utcDateTime;

    @doc("最後に更新した日時(ダウンロード用URLの発行や、パスワードの誤りの記録でも進む)")
    updatedAt: utcDateTime;
  }

  @doc("共有リンク発行リクエスト - 共有リンクの有効期限と、ダウンロードの回数の上限、パスワードを指定する。制限を設けない項目は null を指定する")
  model ShareLinkCreateRequest {
    @doc("共有リンクの有効期限。発行の時刻より後で、30日後まで。30日は、720時間として数える。顧客の写真や書類を、期限のないリンクでサロンの外に置かないために、必ず指定する。長く見せる場合は、発行し直す")
    expiresAt: utcDateTime;

    @doc("ダウンロード用URLを発行できる回数の上限。制限なしの場合はnull")
    @minValue(1)
    maxDownloads: int32 | null;

    @doc("共有リンクを保護するパスワード。保護しない場合はnull。Unicode の正規化形式 NFC にそろえてから、文字数を数え、照合する。推測しやすい値(数字や英字の連番、キーボードの並び、同じ文字や同じ並びの繰り返し、password とその変形、よく知られたパスワード)は指定できない。アカウントのパスワードより短くてよいのは、推測できないトークンの上に重ねるもので、試せる回数を共有リンクごとに制限しているため")
    @minLength(8)
    @maxLength(128)
    password: string | null;
  }

  @doc("""
    共有リンクの発行の結果 - 発行した共有リンクと、そのトークン。
    トークンは保存していないので、このレスポンスでしか得られない
    """)
  model ShareLinkCreateResponse {
    @doc("発行した共有リンク")
    shareLink: ShareLinkResponse;

    @doc("共有リンクのトークン。サーバーが作る、推測できない256ビットの乱数で、43文字。URLで渡すトークンとして、暗号論的に安全な乱数で作り、期限を持たせ、安全な方法で保存する(OWASP Forgot Password Cheat Sheet)。閲覧者は、これ(と、あればパスワード)でファイルを開く。なくした場合は、共有リンクを失効して発行し直す")
    token: string;
  }

  @doc("共有リンク一覧リクエスト - ページネーションを指定する。並びと、含む共有リンクは list に書く")
  model ShareLinkSearchRequest {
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
    共有ファイル - 共有リンクの閲覧者に示す、ファイルの名前、種類、サイズ。
    認証なしで取得できるので、添付ファイルの ID、サロン、アップロードしたユーザーは含まない
    """)
  model SharedFileResponse {
    @doc("アップロードした元のファイル名。ダウンロードするときの名前になる")
    filename: string;

    @doc("ファイルの種類")
    contentType: AttachmentContentType;

    @doc("ファイルのサイズ(バイト)")
    size: int32;
  }

  @doc("""
    共有ファイルの取得リクエスト - 共有リンクのトークンと、パスワードを指定する。
    トークンもパスワードも、URLやアクセスログに残らないように、リクエスト本文で送る
    """)
  model SharedFileGetRequest {
    @doc("共有リンクのトークン")
    @minLength(1)
    @maxLength(255)
    token: string;

    @doc("共有リンクのパスワード。パスワードで保護していないリンクでは null(値を送っても見ない)")
    @minLength(1)
    @maxLength(128)
    password: string | null;
  }

  @doc("共有ファイルのダウンロード用URLの発行リクエスト - 共有リンクのトークンと、パスワード、発行するURLがファイルを表示するか保存するかを指定する")
  model SharedFileDownloadUrlRequest {
    @doc("共有リンクのトークン")
    @minLength(1)
    @maxLength(255)
    token: string;

    @doc("共有リンクのパスワード。パスワードで保護していないリンクでは null(値を送っても見ない)")
    @minLength(1)
    @maxLength(128)
    password: string | null;

    @doc("trueの場合はブラウザーの中で表示するためのURLを、falseの場合は元のファイル名で保存するためのURLを発行する")
    inline: boolean;
  }
}
