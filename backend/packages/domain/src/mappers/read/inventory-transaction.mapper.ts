import { Result } from '@beauty-salon-backend/utility'
import { z } from 'zod'
import type {
  ApiInventoryTransactionResponse,
  DbInventoryTransaction,
  InventoryTransactionId,
} from '../../models/inventory'
import type { ApiPage, Paging } from '../../models/page'
import type { InventoryMovementListing } from '../../repositories/inventory.repository'
import { type DomainError, parseStored } from '../../shared'
import { numericSchema, timestampSchema } from './columns'
import { toApiPage } from './page'

/**
 * A row of `inventory_transactions` → API response. Property names are the
 * column names; what changes is the representation of the `numeric`
 * quantity and balances, which are read as text and returned as numbers,
 * and of the time, from PostgreSQL's text format to ISO 8601. The expiry
 * date is a `date`, read and returned as `YYYY-MM-DD`.
 *
 * A movement is read with the stock row it moved: the one it was just
 * written for, or the one whose movements are listed. Its `inventoryId`,
 * which the database sets to null once the row is removed, is checked all
 * the same: a movement without it is a `database` error, not a response
 * the contract does not allow.
 *
 * Every property is named: a column added to the table is not shown by
 * itself.
 */

const convertedColumnsSchema = z.object({
  inventoryId: z.string(),
  quantity: numericSchema,
  balanceBefore: numericSchema,
  balanceAfter: numericSchema,
  createdAt: timestampSchema,
}) satisfies z.ZodType<
  Pick<
    ApiInventoryTransactionResponse,
    'inventoryId' | 'quantity' | 'balanceBefore' | 'balanceAfter' | 'createdAt'
  >
>

const toApiInventoryTransaction = (
  row: DbInventoryTransaction,
): Result<ApiInventoryTransactionResponse, DomainError> =>
  Result.map(
    parseStored(
      convertedColumnsSchema,
      row,
      `Stored stock movement ${row.id} does not match the API model`,
    ),
    (converted) => ({
      id: row.id,
      salonId: row.salonId,
      productId: row.productId,
      inventoryId: converted.inventoryId,
      transactionType: row.transactionType,
      quantity: converted.quantity,
      balanceBefore: converted.balanceBefore,
      balanceAfter: converted.balanceAfter,
      unitCost: row.unitCost,
      totalCost: row.totalCost,
      referenceType: row.referenceType,
      referenceId: row.referenceId,
      lotNumber: row.lotNumber,
      expiryDate: row.expiryDate,
      reason: row.reason,
      performedBy: row.performedBy,
      createdAt: converted.createdAt,
    }),
  )

export const InventoryTransactionReadMapper = {
  toApiInventoryTransaction,

  toApiInventoryTransactions(
    rows: DbInventoryTransaction[],
  ): Result<ApiInventoryTransactionResponse[], DomainError> {
    const apiRows: ApiInventoryTransactionResponse[] = []
    for (const row of rows) {
      const mapped = toApiInventoryTransaction(row)
      if (mapped.type === 'error') {
        return mapped
      }
      apiRows.push(mapped.data)
    }
    return Result.success(apiRows)
  },

  /** The movements a list found as a page of it. */
  toApiInventoryTransactionPage(
    {
      transactions,
      total,
      hasMore,
    }: Extract<InventoryMovementListing, { type: 'listed' }>,
    paging: Paging<InventoryTransactionId>,
  ): Result<ApiPage<ApiInventoryTransactionResponse>, DomainError> {
    return Result.map(
      InventoryTransactionReadMapper.toApiInventoryTransactions(transactions),
      (data) => toApiPage(data, { total, hasMore }, paging),
    )
  },
}
