---
name: requirements-docs
description: "Where a fact about the system is written, once: the contract (TypeSpec), the requirement document of a domain (docs/), a skill, or a comment at the code. How a requirement document is written: what it holds, what it leaves out, diagrams in Mermaid. Use it before writing or changing a document under docs/ or a `@doc` of the contract, and whenever a requirement changes."
---

# Requirement Documents

A fact is written once, in the place that changes together with it. A second
copy is the one that goes out of date.

## Where a fact is written

| Fact | Place |
|------|-------|
| A length, a count, a range, a default, the values of an enum, a status code | A decorator or a type of TypeSpec |
| What a property means, what `null` means | The `@doc` of the property |
| Who may call an operation, when it answers which status, the order and the filters of a list | The `@doc` of the operation |
| What a group of operations is | The description of its tag (`@tagMetadata` in `specs/main.tsp`), which names the document of the domain |
| A rule every operation shares | The description of the service (the `@doc` of the namespace `BeautySalon` in `specs/main.tsp`), and the `@doc`s of the shared models (`specs/models/_shared/`) |
| A rule across the operations of a domain, and its reason | `docs/<domain>.md` |
| Which address of an application is which screen, and who may use it | `docs/screens.md` |
| How something is built | A skill |
| Why a piece of code is as it is | A comment at that code |
| What happened: a migration, a former contract, a decision of the past | The history of Git |

- A rule that a decorator can state is a decorator, not a sentence, and no sentence says it again.
- A reason stands beside its rule: that of a rule of one property or one operation in its `@doc`, that of a principle of the domain (who handles it, what belongs to what) in the document.
- What several operations share is written on the first, and the others name it (`実行できるのは、カルテの一覧と同じ利用者です`).
- What every operation shares is said by the description of the service alone. Neither a `@doc` nor a document repeats it; an operation says where it differs.

## The texts of the contract

A `@doc` says what a client of the API observes, in Japanese. It reaches
`openapi.yaml`, the API reference (`pnpm build:api-reference`), the API
client and the backend types.

- It names no table, column, constraint, transaction or lock, and says nothing about what is implemented or what was changed.
- A namespace and an interface of operations carry no `@doc`: it reaches no generated file. What the group is belongs to its tag; who may call and what is answered, to each operation.
- The `@doc` of a model that is spread into the parameters of an operation (a search request) reaches no generated file either: it only names the operation that says the order of the list.
- A tag is declared in `specs/main.tsp`, in the place the API reference lists it at, with one sentence and the link to the document of its domain.
- The description of the service is Markdown: its headings are the entries of the menu of the API reference. A diagram is not drawn there; it is in a document.
- After a change of texts alone, the generated files differ in descriptions and comments only.

## The document of a domain

It holds what the contract cannot: the rules across operations, and why.
`docs/medical-charts.md` is the model. It is Japanese, in short sentences that
say one thing each, and it has only the sections it has something to say in:

| Section | What it says |
|---------|--------------|
| The opening | What the thing is, in a few sentences |
| 何をどこに持つか | What belongs to what, as an `erDiagram`, and what is kept elsewhere |
| 誰が扱えるか | The principle and its reason. The roles of each operation are in the contract |
| 確認の順序 | One `flowchart` for each order of the domain (most domains have one): what is checked after the checks every operation shares, in which order, and the status of each check. Where the domain departs from the shared order, it says so |
| A rule of its own (日付は今日まで) | A rule that several properties or operations share |
| 規則に合わない値の答え | The `field` and the `rule` of the refusals of the domain's own rules. The refusals every operation shares are not listed |
| 削除された…、同時に届いたリクエスト | What a client observes, not how it is done |
| 持たないもの | What is deliberately not there, and what stands in for it |
| 関連 | Where the contract of the domain is, and the documents it relies on, as a list |

It leaves out:

- sentences about the document itself: what it holds, what was moved where, how it came to be
- where the code is, and the layers of the implementation
- migrations, the names of constraints and indexes, locks and isolation levels
- the seed data, and which operations are implemented
- what the contract was before
- the texts of error messages (they are messages of `shared-i18n`)
- what every operation does alike (the description of the service says it)

## Diagrams

Every diagram is Mermaid (`erDiagram`, `flowchart`, `sequenceDiagram`,
`stateDiagram-v2`), never drawn with characters. The labels of a `flowchart`
are quoted; a `sequenceDiagram` draws quotation marks as part of the text, so
its messages are not. Render a diagram and look at it before it is committed.

## Changing a requirement

1. Find the one place of the fact with the table above and change it there. A rule of the contract is changed in TypeSpec (the skill [api-contract](../api-contract/SKILL.md)), and `pnpm generate` carries it to the generated files.
2. Check the statement against a test, not against the old text. A requirement that no test holds is the next one to go out of date: write the test with the change.
3. A rule that goes takes its sentence, its row and its part of a diagram with it. What is deliberately not there any more is said under 持たないもの.
4. A reason for code is a comment at that code, and it changes with the code.
5. Keep the headings that other documents link to. A new document gets its entry in `docs/README.md`, and the tag of its operations names it (`externalDocs` in `specs/main.tsp`).
6. Run `pnpm generate` and `pnpm format:check`, and read the texts in the API reference (`pnpm build:api-reference`).
