---
name: backend-domain
description: "How a domain of the backend is built: the order of the work from the table and the contract to the tests, where each piece is, the one flow of a use case, the rules that decide a design (validation, authorization, lists, repositories, handlers and routers, errors, logging, configuration, data of a salon), and the checks to run. Use it before adding a domain or an operation, or changing a model, a schema, a mapper, a repository, a use case or a handler under backend/."
---

# Backend Domain

Every domain is built in the same places and runs through the same flow. This
skill says what to do and in which order. It carries no code: the salon
domain is the model to read (`salon` in each place below), and the service
categories (`service-category`) are the model of data that belongs to a salon.

## Order of the work

1. **Table** (the skill `database-schema`). A SQL migration, then `pnpm db:migrate`, `pnpm db:introspect`
   and `pnpm db:generate-sql`. `schema.ts` is generated and never edited.
   The seed data (`database/src/seeds/seed-data/`) follows the table.
2. **Contract** (the skill `api-contract`). The models and operations in TypeSpec (`specs/`), then
   `pnpm generate`. A property has the name and the nullability of its column.
3. **Domain, infrastructure, API**, in the places below, from the top of the
   table down. What another package uses is exported from `domain/src/index.ts`
   and `infrastructure/src/index.ts`; schemas and mappers stay inside `domain`.
4. **Tests** of each layer (the skill `backend-testing`), to 100% coverage of the package.
5. **Requirements.** The rules go where the skill `requirements-docs` says.

## Where each piece is

Paths are below `backend/packages/`; `<domain>` is in kebab-case.

| Piece | Place | What it holds |
|-------|-------|---------------|
| Models | `domain/src/models/<domain>.ts` | Types only: the branded ID, the generated API types, the row types inferred from the schema |
| Schemas | `domain/src/schemas/<domain>.schema.ts` | One Zod schema for a request, `satisfies z.ZodType<Generated>`. Rules of more than one domain are in `schemas/rules.ts` |
| Mappers | `domain/src/mappers/write/`, `mappers/read/` | Write: a checked request to a row, the changes of one, the criteria of a list, or what was asked (`Requested…`) where the rows come from the rows a request refers to. Read: rows to a response, a page |
| Repository contract | `domain/src/repositories/<domain>.repository.ts` | Methods that take and answer rows (`Db…`) and what a write mapper made, never an API type or a request schema, in a `Result`; what can come of a call is a sum type |
| Use cases | `domain/src/business-logic/<domain>/` | One use case in a file, a class without a base class. In `_shared/`: what the use cases need from the outside, as one object (`dependencies.ts`), and the pure rules: who may (`authorization.ts`), what needs the clock or the stored row (`rules.ts`), the rows a write makes of the rows it refers to (`plan.ts`), what a refusal of the repository becomes (`refusals.ts`). A flow that several use cases share is a function there too, and calls the mappers there (`booking/_shared/change-status.ts`) |
| Repository | `infrastructure/src/repositories/<domain>.repository.impl.ts` | The SQL. What repositories share is in `repositories/_shared/` |
| Other contracts | `domain/src/services/`, implemented in `infrastructure/src/security/`, `mail/`, `storage/` | What a use case needs that is no repository: mail, hashing, tokens, numbers, the file storage |
| Handlers | `api/src/routes/<domain>/` | One handler for an operation (`<action>-<domain>.handler.ts`), the router in `index.ts`, and in `_shared/` the response types (`types.ts`), the links (`links.ts`) and the decoder of the query (`query.ts`) |
| Wiring | `api/src/index.ts` | The repositories, created once, and the routers, mounted |
| Tests | `__tests__/` of the folder they test | Unit tests in the domain package, integration tests against PostgreSQL in infrastructure and api. What tests of more than one folder share: `domain/src/__tests__/fixtures/`, `api/src/__tests__/_shared/` |
| Shared | `domain/src/shared/`, `schemas/rules.ts`, `mappers/read/columns.ts`, `mappers/*/page.ts`, `business-logic/_shared/`, `infrastructure/src/database/`, `api/src/shared/`, `api/src/middleware/` | What every domain uses. Read them before writing a helper: none is written again in a domain |

