import {
  bookingServices,
  bookings,
  customers,
  paymentMethods,
  paymentTransactions,
  products,
  sales,
  salesDetails,
  salons,
  services,
  staff,
} from '@beauty-salon-backend/database'
import {
  type BookingOfSale,
  bookingToHold,
  type CalculationReferences,
  type DbNewSalesDetail,
  type DbSalesDetail,
  type DomainError,
  type ISaleRepository,
  type LedgerReach,
  PRODUCT_ITEM,
  planSale,
  planSaleChange,
  type RequestedCalculation,
  type RequestedSale,
  type RequestedSaleChange,
  type RequestedSalesDetail,
  type RequestedSaleVoid,
  refusalOfChange,
  refusalOfVoid,
  type SaleChangeReferences,
  type SaleCreation,
  type SaleId,
  type SaleList,
  type SaleListCriteria,
  type SaleOrigin,
  type SaleReferences,
  type SaleUpdate,
  type SaleVoiding,
  type SaleWithDetails,
  type SaleWrite,
  SERVICE_ITEM,
} from '@beauty-salon-backend/domain'
import { Result } from '@beauty-salon-backend/utility'
import {
  and,
  asc,
  count,
  desc,
  eq,
  inArray,
  isNull,
  ne,
  not,
  sql,
} from 'drizzle-orm'
import { attempt } from '../database/attempt'
import { CLOCK } from '../database/clock'
import { totalOf } from '../database/count'
import type { Database, DatabaseExecutor } from '../database/index'
import { AT_ONE_MOMENT } from '../database/snapshot'
import { written } from '../database/written'
import { type HeldSale, heldSaleOf, within } from './_shared/held-sale'
import { salesWithDetails, saleWithDetailsOf } from './_shared/sale-details'

/** The IDs among these that are there, without the ones that are null. */
const named = (ids: readonly (string | null)[]): string[] => [
  ...new Set(ids.flatMap((id) => (id === null ? [] : [id]))),
]

/** The `itemId`s of the lines that are of that type. */
const itemIdsOf = (
  details: readonly RequestedSalesDetail[],
  itemType: string,
): string[] =>
  named(
    details
      .filter((line) => line.itemType === itemType)
      .map(({ itemId }) => itemId),
  )

/**
 * The booking a sale is the bill of, held `FOR UPDATE` until the sale is
 * written: of the requests that bill one booking at the same moment the
 * second waits here, and the look for a sale of the booking, which is a
 * statement of its own after the wait, meets the sale of the first. A
 * delete of the booking waits for the sale and finds it; one that came
 * first leaves no booking to be found here.
 *
 * `billing` is the sale that is being corrected, which does not stand in
 * its own way; null for a sale that is being entered.
 */
const heldBookingOf = async (
  tx: DatabaseExecutor,
  bookingId: string | null,
  salonId: string,
  billing: string | null,
): Promise<BookingOfSale | null> => {
  if (bookingId === null) {
    return null
  }

  const [booking] = await tx
    .select({ customerId: bookings.customerId })
    .from(bookings)
    .where(and(eq(bookings.id, bookingId), eq(bookings.salonId, salonId)))
    .for('update')
  if (booking === undefined) {
    return null
  }
  const [billed] = await tx
    .select({ id: sales.id })
    .from(sales)
    .where(
      and(
        eq(sales.bookingId, bookingId),
        not(sales.isVoid),
        billing === null ? undefined : ne(sales.id, billing),
      ),
    )
    .limit(1)

  return { customerId: booking.customerId, isBilled: billed !== undefined }
}

/** Whether the customer is there, held `FOR KEY SHARE`; of no customer, false. */
const heldCustomerIsThere = async (
  tx: DatabaseExecutor,
  customerId: string | null,
): Promise<boolean> => {
  if (customerId === null) {
    return false
  }
  const [customer] = await tx
    .select({ id: customers.id })
    .from(customers)
    .where(and(eq(customers.id, customerId), isNull(customers.deletedAt)))
    .for('key share')

  return customer !== undefined
}

