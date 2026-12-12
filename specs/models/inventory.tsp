import "@typespec/http";
import "./_shared/common.tsp";

using TypeSpec.Http;
using BeautySalon.Models;

namespace BeautySalon.Models {
  @doc("""
    在庫移動種別区分 - 在庫数を増減させた操作の種類を表す区分
    
    purchase: 仕入 - 仕入先から商品を受け入れた入庫
    sale: 販売 - 顧客への店頭販売による出庫
    use: 施術使用 - 施術の材料として消費した出庫
    adjustment: 調整 - 棚卸差異など、帳簿の在庫数を実際の数に合わせる増減
    return: 返品 - 仕入先への返品による出庫、または顧客からの返品による入庫
    disposal: 廃棄 - 期限切れや破損で使えなくなった在庫を除く出庫
    transfer: 移動 - ほかのサロンとの間の移動による増減
    """)
  enum InventoryTransactionType {
    purchase,
    sale,
    use,
    adjustment,
    `return`,
    disposal,
    transfer,
  }

  @doc("""
    在庫アラート種別区分 - 在庫に対して発生するアラートの種類
    
    low_stock: 在庫僅少 - 取り扱い中の商品の、サロンにある在庫の和が最低在庫数(minimumStock)以下の状態
    expiring: 期限間近 - 在庫のある行の使用期限が、サロンのタイムゾーンでの今日から30日後まで(両端を含む)の状態
    expired: 期限切れ - 在庫のある行の使用期限が、サロンのタイムゾーンでの今日より前の状態
    overstock: 過剰在庫 - 取り扱い中の商品の、サロンにある在庫の和が最大在庫数(maximumStock)を超えた状態。最大在庫数のない商品には発生しない
    """)
  enum InventoryAlertType {
    low_stock,
    expiring,
    expired,
    overstock,
  }

  @doc("""
    アラート重要度区分 - 在庫アラートの重要度
    
    info: 情報 - 対応を急がない通知
    warning: 警告 - 早めの対応が必要な通知
    critical: 重大 - 直ちに対応が必要な通知
    
    low_stock は在庫の和が0なら critical、それ以外は warning。overstock は info、expiring は warning、expired は critical
    """)
  enum InventoryAlertSeverityType {
    info,
    warning,
    critical,
  }

  @doc("""
    商品レスポンス - サロンが店頭で売る、または施術で使う商品1件を表す。
    在庫数の3つの値は、null でないものの間で minimumStock ≦ reorderPoint ≦ maximumStock の順に並ぶ
    """)
  model ProductResponse {
    @doc("商品 ID")
    id: ProductId;

    @doc("商品を持つサロン ID")
    salonId: SalonId;

    @doc("商品コード。サロンの削除されていない商品の間で一意")
    productCode: string;

    @doc("商品名")
    name: string;

    @doc("説明。未設定の場合はnull")
    description: string | null;

    @doc("商品カテゴリ。在庫評価額をカテゴリ別に集計する単位。未設定の場合はnull")
    category: string | null;

    @doc("ブランド。未設定の場合はnull")
    brand: string | null;

    @doc("仕入価格(円)。未設定の場合はnull")
    purchasePrice: int32 | null;

    @doc("希望小売価格(定価、円)。未設定の場合はnull")
    retailPrice: int32 | null;

    @doc("サロンの店頭での販売価格(円)。未設定の場合はnull")
    salonPrice: int32 | null;

    @doc("数量の単位(本、ml など)")
    unit: string;

    @doc("最低在庫数。在庫数がこれを下回らないように発注する")
    minimumStock: float64;

    @doc("最大在庫数。未設定の場合はnull")
    maximumStock: float64 | null;

    @doc("発注点。在庫数がこれ以下になったら発注する。未設定の場合はnull")
    reorderPoint: float64 | null;

    @doc("仕入先の名前。未設定の場合はnull")
    supplier: string | null;

    @doc("仕入先の商品コード。未設定の場合はnull")
    supplierProductCode: string | null;

    @doc("発注から納品までの日数。未設定の場合はnull")
    leadTimeDays: int32 | null;

    @doc("商品画像の URL。未設定の場合はnull")
    imageUrl: string | null;

    @doc("バーコード。未設定の場合はnull")
    barcode: string | null;

    @doc("店頭で販売する商品か")
    isForSale: boolean;

    @doc("施術で使う商品か")
    isForTreatment: boolean;

    @doc("在庫をロット番号で分けて管理するか")
    requiresLotTracking: boolean;

    @doc("使用期限までの月数の目安。未設定の場合はnull")
    expiryMonths: int32 | null;

    @doc("保管条件。未設定の場合はnull")
    storageConditions: string | null;

    @doc("安全データシート(SDS)の URL。未設定の場合はnull")
    safetyDataSheet: string | null;

    @doc("取り扱い中か。取り扱いをやめた商品は false")
    isActive: boolean;

    @doc("レコード作成日時")
    createdAt: utcDateTime;

    @doc("レコード最終更新日時")
    updatedAt: utcDateTime;
  }

