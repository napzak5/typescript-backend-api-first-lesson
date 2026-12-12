# Beauty Salon Reservation System

A type-safe beauty salon reservation system built with TypeScript, TypeSpec API-First development, and Clean Architecture principles.

Salons, their staff and their customers work in three web applications on one
HTTP API: the portal, where customers find a salon, book, review their visits
and keep their profile; the admin application, where the members of a salon
and the operator of the platform keep the ledgers (bookings, sales, customers,
staff, the menu, the stock and the rest); and the dashboard, with the sales
reports of a salon. The
[API reference](https://napzak5.github.io/typescript-backend-api-first-lesson/)
shows every operation and model of the API, and the document of each domain
says its rules and why ([docs/README.md](docs/README.md)).

## 📋 Table of Contents

- [Architecture](#-architecture)
- [Quick Start](#-quick-start)
- [Project Structure](#-project-structure)
- [Development](#-development)
- [Operating the API Server](#-operating-the-api-server)
- [Testing](#-testing)
- [Documentation](#-documentation)
- [Key Technologies](#-key-technologies)

## 🧱 Architecture

This project follows Clean Architecture principles with API-First development using TypeSpec for type generation.

### Core Principles

1. **API-First Development**: TypeSpec → OpenAPI → TypeScript types
2. **Clean Architecture**: Business logic isolated from infrastructure
3. **Type Safety**: Sum types and exhaustive pattern matching with ts-pattern
4. **Exception-Free**: Result types for error handling
5. **Testability**: Integration testing with testcontainers

The parts, the direction of the dependencies, how the types are made and the
path of a request are drawn in
[docs/architecture-overview.md](docs/architecture-overview.md).

## 🚀 Quick Start

### Prerequisites

- Node.js 26.13.1 (`.node-version`)
- pnpm 12.21.0 (`package.json#packageManager`)
- PostgreSQL 18, either through Docker (`make infra-up`) or any instance that
  `DATABASE_URL` in `.env.localhost` points to
- An SMTP server for the mails the backend sends. `make infra-up` starts
  Mailpit, which catches them, and the `SMTP_*` variables in `.env.localhost`
  point to it
- An S3-compatible object storage for the files of the attachments.
  `make infra-up` starts SeaweedFS with a bucket, and the `STORAGE_*`
  variables in `.env.localhost` point to it

### Installation

```bash
pnpm install       # Install dependencies and the pre-commit hook
make infra-up      # Start PostgreSQL, Mailpit (the local mail catcher) and SeaweedFS (the local file storage) in Docker
pnpm db:fresh      # Create the schema from sql/setup.sql
pnpm db:seed       # Insert sample data, including accounts to sign in with (optional)
pnpm dev           # Backend on :3000, frontend apps on :3001-3003
```

Generated files are checked in, so `pnpm generate` is only needed after a
TypeSpec change. `make help` lists every Makefile target.

Registration (`POST /api/v1/auth/register`) creates customer accounts only,
and such an account can sign in once the link in the mail it was sent has
been confirmed; locally that mail is shown by Mailpit at
<http://localhost:8025>. The accounts of owners, managers and staff are created
by inviting a staff member of a salon's ledger, who accepts the invitation
through a link sent by mail; no operation creates the account of an
administrator. Locally the seed provides accounts of every role.
Every seeded account has the same password, which is published in the
repository
(`SEED_PASSWORD` in `backend/packages/database/src/seeds/seed-data/users.ts`,
which also lists the accounts with their addresses and roles);
`pnpm db:seed` therefore refuses to run when `NODE_ENV` is `production`.

## 📁 Project Structure

```
.
├── specs/           # The API contract in TypeSpec, and the OpenAPI document generated from it
├── backend/         # The server (apps/server) and its packages: domain, infrastructure, api, database, generated, config, testing, utility
├── frontend/        # The three applications (apps/), their shared packages (packages/) and the browser tests (e2e/)
├── shared-config/   # Shared TypeScript configuration, the build of the packages, Biome plugins
├── shared-i18n/     # The languages (English, Japanese), how one is chosen, how a value is written in each, and the messages
├── scripts/         # Repository scripts (run with node)
└── docs/            # The documents: the architecture, the workflows and the requirements of the domains
```

What each package holds is listed in [CLAUDE.md](CLAUDE.md).

## 🔧 Development

### Type Generation Pipeline

The contract is written in TypeSpec (`specs/`). `pnpm generate` (or
`pnpm generate:watch` while editing) compiles it to OpenAPI and generates the
frontend API client and the backend types from it; the generated files are
committed with the TypeSpec change, and `pnpm check:generated` fails in CI
when they drift. The skill
[api-contract](.claude/skills/api-contract/SKILL.md) says how the contract is
written.

The OpenAPI document is published as a page, the
[API reference](https://napzak5.github.io/typescript-backend-api-first-lesson/):
the rules every operation shares, and every operation and model of the
contract with what the contract says about it. A push to `main` that changes
`specs/` publishes it to GitHub Pages, and `pnpm build:api-reference` builds
it locally (`specs/dist/api-reference/index.html`).

### Database Workflow

The database is the source of truth for the Drizzle schema. A change of a
table is a SQL migration in `backend/packages/database/sql/migrations/`,
applied with `pnpm db:migrate`, followed by `pnpm db:introspect` and
`pnpm db:generate-sql`; the migration and the regenerated files are committed
together. The skill [database-schema](.claude/skills/database-schema/SKILL.md)
has the rules.

`pnpm db:migrate` is the one command for every database and safe to run on
each deployment. It creates an empty database from `sql/setup.sql`, which
already contains every migration; on any other database it applies the
migrations that are missing, in the order of their names and each in its own
transaction. What has been applied is recorded in
`migration_history.applied_migrations`, and concurrent runs wait for each
other. A migration that has been applied anywhere is never edited: write a new
one.

### API ↔ Database Consistency

API property names, nullability and enum values follow the database columns.
`pnpm check:api-db` compares the generated OpenAPI document with the Drizzle
schema and fails in CI on any difference; the rules it reads are in
`backend/packages/database/src/scripts/api-consistency-rules.ts`.

### Available Scripts

```bash
# Development
pnpm dev                     # Backend and every frontend app in watch mode
pnpm dev:backend             # Backend only, reloading on source changes
pnpm dev:watch:admin-app     # Admin app with its packages in watch mode
pnpm dev:watch:portal-app    # Portal app with its packages in watch mode
pnpm dev:watch:dashboard-app # Dashboard app with its packages in watch mode
pnpm generate                # TypeSpec → OpenAPI → backend types + API client
pnpm generate:watch          # Regenerate on every TypeSpec change
pnpm --filter @beauty-salon-frontend/ui run storybook  # Component catalogue on :6006

# Building
pnpm build                   # Production build of every package
pnpm build:dev               # Also build:test, build:stg, build:prod
pnpm build:backend           # Backend only
pnpm build:frontend          # Frontend packages and apps
pnpm build:api-reference     # The page of the API reference (specs/dist/api-reference/index.html)
pnpm start:backend           # Run the built backend
pnpm preview:frontend        # Serve the built frontend apps

# Testing
pnpm test                    # Unit tests
pnpm test:integration        # Tests against PostgreSQL, an SMTP server and an object storage, backend and frontend (see Testing)
pnpm test:coverage           # Unit and integration tests of every package, and their coverage together (see Testing)
pnpm test:e2e                # Browser tests of the built frontend applications against the real API (see Testing)
pnpm test:e2e:install        # The browser of those tests, once

# Code Quality
pnpm lint                    # Biome lint
pnpm format:check            # Check formatting (Biome and TypeSpec)
pnpm format:fix              # Apply formatting, import sorting and safe fixes
pnpm typecheck               # Type check (run a build first)
pnpm knip                    # Unused files, exports and dependencies
pnpm check:generated         # Generated files match the TypeSpec
pnpm check:db-schema         # schema.ts and setup.sql match the database
pnpm check:api-db            # API models agree with the database schema
make ci-check                # The CI checks, in the same order (all but check:db-schema)

# Database
pnpm db:fresh                # Drop everything and recreate the schema
pnpm db:migrate              # Create the schema or apply the missing migrations
pnpm db:seed                 # Insert sample data into a database without data (--reset: empty it first; --if-empty: skip one with data); not in production
pnpm db:truncate             # Delete all rows, keep the schema
pnpm db:introspect           # Regenerate schema.ts from the database
pnpm db:generate-sql         # Regenerate sql/setup.sql from schema.ts

# Maintenance
pnpm clean                   # Remove build outputs
pnpm fresh                   # Remove build outputs and node_modules, reinstall
pnpm update:check            # List dependencies with newer releases
```

## 🚦 Operating the API Server

### Configuration

The server reads its configuration from environment variables. The file
`.env.<NODE_ENV>` (or `.env` when it exists) fills in what the process
environment does not set, so a deployment sets the variables directly and
needs no file. Every variable below is required; the server validates all of
them at start-up and exits with the list of what is missing or malformed.

| Variable | Meaning |
|----------|---------|
| `NODE_ENV` | `production`, `staging`, `development`, `test` or `localhost` |
| `HOST`, `PORT` | Address and port to listen on. The files for a developer's machine (`.env.localhost`, `.env.development`, `.env.test`) listen on `127.0.0.1`, this machine only; the files given to a container listen on `0.0.0.0` |
| `TRUST_PROXY_HOPS` | Reverse proxies in front of the server (0 = clients connect directly). The rate limit counts by client address, which is only right when this matches the deployment |
| `DATABASE_URL` | `postgres://` connection URL |
| `DATABASE_POOL_MAX` | Largest number of pooled connections |
| `DATABASE_CONNECTION_TIMEOUT` | Connection timeout in milliseconds |
| `CORS_ORIGIN` | Comma-separated origins allowed to call the API from a browser |
| `CORS_CREDENTIALS`, `CORS_MAX_AGE` | Whether credentials are allowed; preflight cache time in seconds |
| `RATE_LIMIT_WINDOW_MS`, `RATE_LIMIT_MAX_REQUESTS` | Requests allowed per client address in each window (counted per server instance) |
| `SMTP_HOST`, `SMTP_PORT` | Host and port of the SMTP server that carries the mails |
| `SMTP_TLS` | How the SMTP connection is encrypted: `implicit` (TLS from the start, port 465), `starttls` (upgraded with STARTTLS, port 587; no mail is sent to a server that does not offer it) or `none` (plain text, for a local mail catcher) |
| `SMTP_USER`, `SMTP_PASSWORD` | Credentials for the SMTP server; the server always signs in |
| `MAIL_FROM` | Sender of every mail: an address, or `Name <address>` |
| `PUBLIC_APP_URL` | Origin of the web application that the links in mails point at |
| `TWO_FACTOR_ENCRYPTION_KEY` | Key under which the secrets of authenticator apps (two-factor authentication) are encrypted in the database: 32 characters or more, random and kept secret. Changing it makes every stored secret unusable: the codes of the authenticator apps are no longer accepted |
| `STORAGE_ENDPOINT` | Origin at which the server reaches the S3-compatible object storage that holds the files of the attachments |
| `STORAGE_PUBLIC_ENDPOINT` | Origin at which a browser reaches the same storage: the signed upload and download URLs name it. It differs from `STORAGE_ENDPOINT` only when the server reaches the storage by a name of its own network |
| `STORAGE_REGION`, `STORAGE_BUCKET` | Region the URLs are signed for, and the bucket of the files, which must exist: the server does not create it |
| `STORAGE_ACCESS_KEY_ID`, `STORAGE_SECRET_ACCESS_KEY` | Credentials for the storage; the URLs are signed with the secret, so it is kept secret |
| `LOG_LEVEL` | `fatal`, `error`, `warn`, `info`, `debug`, `trace` or `silent` |
| `LOG_FORMAT` | `json` (one object per line) or `pretty` (for a terminal) |

When `NODE_ENV` is `staging` or `production`, the server also refuses to
start with `SMTP_TLS=none` or with a `PUBLIC_APP_URL` that does not start with
`https://`: the mails carry tokens. Nor does it start with a
`STORAGE_ENDPOINT` or a `STORAGE_PUBLIC_ENDPOINT` that does not start with
`https://`: the files are those of customers, and their URLs carry
signatures. The server does not connect to the storage when it starts, so a
storage that is down or set up wrongly shows as 500 responses of the
attachment routes, not as a failed start. The accepted values of every
variable are in [docs/env-configuration.md](docs/env-configuration.md), how
mail is sent is in [docs/email.md](docs/email.md), and how the files are kept
is in [docs/attachments.md](docs/attachments.md).

### Logs and Request IDs

The server writes structured logs (pino) to standard output: one line per
request with method, URL, status and duration, and one line for every
failure with its cause. The line of a request that was authenticated also
names the signed-in user (`userId`), which tells afterwards who did what.
Request headers and bodies, and the values bound to
a failed SQL statement, are never logged. Every mail leaves one line,
`Mail delivered` or `Failed to deliver mail`, with the English subject of the
message and the language it was written in, and without its recipient or
text.

Every request has an ID: the caller's `X-Request-Id` if it sent one,
otherwise a new UUID. The ID is on every log line of the request, in the
`X-Request-Id` response header, and in the body as `meta.correlationId`
(or `correlationId` of an error), so a reported error leads straight to its
log lines.

### Errors

Every error response is RFC 9457 problem details (`application/problem+json`),
including the ones raised before a route runs: unknown route (404), malformed JSON (400), a body that
is not JSON (415) or over 100 kB (413), too many requests (429) and
unexpected failures (500, without internal details). A request without a
valid access token to an operation that needs one is answered with 401 and a
`WWW-Authenticate: Bearer` header, and a signed-in user who lacks the
permission with 403. The probes below are the one exception: a probe that
fails answers 503 with its own body.

An error is told in English or in Japanese: the `title` and the `detail` of
the problem follow the `Accept-Language` header of the request (English
without it), and `Content-Language` names the language of the answer. The
screens ask in the language of the page. See [docs/i18n.md](docs/i18n.md).

### Probes and Shutdown

| Endpoint | Purpose |
|----------|---------|
| `GET /api/system/alive` | Liveness: the process answers |
| `GET /api/system/ready` | Readiness: 200 while the database answers, otherwise 503 with `{ "ready": false, "reason": "database" }` |
| `GET /api/system/health` | The same check with details per dependency |

The probes are not rate limited and not written to the request log. On
`SIGTERM` or `SIGINT` the server stops accepting connections, lets requests
in flight finish (for up to 10 seconds), waits for the mails that are still
being delivered, closes the database connections and exits with status 0. It
does not start at all when the database is unreachable. The SMTP server is
not checked, at start-up or by the probes: the server connects to it only
when a mail goes out, and a mail that cannot be delivered is logged and
dropped.

## 🧪 Testing

- **Unit tests** (`pnpm test`): pure logic, no external services (Vitest)
- **Integration tests** (`pnpm test:integration`): the HTTP API, the
  server's start-up and shutdown, and the migration runner against a real
  PostgreSQL, with a database of its own for every test. They start a
  PostgreSQL container through testcontainers, or use an existing instance
  when `TEST_DATABASE_URL` is set (its user needs the right to create
  databases):

  ```bash
  TEST_DATABASE_URL=postgres://<user>:<password>@localhost:5432/<database> pnpm test:integration
  ```

  The integration tests of the infrastructure package send mail to a Mailpit
  container and files to a SeaweedFS container, which they also start through
  testcontainers, so the full run needs Docker. The integration tests of the
  frontend (`*.integration.test.tsx`) call the production API, on a copy of a
  database with the seed data.
- **Coverage** (`pnpm test:coverage`): the unit and the integration tests of
  every package run together, and their coverage is measured over both
  (Vitest's v8 provider). Every package is at 100%, and a run that covers
  less fails. In CI the job Coverage writes a comment on the pull request,
  with every package and what changed since the last run on `main`, and a
  pull request whose run of that job did not pass cannot be merged
- **Browser tests** (`pnpm test:e2e`): Playwright drives Chromium on the three
  frontend applications as they are built, which call the production API on
  a PostgreSQL with the seed data (`TEST_DATABASE_URL`, or a container). The
  tests are in `frontend/e2e`. Install the browser once, and again after an
  update of Playwright:

  ```bash
  pnpm test:e2e:install
  ```

How a test is written is in the skills
[backend-testing](.claude/skills/backend-testing/SKILL.md) and
[frontend-testing](.claude/skills/frontend-testing/SKILL.md).

## 📚 Documentation

- [CLAUDE.md](CLAUDE.md): the conventions every change follows
- [docs/README.md](docs/README.md): the index of the documents
- [docs/architecture-overview.md](docs/architecture-overview.md): the parts of the system and how they fit
- [docs/development-workflow.md](docs/development-workflow.md): set-up, the daily loop, the checks before a commit
- [API reference](https://napzak5.github.io/typescript-backend-api-first-lesson/): every operation and model of the contract, as a page
- [AGENTS.md](AGENTS.md): instructions and roles for AI coding agents
- The skills under [.claude/skills/](.claude/skills/) say how to work in each area

## 🔑 Key Technologies

### Backend
- **TypeScript** - Type-safe JavaScript
- **TypeSpec** - API-first type generation
- **Express** - Web framework
- **Drizzle ORM** - Type-safe database access
- **PostgreSQL** - Relational database
- **ts-pattern** - Pattern matching
- **Zod** - Runtime validation
- **pino** - Structured logging
- **nodemailer** - Mail over SMTP
- **Vitest**, **testcontainers** - Unit and integration testing
- **Playwright** - Browser tests
- **Biome**, **knip** - Lint, format, unused-code detection

### Frontend
- **React** - UI framework
- **Vite** - Build tool
- **TanStack Query** - Data fetching
- **orval** - API client generated from the OpenAPI document
- **CSS Modules** - Styling, over design tokens, with CSS Grid for layout
- **Storybook** - Component catalogue; the component tests render its stories
- **axe-core** - Accessibility checks in the tests