## The flow of a use case

```mermaid
flowchart LR
    input(["actor, input"]) --> authorize["authorize"]
    authorize --> validate["validate"]
    validate --> write["write mapper"]
    write --> repository["repository"]
    repository --> read["read mapper"]
    read --> answer(["Result"])
```

1. **Authorize** from the actor, first. A refusal is `DomainErrors.forbidden()`.
2. **Validate** the input, which is `unknown`, with the schema of the request (`parseWith`). Nothing else validates.
3. **Write mapper.** A checked request goes to it and nowhere else, also where nothing is converted: there the compiler checks that the request and the row agree.
4. **Repository.**
5. **Read mapper.** What the use case answers with comes from it: an API model or a `DomainError`, never a status.

A step that fails is returned as it is. A list runs through the same flow.
`use-case-flow.test.ts` of the domain package reads the sources and fails a use
case that leaves the flow. It goes by the names: `request` for the checked
request, `…WriteMapper.from…Request(request.data)`, `…ReadMapper.toApi…` for
the answer, and a mapper file of the domain on both sides.

## Rules that decide a design

- **No `any`, `as`, type guard, `throw` or `try`/`catch`.** State is a sum type, a failure is a `Result`, a `match` is `.exhaustive()`. The skill `type-safety` says what to write instead of each.
- **Dependencies point inwards.** `domain` imports no package that does I/O, and of `database` types only; `infrastructure` implements the contracts that `domain` declares; `api` turns a `Result` into HTTP and decides nothing. A dependency is created once, at the start, and passed down: nothing reaches for a global.
- **The database is the source.** No type is declared by hand: a row type is inferred from the schema, an API type taken from the generated ones. Mappers change representations and never a name. A value that is null stays null.
- **A column that no request writes** (the database assigns it, another feature keeps it, the path names it) is left out of the type of a new row (`SalonManagedColumn` in `models/salon.ts`) and named in `omittedColumns` of the rule of its model in `database/src/scripts/api-consistency-rules.ts`. What `pnpm check:api-db` asks of a rule is in the skill `database-schema`.
- **Create** takes every property (a value may be null). **Update** is `PATCH`: an absent property is left alone, `null` clears, and at least one property is named.
- **A rule that ties two properties** of which an update may name only one, or that needs the stored row, is a pure function: the use case calls it for a create, the repository calls it inside its transaction for an update.
- **A text an error tells** is a message of `@beauty-salon-shared/i18n`, written in every language. A string does not compile. The skill `i18n` says how one is added.
- **Which error.** A rule that a schema cannot check, because it needs stored rows, is still a `validation` error: the use case builds it under the property the request names. A row that is not there is `null` or a case of a sum type from the repository, and the use case makes the `notFound`. Uniqueness is a unique index: the repository turns its violation into `alreadyExists`, and nothing looks before the write. A state that does not allow the operation is a `conflict`.
- **Why code is as it is** is a comment at that code, not a document.
- **YAGNI.** Nothing for the future, nothing unused.

## Validation

- **Once, in the use case.** A handler passes `req.body` and `req.params` on unchecked. A body is parsed by `parseWith` with the schema of the request and a headline of the messages of the domain, an ID of the path by the parser of its model (`parseSalonId`). What needs the current time is checked after the schema, with `clock` of the dependencies and never `new Date()` (`customerRuleIssues`).
- **A schema** is a `z.strictObject` that takes its limits from the columns and is `.nullable()` where the column is. The update schema is the create schema with `.exactPartial().check(atLeastOneProperty)`; a filter of a search is `.exactOptional()`.
- **A rule between properties** that the request alone settles is a `.check()` of the create and of the update schema, which are then both built from one record of property schemas (`statedOfProduct` in `schemas/product.schema.ts`). It names the property at fault in its `path`, by its position where a request has several items (`['items', index, 'unitPrice']`), and says nothing of a property that was refused for itself. Its issue carries `continue: true` where a check after it must still run: one answer names everything a request has to correct.
- **An ID** is a branded UUID built from `uuidSchema` (`domain/src/shared/identifier.ts`), never from `z.uuid()`: it is in lower case wherever two IDs are compared. A repository takes the branded type alone, so a string that was not checked does not reach it.
- **A date or a moment that the database reads** is `calendarDate`, `momentOfRequest` or `momentInUtc` of `schemas/rules.ts`, never a bare `z.iso.date()` or `z.iso.datetime()`, which accept what PostgreSQL does not hold; its operation gets a row in `api/src/__tests__/request-dates.integration.test.ts`. Dates and times of day stay strings, two moments are compared as times (`parseISO`), and the arithmetic is that of date-fns.

