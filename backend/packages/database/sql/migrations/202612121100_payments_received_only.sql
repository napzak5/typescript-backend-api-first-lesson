-- ====================================================================
-- Migration: 202612121100_payments_received_only.sql
-- Date: 2026-12-12 11:00
-- Purpose: Let the table of payments say what a payment is: the record
--          of money the till received, refunded later in full or in
--          part (#622). No payment processor is connected, and a
--          payment that did not go through is not recorded.
--
--          - payment_transactions.status is completed, refunded or
--            partial_refund, by a CHECK constraint. The status keeps the
--            type payment_status, which the payment status of a sale has
--            too: the status of a sale follows from those of its
--            payments, in the same words. (The role of the account of a
--            staff member is limited the same way: it keeps the type of
--            every role, and users_staff_needs_salon_role limits it.)
--          - processedAt, when the money was received, goes with the
--            CHECK constraint that tied it to the statuses that were
--            received. A payment is recorded as it is received, and the
--            API wrote processedAt and createdAt from one reading of the
--            clock: the moment of the record, createdAt, is the moment
--            the money was received.
--          - processorTransactionId, processorResponse, errorCode,
--            errorMessage, failedAt and metadata go with what they hold:
--            what a processor answered, and why a payment failed, which
--            no operation writes and no response shows a second value
--            of. The CHECK constraint on the failure columns goes with
--            them.
--          - failed leaves payment_status: neither a payment nor a sale
--            has it. PostgreSQL cannot take a value out of an enum, so
--            the type is created again with the other values in their
--            order, and the CHECK constraints that compare a status with
--            a value are created again with it.
--
--          Rows that do not fit are not repaired. No operation writes a
--          payment that is pending, processing or failed, nor a sale
--          whose payment status is failed: such a row was written by
--          hand, and nothing says whether money was received or what the
--          sale is owed. A sale whose payment status is failed is not
--          worked out again from its payments either: what a row written
--          by hand should say is not the migration's to guess. Nor is a
--          value that no version wrote dropped without a word: a
--          payment that was received with what a processor answered or
--          metadata (other than the JSON null), or with a processedAt a
--          millisecond or more away from createdAt. errorCode,
--          errorMessage and failedAt are not looked at:
--          payment_transactions_failure_of_failed, which every database
--          has had since 202611160900_payment_transaction_rules.sql,
--          keeps them null on a payment that did not fail.
--
--          The migration fails on such rows before it changes anything,
--          names how many there are of each kind and what to do with
--          them; they have to be corrected first.
--          202612120900_check_before_the_removals.sql finds them by the
--          same conditions, with the same hints, before any migration of
--          the release changes the database, so an upgrade does not stop
--          here half-way. The check stays here: the one before is
--          recorded as applied once it passes, and does not see a row
--          written after it, and no database is migrated past such a
--          row.
--
--          The migration holds sales and payment_transactions from its
--          first statement on, in that order: the order in which every
--          writer of a sale and of its payments holds them (the sale
--          first, then its payments). A payment that waits for the
--          migration then holds nothing the migration needs, and what
--          the counts below find stays true until the tables are
--          changed.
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
    LOCK TABLE sales, payment_transactions IN ACCESS EXCLUSIVE MODE;

    -- What 202612120900_check_before_the_removals.sql stops on, as it
    -- stops on it.
    SELECT coalesce(array_agg(table_name || '.' || column_name), '{}')
    INTO present
    FROM information_schema.columns
    WHERE table_schema = 'public';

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

    IF cardinality(found) > 0 THEN
        RAISE EXCEPTION E'%\n- %',
            'This migration cannot take these rows, and has changed '
            'nothing:',
            array_to_string(found, E'\n- ')
            USING HINT = 'Correct each kind, and apply the migrations '
                || E'again.\n- ' || array_to_string(todo, E'\n- ');
    END IF;

    ALTER TABLE payment_transactions
        DROP COLUMN IF EXISTS "processorTransactionId",
        DROP COLUMN IF EXISTS "processorResponse",
        DROP COLUMN IF EXISTS "errorCode",
        DROP COLUMN IF EXISTS "errorMessage",
        DROP COLUMN IF EXISTS "failedAt",
        DROP COLUMN IF EXISTS metadata,
        DROP CONSTRAINT IF EXISTS payment_transactions_received_has_time,
        DROP COLUMN IF EXISTS "processedAt";

    IF EXISTS (
        SELECT 1 FROM pg_enum e
        JOIN pg_type t ON t.oid = e.enumtypid
        JOIN pg_namespace n ON n.oid = t.typnamespace
        WHERE n.nspname = 'public'
          AND t.typname = 'payment_status'
          AND e.enumlabel = 'failed'
    ) THEN
        ALTER TABLE payment_transactions
            DROP CONSTRAINT payment_transactions_refund_amount,
            DROP CONSTRAINT payment_transactions_refund_of_refunded;
        ALTER TABLE sales ALTER COLUMN "paymentStatus" DROP DEFAULT;

        ALTER TYPE payment_status RENAME TO payment_status_with_failed;
        CREATE TYPE payment_status AS ENUM (
            'pending',
            'processing',
            'completed',
            'refunded',
            'partial_refund'
        );
        ALTER TABLE sales
            ALTER COLUMN "paymentStatus" TYPE payment_status
                USING "paymentStatus"::text::payment_status,
            ALTER COLUMN "paymentStatus" SET DEFAULT 'pending';
        ALTER TABLE payment_transactions
            ALTER COLUMN status TYPE payment_status
                USING status::text::payment_status;
        DROP TYPE payment_status_with_failed;

        ALTER TABLE payment_transactions
            ADD CONSTRAINT payment_transactions_refund_of_refunded
            CHECK (
                ((status IN ('refunded', 'partial_refund'))
                    = ("refundedAt" IS NOT NULL))
                AND ((status IN ('refunded', 'partial_refund'))
                    = ("refundAmount" IS NOT NULL))
                AND (
                    status IN ('refunded', 'partial_refund')
                    OR "refundReason" IS NULL
                )
            ),
            ADD CONSTRAINT payment_transactions_refund_amount
            CHECK (
                (status <> 'refunded' OR "refundAmount" = amount)
                AND (
                    status <> 'partial_refund'
                    OR ("refundAmount" >= 1 AND "refundAmount" < amount)
                )
            );
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conrelid = 'payment_transactions'::regclass
          AND conname = 'payment_transactions_status_received'
    ) THEN
        ALTER TABLE payment_transactions
            ADD CONSTRAINT payment_transactions_status_received
            CHECK (status IN ('completed', 'refunded', 'partial_refund'));
    END IF;
END $$;
