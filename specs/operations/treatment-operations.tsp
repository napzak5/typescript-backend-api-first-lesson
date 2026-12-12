import "@typespec/http";
import "@typespec/rest";
import "@typespec/openapi3";
import "../models/treatment.tsp";
import "../models/_shared/common.tsp";
import "../models/_shared/common-api-patterns.tsp";

using TypeSpec.Http;
using TypeSpec.Rest;
using TypeSpec.OpenAPI;
using BeautySalon.Models;

namespace BeautySalon.Operations {
  @route("/api/v1/treatments")
  @tag("Treatments")
  namespace TreatmentOperations {
    interface TreatmentRecordCrud {
      @doc("絞り込み条件とページネーションを指定して施術記録を一覧取得します。作成日時の新しい順(同時刻はIDの降順)に返します。どの施術記録も、使用商材と施術写真を含みます。顧客別の施術履歴やスタッフ別の施術一覧は customerId・staffId で絞り込みます。startDate と endDate は、作成日時(createdAt)を、レスポンスと同じミリ秒までの値で比べます。レスポンスの createdAt を指定すると、その施術記録も一致します。ページと件数は、同じ時点の値です。削除されたサロンの施術記録は含みません。実行できるのは admin と、サロンの owner / manager / staff です。admin にはすべてのサロンの施術記録を、サロンのメンバーには所属するサロンの施術記録だけを返します。サロンのメンバーがほかのサロンの salonId を指定した場合は403を返します。顧客本人(ロール customer)を含め、それ以外のユーザーには403を返します。顧客は、自分の施術の記録も一覧できません。endDate が startDate より前の場合は400を返します。")
      @summary("List treatment records")
      @get
      list(...TreatmentRecordSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<TreatmentRecordResponse>;
          }
        | ProblemResponse<400>
        | CommonErrors;

