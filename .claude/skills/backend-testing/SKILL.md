---
name: backend-testing
description: "How a backend test is written: which kind of test goes where (schemas, mappers and use cases in domain; repositories against PostgreSQL in infrastructure; endpoints over HTTP in api; the server), the shared tools and the file to read as the model of each, the rules that decide a test, coverage and the commands. Use it before writing or changing a test, a fixture or a test helper under backend/."
---

# Backend Testing

Tests run on Vitest. The `vitest.config.ts` of a package calls `backendTests`
(`shared-config/vitest/package-tests.ts`): its unit tests (`*.test.ts`) and its
integration tests (`*.integration.test.ts`) are the projects `unit` and
`integration`. This skill carries no code: the salon tests are the model in
every layer. Paths are below `backend/packages/` unless they say otherwise.

## Where a test goes

| What is tested | Place | Model |
|----------------|-------|-------|
| A request schema: every rule, kept and broken | `domain/src/schemas/__tests__/` | `salon.schema.test.ts`; the shared rules in `schema-rules.test.ts` |
| A pure rule of a domain | `domain/src/business-logic/<domain>/__tests__/` | `service/__tests__/service.rules.test.ts` |
| The mappers, both sides: `null` kept, every change of representation, the columns a response leaves out, the criteria and the page of a list | `domain/src/mappers/__tests__/` | `salon.mapper.test.ts` |
| A use case: success, every error passed on as it is, the repository untouched by a refused or invalid input, every kind of actor | `domain/src/business-logic/<domain>/__tests__/` | `salon/__tests__/salon.usecase.test.ts` |
| A repository: every method and every path of it, against PostgreSQL | `infrastructure/src/repositories/__tests__/` | `salon.repository.integration.test.ts` |
| An endpoint, through the production app over HTTP | `api/src/routes/<domain>/__tests__/` | `salon/__tests__/salon.integration.test.ts`; below a salon, `service-category/` |
| What every route shares (request IDs, unreadable bodies, CORS, the rate limit, the probes) | `api/src/__tests__/app.integration.test.ts` | |
| The start, the shutdown and the process of the server | `backend/apps/server/src/__tests__/` | `server.integration.test.ts` |

- A file holds tests of one kind: a schema is not tested in the file of a use case. Pure helpers (links, query decoders, problem details, middleware) have unit tests in the `__tests__` beside them.
- An endpoint test is in the folder of the handlers it calls, named after the route or the part it covers (`booking-status.integration.test.ts`).
- `domain/src/__tests__/` holds only the tests that read the whole package. `use-case-headlines.test.ts`, `domain/src/models/__tests__/id-headlines.test.ts` and `api/src/routes/__tests__/query-headlines.test.ts` fail until a new use case, reader of path IDs or query decoder has its row there: add it.

## The shared tools

Read them before writing a helper; a helper that a second file needs moves to them, and nothing of them is copied into a test file.

- `testing` (`@beauty-salon-backend/testing`, a dependency of tests alone): the PostgreSQL of the tests, a database for each test copied from a template (`useTestDatabases`), the object storage (`startTestStorage`).
- `infrastructure/src/__tests__/_shared/database.ts`: `useTestDatabase`, the database of each repository test, and the failures a test arranges in it (`gone`, `skipWrites`, `whileHeld`). The rows are built with `infrastructure/src/repositories/__tests__/_shared/rows.ts`: `new…` for what a repository is given, `insert…` for what it reads. A new table gets its builders there.
- `api/src/__tests__/_shared/`: `setup.ts` (the database of each test, `getTestDb()`), `test-helpers.ts` (`createTestApp`, the expected problems, `expectProblem`, `brokenRules`, `UUID`, `ISO_TIMESTAMP`, the databases that fail, `databaseMoment`), `auth-helpers.ts` (users and salons as rows, signing in), and the helpers of two-factor authentication, slots, payments and the file storage.
- `domain/src/__tests__/fixtures/`, a file for each domain: valid requests, rows as the driver returns them, stand-ins for the repositories (`salonRepositoryWith`), `authDependencies` with its fixed clock.
- The test server (`api/src/__tests__/test-server/`, `pnpm --filter @beauty-salon-backend/api run test:server`) runs the production app for the frontend tests. What it answers is in `control.ts`; how a frontend test uses it is in the skill `frontend-testing`.

## Every test

