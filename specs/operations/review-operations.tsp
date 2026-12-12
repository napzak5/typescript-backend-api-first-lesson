import "@typespec/http";
import "@typespec/rest";
import "@typespec/openapi3";
import "../models/review.tsp";
import "../models/_shared/common.tsp";
import "../models/_shared/common-api-patterns.tsp";

using TypeSpec.Http;
using TypeSpec.Rest;
using TypeSpec.OpenAPI;
using BeautySalon.Models;

namespace BeautySalon.Operations {
  @route("/api/v1/reviews")
  @tag("Reviews")
  namespace ReviewOperations {
    interface ReviewCrud {
      @doc("レビューを一覧取得します。並びは sortBy で選びます。どの並びも、同じ値のレビューは投稿日時(createdAt)の新しい順、それも同じならIDの降順です。ページと件数は、同じ時点の値です。サロンを選ぶ人が読むものなので、認証は要りません。アクセストークンは確かめず、無効なトークンや期限の切れたトークンを付けても200を返します。削除されたサロンのレビューは含みません。スタッフや顧客が削除されても、そのレビューは含みます。salonId、staffId、customerId、bookingId に存在しないIDを指定した場合は、400ではなく空の一覧を返します。cursor のレビューは、絞り込みの条件に合わなくてもかまいません。並びの中で、そのレビューより後のものを返します。")
      @summary("List reviews")
      @useAuth(NoAuth)
      @get
      list(...ReviewSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<ReviewResponse>;
          }
        | ProblemResponse<400>
        | PublicErrors;

