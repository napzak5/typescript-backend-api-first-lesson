# Architecture Overview

The Beauty Salon Reservation System keeps the business of beauty salons: the
menu, the staff and their shifts, the customers and their charts, bookings,
sales and payments, points, reviews, products and stock. One API server
serves three browser applications. Two things are defined once, and the rest
is made from them or checked against them: the contract, written in
TypeSpec, says what passes between the applications and the server, and
PostgreSQL says what is stored.

## The Parts

```mermaid
flowchart LR
    portal["portal-app: customers"]
    admin["admin-app: salon staff and the platform operator"]
    dashboard["dashboard-app: sales reports"]
    api["API server: Express on Node.js"]
    db[("PostgreSQL")]
    smtp["SMTP server"]
    storage["Object storage, S3-compatible"]

    portal & admin & dashboard -->|"JSON over HTTP"| api
    api -->|"SQL"| db
    api -->|"mails"| smtp
    api -->|"signs URLs, reads, removes"| storage
    admin -->|"a file, with a signed URL"| storage
    portal -->|"a shared file, with a signed URL"| storage
```

- The applications are static files that run in the browser. They call the
  API through the client generated from the contract, which sends the access
  token and the language of the page (`Accept-Language`) with every request.
- The API decides on every request who is asking and what they may do; a
  screen that needs a session only chooses what to show. The links in the
  mails open pages of the portal.
- A file never passes through the API: the browser sends it to the object
  storage, and fetches it, with a URL the API signs for that one file.
- The server does not start without PostgreSQL. It contacts the SMTP server
  and the object storage only when a mail goes out or a file is looked at.

## Packages

An arrow means "depends on". Left out: `utility` (the `Result` type), and
`testing`, which only the tests use.

```mermaid
flowchart TB
    subgraph backend["backend"]
        server["apps/server: the composition root"]
        api["api: HTTP"]
        infrastructure["infrastructure: I/O"]
        domain["domain: the rules"]
        database["database: the schema, migrations, seeds"]
        generated["generated: the types of the contract"]
        config["config: the environment"]
    end
    subgraph frontend["frontend"]
        apps["portal-app, admin-app, dashboard-app"]
        shared["shared packages: ui, session, app-frame and the others"]
        client["api-client: generated"]
    end
    i18n["shared-i18n: the languages and the messages"]

    server --> api & infrastructure & domain & config
    api --> domain & infrastructure & generated
    infrastructure --> domain & database
    domain -->|"types only"| database
    domain --> generated
    database --> config
    apps --> shared & client
    shared --> client
    backend & frontend --> i18n
```

- The arrows point at the domain. It holds the use cases, the schemas, the
  mappers and the contracts of what it needs from outside (repositories,
  mail, file storage, hashing, tokens, the clock), and imports no package
  that does I/O. `infrastructure` implements the contracts; `api` turns a
  request into a call of a use case and its `Result` into a response. So a
  use case is unit-tested without HTTP, with stand-ins for the outside.
- `apps/server` is the composition root, the only code that reads the
  environment or ends the process. It connects to the database, creates the
  mailer, the file storage and the authenticator, and hands them to
  `createApp`, which creates the repositories once and mounts the routers.
  The integration tests build the same application with `createApp`.
- The frontend depends on nothing of the backend: the contract joins them,
  through the generated client, and the messages of `shared-i18n`.

## How the Types Are Made

```mermaid
flowchart LR
    subgraph contract["The contract"]
        tsp["specs/*.tsp"] -->|"tsp compile"| openapi["openapi.yaml"]
        openapi -->|"openapi-typescript"| generated["backend: generated types"]
        openapi -->|"orval"| client["frontend: api-client"]
        openapi -->|"redocly"| reference["API reference page"]
    end
    subgraph stored["The stored shape"]
        migration["SQL migration"] -->|"pnpm db:migrate"| postgres[("PostgreSQL")]
        postgres -->|"pnpm db:introspect"| schema["schema.ts, relations.ts"]
        schema -->|"pnpm db:generate-sql"| setup["sql/setup.sql"]
    end
    generated -->|"request and response types"| models["domain models"]
    schema -->|"row types, inferred"| models
    models --> mappers["mappers: where the two meet"]
    openapi -.->|"pnpm check:api-db"| schema
```

