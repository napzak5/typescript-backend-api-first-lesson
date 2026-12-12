# Development Guidelines

This document defines the core development principles and coding standards for the Beauty Salon Reservation System.

## 🏗️ Architecture

The system follows Clean Architecture with API-First development. See [docs/architecture-overview.md](docs/architecture-overview.md) for the parts of the system, as diagrams, and the reason of each principle.

### Key Principles

1. **API-First**: TypeSpec → OpenAPI → TypeScript types
2. **Clean Architecture**: Domain/UseCase/Infrastructure/API layers
3. **Type Safety**: Sum types with exhaustive pattern matching
4. **Exception-Free**: Result types for all error handling
5. **YAGNI**: No code "for the future"
6. **DB-Driven Design**: Database schemas are the source of truth for domain models
7. **Property Consistency**: API property names must match DB column names exactly
8. **Nullable Alignment**: API nullable types must match DB nullable constraints
9. **Branded Types**: Use branded types for all entity IDs for type safety
10. **Optional Constraints**: Optional fields only in Search and Update APIs

## 🔒 Type Safety Requirements

### Absolute Rules
- ❌ **NO** `any` types
- ❌ **NO** type assertions (`as`)
- ❌ **NO** type guards
- ❌ **NO** throwing exceptions
- ✅ **USE** Sum types for all state
- ✅ **USE** ts-pattern for exhaustive matching
- ✅ **USE** Result types for errors

The rules cover application code, backend and frontend, without exception.
The two `try`/`catch` of the backend are in `Result.fromPromise` and
`Result.fromThrowable`, which turn an exception of a library into a value.

`pnpm lint` enforces the four prohibitions: `any` and `!` everywhere, and
type assertions, type guards and `throw` in application code, through the
Biome plugins in `shared-config/biome/`. What is exempt, and what to write
instead of each, is in the skill
[type-safety](.claude/skills/type-safety/SKILL.md).

The database scripts (`backend/packages/database/src/scripts`), the seeds and
the tests are command-line programs and test code; there a thrown error that
ends the run with a non-zero status, and `console` output, are the expected
behaviour.

### TypeScript Configuration
```json
{
  "compilerOptions": {
    "strict": true,
    "noUncheckedIndexedAccess": true,
    "exactOptionalPropertyTypes": true,
    "noPropertyAccessFromIndexSignature": true
  }
}
```

The complete configuration is the tsconfig files of `shared-config`; the
skill [type-safety](.claude/skills/type-safety/SKILL.md) says what is not
obvious in them.

## 🎨 Sum Types & Pattern Matching

All state management uses discriminated unions (Sum types) with ts-pattern:

```typescript
// Result type (from @beauty-salon-backend/utility)
export type Result<T, E> =
  | { type: 'success'; data: T }
  | { type: 'error'; error: E }

// Domain error types (backend/packages/domain/src/shared/errors.ts)
// What an error tells a client is in every language (LocalizedText), and a string does not compile:
// the headline of a validation error (message), what an issue says (ValidationIssue.message), what
// an error is about (entity) and why the state does not allow an operation (the message of a conflict)
export type DomainError =
  | { type: 'validation'; message: LocalizedText; issues: ValidationIssue[] }
  | { type: 'unauthenticated'; reason: AuthenticationFailure }
  | { type: 'forbidden' }
  | { type: 'passwordRequired' }
  | { type: 'notFound'; entity: LocalizedText; id: string | null }
  | { type: 'alreadyExists'; entity: LocalizedText; field: string; value: string }
  | { type: 'conflict'; message: LocalizedText }
  | { type: 'database'; message: string; cause: unknown }
  | { type: 'storage'; message: string; cause: unknown }

// Exhaustive handling in API routes
match(result)
  .with({ type: 'success' }, ({ data }) => {
    res.status(201).json({ data, meta: responseMeta(req), links })
  })
  .with({ type: 'error' }, ({ error }) => sendProblem(req, res, error))
  .exhaustive()
```

Inside a function, a failed step is returned as it is:

```typescript
const found = await repository.findById(id)
if (found.type === 'error') {
  return found
}
```

The skill [type-safety](.claude/skills/type-safety/SKILL.md) names the code
to read for each pattern.

## 🎯 Implementation Standards

### Uniform Patterns
All implementations must follow standardized patterns for:
- Pagination
- Response formatting
- Error handling
- Date/time processing (date-fns)
- Query parameters
- Request validation (Zod v4 schemas typed against the generated API types)
- Authorization
- Logging
- ID validation