      @doc("来店した予約のレビューを投稿します。レビューは顧客の声なので、投稿できるのは、予約の顧客本人(ロール customer で、顧客のプロフィールがあるアカウント)だけです。admin、サロンの owner・manager・staff、プロフィールのない顧客のアカウント、プロフィールの顧客が削除されたアカウントには403を返します。customerId が自分の顧客IDでないリクエストも403です。bookingId が自分の予約でない場合(存在しない予約を含む)は400を返します。salonId がその予約のサロンでない場合(削除されたサロンを含む)と、staffId がその予約を担当したスタッフでない場合(削除されたスタッフを含む)も400で、両方が誤っていれば両方を返します。来店した予約だけをレビューできるので、予約のステータスが completed でない場合は409を返します。予約にすでにレビューがある場合も409です。投稿と同時に、サロンの rating と reviewCount を、そのサロンのレビューから数え直します。links.self はレビューを、links.list はレビューの一覧を指します。")
      @summary("Create review")
      @post
      create(@body request: ReviewCreateRequest):
        | {
            @statusCode statusCode: 201;
            @header("Location") location: string;
            @body response: ApiResponse<ReviewResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("レビューを1件取得します。レビューの一覧と同じく、認証は要らず、アクセストークンは確かめません。レビューが存在しない場合と、削除されたサロンのレビューの場合は404を返します。スタッフや顧客が削除されても、そのレビューは取得できます。links は、投稿と同じです。")
      @summary("Get review")
      @useAuth(NoAuth)
      @get
      get(@path id: ReviewId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<ReviewResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | PublicErrors;

      @doc("レビューを修正します。修正できるのは、レビューを書いた顧客本人だけです。投稿と同じく、ほかの人は顧客の声を書き換えないので、admin、サロンの owner・manager・staff、プロフィールのない顧客のアカウント、プロフィールの顧客が削除されたアカウントには403を返します。レビューが存在しない場合と、削除されたサロンのレビューの場合は404を返します。ほかの顧客のレビューは、404ではなく403です。レビューは誰でも読めるので、あることを隠さないからです。staffId が null のレビューに null 以外の staffRating を指定した場合は400を返します。サロンからの返信、参考になった数、通報の件数は、修正しても変わりません。overallRating が変わると、同時に、サロンの rating を、そのサロンのレビューから数え直します。links は、投稿と同じです。")
      @summary("Update review")
      @patch
      update(@path id: ReviewId, @body request: ReviewUpdateRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<ReviewResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | RequestBodyErrors
        | CommonErrors;

      @doc("レビューを削除します。削除できるのは、レビューを書いた顧客本人と admin です。admin は、規約に反するレビューと、本人から求められたレビューを、どのサロンのものでも、書いた顧客が削除されていても削除できます。サロンが自分に不利なレビューを消せないように、サロンの owner・manager・staff には403を返します。プロフィールのない顧客のアカウント、プロフィールの顧客が削除されたアカウント、ほかの顧客のレビューにも、修正と同じく403を返します。レビューが存在しない場合と、削除されたサロンのレビューの場合は404を返します。削除したレビューは、一覧、取得、集計に出ません。もう一度の削除と修正は404です。参考になったの評価、通報、サロンからの返信も、一緒に消えます。削除と同時に、サロンの rating と reviewCount を、そのサロンのレビューから数え直します。削除したあとは、その予約を削除でき、顧客は同じ予約にもう一度レビューを投稿できます。")
      @summary("Delete review")
      @delete
      delete(@path id: ReviewId):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("レビューを「参考になった」と評価し、評価したあとの参考になった数を返します。評価できるのは、顧客(ロール customer で、顧客のプロフィールがあるアカウント)だけです。参考になった順を顧客の評価だけで決め、サロンが自分のレビューを押し上げられないように、admin とサロンの owner・manager・staff には403を返します。プロフィールのない顧客のアカウント、プロフィールの顧客が削除されたアカウント、自分の書いたレビューにも403を返します。1人の顧客が1つのレビューを評価するのは1回です。同じ顧客の2回目は、数を変えずに200で今の数を返すので、何度送っても結果は同じです。評価と同時に、レビューの helpfulCount を、評価した顧客の数から数え直します。レビューが存在しない場合と、削除されたサロンのレビューの場合は404を返します。links は null で、レビューは取得で読みます。")
      @summary("Mark review as helpful")
      @route("/{id}/helpful")
      @post
      markHelpful(@path id: ReviewId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<ReviewHelpfulResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("規則に反すると思ったレビューを運営(admin)に通報し、受け付けた通報を返します。通報できるのは、顧客(ロール customer で、顧客のプロフィールがあるアカウント)と、レビューのサロンの owner・manager です。顧客は、どのサロンのレビューも通報できます。自分の書いたレビューは、自分で修正や削除ができるので403です。サロンは、レビューを削除できないので、事実と違うレビューなどを運営に知らせるために、自分のサロンのレビューを、誰が書いたものでも通報できます。ほかのサロンのレビューは、404ではなく403です。サロンの staff には、サロンを代表する owner・manager に任せるので403を、admin には、通報を扱う側で、レビューを自分で削除できるので403を返します。プロフィールのない顧客のアカウントと、プロフィールの顧客が削除されたアカウントにも403を返します。レビューが存在しない場合と、削除されたサロンのレビューの場合は404を返します。1つのアカウントが1つのレビューを通報できるのは1回で、2回目は409です。通報が却下されたあとも同じです。却下は運営の判断なので、同じアカウントが通報を繰り返して覆すことはできません。通報しても、レビューは隠れず、誰でも読めます。通報と同時に、レビューの reportCount を、未処理の通報の数から数え直します。links.review は、通報されたレビューを指します。")
      @summary("Report review")
      @route("/{id}/report")
      @post
      report(@path id: ReviewId, @body request: ReviewReportRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<ReviewReportResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("レビューへのサロンからの返信を書き、返信したあとのレビューを返します。ownerResponse に文字列を指定すると返信を書き(すでにあれば置き換えます)、null を指定すると返信を取り下げます。返信はサロンの公式の発言なので、書けるのは、レビューのサロンの owner・manager です。サロンの staff には、通報と同じく403を返します。admin は、規約に反する返信を、レビューごと消さずに取り下げるために、null を指定することだけができます。運営はサロンの代わりに返信を書かないので、admin が文字列を指定すると403です。顧客(レビューを書いた顧客を含む)にも403を返します。レビューが存在しない場合と、削除されたサロンのレビューの場合は404を返します。ほかのサロンのレビューは、404ではなく403です。いまと同じ返信を指定した場合と、返信のないレビューに null を指定した場合は、何も書かずに200で、そのときのレビューを返します。同じリクエストを2回送っても、ownerRespondedAt は変わりません。サロンの rating と reviewCount は変わりません。links は、投稿と同じです。")
      @summary("Respond to review")
      @route("/{id}/respond")
      @post
      respond(@path id: ReviewId, @body request: ReviewRespondRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<ReviewResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | RequestBodyErrors
        | CommonErrors;
    }
  }

  @route("/api/v1/review-reports")
  @tag("Reviews")
  namespace ReviewReportOperations {
    interface ReviewReportCrud {
      @doc("レビューの通報を一覧取得します。運営が届いた順に処理できるように、受け付けた順(createdAt の昇順。同時刻はIDの昇順)に返します。ページと件数は、同じ時点の値です。通報を扱うのは運営なので、実行できるのは admin だけです。削除されたサロンのレビューの通報は含みません。reviewId と salonId に存在しないIDを指定した場合は、400ではなく空の一覧を返します。cursor の通報は、絞り込みの条件に合わなくてもかまいません。")
      @summary("List review reports")
      @get
      list(...ReviewReportSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<ReviewReportResponse>;
          }
        | ProblemResponse<400>
        | CommonErrors;

      @doc("レビューに問題がないと判断した通報を却下し、却下した通報を返します。実行できるのは、通報の一覧と同じく admin だけです。status を dismissed に、resolvedBy を実行した admin のユーザーIDに、resolvedAt を却下した日時にし、同時に、レビューの reportCount を、未処理の通報の数から数え直します。すでに却下した通報は409を返します。通報が存在しない場合(通報されたレビューが削除された場合を含む)と、削除されたサロンのレビューの通報の場合は404を返します。規則に反するレビューは、通報を却下せずに、レビューを削除します。レビューの通報も一緒に消えます。links.review は、通報されたレビューを指します。")
      @summary("Dismiss review report")
      @route("/{id}/dismiss")
      @post
      dismiss(@path id: ReviewReportId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<ReviewReportResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;
    }
  }

  @route("/api/v1/salons/{salonId}/reviews")
  @tag("Reviews")
  namespace SalonReviewOperations {
    interface SalonReviewSummary {
      @doc("サロンのすべてのレビューを集計します。呼ぶたびにレビューから数えるので、いつも今のレビューの値です。averageRating と totalReviews は、サロンの rating と reviewCount と同じ値です。削除されたスタッフや顧客のレビューも数えます。レビューの一覧と同じく、認証は要らず、アクセストークンは確かめません。サロンが存在しない場合と、削除されている場合は404を返します。サロンのレビューそのものは、レビューの一覧を salonId で絞り込んで読みます。links.self は、この集計を指します。")
      @summary("Get salon reviews summary")
      @useAuth(NoAuth)
      @route("/summary")
      @get
      getSummary(@path salonId: SalonId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<ReviewSummaryResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | PublicErrors;
    }
  }

  @route("/api/v1/staff/{staffId}/reviews")
  @tag("Reviews")
  namespace StaffReviewOperations {
    interface StaffReviewSummary {
      @doc("staffId がそのスタッフのレビューを集計します。サロンの集計と同じく、呼ぶたびにレビューから数え、削除された顧客のレビューも数えます。レビューの一覧と同じく、認証は要らず、アクセストークンは確かめません。スタッフが存在しない場合と、スタッフかそのサロンが削除されている場合は404を返します。スタッフのレビューそのものは、レビューの一覧を staffId で絞り込んで読みます。links.self は、この集計を指します。")
      @summary("Get staff reviews summary")
      @useAuth(NoAuth)
      @route("/summary")
      @get
      getStaffSummary(@path staffId: StaffId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<ReviewSummaryResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | PublicErrors;
    }
  }
}