## Authorization

- **Who is asking** is the wrapper `authenticated` (`api/src/shared/authentication.ts`): it makes the `Actor` of the access token, or answers 401 and the handler does not run. Only a wrapped handler has an actor, so one that was not wrapped cannot call a use case that takes one. **Whether the actor may** is the use case's: no handler and no middleware looks at a role. The use case of an operation that is not public takes `actor: Actor` first, that of a public one takes none; the rules are pure functions of `actor.scope` in `_shared/authorization.ts`, exhaustive over the scopes.
- **A permission is decided as soon as its values are known**, and before anything is looked up: from the actor alone, before the ID, the query and the body; from the salon of the path, right after that ID is parsed; from a salon that the body or the query names, once the request is checked. The order a client observes is in the description of the service (`specs/main.tsp`).
- **Only the use cases of the authentication answer `unauthenticated`** (401); every other refusal of a permission is `forbidden` (403).
- **The rules to read as the model** are in `business-logic/<domain>/_shared/authorization.ts`: one permission to read and another to keep (`payment-method`), a permission decided again once the request says whom it is about (`staff-schedule`, `mayReadScheduleOf`) or with a value of the body (`staff-invitation`, `mayGiveRole`). The domain to read for each shape of data is in "Data of another shape".

## Lists

- **Keyset pagination, forwards only**: no page number and no offset. `cursor` is the ID of the last item of the page before. The write mapper makes the criteria (`fromSearchRequest`): `toPaging` of `mappers/write/page.ts` gives the place and the limit, 20 when the request names none, and a filter that the request leaves out is `null`, which does not filter. The read mapper makes the page with `toApiPage` of `mappers/read/page.ts`, or with `toApiPageEndingAt` where the items have no ID.
- **The repository** orders by the order of the list, which the `@doc` of the operation states, and then by ID, on the values as they are stored: a moment is ordered to the microsecond it holds, never truncated, and a text by its code points (`byCodePoint` of `repositories/_shared/code-point-order.ts`, on the order and on both sides of the keyset), so that the order is the same whatever collation a deployment gave its database. It starts after the row the cursor names and reads one row more than the limit to learn whether a page follows, and it reads the page and the count at one moment (`AT_ONE_MOMENT`, below).
- **A filter** selects rows by a value and looks nothing up: an ID that names nothing gives an empty page, and no use case asks whether the salon or the customer of a filter exists. Only a parameter the operation cannot do without (the salon of a report) is looked up, and answers a `validation` error of its field with the rule `not_found`. A filter by a moment compares at the precision a response shows, the millisecond (`registeredAt` in `customer.repository.impl.ts`).
- **The cursor** is looked up within what the reader reaches, without the filters of the request: it is a place in the order, and may name a row the filters leave out. For a cursor that names no row there the repository answers `null`, and the use case a `validation` error of `cursor` with the rule `not_found` (`ListServiceCategoriesUseCase`).
- **What a client is told of these rules** is said once, in the description of the service (`specs/main.tsp`, 一覧): the `@doc` of a list states its order and what is its own, and repeats none of them.
- **The query** is decoded by the handler, because a query string carries text only: `_shared/query.ts` builds the decoder with `queryDecoder` from the converters of `api/src/shared/query-parameters.ts`, over a loose object that `satisfies` a `Pick` of the search request. Only types change: the strict schema of the use case refuses a parameter the API does not define. A query that is all text is passed on as `req.query`, and a new decoder gets a row in `routes/__tests__/query-headlines.test.ts`.
- **A list with a permission check** hands the outcome of the decoding to the use case as the `Result` it is, and the use case returns a decoding error only once the permission is decided (`routes/customer/list-customers.handler.ts`). Only the handler of a list without one (a public list, the sessions of the actor) answers a decoding error itself (`routes/salon/list-salons.handler.ts`).
- **Filters** are query parameters of the list (`XXXSearchRequest`): no route searches apart from it.

