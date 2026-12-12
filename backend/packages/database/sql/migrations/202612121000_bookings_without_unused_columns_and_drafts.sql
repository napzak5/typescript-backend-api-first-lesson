-- ====================================================================
-- Migration: 202612121000_bookings_without_unused_columns_and_drafts.sql
-- Date: 2026-12-12 10:00
-- Purpose: Take out of the bookings what no operation writes, so that
--          the API shows nothing that is always the same (#622).
--
--          - bookings.pointsUsed and bookings.pointsEarned: points are
--            recorded on the sale and in the ledger of points, never on
--            the booking. The API wrote null in them, and the seed too
--            since #160.
--          - bookings.reminderSent and bookings.reminderSentAt: no
--            version sent a reminder. Every booking the API entered has
--            false and null in them; the seed wrote true and the day
--            before on its completed bookings, which was made up, and
--            goes with the rest.
--          - bookings.cancellationFee: nothing decides what a
--            cancellation costs. A cancellation wrote 0, and so did the
--            seed; every other booking has null. A fee the salon takes
--            is recorded as a sale of the cancelled booking.
--          - booking_status_histories.metadata: a jsonb column without a
--            defined structure, written null with every change of a
--            status and by the seed since #160, and read by nothing.
--          202612120900_check_before_the_removals.sql stops on a value
--          in them that the API did not write (a fee above 0, points
--          other than 0, metadata other than the JSON null), the points
--          and the metadata that the seed made up before #160 among
--          them, and the migration stops on it too, before it changes
--          anything, by the same conditions and with the same hints: the
--          check is recorded as applied once it passes, and does not see
--          a row written after it. So the columns go with values that
--          tell nothing.
--          The CHECK constraints on the amounts of a booking and on what
--          only a cancelled booking has named some of them, and are
--          created again without them.
--
--          - draft leaves booking_status: no operation makes a draft,
--            and nothing leads to one. A booking in draft, which only a
--            row written by hand can be, becomes pending, in the
--            bookings and in their history: pending is the status of a
--            booking that the salon has not confirmed yet, which is what
--            a draft was. The two occupy the time of their staff
--            members, and are confirmed, rescheduled and cancelled
--            alike. Two rules were not alike, and the booking follows
--            the rules of pending from now on: a draft could not be
--            recorded as a no-show, and was refused as the record a
--            point transaction earns points on or uses them for; a
--            pending booking can be both. "updatedAt" stays: nobody
--            changed the booking. PostgreSQL cannot take a value out of
--            an enum, so the type is created again with the other values
--            in their order, and the CHECK constraints that compare the
--            status with a value are created again with it.
--          - A row of the history records a change of the status, and
--            the CHECK constraint booking_status_histories_changes_status
--            keeps it so from now on: every row whose two statuses are
--            the same is deleted, whoever wrote it. Once draft is
--            pending, the rows of a draft (draft to pending, pending to
--            draft, draft to draft) are such rows, and so is a row
--            written by hand that records a status again (confirmed to
--            confirmed, with a reason or not). No operation writes such
--            a row, and no operation reads the history, so the API
--            showed none of them. The row of the creation, which has no
--            status before, stays.
--
--          The migration holds bookings and booking_status_histories
--          from its first statement on, in that order: the order in
--          which a request that changes a booking holds them (the
--          booking, then the row of its history). A request that waits
--          for the migration then holds nothing the migration needs, what
--          the counts find stays true until the columns are dropped, and
--          no booking becomes a draft between the rewrite and the change
--          of the type.
--
--          The version before this one reads and writes these columns
--          and fails on the schema the migration leaves: the API is
--          stopped, the migrations applied and the new version started,
--          and the version before runs again only on the backup taken
--          before (docs/release-workflow.md).
-- Idempotent: each step is skipped once it has been applied.
-- ====================================================================

DO $$
DECLARE
    present text[];
    found text[] := '{}';
    todo text[] := '{}';
    counted bigint;
BEGIN
    LOCK TABLE bookings, booking_status_histories IN ACCESS EXCLUSIVE MODE;

    -- What 202612120900_check_before_the_removals.sql stops on, as it
    -- stops on it.
    SELECT coalesce(array_agg(table_name || '.' || column_name), '{}')
    INTO present
    FROM information_schema.columns
    WHERE table_schema = 'public';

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

    IF cardinality(found) > 0 THEN
        RAISE EXCEPTION E'%\n- %',
            'This migration cannot take these rows, and has changed '
            'nothing:',
            array_to_string(found, E'\n- ')
            USING HINT = 'Correct each kind, and apply the migrations '
                || E'again.\n- ' || array_to_string(todo, E'\n- ');
    END IF;

    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public'
          AND table_name = 'bookings'
          AND column_name IN (
              'pointsUsed', 'pointsEarned', 'reminderSent', 'reminderSentAt',
              'cancellationFee'
          )
    ) THEN
        ALTER TABLE bookings
            DROP CONSTRAINT IF EXISTS bookings_amounts_not_negative,
            DROP CONSTRAINT IF EXISTS bookings_cancellation_only_when_cancelled,
            DROP COLUMN IF EXISTS "pointsUsed",
            DROP COLUMN IF EXISTS "pointsEarned",
            DROP COLUMN IF EXISTS "reminderSent",
            DROP COLUMN IF EXISTS "reminderSentAt",
            DROP COLUMN IF EXISTS "cancellationFee";
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conrelid = 'bookings'::regclass
          AND conname = 'bookings_amounts_not_negative'
    ) THEN
        ALTER TABLE bookings
            ADD CONSTRAINT bookings_amounts_not_negative
            CHECK (
                subtotal >= 0
                AND "discountAmount" >= 0
                AND "taxAmount" >= 0
                AND "totalAmount" >= 0
                AND ("depositAmount" IS NULL OR "depositAmount" >= 0)
            );
    END IF;

    ALTER TABLE booking_status_histories DROP COLUMN IF EXISTS metadata;

    IF EXISTS (
        SELECT 1 FROM pg_enum e
        JOIN pg_type t ON t.oid = e.enumtypid
        JOIN pg_namespace n ON n.oid = t.typnamespace
        WHERE n.nspname = 'public'
          AND t.typname = 'booking_status'
          AND e.enumlabel = 'draft'
    ) THEN
        -- Created again below, once the rows that change no status are
        -- gone.
        IF EXISTS (
            SELECT 1 FROM pg_constraint
            WHERE conrelid = 'booking_status_histories'::regclass
              AND conname = 'booking_status_histories_changes_status'
        ) THEN
            ALTER TABLE booking_status_histories
                DROP CONSTRAINT booking_status_histories_changes_status;
        END IF;

        UPDATE bookings SET status = 'pending' WHERE status::text = 'draft';
        UPDATE booking_status_histories
        SET "fromStatus" = 'pending'
        WHERE "fromStatus"::text = 'draft';
        UPDATE booking_status_histories
        SET "toStatus" = 'pending'
        WHERE "toStatus"::text = 'draft';

        IF EXISTS (
            SELECT 1 FROM pg_constraint
            WHERE conrelid = 'bookings'::regclass
              AND conname = 'bookings_cancellation_only_when_cancelled'
        ) THEN
            ALTER TABLE bookings
                DROP CONSTRAINT bookings_cancellation_only_when_cancelled;
        END IF;
        ALTER TABLE bookings
            DROP CONSTRAINT bookings_cancelled_has_time,
            DROP CONSTRAINT bookings_completed_has_time,
            DROP CONSTRAINT bookings_in_progress_has_start,
            ALTER COLUMN status DROP DEFAULT;

        ALTER TYPE booking_status RENAME TO booking_status_with_draft;
        CREATE TYPE booking_status AS ENUM (
            'pending',
            'confirmed',
            'in_progress',
            'completed',
            'cancelled',
            'no_show'
        );
        ALTER TABLE bookings
            ALTER COLUMN status TYPE booking_status
                USING status::text::booking_status,
            ALTER COLUMN status SET DEFAULT 'pending';
        ALTER TABLE booking_status_histories
            ALTER COLUMN "fromStatus" TYPE booking_status
                USING "fromStatus"::text::booking_status,
            ALTER COLUMN "toStatus" TYPE booking_status
                USING "toStatus"::text::booking_status;
        DROP TYPE booking_status_with_draft;

        ALTER TABLE bookings
            ADD CONSTRAINT bookings_cancelled_has_time
            CHECK ((status = 'cancelled') = ("cancelledAt" IS NOT NULL)),
            ADD CONSTRAINT bookings_completed_has_time
            CHECK ((status = 'completed') = ("completedAt" IS NOT NULL)),
            ADD CONSTRAINT bookings_in_progress_has_start
            CHECK (status <> 'in_progress' OR "actualStartTime" IS NOT NULL);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conrelid = 'booking_status_histories'::regclass
          AND conname = 'booking_status_histories_changes_status'
    ) THEN
        DELETE FROM booking_status_histories
        WHERE "fromStatus" = "toStatus";

        ALTER TABLE booking_status_histories
            ADD CONSTRAINT booking_status_histories_changes_status
            CHECK ("fromStatus" IS DISTINCT FROM "toStatus");
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conrelid = 'bookings'::regclass
          AND conname = 'bookings_cancellation_only_when_cancelled'
    ) THEN
        ALTER TABLE bookings
            ADD CONSTRAINT bookings_cancellation_only_when_cancelled
            CHECK (
                status = 'cancelled'
                OR ("cancelledBy" IS NULL AND "cancellationReason" IS NULL)
            );
    END IF;
END $$;
