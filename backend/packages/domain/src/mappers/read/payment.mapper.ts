import { PaymentTransactionStatusTypeSchema } from '@beauty-salon-backend/generated'
import { Result } from '@beauty-salon-backend/utility'
import { z } from 'zod'
import type {
  ApiPaymentResponse,
  DbPaymentTransaction,
} from '../../models/sale'
import { type DomainError, parseStored } from '../../shared'
import { timestampSchema } from './columns'

/**
 * A row of `payment_transactions` → API response. Property names are the
 * column names; what changes is the representation of the timestamps, from
 * PostgreSQL's text format to ISO 8601.
 *
 * The column of the status has the statuses of a sale too. A payment has
 * one of those of money received (`payment_transactions_status_received`);
 * the stored status is checked all the same, so a row that had another is
 * a `database` error, not a response the contract does not allow. Every
 * property is named, so a column added to the table is not shown by itself.
 */

const convertedColumnsSchema = z.object({
  status: PaymentTransactionStatusTypeSchema,
  refundedAt: timestampSchema.nullable(),
  createdAt: timestampSchema,
  updatedAt: timestampSchema,
}) satisfies z.ZodType<
  Pick<ApiPaymentResponse, 'status' | 'refundedAt' | 'createdAt' | 'updatedAt'>
>

/**
 * The payment as a response shows it. A row that does not match is
 * reported as the validation found it: whoever maps says which stored
 * record it is of, the payment or the sale it is read with.
 */
export const toApiPayment = (
  payment: DbPaymentTransaction,
  description: string,
): Result<ApiPaymentResponse, DomainError> =>
  Result.map(
    parseStored(convertedColumnsSchema, payment, description),
    (converted) => ({
      id: payment.id,
      saleId: payment.saleId,
      paymentMethodId: payment.paymentMethodId,
      transactionNumber: payment.transactionNumber,
      amount: payment.amount,
      status: converted.status,
      cardLastFour: payment.cardLastFour,
      cardBrand: payment.cardBrand,
      refundedAt: converted.refundedAt,
      refundAmount: payment.refundAmount,
      refundReason: payment.refundReason,
      createdAt: converted.createdAt,
      updatedAt: converted.updatedAt,
    }),
  )

export const PaymentReadMapper = {
  toApiPayment(
    payment: DbPaymentTransaction,
  ): Result<ApiPaymentResponse, DomainError> {
    return toApiPayment(
      payment,
      `Stored payment ${payment.id} does not match the API model`,
    )
  },
}