/**
 * Of the staff members, the services and the products a request names,
 * those of the salon that are there. The staff members are held `FOR KEY
 * SHARE`, by their IDs.
 */
const soldOf = async (
  tx: DatabaseExecutor,
  salonId: string,
  staffId: string | null,
  details: readonly RequestedSalesDetail[],
): Promise<Pick<SaleReferences, 'staffIds' | 'serviceIds' | 'productIds'>> => {
  const staffIds = named([staffId, ...details.map((line) => line.staffId)])
  const serviceIds = itemIdsOf(details, SERVICE_ITEM)
  const productIds = itemIdsOf(details, PRODUCT_ITEM)

  const staffMembers =
    staffIds.length === 0
      ? []
      : await tx
          .select({ id: staff.id })
          .from(staff)
          .where(
            and(
              inArray(staff.id, staffIds),
              eq(staff.salonId, salonId),
              isNull(staff.deletedAt),
            ),
          )
          .orderBy(asc(staff.id))
          .for('key share')
  const soldServices =
    serviceIds.length === 0
      ? []
      : await tx
          .select({ id: services.id })
          .from(services)
          .where(
            and(
              inArray(services.id, serviceIds),
              eq(services.salonId, salonId),
              isNull(services.deletedAt),
            ),
          )
  const soldProducts =
    productIds.length === 0
      ? []
      : await tx
          .select({ id: products.id })
          .from(products)
          .where(
            and(
              inArray(products.id, productIds),
              eq(products.salonId, salonId),
              isNull(products.deletedAt),
            ),
          )

  return {
    staffIds: staffMembers.map(({ id }) => id),
    serviceIds: soldServices.map(({ id }) => id),
    productIds: soldProducts.map(({ id }) => id),
  }
}

/**
 * What a create request refers to, as far as it is there.
 *
 * The rows a sale points at with a foreign key (its booking, its salon,
 * its customer, its staff members) are locked here, before the sale is
 * written: the booking as `heldBookingOf` says, the others `FOR KEY SHARE`,
 * which is the lock the insert takes on them anyway. Taken here, the locks
 * are taken in the order every transaction takes its locks in (the
 * booking, the salon, the customer, the staff members by their IDs), so a
 * sale and a booking that name the same staff members never wait for each
 * other. Left to the insert, the staff members would be locked in the
 * order the rows are written (the one of the sale, then those of its
 * lines), which can be the reverse of the order of their IDs that a booking
 * locks them in. A delete of one of the rows holds it `FOR UPDATE`: it
 * waits for the sale, or the sale waits for it and does not find the row.
 *
 * A line names a service or a product without a foreign key, and takes
 * its name and its amounts from the request: those rows are only looked
 * for.
 */
const referencesOf = async (
  tx: DatabaseExecutor,
  request: RequestedSale,
): Promise<SaleReferences> => {
  const booking = await heldBookingOf(
    tx,
    request.bookingId,
    request.salonId,
    null,
  )
  const [salon] = await tx
    .select({ timezone: salons.timezone })
    .from(salons)
    .where(and(eq(salons.id, request.salonId), isNull(salons.deletedAt)))
    .for('key share')
  const customerExists = await heldCustomerIsThere(tx, request.customerId)
  if (salon === undefined) {
    return {
      salon: null,
      customerExists,
      staffIds: [],
      serviceIds: [],
      productIds: [],
      booking,
    }
  }

  return {
    salon,
    customerExists,
    ...(await soldOf(tx, request.salonId, request.staffId, request.details)),
    booking,
  }
}

/**
 * What a correction refers to, as far as it is there: only what the
 * request names is looked for, and locked as for a sale that is entered,
 * in the same order (the booking, the customer, the staff members by
 * their IDs). The salon is that of the sale, and the day of a sale of a
 * deleted salon is still a day of its time zone.
 */
