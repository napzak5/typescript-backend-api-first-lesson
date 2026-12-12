---
name: api-contract
description: "How the API contract is changed: where a model and an operation go in specs/ (TypeSpec), the rules that decide their shape, what is generated from them for the backend and the frontend, and the checks. Use it before adding or changing a model, an enum or an operation under specs/, or code that uses the generated types."
---

# API Contract

The contract is TypeSpec under `specs/`. The OpenAPI document, the backend
types and the frontend API client are generated from it and committed. This
skill says how to change it. It carries no code: the salon is the model to
read (`specs/models/salon.tsp`, `specs/operations/salon-operations.tsp`). The
rules of the texts (`@doc`, tags, the description of the service) are in the
skill `requirements-docs`; the rules this skill applies are in `CLAUDE.md`
("TypeSpec Model Naming Convention", "TypeSpec Enum Naming", "API-DB
Consistency Rules", "Type Generation Pipeline").

## Order of the work

1. **Table.** A property that a column backs comes after the migration of the column (skill `database-schema`).
2. **Models**, then **operations**, in the places below. A new file is imported in `specs/main.tsp`, and a new tag is declared there in `@tagMetadata`.
3. **`pnpm generate`**, or `pnpm generate:watch` while editing. Run a step alone only for a reason: the client and the backend types read the OpenAPI document, so they see a change only after `pnpm generate:spec`.
4. **The code follows**: schemas, mappers, handlers, screens. `pnpm build`, then `pnpm typecheck`: the type check reads the generated packages from their build.
5. **The tables.** A model that a table backs has its rule in `backend/packages/database/src/scripts/api-consistency-rules.ts`; run `pnpm check:api-db`.
6. **Commit** the `.tsp` files with the files they regenerated. `pnpm check:generated` regenerates and fails on any change that is not committed (CI, `make ci-check`).

```mermaid
flowchart LR
    tsp["specs/**/*.tsp"] -->|"pnpm generate:spec (tsp compile)"| openapi["specs/tsp-output/.../openapi.yaml"]
    openapi -->|"pnpm generate:api (orval)"| client["frontend/packages/api-client/src/generated/"]
    openapi -->|"pnpm generate:backend (openapi-typescript)"| types["backend/packages/generated/src/"]
    openapi -->|"pnpm check:api-db"| tables["compared with the tables"]
    openapi -->|"pnpm build:api-reference"| reference["specs/dist/api-reference/"]
```

The three generated folders are never edited: change the TypeSpec, or the
generator (`backend/packages/generated/scripts/generate-types.ts`,
`frontend/packages/api-client/orval.config.ts`).

## Where things go

- A model is in the file of its area, `specs/models/<area>.tsp` (namespace `BeautySalon.Models`); an operation in `specs/operations/<area>-operations.tsp` (namespace `BeautySalon.Operations`), which defines no model.
- What more than one area uses is in `specs/models/_shared/`: ID scalars, enums and models in `common.tsp`, the response wrappers and the error responses in `common-api-patterns.tsp`. What one area uses stays in its file.
- All models share one namespace, so a name is unique across the files (`duplicate-symbol`).
- A group of operations is a namespace `<Group>Operations` with `@route` and `@tag`, holding an interface for each resource (`SalonCrud`).
- Names reach the code. A model is `Models.<Name>` in the backend types and `Models<Name>` in the client; an operation is `<Interface>_<operation>` (`SalonCrud_list`), which the client calls `salonCrudList` and `useSalonCrudList`. A rename changes every caller.
- Nothing unused: the emitter writes every model of the service, referenced or not, and an operation is defined together with its implementation.

## The shape of a model

- **Names**: `XXXCreateRequest`, `XXXUpdateRequest`, `XXXSearchRequest`, `XXXResponse`, and `XXX<Action>Request` for an action. A get or a delete that takes only the path has no request model.
- **`?`** is only in an update request and a search request. A response, a create request and the models embedded in them have every key; a value that may be missing is `T | null`, and only where the column is nullable. In an update request, `null` is allowed where the column is nullable, and clears it.
- **A search request** has its filters as optional `@query` properties, never null, and is spread into the parameters of the list. An array is `@query(#{ explode: true })`. A list pages with `limit` and `cursor`.
- **Columns.** How a column appears in a model, and the rule of the model in `api-consistency-rules.ts`, are in the skill `database-schema`. A `jsonb` column without a fixed structure is not exposed; one with a structure is a named model or `T[]`.
- **Limits.** `@maxLength` is the length of the column; `@minValue` and `@maxValue` are the business bounds, within the column. A format that one regular expression decides has `@pattern`, the same as its Zod schema; any other format is said in the `@doc`. The Zod schema validates either way.
- **IDs** are the scalars of `common.tsp` (`SalonId`), never `string`, in models and in paths (`@path id: SalonId`).
- **Enums** end in `Type`. The values of a `varchar` column that a CHECK constraint limits (`customers.gender`) are compared by nothing, neither the compiler nor `pnpm check:api-db`: copy those of the constraint.
- **Texts.** Every model, property, enum and operation has a `@doc` (skill `requirements-docs`). That of an enum is a heading, an empty line and a line `value: name` for each value: `generate-types.ts` lays out the comments of the generated enums by these lines. Nothing checks a `@doc` but review.

## The shape of an operation

- **Answers.** One item is `ApiResponse<T>`, a list `CursorPaginationResponse<T>`. A file is not wrapped: `@header contentType`, `@header contentDisposition` and the file as the body (`SalesReportCrud.export`). A create of one item answers 201 with `Location`, and the resource has a get for it; an update is `@patch`; a delete of one item answers 204 without a body.
- **Errors** are `ProblemResponse<status>`. Every operation adds one set by how it is called: `@useAuth(NoAuth)` with `PublicErrors`, `SessionErrors` for any signed-in user, `CommonErrors` with a permission check. `RequestBodyErrors` when it takes a body, then the 400, 404 and 409 its use case answers, one by one. The client returns a union of the declared statuses, so an undeclared status cannot be handled.
- 401 and 403 come from these sets alone. An operation with `@useAuth(NoAuth)` declares 401 itself only where a failure to authenticate is its answer (`login`, `refreshToken`).
- **409** is a duplicate, a state that does not allow the operation, a row still referenced, and an operation a user may do but not to themselves (not 403: the permission is there).
- **A parent in the path** (`/api/v1/salons/{salonId}/...`) is a path parameter alone: in the response, in no request, and every operation declares the 404 of a missing parent. A parent not in the path is a property of the create request and an optional filter of the search, never of the update. A list by parent is a filter, not a nested route.
- **A change of status** is an action, `POST .../{id}/<action>`, that declares 409 for the states it does not allow; an update request never writes a status (`BookingCrud`).
- **A bulk operation** succeeds or fails as a whole, at `/bulk` (`ServiceCrud.bulkUpdate`).

| Shape | Model to read |
|-------|---------------|
| The rows of one resource, read and replaced whole (`GET`, `PUT`), one row model both ways, no pages | `StaffSchedules` |
| A record a resource has at most one of: a singular route, no ID in the path | `StaffInvitations`, `StaffAccounts` |
| The record of the user: `/me`, no ID, only what the owner may write | `StaffOwnProfile`, `CustomerProfile` |
| What anyone may see of a record that is not public: a response model and an interface of its own | `StaffProfile` |
| Data a resource has even with no row: `GET` and `PATCH` only, empty values with 200, a list is `[]` | `getPreferences` of `CustomerCrud` |
| A token or a password: in the body, never in the URL (it is logged), so `POST` even to read | `SharedFileCrud` |

## Known limits of TypeSpec

- `@maxItems` on a `@body` parameter does not reach the document: put it on a named array model (`StaffScheduleUpdateRequest`).
- A spread (`...Model`) takes no decorator (`invalid-decorator-location`): document the properties of the spread model.

## The generated types in the code

- **Backend** (`@beauty-salon-backend/generated`; paths below `backend/packages/`): an alias for each type, once, in `domain/src/models/<domain>.ts` (`ApiSalonResponse` from `components['schemas'][...]`). A search request is spread into the query, so its type is `operations['<Interface>_list']['parameters']['query']`. The generated ID is a plain `string`; the branded ID is a Zod schema of the domain.
- A request schema `satisfies z.ZodType<...>` its generated type: a property the contract adds or retypes does not compile until the schema follows. A property the contract removes is not reported: remove it from the schema too. An enum is checked with its generated schema (`DayOfWeekTypeSchema`), never with its values written again.
- A handler takes its response types from `operations[...]['responses']` through `JsonBody` (`api/src/shared/operation-types.ts`), in `routes/<domain>/_shared/types.ts`; the request body is `unknown` until the use case validates it.
- **Frontend** (`@beauty-salon-frontend/api-client`): for each tag, the fetch functions and the TanStack Query hooks of its operations, with their types; every call goes through `customInstance` (`src/mutator.ts`). No type of the API is written by hand; how a screen calls the API is in the skill `frontend-ui`.

## Checks

```bash
pnpm generate && pnpm check:api-db   # the contract, the generated files, the tables
pnpm format:check                    # includes tsp format; pnpm format:fix applies it
pnpm build && pnpm typecheck
pnpm check:generated                 # after the commit: nothing left to regenerate
```
