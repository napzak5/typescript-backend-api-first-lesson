---
name: i18n
description: "How a text that is told in more than one language is added: the message catalogues of shared-i18n (`text({ en, ja })`), the sentences of an error of the API (the headline, the rule of a schema with `asOneString`, the names of entities, the reasons of conflicts), a mail in the language of its request, a text of a screen said with `useSay`, the formats of a value, and the tests that fail on a text written as a string. Use it before adding or changing a message, a mail, a format or a language under shared-i18n/, backend/ or frontend/."
---

# Languages

The product is written in English and Japanese. What a client of the API and
a visitor of a page observe is in `docs/i18n.md` and `docs/email.md`; this
skill says how a text is added. It carries no code. The models to read: the
salons for an error (`messages/api/salon.ts`, `schemas/salon.schema.ts`, the
use cases of `business-logic/salon/`), `business-logic/auth/register.usecase.ts`
for a mail, and `frontend/packages/ui/src/components/unread-notice/` for a
component that says a text.

## The package

`shared-i18n/src/` is `@beauty-salon-shared/i18n`. A test is beside the module
it tests.

| Folder | What it holds | Read as |
|--------|---------------|---------|
| `languages/` | `Locale`, `LOCALES`, `LANGUAGE_NAMES`; the language of an `Accept-Language` header and of the languages of a browser; `LocalizedText`, `text`, `textIn`; `asOneString`, `textOfOneString` | `@beauty-salon-shared/i18n` |
| `formats/` | How a value is written in each language | `…/formats` |
| `messages/api/` | What the API says: `problems.ts`, `entities.ts`, `rules.ts`, `mails.ts`, and one file for a domain, named as its folder of `business-logic/` | `…/messages/api` |
| `messages/ui/` | What the shared parts of the screens say, and the words of the business (`terms.ts`) | `…/messages/ui` |
| `messages/portal/`, `dashboard/`, `admin/` | What an application says: a file for an area, and files for its parts | `…/messages/<application>` |
| `messages/written.ts` | How the catalogues write a count, a list and sentences one after the other | inside the package |

- The package depends on no other package and uses nothing of the browser or of Node.js (`types` of its `tsconfig.json` is empty), so it runs in both. `Intl` is part of the language.
- There is one entry for who says it: a screen is shipped no message of the API, and the API none of a screen.
- Tests and development servers read it from source. A type check reads the built types: build `shared-i18n` before checking a package that uses it.
- A domain that says no headline of its own has no file (`customer-booking` says those of `booking`).

## A message

- A message is `text({ en, ja })`: one that lacks a language does not compile. One whose words depend on a value is a function of the value that returns a `LocalizedText`. A new file of messages is exported from the `index.ts` of its folder.
- The language is decided where the text is answered or shown, with `textIn`. Everything before that hands the message on as it is, never a string of one language.
- A value in a sentence (a status, an ID, a number, the name of a property, an address) stands in every language as it is. A function takes values and the names of what is meant (`'complete'`, `'sale'`), never parts of a sentence: what a language does differently (a list, one and many, the word for an action) is made inside the message. `bookingMessages.statusDoesNotAllow` and `referredTo` are the models.
- A number in a sentence is written with a format (`numberOf`), and a count with `countOf` of `written.ts`.
- A message made from values gets a row in `MADE` of the `messages.test.ts` of its folder, with the values and the sentence in both languages: the test fails until it has one. A catalogue with a test of its own beside it (`mails.test.ts`, `admin/share-links.test.ts`) is named in `TESTED_APART`.

## A sentence of an error of the API

`sendProblem` (`api/src/shared/responses.ts`) sends every error, and it alone
decides the language (`languageAsked`). The contract names that language in
`Content-Language` of `ProblemResponse`; `Accept-Language` is no parameter of
an operation, because it would add an argument to every function of the
generated client (as `X-Request-Id`).

| Error | Where its sentence is written |
|-------|-------------------------------|
| `validation` | The domain: the headline, and the message of every issue |
| `notFound`, `alreadyExists` | The domain names the thing with a message of `entities.ts`; the API layer makes the sentence (`problemMessages`) |
| `conflict` | The domain: a message of the file of the domain the sentence is about, told as it is |
| The other kinds, and the errors of the HTTP layer | `problems.ts` |
| `database`, `storage` | `message` is English, for the log; the response says the title alone |

- **Headline.** One for a thing, in the file of its domain, also where several domains say it (`customerMessages.invalidCustomerId`). The use case, the function that reads an ID (`models/<domain>.ts`) and the function that reads a query (`routes/<domain>/_shared/query.ts`) give it to `parseWith`. Each of them gets a row in `use-case-headlines.test.ts`, `id-headlines.test.ts` or `query-headlines.test.ts`, which fail without it.
- **What Zod says by itself** (a type, a length, a format) needs nothing. `parseWith` checks an input that breaks a rule once more in Japanese and pairs the issues by their place, so a schema reads neither the clock nor a random number: a rule about now is checked by the use case, which takes the clock.
- **A rule of a schema with a message** gives it to Zod as `asOneString(<message>)`, and `parseWith` reads it back. A schema of a request is read through `parseWith` and nowhere else. A sentence written as a string in a schema fails `schemas/__tests__/schema-messages.test.ts`.
- **A rule a use case checks itself** (what a request names is not there, the stored row, the clock) puts the message into the issue as it is. `notFound(field, message)` of `business-logic/booking/_shared/plan.ts` is the model.
- A message one domain says is in its file; one that two domains say is in `rules.ts`. A schema and a use case that say the same rule say the same message.
- A function, and a result of a repository, that carries a sentence carries the message.
- What the database holds is read with `parseStored`, never with `parseWith`. Its description is English, for the log.
- No screen tells a 409 by its sentence. Two screens of the admin application look for a value in one (`customers/utils/customer-file.ts`, `customers/api/customer-bulk-api.ts`): there the value stands between spaces, as it is, in every language.
- A test compares the error with the name or the message in it, not its `type` alone: a wrong name passes a test of the type, and no table guards this. `saidOfBrokenRules` of the fixtures of the domain package returns what a validation error says of each rule.