const changeReferencesOf = async (
  tx: DatabaseExecutor,
  { sale, salon }: HeldSale,
  request: RequestedSaleChange,
): Promise<SaleChangeReferences> => {
  const booking = await heldBookingOf(
    tx,
    bookingToHold(sale, request),
    sale.salonId,
    sale.id,
  )
  const customerExists = await heldCustomerIsThere(
    tx,
    request.customerId ?? null,
  )

  return {
    salon,
    customerExists,
    ...(await soldOf(
      tx,
      sale.salonId,
      request.staffId ?? null,
      request.details ?? [],
    )),
    booking,
  }
}

/**
 * Writes a sale that was planned, with its lines. Nothing is written when
 * another sale has the number.
 */
const writePlanned = async (
  tx: DatabaseExecutor,
  write: SaleWrite,
): Promise<
  { type: 'created'; sale: SaleWithDetails } | { type: 'saleNumberTaken' }
> => {
  const [sale] = await tx
    .insert(sales)
    .values(write.sale)
    .onConflictDoNothing({ target: sales.saleNumber })
    .returning()
  if (sale === undefined) {
    return { type: 'saleNumberTaken' }
  }
  const details = await tx
    .insert(salesDetails)
    .values(write.details.map((detail) => ({ ...detail, saleId: sale.id })))
    .returning()

  return {
    type: 'created',
    sale: {
      sale,
      details: details.toSorted((a, b) => a.sortOrder - b.sortOrder),
      // A sale is paid after it is entered.
      payments: [],
    },
  }
}

/**
 * What a calculation refers to, as far as it is there: the salon, the
 * service lines of the booking, the services the request adds and the
 * payment methods of the salon, in the order of `sortOrder` and of the ID.
 * Nothing is locked: a calculation writes nothing, and the statements see
 * the database as it was at one moment.
 */
const calculationReferencesOf = async (
  tx: DatabaseExecutor,
  request: RequestedCalculation,
): Promise<CalculationReferences> => {
  const [salon] = await tx
    .select({ taxRate: salons.taxRate })
    .from(salons)
    .where(and(eq(salons.id, request.salonId), isNull(salons.deletedAt)))
  if (salon === undefined) {
    return { salon: null, booking: null, services: [], paymentMethods: [] }
  }

  const [booking] =
    request.bookingId === null
      ? []
      : await tx
          .select({ id: bookings.id })
          .from(bookings)
          .where(
            and(
              eq(bookings.id, request.bookingId),
              eq(bookings.salonId, request.salonId),
            ),
          )
  const lines =
    booking === undefined
      ? []
      : await tx
          .select({
            price: bookingServices.price,
            discountAmount: bookingServices.discountAmount,
            finalPrice: bookingServices.finalPrice,
            taxIncluded: bookingServices.taxIncluded,
          })
          .from(bookingServices)
          .where(eq(bookingServices.bookingId, booking.id))
          .orderBy(asc(bookingServices.sortOrder), asc(bookingServices.id))
  const serviceIds = named(request.services)
  const added =
    serviceIds.length === 0
      ? []
      : await tx
          .select({
            id: services.id,
            price: services.price,
            discountPrice: services.discountPrice,
            taxIncluded: services.taxIncluded,
          })
          .from(services)
          .where(
            and(
              inArray(services.id, serviceIds),
              eq(services.salonId, request.salonId),
              isNull(services.deletedAt),
            ),
          )
          .orderBy(asc(services.id))
  const methods = await tx
    .select({
      method: paymentMethods.method,
      isActive: paymentMethods.isActive,
      minimumAmount: paymentMethods.minimumAmount,
      maximumAmount: paymentMethods.maximumAmount,
    })
    .from(paymentMethods)
    .where(eq(paymentMethods.salonId, request.salonId))
    .orderBy(asc(paymentMethods.sortOrder), asc(paymentMethods.id))

  return {
    salon,
    booking: booking === undefined ? null : { lines },
    services: added,
    paymentMethods: methods,
  }
}

