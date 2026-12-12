import "@typespec/http";
import "@typespec/rest";
import "@typespec/openapi3";
import "../models/salon.tsp";
import "../models/_shared/common.tsp";
import "../models/_shared/common-api-patterns.tsp";

using TypeSpec.Http;
using TypeSpec.Rest;
using TypeSpec.OpenAPI;
using BeautySalon.Models;

namespace BeautySalon.Operations {
  @route("/api/v1/salons")
  @tag("Salons")
  namespace SalonOperations {
    interface SalonCrud {
      @doc("絞り込み条件とページネーションを指定してサロンを一覧取得します。予約の前にサロンを探せるように、認証は要りません。予約の受け付けを止めているサロン(isActive が false)も含みます。作成日時の新しい順(同時刻はIDの降順)に返します。削除されたサロンは含まず、件数にも数えません。cursor が削除されたサロンを指す場合は、そのサロンがあった位置の次から返します。cursor がどのサロンも指さない場合は、400ではなく、空のページを返します(meta.total は、条件に合うサロンの件数のままです)。")
      @summary("List salons")
      @useAuth(NoAuth)
      @get
      list(...SalonSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<SalonResponse>;
          }
        | ProblemResponse<400>
        | PublicErrors;

      @doc("サロンを、営業日カレンダー(openingHours)と一緒に新規登録します。admin だけが実行できます(サロンのメンバーと顧客には403を返します)。email を、削除されていないほかのサロンが使っている場合は409を返します。削除されたサロンのメールアドレスは使えます。rating は null、reviewCount は 0 で始まります。links.self は登録したサロンを、links.list はサロンの一覧を指します。")
      @summary("Create a salon")
      @post
      create(@body request: SalonCreateRequest):
        | {
            @statusCode statusCode: 201;
            @header("Location") location: string;
            @body response: ApiResponse<SalonResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("IDを指定して、サロンを営業日カレンダーと一緒に1件取得します。サロンの一覧と同じく、認証は要りません。予約の受け付けを止めているサロン(isActive が false)も取得できます。サロンが存在しないか削除されている場合は404を返します。links は、登録と同じです。")
      @summary("Get a salon")
      @useAuth(NoAuth)
      @get
      get(@path id: SalonId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<SalonResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | PublicErrors;

      @doc("サロンを更新します。openingHours を指定した場合は、営業日カレンダー全体を置き換えます(空配列でクリア)。指定しない場合、カレンダーは変わりません。admin と、そのサロンの owner / manager が実行できます(そのサロンの staff、ほかのサロンのメンバー、顧客には403を返します)。サロンが存在しないか削除されている場合は404を、email を削除されていないほかのサロンが使っている場合は409を返します。そのサロンのいまのメールアドレスと、削除されたサロンのメールアドレスは指定できます。値が変わらない更新でも、updatedAt は更新した時刻になります。links は、登録と同じです。")
      @summary("Update a salon")
      @patch
      update(@path id: SalonId, @body request: SalonUpdateRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<SalonResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("サロンを削除します。削除したサロンは、一覧にも取得にも現れません。admin と、そのサロンの owner が実行できます(そのサロンの manager / staff、ほかのサロンのメンバー、顧客には403を返します)。サロンが存在しないか、すでに削除されている場合は404を返します。終わっていない予約(ステータスが draft・pending・confirmed・in_progress の予約)があるサロンは削除できず、409を返します。来店が、まだそのサロンを必要とするからです。先に予約を完了、キャンセル、または削除してください。")
      @summary("Delete a salon")
      @delete
      delete(@path id: SalonId):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;
    }
  }
}
