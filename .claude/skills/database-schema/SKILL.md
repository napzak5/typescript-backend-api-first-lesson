---
name: database-schema
description: "How the PostgreSQL schema is changed: the order of the work from a SQL migration to the generated files and the checks, the rules a migration follows, how a column and its constraints appear in the API, and what each database command does. Use it before writing a migration, changing a table, a column, a constraint or an index, or running a `pnpm db:*` command."
---

# Database Schema

The database is the source: a table changes through a SQL migration alone, and
the Drizzle schema, its relations and `sql/setup.sql` are generated from it.
The rules are in `CLAUDE.md` ("Database Workflow", "DB-Driven Models",
"API-DB Consistency Rules"); this skill says how to work within them. Paths
are below `backend/packages/database/`.

## Order of the work

```mermaid
flowchart TD
    migration["A migration in sql/migrations/"] --> migrate["pnpm db:migrate"]
    migrate --> introspect["pnpm db:introspect: schema.ts, relations.ts"]
    introspect --> generateSql["pnpm db:generate-sql: sql/setup.sql"]
    generateSql --> shown{"Does the API show the change?"}
    shown -->|"yes"| contract["TypeSpec, pnpm generate, the rule of the model"]
    contract --> checkApi["pnpm check:api-db"]
    checkApi --> commit(["One commit: the migration and every file it changed"])
    shown -->|"no"| commit
```

1. Write the migration. `pnpm db:migrate` applies it to the database of `DATABASE_URL`.
2. `pnpm db:introspect` writes `src/schema.ts` and `src/relations.ts` from that database; `pnpm db:generate-sql` writes `sql/setup.sql` from `schema.ts`.
3. Where the API shows the change, the contract follows the table: the models in `specs/`, `pnpm generate`, the rule of the model in `src/scripts/api-consistency-rules.ts`, then `pnpm check:api-db`. The layers of the backend follow the skill `backend-domain`.
4. Commit the migration with the three generated files, and the contract with its generated files. `pnpm check:db-schema` fails a commit whose generated files disagree (see the commands below).

These three files are generated and never edited. Their form is canonical
(`src/scripts/canonicalize-introspection.ts`), so regenerating an unchanged
schema gives no diff. drizzle-kit neither writes nor applies a migration here:
it only introspects (`db:introspect`) and exports (`db:generate-sql`).

## Writing a migration

- Name it `YYYYMMDDHHMM_description.sql`, the description in snake_case: migrations are applied in the order of their names. Open it with the header the others have: the name, the date, and the purpose with its reasons.
- Never edit one that has been applied anywhere: write a new one. To try one while writing it, `pnpm db:migrate <path>` runs the file without recording it (the path is relative to `backend/packages/database`).
- Make it change nothing on a schema that already has the change (`IF NOT EXISTS`, `IF EXISTS`, a look at `information_schema` or `pg_constraint` in a `DO` block): `src/scripts/__tests__/migrations.integration.test.ts` applies every migration to a database made from `setup.sql` and fails when the schema changes. When a new migration removes what an earlier one touches (a column, a value of an enum, a constraint), the earlier one gets such a guard for that step in the same change: it is the one edit an applied migration takes, and it changes nothing where the migration has run (`202611160200_bookings_rules.sql`).
- Columns are camelCase, so SQL quotes them (`"nameKana"`). Tables, enum types, constraints and indexes are snake_case: a constraint or a unique index is named after its table and what it keeps (`share_links_token_hash_unique`), another index `idx_<table>_…`.
- A nullable column has no default: NULL says there is no value, and a default would give a row that stated none a value of another meaning. A test of `migrations.integration.test.ts` fails on such a column.
- A `text[]` column is NOT NULL without a default, and every insert writes it: `pnpm db:introspect` (drizzle-kit) reads the default `'{}'::text[]` back as `['']`, an array of one empty string.
- A CHECK constraint is one expression of `AND`, `OR` and `NOT`, never `CASE`: `pnpm db:introspect` does not reproduce a CHECK with `CASE`, and `schema.ts` and `setup.sql` would then differ from the migrated database (`services_package_members` writes its cases with `OR`).
- A CHECK that compares a `varchar` column with a list of values casts the column to `text` first (`customers_gender_known`): without the cast PostgreSQL stores an expression that it writes differently once the database is made from `setup.sql`, and `pnpm check:db-schema` fails.
- Two tables never reference each other by foreign keys: the generated `schema.ts` names the referenced table in each, and TypeScript cannot type two tables that refer to each other (TS7022). `users.customerId` has the key and `customers.userId` none; the code that writes them keeps the two in one transaction. A reference of a table to itself is fine.
- A rule of one row is a CHECK constraint, and the request schema or the plan of the use case checks the same rule first: a broken rule is a validation error (400) or a conflict (409), a violated constraint a `database` error (500). A rule across rows or tables is a unique index, or is kept by the transaction that writes, under a lock.
- When a property leaves a model stored in a `jsonb` column, or is renamed, the same change has a migration that rewrites the stored values (`202611160500_business_hours_without_time_zone.sql`): the read mapper checks every stored value against the current model, and a row of the old shape no longer reads. Such a migration regenerates nothing.
- A migration that changes rows has its `describe` in `migrations.integration.test.ts`: what it does to the rows, and that a second run writes nothing.
- A migration deletes or drops nothing that somebody may have written by hand without saying so: it stops on a row it cannot take (a value in a column it drops that no version of the API and no seed wrote, a row a new constraint refuses), with the count of each kind and what to do with it in the `HINT`. What it does drop without stopping, and why that loses nothing, is in its header.
- Each migration is a transaction of its own, so one that stops leaves those before it applied. When migrations of one release stop on rows, a migration that changes nothing runs before the first of them and makes all their checks at once, in one error (`202612120900_check_before_the_removals.sql`): an upgrade then stops before anything changed. The migrations keep their own checks.
- A migration that removes or changes what the running version reads or writes (a column, a value of an enum) says in its header that the API is stopped before it is applied: the version before cannot run on the new schema, nor the new one on the old (`docs/release-workflow.md`).
- A migration that works on more than one table, or changes rows of a table before it alters it (a `DELETE` or an `UPDATE`, then an `ALTER TABLE`), takes its locks first, in the order the application takes them (`LOCK TABLE … IN ACCESS EXCLUSIVE MODE`): a statement that takes a weaker lock, or the lock of a second table, only when it gets there can deadlock with a request. Where that deadlock was real, a test holds a row in a transaction and sees the migration wait (`202612121100_payments_received_only.sql`, `202612121600_sessions_always_with_an_address.sql`). A migration whose first statement at its one table takes the strongest lock needs neither.
- No layer keeps the old shape alive: a column renamed or removed is changed in the contract, the schemas, the mappers, the tests and the frontend in the same change, and no mapper keeps an old name.

