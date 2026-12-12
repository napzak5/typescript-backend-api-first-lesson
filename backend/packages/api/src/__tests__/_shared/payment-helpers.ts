import type { paymentTransactions } from '@beauty-salon-backend/database'
import { match } from 'ts-pattern'

/**
 * Rows of `payment_transactions` that tests write directly. The table
 * states what a payment of each status has (migration `202611160900`), so
 * a row is written with what its status asks for.
 */

export type NewPayment = typeof paymentTransactions.$inferInsert
/** A status of the column, which the payment status of a sale has as well. */
export type PaymentStatus = NewPayment['status']

/**
 * The statuses a payment has: money received, and what was given back of
 * it (`payment_transactions_status_received`).
 */
export const PAYMENT_STATUSES: PaymentStatus[] = [
  'completed',
  'refunded',
  'partial_refund',
]

const REFUNDED_AT = '2026-11-22 09:00:00+09'

/**
 * What a payment of a status and an amount has besides the time it was
 * received at, which every payment has: a refunded one the refund (all of
 * it, or one yen of it). A status only a sale has is written as a
 * completed payment is, so that what the table refuses of it is the
 * status.
 */
const refundOf = (status: PaymentStatus, amount: number): Partial<NewPayment> =>
  match(status)
    .returnType<Partial<NewPayment>>()
    .with('pending', 'processing', 'completed', () => ({}))
    .with('refunded', () => ({
      refundedAt: REFUNDED_AT,
      refundAmount: amount,
    }))
    .with('partial_refund', () => ({
      refundedAt: REFUNDED_AT,
      refundAmount: 1,
    }))
    .exhaustive()

/**
 * The columns of a payment that keep the rules of the table: 6,600 yen
 * that were received, unless a test says otherwise. What a test states
 * itself is written as it states it.
 */
export const paymentColumns = (
  overrides: Partial<NewPayment> = {},
): Pick<NewPayment, 'amount' | 'status'> & Partial<NewPayment> => {
  const amount = overrides.amount ?? 6600
  const status = overrides.status ?? 'completed'

  return {
    amount,
    status,
    ...refundOf(status, amount),
    ...overrides,
  }
}