      @doc("予約の施術記録を新規登録します。実行できるのは admin と、bookingId の予約のサロンの owner / manager / staff です(顧客のアカウントは403)。bookingId が、存在しない予約、サロンのメンバーにとってほかのサロンの予約、削除されたサロンの予約を指す場合は400を返します。customerId が予約の顧客でない場合や削除された顧客の場合、staffId・services・nextRecommendedServices・materials の productId に、予約のサロンのものでない ID や削除済みのものを指定した場合、nextRecommendedDate が予約の日より前の場合、ロット番号が商品のロット管理と合わない場合も400を返し、errors は、リクエストのモデルのプロパティの順に並びます。予約が施術中(in_progress)でも完了(completed)でもない場合は409を返します。始まっていない予約にも、取り消した予約や来店のなかった予約にも、施術がないからです。予約に施術記録がすでにある場合も409を返します。書き直すときは、更新するか、削除してから登録します。施術写真は、登録のあとで addPhotos で追加します。")
      @summary("Create a treatment record")
      @post
      create(@body request: TreatmentRecordCreateRequest):
        | {
            @statusCode statusCode: 201;
            @header("Location") location: string;
            @body response: ApiResponse<TreatmentRecordResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("IDを指定して施術記録を1件取得します。使用商材と施術写真を含み、どれも同じ時点の値です。実行できるのは、施術記録の一覧と同じ利用者です。削除されたサロンの施術記録は404を返します。")
      @summary("Get a treatment record")
      @get
      get(@path id: TreatmentRecordId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<TreatmentRecordResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("施術記録の指定した項目だけを更新します。実行できるのは、施術記録の一覧と同じ利用者です。予約・顧客・担当スタッフは変更できません。違う予約に登録した施術記録は、削除してから登録し直します。本文に指定した services・nextRecommendedDate・nextRecommendedServices・materials だけを、登録と同じ規則で、予約と予約のサロンに照らし、合わない場合は400を返します。指定しない項目は確かめないので、施術記録のサービスがあとで削除されていても、ほかの項目は更新できます。予約のステータスも確かめません。施術記録のある予約は施術中か完了で、完了した予約のステータスは変わらないからです。削除されたサロンの施術記録は404を返します。")
      @summary("Update a treatment record")
      @patch
      update(
        @path id: TreatmentRecordId,
        @body request: TreatmentRecordUpdateRequest,
      ):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<TreatmentRecordResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | RequestBodyErrors
        | CommonErrors;

      @doc("施術記録を削除します。施術記録の使用商材と施術写真も削除し、元には戻せません。実行できるのは admin と、施術記録のサロンの owner / manager です。使用商材と写真も消すので、予約の削除と同じく、staff には403を返します。施術記録を削除すると、ほかに予約を参照する売上やレビューがなければ、予約を削除できるようになります。削除されたサロンの施術記録は404を返します。")
      @summary("Delete a treatment record")
      @delete
      delete(@path id: TreatmentRecordId):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("施術記録に写真を追加します。実行できるのは、施術記録の一覧と同じ利用者です。写真は、すべて追加するか、1枚も追加しません。顧客の同意(customerConsent)のない写真を isPublic にした場合と、リクエストのなかで同じ photoUrl か sortOrder を繰り返した場合は400を返します。施術記録に同じ photoUrl の写真がすでにある場合は409を返すので、同じリクエストを2回送っても、写真は2回追加されません。ほかの施術記録の写真と同じ photoUrl は指定できます。施術記録の写真が、追加済みのものと合わせて20枚を超える場合も409を返します。施術記録の取得と一覧が、写真をすべて返すからです。data.created に、追加した写真を、リクエストの順に ID を付けて返します。追加した写真は、施術記録の photos にも入ります。写真を1枚取得するオペレーションはないため、Locationヘッダーは返さず、links.record が施術記録を指します。追加すると、施術記録の updatedAt が追加した時刻になります。削除されたサロンの施術記録は404を返します。")
      @summary("Add photos to a treatment record")
      @route("/{id}/photos")
      @post
      addPhotos(
        @path id: TreatmentRecordId,
        @body request: TreatmentPhotoBulkCreateRequest,
      ):
        | {
            @statusCode statusCode: 201;
            @body response: ApiResponse<TreatmentPhotoBulkCreateResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("施術記録から写真を1枚削除します。誤って追加した写真を、施術記録を残したまま外すための操作で、削除した写真は元に戻せません。実行できるのは、施術記録の一覧と同じ利用者です。写真がその施術記録のものでない場合は404を返します。ほかの施術記録の写真も、存在しない写真と区別しません。削除すると施術記録の updatedAt が削除した時刻になり、残った写真の sortOrder は変わりません。削除されたサロンの施術記録は404を返します。")
      @summary("Remove a photo from a treatment record")
      @route("/{id}/photos/{photoId}")
      @delete
      removePhoto(
        @path id: TreatmentRecordId,
        @path photoId: TreatmentPhotoId,
      ):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("サロンの施術記録を集計した統計を取得します。統計は保存せず、リクエストのたびに、salonId のサロンの予約の施術記録のうち、作成日時が期間内のものを数えます。startDate と endDate は、施術記録の一覧と同じ比べ方で、両端を含み、指定しない側は限りません。どの値も、同じ時点の施術記録から数えます。期間に施術記録がない場合は、totalTreatments は0、2つの一覧は空配列、averageProcessingTime は null です。実行できるのは、施術記録の一覧と同じ利用者です。サロンのメンバーがほかのサロンの salonId を指定した場合は403を返します。salonId のサロンが存在しない場合と削除されている場合、endDate が startDate より前の場合は400を返します。links.self は、リクエストのパスとクエリを、指定したとおりに返します。")
      @summary("Get treatment statistics")
      @route("/statistics")
      @get
      getStatistics(...TreatmentStatisticsGetRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<TreatmentStatisticsResponse>;
          }
        | ProblemResponse<400>
        | CommonErrors;
    }
  }

  @route("/api/v1/medical-charts")
  @tag("Medical Charts")
  namespace MedicalChartOperations {
    interface MedicalChartCrud {
      @doc("絞り込み条件とページネーションを指定してカルテを一覧取得します。作成日時の新しい順(同時刻はIDの降順)に返します。削除された顧客のカルテは含みません。ページと件数は、同じ時点の値です。実行できるのは、顧客台帳と同じく admin とサロンのスタッフ(owner / manager / staff。所属サロンは問いません)です。顧客本人(ロール customer)を含め、それ以外のユーザーには403を返します。")
      @summary("List medical charts")
      @get
      list(...MedicalChartSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<MedicalChartResponse>;
          }
        | ProblemResponse<400>
        | CommonErrors;

      @doc("顧客のカルテを新規作成します。実行できるのは、カルテの一覧と同じ利用者です。customerIdの顧客が存在しないか削除されている場合は400を、顧客がすでにカルテを持つ場合は409を返します。Locationヘッダーとlinks.selfは、顧客IDによるカルテ取得のURLを指します。")
      @summary("Create a medical chart")
      @post
      create(@body request: MedicalChartCreateRequest):
        | {
            @statusCode statusCode: 201;
            @header("Location") location: string;
            @body response: ApiResponse<MedicalChartResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("顧客IDを指定してカルテを取得します。実行できるのは、カルテの一覧と同じ利用者です。顧客が存在しないか削除されている場合や、顧客がカルテを持たない場合は404を返します。")
      @summary("Get the medical chart of a customer")
      @route("/customer/{customerId}")
      @get
      getByCustomer(@path customerId: CustomerId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<MedicalChartResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("カルテを更新します。実行できるのは、カルテの一覧と同じ利用者です。カルテが存在しない場合や、カルテの顧客が削除されている場合は404を返します。")
      @summary("Update a medical chart")
      @patch
      update(
        @path id: MedicalChartId,
        @body request: MedicalChartUpdateRequest,
      ):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<MedicalChartResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | RequestBodyErrors
        | CommonErrors;

      @doc("施術時の注意喚起のため、顧客のアレルギー情報を一覧取得します。実行できるのは、カルテの一覧と同じ利用者です。顧客のカルテがなくても取得できます。施術の前に重いものから確かめられるように、重篤度の重い順(life_threatening、severe、moderate、mild)、同じ重篤度は記録した順(作成日時、同時刻はIDの順)に返します。ページと件数は、同じ時点の値です。顧客が存在しないか削除されている場合は404を返します。")
      @summary("List the allergies of a customer")
      @route("/customer/{customerId}/allergies")
      @get
      listAllergies(
        @path customerId: CustomerId,
        ...CustomerAllergySearchRequest,
      ):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<CustomerAllergyResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("顧客のアレルギーを1件追加します。実行できるのは、カルテの一覧と同じ利用者です。顧客のカルテがなくても追加できます。顧客が存在しないか削除されている場合は404を、顧客がすでに同じallergenNameのアレルギーを持つ場合は409を返します。アレルギーを1件取得するオペレーションはないため、Locationヘッダーは返さず、links.listがその顧客のアレルギーの一覧を指します。")
      @summary("Add an allergy of a customer")
      @route("/customer/{customerId}/allergies")
      @post
      addAllergy(
        @path customerId: CustomerId,
        @body request: CustomerAllergyCreateRequest,
      ):
        | {
            @statusCode statusCode: 201;
            @body response: ApiResponse<CustomerAllergyResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("顧客のアレルギーを更新します。実行できるのは、カルテの一覧と同じ利用者です。顧客が存在しないか削除されている場合や、アレルギーがその顧客のものでない場合は404を、顧客のほかのアレルギーと同じallergenNameにする場合は409を返します。links.listがその顧客のアレルギーの一覧を指します。")
      @summary("Update an allergy of a customer")
      @route("/customer/{customerId}/allergies/{allergyId}")
      @patch
      updateAllergy(
        @path customerId: CustomerId,
        @path allergyId: CustomerAllergyId,
        @body request: CustomerAllergyUpdateRequest,
      ):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<CustomerAllergyResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("誤って記録した顧客のアレルギーを削除します。施術の安全のための記録なので、削除できるのは管理者と、サロンのオーナー・マネージャーだけです（スタッフは403）。オーナーとマネージャーは、どのサロンに所属していても削除できます。顧客が存在しないか削除されている場合や、アレルギーがその顧客のものでない場合は404を返します。")
      @summary("Remove an allergy of a customer")
      @route("/customer/{customerId}/allergies/{allergyId}")
      @delete
      removeAllergy(
        @path customerId: CustomerId,
        @path allergyId: CustomerAllergyId,
      ):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;
    }
  }
}