### How the sentences are written

- A Japanese sentence has no 「。」 at its end; two sentences have one between them.
- `Must be …` is 「〜にしてください」, `Must not …` is 「〜にはできません」 or 「〜は指定できません」, and `Must name a …` is 「〜を指定してください」, in a message named by what is to be named (`aCustomer`).
- What the request points at is 「この〜」 (「このサロンのスタッフを指定してください」); an ID that points at nothing is told 「存在する〜を指定してください」. A thing that is looked for by the ID of its owner is 「この ID の〜」.
- The Japanese words are those of the other sentences of the API (顧客, スタッフ, 売上, 支払い, 発注, 施術記録, カルテ), and a word the API has not said yet is that of the screens (void 取り消し, no-show 無断キャンセル, dismiss 却下, acknowledged 確認済み, erase 消去). A mail says 「サインイン」 and 「サインアウト」, as the screens do.
- The English names of the entities and the English sentences stay as the API has always said them.

### A new kind of error

1. A case of `DomainError` or of `HttpError`.
2. Its `title`, and its `detail` when the API layer writes it, in `problems.ts`.
3. A branch of the `match` of `toProblem` in `problem-details.ts`: the status, the code, the sentence. It is `.exhaustive()`.
4. The rows of `problem-details.test.ts`, in both languages.

## A mail

1. The subject and the body go into `mailMessages` (`messages/api/mails.ts`). A body made from values is a function, with a row in `MADE` of `mails.test.ts`. A link stands alone on its line.
2. A function of `_shared/mails.ts` of the domain makes the `Mail`: the recipient, the language, the subject and the body. A link is made from `publicAppUrl`, and a secret goes into the fragment.
3. The use case has `mailer: IMailer` among its dependencies and takes `language: Locale` as the last argument of `execute`. It calls `mailer.deliver` after its write succeeded and does nothing differently around it: the response is the same whether a mail goes out or not.
4. The handler passes `languageAsked(req)`, and `createApp` gives the use case the mailer.
5. The unit test of the use case checks the mail that is handed over (recipient, language, subject, link), when none is, and that a request in English is mailed in English. The integration test of the endpoint checks that `Accept-Language: ja` is mailed in Japanese (`createTestApp({ mails })`).

A mail keeps every language until it is sent: `writtenMail` writes it in its
language, in `SmtpMailer` and in the mailer of the tests.

## A text of a screen

The rules are in the skills `frontend-ui` ("The language of the page") and
`frontend-testing`. In short:

1. The message goes into `messages/<who says it>/`: `ui/` for a shared package, `<application>/<area>.ts` for an application. A new folder of an application is also an entry of `exports` in `package.json` and of `vite.config.ts`.
2. The component that shows the text says it with `useSay` of `ui`. What is no component hands the message on.
3. The name of a value of an enum that more than one application says is a word of the business (`termMessages`); its English is the short, common word that matches the Japanese one.
4. The tables of `messages.test.ts`: `MADE` for a message made from values, `PUNCTUATION` for a sign that parts values, `WRITTEN_ALIKE` for a word every language writes alike (`VIP`). A sentence with a link is the messages of its parts (`…WithLink`).
5. `src/texts.test.ts` of the package or the application fails on a text written in Japanese in its source. The component is tested on a page in English too.

## A value

- A number, an amount, a day and a time are written by the formats of `@beauty-salon-shared/i18n/formats`, which return a `LocalizedText`. Nothing else builds a format of `Intl` that depends on the language.
- A new format goes beside its kind in `formats/`, through `inEachLanguage` and a formatter of `formatters.ts`, with a test of both languages.
- A counting word and a unit are words of a message. The units of the size of a file are the format's.
- A test writes what it expects by itself, with `Intl`, and not with the format it tests.

## A new language

1. `Locale` and `LOCALES` in `languages/locale.ts`: every `text({ … })` stops compiling until it has the language. `asOneString` and `textOfOneString` of `one-string.ts` list the languages in one order.
2. `ZOD_IN` of `parseWith`.
3. `LanguageType` of the contract, then `pnpm generate`: `sendProblem` does not compile until then.
4. `LANGUAGE_NAMES`, with the name written in that language.
5. `inEachLanguage`, and the formats that are put together language by language (`dayWithWeekdayOf`, `monthDayOf`, `shortDayOf`, `momentWithWeekdayAt`, `placeOf`). The compiler does not point at `rangeIn` and `timeSlotsOf` of `formats/times.ts`, which write every language but Japanese as English.

## Checks

```bash
pnpm --filter @beauty-salon-shared/i18n test   # the catalogues and their tables
pnpm build && pnpm typecheck                   # the users read the built types
pnpm test                                      # the schemas, the headlines, the texts of the screens
```