- The name is an English sentence that, read after `it`, says what the code does: `rejects an invalid request without touching the repository`. The tests of `domain` and `api` write it so; those of `infrastructure`, `database`, `testing` and the server begin it with `should`. A new test is named as the tests of its file are.
- Arrange, Act and Assert, in that order and set apart: the tests of the repositories mark them `// Arrange`, `// Act`, `// Assert`, those of `domain` and `api` with blank lines. One behaviour to a test. Inputs that differ only in value are one `it.each` table whose title names the case.
- No test relies on another. An integration test has a database of its own, with the schema of `sql/setup.sql` and empty tables: it puts in what it reads and cleans up nothing.
- The unit tests of `domain` and `api` share the modules of a worker (`isolate: false`): a test keeps no state in a module, stubs nothing global and mocks no module. Run `pnpm exec vitest run --project unit --sequence.shuffle.files` in the package to see that the order of the files does not matter.
- A builder returns a complete valid value and a test overrides what it is about. Dates are fixed; only an instant relative to the present of the server under test is counted from now (`minutesFromNow`, `dateIn`).
- A failure is asserted as a value: a use case or a mapper through its `Result`, an endpoint through its problem details.
- No `any` and no cast in a test; a helper may `throw` when its precondition is not met.
- Schemas and mappers are tested without a stub. A use case gets stubs of what it depends on, through its dependencies object, with the clock fixed.

## Integration tests

- The real thing: the production `createApp`, the real repository, a real PostgreSQL. Nothing stubs the database and no library mocks a request.
- A failure is brought about by real means: a database nothing listens on or that never answers (`connectUnreachableDatabase`, `connectSilentDatabase`), a connection that ended (`gone`), a trigger that skips or refuses a write, a column taken away, a stored value the model refuses (`infinity`, a `jsonb` of another shape). The answer reveals nothing of it; a test of the log (`createTestApp({ logs })`) asserts that bound values and headers stay out.
- Concurrency: the test holds a lock in a transaction of its own, starts the write, and once a statement waits for the lock makes what the other request would and commits (`whileHeld`; model: `staff-invitation.repository.integration.test.ts`). Never a pause of a set length: it is slow, and passes when nothing waited. A stamp written after the wait is compared with `databaseMoment`, not with the clock of the test.
- State is made through the API; `getTestDb()` writes only what no request makes (an admin, a corrupt stored value, time that has passed). Users are rows of `auth-helpers.ts` that sign in through the login endpoint.

## Every endpoint

1. The success response in full, with `toEqual`: status, the headers that matter (`Location`), `data`, `meta`, `links`; then what was returned is read back.
2. At least five error cases (a row of `it.each` is one), between them every status it can answer: 400, 404, 409; 401 (with `WWW-Authenticate`) and 403 when it is not public; 500 without detail where stored data can be at fault.
3. Who may call it: no token, and each kind of user who may not, among them the same role at another salon; a success for each user other than an admin who may. What the server does with a token (expired, signed out, of a suspended user) is tested once, in `routes/auth/__tests__/auth.integration.test.ts`.
4. Each error with `expectProblem` and a problem of `test-helpers.ts`, and a validation error's rules with `brokenRules`. A test sends no `Accept-Language` unless the language is its subject, so the texts it reads are English.
5. After a refused write nothing changed; after an accepted one what is stored is what was returned.
6. A soft-deleted resource, for every endpoint that takes its ID.

## The PostgreSQL and the containers

- With `TEST_DATABASE_URL` the tests use that instance and change nothing in it but databases of their own, so its role needs the right to create databases (the one of `make infra-up` serves). Without it they start a `postgres:18-alpine` container through testcontainers.
- Docker is needed whatever the URL says by the mail tests (Mailpit) and the storage tests (SeaweedFS, or the storage that `TEST_STORAGE_ENDPOINT` and its four companions name) of `infrastructure`, by the tests of `testing`, and by the test server. `api`, `database` and the server need only the PostgreSQL.
- Testcontainers finds Docker Desktop by itself; with another runtime (Colima), set `DOCKER_HOST` to its socket.

## Coverage

- A package is measured over its unit and integration tests in one run (`pnpm test:coverage`). Below 100% of statements, branches, functions or lines it fails, locally and in the job Coverage of `.github/workflows/ci.yml`, without which no pull request is merged. No package opts out; what is not measured (generated code) is named in `unmeasured` of its `vitest.config.ts`.
- The job writes a comment on the pull request: every package with its four measures and what changed since the last run on `main` (`shared-config/vitest/coverage-report.ts`).
- The report names the files not fully covered, with their lines; `coverage/index.html` of the package has a page for every file.
- What no test reaches is reached by a test, or is not written. A branch the types allow and that never happens is left out, with a comment that says why; optional chaining stands where a value may be missing. Nothing is excluded with `v8 ignore`.

## Commands

```bash
pnpm test                 # unit tests of every package; needs nothing
pnpm test:backend         # unit tests of the backend packages
pnpm test:integration     # integration tests; PostgreSQL and Docker, as above
pnpm test:coverage        # both, per package, against its bar; Docker
pnpm --filter @beauty-salon-backend/api run test:integration salon                    # files whose path names salon
pnpm --filter @beauty-salon-backend/api run test:integration -t "POST /api/v1/salons"  # tests whose name matches
pnpm --filter @beauty-salon-backend/domain run test:coverage                          # one package
```
