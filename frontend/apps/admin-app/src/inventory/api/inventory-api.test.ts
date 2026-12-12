import {
  answering,
  asked,
  page,
  problem,
  UNREAD,
  UNWRITTEN,
} from '@beauty-salon-frontend/testing/answers'
import { afterEach, describe, expect, it, vi } from 'vitest'
import { salon } from '../../bookings/components/examples'
import { colour } from '../../products/components/examples'
import { colourLot, STOCK_OF_THE_SALON } from '../components/examples'
import type { StockView } from '../utils/stock-view'
import {
  addStockRow,
  changeStockRow,
  cursorAfterRows,
  everyStockRowKeyOf,
  mayKeepStock,
  readEveryStockRow,
  readStockPage,
  readStockRow,
  removeStockRow,
} from './inventory-api'

/*
 * What the API answers to the stock is met with the real API
 * (`inventory.integration.test.tsx`). Here are the answers a test cannot
 * bring about there.
 */

type Answer = () => Response | Promise<Response>

afterEach(() => {
  vi.unstubAllGlobals()
})

describe('mayKeepStock', () => {
  it.each<[string, boolean]>([
    ['owner', true],
    ['manager', true],
    ['admin', true],
    ['staff', false],
    ['customer', false],
  ])('should let %s keep the stock: %s', (role, keeps) => {
    expect(mayKeepStock(role)).toBe(keeps)
  })
})

describe('everyStockRowKeyOf', () => {
  it('should read every row below the stock of the salon, so that dropping the stock drops it', () => {
    expect(everyStockRowKeyOf(salon.id)).toEqual([
      'salons',
      salon.id,
      'inventory',
      'every',
    ])
  })
})

describe('readEveryStockRow', () => {
  it('should read the rows of the salon page by page, the largest pages, to the end', async () => {
    // Arrange
    const [first, ...rest] = STOCK_OF_THE_SALON
    const fetched = answering((request) =>
      new URL(request.url).searchParams.has('cursor')
        ? page(rest)
        : page(first === undefined ? [] : [first], first?.id ?? null),
    )

    // Act
    const read = await readEveryStockRow(salon.id)

    // Assert
    expect(read).toEqual({ type: 'found', items: STOCK_OF_THE_SALON })
    expect(asked(fetched)).toEqual([
      `GET /inventory?limit=100&salonId=${salon.id}`,
      `GET /inventory?cursor=${first?.id}&limit=100&salonId=${salon.id}`,
    ])
  })

  it.each<[string, Answer, string]>([
    ['the account', () => problem(403), 'forbidden'],
    ...UNREAD,
  ])('should read no rows after %s', async (_, given, type) => {
    // Arrange
    answering(given)

    // Act
    const read = await readEveryStockRow(salon.id)

    // Assert
    expect(read).toEqual({ type })
  })
})