  @doc("""
    商品新規登録リクエスト - 商品を持つサロンはパスの salonId で指定する。
    文字列は、空文字と、空白だけの文字列(全角の空白を含む)を指定できない。
    在庫数の3つの値は、null でないものの間で minimumStock ≦ reorderPoint ≦ maximumStock の順に指定する
    """)
  model ProductCreateRequest {
    @doc("商品コード。サロンの削除されていない商品の間で一意(取り扱いをやめた商品のコードも重複になる)。大文字と小文字は区別する")
    @minLength(1)
    @maxLength(100)
    productCode: string;

    @doc("商品名")
    @minLength(1)
    @maxLength(255)
    name: string;

    @doc("説明。未設定の場合はnull")
    description: string | null;

    @doc("商品カテゴリ。未設定の場合はnull")
    @maxLength(100)
    category: string | null;

    @doc("ブランド。未設定の場合はnull")
    @maxLength(100)
    brand: string | null;

    @doc("仕入価格(円)。未設定の場合はnull")
    @minValue(0)
    purchasePrice: int32 | null;

    @doc("希望小売価格(定価、円)。未設定の場合はnull")
    @minValue(0)
    retailPrice: int32 | null;

    @doc("サロンの店頭での販売価格(円)。未設定の場合はnull")
    @minValue(0)
    salonPrice: int32 | null;

    @doc("数量の単位(本、ml など)")
    @minLength(1)
    @maxLength(20)
    unit: string;

    @doc("最低在庫数。小数第2位まで")
    @minValue(0)
    @maxValue(99999999.99)
    minimumStock: float64;

    @doc("最大在庫数。小数第2位まで。minimumStock 以上。未設定の場合はnull")
    @minValue(0)
    @maxValue(99999999.99)
    maximumStock: float64 | null;

    @doc("発注点。小数第2位まで。minimumStock 以上、maximumStock 以下。未設定の場合はnull")
    @minValue(0)
    @maxValue(99999999.99)
    reorderPoint: float64 | null;

    @doc("仕入先の名前。未設定の場合はnull")
    @maxLength(255)
    supplier: string | null;

    @doc("仕入先の商品コード。未設定の場合はnull")
    @maxLength(100)
    supplierProductCode: string | null;

    @doc("発注から納品までの日数。未設定の場合はnull")
    @minValue(0)
    leadTimeDays: int32 | null;

    @doc("商品画像の URL。画面がそのままリンクにできるように、http か https で、ホスト名がドメイン名の URL に限る(localhost や IP アドレスは指定できない)。未設定の場合はnull")
    @maxLength(500)
    imageUrl: string | null;

    @doc("バーコード。未設定の場合はnull")
    @maxLength(100)
    barcode: string | null;

    @doc("店頭で販売する商品か")
    isForSale: boolean;

    @doc("施術で使う商品か")
    isForTreatment: boolean;

    @doc("在庫をロット番号で分けて管理するか")
    requiresLotTracking: boolean;

    @doc("使用期限までの月数の目安。未設定の場合はnull")
    @minValue(1)
    expiryMonths: int32 | null;

    @doc("保管条件。未設定の場合はnull")
    storageConditions: string | null;

    @doc("安全データシート(SDS)の URL。画面がそのままリンクにできるように、http か https で、ホスト名がドメイン名の URL に限る(localhost や IP アドレスは指定できない)。未設定の場合はnull")
    @maxLength(500)
    safetyDataSheet: string | null;

    @doc("取り扱い中か")
    isActive: boolean;
  }

  @doc("""
    商品部分更新リクエスト - 商品を持つサロンは変更できない。
    文字列は、空文字と、空白だけの文字列(全角の空白を含む)を指定できない。
    在庫数の3つの値は、更新後の値の間で minimumStock ≦ reorderPoint ≦ maximumStock の順に並ぶ
    """)
  model ProductUpdateRequest {
    @doc("商品コード。サロンの削除されていない、ほかの商品と重複できない(比べ方は登録と同じ)。その商品がいま持つコードは指定できる")
    @minLength(1)
    @maxLength(100)
    productCode?: string;

    @doc("商品名")
    @minLength(1)
    @maxLength(255)
    name?: string;

    @doc("説明。nullでクリア")
    description?: string | null;

    @doc("商品カテゴリ。nullでクリア")
    @maxLength(100)
    category?: string | null;

    @doc("ブランド。nullでクリア")
    @maxLength(100)
    brand?: string | null;

    @doc("仕入価格(円)。nullでクリア")
    @minValue(0)
    purchasePrice?: int32 | null;

    @doc("希望小売価格(定価、円)。nullでクリア")
    @minValue(0)
    retailPrice?: int32 | null;

    @doc("サロンの店頭での販売価格(円)。nullでクリア")
    @minValue(0)
    salonPrice?: int32 | null;

    @doc("数量の単位(本、ml など)")
    @minLength(1)
    @maxLength(20)
    unit?: string;

    @doc("最低在庫数。小数第2位まで")
    @minValue(0)
    @maxValue(99999999.99)
    minimumStock?: float64;

    @doc("最大在庫数。小数第2位まで。nullでクリア")
    @minValue(0)
    @maxValue(99999999.99)
    maximumStock?: float64 | null;

    @doc("発注点。小数第2位まで。nullでクリア")
    @minValue(0)
    @maxValue(99999999.99)
    reorderPoint?: float64 | null;

    @doc("仕入先の名前。nullでクリア")
    @maxLength(255)
    supplier?: string | null;

    @doc("仕入先の商品コード。nullでクリア")
    @maxLength(100)
    supplierProductCode?: string | null;

    @doc("発注から納品までの日数。nullでクリア")
    @minValue(0)
    leadTimeDays?: int32 | null;

    @doc("商品画像の URL(http か https で、ホスト名がドメイン名の URL に限る)。nullでクリア")
    @maxLength(500)
    imageUrl?: string | null;

    @doc("バーコード。nullでクリア")
    @maxLength(100)
    barcode?: string | null;

    @doc("店頭で販売する商品か")
    isForSale?: boolean;

    @doc("施術で使う商品か")
    isForTreatment?: boolean;

    @doc("在庫をロット番号で分けて管理するか。在庫のある商品でも変更でき、すでにある在庫のロット番号は変わらない")
    requiresLotTracking?: boolean;

    @doc("使用期限までの月数の目安。nullでクリア")
    @minValue(1)
    expiryMonths?: int32 | null;

    @doc("保管条件。nullでクリア")
    storageConditions?: string | null;

    @doc("安全データシート(SDS)の URL(http か https で、ホスト名がドメイン名の URL に限る)。nullでクリア")
    @maxLength(500)
    safetyDataSheet?: string | null;

    @doc("取り扱い中か")
    isActive?: boolean;
  }