## How a column appears in the API

A property has the name of its column, and allows null where the column does.
The representation follows the type of the column:

- `numeric`: a number in TypeSpec (`float64`, `float32`) and a string in the row. The read mapper converts with `numericSchema` of `backend/packages/domain/src/mappers/read/columns.ts`, the write mapper with `String(value)`, and the request schema refuses more decimals than the column keeps, so that storing changes no value.
- `timestamp with time zone`: `utcDateTime`, read as ISO 8601 in UTC (`timestampSchema` of the same file). `createdAt` and `updatedAt` are written by the database, never by a request.
- `date` and `time`: `plainDate` and `string`, the same text on both sides (`YYYY-MM-DD`, `HH:mm:ss`), not converted.
- `jsonb`: a model of TypeSpec. It is stored as the request schema checked it, and read through `parseStored`: a stored value that does not match is a `database` error, never a validation error.
- An enum type: a TypeSpec enum (`…Type`) with exactly the values of the column. A property that takes some of them is in `narrowed` of its rule. For a model that shows rows, a CHECK constraint limits the rows to them; a request that takes only the values its operation may write needs none (`PurchaseOrderUpdateRequest.status`: the rows hold the other values too). A `varchar` that a CHECK limits to a list is an enum in the API, which the read mapper checks.
- `uuid`: an ID scalar of TypeSpec, a branded ID in the domain.
- A column with a default that a request writes is still required in a create request: the API does not lean on a default of the database.

Every model backed by a table has a rule in `src/scripts/api-consistency-rules.ts`,
which always names the columns the model leaves out (`omittedColumns`), and
where needed `narrowed`, `embedded`, `computed` and `nonNullable` (what each
means is at `ModelRule` in `src/scripts/api-consistency.ts`). The head of the
rules file says which models have a rule; a model without one still takes the
names and the nullability of its columns. `pnpm check:api-db` compares names,
nullability, optionality and enum values only. A type that disagrees fails
the mapper or the `satisfies` of the request schema at compile time. A length
or a range is compared by nothing: the column, the decorator of the contract
(`@maxLength`, `@minValue`, `@maxValue`) and the Zod schema are kept in step
by hand.

## The commands

Each runs from the root against `DATABASE_URL`, else the URL that `databaseUrlOf`
(`backend/packages/config/src/env-loader.ts`) puts together, with the env file
that `loadEnvFile` picks. A command is a module of `src/scripts/commands/`, and
`--help` says what it does without running it.

| Command | What its name does not say |
|---------|----------------------------|
| `pnpm db:migrate` | A database without tables in `public` is created from `sql/setup.sql`, and every migration is recorded as applied. Any other gets the migrations it lacks, each in its own transaction, and stops at the first that fails: it then says which were applied before it, which failed, and what the database said (the message, its `DETAIL` and its `HINT`), and ends with status 1. The history is in the schema `migration_history`, which reset, truncate and introspection leave alone. Safe on every deployment and from several processes at once |
| `pnpm db:fresh` | Drops every table and enum type and the history, then creates the schema from `setup.sql` (`db:reset`, then `db:setup`). Every row is lost; it seeds nothing |
| `pnpm db:seed` | Refuses a database that has salons, unless `--reset` (empty every table first) or `--if-empty` (leave it as it is). Refuses when `NODE_ENV=production`: every seeded account has the published `SEED_PASSWORD` of `src/seeds/seed-data/users.ts` |
| `pnpm db:truncate` | Empties every table of `public`; the schema and the history stay |
| `pnpm db:introspect` | Reads a database at the latest schema |
| `pnpm db:generate-sql` | Reads `schema.ts` alone, no database |
| `pnpm check:api-db` | Reads the generated OpenAPI document and `schema.ts`, no database: run `pnpm generate` and `pnpm db:introspect` first. In CI (the quality job) and in `make ci-check` |
| `pnpm check:db-schema` | `db:fresh`, `db:introspect` and `db:generate-sql`, then fails when the three files differ from the commit. It recreates the database it points at, so it is left out of `make ci-check`: `make db-check` runs it, and CI in the integration test job. It cannot see a migration committed without its regenerated files, as it builds from `setup.sql`; `migrations.integration.test.ts` does |

To start on a new database:

```bash
pnpm db:migrate
pnpm db:seed --if-empty
```

A change of the rows the seed inserts changes the counts of
`src/seeds/__tests__/seed.integration.test.ts` (`SEEDED_ROWS`) too.
