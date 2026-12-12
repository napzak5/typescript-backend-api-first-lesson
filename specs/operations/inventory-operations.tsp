import "@typespec/http";
import "@typespec/rest";
import "@typespec/openapi3";
import "../models/inventory.tsp";
import "../models/_shared/common.tsp";
import "../models/_shared/common-api-patterns.tsp";

using TypeSpec.Http;
using TypeSpec.Rest;
using TypeSpec.OpenAPI;
using BeautySalon.Models;

namespace BeautySalon.Operations {
  @route("/api/v1/salons/{salonId}/products")
  @tag("Products")
  namespace ProductOperations {
    interface ProductCrud {
      @doc("サロンの商品を、絞り込み条件とページネーションを指定して一覧取得します。商品コード(productCode)の昇順、同じ商品コードならIDの昇順に返します。取り扱いをやめた商品(isActive が false)も含みます。実行できるのは admin と、パスのサロンの owner / manager / staff です。それ以外のユーザー(ほかのサロンのメンバー、顧客)には403を返します。cursorの商品の商品コードが、前のページを取得したあとに変わっていた場合は、変わったあとの商品コードの次から返します。")
      @summary("List products")
      @get
      list(@path salonId: SalonId, ...ProductSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<ProductResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("サロンに商品を登録します。実行できるのは admin と、パスのサロンの owner / manager です(staff には403を返します)。productCode がサロンの削除されていない商品と重複する場合は409を返します。在庫数の3つの値が minimumStock ≦ reorderPoint ≦ maximumStock の順に並んでいない場合は400を返します。在庫は、商品とは別に登録します。")
      @summary("Create product")
      @post
      create(@path salonId: SalonId, @body request: ProductCreateRequest):
        | {
            @statusCode statusCode: 201;
            @header("Location") location: string;
            @body response: ApiResponse<ProductResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("サロンの商品を1件取得します。実行できるのは、商品の一覧と同じ利用者です。取り扱いをやめた商品も取得できます。")
      @summary("Get product")
      @get
      get(@path salonId: SalonId, @path id: ProductId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<ProductResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("商品を更新します。実行できるのは、商品の登録と同じ利用者です。取り扱いをやめた商品も、在庫のある商品も更新できます。更新後の在庫数の3つの値が順に並んでいない場合は400を返します(一部だけを指定した場合は、ほかの値の現在の値と比べます)。保存されている発注点や最大在庫数を上回る最低在庫数にするときは、同じリクエストで、その値も書き換えるか null にします。productCode が、サロンの削除されていないほかの商品と重複する場合は409を返します。値が変わらない更新でも、updatedAt は更新した時刻になります。")
      @summary("Update product")
      @patch
      update(
        @path salonId: SalonId,
        @path id: ProductId,
        @body request: ProductUpdateRequest,
      ):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<ProductResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("商品を削除します。実行できるのは、商品の登録と同じ利用者です。取り扱いをやめた商品も削除できます。在庫のある商品は削除できず、409を返します。数量が0の在庫も、ロットや保管場所の記録なので、在庫に数えます。先に在庫を削除するか、削除せずに isActive を false にして取り扱いをやめます。削除した商品の商品コードは、ほかの商品に使えます。")
      @summary("Delete product")
      @delete
      delete(@path salonId: SalonId, @path id: ProductId):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;
    }
  }

  @route("/api/v1/inventory")
  @tag("Inventory")
  namespace InventoryOperations {
    interface InventoryCrud {
      @doc("在庫を、絞り込み条件とページネーションを指定して一覧取得します。商品の商品コード(productCode)の昇順、同じ商品ならロット番号の昇順(ロット番号のない在庫が先)、同じならIDの昇順に返します。管理者と、サロンのオーナー・マネージャー・スタッフが使えます(顧客のアカウントは403)。サロンのメンバーには、所属するサロンの在庫だけを返し、ほかのサロンのsalonIdを指定した場合は403を返します。管理者には、salonIdを指定しなければ、すべてのサロンの在庫を返します。cursorは、操作者が読める在庫であれば、絞り込み条件に合わない在庫でも指定でき、その位置の続きを返します。")
      @summary("List inventory")
      @get
      list(...InventorySearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<InventoryResponse>;
          }
        | ProblemResponse<400>
        | CommonErrors;

      @doc("商品の在庫を新規登録します。在庫数は0で登録され、入庫は在庫移動か発注の入荷で記録します。残っている在庫を記録できるように、取り扱いをやめた商品(isActive が false)の在庫も登録できます。管理者と、salonIdのサロンのオーナー・マネージャーが使えます(スタッフは403)。ほかのサロンのsalonIdを指定した場合は403を、salonIdのサロンが存在しない場合や、productIdにsalonIdのサロンの商品ではないIDを指定した場合、lotNumberが商品のロット管理(requiresLotTracking)と合わない場合は400を、同じサロン・商品に、同じロット番号の在庫(ロット番号のない在庫どうしを含む)がすでにある場合は409を返します。")
      @summary("Create an inventory record")
      @post
      create(@body request: InventoryCreateRequest):
        | {
            @statusCode statusCode: 201;
            @header("Location") location: string;
            @body response: ApiResponse<InventoryResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("IDを指定して在庫を1件取得します。管理者と、在庫のサロンのオーナー・マネージャー・スタッフが使えます。")
      @summary("Get an inventory record")
      @get
      get(@path id: InventoryId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<InventoryResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("在庫のロット番号、使用期限、保管場所、棚番号、備考を更新します。在庫数、サロン、商品は変更できません。サロンの中で保管場所を変える場合は、在庫移動ではなく、この更新を使います。1つの商品の1つのロットは、サロンの中で1件の在庫だからです。値が変わらない更新でも、updatedAt は更新した時刻になります。管理者と、在庫のサロンのオーナー・マネージャーが使えます(スタッフは403)。lotNumberを指定した場合に、商品のロット管理(requiresLotTracking)と合わないときは400を、同じサロン・商品のほかの在庫と重複するときは409を返します。lotNumberを指定しない更新は、ロット番号を確かめません。")
      @summary("Update an inventory record")
      @patch
      update(@path id: InventoryId, @body request: InventoryUpdateRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<InventoryResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("在庫を削除します。削除した在庫は戻せません。在庫が帳簿から消えないように、在庫数(currentStock)が0でない在庫は削除できず、409を返します。先に、使い切る(use・sale)、捨てる(disposal)、ほかのサロンに移す(transfer)、帳簿を直す(adjustment)などの在庫移動か、0と数える棚卸で、在庫数を0にします。この在庫の在庫移動の記録と、発注の明細は残り、その inventoryId は null になります。発注の途中の在庫も削除できます。削除した在庫の履歴(listMovements)は取得できません。削除した在庫のロット番号は、同じ商品のほかの在庫に使えます。管理者と、在庫のサロンのオーナー・マネージャーが使えます(スタッフは403)。")
      @summary("Delete an inventory record")
      @delete
      delete(@path id: InventoryId):
        | {
            @statusCode statusCode: 204;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;

      @doc("発注を考える商品の在庫を一覧取得します。取り扱い中の商品(isActive が true)のうち、サロンにあるその商品の在庫数(currentStock)の合計が、商品の最低在庫数(minimumStock)以下のものの、すべての在庫を返します。合計が最低在庫数と同じ商品も含みます。thresholdを指定した場合は、最低在庫数の代わりに、その値と比べます。在庫の一覧なので、在庫を1件も登録していない商品は含みません。商品ごとに発注する数量を求めるのは、発注の提案(listReorderSuggestions)です。並びは在庫の一覧と同じです。cursorは、salonIdのサロンの在庫であれば、この一覧に含まれない在庫でも指定できます。管理者と、salonIdのサロンのオーナー・マネージャー・スタッフが使えます。ほかのサロンのsalonIdを指定した場合は403を、salonIdのサロンが存在しない場合は400を返します。")
      @summary("List low-stock inventory")
      @route("/low-stock")
      @get
      listLowStock(...InventoryLowStockSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<InventoryResponse>;
          }
        | ProblemResponse<400>
        | CommonErrors;

      @doc("早く使うか、捨てる在庫を一覧取得します。在庫数(currentStock)が0より多い在庫のうち、使用期限が、サロンのタイムゾーンでの今日から days 日後まで(今日と days 日後を含む)のものを、期限がすでに過ぎたものも含めて返します。使用期限のない在庫は含みません。取り扱いをやめた商品の在庫も、在庫数が0より多ければ含みます。使用期限の早い順、同じ日ならIDの昇順に返します。cursorは、salonIdのサロンの、使用期限のある在庫であれば、在庫数が0になってこの一覧から外れた在庫でも指定できます。管理者と、salonIdのサロンのオーナー・マネージャー・スタッフが使えます。ほかのサロンのsalonIdを指定した場合は403を、salonIdのサロンが存在しない場合は400を返します。")
      @summary("List expiring inventory")
      @route("/expiring")
      @get
      listExpiring(...InventoryExpiringSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<InventoryResponse>;
          }
        | ProblemResponse<400>
        | CommonErrors;

      @doc("在庫移動を1件記録し、対象在庫の currentStock と availableStock に quantity を加算します。reservedStock は変わりません。対象在庫の updatedAt も更新します。記録した在庫移動は、変更も削除もできません。誤りは、逆向きの在庫移動で直します。管理者と、在庫のサロンのオーナー・マネージャーはすべての在庫操作区分を、スタッフは purchase・sale・use・return を記録できます。在庫操作区分は本文にあるので、スタッフの adjustment・disposal・transfer には、本文を確かめたあとで403を返します(本文が規則に合わなければ400)。200で記録した在庫移動を返します。在庫移動を1件取得するオペレーションはないため、links は self を持たず、links.inventory が対象在庫を、links.movements がその履歴を指します。inventoryIdの在庫が存在しない場合、quantityの符号が在庫操作区分と合わない場合、adjustment・disposal の reason が null の場合、referenceType と referenceId の一方だけを指定した場合、totalCost が 2147483647 を超える場合は400を、移動後の在庫数が reservedStock を下回る場合(引当がなければ、在庫数が負になる場合)と 99999999.99 を超える場合は409を返し、何も記録しません。")
      @summary("Record a stock movement")
      @route("/movement")
      @post
      recordMovement(@body request: InventoryMovementRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<InventoryTransactionResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("在庫の在庫移動の履歴を、新しい順(createdAt の降順、同じなら id の降順)に、絞り込み条件とページネーションを指定して取得します。startDate と endDate は、操作日時(createdAt)を、レスポンスと同じミリ秒までの値で比べます。レスポンスの createdAt を指定すると、その在庫移動も一致します。ページと件数は、同じ時点の値です。cursorは、その在庫の在庫移動であれば、絞り込み条件に合わないものでも指定でき、その位置の続きを返します。管理者と、在庫のサロンのオーナー・マネージャー・スタッフが使えます。endDate が startDate より前の場合は400を返します。")
      @summary("List stock movements of an inventory record")
      @route("/{id}/movements")
      @get
      listMovements(
        @path id: InventoryId,
        ...InventoryTransactionSearchRequest,
      ):
        | {
            @statusCode statusCode: 200;

            @body
            response: CursorPaginationResponse<InventoryTransactionResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("棚卸で数えた在庫数量を登録し、帳簿の在庫数を数えた値に合わせます。数えるのは items に指定した在庫だけで、指定しなかった在庫は変わりません。差異のある在庫は、差分(数えた値から在庫数を引いた値)を在庫移動(adjustment)として記録して currentStock を数えた値に、availableStock を数えた値から reservedStock を引いた値にし、差異のない在庫には在庫移動を記録しません。この在庫移動の unitCost・totalCost・referenceType・referenceId は null です。itemsのすべての在庫の lastCountedAt を棚卸の時刻に、lastCountedBy を操作したスタッフ(管理者はnull)にします。差異のない在庫も同じです。1回の棚卸の lastCountedAt・updatedAt と在庫移動の createdAt は同じ時刻で、履歴(listMovements)では、同じ棚卸の調整が同じ時刻に並びます。棚卸には URL がないため、links は null です。管理者と、salonIdのサロンのオーナー・マネージャーが使えます(スタッフは403)。すべての在庫を処理するか、どの在庫も処理しません。ほかのサロンのsalonIdを指定した場合は403を、salonIdのサロンが存在しない場合や、itemsにsalonIdのサロンの在庫ではないIDや重複したIDを指定した場合は400を、数えた値が reservedStock を下回る在庫がある場合は409を返して、どの在庫も更新しません。409の detail は、items の順で最初の、その在庫を示します。")
      @summary("Perform a stock count")
      @route("/stock-count")
      @post
      performStockCount(@body request: InventoryStockCountRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<InventoryStockCountResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("サロンの在庫が仕入価格でいくらになるか(在庫評価額)を、商品カテゴリ別に集計して返します。在庫数量(currentStock)に商品のいまの仕入価格(purchasePrice)を掛けた額をカテゴリごとに合計して円に四捨五入し、在庫のある商品の数を品目数として数えます。仕入れたときの単価(在庫移動の unitCost)は使いません。在庫数量が0の在庫は数えません。取り扱いをやめた商品も、在庫があれば数えます。並びは評価額の降順、同じ場合はカテゴリの昇順(カテゴリ未設定は最後)です。links.self は、このリクエストを指します。管理者と、salonIdのサロンのオーナー・マネージャーが使えます(スタッフは403)。ほかのサロンのsalonIdを指定した場合は403を、salonIdのサロンが存在しない場合は400を返します。")
      @summary("Get the inventory value report")
      @route("/value-report")
      @get
      getValueReport(...InventoryValueReportRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<InventoryValueReportResponse>;
          }
        | ProblemResponse<400>
        | CommonErrors;
    }
  }

  @route("/api/v1/purchase-orders")
  @tag("Purchase Orders")
  namespace PurchaseOrderOperations {
    interface PurchaseOrderCrud {
      @doc("発注を、絞り込み条件とページネーションを指定して一覧取得します。発注日時(orderDate)の新しい順、同じ日時ならIDの降順に返します。一覧の発注も、明細を含みます。ページと件数は、同じ時点の値です。実行できるのは、管理者と、サロンのオーナー・マネージャー・スタッフです。サロンのメンバーには、所属するサロンの発注だけを返し、ほかのサロンのsalonIdを指定した場合は403を返します。管理者には、salonIdを指定しなければ、すべてのサロンの発注を返します。endDateがstartDateより前の場合は400を返します。")
      @summary("List purchase orders")
      @get
      list(...PurchaseOrderSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<PurchaseOrderResponse>;
          }
        | ProblemResponse<400>
        | CommonErrors;

      @doc("サロンの発注を、ステータス draft で作成します。発注番号、発注日時、明細の商品コード・商品名・単位、金額は、サーバーが決めます。実行できるのは、発注の一覧と同じ利用者です。サロンのメンバーが、ほかのサロンのsalonIdを指定した場合は403を返します。明細のinventoryIdが、salonIdのサロンの在庫の行でない場合、同じ在庫の行を2回指定した場合、明細の金額か、発注の合計金額が 2,147,483,647 円を超える場合は400を返し、何も作成しません。サーバーが決めた発注番号がほかの発注の番号と重なった場合は、別の番号で作成し直します。3回続けて重なった場合だけ、500を返します。")
      @summary("Create a purchase order")
      @post
      create(@body request: PurchaseOrderCreateRequest):
        | {
            @statusCode statusCode: 201;
            @header("Location") location: string;
            @body response: ApiResponse<PurchaseOrderResponse>;
          }
        | ProblemResponse<400>
        | RequestBodyErrors
        | CommonErrors;

      @doc("発注を1件取得します。明細を含みます。実行できるのは、発注の一覧と同じ利用者です。")
      @summary("Get a purchase order")
      @get
      get(@path id: OrderId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<PurchaseOrderResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | CommonErrors;

      @doc("発注の納品予定日時とメモを書き換え、ステータスを1つ進めます。statusで進められるのは、draft から pending、approved から ordered、ordered から shipped です。今と同じステータスを指定した更新と、statusを指定しない更新は、ほかの項目だけを書き換えます。承認の記録(approvedBy、approvedAt)は変わりません。実行できるのは、発注の一覧と同じ利用者です。それ以外のステータスへの更新と、delivered か cancelled の発注の更新(メモだけの更新を含みます)は、409を返します。")
      @summary("Update a purchase order")
      @patch
      update(@path id: OrderId, @body request: PurchaseOrderUpdateRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<PurchaseOrderResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("承認待ち(pending)の発注を承認し、ステータスを approved にします。承認したスタッフを approvedBy に、承認した日時を approvedAt に記録します。実行できるのは、管理者と、発注のサロンのオーナー・マネージャーです(スタッフには403を返します)。発注が pending でない場合は409を返します。")
      @summary("Approve a purchase order")
      @route("/{id}/approve")
      @post
      approve(@path id: OrderId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<PurchaseOrderResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | CommonErrors;

      @doc("発注を取り消し、ステータスを cancelled にします。取り消した日時を cancelledAt に、本文の理由を cancellationReason に記録します。納品されるまでの発注は、仕入先が出荷したあと(shipped)でも取り消せます。仕入先との話し合いで、返送することがあるからです。実行できるのは、発注の承認と同じ利用者です。発注が delivered か cancelled の場合は409を返します。")
      @summary("Cancel a purchase order")
      @route("/{id}/cancel")
      @post
      cancel(@path id: OrderId, @body request: PurchaseOrderCancelRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<PurchaseOrderResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("仕入先に発注した(ordered)か、仕入先が出荷した(shipped)発注の入荷を記録します。出荷を記録していない ordered の発注も入荷できます。approved までの発注は、まだ仕入先に頼んでいないので、入荷できません。本文の明細ごとに、在庫の行の currentStock と availableStock を届いた数量だけ増やし、在庫の移動を1件記録します。発注は delivered になり、actualDelivery は入荷した日時になります。記録する在庫の移動は、transactionType が purchase、unitCost が明細の unitPrice、referenceType が purchase_order、referenceId が発注の ID、reason が null、performedBy が操作したスタッフ(管理者は null)です。入荷した日時、発注と在庫の行の updatedAt、在庫の移動の createdAt は、同じ時刻です。入荷は発注ごとに1回で、本文に書かなかった明細は入荷しません。届かなかった明細も、そのあとに届くことはないものとして、発注を閉じます。実行できるのは、発注の一覧と同じ利用者です。発注が ordered でも shipped でもない場合は409を返します。本文のinventoryIdが発注の明細の在庫の行でない場合(在庫の行を削除した明細は入荷できません)と、数量が明細の発注数量を超える場合は400を、入荷後の在庫数が 99,999,999.99 を超える在庫の行がある場合は409を返します。400と409の場合は、何も記録しません。")
      @summary("Receive a purchase order")
      @route("/{id}/receive")
      @post
      receive(@path id: OrderId, @body request: PurchaseOrderReceiveRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<PurchaseOrderResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("サロンが次に頼むとよい商品と、推奨する発注数量を、商品ごとに一覧取得します。載るのは、取り扱い中(isActive が true)で、サロンに在庫の行があり、在庫数と発注中の数量の和が発注点(reorderPoint、ない場合は minimumStock)以下で、推奨する発注数量が0より大きい商品です。和が発注点と同じ商品も載ります。商品コード(productCode)の昇順、同じ商品コードなら商品IDの昇順に返します。meta.nextCursor は、ページの最後の商品のIDです。cursor の商品が提案に載っていなくても、削除した商品でも、サロンの商品なら、その商品コードの次から返します。ページと件数は、同じ時点の値です。提案は記録せず、読むたびに、商品、在庫の行、発注から求めます。提案は商品ごとで、発注の明細は在庫の行ごとなので、提案から発注を作るときは、その商品の在庫の行を選んで、発注の作成に指定します。実行できるのは、発注の一覧と同じ利用者です。サロンのメンバーが、ほかのサロンのsalonIdを指定した場合は403を返します。cursor がサロンの商品を指さない場合は400を返します。")
      @summary("List reorder suggestions")
      @route("/reorder-suggestions")
      @get
      listReorderSuggestions(...ReorderSuggestionSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<ReorderSuggestionResponse>;
          }
        | ProblemResponse<400>
        | CommonErrors;
    }
  }

  @route("/api/v1/inventory-alerts")
  @tag("Inventory Alerts")
  namespace InventoryAlertOperations {
    interface InventoryAlertCrud {
      @doc("サロンの今出ている在庫アラートを、絞り込み条件とページネーションを指定して一覧取得します。商品の一覧と同じく商品コード(productCode)の昇順、同じ商品コードなら商品IDの昇順に並べ、同じ商品のアラートは、商品のアラートを先に、在庫の行のアラートを使用期限の早い順、同じ日なら在庫IDの昇順に返します。ページと件数は、同じ時点の値です。meta.nextCursor は、ページの最後のアラートの在庫ID(商品のアラートでは商品ID)です。cursor の商品や在庫の行にアラートが今出ていなくても、その位置の続きを返します。管理者と、salonIdのサロンのオーナー・マネージャー・スタッフが使えます。ほかのサロンのsalonIdを指定した場合は403を、salonIdのサロンが存在しない場合や、cursorがサロンの商品か在庫の行を指さない場合は400を返します。")
      @summary("List active inventory alerts")
      @get
      list(...InventoryAlertSearchRequest):
        | {
            @statusCode statusCode: 200;
            @body response: CursorPaginationResponse<InventoryAlertResponse>;
          }
        | ProblemResponse<400>
        | CommonErrors;

      @doc("今出ている在庫アラートを、操作者が確認したことを記録します。確認するアラートは、本文の alert、productId、inventoryId で指定します。確認の記録には、そのときのアラートの重要度、閾値、使用期限を残します。確認は、在庫や閾値、使用期限が変わってアラートの状態が変わると、有効でなくなります。管理者と、商品のサロンのオーナー・マネージャー・スタッフが使えます。200で確認したアラートを返し、その acknowledgement が、作成した確認の記録です。アラートには1件ごとのURLがないため、links は self を持たず、links.list がそのサロンのアラートの一覧を、links.summary が件数を指します。alertとinventoryIdの組み合わせが合わない場合は400を、商品か在庫の行が存在しないかほかのサロンのものである場合、在庫の行がproductIdの商品のものでない場合、そのアラートが今出ていない場合(同じ商品や在庫の行に別の種別のアラートが出ている場合を含みます)は404を、アラートが確認済み(有効な確認がある)の場合は409を返します。")
      @summary("Acknowledge an inventory alert")
      @route("/acknowledge")
      @post
      acknowledge(@body request: InventoryAlertAcknowledgeRequest):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<InventoryAlertResponse>;
          }
        | ProblemResponse<400>
        | ProblemResponse<404>
        | ProblemResponse<409>
        | RequestBodyErrors
        | CommonErrors;

      @doc("サロンの今出ている在庫アラートの件数を、重要度別と確認状況別に集計して返します。数えるのは、絞り込み条件のない一覧と同じアラートで、どの件数も同じ時点のものです。管理者と、salonIdのサロンのオーナー・マネージャー・スタッフが使えます。ほかのサロンのsalonIdを指定した場合は403を、salonIdのサロンが存在しない場合は400を返します。")
      @summary("Get the inventory alert summary")
      @route("/summary")
      @get
      getSummary(@query salonId: SalonId):
        | {
            @statusCode statusCode: 200;
            @body response: ApiResponse<InventoryAlertSummaryResponse>;
          }
        | ProblemResponse<400>
        | CommonErrors;
    }
  }
}