  @doc("商品一覧・検索リクエスト - 絞り込み条件とページネーションを指定する。並びは list に書く")
  model ProductSearchRequest {
    @query
    @doc("1ページあたりの取得件数上限")
    @minValue(1)
    @maxValue(100)
    limit?: int32 = 20;

    @query
    @doc("取得開始位置を示すカーソル")
    cursor?: string;

    @query
    @doc("商品名・商品コード・ブランドに対する部分一致キーワード(大文字小文字を区別しない。% と _ は、ただの文字として扱う。空白だけは指定できない)")
    @minLength(1)
    @maxLength(100)
    keyword?: string;

    @query
    @doc("商品カテゴリによる絞り込み(完全一致。大文字小文字を区別する。空白だけは指定できない)")
    @minLength(1)
    @maxLength(100)
    category?: string;

    @query
    @doc("バーコードによる絞り込み(完全一致。空白だけは指定できない)")
    @minLength(1)
    @maxLength(100)
    barcode?: string;

    @query
    @doc("取り扱い中かどうかによる絞り込み。指定しない場合は取り扱いをやめた商品も返す")
    isActive?: boolean;

    @query
    @doc("店頭で販売する商品かどうかによる絞り込み")
    isForSale?: boolean;

    @query
    @doc("施術で使う商品かどうかによる絞り込み")
    isForTreatment?: boolean;
  }

  @doc("""
    在庫レスポンス - サロンにある、1つの商品の1つのロットの在庫を表す。同じサロン・商品の在庫の間で、ロット番号は重ならない(ロット番号のない在庫も1つまで)。
    currentStock と availableStock は、在庫移動、棚卸、発注の入荷によってのみ変わり、どれも在庫移動を記録する。reservedStock を変えるオペレーションはない
    """)
  model InventoryResponse {
    @doc("在庫 ID")
    id: InventoryId;

    @doc("在庫を管理するサロン ID")
    salonId: SalonId;

    @doc("在庫の対象となる商品 ID")
    productId: ProductId;

    @doc("現在の在庫数量。引当済みの数量(reservedStock)を含む")
    currentStock: float64;

    @doc("引当中の数量を除いた、利用できる在庫数量。常に currentStock - reservedStock")
    availableStock: float64;

    @doc("引当済み(予約済み)の在庫数量。0以上 currentStock 以下。APIで登録した在庫では0")
    reservedStock: float64;

    @doc("ロット番号。ロット管理をしない場合はnull")
    lotNumber: string | null;

    @doc("使用期限。期限のない場合はnull")
    expiryDate: plainDate | null;

    @doc("サロン内の保管場所。未設定の場合はnull")
    location: string | null;

    @doc("保管場所内の棚番号。未設定の場合はnull")
    shelf: string | null;

    @doc("最後に棚卸を行った日時。棚卸をしていない場合はnull")
    lastCountedAt: utcDateTime | null;

    @doc("最後に棚卸を行ったスタッフ ID。棚卸をしていない場合と、最後の棚卸を管理者が行った場合はnull")
    lastCountedBy: StaffId | null;

    @doc("備考メモ。未設定の場合はnull")
    notes: string | null;

    @doc("レコード作成日時")
    createdAt: utcDateTime;

    @doc("レコード最終更新日時")
    updatedAt: utcDateTime;
  }

  @doc("在庫新規登録リクエスト - 文字列は、空文字と、空白だけの文字列(全角の空白を含む)を指定できない")
  model InventoryCreateRequest {
    @doc("在庫を追加するサロン ID")
    salonId: SalonId;

    @doc("在庫の対象となる商品 ID。salonId のサロンの商品を指定する")
    productId: ProductId;

    @doc("ロット番号。商品の requiresLotTracking が true なら必須、false なら null。同じサロン・商品の在庫の間で重ならない。書かれたとおりに比べ、大文字と小文字、前後の空白が違えば別のロット番号になる。ほかの商品の在庫と同じロット番号は指定できる")
    @maxLength(100)
    lotNumber: string | null;

    @doc("使用期限。期限のない場合はnull。期限の切れた在庫も記録できるように、過ぎた日付も指定できる")
    expiryDate: plainDate | null;

    @doc("サロン内の保管場所。未設定の場合はnull")
    @maxLength(100)
    location: string | null;

    @doc("保管場所内の棚番号。未設定の場合はnull")
    @maxLength(50)
    shelf: string | null;

    @doc("備考メモ。未設定の場合はnull")
    notes: string | null;
  }

  @doc("在庫部分更新リクエスト - 文字列は、空文字と、空白だけの文字列(全角の空白を含む)を指定できない")
  model InventoryUpdateRequest {
    @doc("ロット番号。規則は新規登録と同じで、商品の requiresLotTracking が true なら null にできず、false なら null だけを指定できる。その在庫がいま持つロット番号も指定できる")
    @maxLength(100)
    lotNumber?: string | null;

    @doc("使用期限。nullでクリア。過ぎた日付も指定できる")
    expiryDate?: plainDate | null;

    @doc("サロン内の保管場所。nullでクリア")
    @maxLength(100)
    location?: string | null;

    @doc("保管場所内の棚番号。nullでクリア")
    @maxLength(50)
    shelf?: string | null;

    @doc("備考メモ。nullでクリア")
    notes?: string | null;
  }

