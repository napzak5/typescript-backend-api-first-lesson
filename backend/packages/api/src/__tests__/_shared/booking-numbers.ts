import type { Database } from '@beauty-salon-backend/infrastructure'
import { sql } from 'drizzle-orm'

/**
 * Gives the first `times` bookings the database is asked to write the
 * number of a booking that is stored already, as if the issuer had drawn
 * that number again: a trigger of the test's database rewrites the number
 * before the unique index is consulted. Returns how many bookings the
 * database has been asked to write since.
 */
export const takeBookingNumbers = async (
  db: Database,
  times: number,
): Promise<() => Promise<number>> => {
  await db.execute(sql`create sequence booking_number_attempts`)
  await db.execute(
    sql.raw(`create function taken_booking_number() returns trigger language plpgsql as $$
      begin
        if nextval('booking_number_attempts') <= ${times} then
          new."bookingNumber" := (select "bookingNumber" from bookings order by id limit 1);
        end if;
        return new;
      end $$`),
  )
  await db.execute(
    sql`create trigger taken_booking_number before insert on bookings for each row execute function taken_booking_number()`,
  )

  return async () => {
    const [row] = await db.execute<{ attempts: string; called: boolean }>(
      sql`select last_value::text as attempts, is_called as called from booking_number_attempts`,
    )
    return row?.called === true ? Number(row.attempts) : 0
  }
}
