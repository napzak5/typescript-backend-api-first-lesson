-- ====================================================================
-- Migration: 202612121300_inventory_without_reservations.sql
-- Date: 2026-12-12 13:00
-- Purpose: Take the reservation out of the stock rows (#622). No
--          operation reserves stock or releases a reservation: every
--          row the API wrote reserves 0, and what is available is what
--          there is.
--
--          - inventory.reservedStock goes with what it holds: the API
--            wrote 0 in it, and the seed too since #208. A row that
--            reserved some, which only the seed of a version before #208
--            (2 of a row, made up) or a row written by hand can have, is
--            stopped on: what the reservation stood for is decided first.
--            202612120900_check_before_the_removals.sql stops on it
--            before any migration of the release changes the database,
--            and the migration stops on it too, before it changes
--            anything, by the same condition and with the same hint: the
--            check is recorded as applied once it passes, and does not
--            see a row written after it.
--          - inventory.availableStock, which was what there is less what
--            is reserved, goes with it: it would be currentStock again.
--          - The CHECK constraint inventory_stock named both. It is
--            created again for what is left of it: the stock of a row is
--            not negative.
--
--          The migration holds inventory from its first statement on,
--          so what the count finds stays true until the columns are
--          dropped.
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
    LOCK TABLE inventory IN ACCESS EXCLUSIVE MODE;

    -- What 202612120900_check_before_the_removals.sql stops on, as it
    -- stops on it.
    SELECT coalesce(array_agg(table_name || '.' || column_name), '{}')
    INTO present
    FROM information_schema.columns
    WHERE table_schema = 'public';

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
          AND table_name = 'inventory'
          AND column_name IN ('reservedStock', 'availableStock')
    ) THEN
        ALTER TABLE inventory
            DROP CONSTRAINT IF EXISTS inventory_stock,
            DROP COLUMN IF EXISTS "reservedStock",
            DROP COLUMN IF EXISTS "availableStock";
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conrelid = 'inventory'::regclass
          AND conname = 'inventory_stock'
    ) THEN
        ALTER TABLE inventory
            ADD CONSTRAINT inventory_stock
            CHECK ("currentStock" >= 0);
    END IF;
END $$;