/** Puts these lines in the place of every line of the sale, and answers with the lines written. */
const replacedDetails = async (
  tx: DatabaseExecutor,
  saleId: SaleId,
  details: readonly DbNewSalesDetail[],
): Promise<DbSalesDetail[]> => {
  await tx.delete(salesDetails).where(eq(salesDetails.saleId, saleId))
  return tx
    .insert(salesDetails)
    .values(details.map((detail) => ({ ...detail, saleId })))
    .returning()
}

/**
 * The sale with the ID that the reader reaches, with its lines and
 * payments. The statements of a read see the database as it was at one
 * moment (`AT_ONE_MOMENT`): a sale is read with the payments it had when
 * it said what its payment status is, never with one that came in between
 * two statements.
 */
const saleOf = async (
  tx: DatabaseExecutor,
  id: SaleId,
  reach: LedgerReach,
): Promise<SaleWithDetails | null> => {
  const [found] = await salesWithDetails(
    tx,
    await tx
      .select({ sale: sales, detail: salesDetails })
      .from(sales)
      .leftJoin(salesDetails, eq(salesDetails.saleId, sales.id))
      .where(and(eq(sales.id, id), within(reach)))
      .orderBy(asc(salesDetails.sortOrder)),
  )

  return found ?? null
}

export class SaleRepository implements ISaleRepository {
  constructor(private readonly db: Database) {}

  async create(
    request: RequestedSale,
    origin: SaleOrigin,
  ): Promise<Result<SaleCreation, DomainError>> {
    return attempt('Failed to create sale', () =>
      this.db.transaction(
        async (tx): Promise<SaleCreation> => {
          const plan = planSale(
            request,
            await referencesOf(tx, request),
            origin,
          )

          return plan.type === 'planned' ? writePlanned(tx, plan.write) : plan
        },
        // Each statement sees what was committed before it: a request that
        // waited for the booking sees the sale it waited for. With a
        // snapshot of the whole transaction it would not, and the booking
        // would be billed twice.
        { isolationLevel: 'read committed' },
      ),
    )
  }

  async findById(
    id: SaleId,
    reach: LedgerReach,
  ): Promise<Result<SaleWithDetails | null, DomainError>> {
    return attempt('Failed to find sale', () =>
      this.db.transaction((tx) => saleOf(tx, id, reach), AT_ONE_MOMENT),
    )
  }

  async update(
    id: SaleId,
    reach: LedgerReach,
    request: RequestedSaleChange,
  ): Promise<Result<SaleUpdate, DomainError>> {
    const updated = await attempt('Failed to update sale', () =>
      this.db.transaction(
        async (tx): Promise<SaleUpdate | null> => {
          const held = await heldSaleOf(tx, id, reach)
          if (held === null) {
            return { type: 'notFound' }
          }
          const refusal = refusalOfChange(held.sale, request)
          if (refusal !== null) {
            return refusal
          }
          const plan = planSaleChange(
            held.sale,
            request,
            await changeReferencesOf(tx, held, request),
          )
          if (plan.type !== 'planned') {
            return plan
          }

          const [sale] = await tx
            .update(sales)
            .set({ ...plan.change.sale, updatedAt: CLOCK })
            .where(eq(sales.id, id))
            .returning()
          // The sale is held, so the update meets its row: no row is a
          // write that was skipped (`written`), not a sale that is not
          // there.
          if (sale === undefined) {
            return null
          }
          const details =
            plan.change.details === null
              ? null
              : await replacedDetails(tx, id, plan.change.details)

          // The sale is held: no payment of it comes in between the
          // statements of this read.
          return {
            type: 'updated',
            sale: await saleWithDetailsOf(tx, sale, details),
          }
        },
        // Each statement sees what was committed before it: a request that
        // waited for the sale or for the booking sees what it waited for.
        { isolationLevel: 'read committed' },
      ),
    )

    return Result.flatMap(updated, written('Update of sale'))
  }

