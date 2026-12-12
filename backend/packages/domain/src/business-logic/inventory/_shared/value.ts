import type { DbInventoryValueCategory } from '../../../repositories/inventory.repository'

/** The most a number of the report holds exactly. */
const MOST_EXACT = BigInt(Number.MAX_SAFE_INTEGER)

/** The text of a whole amount, which `BigInt` reads without throwing. */
const WHOLE_AMOUNT = /^[0-9]+$/

/**
 * Whether the value of the stock of a salon is beyond what a number of the
 * report holds exactly: the whole amounts of its categories, summed
 * exactly. No category is more than the sum, so the sum alone decides. A
 * value that is not a whole amount is not counted: the read mapper refuses
 * it as stored data it cannot read.
 */
export const valueBeyondNumber = (
  categories: DbInventoryValueCategory[],
): boolean =>
  categories
    .filter(({ value }) => WHOLE_AMOUNT.test(value))
    .reduce((sum, { value }) => sum + BigInt(value), 0n) > MOST_EXACT
