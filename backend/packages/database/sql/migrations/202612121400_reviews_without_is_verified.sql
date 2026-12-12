-- ====================================================================
-- Migration: 202612121400_reviews_without_is_verified.sql
-- Date: 2026-12-12 14:00
-- Purpose: reviews.isVerified goes with what it holds (#622). A review
--          is accepted only for a completed booking of its customer, so
--          every review the API takes is of a visit, and the flag was
--          true on every one of them, as the API and the seed wrote it:
--          it told nothing, and a search for the reviews without it
--          found none. A review without the flag was marked so by hand.
--          202612120900_check_before_the_removals.sql stops on it before
--          any migration of the release changes the database, and the
--          migration stops on it too, before it changes anything, by the
--          same condition and with the same hint: the check is recorded
--          as applied once it passes, and does not see a row written
--          after it. The rating and the review count of a salon are
--          stored, and counted again by the API when a review is
--          removed: the hint says how a review is removed without
--          leaving them as they were.
--
--          The migration holds reviews from its first statement on, so
--          what the count finds stays true until the column is dropped.
--
--          The version before this one reads and writes the column and
--          fails on the schema the migration leaves: the API is stopped,
--          the migrations applied and the new version started, and the
--          version before runs again only on the backup taken before
--          (docs/release-workflow.md).
-- Idempotent: the column is dropped once.
-- ====================================================================

DO $$
DECLARE
    present text[];
    found text[] := '{}';
    todo text[] := '{}';
    counted bigint;
BEGIN
    LOCK TABLE reviews IN ACCESS EXCLUSIVE MODE;

    -- What 202612120900_check_before_the_removals.sql stops on, as it
    -- stops on it.
    SELECT coalesce(array_agg(table_name || '.' || column_name), '{}')
    INTO present
    FROM information_schema.columns
    WHERE table_schema = 'public';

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
            'This migration cannot take these rows, and has changed '
            'nothing:',
            array_to_string(found, E'\n- ')
            USING HINT = 'Correct each kind, and apply the migrations '
                || E'again.\n- ' || array_to_string(todo, E'\n- ');
    END IF;

    ALTER TABLE reviews DROP COLUMN IF EXISTS "isVerified";
END $$;
