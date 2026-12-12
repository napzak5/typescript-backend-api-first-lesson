-- ====================================================================
-- Migration: 202612121600_sessions_always_with_an_address.sql
-- Date: 2026-12-12 16:00
-- Purpose: sessions."ipAddress" becomes NOT NULL (#622). A session is
--          started by a login, and the API answers a request whose
--          address the server does not know (its connection closed
--          before anything read the address) before any handler runs:
--          every login records the address it came from, and the API
--          would describe a null that never comes. "userAgent" stays
--          nullable: a request need not send the header.
--
--          A session without an address is deleted, and that signs it
--          out: its access and refresh tokens stop working, as after a
--          logout, and its user signs in again. The version before this
--          one could start such a session: its rate limit let a request
--          through whose address the server did not know, and the login
--          stored null.
--
--          The migration holds sessions from its first statement on.
--          Otherwise a refresh of a session it has just deleted would
--          wait for the deletion while it holds the table, and the
--          migration, to change the column, would wait for the refresh:
--          a deadlock. A request that waits for the migration holds
--          nothing the migration needs.
--
--          On this schema a login of the version before that has no
--          address fails; the API is stopped while the migrations of the
--          release are applied (docs/release-workflow.md).
-- Idempotent: once the column is NOT NULL, no session lacks an
--          address, and SET NOT NULL changes nothing.
-- ====================================================================

DO $$
BEGIN
    LOCK TABLE sessions IN ACCESS EXCLUSIVE MODE;

    DELETE FROM sessions WHERE "ipAddress" IS NULL;

    ALTER TABLE sessions ALTER COLUMN "ipAddress" SET NOT NULL;
END $$;
