import {
  FAILED,
  type Forbidden,
  outsideTheContract,
  type RefusedValue,
  refusedValuesOf,
  UNANSWERED_PARTS,
  unreadOf,
} from '@beauty-salon-frontend/answers'
import {
  customerCrudBulkCreate,
  customerCrudBulkDelete,
  customerCrudBulkUpdate,
} from '@beauty-salon-frontend/api-client'
import { match, P } from 'ts-pattern'
import {
  type RemovalAttempt,
  type RetagAttempt,
  retaggingOf,
  type TagChange,
} from '../utils/customer-bulk'
import type { FileCustomer, RegistrationAttempt } from '../utils/customer-file'
import { customersNotFoundIn, readCustomers } from './customers-api'

/*
 * The writes of many customers at once: those of a file registered, and
 * those chosen in the ledger given a tag, or removed. The API does all of
 * a write or none of it.
 */

const FORBIDDEN: Forbidden = { type: 'forbidden' }

/** Registers the customers of a file (`POST /customers/bulk`). */
export const registerCustomers = async (
  customers: readonly FileCustomer[],
): Promise<RegistrationAttempt> => {
  const answer = await customerCrudBulkCreate({
    items: customers.map(({ request }) => request),
  }).catch(() => null)

  return (
    match(answer)
      .returnType<RegistrationAttempt>()
      .with({ status: 201 }, ({ data }) => ({
        type: 'registered',
        count: data.data.created.length,
      }))
      .with({ status: 400 }, ({ data }) => ({
        type: 'invalid',
        values: refusedValuesOf(data),
      }))
      // The API names the value another customer has
      .with({ status: 409 }, ({ data }) => ({
        type: 'conflict',
        detail: data.detail ?? '',
      }))
      .with({ status: 403 }, () => FORBIDDEN)
      .with({ status: 413 }, () => ({ type: 'tooLarge' }))
      .with({ status: 415 }, () => FAILED)
      .with(P.union(...UNANSWERED_PARTS), unreadOf)
      .exhaustive(outsideTheContract)
  )
}

/**
 * The customers of a write who are no longer in the ledger, as the API
 * names each at its place (`placeOf` its index in `ids`); a refusal of
 * anything else says nothing a person could act on.
 */
const goneOf = (
  ids: readonly string[],
  refused: readonly RefusedValue[],
  placeOf: (index: number) => string,
): { type: 'gone'; ids: string[] } | { type: 'failed' } => {
  const gone = customersNotFoundIn(ids, refused, placeOf)

  return gone.length === 0 ? FAILED : { type: 'gone', ids: gone }
}

/**
 * Gives a tag to the chosen customers, or takes it from them: they are
 * read anew (`POST /customers/batch/get`), and only those whose tags
 * change are sent (`PATCH /customers/bulk`), each with the tags they
 * have now, so that a tag given meanwhile is kept.
 */
export const retagCustomers = async (
  ids: readonly string[],
  change: TagChange,
): Promise<RetagAttempt> => {
  const read = await readCustomers(ids)
  if (read.type !== 'found') {
    return read
  }
  const gone = ids.filter((id) => !read.customers.has(id))
  if (gone.length > 0) {
    return { type: 'gone', ids: gone }
  }
  const items = retaggingOf([...read.customers.values()], change)
  if (items.length === 0) {
    return { type: 'unchanged' }
  }
  const answer = await customerCrudBulkUpdate({ items }).catch(() => null)

  return (
    match(answer)
      .returnType<RetagAttempt>()
      .with({ status: 200 }, ({ data }) => ({
        type: 'retagged',
        count: data.data.updated.length,
      }))
      // Removed after they were read. Only the tags are sent, as they were
      // read: the API has nothing else to refuse
      .with({ status: 400 }, ({ data }) =>
        goneOf(
          items.map(({ id }) => id),
          refusedValuesOf(data),
          (index) => `items.${index}.id`,
        ),
      )
      .with({ status: 403 }, () => FORBIDDEN)
      .with({ status: P.union(409, 413, 415) }, () => FAILED)
      .with(P.union(...UNANSWERED_PARTS), unreadOf)
      .exhaustive(outsideTheContract)
  )
}

/**
 * Removes the chosen customers from the ledger (`DELETE /customers/bulk`).
 * The API names every one of them who is no longer in the ledger at their
 * place. When a customer has bookings that are not finished, it names the
 * first of them in a sentence: the one of the chosen whose ID it holds.
 */
export const removeCustomers = async (
  ids: readonly string[],
): Promise<RemovalAttempt> => {
  const answer = await customerCrudBulkDelete({ ids: [...ids] }).catch(
    () => null,
  )

  return match(answer)
    .returnType<RemovalAttempt>()
    .with({ status: 200 }, ({ data }) => ({
      type: 'removed',
      count: data.data.deleted.length,
    }))
    .with({ status: 409 }, ({ data }) => ({
      type: 'unfinished',
      id: ids.find((id) => (data.detail ?? '').toLowerCase().includes(id)),
    }))
    .with({ status: 400 }, ({ data }) =>
      goneOf(ids, refusedValuesOf(data), (index) => `ids.${index}`),
    )
    .with({ status: 403 }, () => FORBIDDEN)
    .with({ status: P.union(413, 415) }, () => FAILED)
    .with(P.union(...UNANSWERED_PARTS), unreadOf)
    .exhaustive(outsideTheContract)
}