  @doc("在庫一覧・検索リクエスト - 絞り込み条件とページネーションを指定する。並びは list に書く")
  model InventorySearchRequest {
    @query
    @doc("1ページあたりの取得件数上限")
    @minValue(1)
    @maxValue(100)
    limit?: int32 = 20;

    @query
    @doc("取得開始位置を示すカーソル")
    cursor?: string;

    @query
    @doc("在庫を管理するサロンの ID による絞り込み(完全一致)。管理者が存在しないサロンを指定した場合は、空の一覧を返す")
    salonId?: SalonId;

    @query
    @doc("商品の ID による絞り込み(完全一致)")
    productId?: ProductId;

    @query
    @doc("ロット番号による絞り込み(完全一致。大文字と小文字を区別する)。空白だけの文字列は指定できない")
    @minLength(1)
    @maxLength(100)
    lotNumber?: string;
  }

  @doc("在庫僅少一覧リクエスト - 対象のサロン、閾値とページネーションを指定する。対象と並びは listLowStock に書く")
  model InventoryLowStockSearchRequest {
    @query
    @doc("1ページあたりの取得件数上限")
    @minValue(1)
    @maxValue(100)
    limit?: int32 = 20;

    @query
    @doc("取得開始位置を示すカーソル")
    cursor?: string;

    @query
    @doc("対象のサロン ID")
    salonId: SalonId;

    @query
    @doc("在庫僅少とみなす在庫数の閾値。指定すると、どの商品も、商品ごとの最低在庫数(minimumStock)の代わりに、この値と比べる")
    @minValue(0)
    @maxValue(99999999.99)
    threshold?: float64;
  }

  @doc("期限間近一覧リクエスト - 対象のサロン、日数とページネーションを指定する。対象と並びは listExpiring に書く")
  model InventoryExpiringSearchRequest {
    @query
    @doc("1ページあたりの取得件数上限")
    @minValue(1)
    @maxValue(100)
    limit?: int32 = 20;

    @query
    @doc("取得開始位置を示すカーソル")
    cursor?: string;

    @query
    @doc("対象のサロン ID")
    salonId: SalonId;

    @query
    @doc("サロンのタイムゾーンでの今日から何日後までに使用期限を迎える在庫を対象とするか。0は、今日までに期限の来る在庫。既定の30日は、在庫アラートの期限間近(expiring)と同じ日数")
    @minValue(0)
    @maxValue(365)
    days?: int32 = 30;
  }

  @doc("在庫移動レスポンス - 在庫数を増減させた1回の操作を表す。記録したあとは変わらず、対象在庫を削除しても残る")
  model InventoryTransactionResponse {
    @doc("在庫移動 ID")
    id: InventoryTransactionId;

    @doc("処理を行ったサロン ID")
    salonId: SalonId;

    @doc("対象の商品 ID")
    productId: ProductId;

    @doc("対象在庫 ID。対象の在庫が削除された場合はnull")
    inventoryId: InventoryId | null;

    @doc("在庫操作区分")
    transactionType: InventoryTransactionType;

    @doc("操作した数量。在庫数の増減量で、入庫は正、出庫は負の値")
    quantity: float64;

    @doc("操作前の在庫数量")
    balanceBefore: float64;

    @doc("操作後の在庫数量")
    balanceAfter: float64;

    @doc("単価(円)。未設定の場合はnull")
    unitCost: int32 | null;

    @doc("金額(円)。unitCost と quantity の絶対値の積を四捨五入した値。単価が未設定の場合はnull")
    totalCost: int32 | null;

    @doc("関連する記録の種別 (例: purchase_order、treatment_record)。関連する記録がない場合はnull")
    referenceType: string | null;

    @doc("関連する外部参照 ID。referenceType の記録の ID。関連する記録がない場合はnull")
    @format("uuid")
    referenceId: string | null;

    @doc("操作時点の対象在庫のロット番号。ロット管理をしない場合はnull")
    lotNumber: string | null;

    @doc("操作時点の対象在庫の使用期限。期限のない場合はnull")
    expiryDate: plainDate | null;

    @doc("操作理由。未設定の場合はnull")
    reason: string | null;

    @doc("操作したアカウントのスタッフ ID。スタッフのアカウントによる操作でない場合(管理者の操作など)はnull")
    performedBy: StaffId | null;

    @doc("操作日時")
    createdAt: utcDateTime;
  }

  @doc("在庫移動一覧・検索リクエスト - 絞り込み条件とページネーションを指定する。並びは listMovements に書く")
  model InventoryTransactionSearchRequest {
    @query
    @doc("1ページあたりの取得件数上限")
    @minValue(1)
    @maxValue(100)
    limit?: int32 = 20;

    @query
    @doc("取得開始位置を示すカーソル")
    cursor?: string;

    @query
    @doc("在庫操作区分による絞り込み(完全一致)")
    transactionType?: InventoryTransactionType;

    @query
    @doc("検索対象期間の開始日時。操作日時(createdAt)がこの日時以降の在庫移動に一致する。UTC の日付で 1900-01-01 から 2999-12-31 まで")
    startDate?: utcDateTime;

    @query
    @doc("検索対象期間の終了日時。操作日時(createdAt)がこの日時以前の在庫移動に一致する。startDate より前の日時は指定できない。UTC の日付で 1900-01-01 から 2999-12-31 まで")
    endDate?: utcDateTime;
  }