describe('readStockPage', () => {
  it.each<[string, StockView, string]>([
    [
      'every row of a lot of a product',
      { type: 'all', productId: colour.id, lotNumber: 'LOT-2026-041' },
      `GET /inventory?cursor=c5e7a9b1-3d4f-4a6b-8c0e-2f4a6c8e0b35&limit=20&lotNumber=LOT-2026-041&productId=${colour.id}&salonId=${salon.id}`,
    ],
    [
      'the rows of the products whose stock is low',
      { type: 'lowStock' },
      `GET /inventory/low-stock?cursor=c5e7a9b1-3d4f-4a6b-8c0e-2f4a6c8e0b35&limit=20&salonId=${salon.id}`,
    ],
    [
      'the rows that expire within a week',
      { type: 'expiring', days: 7 },
      `GET /inventory/expiring?cursor=c5e7a9b1-3d4f-4a6b-8c0e-2f4a6c8e0b35&days=7&limit=20&salonId=${salon.id}`,
    ],
  ])('should ask for a page of %s, after the cursor', async (_, view, line) => {
    // Arrange
    const fetched = answering(() => page([colourLot]))

    // Act
    const read = await readStockPage(
      salon.id,
      view,
      'c5e7a9b1-3d4f-4a6b-8c0e-2f4a6c8e0b35',
    )

    // Assert
    expect(read).toEqual({
      type: 'found',
      items: [colourLot],
      total: 1,
      nextCursor: null,
    })
    expect(asked(fetched)).toEqual([line])
  })

  it.each<[string, Answer, string]>([
    [
      'a cursor that names a row removed meanwhile',
      () => problem(400),
      'failed',
    ],
    ...UNREAD,
  ])('should read no page after %s', async (_, given, type) => {
    // Arrange
    answering(given)

    // Act
    const read = await readStockPage(salon.id, { type: 'all' }, undefined)

    // Assert
    expect(read).toEqual({ type })
  })

  it('should say that the API does not know the time zone of the salon, which the rows that expire soon are counted in', async () => {
    // Arrange
    answering(() => problem(409))

    // Act
    const read = await readStockPage(
      salon.id,
      { type: 'expiring', days: 30 },
      undefined,
    )

    // Assert
    expect(read).toEqual({ type: 'timeZoneUnknown' })
  })
})

describe('cursorAfterRows', () => {
  it.each<[string, Parameters<typeof cursorAfterRows>[0], string | undefined]>([
    [
      'the cursor of a page that has more after it',
      { type: 'found', items: [colourLot], total: 2, nextCursor: 'c1' },
      'c1',
    ],
    [
      'none after the last page',
      { type: 'found', items: [colourLot], total: 1, nextCursor: null },
      undefined,
    ],
    [
      'none after a page refused to the account',
      { type: 'forbidden' },
      undefined,
    ],
    [
      'none after the API said that it does not know the time zone of the salon',
      { type: 'timeZoneUnknown' },
      undefined,
    ],
    ['none after a page that was not read', { type: 'failed' }, undefined],
  ])('should give %s', (_, page, cursor) => {
    // Act
    const after = cursorAfterRows(page)

    // Assert
    expect(after).toBe(cursor)
  })
})

describe('readStockRow', () => {
  it.each<[string, Answer, string]>([
    ['an address that names no row', () => problem(400), 'notFound'],
    ...UNREAD,
  ])('should read no row after %s', async (_, given, type) => {
    // Arrange
    answering(given)

    // Act
    const read = await readStockRow('x')

    // Assert
    expect(read).toEqual({ type })
  })
})

describe('addStockRow', () => {
  it.each<[string, Answer, string]>([
    [
      'the salon removed meanwhile',
      () => problem(400, [{ field: 'salonId', rule: 'not_found' }]),
      'notFound',
    ],
    ...UNWRITTEN,
  ])('should add no row after %s', async (_, given, type) => {
    // Arrange
    answering(given)

    // Act
    const written = await addStockRow({
      salonId: salon.id,
      productId: colour.id,
      lotNumber: 'LOT-2026-050',
      expiryDate: null,
      location: null,
      shelf: null,
      notes: null,
    })

    // Assert
    expect(written).toEqual({ type })
  })
})

describe('changeStockRow', () => {
  it.each(UNWRITTEN)(
    'should change no row after %s',
    async (_, given, type) => {
      // Arrange
      answering(given)

      // Act
      const written = await changeStockRow(colourLot.id, { shelf: 'B-3' })

      // Assert
      expect(written).toEqual({ type })
    },
  )
})

describe('removeStockRow', () => {
  it.each<[string, Answer, string]>([
    ['an address that names no row', () => problem(400), 'notFound'],
    ...UNREAD,
  ])('should remove no row after %s', async (_, given, type) => {
    // Arrange
    answering(given)

    // Act
    const removed = await removeStockRow('x')

    // Assert
    expect(removed).toEqual({ type })
  })
})
