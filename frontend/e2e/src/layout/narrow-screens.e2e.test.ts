import {
  CUSTOMER,
  KENJI,
  OPERATOR,
  OWNER,
  TOKYO,
} from '@beauty-salon-frontend/testing/seed'
import type { Locator, Page } from '@playwright/test'
import {
  ADMIN,
  type Application,
  DASHBOARD,
  PORTAL,
} from '../support/applications'
import { HIROSHI, salonId, serviceId, staffId } from '../support/bookings'
import { edgesOf, expectSoundLayout } from '../support/checks'
import { PDF, shareThroughApi } from '../support/files'
import { expect, type TestApi, test } from '../support/fixtures'
import { sellACutToday } from '../support/sales'
import { part } from '../support/screen'
import { enterCredentials, heading, PORTAL_START } from '../support/sign-in'

/*
 * The screens on the narrowest screen they are made for, 320 CSS pixels
 * wide: no page is wider than the window, and nothing sticks out of what
 * it is in (WCAG 2.2, 1.4.10 Reflow). The browser of a phone shows a page
 * that is wider than its window shrunk, and what is fixed to the window,
 * the overlay of a dialog as well, then no longer covers what is seen.
 *
 * Every screen is opened at its address and measured as the browser laid
 * it out. A screen that fails is named in the report, and the ones after
 * it are measured all the same.
 *
 * A button gives way before it sticks out: its label goes on in a second
 * line. So a row of buttons that has no room does not make a page wider,
 * and what the shared parts do with their buttons on a narrow screen is
 * asserted by where the buttons stand. A word that somebody typed, longer
 * than the line, breaks where the line ends, wherever it is shown.
 */

/** A name of one word longer than any line of a phone, as somebody may type it or paste it */
const UNBROKEN = `Salon${'a'.repeat(90)}`

/** The address of a screen below where its application or its salon is, and its heading */
type Screen = [path: string, heading: string]

/** A file of the salon that is shared, and its heading */
const SHARED = '同意書_320.pdf'

/** The ID of the one row of the seed data that a statement finds. */
const idOf = async (
  api: TestApi,
  statement: string,
  value: string,
): Promise<string> => api.idOf(statement, [value])

/**
 * Opens each screen and measures it once it has read what it shows. The
 * test knows the heading of a screen and nothing of its content, so it
 * waits until the page asks the API for nothing more: the one place where
 * a browser test waits for the network and not for what is shown.
 */
const measureScreens = async (
  page: Page,
  application: Application,
  base: string,
  screens: Screen[],
): Promise<void> => {
  for (const [path, name] of screens) {
    await page.goto(`${application.origin}${base}${path}`)
    await expect(heading(page, name)).toBeVisible()
    await page.waitForLoadState('networkidle')
    await expectSoundLayout(page, `${application.name} ${path}: ${name}`)
  }
}

/** In how many lines the browser drew the text of an element */
const linesOf = (element: Locator): Promise<number> =>
  element.evaluate((shown) => {
    const text = document.createRange()
    text.selectNodeContents(shown)

    return text.getClientRects().length
  })

/**
 * Signs the owner in to the admin application, at the bookings of their
 * salon, and answers where the screens of that salon are.
 */
const openTheSalon = async (page: Page, api: TestApi): Promise<string> => {
  const salon = `/salons/${await salonId(api)}`
  await page.goto(`${ADMIN.origin}${salon}/bookings`)
  await enterCredentials(page, OWNER, api.seedPassword)
  await expect(heading(page, '予約台帳')).toBeVisible()

  return salon
}