  @doc("""
    在庫移動記録リクエスト - 1件の在庫移動を記録し、対象在庫の在庫数を増減する。
    salonId・productId・lotNumber・expiryDate は対象在庫から、
    balanceBefore・balanceAfter・totalCost はサーバーが計算して、performedBy は操作したアカウントから設定する。
    文字列は、空文字と、空白だけの文字列(全角の空白を含む)を指定できない
    """)
  model InventoryMovementRequest {
    @doc("対象在庫 ID")
    inventoryId: InventoryId;

    @doc("在庫操作区分")
    transactionType: InventoryTransactionType;

    @doc("""
      操作数量。在庫数の増減量で、入庫は正、出庫は負の値で指定する。0は指定できない。小数第2位まで。
      purchase は正、sale・use・disposal は負でなければならない。adjustment・return・transfer はどちらの符号でもよい。
      サロンの間の移動(transfer)は、移動元のサロンの在庫の負の transfer と、移動先のサロンの在庫の正の transfer の2件を、別々のリクエストで記録する
      """)
    @minValue(-99999999.99)
    @maxValue(99999999.99)
    quantity: float64;

    @doc("単価(円)。未設定の場合はnull。totalCost(unitCost と quantity の絶対値の積を四捨五入した値)が 2147483647 以下になる値。超える場合の400は、その quantity で指定できる最大の単価を message で示す")
    @minValue(0)
    unitCost: int32 | null;

    @doc("関連する記録の種別 (例: purchase_order、treatment_record)。referenceId と両方を指定するか、両方を null にする。関連する記録はサロンが書く値で、サーバーは指した記録があるかを確かめない")
    @maxLength(50)
    referenceType: string | null;

    @doc("関連する外部参照 ID。referenceType の記録の ID。referenceType と両方を指定するか、両方を null にする")
    @format("uuid")
    referenceId: string | null;

    @doc("操作理由。adjustment と disposal では必須(null は400)。どちらも、物が動いたのを見ずに在庫数を変えるか、在庫を帳簿から外すので、次に数える人が理由を知る必要がある。ほかの区分で未設定の場合はnull")
    reason: string | null;
  }

  @doc("棚卸で数えた1件の在庫の数量")
  model InventoryStockCountItem {
    @doc("棚卸した在庫 ID")
    inventoryId: InventoryId;

    @doc("実際に数えた在庫数量。小数第2位まで")
    @minValue(0)
    @maxValue(99999999.99)
    countedQuantity: float64;
  }

  @doc("棚卸リクエスト - 数えた在庫数量を登録する。文字列は、空文字と、空白だけの文字列(全角の空白を含む)を指定できない")
  model InventoryStockCountRequest {
    @doc("棚卸を行うサロン ID")
    salonId: SalonId;

    @doc("棚卸した在庫の一覧。salonId のサロンの在庫を、同じ在庫を重複せずに指定する。サロンのすべての在庫を指定する必要はない")
    @minItems(1)
    @maxItems(500)
    items: InventoryStockCountItem[];

    @doc("棚卸の補足。差異を調整する在庫移動の reason に記録する。補足がない場合はnullで、調整の在庫移動には理由が必要なため、在庫移動の reason には「棚卸しの差異」を記録する")
    reason: string | null;
  }

  @doc("棚卸で見つかった1件の在庫の差異")
  model InventoryStockCountDiscrepancy {
    @doc("差異のあった在庫 ID")
    inventoryId: InventoryId;

    @doc("棚卸前の在庫数量(currentStock)")
    expected: float64;

    @doc("実際に数えた在庫数量")
    counted: float64;

    @doc("差異(counted - expected)")
    difference: float64;
  }

  @doc("棚卸の結果 - 記録した調整の在庫移動と、差異の一覧を返す。どちらも、リクエストの items の順に並ぶ")
  model InventoryStockCountResponse {
    @doc("差異を調整するために記録した在庫移動(transactionType が adjustment)の一覧。差異がない場合は空配列")
    adjustments: InventoryTransactionResponse[];

    @doc("差異のあった在庫の一覧。差異がない場合は空配列")
    discrepancies: InventoryStockCountDiscrepancy[];
  }

  @doc("在庫評価額レポートリクエスト - 対象のサロンとカテゴリを指定する")
  model InventoryValueReportRequest {
    @query
    @doc("対象のサロン ID")
    salonId: SalonId;

    @query
    @doc("商品カテゴリによる絞り込み(完全一致。大文字と小文字、前後の空白も区別する)。空白だけの文字列は指定できない")
    @minLength(1)
    @maxLength(100)
    category?: string;
  }

  @doc("在庫評価額レポートのカテゴリ別の集計")
  model InventoryValueReportCategory {
    @doc("商品カテゴリ。カテゴリ未設定の商品の集計の場合はnull")
    category: string | null;

    @doc("カテゴリの在庫評価額(円)。在庫数量と仕入価格の積を、在庫ごとには丸めずに合計し、その合計を四捨五入した値")
    value: float64;

    @doc("カテゴリの在庫品目数。在庫数量が0より多い在庫のある商品の数で、ロットが分かれていても1品目と数える")
    itemCount: int32;
  }

  @doc("""
    在庫評価額レポート - 在庫数量に商品の仕入価格(purchasePrice)を掛けた評価額を集計する。
    仕入価格が未設定の商品は、評価額0として数え、品目数には数える
    """)
  model InventoryValueReportResponse {
    @doc("在庫評価額の合計(円)。categories の value の合計")
    totalValue: float64;

    @doc("集計した在庫品目数。categories の itemCount の合計")
    totalItems: int32;

    @doc("カテゴリ別の集計。在庫のある商品のないカテゴリは含めない。一致するものがなければ空配列で、合計は0。並びは getValueReport に書く")
    categories: InventoryValueReportCategory[];
  }