The two sides meet in the domain: a model takes its row type from
`schema.ts` and its request and response types from the generated ones, and
a mapper converts between them, so a changed column or a changed property
is a type error in a mapper.

## Request Flow

```mermaid
sequenceDiagram
    participant browser as Browser
    participant middleware as Middleware
    participant auth as authenticated
    participant handler as Handler
    participant usecase as Use case
    participant repository as Repository
    participant db as PostgreSQL

    browser->>middleware: request, with the access token and Accept-Language
    Note over middleware: request ID and logger, security headers, CORS, rate limit
    Note over middleware: the JSON body, on the route of an operation that defines one
    alt the body is not JSON, is over 100 kB or cannot be read
        middleware-->>browser: problem details, 415, 413 or 400
    end
    middleware->>auth: the route of the operation
    auth->>db: the session of the access token
    alt no valid access token
        auth-->>browser: problem details, 401
    end
    auth->>handler: the actor and the request
    handler->>usecase: the actor, the body as unknown
    Note over usecase: authorize, validate, write mapper
    usecase->>repository: rows, changes or the criteria of a list
    repository->>db: statements, a write in a transaction
    db-->>repository: rows
    repository-->>usecase: Result
    Note over usecase: read mapper
    usecase-->>handler: Result of an API model or a DomainError
    handler-->>browser: data, meta and links, or problem details
```

- Every request gets its ID and its logger first. The probes under
  `/api/system` are answered before the rate limit, so monitoring is never
  throttled. The body is read on the route of an operation that defines
  one, before its handler: a body that cannot be read is refused before the
  token is looked at, so every such route answers it alike, with or without
  a token, and an operation without a body reads none.
- Authentication is not a middleware: a router wraps the handlers that need
  a signed-in user with `authenticated`, and only a wrapped handler has an
  actor to give to a use case.
- What is left over (an unknown route, a defect) reaches the two handlers
  at the end of the chain, which answer with problem details too.

## Principles

- **API-first.** The contract comes before the code, and everything on both
  sides of it is made from it: the two cannot disagree about a shape without
  a type error, and the API reference is the contract itself.
- **The database is the source of the stored shape.** `schema.ts` is read
  back from the database and the row types are inferred from it; an API
  property has the name and the nullability of its column. Nobody keeps a
  second description of a table, and a mapper never renames.
- **Errors are values.** What can fail returns a `Result`: its signature
  says how it fails, and the compiler makes the caller handle it.
- **Sum types, matched exhaustively.** A new case of a state, a result or
  an error fails the build until every match handles it.
- **YAGNI.** Nothing is written for the future: code that nothing uses
  still has to be read and kept right, and nothing shows when it is wrong.

## Where the Rest Is

- The contract: `specs/`, and the page made from it, the
  [API reference](https://napzak5.github.io/typescript-backend-api-first-lesson/).
- The rules of each domain, and why: the requirement documents listed in
  [docs/README.md](./README.md).
- How a piece is built: the skills, for the backend
  [backend-domain](../.claude/skills/backend-domain/SKILL.md),
  [api-contract](../.claude/skills/api-contract/SKILL.md),
  [database-schema](../.claude/skills/database-schema/SKILL.md) and
  [backend-testing](../.claude/skills/backend-testing/SKILL.md), for the
  frontend [frontend-ui](../.claude/skills/frontend-ui/SKILL.md),
  [frontend-api](../.claude/skills/frontend-api/SKILL.md) and
  [frontend-testing](../.claude/skills/frontend-testing/SKILL.md), and for
  both [type-safety](../.claude/skills/type-safety/SKILL.md),
  [i18n](../.claude/skills/i18n/SKILL.md) and
  [requirements-docs](../.claude/skills/requirements-docs/SKILL.md).
- The conventions and the absolute rules: [CLAUDE.md](../CLAUDE.md).
- Setting up, the commands, and operating the server: the
  [README](../README.md), [development-workflow.md](./development-workflow.md),
  [env-configuration.md](./env-configuration.md) and
  [release-workflow.md](./release-workflow.md).