  async voidSale(
    id: SaleId,
    reach: LedgerReach,
    request: RequestedSaleVoid,
  ): Promise<Result<SaleVoiding, DomainError>> {
    const voided = await attempt('Failed to void sale', () =>
      this.db.transaction(
        async (tx): Promise<SaleVoiding | null> => {
          const held = await heldSaleOf(tx, id, reach)
          if (held === null) {
            return { type: 'notFound' }
          }
          // A statement of its own after the lock: a payment that was
          // being written when the sale was asked for is among these.
          const payments = await tx
            .select({ status: paymentTransactions.status })
            .from(paymentTransactions)
            .where(eq(paymentTransactions.saleId, id))
          const refusal = refusalOfVoid(held.sale, payments)
          if (refusal !== null) {
            return refusal
          }

          const [sale] = await tx
            .update(sales)
            .set({
              isVoid: true,
              voidedAt: CLOCK,
              voidReason: request.voidReason,
              updatedAt: CLOCK,
            })
            .where(eq(sales.id, id))
            .returning()
          // As for a correction: no row is a write that was skipped, not a
          // sale that is not there.
          if (sale === undefined) {
            return null
          }

          return {
            type: 'voided',
            sale: await saleWithDetailsOf(tx, sale, null),
          }
        },
        { isolationLevel: 'read committed' },
      ),
    )

    return Result.flatMap(voided, written('Update of voided sale'))
  }

  async list({
    reach,
    limit,
    after,
    salonId,
    customerId,
    bookingId,
    paymentStatus,
    startDate,
    endDate,
  }: SaleListCriteria): Promise<Result<SaleList | null, DomainError>> {
    const filters = and(
      within(reach),
      salonId === null ? undefined : eq(sales.salonId, salonId),
      customerId === null ? undefined : eq(sales.customerId, customerId),
      bookingId === null ? undefined : eq(sales.bookingId, bookingId),
      paymentStatus === null
        ? undefined
        : eq(sales.paymentStatus, paymentStatus),
      startDate === null
        ? undefined
        : sql`${sales.saleDate} >= ${startDate}::date`,
      endDate === null ? undefined : sql`${sales.saleDate} <= ${endDate}::date`,
    )

    return attempt('Failed to list sales', () =>
      this.db.transaction(async (tx): Promise<SaleList | null> => {
        // Keyset pagination on (saleTime, id), downwards: the page starts
        // after the sale the cursor names, which has to be one the reader
        // reaches; otherwise the answer would tell that the ID is a sale.
        const [cursor] =
          after === null
            ? []
            : await tx
                .select({ saleTime: sales.saleTime, id: sales.id })
                .from(sales)
                .where(and(eq(sales.id, after), within(reach)))
        if (after !== null && cursor === undefined) {
          return null
        }
        const afterCursor =
          cursor === undefined
            ? undefined
            : sql`(${sales.saleTime}, ${sales.id}) < (${cursor.saleTime}::timestamptz, ${cursor.id}::uuid)`

        const page = tx
          .select()
          .from(sales)
          .where(and(filters, afterCursor))
          .orderBy(desc(sales.saleTime), desc(sales.id))
          // One extra row tells whether another page follows.
          .limit(limit + 1)
          .as('page')
        const rows = await tx
          .select()
          .from(page)
          .leftJoin(salesDetails, eq(salesDetails.saleId, page.id))
          .orderBy(
            desc(page.saleTime),
            desc(page.id),
            asc(salesDetails.sortOrder),
          )
        const found = await salesWithDetails(
          tx,
          rows.map((row) => ({ sale: row.page, detail: row.sales_details })),
        )
        const counted = await tx
          .select({ total: count() })
          .from(sales)
          .where(filters)

        return {
          sales: found.slice(0, limit),
          total: totalOf(counted),
          hasMore: found.length > limit,
        }
      }, AT_ONE_MOMENT),
    )
  }

  async findCalculationReferences(
    request: RequestedCalculation,
  ): Promise<Result<CalculationReferences, DomainError>> {
    return attempt('Failed to read what a calculation refers to', () =>
      this.db.transaction(
        (tx) => calculationReferencesOf(tx, request),
        AT_ONE_MOMENT,
      ),
    )
  }
}