test.describe('the screens, on a screen 320 pixels wide', () => {
  test.use({ viewport: { width: 320, height: 568 } })

  test('should keep every screen of the portal as wide as the window', async ({
    page,
    request,
    api,
  }) => {
    // Arrange
    const [salon, service] = await Promise.all([salonId(api), serviceId(api)])
    const [booking, upcoming, visit, review, shared] = await Promise.all([
      idOf(
        api,
        'select id::text from bookings where "bookingNumber" = $1',
        'BK-SEED-0001',
      ),
      idOf(
        api,
        `select bookings.id::text from bookings join customers on customers.id = bookings."customerId"
         where customers.email = $1 and bookings.status in ('pending', 'confirmed')
         order by bookings."startTime" limit 1`,
        CUSTOMER,
      ),
      idOf(
        api,
        `select bookings.id::text from bookings join customers on customers.id = bookings."customerId"
         where customers.email = $1 and bookings.status = 'completed'
         order by bookings."startTime" desc limit 1`,
        CUSTOMER,
      ),
      idOf(
        api,
        `select reviews.id::text from reviews join customers on customers.id = reviews."customerId"
         where customers.email = $1 order by reviews."createdAt" limit 1`,
        CUSTOMER,
      ),
      shareThroughApi(
        request,
        api,
        { name: SHARED, mimeType: 'application/pdf', buffer: PDF },
        null,
      ),
    ])

    // Act and assert: what everybody sees
    await measureScreens(page, PORTAL, '', [
      ['/', PORTAL_START],
      [`/salons/${salon}`, TOKYO],
      ['/register', 'アカウントの登録'],
      ['/forgot-password', 'パスワードの再設定'],
      // The screens a mailed link opens, without the token of a mail
      ['/verify-email', 'メールアドレスの確認'],
      ['/reset-password', 'このリンクは使えません'],
      ['/accept-staff-invitation', 'このリンクは使えません'],
      [shared.address.replace(PORTAL.origin, ''), SHARED],
      ['/no-such-page', 'ページが見つかりません'],
      // Last: the customer signs in there
      ['/sign-in', 'サインイン'],
    ])

    // Act and assert: what a customer sees
    await enterCredentials(page, CUSTOMER, api.seedPassword)
    await expect(heading(page, PORTAL_START)).toBeVisible()
    await measureScreens(page, PORTAL, '', [
      [`/salons/${salon}/services/${service}/booking`, '予約する'],
      ['/bookings', '予約の一覧'],
      [`/bookings/${booking}`, '予約の内容'],
      [`/bookings/${upcoming}/reschedule`, '日時の変更'],
      [`/bookings/${visit}/review`, 'レビューを書く'],
      ['/mypage', 'マイページ'],
      ['/mypage/profile', 'お客様の情報'],
      ['/mypage/preferences', '好みの設定'],
      ['/mypage/reviews', '自分のレビュー'],
      [`/mypage/reviews/${review}`, 'レビューを変更する'],
      ['/mypage/security', 'アカウントの安全'],
      ['/mypage/security/password', 'パスワードを変更する'],
      ['/mypage/security/two-factor', '2 要素認証を設定する'],
    ])
  })

  test('should keep the screens of the bookings and the sales in the admin application as wide as the window', async ({
    page,
    api,
  }) => {
    // Arrange
    await sellACutToday(api)
    const [booking, upcoming, visit, sale] = await Promise.all([
      idOf(
        api,
        'select id::text from bookings where "bookingNumber" = $1',
        'BK-SEED-0001',
      ),
      idOf(
        api,
        `select bookings.id::text from bookings join salons on salons.id = bookings."salonId"
         where salons.name = $1 and bookings.status in ('pending', 'confirmed')
         order by bookings."startTime" limit 1`,
        TOKYO,
      ),
      // A visit that was not billed yet
      idOf(
        api,
        `select bookings.id::text from bookings join salons on salons.id = bookings."salonId"
         where salons.name = $1 and bookings.status = 'completed'
           and not exists (select from sales where sales."bookingId" = bookings.id)
         order by bookings."startTime" desc limit 1`,
        TOKYO,
      ),
      idOf(
        api,
        'select id::text from sales where "saleNumber" = $1',
        'S-E2E-REPORT',
      ),
    ])
    const [line, payment] = await Promise.all([
      idOf(
        api,
        'select id::text from booking_services where "bookingId" = $1 limit 1',
        upcoming,
      ),
      idOf(
        api,
        'select id::text from payment_transactions where "saleId" = $1',
        sale,
      ),
    ])

    // Act and assert
    await measureScreens(page, ADMIN, await openTheSalon(page, api), [
      ['/bookings', '予約台帳'],
      ['/bookings/new', '予約を入れる'],
      [`/bookings/${booking}`, '予約の内容'],
      [`/bookings/${booking}/edit`, '要望とメモを変える'],
      [`/bookings/${upcoming}/reschedule`, '日時と担当を変える'],
      [`/bookings/${upcoming}/services/new`, '施術明細を追加する'],
      [`/bookings/${upcoming}/services/${line}`, '施術明細の内容'],
      [`/bookings/${visit}/checkout`, '会計を入れる'],
      [`/bookings/${visit}/treatment/new`, '施術記録を書く'],
      ['/sales', '売上台帳'],
      [`/sales/${sale}`, '売上の内容'],
      [`/sales/${sale}/receipt`, 'レシート'],
      [`/sales/${sale}/edit`, '売上を直す'],
      [`/sales/${sale}/payments/new`, '支払いを記録する'],
      [`/sales/${sale}/payments/${payment}/refund`, '返金する'],
    ])
  })

  test('should keep the screens of the customers and their records in the admin application as wide as the window', async ({
    page,
    request,
    api,
  }) => {
    // Arrange
    const [customer, uncharted, treatment, review, shared] = await Promise.all([
      idOf(api, 'select id::text from customers where email = $1', CUSTOMER),
      // The seed data gives this customer no chart
      idOf(api, 'select id::text from customers where email = $1', KENJI.email),
      idOf(
        api,
        `select treatment_records.id::text from treatment_records
         join bookings on bookings.id = treatment_records."bookingId"
         join salons on salons.id = bookings."salonId"
         where salons.name = $1 order by treatment_records."createdAt" limit 1`,
        TOKYO,
      ),
      idOf(
        api,
        'select id::text from reviews where title = $1',
        'Excellent service!',
      ),
      shareThroughApi(
        request,
        api,
        { name: SHARED, mimeType: 'application/pdf', buffer: PDF },
        null,
      ),
    ])
    const allergy = await idOf(
      api,
      'select id::text from customer_allergies where "customerId" = $1 limit 1',
      customer,
    )
    const file = `/files/${shared.attachmentId}`

    // Act and assert
    await measureScreens(page, ADMIN, await openTheSalon(page, api), [
      ['/customers', '顧客台帳'],
      ['/customers/new', 'お客様を登録する'],
      ['/customers/import', 'CSV から登録する'],
      [`/customers/${customer}`, 'お客様の台帳'],
      [`/customers/${customer}/edit`, '台帳を直す'],
      [`/customers/${customer}/preferences`, '好み設定を直す'],
      [`/customers/${customer}/history`, '変更履歴'],
      [`/customers/${customer}/history/1`, '台帳の版'],
      [`/customers/${customer}/merge`, 'ほかのお客様とまとめる'],
      [`/customers/${customer}/points`, 'ポイント'],
      [`/customers/${customer}/points/new`, 'ポイントを記録する'],
      [`/customers/${customer}/chart`, 'カルテ'],
      [`/customers/${customer}/chart/edit`, 'カルテを直す'],
      [`/customers/${customer}/chart/allergies/new`, 'アレルギーを記録する'],
      [
        `/customers/${customer}/chart/allergies/${allergy}/edit`,
        'アレルギーの記録を直す',
      ],
      [`/customers/${uncharted}/chart/new`, 'カルテを作る'],
      ['/customers/charts', 'カルテを探す'],
      ['/treatments', '施術記録'],
      ['/treatments/statistics', '施術の統計'],
      [`/treatments/${treatment}`, '施術記録の内容'],
      [`/treatments/${treatment}/edit`, '施術記録を直す'],
      [`/treatments/${treatment}/photos/new`, '施術写真を足す'],
      ['/reviews', 'レビュー'],
      ['/reviews/reports', 'レビューへの通報'],
      [`/reviews/${review}`, 'Excellent service!'],
      [`/reviews/${review}/response`, 'レビューに返信する'],
      ['/files', 'ファイル'],
      [file, SHARED],
      [`${file}/share-links/new`, '共有リンクを発行する'],
      [`${file}/share-links/${shared.id}`, '共有リンク'],
    ])
  })

  test('should keep the screens of the staff, the menu and the settings in the admin application as wide as the window', async ({
    page,
    api,
  }) => {
    // Arrange
    const [staff, service, category, method] = await Promise.all([
      staffId(api, HIROSHI),
      serviceId(api),
      idOf(
        api,
        `select service_categories.id::text from service_categories
         join salons on salons.id = service_categories."salonId"
         where salons.name = $1 order by service_categories."displayOrder" limit 1`,
        TOKYO,
      ),
      idOf(
        api,
        `select payment_methods.id::text from payment_methods
         join salons on salons.id = payment_methods."salonId"
         where salons.name = $1 and payment_methods.method = 'cash'`,
        TOKYO,
      ),
    ])

    // Act and assert
    await measureScreens(page, ADMIN, await openTheSalon(page, api), [
      ['/staff', 'スタッフ'],
      ['/staff/new', 'スタッフを登録する'],
      [`/staff/${staff}`, 'スタッフの内容'],
      [`/staff/${staff}/edit`, 'スタッフ情報を直す'],
      [`/staff/${staff}/account`, 'ログインアカウント'],
      ['/shifts', 'シフト'],
      [`/shifts/${staff}`, '勤務スケジュール'],
      [`/shifts/${staff}/edit`, '勤務スケジュールを直す'],
      ['/menu', 'メニュー'],
      ['/menu/services/new', 'サービスを足す'],
      ['/menu/services/bulk', 'サービスをまとめて変える'],
      [`/menu/services/${service}`, 'サービスの内容'],
      [`/menu/services/${service}/edit`, 'サービスを直す'],
      ['/menu/categories/new', 'カテゴリーを足す'],
      [`/menu/categories/${category}/edit`, 'カテゴリーを直す'],
      ['/settings', 'サロンの設定'],
      ['/settings/edit', 'サロンの情報を直す'],
      ['/settings/hours', '営業時間を直す'],
      ['/settings/payment-methods', '支払い方法'],
      ['/settings/payment-methods/new', '支払い方法を足す'],
      [`/settings/payment-methods/${method}`, '支払い方法の内容'],
      [`/settings/payment-methods/${method}/edit`, '支払い方法を直す'],
    ])
    await measureScreens(page, ADMIN, '/account', [
      ['/profile', 'プロフィール'],
      ['/security', 'アカウントの安全'],
      ['/security/password', 'パスワードを変更する'],
      ['/security/two-factor', '2 要素認証を設定する'],
    ])
  })

  test('should keep the screens of the products, the stock and the orders in the admin application as wide as the window', async ({
    page,
    api,
  }) => {
    // Arrange
    const [product, stock, order, ordered] = await Promise.all([
      idOf(
        api,
        'select id::text from products where "productCode" = $1',
        'COLOR001',
      ),
      idOf(
        api,
        `select inventory.id::text from inventory
         join products on products.id = inventory."productId"
         where products."productCode" = $1`,
        'COLOR001',
      ),
      idOf(
        api,
        'select id::text from purchase_orders where "orderNumber" = $1',
        'PO-SEED-0001',
      ),
      // An order that was placed: its goods are received
      idOf(
        api,
        'select id::text from purchase_orders where "orderNumber" = $1',
        'PO-SEED-0002',
      ),
    ])

    // Act and assert
    await measureScreens(page, ADMIN, await openTheSalon(page, api), [
      ['/products', '商品台帳'],
      ['/products/new', '商品を足す'],
      [`/products/${product}`, '商品の内容'],
      [`/products/${product}/edit`, '商品を直す'],
      ['/inventory', '在庫'],
      ['/inventory/new', '在庫の行を足す'],
      ['/inventory/count', '棚卸し'],
      ['/inventory/value', '在庫評価額'],
      ['/inventory/alerts', '在庫のアラート'],
      [`/inventory/${stock}`, '在庫の行'],
      [`/inventory/${stock}/edit`, '在庫の行を直す'],
      [`/inventory/${stock}/movements`, '在庫の移動'],
      [`/inventory/${stock}/movements/new`, '在庫の移動を記録する'],
      ['/purchase-orders', '発注'],
      ['/purchase-orders/new', '発注を作る'],
      ['/purchase-orders/suggestions', '発注の提案'],
      [`/purchase-orders/${order}`, '発注'],
      [`/purchase-orders/${order}/edit`, '発注を直す'],
      [`/purchase-orders/${ordered}/receive`, '入荷を記録する'],
    ])
  })

  test('should stand the buttons of a form one below the other, each as wide as the form', async ({
    page,
    api,
  }) => {
    // Arrange
    await page.goto(`${PORTAL.origin}/mypage/profile`)

    // Act
    await enterCredentials(page, CUSTOMER, api.seedPassword)
    await expect(heading(page, 'お客様の情報')).toBeVisible()

    // Assert
    const [save, back] = await Promise.all([
      edgesOf(page.getByRole('button', { name: '変更を保存する' })),
      edgesOf(page.getByRole('link', { name: 'マイページへ戻る' })),
    ])
    expect(back.top).toBeGreaterThan(save.bottom)
    expect({ left: back.left, right: back.right }).toEqual({
      left: save.left,
      right: save.right,
    })
  })

  test('should keep the buttons under the heading of a card inside the card, each label on one line', async ({
    page,
    api,
  }) => {
    // Arrange
    const customer = await idOf(
      api,
      'select id::text from customers where email = $1',
      CUSTOMER,
    )
    const salon = await openTheSalon(page, api)

    // Act
    await page.goto(`${ADMIN.origin}${salon}/customers/${customer}`)
    await expect(heading(page, 'お客様の台帳')).toBeVisible()

    // Assert
    const ledger = part(page, '台帳', { exact: true })
    const card = await edgesOf(ledger)
    for (const name of ['予約を入れる', '台帳を直す']) {
      const button = ledger.getByRole('link', { name })
      const { left, right } = await edgesOf(button)
      expect(left, name).toBeGreaterThan(card.left)
      expect(right, name).toBeLessThan(card.right)
      expect(await linesOf(button), name).toBe(1)
    }
    // Side by side or one below the other, as the line has room: apart by the gap of a part
    const [first, second] = await Promise.all([
      edgesOf(ledger.getByRole('link', { name: '予約を入れる' })),
      edgesOf(ledger.getByRole('link', { name: '台帳を直す' })),
    ])
    expect(
      Math.max(second.left - first.right, second.top - first.bottom),
    ).toBeGreaterThanOrEqual(12)
  })

  test('should keep a lone button of a part as wide as its label', async ({
    page,
    api,
  }) => {
    // Arrange
    const salon = await openTheSalon(page, api)

    // Act
    await page.goto(`${ADMIN.origin}${salon}/settings`)
    await expect(heading(page, 'サロンの設定')).toBeVisible()

    // Assert: the button stands at the start of what holds it, and does not take its width
    const button = part(page, 'サロンの削除').getByRole('button', {
      name: 'サロンを削除する',
    })
    const [room, { left, right }] = await Promise.all([
      edgesOf(button.locator('..')),
      edgesOf(button),
    ])
    expect(left).toBe(room.left)
    expect(right).toBeLessThan(room.right)
  })

  test('should break a word longer than the line where the line ends, in a heading, a list, a record and a dialog', async ({
    page,
    api,
  }) => {
    // Arrange: the owner signed in first, while the salon has the name of the seed it is found by
    const salon = await salonId(api)
    const salonPath = await openTheSalon(page, api)
    await api.query('update salons set name = $2 where id = $1', [
      salon,
      UNBROKEN,
    ])

    // Act and assert: the salon in the portal, found and opened
    await measureScreens(page, PORTAL, '', [
      ['/', PORTAL_START],
      [`/salons/${salon}`, UNBROKEN],
    ])
    expect(await linesOf(heading(page, UNBROKEN))).toBeGreaterThan(1)

    // Act and assert: its settings, and the question before it is deleted
    await measureScreens(page, ADMIN, salonPath, [
      ['/settings', 'サロンの設定'],
    ])
    await page.getByRole('button', { name: 'サロンを削除する' }).click()
    await expect(
      page.getByRole('dialog', {
        name: `サロン「${UNBROKEN}」を削除しますか？`,
      }),
    ).toBeVisible()
    await expectSoundLayout(page, 'the question before the salon is deleted')
  })

  test('should keep the screens of the operator in the admin application as wide as the window', async ({
    page,
    api,
  }) => {
    // Arrange
    const user = await idOf(
      api,
      'select id::text from users where email = $1',
      CUSTOMER,
    )
    await page.goto(ADMIN.origin)
    await enterCredentials(page, OPERATOR, api.seedPassword)
    await expect(heading(page, 'サロンを選ぶ')).toBeVisible()

    // Act and assert
    await measureScreens(page, ADMIN, '', [
      ['/', 'サロンを選ぶ'],
      ['/operations', '運用'],
      ['/salons/new', 'サロンを登録する'],
      [`/users/${user}`, 'ログインアカウント'],
    ])
  })

  test('should keep every screen of the dashboard as wide as the window', async ({
    page,
    api,
  }) => {
    // Arrange
    await sellACutToday(api)
    const reports = `/salons/${await salonId(api)}/reports`
    await page.goto(`${DASHBOARD.origin}${reports}`)
    await enterCredentials(page, OWNER, api.seedPassword)
    await expect(heading(page, '売上レポート')).toBeVisible()

    // Act and assert
    await measureScreens(page, DASHBOARD, reports, [
      ['', '売上レポート'],
      ['/trends', '売上の推移'],
      ['/daily', '1 日の売上'],
      ['/staff', 'スタッフ別の売上'],
      ['/categories', '区分別の売上'],
    ])
  })
})