  @doc("""
    発注の明細 - 発注のレスポンスの items の要素。何を、いくつ、いくらで頼んだかを表す。
    商品コード、商品名、単位は、発注を作成した時点の、在庫の行の商品の値の写しで、あとで商品を変えても変わらない
    """)
  model PurchaseOrderItem {
    @doc("発注した在庫の行の ID。在庫の行を削除したあとは null で、明細は残る")
    inventoryId: InventoryId | null;

    @doc("商品コード。発注を作成した時点の値")
    productCode: string;

    @doc("商品名。発注を作成した時点の値")
    productName: string;

    @doc("発注数量")
    quantity: float64;

    @doc("数量の単位。発注を作成した時点の値")
    unit: string;

    @doc("単価(円)")
    unitPrice: int32;

    @doc("明細の金額(円)。quantity と unitPrice の積を、円未満で四捨五入した値(0.5 は切り上げ)")
    totalPrice: int32;

    @doc("メモ。ない場合はnull")
    notes: string | null;
  }

  @doc("""
    発注の明細の作成リクエスト - 商品コード、商品名、単位は在庫の行の商品から、明細の金額は発注数量と単価から、サーバーが決める
    """)
  model PurchaseOrderItemCreateRequest {
    @doc("発注する在庫の行の ID。発注の salonId のサロンの在庫の行を指定する。1つの発注で、同じ在庫の行は1回だけ指定できる")
    inventoryId: InventoryId;

    @doc("発注数量。小数第2位まで")
    @minValueExclusive(0)
    @maxValue(99999999.99)
    quantity: float64;

    @doc("単価(円)。明細の金額(quantity との積を、円未満で四捨五入した額)が 2,147,483,647 円以下になる値を指定する")
    @minValue(0)
    unitPrice: int32;

    @doc("メモ。ない場合はnull。空白だけの文字列は指定できない")
    notes: string | null;
  }

  @doc("""
    発注レスポンス - サロンが仕入先に出す発注1件と、その明細を表す。金額はすべて円で、明細の金額、小計、合計金額は、サーバーが計算する
    """)
  model PurchaseOrderResponse {
    @doc("発注 ID")
    id: OrderId;

    @doc("発注するサロン ID")
    salonId: SalonId;

    @doc("発注番号。PO- と、4文字、-、4文字の形式(例: PO-7K3M-Q9TX)で、作成時にサーバーが決める。文字は、数字と、I・L・O・U を除く英大文字。すべてのサロンの発注の間で一意で、番号からは、発注の数も順序もわからない")
    orderNumber: string;

    @doc("仕入先の名前")
    supplier: string;

    @doc("発注のステータス。作成した発注は draft")
    status: OrderStatusType;

    @doc("明細の一覧。発注を作成したリクエストの順")
    items: PurchaseOrderItem[];

    @doc("小計(円)。明細の totalPrice の合計")
    subtotal: int32;

    @doc("税額(円)。作成のリクエストの値")
    taxAmount: int32;

    @doc("送料(円)。送料がない場合はnull")
    shippingCost: int32 | null;

    @doc("合計金額(円)。subtotal、taxAmount、shippingCost(null は 0)の合計")
    totalAmount: int32;

    @doc("発注日時。発注を作成した日時")
    orderDate: utcDateTime;

    @doc("納品予定日時。未定の場合はnull")
    expectedDelivery: utcDateTime | null;

    @doc("納品日時。入荷を記録した日時で、ステータスが delivered の発注だけが持つ。入荷するまではnull")
    actualDelivery: utcDateTime | null;

    @doc("納品のメモ。ない場合はnull")
    deliveryNotes: string | null;

    @doc("支払条件。ない場合はnull")
    paymentTerms: string | null;

    @doc("メモ。ない場合はnull")
    notes: string | null;

    @doc("発注を承認したスタッフ ID。管理者はサロンのスタッフではないので、管理者が承認した場合は null。承認していない場合も null")
    approvedBy: StaffId | null;

    @doc("承認した日時。承認していない場合はnull。承認したあとに取り消した発注では、そのまま残る")
    approvedAt: utcDateTime | null;

    @doc("取り消した日時。ステータスが cancelled の発注だけが持つ。取り消していない場合はnull")
    cancelledAt: utcDateTime | null;

    @doc("取り消した理由。取り消していない場合はnull")
    cancellationReason: string | null;

    @doc("発注を作成したスタッフ ID。管理者はサロンのスタッフではないので、管理者が作成した場合は null")
    createdBy: StaffId | null;

    @doc("レコード作成日時")
    createdAt: utcDateTime;

    @doc("レコード最終更新日時")
    updatedAt: utcDateTime;
  }

  @doc("""
    発注作成リクエスト - 作成した発注のステータスは draft になる。
    発注番号、発注日時、明細の商品の値と金額、小計、合計金額は、サーバーが決める
    """)
  model PurchaseOrderCreateRequest {
    @doc("発注するサロン ID")
    salonId: SalonId;

    @doc("仕入先の名前。空白だけの文字列は指定できない")
    @minLength(1)
    @maxLength(255)
    supplier: string;

    @doc("明細の一覧。レスポンスの items は、この順に並ぶ。合計金額(明細の金額の合計に、taxAmount と shippingCost を加えた額)が 2,147,483,647 円以下になるように指定する")
    @minItems(1)
    @maxItems(100)
    items: PurchaseOrderItemCreateRequest[];

    @doc("税額(円)。税率はサロンや商品で違うので、サーバーは計算せず、この値をそのまま使う")
    @minValue(0)
    taxAmount: int32;

    @doc("送料(円)。送料がない場合はnull")
    @minValue(0)
    shippingCost: int32 | null;

    @doc("納品予定日時。未定の場合はnull")
    expectedDelivery: utcDateTime | null;

    @doc("支払条件。ない場合はnull。空白だけの文字列は指定できない")
    paymentTerms: string | null;

    @doc("メモ。ない場合はnull。空白だけの文字列は指定できない")
    notes: string | null;
  }

