import "@typespec/http";
import "@typespec/rest";
import "@typespec/openapi3";
import "../models/service.tsp";
import "../models/_shared/common.tsp";
import "../models/_shared/common-api-patterns.tsp";

using TypeSpec.Http;
using TypeSpec.Rest;
using TypeSpec.OpenAPI;
using BeautySalon.Models;

namespace BeautySalon.Operations {
  @route("/api/v1/salons/{salonId}/services")
  @tag("Services")
  namespace ServiceOperations {
    interface ServiceCrud {
      @doc("サロンのサービスを、絞り込み条件とページネーションを指定して一覧取得します。メニューに表示する順に、sortOrder の昇順、同じ sortOrder ならIDの昇順に返します。それぞれのサービスに、そのオプションを付けて返します。無効なサービス(isActive が false)も、どの serviceStatus のサービスも含みます。メニューは、サロンと同じ公開の情報で、予約の前に見られるように、認証は要りません。削除されたサービスは含みませんが、削除されたサービスを指す cursor は、そのサービスがあった位置の次から返します。前のページの最後のサービスが削除されても、次のページを読めます。")
      @summary("List salon services")
      @useAuth(NoAuth)
      @get
      list(@path salonId: SalonId, ...ServiceSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<ServiceResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | PublicErrors;

      @doc("パスのサロンのメニューに、サービスを、そのオプションと一緒に作成します。メニューはサロンを預かる人が決めるので、実行できるのは admin と、パスのサロンの owner / manager です。それ以外のユーザー(パスのサロンの staff、ほかのサロンのメンバー、顧客)には403を返します。discountPrice が price を超える場合、isPackage と packageServiceIds の組み合わせが合わない場合、categoryId がパスのサロンのカテゴリーを指していない場合、packageServiceIds にパスのサロンの、削除されていない、パッケージではないサービス以外を指定した場合は400を返します。")
      @summary("Create service")
      @post
      create(@path salonId: SalonId, @body request: ServiceCreateRequest):
        | {
            @statusCode statusCode: 201;
            @header("Location") location: string;
            @body response: ApiResponse<ServiceResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | RequestBodyErrors
        | CommonErrors;

      @doc("サロンのサービスを、そのオプションと一緒に1件取得します。サービスの一覧と同じく、認証は要りません。無効なサービスも、どの serviceStatus のサービスも取得できます。サービスがパスのサロンのものでない場合と、削除されている場合は404を返します。")
      @summary("Get service")
      @useAuth(NoAuth)
      @get
      get(@path salonId: SalonId, @path id: ServiceId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<ServiceResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | PublicErrors;

      @doc("サービスを更新します。実行できるのは、サービスの作成と同じ利用者です。複数のプロパティにまたがる規則(discountPrice と price、isPackage と packageServiceIds)は、更新後の値の組み合わせで確かめます。リクエストにないプロパティは、保存されている値です。サービスがパスのサロンのものでない場合と、削除されている場合は404を返します。更新後の値の組み合わせが規則に合わない場合、categoryId がパスのサロンのカテゴリーを指していない場合、packageServiceIds にこのサービス自身や、パスのサロンの、削除されていない、パッケージではないサービス以外を指定した場合、ほかのパッケージに含まれているサービスをパッケージにする場合は400を返します。400を返すときは、ほかのプロパティもオプションも変えません。")
      @summary("Update service")
      @patch
      update(
        @path salonId: SalonId,
        @path id: ServiceId,
        @body request: ServiceUpdateRequest,
      ):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<ServiceResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | RequestBodyErrors
        | CommonErrors;

      @doc("サービスをメニューから削除します。実行できるのは、サービスの作成と同じ利用者です。サービスがパスのサロンのものでない場合と、すでに削除されている場合は404を返します。パッケージに含まれているサービスは削除できず、409を返します。パッケージが、削除されたサービスを指さないためです。先に、パッケージの構成サービスから外すか、パッケージを削除します。終わっていない予約(ステータスが draft・pending・confirmed・in_progress の予約)の施術明細にあるサービスも削除できず、409を返します。来店が、そのサービスを当てにしているからです。先に、予約を完了、キャンセル、または削除するか、その明細を予約から削除します。終わった予約(completed・cancelled・no_show)の明細は、削除を妨げません。パッケージは、構成サービスがあっても削除でき、構成サービスは残ります。すでにある予約の明細は、削除しても変わりません。")
      @summary("Delete service")
      @delete
      delete(@path salonId: SalonId, @path id: ServiceId):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;

      @doc("serviceIds のすべてのサービスに、同じ updates を適用します。すべてに適用するか、どれにも適用しないかのどちらかです。実行できるのは、サービスの作成と同じ利用者です。serviceIds のサービスは更新の対象なので、1件でもパスのサロンにない場合(存在しない、ほかのサロンのもの、削除されている)は、400ではなく404を返します。この404は、serviceIds の順で最初に見つからなかったサービスを示します。規則はサービスの更新と同じで、サービスごとに、更新後の値の組み合わせで確かめ、1件でも合わなければ400を返します。links.list が、サロンのサービスの一覧を指します。")
      @summary("Bulk update services")
      @route("/bulk")
      @patch
      bulkUpdate(
        @path salonId: SalonId,
        @body request: ServiceBulkUpdateRequest,
      ):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<ServiceBulkUpdateResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | RequestBodyErrors
        | CommonErrors;
    }
  }

  @route("/api/v1/salons/{salonId}/service-categories")
  @tag("Services")
  namespace ServiceCategoryOperations {
    interface ServiceCategoryCrud {
      @doc("サロンのカテゴリーを、絞り込み条件とページネーションを指定して一覧取得します。メニューに表示する順に、displayOrder の昇順、同じ displayOrder ならIDの昇順に返します。無効なカテゴリー(isActive が false)も含みます。サービスの一覧と同じく、認証は要りません。サービスの一覧と違い、削除されたカテゴリーを指す cursor には400を返します。削除したカテゴリーは残らないので、どこから続けるかが分からず、空のページを返すと、一覧の終わりと区別できないからです。最初のページから読み直します。")
      @summary("List service categories")
      @useAuth(NoAuth)
      @get
      list(@path salonId: SalonId, ...ServiceCategorySearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<ServiceCategoryResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | PublicErrors;

      @doc("パスのサロンのメニューに、カテゴリーを作成します。実行できるのは、サービスの作成と同じ利用者です。parentId がパスのサロンのカテゴリーを指していない場合は400を返します。")
      @summary("Create service category")
      @post
      create(
        @path salonId: SalonId,
        @body request: ServiceCategoryCreateRequest,
      ):
        | {
            @statusCode statusCode: 201;
            @header("Location") location: string;
            @body response: ApiResponse<ServiceCategoryResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | RequestBodyErrors
        | CommonErrors;

      @doc("サロンのカテゴリーを1件取得します。サービスの一覧と同じく、認証は要りません。無効なカテゴリーも取得できます。カテゴリーがパスのサロンのものでない場合は404を返します。")
      @summary("Get service category")
      @useAuth(NoAuth)
      @get
      get(@path salonId: SalonId, @path id: CategoryId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<ServiceCategoryResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | PublicErrors;

      @doc("カテゴリーを更新します。実行できるのは、サービスの作成と同じ利用者です。カテゴリーがパスのサロンのものでない場合は404を返します。parentId がパスのサロンのカテゴリーを指していない場合と、このカテゴリー自身か、その子孫を指している場合は400を返します。親をたどって自分に戻る循環を作らないためです。400を返すときは、ほかのプロパティも変えません。")
      @summary("Update service category")
      @patch
      update(
        @path salonId: SalonId,
        @path id: CategoryId,
        @body request: ServiceCategoryUpdateRequest,
      ):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<ServiceCategoryResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | RequestBodyErrors
        | CommonErrors;

      @doc("カテゴリーをメニューから削除します。実行できるのは、サービスの作成と同じ利用者です。子のカテゴリーは残り、最上位になります(parentId が null)。このカテゴリーのサービスも残り、未分類になります(categoryId が null)。カテゴリーがパスのサロンのものでない場合と、すでに削除されている場合は404を返します。")
      @summary("Delete service category")
      @delete
      delete(@path salonId: SalonId, @path id: CategoryId):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;
    }
  }
}
