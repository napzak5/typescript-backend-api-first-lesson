import { bookings, openingHours, salons } from '@beauty-salon-backend/database'
import {
  type DbNewOpeningHours,
  type DbNewSalon,
  type DbOpeningHours,
  type DbSalon,
  type DbSalonChanges,
  type DomainError,
  DomainErrors,
  type ISalonRepository,
  type OpeningHoursChange,
  type SalonDeletion,
  type SalonId,
  type SalonList,
  type SalonListCriteria,
  type SalonWithOpeningHours,
} from '@beauty-salon-backend/domain'
import { Result } from '@beauty-salon-backend/utility'
import { entityMessages } from '@beauty-salon-shared/i18n/messages/api'
import {
  and,
  arrayContains,
  asc,
  count,
  desc,
  eq,
  gte,
  ilike,
  inArray,
  isNull,
  or,
  sql,
} from 'drizzle-orm'
import { match, P } from 'ts-pattern'
import { CLOCK } from '../database/clock'
import { totalOf } from '../database/count'
import { describeDatabaseError } from '../database/failure'
import type { Database, DatabaseExecutor } from '../database/index'
import { containing } from '../database/like'
import { AT_ONE_MOMENT } from '../database/snapshot'
import { written } from '../database/written'
import { hasUnfinishedBooking } from './_shared/unfinished-bookings'
import { uniqueViolation } from './_shared/unique-violation'

const emailUniqueViolation = uniqueViolation('salons_email_unique')

/**
 * Turns a failed write into a domain error. The unique index on `email`,
 * which covers the salons that are not deleted, is the only expected failure.
 * Anything else is unexpected and keeps a description that is safe to log.
 *
 * The index is the check that no other salon has the email. Nothing looks
 * for the email before the write: between such a look and the write, another
 * request could take the email. The row of a deleted salon keeps its email,
 * and the index leaves that row out, so the email is free again.
 *
 * `email` is the email the caller is writing, and the error names that
 * value: nothing is read out of the message of PostgreSQL. A method that
 * writes no email passes null, and a violation there is no expected failure.
 */
const toDomainError =
  (message: string, email: string | null) =>
  (cause: unknown): DomainError =>
    match({ cause, email })
      .with(
        {
          email: P.string,
          cause: emailUniqueViolation,
        },
        (violation) =>
          DomainErrors.alreadyExists(
            entityMessages.salon,
            'email',
            violation.email,
          ),
      )
      .otherwise(() =>
        DomainErrors.database(message, describeDatabaseError(cause)),
      )

/**
 * Every method runs its queries in here. `Result.fromPromise` is where a
 * query that was rejected becomes a value, and `toDomainError` says which
 * failure it is: the class has no `try` and no `catch`.
 */
const attempt = async <T>(
  message: string,
  email: string | null,
  run: () => Promise<T>,
): Promise<Result<T, DomainError>> =>
  Result.mapError(
    await Result.fromPromise(run()),
    toDomainError(message, email),
  )

const notDeleted = isNull(salons.deletedAt)

const selectOpeningHours = async (
  executor: DatabaseExecutor,
  salonIds: string[],
): Promise<DbOpeningHours[]> =>
  salonIds.length === 0
    ? []
    : executor
        .select()
        .from(openingHours)
        .where(inArray(openingHours.salonId, salonIds))
        .orderBy(asc(openingHours.date), asc(openingHours.id))

const insertOpeningHours = async (
  executor: DatabaseExecutor,
  salonId: string,
  rows: DbNewOpeningHours[],
): Promise<void> => {
  if (rows.length > 0) {
    await executor
      .insert(openingHours)
      .values(rows.map((row) => ({ ...row, salonId })))
  }
}

/**
 * A salon with its calendar as the database holds it. A write reads the
 * calendar back inside its transaction, so that the answer shows what is
 * stored: the entries in date order, the times with seconds.
 */
const withOpeningHours = async (
  executor: DatabaseExecutor,
  salon: DbSalon,
): Promise<SalonWithOpeningHours> => ({
  salon,
  openingHours: await selectOpeningHours(executor, [salon.id]),
})

export class SalonRepository implements ISalonRepository {
  constructor(private readonly db: Database) {}

  async create(
    salon: DbNewSalon,
    newOpeningHours: DbNewOpeningHours[],
  ): Promise<Result<SalonWithOpeningHours, DomainError>> {
    const created = await attempt('Failed to create salon', salon.email, () =>
      this.db.transaction(async (tx) => {
        const [inserted] = await tx.insert(salons).values(salon).returning()
        if (inserted === undefined) {
          return null
        }
        await insertOpeningHours(tx, inserted.id, newOpeningHours)
        return withOpeningHours(tx, inserted)
      }),
    )

    return Result.flatMap(created, written('Insert of salon'))
  }

  async findById(
    id: SalonId,
  ): Promise<Result<SalonWithOpeningHours | null, DomainError>> {
    // The salon and its calendar are of one moment (`AT_ONE_MOMENT`): an
    // update that replaces the calendar between the two reads is in neither
    // or in both.
    return attempt('Failed to find salon', null, () =>
      this.db.transaction(async (tx) => {
        const [salon] = await tx
          .select()
          .from(salons)
          .where(and(eq(salons.id, id), notDeleted))
          .limit(1)

        return salon === undefined ? null : withOpeningHours(tx, salon)
      }, AT_ONE_MOMENT),
    )
  }

