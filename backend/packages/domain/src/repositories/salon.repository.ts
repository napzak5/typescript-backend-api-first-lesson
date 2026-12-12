import type { Result } from '@beauty-salon-backend/utility'
import type {
  DbNewOpeningHours,
  DbNewSalon,
  DbSalonChanges,
  OpeningHoursChange,
  SalonId,
  SalonWithOpeningHours,
} from '../models/salon'
import type { DomainError } from '../shared'

/**
 * Which salons a list returns. A null filter does not restrict the list. No
 * property is optional, so whoever asks for a list states every criterion.
 */
export type SalonListCriteria = {
  limit: number
  /** Return the salons that follow this one; null starts from the newest. */
  after: SalonId | null
  keyword: string | null
  prefecture: string | null
  city: string | null
  isActive: boolean | null
  minRating: number | null
  /** A salon must have every one of these; an empty list does not filter. */
  features: string[]
}

export type SalonList = {
  salons: SalonWithOpeningHours[]
  /** Number of salons that match the filters, across all pages. */
  total: number
  hasMore: boolean
}

/** What became of a salon that was to be deleted. */
export type SalonDeletion =
  | { type: 'deleted' }
  /** There is no such salon, or it is deleted already. */
  | { type: 'notFound' }
  /** A booking of the salon is not finished. */
  | { type: 'bookingsUnfinished' }

/**
 * Persistence of salons. Deleted salons are invisible to every method, and
 * each write is atomic: a salon and its calendar change together or not at
 * all.
 *
 * A salon that is not there is no failure of the repository: `findById` and
 * `update` resolve to null, `delete` says what became of the salon, and the
 * use case makes the `notFound` that names the entity and the ID. The error
 * of a `Result` is for what went wrong: an email that another salon has
 * (`alreadyExists`), a query that failed (`database`).
 */
export interface ISalonRepository {
  create(
    salon: DbNewSalon,
    openingHours: DbNewOpeningHours[],
  ): Promise<Result<SalonWithOpeningHours, DomainError>>

  findById(
    id: SalonId,
  ): Promise<Result<SalonWithOpeningHours | null, DomainError>>

  /** Whether there is such a salon, for what belongs to a salon. */
  exists(id: SalonId): Promise<Result<boolean, DomainError>>

  /**
   * Newest first. Null when the cursor names no salon: a cursor of a salon
   * that was deleted still says where the list goes on.
   */
  list(
    criteria: SalonListCriteria,
  ): Promise<Result<SalonList | null, DomainError>>

  /** Resolves to null when the salon does not exist. */
  update(
    id: SalonId,
    changes: DbSalonChanges,
    openingHours: OpeningHoursChange,
  ): Promise<Result<SalonWithOpeningHours | null, DomainError>>

  /** Marks the salon as deleted, unless one of its bookings is not finished. */
  delete(id: SalonId): Promise<Result<SalonDeletion, DomainError>>
}