The rules of each are in the skill
[backend-domain](.claude/skills/backend-domain/SKILL.md); what a client
observes of them is the description of the service in the contract, the top
of the [API reference](https://napzak5.github.io/typescript-backend-api-first-lesson/).

## 🧪 Testing Requirements

### Minimum Coverage
- Unit tests for all domain logic
- Integration tests against a real PostgreSQL (`TEST_DATABASE_URL` when set, otherwise testcontainers)
- End-to-end coverage of the critical paths: the API integration tests drive the production app over HTTP, the server tests start the real server, and the browser tests (`pnpm test:e2e`) drive the built frontend applications against that app and a real PostgreSQL
- Frontend code that calls the API is tested against that production app on a real PostgreSQL with the seed data, without a stub (`*.integration.test.tsx`, through the test server of the backend)
- Minimum 5 error scenarios per endpoint
- Coverage is measured over the unit and the integration tests of a package together (`pnpm test:coverage`), and every package is at 100% of its statements, branches, functions and lines: a run that covers less fails, the job Coverage of CI tells a pull request every package with what changed since `main`, and a pull request whose run of that job did not pass cannot be merged

### Test Structure
A test arranges, acts and asserts, in that order, and its name is a sentence
that says what the code does. How a test is written, and which test is the
model to read, is the skill
[backend-testing](.claude/skills/backend-testing/SKILL.md) for the backend
and [frontend-testing](.claude/skills/frontend-testing/SKILL.md) for the
frontend.

## 📁 Package Structure

### Backend Packages
```
backend/
├── apps/server/          # Composition root: configuration, logger, start-up, shutdown
└── packages/
    ├── domain/           # Pure business logic
    ├── infrastructure/   # Database access, mail (SMTP), object storage (S3), password hashing, tokens, one-time passwords, logging
    ├── api/              # HTTP layer
    ├── database/         # DB schema, migrations, seeds
    ├── generated/        # Auto-generated API types
    ├── config/           # Configuration
    ├── testing/          # What the tests share: the PostgreSQL of the tests and a database for each test, the object storage
    └── utility/          # Result type and shared helpers
```

Every operation of the API contract is implemented, in every layer: the
contract specifies nothing that has no table and no code. What each area does
is said once, by the contract (the [API reference](https://napzak5.github.io/typescript-backend-api-first-lesson/))
and the requirement document of its domain ([docs/README.md](docs/README.md)).
This file does not repeat it.

Every domain has the same places: `domain/src/business-logic/<domain>/` (one
use case per file, the pure rules in `_shared/`), `domain/src/models/`,
`schemas/`, `mappers/` and `repositories/` (the contract of the repository),
`infrastructure/src/repositories/<domain>.repository.impl.ts` (its
implementation, which is I/O; what the implementations share is in
`repositories/_shared/`) and `api/src/routes/<domain>/` (one handler per
operation). The routers are mounted in `api/src/index.ts`. A test is in the
`__tests__` of the folder whose code it tests (`schemas/__tests__/`,
`mappers/__tests__/`, `business-logic/<domain>/__tests__/`, and the integration
tests of the endpoints in `api/src/routes/<domain>/__tests__/`), and what the
tests of more than one folder share is in `domain/src/__tests__/fixtures/` and
`api/src/__tests__/_shared/`.

Before changing a domain, read its contract (`specs/models/` and
`specs/operations/`: the rules of each property and each operation) and its
document under `docs/` (the rules across operations, their reasons, and what
is deliberately not there). What the layers of a domain do differently from
the reference, and why, is said by the comments at that code.

How a domain is built is the skill
[backend-domain](.claude/skills/backend-domain/SKILL.md), and where a fact is
written, once, is the skill
[requirements-docs](.claude/skills/requirements-docs/SKILL.md): the rule of
one property or one operation is in the contract, a rule every operation
shares in the description of the service (the top of the API reference), a
rule across the operations of a domain in its document, and why code is as it
is in a comment at that code.

### Frontend Packages
```
frontend/
├── apps/                 # portal-app, admin-app, dashboard-app: Vite and React single-page applications
├── e2e/                  # Browser tests (Playwright): the built applications against the real API and PostgreSQL
└── packages/
    ├── theme/            # Design tokens and the check of their contrast, typefaces, reset, the styles of every page, the check of the style rules
    ├── ui/               # Shared components (CSS Modules) and their Storybook, what a form was sent with and says, the hook that says a message in the language of the page, the choice of that language in the header, and the hook that tells a wide screen
    ├── testing/          # What the frontend tests share: matchers, the accessibility check, what jsdom lacks, the tools of the screen tests, the answers of the API a test makes up and what its stand-in for `fetch` was asked, the names of the seed data, the real API of the integration tests, what a test reads from its database and the failures it arranges there, what the browser keeps as a test plays it, and the check that a package writes its texts as messages
    ├── api-client/       # API client generated by orval, and the fetch function it calls
    ├── answers/          # How an answer of the API is read: why nothing came of a request, the values it refused, the pages of a list, the parts of the patterns, the sentences of a request that got nowhere, and an answer the contract does not have
    ├── fields/           # The rules of the values a form takes, in every application: days, names, addresses of mail, telephone numbers, lengths, choices, addresses of the web, a list written one entry a line, and the record of a customer
    ├── io/               # The session and the language of the page, which the browser keeps, and the files a page saves
    ├── session/          # The session of an application: who is signed in, the sign-in screen, the guard of the screens that need a session, the screens of the security of an account (its sessions, its password, two-factor authentication), and the salon of a member
    ├── app-frame/        # The start and the frame of an application: the query client and the router, the header with its links, the language of the document, the screen of an address that is none, and the application that is all behind a session, with the routes of the account screens of `session`
    ├── preferences/      # What a customer wishes for, which the portal and the admin application share: the form, and how it is shown
    ├── salon-screens/    # What the screens of a salon share in the admin and the dashboard applications: the table that goes on, the clock of a salon, the choice of a salon and the salon of an address, the start that sends a member to their salon, the notice that the data of another salon is not theirs, the period of a count, the days and the keyword of a search, and how an amount, a category and a payment method are named
    ├── config/           # Values of the environment
    └── brand/            # The names of the applications, their icons and the image of a shared link, and the Vite plugin that serves them and names them in the head of the page
```

A shared package sorts the modules of its `src` by what they are, and an
application those of each of its areas (`src/<area>/`), under the same names
everywhere: `api/` (the functions that call the API), `components/<name>/`
(what only shows), `hooks/`, `screens/` (what knows the API, the session or
the router) and `utils/` (pure functions, for the most part). A test is
beside the module it tests. A package whose modules are all of one kind
keeps them in `src/` (`fields`, `answers`, `theme`). `testing` sorts its
tools by what each is for (`setup/`, `stories/`, `accessibility/`,
`screens/`, `fixtures/`, `api/`), and a browser test is in the folder of its
application (`frontend/e2e/src/admin/`, `dashboard/`, `portal/`), beside
`applications/`, `layout/` and `support/`.

Styles are CSS Modules over the tokens of `theme`, layout is CSS Grid and
never flex, and a component is tested from its stories, with an accessibility
test for every story. The rules are two skills,
[frontend-ui](.claude/skills/frontend-ui/SKILL.md) and
[frontend-testing](.claude/skills/frontend-testing/SKILL.md): read them before
changing anything under `frontend/`. `pnpm test` fails on a broken style rule.

### Shared Packages
```
shared-config/            # @beauty-salon-shared/config: tsconfig files, the build of the packages, Biome plugins
shared-i18n/              # @beauty-salon-shared/i18n: the languages (en, ja), how one is chosen from Accept-Language, how a value is written in each, and the messages
```

A text that is told in more than one language is a message of
`shared-i18n/src/messages/<who says it>/` (`api/`, for what the API says;
`ui/`, for what the shared parts of the screens say: the components of
`ui`, the rules of `fields`, the reading of `answers`, the screens of
`session`, the frame of `app-frame`, the screens of a salon of
`salon-screens`, the preferences of `preferences`, the names of what the
record of a customer holds in `customers.ts`, which the portal and the
admin application say alike, and the words of the business in `terms.ts`:
the names of the values of the enums of the contract; `portal/`,
`dashboard/` and `admin/`, for what each of these applications says, a
file for each of its areas; `written.ts`, for how the catalogues write a
count, a list or sentences one after the other),
written in every language with `text({ en, ja })`: one that lacks a language
does not compile. The headline of a validation error and the message of a
rule, of a schema or of a use case, are such messages, in the file of their
domain (`messages/api/salon.ts`; `rules.ts` for the rules that domains
share). A schema gives one to Zod as one string (`asOneString`): a sentence
written as a string in a schema fails a test. A use case puts one into the
issue as it is (`message: ruleMessages.aSalon`): a string there does not
compile. What was not found, or is there already, is named with a message
of `entities.ts` (`DomainErrors.notFound(entityMessages.salon, id)`), and
the API layer makes the sentence in the language asked for: a name written
as a string does not compile. Why the state of something does not allow an
operation is a message of the file of its domain
(`DomainErrors.conflict(saleMessages.alreadyVoid)`), told as it is: a value
in it (a status, an ID) stands in every language as it is, and a string
does not compile. Read the skill [i18n](.claude/skills/i18n/SKILL.md) before
adding one; what is told in which language, and what in one language alone
(the log), is [docs/i18n.md](docs/i18n.md). A
mail is written in the language of the request that caused it: the handler
passes `languageAsked(req)` to the use case, and the subject and the body are
messages of `messages/api/mails.ts`.

A page has one language: the one its visitor chose with the choice in the
header of every application, else the one the browser is set to, else
Japanese (`languageStore` of `io`): every request says it to the API in
`Accept-Language`, and a component says a message in it with `useSay` of
`ui`. Every text of the screens is a message, and every application, and
every package that shows a text on a screen, has a test that fails on a text
written in Japanese in its source (`src/texts.test.ts`). A number, an amount, a day or a time is
written in every language by the formats of `@beauty-salon-shared/i18n/formats`,
and nowhere else. See "値の書き方" and "画面の言語" in
[docs/i18n.md](docs/i18n.md) and the skill frontend-ui.

### Namespace Convention
- Backend: `@beauty-salon-backend/*`
- Frontend: `@beauty-salon-frontend/*`
- Specs: `@beauty-salon/specs`
- Shared: `@beauty-salon-shared/*`

## 📝 TypeSpec Model Naming Convention

### Input Models (Request)
- Create: `XXXCreateRequest`
- Update: `XXXUpdateRequest`
- Delete: `XXXDeleteRequest`
- Bulk Create: `XXXBulkCreateRequest`
- Bulk Update: `XXXBulkUpdateRequest`
- Bulk Delete: `XXXBulkDeleteRequest`
- Get: `XXXGetRequest`
- Search/List: `XXXSearchRequest`

### Output Models (Response)
- All responses: `XXXResponse`

### Examples
```typespec
model CustomerCreateRequest { ... }     // Create customer input
model CustomerUpdateRequest { ... }     // Update customer input
model CustomerSearchRequest { ... }     // Search customers input
model CustomerResponse { ... }          // Customer response

model AuthLoginRequest { ... }          // Login input
model AuthLoginResponse { ... }         // Login response
```

## 🔄 Development Workflow

### Type Generation Pipeline
1. Define models in TypeSpec (`specs/`)
2. Run `pnpm generate` (OpenAPI → frontend API client → backend types)
3. Implement with generated types
4. Commit the generated files with the TypeSpec change (`pnpm check:generated` guards this in CI)

### Database Workflow
1. Write a SQL migration in `backend/packages/database/sql/migrations/` (`YYYYMMDDHHMM_description.sql`). Each one is applied once and recorded, so a migration that has been applied anywhere is never edited: write a new one (the one edit it takes is a guard that skips a step on a schema a later migration changed: the skill database-schema)
2. `pnpm db:migrate` → `pnpm db:introspect` → `pnpm db:generate-sql`
3. Commit `schema.ts`, `relations.ts` and `sql/setup.sql` (`pnpm check:db-schema` guards this in CI, and the integration tests fail when `setup.sql` lacks a migration)
4. Keep the API models in line with the tables (`pnpm check:api-db` guards this in CI)
5. A model that is stored in a `jsonb` column is checked whenever it is read. When a property leaves such a model or is renamed, the same change has a migration that rewrites the stored values (`202611160500_business_hours_without_time_zone.sql`); it regenerates nothing, and the migration tests say what it does to the rows

### Code Quality Checks
```bash
pnpm lint          # Biome lint
pnpm format:check  # Formatting (Biome and TypeSpec), read-only
pnpm format:fix    # Apply formatting, import sorting and safe fixes
pnpm typecheck     # Type checking (build first)
pnpm knip          # Unused files, exports and dependencies
pnpm check:api-db  # API models agree with the database schema
pnpm test          # Unit tests
pnpm test:coverage # Unit and integration tests, and their coverage (needs Docker)
make ci-check      # The CI checks, in the same order (all but check:db-schema)
```

## 🚀 Quick Commands

```bash
# Development
pnpm dev              # Backend (:3000) and frontend apps (:3001-3003) in watch mode
pnpm dev:backend      # Backend only, runs workspace packages from source
pnpm generate         # Generate all types
pnpm generate:watch   # Regenerate on every TypeSpec change

# Database
pnpm db:fresh         # Drop everything and recreate the schema from sql/setup.sql
pnpm db:migrate       # Create the schema from setup.sql, or apply the migrations not applied yet
pnpm db:seed          # Seed data with statistics, including accounts to sign in with;
                      # refuses to run when NODE_ENV=production
pnpm db:truncate      # Clear all table data
pnpm db:introspect    # Regenerate schema.ts and relations.ts from the DB
pnpm db:generate-sql  # Regenerate sql/setup.sql from schema.ts

# Testing
pnpm test             # Unit tests (*.test.ts)
pnpm test:integration # Tests against PostgreSQL, an SMTP server and an object storage (*.integration.test.ts),
                      # and the frontend tests that call the real API (*.integration.test.tsx)
                      # PostgreSQL: TEST_DATABASE_URL when set, otherwise testcontainers;
                      # SMTP and the storage: a Mailpit and a SeaweedFS container (testcontainers),
                      # so Docker is needed
pnpm test:coverage    # Unit and integration tests of every package in one run each, and their
                      # coverage together; a package fails below 100%
pnpm test:e2e         # Browser tests (frontend/e2e, *.e2e.test.ts): Playwright on the built frontend
                      # applications, the real API and PostgreSQL; builds the frontend packages first.
                      # `pnpm test:e2e:install` installs its browser, once

# Build
pnpm build            # Production build (same as build:prod)
pnpm build:dev        # Development build
pnpm build:test       # Test build
pnpm build:stg        # Staging build
pnpm build:prod       # Production build
pnpm build:api-reference  # The page of the API reference, from the checked-in OpenAPI document
                          # (specs/dist/api-reference/index.html)

# CI/CD Local Testing
make ci-check             # Run the CI checks locally (all but the schema check)
make db-check             # The schema check: recreates the database it is pointed at
make ci-check-dockerfile  # Test all Docker builds locally before pushing

# Images (GitHub Actions, .github/workflows/publish-images.yml)
# Push to main     → After the CI checks pass, builds the staging images and pushes them to GitHub Container Registry
# Manual trigger   → The same for the chosen environment (staging or production), without the checks
# Rolling an image out, and running pnpm db:migrate first, is not automated

# API reference (GitHub Actions, .github/workflows/api-reference.yml)
# Push to main that changes specs/ → Builds the page and publishes it to GitHub Pages:
#   https://napzak5.github.io/typescript-backend-api-first-lesson/
```

## 📚 Documentation References

The index of the documents is [docs/README.md](docs/README.md).

### The System
- [Architecture Overview](docs/architecture-overview.md)
- [API reference](https://napzak5.github.io/typescript-backend-api-first-lesson/): the contract as a page, with the rules every operation shares
- [Screens](docs/screens.md)

### Requirements of the Domains
- [Authentication and Authorization](docs/authentication.md)
- [Salons](docs/salons.md)
- [Service Menu](docs/service-menu.md)
- [Customer Ledger](docs/customers.md)
- [Staff Ledger](docs/staff.md)
- [Booking Ledger](docs/bookings.md)
- [Sales Ledger](docs/sales.md)
- [Payments](docs/payments.md)
- [Sales Reports](docs/sales-reports.md)
- [Points](docs/points.md)
- [Reviews](docs/reviews.md)
- [Products](docs/products.md)
- [Inventory](docs/inventory.md)
- [Purchase Orders](docs/purchase-orders.md)
- [Inventory Alerts](docs/inventory-alerts.md)
- [Treatments](docs/treatments.md)
- [Medical Charts](docs/medical-charts.md)
- [Attachments](docs/attachments.md)
- [Email](docs/email.md)
- [Languages](docs/i18n.md)

### How to Work (Skills)
- [Requirement Documents](.claude/skills/requirements-docs/SKILL.md): where a fact is written, the texts of the contract, the document of a domain
- [API Contract](.claude/skills/api-contract/SKILL.md): models and operations in TypeSpec, the generated types
- [Database Schema](.claude/skills/database-schema/SKILL.md): migrations, the generated schema, the check of the API against the tables
- [Backend Domain](.claude/skills/backend-domain/SKILL.md): the layers of a domain and the flow of a use case
- [Type Safety](.claude/skills/type-safety/SKILL.md): what to write instead of `any`, an assertion, a type guard and a `throw`
- [Backend Testing](.claude/skills/backend-testing/SKILL.md)
- [i18n](.claude/skills/i18n/SKILL.md): a text told in more than one language
- [Frontend UI](.claude/skills/frontend-ui/SKILL.md), [Frontend API](.claude/skills/frontend-api/SKILL.md) and [Frontend Testing](.claude/skills/frontend-testing/SKILL.md)

### Development
- [Development Workflow](docs/development-workflow.md)
- [Environment Configuration](docs/env-configuration.md)
- [Release Workflow](docs/release-workflow.md)
- [Multi-Agent Collaboration](docs/multi-agent-collaboration-framework.md)

## 📖 Reference Implementation (Salon Domain)

The salon domain is the reference for all other domains: every operation in
`specs/operations/salon-operations.tsp` is implemented, and nothing else is
specified. The service categories (`service-category`) are the reference for
data that belongs to a salon.

Read it top down, in the places every domain has (Package Structure, above):
the table in `backend/packages/database/src/schema.ts`; in the domain package
`models/salon.ts`, `schemas/salon.schema.ts`, `mappers/write/salon.mapper.ts`,
`mappers/read/salon.mapper.ts`, `repositories/salon.repository.ts` and
`business-logic/salon/`; `infrastructure/src/repositories/salon.repository.impl.ts`;
`api/src/routes/salon/` and the wiring in `api/src/index.ts`; and the
composition root, `backend/apps/server/src/` (the only code that reads the
environment or ends the process).

The flow of a use case (authorize, validate, write mapper, repository, read
mapper), the rules that decide a design (validation, authorization, lists,
repositories, handlers, errors, logging, configuration, data that belongs to a
salon) and what the other domains do differently, each with the domain to
read, are the skill [backend-domain](.claude/skills/backend-domain/SKILL.md).
Read it before changing a domain; the comments at the code say why the code
is as it is.

## ⚠️ Important Notes

### TypeSpec Enum Naming
All Enum types must end with `Type` suffix (e.g., `ServiceCategoryType`, `PaymentMethodType`)

### DB-Driven Models
Database schemas are the source of truth for domain models:
```typescript
// Types are inferred from Drizzle ORM schemas with DeepRequired wrapper
// backend/packages/domain/src/models/salon.ts
export type DbSalon = DeepRequired<typeof salons.$inferSelect>
export type DbNewSalon = DeepRequired<Omit<typeof salons.$inferInsert, SalonManagedColumn>>
```

`schema.ts` itself is generated from the database by `pnpm db:introspect` and
is never edited by hand. Column names are camelCase in the database, so the
schema, the API and the code use one spelling.

### API-DB Consistency Rules

#### Property Naming
- API property names MUST match DB column names exactly
- No UI-driven renaming (e.g., `websiteUrl` not `website` when the column is `websiteUrl`)
- Mappers must NOT transform property names

#### Type Alignment
- Nullable fields in DB MUST be nullable in API (`Type | null`)
- NOT NULL fields in DB MUST be required in API
- Never convert null to empty string or default values

#### Optional Field Constraints
| API Type | Optional Fields | Required Fields |
|----------|-----------------|-----------------|
| Create | None | All (values can be null) |
| Update | All | None |
| Search | Filter params | Core params (if any) |
| Response | None | All |

#### Validation Checklist
- [ ] All API properties have corresponding DB columns
- [ ] Nullable consistency between API and DB
- [ ] No property name transformations in mappers
- [ ] New API properties trigger DB migration

`pnpm check:api-db` checks the first two, and the values of enum columns, for
every model listed in
`backend/packages/database/src/scripts/api-consistency-rules.ts`. Every model
that is backed by a table is listed there with `omittedColumns`, and any
difference fails the check: there is no list of tolerated differences. A
property whose enum has only some of the values of the enum of its column is
named in `narrowed` of its rule, and must then leave at least one value of
the column out.

### Clean Code Policy
- Remove unused code immediately
- No commented-out code
- No "TODO" comments without tickets
- Use YAGNI principle strictly

## 🎯 Definition of Done

✅ All TypeScript strict checks pass
✅ No linting warnings
✅ All tests green
✅ API documentation updated
✅ Code follows Sum type patterns
✅ No exceptions thrown
✅ Result types used for errors
✅ Pattern matching is exhaustive