  async exists(id: SalonId): Promise<Result<boolean, DomainError>> {
    return attempt('Failed to look for salon', null, async () => {
      const [found] = await this.db
        .select({ id: salons.id })
        .from(salons)
        .where(and(eq(salons.id, id), notDeleted))
        .limit(1)

      return found !== undefined
    })
  }

  async list(
    criteria: SalonListCriteria,
  ): Promise<Result<SalonList | null, DomainError>> {
    const { limit, after, keyword, prefecture, city, isActive, minRating } =
      criteria

    const filters = and(
      notDeleted,
      keyword === null
        ? undefined
        : or(
            ilike(salons.name, containing(keyword)),
            ilike(salons.description, containing(keyword)),
          ),
      prefecture === null ? undefined : eq(salons.prefecture, prefecture),
      city === null ? undefined : eq(salons.city, city),
      isActive === null ? undefined : eq(salons.isActive, isActive),
      minRating === null ? undefined : gte(salons.rating, String(minRating)),
      criteria.features.length === 0
        ? undefined
        : arrayContains(salons.features, criteria.features),
    )

    return attempt('Failed to list salons', null, () =>
      this.db.transaction(async (tx): Promise<SalonList | null> => {
        // Keyset pagination on (createdAt, id): the page starts after the
        // row the cursor names, wherever that row is by now. An offset would
        // count rows instead: a salon added while a client walks the list
        // would move every later page by one. Here it sorts before the pages
        // the client was given, so no salon is skipped or comes twice. `id`
        // breaks the tie of salons created in the same instant, so the order
        // is total. The cursor is looked up without the filters and without
        // `notDeleted`: it is a place in the order, which a salon that the
        // filters leave out, or that was deleted since, still has. Every
        // salon is public, so a cursor that names none is the only one
        // refused.
        const [cursor] =
          after === null
            ? []
            : await tx
                .select({ createdAt: salons.createdAt, id: salons.id })
                .from(salons)
                .where(eq(salons.id, after))
        if (after !== null && cursor === undefined) {
          return null
        }
        const afterCursor =
          cursor === undefined
            ? undefined
            : sql`(${salons.createdAt}, ${salons.id}) < (${cursor.createdAt}::timestamptz, ${cursor.id}::uuid)`

        const page = await tx
          .select()
          .from(salons)
          .where(and(filters, afterCursor))
          .orderBy(desc(salons.createdAt), desc(salons.id))
          // One extra row tells whether another page follows.
          .limit(limit + 1)
        // Counted without the cursor: the salons that match, on every page.
        const counted = await tx
          .select({ total: count() })
          .from(salons)
          .where(filters)

        const pageSalons = page.slice(0, limit)
        // One query for the calendars of all the salons of the page.
        const calendars = Map.groupBy(
          await selectOpeningHours(
            tx,
            pageSalons.map((salon) => salon.id),
          ),
          (row) => row.salonId,
        )

        return {
          salons: pageSalons.map((salon) => ({
            salon,
            openingHours: calendars.get(salon.id) ?? [],
          })),
          total: totalOf(counted),
          hasMore: page.length > limit,
        }
      }, AT_ONE_MOMENT),
    )
  }

  async update(
    id: SalonId,
    changes: DbSalonChanges,
    openingHoursChange: OpeningHoursChange,
  ): Promise<Result<SalonWithOpeningHours | null, DomainError>> {
    // One transaction for the salon and its calendar: when the email is
    // taken or the calendar cannot be written, none of the request is
    // applied.
    return attempt('Failed to update salon', changes.email ?? null, () =>
      this.db.transaction(async (tx) => {
        const [updated] = await tx
          .update(salons)
          .set({ ...changes, updatedAt: CLOCK })
          .where(and(eq(salons.id, id), notDeleted))
          .returning()
        if (updated === undefined) {
          return null
        }

        await match(openingHoursChange)
          .with({ type: 'keep' }, async () => undefined)
          // The request states the whole calendar: its rows are deleted and
          // the list is inserted, with no comparison of single entries.
          .with({ type: 'replace' }, async (replacement) => {
            await tx.delete(openingHours).where(eq(openingHours.salonId, id))
            await insertOpeningHours(tx, id, replacement.openingHours)
          })
          .exhaustive()

        return withOpeningHours(tx, updated)
      }),
    )
  }

  async delete(id: SalonId): Promise<Result<SalonDeletion, DomainError>> {
    return attempt('Failed to delete salon', null, () =>
      this.db.transaction(
        async (tx): Promise<SalonDeletion> => {
          // An entry and a reschedule of a booking hold the row of the salon
          // until they have written: the look for bookings is after this
          // lock.
          const [held] = await tx
            .select({ id: salons.id })
            .from(salons)
            .where(and(eq(salons.id, id), notDeleted))
            .for('update')
          if (held === undefined) {
            return { type: 'notFound' }
          }
          if (await hasUnfinishedBooking(tx, eq(bookings.salonId, id))) {
            return { type: 'bookingsUnfinished' }
          }

          await tx
            .update(salons)
            .set({ deletedAt: CLOCK, updatedAt: CLOCK })
            .where(eq(salons.id, id))

          return { type: 'deleted' }
        },
        { isolationLevel: 'read committed' },
      ),
    )
  }
}