## Repositories

- **Failures.** Every query runs in `attempt` (`infrastructure/src/database/attempt.ts`; a repository with an expected failure has its own). Only an expected failure gets an error of its own: the violation of a unique index is told by the name of the index (`repositories/_shared/unique-violation.ts`). Anything else is a `database` error whose cause is `describeDatabaseError`: the statement and the SQLSTATE, never the bound values.
- **Writes.** More than one table, or a check with the write it guards, is one transaction. The time is the database's: a new row takes the defaults of its columns, or `ONE_MOMENT` where the statement writes its stamps, and a change is stamped with `CLOCK` (`infrastructure/src/database/clock.ts` says why), never with `now()`, and not with a `Date` of the application (the one exception says why: `DbNewShareLink`).
- **Locks.** A write that decides from a stored row holds the row first (`FOR UPDATE`, at `read committed`) in a statement of its own, and decides in the next, on the row as held: only that one sees what was committed while it waited (`repositories/_shared/unfinished-bookings.ts` says why). Rows are locked in the order of their IDs, and tables in the same order by every writer. A write to a held row goes through `written`, `rowWritten` or `writtenFor` (`infrastructure/src/database/written.ts`): no row is a `database` error, never a `notFound`.
- **Reads of more than one statement** that must agree are one read-only transaction of one moment: `AT_ONE_MOMENT` (`infrastructure/src/database/snapshot.ts`).
- **A number that names a record** (`bookingNumber`) is drawn by an issuer behind a contract of `domain/src/services/`, and the use case writes under it with `underFreeNumber` (`business-logic/_shared/numbered.ts`), which draws another when the repository answers that the number is taken.
- **Deleted rows.** A table with `deletedAt` is deleted softly, and every query carries the condition (`notDeleted`) but those whose subject is the deleted row; a table without the column loses the row. A cursor may still name a deleted row: the page starts after its place.
- **A stored value** whose representation differs (`numeric`, `timestamptz`, `jsonb`) is read by the read mapper with `parseStored` and the schemas of `mappers/read/columns.ts`: one that does not match is a `database` error that names the row for the log, never a `validation` error. A read mapper that converts nothing answers the value, not a `Result`, and one whose row holds a column that no response shows names every property it answers with.
- **Drizzle** writes the columns of a `sql` field without their table in a `select` that joins nothing, so a subquery there that refers to the outer row compares a row with itself: join the subquery (`rowStockSince` in `inventory-alert.repository.impl.ts`).
- **What is kept outside the database** (the files of the attachments) is behind a contract of `domain/src/services/` whose calls answer a `Result`, with an error kind of its own (`storage`). Two writes that no transaction joins are put in the order in which a failure between them leaves the request to be made again (`business-logic/attachment/delete-attachment.usecase.ts`).

## Handlers and routers

