import { text } from '../../languages/localized-text'

/** What the API says of the alerts of the stock. */
export const inventoryAlertMessages = {
  invalidInventoryAlertSearch: text({
    en: 'Invalid inventory alert search',
    ja: '在庫のアラートの検索の条件が正しくありません',
  }),
  invalidInventoryAlertAcknowledgement: text({
    en: 'Invalid inventory alert acknowledgement',
    ja: '在庫のアラートの確認の内容が正しくありません',
  }),
  invalidInventoryAlertSummaryRequest: text({
    en: 'Invalid inventory alert summary request',
    ja: '在庫のアラートの集計の条件が正しくありません',
  }),
  /** `alert` is the kind of the alert, as the request writes it. */
  nullForProductAlert: (alert: string) =>
    text({
      en: `Must be null for an alert of a product (${alert})`,
      ja: `商品のアラート（${alert}）では、null にしてください`,
    }),
  /** `alert` is the kind of the alert, as the request writes it. */
  stockRowForStockRowAlert: (alert: string) =>
    text({
      en: `Must name a stock row for an alert of a stock row (${alert})`,
      ja: `在庫の行のアラート（${alert}）では、在庫の行を指定してください`,
    }),
  aProductOrStockRowOfSalon: text({
    en: 'Must name a product or a stock row of the salon',
    ja: 'このサロンの商品か在庫の行を指定してください',
  }),
  timeZoneUnknown: text({
    en: 'The time zone of the salon is not one that is known, so which of its stock has expired or expires soon cannot be told; correct the time zone of the salon first',
    ja: 'サロンのタイムゾーンが、知られているものではないので、どの在庫の使用期限が過ぎたか、近いかがわかりません。先に、サロンのタイムゾーンを直してください',
  }),
  /** `key` is the key of the alert. */
  alreadyAcknowledged: (key: string) =>
    text({
      en: `Inventory alert ${key} is acknowledged already: an acknowledgement holds while what it was given for lasts`,
      ja: `在庫のアラート ${key} は、すでに確認されています。確認は、その理由が続く間、有効です`,
    }),
}
