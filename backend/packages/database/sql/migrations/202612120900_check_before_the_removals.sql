-- ====================================================================
-- Migration: 202612120900_check_before_the_removals.sql
-- Date: 2026-12-12 09:00
-- Purpose: Find, before the migrations of this release change anything,
--          every row they cannot take (#622). The migration changes
--          nothing.
--
--          The migrations from 202612121000 to 202612121600 are applied
--          each in a transaction of its own. Were a row found by the one
--          that stops on it, the migrations before it would be applied
--          already, the version that ran before could not run on the
--          schema they leave, and the rows would have to be corrected
--          while the system is down. This migration runs before them,
--          counts every such row and fails once, with a line for each
--          kind it found and what to do with it: nothing has been
--          changed then, and the version before can be started again.
--
--          It stops on:
--          - what 202612121100_payments_received_only.sql stops on: a
--            payment that is pending, processing or failed, and a sale
--            whose payment status is failed;
--          - what 202612121200_account_status_without_inactive_and_suspended.sql
--            stops on: an account that is inactive or suspended, one
--            that has the status deleted without the time it was deleted
--            at or the time without the status, and the account of a
--            staff member that is unverified;
--          - a value, in a column that a migration of the release drops,
--            that neither the API of the version before nor its seed
--            wrote, so that nothing written by hand is dropped without a
--            word:
--            - bookings.cancellationFee above 0: a cancellation wrote 0,
--              and so did the seed on its cancelled bookings;
--            - bookings.pointsUsed and pointsEarned other than null and
--              0: the API wrote null, and the seed too since #160 (the
--              seed of the versions before wrote 84 earned on its
--              completed bookings, which was made up);
--            - booking_status_histories.metadata other than null and the
--              JSON null: every change of a status wrote null, and the
--              seed too since #160 (the seed of the versions before wrote
--              how a booking was confirmed or completed, made up as well);
--            - on a payment that was received, processorTransactionId,
--              and processorResponse and metadata other than null and the
--              JSON null: no version wrote them;
--            - on a payment that was received, processedAt a millisecond
--              or more away from createdAt: the API wrote the two from
--              one reading of the clock, and the versions before #402
--              from two readings within one statement, a microsecond or
--              so apart, unless the database was descheduled between
--              them;
--            - inventory.reservedStock other than 0: the API wrote 0, and
--              the seed too since #208 (the seed of the versions before
--              reserved 2 of a row, which was made up), and nothing
--              changed it (availableStock is currentStock less
--              reservedStock, by inventory_stock, so it holds nothing
--              else);
--            - reviews.isVerified false: the API and the seed wrote true
--              on every review, each of a completed booking of its
--              customer.
--          It does not look at errorCode, errorMessage and failedAt:
--          payment_transactions_failure_of_failed, which every database
--          has had since 202611160900_payment_transaction_rules.sql
--          created it and checked the rows there were, keeps them null on
--          a payment that did not fail, and a payment that failed is
--          stopped on above. It does not stop on bookings.reminderSent
--          and reminderSentAt: no version sent a reminder, and what the
--          seed wrote on its completed bookings (true, and the day
--          before) was made up. Nor on a session without an address,
--          which 202612121600 deletes: that signs it out, and its user
--          signs in again.
--
--          This migration is recorded as applied once it passes, and a
--          row written after it (when a migration after it failed, and
--          the version before was started again) is not looked at here
--          again. So each migration of the release checks again what it
--          stops on, and fails with nothing changed: 202612121000,
--          202612121100, 202612121300 and 202612121400 before they change
--          anything, by the conditions of this one and with its hints,
--          and 202612121200 its accounts by the same conditions. No
--          database is migrated past such a row, and with this one
--          first, an upgrade no longer stops half-way at them. The API is
--          stopped before the migrations are applied
--          (docs/release-workflow.md), so no row is written between this
--          check and them.
--
--          On a database created from setup.sql the columns and the
--          values of enums it asks about are gone: a column is looked at
--          only where it is there, and the statuses are compared as text,
--          so the migration finds nothing there.
-- Idempotent: it changes nothing.
-- ====================================================================

DO $$
DECLARE
    present text[];
    found text[] := '{}';
    todo text[] := '{}';
    counted bigint;