- **A handler translates and decides nothing.** It is a factory over the dependencies (`routes/salon/create-salon.handler.ts`): it makes the use case once, hands it values of the request and never the request, and matches the `Result` exhaustively. It has no `try`/`catch`: Express 5 hands a promise that rejects to `errorHandler`.
- **Answers.** The types of the bodies are taken from the generated `operations` with `JsonBody` (`_shared/types.ts`), never declared, so an answer that leaves the contract does not compile. A body is `{ data, meta: responseMeta(req), links }`; a list answers the `meta` of its page and `pageLinks`; a create answers 201 with `Location` set to `links.self`, a delete 204 without a body. Links are built from `req.baseUrl`: no handler writes the path it is mounted at.
- **The router** is `create<Domain>Router(dependencies, authenticated)`, the only file that names paths, relative to where it is mounted; the handlers it gives `authenticated` are the protected ones. The route of an operation that defines a body has `jsonBody` (`middleware/json-body.ts`) before its handler, and no other route has it: without it `req.body` is undefined and every request is answered 400, and with it on a route without a body a client is refused for what the operation does not read. A fixed segment is registered before `/:id`, which would take it for an ID (`/bulk` in `routes/service/index.ts`).
- **No cache keeps** an answer that carries a token or the data of one user: its router uses `neverStored`. A secret travels in a body, never in a path or a query, which the request log writes (`routes/shared-file/index.ts`).
- **Wiring.** `createApp` (`api/src/index.ts`) creates the repositories, `authenticated` and the clock once and hands them to the routers. A router is mounted after the rate limit and before `notFoundHandler`; one that would take a fixed segment of another's path for an ID comes after that one (`/customers/me/…` before `/customers`).

## Errors, logging, configuration

- **Every error answer is problem details**, sent by `sendProblem` alone (a system probe that fails answers 503 with a body of its own). A use case answers a `DomainError` made with `DomainErrors`; what goes wrong outside a use case is an `HttpError`. `toProblemDetails` (`api/src/shared/problem-details.ts`) alone gives a kind its status and its code. The cause of a `database`, a `storage` or an unexpected error never reaches a client: `sendProblem` and `errorHandler` log it.
- **A new kind of error** is added to `DomainError` or `HttpError`, gets its title in `shared-i18n/src/messages/api/problems.ts` and its branch in `toProblemDetails`, without which it does not compile, and its status on the operations in TypeSpec.
- **Logging** is structured (pino): `req.log` inside a request, the injected `Logger` elsewhere, never `console`. Values are an object beside the message, not part of its text. Use cases and repositories do not log: they return the failure, and the API layer logs it once. Headers, bodies and the bound values of SQL are never logged. The request ID is `req.id`, which `requestLogging` assigns and nothing else makes: `responseMeta(req)` and `sendProblem` put it into the answer.
- **Configuration** is read once, by `parseAppConfig` (`config/src/app-config.ts`), and passed down as values: only `main` (`backend/apps/server/src/main.ts`) reads the environment and ends the process, and no other code reads `process.env`. A new variable is added to that schema, to every `.env.*` file and to the table of the README. `api` does not depend on `config`: what it needs is a property of `AppSettings` (`api/src/settings.ts`), which `startServer` fills.

## Data that belongs to a salon

- **The router** is mounted at `/salons/:salonId/<resources>` and created with `Router({ mergeParams: true })`, without which its handlers do not see `salonId`; it is given the salon repository of the salon router beside its own. The handlers declare `SalonParams` and pass `req.params.salonId` on unchecked.
- **The use case**, in this order: reads the salon with `parseSalonIdOfPath`, so that a failure names `salonId`; decides the permission from that salon alone; validates; answers 404 through `requireSalon` for a salon that does not exist or is deleted, in a public operation too; and only then calls its own repository.
- **The repository** takes the salon in every method and puts it into every query: a row of another salon is not found (404). No request carries `salonId`: it is a column that no request writes, and the write mapper makes the criteria of a list from the query and the salon of the path.
- **Where the contract puts the routes elsewhere** (`/bookings`), the permission has two steps: which rows the actor reaches, a sum type (`bookingReachOf`, `LedgerReach`), then whether the salon that the request names is within that reach (`isWithin`). The repository takes the reach as a condition of its queries.
- **A deleted salon** is as if it were not there, and so is what it holds: the queries of data that belongs to a salon leave out the rows of a deleted one, in a list, in a count and for one row (404), and a cursor that names such a row is refused (400). Three ledgers keep them, and the document of each says why: the sales, the bookings and the attachments. What the sales of a deleted salon need of it is still read: a payment of such a sale takes a payment method of that salon (`payment.repository.impl.ts`).

## Data of another shape

Salon is a resource of its own. Where the data differs, the domain named here
is the model to read, and its comments say why.