  @doc("""
    発注部分更新リクエスト - 書き換えられるのは、ステータス、納品予定日時、納品のメモ、メモだけ。
    納品日時は入荷が記録する。明細、仕入先、金額、支払条件は変更できず、誤った発注は、取り消して作り直す
    """)
  model PurchaseOrderUpdateRequest {
    @doc("""
      更新後のステータス。指定できるのは、今と同じステータスと、draft の発注への pending、approved の発注への ordered、ordered の発注への shipped だけ。
      approved・cancelled・delivered には、それぞれ approve・cancel・receive で変える
      """)
    status?: OrderStatusType;

    @doc("納品予定日時。nullでクリア")
    expectedDelivery?: utcDateTime | null;

    @doc("納品のメモ。nullでクリア。空白だけの文字列は指定できない")
    deliveryNotes?: string | null;

    @doc("メモ。nullでクリア。空白だけの文字列は指定できない")
    notes?: string | null;
  }

  @doc("発注一覧・検索リクエスト - 絞り込み条件とページネーションを指定する。並びは list に書く")
  model PurchaseOrderSearchRequest {
    @query
    @doc("1ページあたりの取得件数上限")
    @minValue(1)
    @maxValue(100)
    limit?: int32 = 20;

    @query
    @doc("取得開始位置を示すカーソル")
    cursor?: string;

    @query
    @doc("発注するサロンの ID による絞り込み(完全一致)。管理者が存在しないサロンを指定した場合は、400ではなく空の一覧を返す")
    salonId?: SalonId;

    @query
    @doc("ステータスによる絞り込み(完全一致)")
    status?: OrderStatusType;

    @query
    @doc("仕入先の名前による絞り込み(完全一致。空白だけは指定できない)")
    @minLength(1)
    @maxLength(255)
    supplier?: string;

    @query
    @doc("発注日時(orderDate)の範囲の始まり。この日時以降(この日時を含む)の発注に一致する。発注日時は、レスポンスと同じミリ秒までの値で比べるので、レスポンスの orderDate を指定すると、その発注も一致する")
    startDate?: utcDateTime;

    @query
    @doc("発注日時(orderDate)の範囲の終わり。この日時以前(この日時を含む)の発注に一致する。比べ方は startDate と同じ。startDate より前の日時は指定できない")
    endDate?: utcDateTime;
  }

  @doc("発注取り消しリクエスト")
  model PurchaseOrderCancelRequest {
    @doc("取り消す理由。空白だけの文字列は指定できない")
    @minLength(1)
    cancellationReason: string;
  }

  @doc("入荷した明細1件 - 発注の明細のうち、届いたものと、その数量")
  model PurchaseOrderReceivedItem {
    @doc("届いた商品を入れる在庫の行の ID。発注の明細の inventoryId のどれかを指定する。1回の入荷で、同じ在庫の行は1回だけ指定できる")
    inventoryId: InventoryId;

    @doc("届いた数量。その明細の発注数量(quantity)以下で、小数第2位まで。発注数量より多く届いた分は、在庫の移動(purchase)で記録する")
    @minValueExclusive(0)
    @maxValue(99999999.99)
    quantity: float64;
  }

  @doc("""
    発注入荷リクエスト - 届いた明細だけを書く。書かなかった明細は入荷せず、入荷のあとに届くこともないものとして、発注を閉じる
    """)
  model PurchaseOrderReceiveRequest {
    @doc("届いた明細の一覧")
    @minItems(1)
    @maxItems(100)
    items: PurchaseOrderReceivedItem[];

    @doc("納品のメモ。指定すると、発注の納品のメモを置き換える。null の場合は、発注の納品のメモを変えない。空白だけの文字列は指定できない")
    deliveryNotes: string | null;
  }

  @doc("発注提案一覧リクエスト - 対象のサロンとページネーションを指定する。並びは listReorderSuggestions に書く")
  model ReorderSuggestionSearchRequest {
    @query
    @doc("1ページあたりの取得件数上限")
    @minValue(1)
    @maxValue(100)
    limit?: int32 = 20;

    @query
    @doc("取得開始位置を示すカーソル")
    cursor?: string;

    @query
    @doc("対象のサロン ID")
    salonId: SalonId;
  }

  @doc("""
    発注提案 - サロンが次に頼むとよい商品1件と、その数量を表す。読むたびに、商品、在庫の行、発注から求める。
    在庫数と発注中の数量の和が発注点以下の商品について、最大在庫数(ない場合は発注点)に届くまでの数量を推奨する
    """)
  model ReorderSuggestionResponse {
    @doc("商品 ID")
    productId: ProductId;

    @doc("商品コード")
    productCode: string;

    @doc("商品名")
    productName: string;

    @doc("単位")
    unit: string;

    @doc("商品の仕入先の名前。ない場合はnull")
    supplier: string | null;

    @doc("在庫数。サロンにある、その商品のすべての在庫の行の currentStock の和")
    currentStock: float64;

    @doc("発注中の数量。サロンの、ステータスが draft・pending・approved・ordered・shipped の発注の、その商品の在庫の行の明細の quantity の和。頼むつもりの数量を二重に頼まないように、下書きと承認待ちの発注も数える。在庫の行を削除した明細は、どの商品にも数えない")
    onOrderQuantity: float64;

    @doc("使った発注点。商品の reorderPoint、ない場合は minimumStock")
    reorderPoint: float64;

    @doc("商品の最大在庫数。ない場合はnull")
    maximumStock: float64 | null;

    @doc("推奨する発注数量。maximumStock(ない場合は発注点)から、currentStock と onOrderQuantity の和を引いた値。0より大きい")
    suggestedQuantity: float64;

    @doc("サロンの、取り消していない発注のうち、その商品の在庫の行の明細を含むものの、最新の発注日時(orderDate)。ない場合はnull")
    lastOrderDate: utcDateTime | null;
  }

