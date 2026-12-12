-- ====================================================================
-- Migration: 202612121200_account_status_without_inactive_and_suspended.sql
-- Date: 2026-12-12 12:00
-- Purpose: inactive and suspended leave account_status (#622). No
--          operation sets an account to either, and nothing lifts them,
--          so the API would describe two statuses that never come.
--          active, unverified, locked and deleted stay.
--
--          PostgreSQL cannot take a value out of an enum, so the type is
--          created again with the other values in their order.
--
--          Accounts that have one of the two are not changed: only a
--          row written by hand has one, and nothing says what it was
--          meant to stop (the issued tokens of a locked account still
--          work, those of a suspended one did not). The migration fails
--          and names how many there are; each has to be given the status
--          it is to have first. locked, with lockedUntil null, keeps an
--          account from signing in until an administrator unlocks it.
--
--          Two CHECK constraints hold the statuses to the rules that
--          the code keeps, so that an account the API shows has one of
--          the statuses its model describes (UserResponse and
--          StaffAccountResponse show only some of them):
--          - users_deleted_has_time: an account has the status deleted
--            exactly when it has the time it was deleted at. The erasure
--            of a customer writes the two together, and nothing else
--            writes either. Every account that is read is one without
--            that time, so none shows deleted.
--          - users_staff_not_unverified: an account that names a staff
--            member is not unverified. The acceptance of an invitation
--            makes the account of the staff member active, and an
--            account that joins a staff member is signed in, which an
--            unverified account cannot be; no account becomes unverified
--            again.
--          Accounts that break one of them are not changed either:
--          nothing says which of the two columns is wrong. The migration
--          fails and names how many there are.
--
--          202612120900_check_before_the_removals.sql finds every such
--          account before any migration of the release changes the
--          database, all kinds in one run, so an upgrade does not stop
--          here half-way; the checks stay, so that no database is
--          migrated past such an account.
--
--          The migration holds users from its first statement on, so
--          that what the counts find stays true until the table is
--          changed.
--
--          The version before this one writes neither value and keeps
--          both rules; the API is stopped all the same while the
--          migrations of the release are applied, as the others need
--          (docs/release-workflow.md).
-- Idempotent: the type is created again only while it has the values,
--          and each constraint is added once.
-- ====================================================================

DO $$
DECLARE
    stopped bigint;
    broken bigint;
BEGIN
    LOCK TABLE users IN ACCESS EXCLUSIVE MODE;

    IF EXISTS (
        SELECT 1 FROM pg_enum e
        JOIN pg_type t ON t.oid = e.enumtypid
        JOIN pg_namespace n ON n.oid = t.typnamespace
        WHERE n.nspname = 'public'
          AND t.typname = 'account_status'
          AND e.enumlabel IN ('inactive', 'suspended')
    ) THEN
        SELECT count(*) INTO stopped
        FROM users
        WHERE status::text IN ('inactive', 'suspended');
        IF stopped > 0 THEN
            RAISE EXCEPTION
                '% account(s) are inactive or suspended', stopped
                USING HINT = 'Give each account the status it is to have '
                    '(locked, with lockedUntil null, keeps it from signing '
                    'in until an administrator unlocks it), and apply the '
                    'migration again.';
        END IF;

        ALTER TABLE users ALTER COLUMN status DROP DEFAULT;
        ALTER TYPE account_status RENAME TO account_status_with_inactive;
        CREATE TYPE account_status AS ENUM (
            'active',
            'unverified',
            'locked',
            'deleted'
        );
        ALTER TABLE users
            ALTER COLUMN status TYPE account_status
                USING status::text::account_status,
            ALTER COLUMN status SET DEFAULT 'active';
        DROP TYPE account_status_with_inactive;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conrelid = 'users'::regclass
          AND conname = 'users_deleted_has_time'
    ) THEN
        SELECT count(*) INTO broken
        FROM users
        WHERE (status = 'deleted') <> ("deletedAt" IS NOT NULL);
        IF broken > 0 THEN
            RAISE EXCEPTION
                '% account(s) have the status deleted without the time '
                'they were deleted at, or the time without the status',
                broken
                USING HINT = 'Give each the status deleted and the time, '
                    'or neither, and apply the migration again.';
        END IF;

        ALTER TABLE users
            ADD CONSTRAINT users_deleted_has_time
            CHECK ((status = 'deleted') = ("deletedAt" IS NOT NULL));
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conrelid = 'users'::regclass
          AND conname = 'users_staff_not_unverified'
    ) THEN
        SELECT count(*) INTO broken
        FROM users
        WHERE "staffId" IS NOT NULL AND status = 'unverified';
        IF broken > 0 THEN
            RAISE EXCEPTION
                '% account(s) of staff members are unverified', broken
                USING HINT = 'Make each active, or take it from its staff '
                    'member, and apply the migration again.';
        END IF;

        ALTER TABLE users
            ADD CONSTRAINT users_staff_not_unverified
            CHECK ("staffId" IS NULL OR status <> 'unverified');
    END IF;
END $$;
