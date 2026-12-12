import { type SQL, type SQLWrapper, sql } from 'drizzle-orm'

/**
 * A text compared by its code points (`COLLATE "C"`: PostgreSQL compares the
 * bytes of UTF-8, whose order is that of the code points). A list that is
 * ordered by a text is in the same order wherever it runs: the collation of
 * a column is the one its database was created with, which a deployment
 * chooses, and a language's collation puts `A10` between `a-1` and `a2`,
 * where the code points put it first. A keyset of such a list compares
 * both sides by it, or a page would start at another place than the order.
 */
export const byCodePoint = (text: SQLWrapper): SQL => sql`${text} collate "C"`
