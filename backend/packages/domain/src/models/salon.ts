import type { openingHours, salons } from '@beauty-salon-backend/database'
import type { components, operations } from '@beauty-salon-backend/generated'
import {
  type DeepRequired,
  type Omit,
  Result,
} from '@beauty-salon-backend/utility'
import { salonMessages } from '@beauty-salon-shared/i18n/messages/api'
import { z } from 'zod'
import { type DomainError, parseWith, uuidSchema } from '../shared'

// ID: a UUID that has been checked, so that an unchecked string cannot be
// passed where a salon ID is expected.
export const salonIdSchema = uuidSchema.brand<'SalonId'>()
export type SalonId = z.infer<typeof salonIdSchema>

const salonIdParameterSchema = z.object({ id: salonIdSchema })

/**
 * The salon in the path of a route of the salons (`/salons/{id}`). The ID is
 * checked as `{ id }` and not as a bare value, so that a failure is reported
 * under the field `id`.
 */
export const parseSalonId = (id: unknown): Result<SalonId, DomainError> =>
  Result.map(
    parseWith(salonIdParameterSchema, { id }, salonMessages.invalidSalonId),
    (parameters) => parameters.id,
  )

const salonIdOfPathSchema = z.object({ salonId: salonIdSchema })

/**
 * The salon in the path of a route below a salon
 * (`/salons/{salonId}/...`); a failure is reported under `salonId`.
 */
export const parseSalonIdOfPath = (
  salonId: unknown,
): Result<SalonId, DomainError> =>
  Result.map(
    parseWith(salonIdOfPathSchema, { salonId }, salonMessages.invalidSalonId),
    (parameters) => parameters.salonId,
  )

// API types, generated from TypeSpec
export type ApiSalonResponse = components['schemas']['Models.SalonResponse']
export type ApiSalonCreateRequest =
  components['schemas']['Models.SalonCreateRequest']
export type ApiSalonUpdateRequest =
  components['schemas']['Models.SalonUpdateRequest']
export type ApiSalonSearchRequest = NonNullable<
  operations['SalonCrud_list']['parameters']['query']
>
export type ApiOpeningHours = components['schemas']['Models.OpeningHours']
export type ApiBusinessHours = components['schemas']['Models.BusinessHours']

// Database types, inferred from the Drizzle schema
export type DbSalon = DeepRequired<typeof salons.$inferSelect>
export type DbOpeningHours = DeepRequired<typeof openingHours.$inferSelect>

/**
 * Columns of `salons` that are never written from a request: the database
 * assigns them (`id`, timestamps), other features maintain them (`rating`,
 * `reviewCount`), or a delete sets them (`deletedAt`). The same columns are
 * the `omittedColumns` of the create and update rules of `pnpm check:api-db`
 * (`salonManagedColumns` in `api-consistency-rules.ts` of the database
 * package): the two lists change together.
 */
type SalonManagedColumn =
  | 'id'
  | 'rating'
  | 'reviewCount'
  | 'deletedAt'
  | 'createdAt'
  | 'updatedAt'

/**
 * A salon as a request writes it. Drizzle makes a column optional for an
 * insert when it is nullable or has a default; `DeepRequired` makes every
 * column required again, and null stays allowed where the column allows it.
 * A write therefore states every value, and no default of the table
 * (`timezone`, `currency`, `taxRate`, `isActive`) is relied on: "a create
 * takes every property", for the compiler.
 */
export type DbNewSalon = DeepRequired<
  Omit<typeof salons.$inferInsert, SalonManagedColumn>
>
export type DbSalonChanges = Partial<DbNewSalon>

/**
 * A row of `opening_hours` before it is attached to a salon: the repository
 * adds `salonId` inside its transaction, once the salon has an ID.
 */
export type DbNewOpeningHours = DeepRequired<
  Omit<
    typeof openingHours.$inferInsert,
    'id' | 'salonId' | 'createdAt' | 'updatedAt'
  >
>

/** A salon together with its calendar, as the API presents it. */
export type SalonWithOpeningHours = {
  salon: DbSalon
  openingHours: DbOpeningHours[]
}

/**
 * What an update does to the calendar of a salon. A sum type and not an
 * optional list: "leave the calendar alone" (the request does not name
 * `openingHours`) and "replace it with nothing" (it names an empty list)
 * are two things, and the repository matches on them exhaustively. There
 * is no change of a single entry: `openingHours` of a request is the whole
 * calendar, as the contract says.
 */
export type OpeningHoursChange =
  | { type: 'keep' }
  | { type: 'replace'; openingHours: DbNewOpeningHours[] }
