---
name: type-safety
description: "How TypeScript is written within the absolute rules of CLAUDE.md: what stands in place of `any`, a type assertion, a type guard and a `throw`, how sum types are matched, where the exemptions are decided, the compiler settings that shape the code, and the checks that keep unused code out. Use it before writing or reviewing TypeScript anywhere in the repository, and when `pnpm lint`, `pnpm typecheck` or `pnpm knip` fails."
---

# Type Safety

The rules are in CLAUDE.md ("Type Safety Requirements", "Sum Types & Pattern
Matching", "Clean Code Policy"). This skill says what to write within them and
which file is the model to read. It carries no code.

## In place of what is forbidden

| Forbidden | Write instead | Model |
|-----------|---------------|-------|
| `any` | `unknown` where a value comes in, given its type by a Zod schema: `parseWith` for a request, `parseStored` for what the database holds, `parseAppConfig` for the environment. Every other type is inferred from the Drizzle schema or taken from the generated API types | `backend/packages/domain/src/shared/validation.ts` |
| A type assertion (`as`, `as const`, `<T>`), a non-null assertion (`!`) | The value a schema returned, an annotation on the declaration, `satisfies`, or a comparison with `undefined` or `null` | `satisfies z.ZodType<…>` in `backend/packages/domain/src/schemas/salon.schema.ts` |
| A type guard (`value is T`, `asserts value`) | A sum type matched on `type`; for a value of unknown shape, a `P` pattern of ts-pattern | `toHttpError` in `backend/packages/api/src/middleware/errors.ts` |
| `throw` | A `Result`, built and combined with the helpers of `Result` alone; a step that fails is returned as it is | `backend/packages/utility/src/result/result.ts` |
| A bare string as an ID | A branded ID, which only its schema makes | `salonIdSchema` and `parseSalonId` in `backend/packages/domain/src/models/salon.ts` |

- An exception of a library becomes a value in `Result.fromPromise` (every query of a repository runs in `attempt`, `backend/packages/infrastructure/src/repositories/salon.repository.impl.ts`) or `Result.fromThrowable` (`backend/packages/infrastructure/src/security/totp-authenticator.ts`). What escapes a handler reaches `errorHandler`; what escapes everything, the listeners of `backend/apps/server/src/main.ts`.
- A schema that reads or writes a value of the API is tied to the generated type with `satisfies z.ZodType<…>` (`z.ZodMiniType<…>` for `zod/mini`), through `Pick<…>` when it covers a part of the value (`backend/packages/api/src/routes/salon/_shared/query.ts`). What is no value of the API (the configuration, a row, the exchanges with the test server) is not tied.

## Sum types and `match`

- A state is a union discriminated by `type`, whose values are camelCase literals; the data of a case sits beside `type`. "Present or absent" is two cases, never an optional property (`OpeningHoursChange` in `backend/packages/domain/src/models/salon.ts`).
- Cases handled differently: `match(…)` ended by `.exhaustive()` (`backend/packages/api/src/routes/salon/create-salon.handler.ts`). Cases that share an answer are listed in one `.with()`, still ended by `.exhaustive()`, so that a new case does not compile until it is decided (`mayDeleteSalon` in `backend/packages/domain/src/business-logic/salon/_shared/authorization.ts`).
- `.otherwise()` only where the cases cannot be listed: a value of unknown shape read with `P` patterns (`toHttpError`).
- A failure passed on, or one or two cases taken out: an `if` on `type`. A value or an error only transformed: `Result.map`, `Result.mapError`, `Result.flatMap`.
- A case inside a case is one pattern that names both discriminants (`backend/apps/server/src/main.ts`), not a `match` inside a `match`.
- A branch that returns an object literal: `.returnType<T>()` checks each branch against `T` and keeps its literal types without an assertion (`toProblem` in `backend/packages/api/src/shared/problem-details.ts`).
- A new case: the compiler names every `.exhaustive()` that lacks it and no `.otherwise()`, so the places that make it are found by hand. A new kind of `DomainError` also takes its factory in `DomainErrors`; one of `DomainError` or `HttpError`, its texts in `shared-i18n/src/messages/api/problems.ts` and a test in `backend/packages/api/src/shared/__tests__/problem-details.test.ts`.

## Small rules that no check enforces

- An element taken by index or by destructuring may be `undefined` (`noUncheckedIndexedAccess`): compare what was taken with `undefined` instead of checking the length first.
- A default is given with `??`; `||` joins booleans alone. `databaseUrlOf` in `backend/packages/config/src/env-loader.ts` is the one exception and says why.
- A value that is not a boolean is compared with what it is tested for (`=== null`, `=== undefined`), never tested with `!value` or `!!value`.
- An optional property that is absent is left out, never set to `undefined` (`exactOptionalPropertyTypes`).
- A property of an index signature (`process.env`, the headers) is read with brackets or by destructuring (`noPropertyAccessFromIndexSignature`): that is why `useLiteralKeys` is off in `biome.json`.
- A parameter that a signature needs and the body does not starts with `_`.

## What is exempt, and where it is decided

- `noExplicitAny` and `noNonNullAssertion` are rules of `biome.json` and hold in every file Biome reads; its `files.includes` leaves out the generated code.
- The other three prohibitions are the plugins `shared-config/biome/no-type-assertion.grit`, `no-type-guard.grit` and `no-throw.grit`. The last entry of `overrides` in `biome.json` applies them: its `includes` is the one list of what is application code and what is exempt (tests, stories, the database scripts, the seeds). Read it there; do not copy it.
- Outside those folders the plugins check nothing: `scripts/`, `backend/packages/generated/scripts`, `shared-config`, the Vite and Vitest configurations. A new package below `backend/`, `frontend/` or `shared-i18n` is covered by itself; a new shared package at the root of the repository is added to that `includes`.
- No `biome-ignore`, `@ts-ignore` or `@ts-expect-error` lifts one of the four: an exemption is a place that the override leaves out.

## Compiler settings

- `shared-config/tsconfig/base.json` holds every option of the check. `backend.json` (Node), `frontend.json` (the browser, JSX), `tsconfig.lib.json` (a package) and `tsconfig.app.json` (the server, which `tsc` emits) extend it, and the tsconfig of every package and application extends one of them from `@beauty-salon-shared/config`. None loosens an option of the check.
- `tsc` reads another workspace package from its `dist`: it names neither `@beauty-salon-backend/source` nor `@beauty-salon-frontend/source`, the conditions of `exports` under which the dev servers, the tests and the database scripts read the sources. Build before `pnpm typecheck`, and build again when a type error of a changed dependency stays.
- The `tsconfig.json` of a package sets its own `exclude`, so the type check covers its tests; its `tsconfig.build.json` leaves them out, so that their declarations stay out of `dist`.
- TypeScript 7 loads no `@types` package by itself: a `tsconfig.json` lists them in `types`. Tests import `describe` and `it` from `vitest`; no package uses its globals.
- The root `tsconfig.json` checks `scripts/`, which Node runs without a build, and the Vite and Vitest configurations: hence `erasableSyntaxOnly`, `verbatimModuleSyntax` and `allowImportingTsExtensions` there alone.
- The server (`backend/apps/server`) is compiled by `tsc` alone and run by Node: a relative import ends in `.js`. The type check passes without it and the start fails. A package that Vite bundles, and a test, write no extension.
- `backend/packages/generated` stays on TypeScript 5; `generate-types.ts` in its `scripts` says why.

## Unused code

| Check | Fails on |
|-------|----------|
| `pnpm lint` | An unused variable or import |
| `pnpm typecheck` | An unused local or parameter (`noUnusedLocals`, `noUnusedParameters`) |
| `pnpm knip` | A file that nothing imports, an unused export, a dependency that no code uses or that code uses undeclared |
| `pnpm check:generated` | A generated file that differs from what `pnpm generate` makes of the contract |

- `pnpm knip:fix` removes what knip can. `knip.json` ignores only dependencies that knip cannot trace: the TypeSpec libraries that `.tsp` files import, `concurrently`, which `scripts/dev-watch.ts` runs as a command, and the typefaces that `theme` imports from CSS. A report is answered by removing what is unused, not by a new entry.
- knip does not report an export of the entry of a package that no other package uses, nor code that only tests use (a test counts as a use). Look for both in a review, with commented-out code, a `TODO` without a ticket and an option for the future.
- A dependency that the code needs when it runs is in `dependencies`, one that only the build, the tests or the type check need in `devDependencies`: a bundled package keeps what `dependencies` and `peerDependencies` name as imports and writes the rest into its output (`shared-config/vite/library.ts`).
- The commit hook (`.lintstagedrc.json`) runs `biome check --write` on the staged files and formats `.tsp` files. The type check, knip and the tests run in `make ci-check` and CI.