| When | Read | What decides |
|------|------|--------------|
| Data of a salon, none of it public | `staff` | Every use case, the list and the get too, takes the actor and decides the permission first |
| Data of no salon, not public | `customer` | The permission is decided from the actor alone, and first |
| Data of the signed-in account | `customer` (`*-customer-profile`), `staff-profile` (`*-own-staff-profile`) | The route names no ID: the scope of the actor says whose record it is. The models hold only what the account is shown and may write, and the read mapper names every property it returns |
| Data of a salon whose routes are not below it | `booking` | The two steps of the reach, above. A reach of none is a 403 before anything of the request is read |
| Most of a row comes from the rows a request refers to | `booking` | The request holds only what the user decides. A pure function plans the rows, and the repository calls it inside the transaction that locks what they come from, always in the same order. A rule between stored rows is checked after the locks and is a 409 |
| A rule ties two properties, and an update may name one | `payment-method` | The repository holds the row, applies the pure rule to the row as it would be, and answers a sum type instead of writing. The use case reports the refusal under the property the request names |
| A rule ties three properties or more | `product` | One pure function finds the pairs out of order, another says under which property each is reported. The schema and the use case of the update use both |
| A rule depends on a row of another table | `inventory` | The repository applies the pure rule to that row, held with the lock that a change of it waits for |
| Rows of a record, replaced as a whole | `staff-schedule` | Mounted below the record. The body of the `PUT` is a named array model with `@maxItems`. The schema checks each row, then the rows against each other, and the table keeps the same rules. The permission is decided for the salon, then for the record. One transaction that locks the record replaces the rows |
| A record that a mailed token opens | `staff-invitation` | Only the hash of the token is stored. The operations of whoever holds it are public, take it in the body and answer every token that cannot be used alike. A change of an account that exists asks for a session of that account too: a mailed token is no password. The request does not name the address the mail goes to, and no answer tells whether that address has an account. Every write locks the record it decides from and reads it again |
| A part of the rows of another domain, kept by a salon | `staff-account` | Models of its own: what the salon is shown, what it may write. The repository selects those columns only. A property with some of the values of its column has an enum of its own, a check constraint and an entry in `narrowed`. A rule about the actor's own record is a 409, checked after the body and before anything is looked up |
| A part of data that is not public, shown to everyone | `staff-profile` | A response model, a repository, use cases and a router of its own, no branch in those of the data. The repository selects the shown columns and decides in one place who is shown. A use case that everyone may call takes no actor |
| Data that every record of another table has, stored or not | `customer-preferences` | A get and an update, no create and no delete. A missing row reads as the empty value, and the first update inserts it. The response does not show the row. A rule between properties is checked against the data as it will be stored, in the transaction that locks the record |
| A value counted from the rows written below a record | `payment` | No request states the value. The transaction that writes a row holds the record first, counts the value from the rows with a pure function and writes both. Nothing else writes it, and nothing decides by it instead of by the rows |

## Tests

How a test is written, with which tools and after which model, is the skill
`backend-testing`. What a domain needs:

- Schemas, mappers and use cases: unit tests in the domain package, without a database.
- The repository: integration tests of every method in infrastructure, on a database of each test.
- Every endpoint: an integration test in api, through the production `createApp`, with at least five error cases.
- A permission rule is tested with every kind of actor (`actors` of `auth-fixtures.ts`), and a refused one never reaches the repository.
- An endpoint test asserts the answer and what is stored after it: a refused request leaves the rows as they were. Beyond the broken rules it covers an unknown ID, a deleted row, a duplicate, a stored row that does not fit, a list walked while rows are added, a request without a token, and every kind of user who may not.

## Checks

```bash
pnpm generate && pnpm check:api-db   # the contract, the generated files, the tables
pnpm lint && pnpm format:check
pnpm build && pnpm typecheck
pnpm test                            # unit tests
pnpm test:coverage                   # unit and integration tests, 100% (needs Docker)
make ci-check                        # the checks of CI, in their order (all but the schema check)
```