BEGIN
    SELECT coalesce(array_agg(table_name || '.' || column_name), '{}')
    INTO present
    FROM information_schema.columns
    WHERE table_schema = 'public';

    -- 202612121000_bookings_without_unused_columns_and_drafts.sql
    IF 'bookings.cancellationFee' = ANY (present) THEN
        SELECT count(*) INTO counted
        FROM bookings
        WHERE "cancellationFee" > 0;
        IF counted > 0 THEN
            found := found || format(
                '%s booking(s) have a cancellation fee above 0', counted
            );
            todo := todo || 'A cancellation fee: a fee the salon took is '
                'recorded as a sale of the cancelled booking. Record it so, '
                'then set the fee to 0.'::text;
        END IF;
    END IF;

    IF 'bookings.pointsUsed' = ANY (present) THEN
        SELECT count(*) INTO counted
        FROM bookings
        WHERE coalesce("pointsUsed", 0) <> 0
           OR coalesce("pointsEarned", 0) <> 0;
        IF counted > 0 THEN
            found := found || format(
                '%s booking(s) have points used or earned', counted
            );
            todo := todo || 'Points on a booking: points are recorded in '
                'the ledger of points of the customer, with the sale they '
                'were used or earned on. Record them there, then set '
                'pointsUsed and pointsEarned to null. Points that the seed '
                'of a version before #160 (2026-11-15) wrote are made up: '
                'set them to null, or create the development database '
                'again (pnpm db:fresh, then pnpm db:seed).'::text;
        END IF;
    END IF;

    IF 'booking_status_histories.metadata' = ANY (present) THEN
        SELECT count(*) INTO counted
        FROM booking_status_histories
        WHERE metadata IS NOT NULL AND metadata <> 'null'::jsonb;
        IF counted > 0 THEN
            found := found || format(
                '%s change(s) of the status of a booking have metadata',
                counted
            );
            todo := todo || 'The metadata of a change of a status: nothing '
                'reads it. Keep what is to be kept outside the database, '
                'then set it to null. Metadata that the seed of a version '
                'before #160 (2026-11-15) wrote is made up: set it to null, '
                'or create the development database again (pnpm db:fresh, '
                'then pnpm db:seed).'::text;
        END IF;
    END IF;

    -- 202612121100_payments_received_only.sql
    SELECT count(*) INTO counted
    FROM payment_transactions
    WHERE status::text NOT IN ('completed', 'refunded', 'partial_refund');
    IF counted > 0 THEN
        found := found || format(
            '%s payment transaction(s) are pending, processing or failed',
            counted
        );
        todo := todo || 'A payment that is pending, processing or failed: '
            'a payment records money that was received. Delete the '
            'payments that were not received. Give one that was received '
            'the status it has, its createdAt as its processedAt, and null '
            'as its processorTransactionId, processorResponse and '
            'metadata: the migrations stop on a payment that was received '
            'at another moment than it was recorded at, or with what a '
            'processor answered.'::text;
    END IF;

    SELECT count(*) INTO counted
    FROM sales
    WHERE "paymentStatus"::text = 'failed';
    IF counted > 0 THEN
        found := found || format(
            '%s sale(s) have the payment status failed', counted
        );
        todo := todo || 'A sale whose payment status is failed: the payment '
            'status of a sale follows from its payments. Set it to what '
            'they say.'::text;
    END IF;

    IF 'payment_transactions.processorTransactionId' = ANY (present) THEN
        SELECT count(*) INTO counted
        FROM payment_transactions
        WHERE status::text IN ('completed', 'refunded', 'partial_refund')
          AND (
              "processorTransactionId" IS NOT NULL
              OR (
                  "processorResponse" IS NOT NULL
                  AND "processorResponse" <> 'null'::jsonb
              )
              OR (metadata IS NOT NULL AND metadata <> 'null'::jsonb)
          );
        IF counted > 0 THEN
            found := found || format(
                '%s payment transaction(s) that were received have what a '
                'payment processor answered, or metadata', counted
            );
            todo := todo || 'What a processor answered on a payment that '
                'was received, and its metadata: no processor is connected, '
                'and nothing reads them. Keep what is to be kept outside the '
                'database, then set processorTransactionId, '
                'processorResponse and metadata to null.'::text;
        END IF;
    END IF;

    IF 'payment_transactions.processedAt' = ANY (present) THEN
        SELECT count(*) INTO counted
        FROM payment_transactions
        WHERE status::text IN ('completed', 'refunded', 'partial_refund')
          AND abs(extract(epoch FROM "processedAt" - "createdAt")) >= 0.001;
        IF counted > 0 THEN
            found := found || format(
                '%s payment transaction(s) were received at another moment '
                'than they were recorded at', counted
            );
            todo := todo || 'A payment received at another moment than it '
                'was recorded at: a payment keeps one moment, createdAt. '
                'Decide which of the two it keeps, and set processedAt and '
                'createdAt to it. The API of a version before #402 '
                '(2026-11-21) read the clock twice for a payment, and the '
                'two readings are a millisecond or more apart where the '
                'database was descheduled between them: setting processedAt '
                'to createdAt loses nothing then.'::text;
        END IF;
    END IF;

    -- 202612121200_account_status_without_inactive_and_suspended.sql
    SELECT count(*) INTO counted
    FROM users
    WHERE status::text IN ('inactive', 'suspended');
    IF counted > 0 THEN
        found := found || format(
            '%s account(s) are inactive or suspended', counted
        );
        todo := todo || 'An account that is inactive or suspended: give it '
            'the status it is to have (locked, with lockedUntil null, keeps '
            'it from signing in until an administrator unlocks it).'::text;
    END IF;

    SELECT count(*) INTO counted
    FROM users
    WHERE (status::text = 'deleted') <> ("deletedAt" IS NOT NULL);
    IF counted > 0 THEN
        found := found || format(
            '%s account(s) have the status deleted without the time they '
            'were deleted at, or the time without the status', counted
        );
        todo := todo || 'An account deleted without the time, or with the '
            'time and not deleted: give it the status deleted and the time, '
            'or neither.'::text;
    END IF;

    SELECT count(*) INTO counted
    FROM users
    WHERE "staffId" IS NOT NULL AND status::text = 'unverified';
    IF counted > 0 THEN
        found := found || format(
            '%s account(s) of staff members are unverified', counted
        );
        todo := todo || 'The account of a staff member that is unverified: '
            'make it active, or take it from its staff member.'::text;
    END IF;

    -- 202612121300_inventory_without_reservations.sql
    IF 'inventory.reservedStock' = ANY (present) THEN
        SELECT count(*) INTO counted
        FROM inventory
        WHERE "reservedStock" <> 0;
        IF counted > 0 THEN
            found := found || format(
                '%s stock row(s) reserve some of their stock', counted
            );
            todo := todo || 'A reservation of stock: nothing reserves or '
                'releases stock any more. Decide what it stood for (record '
                'an adjustment of the stock, or nothing), then set '
                'reservedStock to 0 and availableStock to currentStock. A '
                'reservation that the seed of a version before #208 '
                '(2026-11-17) wrote is made up: set it so, or create the '
                'development database again (pnpm db:fresh, then pnpm '
                'db:seed).'::text;
        END IF;
    END IF;

    -- 202612121400_reviews_without_is_verified.sql
    IF 'reviews.isVerified' = ANY (present) THEN
        SELECT count(*) INTO counted
        FROM reviews
        WHERE NOT "isVerified";
        IF counted > 0 THEN
            found := found || format(
                '%s review(s) are not marked verified', counted
            );
            todo := todo || 'A review that is not marked verified: the API '
                'took a review only of a completed booking of its customer, '
                'and marked every one. Mark verified a review of such a '
                'visit. Remove any other through the API of the version '
                'before while it runs (DELETE /api/v1/reviews/{id}): that '
                'counts the rating and the review count of its salon again. '
                'A review deleted in SQL leaves them as they were; set them '
                'then from the reviews that are left (rating: the average '
                'overallRating rounded to two decimals, null without '
                'reviews; reviewCount: how many there are).'::text;
        END IF;
    END IF;

    IF cardinality(found) > 0 THEN
        RAISE EXCEPTION E'%\n- %',
            'The migrations of this release cannot take these rows, and '
            'nothing has been changed:',
            array_to_string(found, E'\n- ')
            USING HINT = 'Correct each kind, and apply the migrations '
                || E'again.\n- ' || array_to_string(todo, E'\n- ');
    END IF;
END $$;