  @doc("""
    在庫アラートの確認レスポンス - アラートを1回確認した記録1件を表す。作成後は変更されず、同じアラートを確認し直すと新しい記録ができる。
    商品のアラートの記録は在庫 ID と使用期限が null で閾値があり、在庫の行のアラートの記録は在庫 ID と使用期限があり閾値が null
    """)
  model InventoryAlertAcknowledgementResponse {
    @doc("確認の記録 ID")
    id: InventoryAlertAcknowledgementId;

    @doc("サロン ID")
    salonId: SalonId;

    @doc("商品 ID")
    productId: ProductId;

    @doc("在庫の行のアラートの在庫 ID。商品のアラートでは null")
    inventoryId: InventoryId | null;

    @doc("アラート種別")
    alert: InventoryAlertType;

    @doc("確認したときの重要度")
    severity: InventoryAlertSeverityType;

    @doc("確認したときの閾値。商品のアラートでは minimumStock か maximumStock、在庫の行のアラートでは null")
    threshold: float64 | null;

    @doc("確認したときの在庫の行の使用期限。商品のアラートでは null")
    expiryDate: plainDate | null;

    @doc("確認時のメモ。メモがない場合はnull")
    notes: string | null;

    @doc("確認したスタッフ ID。管理者はサロンのスタッフではないので、管理者が確認した場合は null")
    acknowledgedBy: StaffId | null;

    @doc("確認日時")
    acknowledgedAt: utcDateTime;
  }

  @doc("""
    在庫アラート - 今出ているアラート1件を表す。読むたびに、商品、在庫の行、在庫の移動から求める。ID はなく、アラート種別と、何についてか(商品のアラートでは商品、在庫の行のアラートでは在庫の行)で決まる。
    商品のアラート(low_stock・overstock)は、サロンに在庫の行がある取り扱い中の商品ごとに、どちらか1件まで出る(最低在庫数は最大在庫数以下なので、両方は出ない)。在庫の行のアラート(expiring・expired)は、在庫の行ごとに、どちらか1件まで出る。在庫があれば使うか捨てるので、取り扱いをやめた商品の行にも出る
    """)
  model InventoryAlertResponse {
    @doc("アラート種別")
    alert: InventoryAlertType;

    @doc("重要度")
    severity: InventoryAlertSeverityType;

    @doc("サロン ID")
    salonId: SalonId;

    @doc("商品 ID。在庫の行のアラートでは、その行の商品")
    productId: ProductId;

    @doc("商品コード")
    productCode: string;

    @doc("商品名")
    productName: string;

    @doc("単位")
    unit: string;

    @doc("在庫の行のアラートの在庫 ID。商品のアラートでは null")
    inventoryId: InventoryId | null;

    @doc("在庫の行のロット番号。商品のアラートと、ロット番号のない行では null")
    lotNumber: string | null;

    @doc("在庫の行の使用期限。商品のアラートでは null")
    expiryDate: plainDate | null;

    @doc("商品のアラートでは、サロンにあるその商品の在庫の currentStock の和。在庫の行のアラートでは、その行の currentStock")
    currentStock: float64;

    @doc("判定に使った閾値。low_stock では minimumStock、overstock では maximumStock。在庫の行のアラートでは null")
    threshold: float64 | null;

    @doc("今も有効な確認の記録。有効かどうかは、そのアラートの最新の確認で決まる。未確認の場合は null")
    acknowledgement: InventoryAlertAcknowledgementResponse | null;
  }

  @doc("在庫アラート一覧リクエスト - 絞り込み条件とページネーションを指定する。並びは list に書く")
  model InventoryAlertSearchRequest {
    @query
    @doc("1ページあたりの取得件数上限")
    @minValue(1)
    @maxValue(100)
    limit?: int32 = 20;

    @query
    @doc("取得開始位置を示すカーソル")
    cursor?: string;

    @query
    @doc("対象のサロン ID")
    salonId: SalonId;

    @query
    @doc("アラート種別による絞り込み(完全一致)")
    alert?: InventoryAlertType;

    @query
    @doc("重要度による絞り込み(完全一致)")
    severity?: InventoryAlertSeverityType;

    @query
    @doc("確認済みかどうかによる絞り込み。trueの場合は有効な確認があるアラートに、falseの場合は有効な確認がないアラートに一致する")
    acknowledged?: boolean;
  }

  @doc("在庫アラート確認リクエスト - 確認したのは操作者として記録する")
  model InventoryAlertAcknowledgeRequest {
    @doc("確認するアラートの種別")
    alert: InventoryAlertType;

    @doc("アラートの商品 ID。在庫の行のアラートでは、その行の商品")
    productId: ProductId;

    @doc("在庫の行のアラート(expiring・expired)では、productId の商品の在庫 ID。商品のアラート(low_stock・overstock)では null")
    inventoryId: InventoryId | null;

    @doc("確認時のメモ。メモがない場合はnull。空白だけの文字列は指定できない")
    notes: string | null;
  }

  @doc("在庫アラートの件数の集計 - サロンの今出ているアラートを数える")
  model InventoryAlertSummaryResponse {
    @doc("今出ているアラートの総数")
    totalAlerts: int32;

    @doc("重要度 critical のアラート数")
    criticalAlerts: int32;

    @doc("重要度 warning のアラート数")
    warningAlerts: int32;

    @doc("重要度 info のアラート数")
    infoAlerts: int32;

    @doc("未確認(有効な確認がない)のアラート数")
    unacknowledged: int32;
  }
}
