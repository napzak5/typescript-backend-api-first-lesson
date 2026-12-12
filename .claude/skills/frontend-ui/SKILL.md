---
name: frontend-ui
description: "How the screens of the frontend are built: tokens and CSS Modules laid out with CSS Grid, the shared components of @beauty-salon-frontend/ui and where a component belongs, forms, the screens that read and write through the API, the screens behind a session, of a salon and of a mailed link, and the stories. Use it before adding or changing a component, a form, a stylesheet, a token, a story or the markup of a screen under frontend/."
---

# Frontend UI

Styles are CSS Modules over the tokens of the theme, layout is CSS Grid, and
a component that more than one application uses is in a shared package. This
skill says what to do, in which order, and the rules that decide. It carries
no code: the file named is the model to read, and its comments say why. A
rule that a check enforces names the check.

Other skills: `frontend-api` (how code calls the API: the generated client,
the fetch function, the session and its refresh, the query client, reading
an answer with `answers`), `frontend-testing` (stories as tests, the
accessibility test, the tests against the real API, the browser tests),
`i18n` (adding a message) and `type-safety`. Which screens there are, at
which address, for whom, and the rules every screen keeps: `docs/screens.md`.
What a visitor sees of the languages: `docs/i18n.md`.

## Where things are

Paths are below `frontend/`.

| What | Where |
|------|-------|
| Tokens, typefaces, reset, bare elements; the checks of the style rules, of contrast and of the typefaces | `packages/theme/src/` |
| Shared components, the hooks that say a message, what a form was sent with (`form-values.ts`) | `packages/ui/src/components/<name>/`, `hooks/`, `utils/` |
| The rules of the values a form takes, with their sentences | `packages/fields/src/` |
| How an answer of the API is read | `packages/answers/src/` (skill `frontend-api`) |
| The session: sign-in, the guard, the account in the header, the security of an account | `packages/session/src/` |
| The start and the frame of an application | `packages/app-frame/src/` |
| What the screens of a salon share (admin, dashboard) | `packages/salon-screens/src/` |
| The preferences of a customer, written in the portal and the admin application | `packages/preferences/src/` |
| The language and the session the browser keeps, a file saved | `packages/io/src/libs/` |
| The names of the applications, the icons, the head of the page | `packages/brand/` |
| The screens of an application | `apps/<app>/src/<area>/`; routes in `App.tsx`, header links in `navigation.ts` |
| The catalogue (Storybook) of every package and application | `packages/ui/.storybook/` |

Folders are those of `CLAUDE.md`. What decides between two: a module in
`components/` only shows (what it shows comes in as props; no API, no
session, no router); one that knows any of them is in `screens/`, also when
it is no screen of its own (`apps/admin-app/src/customers/screens/with-customer.tsx`,
`apps/portal-app/src/preferences/screens/own-preferences.tsx`). A feature
with modules of several kinds has the same folders inside
(`packages/session/src/security/`). `src/` of an application holds
`main.tsx`, `App.tsx`, `navigation.ts`, `vite-env.d.ts`, their tests and
`__tests__/`; everything else is in an area.

## A token or a stylesheet

1. Find the token in `packages/theme/src/tokens.css`: its comments say what
   each group is for, and the four named gaps (`--space-frame`,
   `--space-parts`, `--space-content`, `--space-fields`) are used for those
   gaps instead of a step of the scale. A step is for what stands closer.
2. A new token is a purpose token over a palette value. A colour gets the
   pairs it is used in in `tokens.test.ts` (text 4.5:1; the edge of a
   control, the focus ring, a drawing 3:1). A token nobody reads is removed.
3. The stylesheet is `<name>.module.css` beside its component, written for a
   narrow screen first and widened at 40rem or 60rem.
4. Run `pnpm --filter @beauty-salon-frontend/theme test`.

Checked by `packages/theme/src/style-rules.ts` over every package and
application (`style-rules.test.ts`, part of `pnpm test`); the rule's name is
in brackets:

- CSS Modules only: no Tailwind, no class name written as a string (`no-tailwind`, `no-literal-class-name`). Classes are read with brackets (`styles['label']`) and joined with `classNames` of `packages/ui/src/utils/class-names.ts`.
- Layout is Grid, never flex, also in a `style` attribute (`no-flex`): there is one way to lay out, and every stylesheet reads alike.
- A colour is a token: nothing written out outside `tokens.css`; `transparent` and `currentColor` are no colour (`no-raw-color`).
- Components read purpose tokens; `--palette-*` is for `tokens.css` alone (`no-palette-token`). Spacing, radius and font size are tokens too; `0`, `1px` for a hairline and percentages are written out.
- `var(--x)` names a token, a property the stylesheet declares, or one its component sets (`unknown-token`). A variant is a set of local properties that the base class reads (`packages/ui/src/components/button/button.module.css`).
- Every class a component reads is defined, and every class defined is read (`unknown-class`, `unused-class`).
- The reset already takes every margin and every bullet: no `margin: 0`, no `list-style: none` (`repeats-the-reset`). A list that shows bullets is a `BulletList`.
- No width but 40rem and 60rem in a media query, and no `max-width` (`unknown-breakpoint`).

Rules no check sees:

- Write `minmax(0, 1fr)` for a track whose content may be long: a bare `1fr` grows with it.
- What follows each other like words (tags, a rating with its date, the buttons of `Actions` `flow`) is no layout: `inline-block` in the flow of the text (`packages/ui/src/components/tag-list/tag-list.module.css`). Inside a link such a box gets `text-decoration: inherit` (`apps/portal-app/src/bookings/components/booking-list/booking-list.module.css`).
- Pairs of a name and a value keep two columns at every width (`packages/ui/src/components/description-list/description-list.module.css`); rows that share columns use `subgrid` (`apps/portal-app/src/salons/components/salon-hours/salon-hours.module.css`).
- A grid does not wrap: a row that may not fit scrolls sideways (`packages/ui/src/components/navigation/`) or becomes a column below 40rem.
- A class names what the element is (`.label`) or the value of a prop (`.primary`), camelCase. A state is the attribute that says it (`:disabled`, `[aria-busy="true"]`, `[aria-current="page"]`), not a class.
- Logical properties (`inline-size`, `margin-inline`), `rem` for sizes, hover styles inside `@media (hover: hover)`.
- The focus ring is `global.css`'s: a component never removes an outline, and may move it with `outline-offset`.
- Only the theme uses cascade layers: a component's stylesheet is in none, and needs neither extra specificity nor `!important`.
- Type sizes and the height of a control are tokens (`--size-control` changes with the pointer); a stylesheet does not write the height of a control. What is typed into keeps `--font-size-control`.
- A long word breaks where the line ends on every page (`overflow-wrap` in `global.css`); no stylesheet says it again.
- A screen fits a window 320 pixels wide (WCAG 1.4.10): nothing sticks out of what it is in, a button's label goes on in a second line (never `white-space: nowrap`), and a new screen is added to `frontend/e2e/src/layout/narrow-screens.e2e.test.ts`.

## A shared component

Where it belongs:

- `@beauty-salon-frontend/ui` when two applications use it. It knows React and nothing else of the system: no API client, router, query library or word of a business domain. Its texts come in as props the screen has said; its own few words (close, back, required) are its messages.
- One application alone: `src/<area>/components/<name>/` of the application, catalogued under the application's name (`title: 'Portal/Salons/SalonHours'`), its examples in `examples.ts` beside the components. It moves to `ui` when a second application needs it; a second area of the same application imports it from the first (`ReviewContent` of `apps/portal-app/src/salons/components/`).
- What several applications share and `ui` may not know is a package of its own (`session`, `app-frame`, `salon-screens`, `preferences`): its `components/` only show and are catalogued; its `screens/` hand them their props and are tested against the real API.

How it is built (`packages/ui/src/components/button/` is the model):

1. Four files in kebab-case: `<name>.tsx`, `<name>.module.css`, `<name>.stories.tsx`, `<name>.test.tsx`.
2. `export const Name = (props: NameProps)` with `NameProps` exported. A wrapper of a native element extends `ComponentProps<'element'>`, passes the rest on and keeps a `className` it is given. A component with props of its own takes no `className`: what holds it places it.
3. An optional prop is `?: T | undefined` (`exactOptionalPropertyTypes`). The same thing has the same name everywhere: `label`, `description`, `pending`, `actions`, `tone` (a `Tone` of `utils/tone.ts`), `variant`.
4. A default is what most callers want, and a value equal to it is not written; what every caller gives is required; an option no caller uses is removed with its story and its test.
5. Variants are a union type, mapped with a `Record<Variant, string | undefined>` or matched `.exhaustive()`.
6. The element before ARIA (`button`, `a`, `label` with `input`, `table`, `dialog`, `nav`). A control has an accessible name. What the eye sees as a state is an attribute too (`aria-busy`, `aria-invalid`, `aria-current`). A button is `type='button'` unless given another type.
7. A state is said in a word: a `Badge` holds it and its tone only groups.
8. Stories (below), the test from them (skill `frontend-testing`), the export from `packages/ui/src/index.ts`, the checks, and a look at the catalogue.

## The language of the page

How a message is added is the skill `i18n`; the rules of what a visitor
sees are in `docs/i18n.md` (「画面の言語」, 「値の書き方」). On a screen:

- Every text is a message. `src/texts.test.ts` of every application and of every package that shows texts (`itShouldWriteItsTextsAsMessages`) fails on Japanese written in the source.
- The component that shows a text says it (`useSay` of `packages/ui/src/hooks/language.ts`); what is no component hands the `LocalizedText` on. A component of `ui` says its own words and takes the others as strings said by the screen; `notify` takes a message and says it where it is shown.
- A form keeps what it says as messages (`FormSays<LocalizedText>`); the component that shows the form says them with `useSaidForm` and gives `Form` or `FormDialog` the errors as it took them: the form moves the focus at a new `errors` object, and what is said anew in another language must not move it.
- The names of an enum of the contract that two applications say are `termMessages`, kept in a `Record<ModelsXType, LocalizedText>` so a value without a name does not compile; the component says them itself, with no function that only names them. A sentence another catalogue has is that message, and a name another catalogue's sentence puts in is in `names` of its catalogue (`portalBookingMessages.names`). Options named by messages are `NamedChoice`s said with `useSaidChoices` (`GENDER_CHOICES` of `fields`).
- A count is `countOf` of `ui`; a number, an amount, a day or a time is a format of `@beauty-salon-shared/i18n/formats`, imported as `formats`. No screen builds a format of `Intl` that depends on the language, nor writes a number with `toFixed`. What does not change with the language stays where it is: an `Intl` of a fixed locale that works something out and shows nothing (`sv-SE` for an ISO day, the parts of `en-US` for the offset of a time zone, `resolvedOptions().timeZone`, `supportedValuesOf`), the value a control of a form holds (`toFixed(8)` for a latitude), and the order of names (`localeCompare(…, 'ja')`, which the characters of the names decide, not the reader's language).
- A message never goes into a template literal, a `+` or a `join` (it is written `[object Object]`, and the type check does not see it): a sentence with a value is a function of the catalogue, and one with a link is the messages of its parts (`…WithLink`). The type check does not see two more places: an `Object.fromEntries` whose entries are no pairs (it returns `any`) and a record that is spread (`...record` loses its index signature). The errors of a form are built there, so their tests compare them with the messages.
- A change of the language loads nothing and moves no focus: the same screen says its texts anew.

## The frame of a screen

- `src/main.tsx` imports `@beauty-salon-frontend/theme/styles.css` and calls `startApplication` of `app-frame`. The admin and the dashboard application are a `StaffApplication` with the roles of their `App.tsx`; the portal puts `AppFrame` around its own `Routes`, ending with `NotFoundPage`. No package but `config` reads `import.meta.env`: the application hands the values over to the frame and the screens of a package.
- The name of an application is that of `applications` of `brand`, and names no environment (`EnvironmentBanner` does). The head of the page is written by the brand plugin (`packages/brand/src/vite.ts`), not by `index.html`.
- A screen is a `PageHeader`, then its content: one `h1`, headings one level down at a time. A screen is headed by what it does; only `StartScreen` shows the name of the application.
- **The heading of a screen is the same in every state** (loading, empty, failed), rendered by the same component: the frame names the document and moves the focus to the `h1` when the title changes (`useScreen` of `packages/ui/src/components/app-shell/screens.tsx`), and a heading rendered anew by another component loses the focus (`apps/admin-app/src/treatments/screens/with-treatment.tsx`). A screen named after what it reads shows `LoadingIndicator` alone until it has the name.
- **The focus moves in `useLayoutEffect`**, in the commit that shows where it goes, never in `useEffect` (`screens.tsx` says why).
- **A screen that stays and takes away what had the focus** (a step replaced by the next, a button that went with what it did, a form replaced under the same address) moves it to its heading with `useScreenHeadingFocus()`, and a part to the heading of its `Card` (`headingRef`), only after an answer to what the user did here (a ref), never after a read behind the screen (`apps/portal-app/src/bookings/screens/booking-detail-screen.tsx`).
- **A dialog whose opener goes away**: a dialog that closes gives the focus back to its opener while it is there (the browser). When the opener goes with the answer, the screen moves the focus to the heading of the part in its own layout effect after the dialog closed (story `ClosedByItsAnswer` of `dialog`); a dialog about a row that is gone is unmounted, not closed (`ReviewsSection` of `apps/portal-app/src/salons/screens/salon-screen.tsx`).
- Up to two actions of a screen are `actions`; with more, the main one is `actions` and the rest `otherActions`, which a narrow screen puts in a sheet. An action that opens a dialog of its own stays in `actions`.
- What goes somewhere is a link (`Link`, `ButtonLink`), what does something a button. The router's link is given once (`LinkProvider` in `AppFrame`). A link to another application is an `a` with its whole address, a value the application is given (skill `frontend-api`).
- One of several links or buttons with the same text has an `aria-label` that says which and holds the seen text; never text hidden by a stylesheet (a browser and jsdom name it differently).
- What is drawn differently on a narrow screen is drawn once (`useWideScreen` of `packages/ui/src/hooks/wide-screen.ts`); a change of look alone stays a media query.
- `Dialog`: a press on the overlay closes only a `kind='menu'`; the actions are in the order they are read, the one that changes nothing first; `open` is set to false in `onClose`; when the actions change each button has a `key` (`form-dialog.tsx`); no `scrollbar-gutter`.
- A notification (`notify`) says what was done and stays until closed or replaced; what went wrong with a form is an `Alert` in the form.
- A list of records is a `Table` (its first column, or `rowHeader`, heads the rows; `align: 'end'` for numbers), a list read one by one a `CardList`, a few sentences a `BulletList`. Cells keep one line but those of a text column (`wrap`); a sentence is not put in a cell: it follows the table.
- `null` is 「記録なし」, quietly (`NotRecorded`, `NOT_RECORDED`); 「なし」 (`NONE`) is what is none as a fact; a `null` the contract names as a state is said as that state.
- What somebody wrote in several lines is a `WrittenText`; an address somebody wrote is a link the page does not load (`rel='noreferrer nofollow ugc'`, `webAddressOf` of `fields`).
- A screen meant for paper hides what is for the screen alone, its `PageHeader` inside the same wrapper in every state (`OnScreen` of `apps/admin-app/src/sales/screens/receipt-screen.tsx`).

## A form

`apps/portal-app/src/account/` is the model (`screens/register-screen.tsx`,
`utils/account-flow.ts`).

1. Name each control as the property of the request (a path for a nested one, `preferences.notes`; the number of its row, `services.1.serviceId`), so that what the API names in `errors[].field` lands at its control.
2. A pure function reads the `FormData` into the request or into the errors (`readRegistration`), another turns the answer into what the form says (`afterRefusal`). Both are tested without a screen.
3. The function that calls the API answers a sum type and never rejects: skill `frontend-api`.
4. The screen sends with `useMutation`: `pending` while on its way, a second press does nothing, and what has to happen after the screen is gone is in `onSuccess` of the hook.

Rules:

- Every form is a `Form`, a `FilterForm` or a `FormDialog`: Enter sends, the first control with an error takes the focus, the buttons stand alike. The two that are neither (the booking form of the portal, the file of customers) say why in their description, and send and move the focus as `Form` does. A form with steps is a component of its own around a `Form` (`packages/session/src/components/sign-in-form/`).
- What a form offers is read with the record, as one answer: one of its reads unread is the form unread, so it never opens with half of its choices (`readOwnPreferencesToChange` of `apps/portal-app/src/preferences/api/preferences-api.ts`). A choice that belongs to something is offered with that name, in an order that does not change between reads (`staffChoicesOf`); a stored value the form cannot offer is neither shown nor sent, and stays stored. Without anything to offer there is no control, and a sentence says how to get one.
- A new record opens at the values the API would store without them (the defaults of the columns). A record another screen hands over comes in the address and is read before it is offered (`offeredSaleOf` of `apps/admin-app/src/customers/utils/points.ts`).
- The browser keeps the values (`name`, no `value`, `noValidate`). A value that decides which controls there are or what is offered is state of the form (`apps/portal-app/src/reviews/components/review-form/`); a missing control sends nothing.
- Only what cannot be right is checked before the API is asked (a missing value, a malformed one, a length); the rest is the API's, said at its control. A message says no more than the API does (sign-in, registration, a mail asked for).
- The rule of a value is written once, with its sentence, in `packages/fields/src/`, and no form writes the pattern or the sentence again. A length is counted in characters as the API counts them (`lengthOf`, never `text.length`), said by one of its sentences (`tooLong`, `tooLongOf`, `eachTooLongOf`, `neededWithin`), and a description names it with `upTo` and the constant the check uses. A password is counted by `packages/session/src/security/utils/password-rule.ts`. A rule two modules of a feature need is in one of them (`keywordError` of `salon-screens`).
- **A number typed by a person reads digits of full width and the commas between them** (`yenOf` of `apps/admin-app/src/bookings/utils/booking-entry.ts`); a code reads them too and drops the spaces.
- Every control has a `label`, never a placeholder alone. `description` and `error` are tied to it; an error says what to do, in text. `autoComplete` is required: the name HTML gives the value (`username` for the address one signs in with), else `off`.
- A password that is chosen is a `PasswordField` with `new-password`, asked once and never trimmed; the password of a sign-in is a `TextField` of the type `password`.
- The browser's controls are used (`select`, `type='date'`, radio buttons); no dropdown or date picker is built by hand.
- A choice that may not be made is not offered rather than disabled. One of a few in sight is a `RadioGroup` (`layout='columns'` for many short options, stacked for long ones or two), one that may be left out a `Select` with a `placeholder` that says so. A choice that moves something either way (points, stock) or gives power (the role of an invitation) starts unchosen.
- What cannot be changed later is chosen when the record is made and is a sentence in the place of its control after (the time zone of a salon, whom a review rates); where nothing can be sent there is no button, and a sentence says what to change. What the form cannot hold, or records without doing (the products of a treatment move no stock), is said where it is entered. Two controls that sound alike each say what they change and how it is undone.
- A long form has `FormPart`s (a `fieldset`; a `div` with `role='group'` fails the lint), two controls read together a `FieldRow`, and a form alone on a screen is one column (`--size-form-column`). A new kind of field is built from `packages/ui/src/components/field/`, a group of controls as `radio-group.tsx`.
- Rows that are added and taken away are kept by `useRepeatedRows` (`packages/ui/src/components/form-row/repeated-rows.ts`; model `packages/preferences/src/components/time-slot-fields/`). An empty row is not sent, a half filled one is an error, and what the API says of a row is then said about the attempt.
- A list written a line each is a `TextArea` read by `linesOf` of `fields`; values in one control are parted by commas of either width or 「、」 (`tagsIn`).
- A value that names another record is chosen, not typed (`apps/admin-app/src/customers/components/referrer-field/`): its dialog is rendered after the form, never inside it.
- A file is checked in the browser by the rules of the API, row by row for a file of records (`apps/admin-app/src/customers/utils/customer-file.ts`).
- What can be found out before sending is a button of the form that hands over `formValuesOf(event.currentTarget)`, not a submit (`checkLine` in `apps/admin-app/src/bookings/`), and what it found goes when a control it depends on changes.

## A screen that reads

`apps/portal-app/src/salons/` is the model (`screens/salon-search-screen.tsx`
for a list, `screens/salon-screen.tsx` for a record with its parts). How the
query is built over a function that never rejects is the skill `frontend-api`.

- **Four states:** a `LoadingIndicator` whose label says what is read, an `EmptyState` (nothing at all, or nothing for the conditions), the content, an `UnreadNotice` that reads again.
- **Every part of a page reads for itself**, with its own four states in its `Card`: a part that fails leaves the rest. A part that needs several reads says one thing (`whyUnread`).
- **The conditions of a search are in the address.** Pure functions read them, dropping what the API does not take without a word, and write them in one order, which is also the key of the query (`utils/salon-search.ts`). A search adds an entry to the history; a choice that only decides what is read replaces its entry (`apps/portal-app/src/bookings/utils/booking-choice.ts`).
- **The form of a search is a `FilterForm`** over `useFilterValues`, which follows the address; it gets no `key`. Its frame, its sheet, its buttons and 「条件を外す」 are the same in every list (`components/salon-search-form/`). One keyword alone is `KeywordSearch` of `salon-screens`.
- **A list goes on with 「さらに表示」**: `PagedList` of cards, `PagedTable` of a table. They move the focus to the first item a press added, once. The list of another search is another list and gets the search as its `key`; another order keeps the list until the new one is there (`keepPreviousData`).
- **A row that names other records** reads each once, under the key the page of that record reads it with (`apps/portal-app/src/bookings/screens/own-bookings-screen.tsx`), or with its page as one item (`readOwnReviews`); the customers of a page of the admin application in one request, and once more without those the API names as removed (`readCustomers` of `apps/admin-app/src/customers/api/customers-api.ts`). Rows wait for their names; a name that is not there any more is said in words and the row stays.
- Two reads that make one view are matched by a pure function of both (`loginOf` of `apps/admin-app/src/staff-accounts/utils/account-format.ts`, `menuOf` of `apps/admin-app/src/menu/api/menu-api.ts`): a refusal of either is said, and nothing is shown half.
- Views of one list are addresses of one screen, the links of a `Navigation` with a name of its own (`whenIn` of `apps/portal-app/src/bookings/utils/own-bookings.ts`).
- A list whose cursor may name a row that is gone (the devices of an account) reads again from its start when the API refuses the cursor (`endsWithGoneCursor` of `packages/session/src/security/utils/security-flow.ts`).
- A count over a period in which nothing happened says so instead of a table of zeros.
- **What is shown is worked out by pure functions** (`utils/salon-format.ts`), in the currency and the time zone of the salon, not of the browser.
- An ID of the address that is no ID is not asked for; a record that is not there has a heading that says so.
- Numbers the API counts one record at a time are read together, keyed by when their list was read (`readStaffRatings` in `apps/portal-app/src/salons/api/salons-api.ts`): for a short list alone.
- A public page offers more by who reads, a sum type of a pure function (`readerOf` in `apps/portal-app/src/reviews/utils/reader-flow.ts`). The way in names the page to come back to, which is followed only when it is a path of the application (`apps/portal-app/src/session/utils/sign-in-path.ts`).
- What somebody else changes is read whenever it is shown (`staleTime: 0`); what is offered (free times) is never shown from memory (`gcTime: 0` too).

## A screen that writes

The portal is the model: `apps/portal-app/src/bookings/`, `profile/` and
`reviews/`.

A change of a record:

1. A screen of its own (`…/edit`), opened with the record read anew: **the form opens with what the API holds now** (`isFetchedAfterMount`), and nothing is read behind an open form when the window or the connection comes back. A form that keeps reading keeps what it opened with apart (`Opened` of `apps/admin-app/src/own-profile/screens/own-profile-screen.tsx`). Model: `apps/portal-app/src/profile/screens/profile-screen.tsx`, `apps/admin-app/src/bookings/screens/with-booking.tsx`.
2. **It sends only what changed** against what it opened with, compared as it is sent (trimmed, empty as `null`, checkboxes as sets): `readProfileChange` in `utils/profile-flow.ts`. What somebody else changed meanwhile stays.
3. **A form sent as it opened calls nothing**: it says so (`NO_CHANGE_MESSAGE`, a notification of the tone `info`) and goes back.
4. A list the API replaces whole is sent whole and only when it changed, with what the form does not show (the days before today) as it was; before it replaces anything the screen reads the record again and replaces nothing that changed meanwhile (`attemptHoursChange` of `apps/admin-app/src/settings/api/hours-api.ts`). A value the API keeps when it is not sent is sent only when it changed.

Rules:

- One form for a new record and a changed one (`submitLabel` says which), and one title for every state of the screen.
- What a record offers is decided by pure functions that follow the API (`actionsOf` of `apps/admin-app/src/bookings/utils/booking-actions.ts`); the API decides again. What is not offered is said where it would be, with whom to ask; an address opened for a record that does not take the change says why in place of the form. An operation that is not for every role is offered by the role, and its address opened by another role says who may before it reads anything (`mayUndoSales` of `apps/admin-app/src/sales/utils/sale-changes.ts`). What the account may not do to itself is not offered. Who may change a record that the API reads to everybody is asked of the read: somebody else's is not found (`readOwnReviewToChange`).
- What leaves things open, or only brings back what is easily undone (back to the ledger, a lock lifted, a device signed out), is done at once; **what cannot be undone is asked first** in a `Dialog` or `FormDialog` that names the record and says what goes with it (`apps/portal-app/src/reviews/components/review-removal/`), and shows first what it will make (`mergedLedgerOf` of `apps/admin-app/src/customers/utils/customer-merge.ts`). The screen keeps which record was asked about apart from whether the dialog is open, so the dialog names it while it closes. A form in a dialog is new at every opening (a `key`).
- What a change undoes is said before it is made (a moved booking waits for the salon again: an `Alert` of the tone `info` above the form), and a way of several steps says the next after each (`voidableAfter` of `apps/admin-app/src/sales/utils/refunds.ts`).
- **Where a failure is said depends on what can be done**: what can be tried again stays in the dialog with what was typed; a refusal closes it, is said on the page and reads the record again (`afterCancellation` in `apps/portal-app/src/bookings/utils/booking-flow.ts`). A refusal about the record rather than a value is not said at a control (`isOfTheVisit` of `review-flow.ts`).
- **A refusal the API does not explain is read again, not guessed**: after a 409 or a 404 that may mean two things, the screen reads what it depends on and says which it was (`whyRefused` of `apps/admin-app/src/customers/utils/points.ts`), and a record the 409 may have made meanwhile is looked for and shown (the sale of a booking billed meanwhile). A 409 that does not say which value looks for it (`duplicateIn` of `customers-api.ts`). Two refusals of one status are told apart by the code of the problem, never by its text.
- A refusal of what was offered reads what is offered again (the free times; the choices of the menu at a 400).
- **After a write, the cache**: the record the next screen shows is written with what the API answered (`setQueryData`); the lists it was in are removed (`removeQueries`), reset when a list on the screen must read anew (`resetQueries`), or invalidated behind what is shown. A query the screen observes is set (and invalidated), never removed: a removed query takes the screen back to its loading indicator. One function of the area says it for every write (`afterReviewWrite` of `apps/portal-app/src/reviews/utils/review-cache.ts`, `forgetListsOf` of `apps/admin-app/src/sales/api/sales-api.ts`). Keys are nested so that one removal drops what a write changed (the pages under the key of the ledger, the movements under the key of their stock row), and the key of a list is no prefix of the key of a record. A list another area keeps with the default stale time is removed by every write of it (`paymentMethodsKeyOf`).
- The result is said with `notify`, then the screen changes; what follows from it is said there (the receipt after the last payment).
- A record gone when the write arrives (404) is written into its query as none, shown so, and the focus goes to the heading.
- A step that stands in the way is part of the screen, not an address (`ProfileStep` of `apps/portal-app/src/bookings/screens/booking-screen.tsx`). **A step that holds a secret is kept out of the address**, in state: a reload begins anew (`TwoFactorSetupScreen` of `packages/session/src/security/screens/two-factor-setup-screen.tsx`). What the API gives once is shown once, to be copied.
- A button that is on or off says so with `aria-pressed`; its answer is written where it was read, the row stays in place (`afterHelpfulCounted`).
- What a change will do is shown while the values change (`movedLines` of the move of a booking in `apps/admin-app/src/bookings/`).
- An export (how the file is saved: skill `frontend-api`): the button keeps the focus, what was saved is a notification naming the file, and why nothing was saved is an `Alert` beside the button, for the conditions it was asked under (`apps/admin-app/src/customers/screens/customer-ledger-screen.tsx`).

Rows chosen in a list (`apps/admin-app/src/customers/screens/customer-ledger-screen.tsx`):

- A row is chosen with a `Checkbox` of a hidden label in the first column, its name heading the row (`rowHeader`). The part above the table says how many are chosen, and what choosing is for before anybody is, so the table does not move.
- **A selection belongs to the search it was made under**: other conditions choose nobody, and going back does not bring it back. More than the API takes at once is said, and the buttons wait.
- **A write of the chosen reads them first and sends only what changes**; the API names every one that is missing at its place in the request (`ids.<n>`, `items.<n>.id`), and the screen lets them go and writes nobody (`goneOf` in `apps/admin-app/src/customers/api/customer-bulk-api.ts`).
- A write of many is one request; its refusal is said at the row it names (`afterRegistration`). A change of several records opens at 「変えない」 and sends only what was chosen (`ServicesChangeForm` of `apps/admin-app/src/menu/components/services-change-form/`).
- When the last chosen row goes with what was pressed, the heading of the part takes the focus.

## The screens that need a session

- Nobody is sent to a sign-in page: `RequireSession` shows the sign-in in place, at the address asked for. The admin and the dashboard application wrap every route (`StaffApplication`); a screen of the portal for customers alone wraps itself (`CUSTOMERS` of `apps/portal-app/src/session/utils/roles.ts`, `apps/portal-app/src/bookings/screens/booking-screen.tsx`).
- The roles decide what is shown; the API decides what is allowed, on every request. Behind the guard of the portal, 401 and 403 need no outcome of their own: they are a failure like the others (`apps/portal-app/src/session/utils/behind-the-session.ts`).
- Inside the guard a screen reads `useSignedInUser()`, whose `undefined` grants nothing; a screen that shows something to every state reads `useSession()` and matches all four. Signing out is `SessionAccount`'s.
- A role that may not use a screen is told so before anything is read (`useKeepsStaffLedger` of `apps/admin-app/src/staff/screens/with-staff-member.tsx`).
- The links of the header are a pure function of the role and the path (`navigationFor` in `apps/*/src/navigation.ts`): a link is current on every screen below it (`isAtOrBelow`), the salon is read from the path (`salonIdIn`), and no links draw no navigation. A screen of the account that belongs to a role is the last link.
- What the sign-in screen says besides the form is the application's (`signInNotice`, `signInHelp`).
- A screen of a package knows no router: it takes the addresses it leads to and a callback (`packages/session/src/security/`, placed by each application at its own address).

## The screens of a salon

`apps/admin-app/src/bookings/` is the model, with `packages/salon-screens/`.

- **The salon is in the address** (`/salons/:salonId/…`). `StartScreen` leads a member to the first screen of their salon (replacing its entry) and lets an administrator choose one; `useOwnSalon` and `NoSalonNotice` of `session` tell an account that belongs to none.
- **The salon of the address is read once, around the screens below it** (`WithSalon`): its name describes the `PageHeader`, its time zone and currency go to what is shown. Data of another salon is said with `OtherSalonNotice`; a record of another salon at this salon's address is not found, also where its routes are not below a salon (the salon of a treatment record is that of its booking).
- **The clock is the salon's**, in the portal too (`packages/salon-screens/src/utils/salon-time.ts`; `dateAt` of `apps/portal-app/src/salons/utils/salon-format.ts`): today, a time of day, a `datetime-local` read there and sent in UTC; days are sent as the moments they begin and end. **A time the clock of the salon does not have (the start of daylight saving time) is refused at the field**, never guessed. Only what belongs to no salon (an account, the day of birth of a customer) is on the clock of the browser.
- A day, a week or a period of a screen is in the address (`period.ts`, `StatisticsPeriod`), with `PeriodSwitch` to the one before and after.
- A screen of steps keeps its steps in the address, each search and choice an entry of its own, the step after a choice keyed by it (`utils/booking-entry.ts`).
- Nothing is asked without a keyword where the list would be the whole ledger.
- **An operation of a state** answers with the record: it goes into the query, the lists are removed, a notification says what was done, and the heading of the part 「状態」 takes the focus. A 409 is said on the page, closes the dialog and reads the record again.
- **The amounts are the API's**: a bill is shown as the API calculates it, only when it agrees with the lines on the screen (`apps/admin-app/src/sales/screens/checkout-screen.tsx`, `utils/checkout.ts`); where the API calculates nothing, the screen works an amount out by the API's rule while it is typed (`subtotalOf` of `apps/admin-app/src/purchase-orders/utils/order-entry.ts`). A document to print is a screen of its own, read whenever it opens.
- A record that a customer or a booking has once is below it (`/customers/:customerId/chart`, `/bookings/:bookingId/treatment/new`), and the page of its owner says by the owner's state whether it is there, can be made, or not. Making and changing it are two addresses; each, opened for what is not so, leads to the other (`apps/admin-app/src/charts/`).
- A ledger of the platform (the customers) is shown below a salon, which gives the clock and the part that counts. A record that leaves the ledger stays at its address and swaps what it shows (`HeadingAfterMove` in `apps/admin-app/src/customers/screens/customer-screen.tsx`).
- A report starts at the days its readers look at most, is read anew at every opening, and says under each part how it counts; a chart is `aria-hidden` beside the table that holds its numbers (`apps/dashboard-app/src/reports/`).
- A link to a file in the object storage is a plain `a`, not the `Link` of `ui`, which goes through the router (`apps/admin-app/src/attachments/`).

## The screens that a mailed link opens

`apps/portal-app/src/account/` (`/verify-email`, `/reset-password`,
`/accept-staff-invitation`) and `apps/portal-app/src/share/` (`/share`); the
token is in the fragment of the address.

- **The token is read once and taken out of the address** (`useMailedToken` of `apps/portal-app/src/account/hooks/mailed-token.ts`); what a screen shows of a token is keyed by it.
- **Opening the link changes nothing: a request that uses the token up is sent when a button is pressed** (`screens/verify-email-screen.tsx`).
- **A check that uses nothing up runs once when the screen opens**: a query keyed by the token, never stale and forgotten with the screen (`screens/reset-password-screen.tsx`).
- A token the API refuses is no value to correct: the screen says the link cannot be used, not why, and leads to a new one (`screens/mailed-link.tsx`).
- What a share link counts is loaded on a button; its password is asked for when the API refuses without one, and is no password of an account (`apps/portal-app/src/share/screens/shared-file-screen.tsx`).

## A story

- Every component has a story for every state worth seeing: each variant, disabled, pending, empty, with an error, with a long text. The test and the accessibility check run from them (skill `frontend-testing`).
- The meta is annotated, `const meta: Meta<typeof Button>`: `satisfies` is kept for Zod schemas.
- A component of an application is catalogued under the application (`'Admin/Customers/…'`); what the stories of several components share is in `examples.ts` beside them or `__stories__/`.
- `pnpm --filter @beauty-salon-frontend/ui run storybook` (port 6006) shows every package and application (`packages/ui/.storybook/main.ts`).

## How the packages are built

A package of components (`ui`, `session`, `app-frame`, `salon-screens`,
`preferences`) is built by `moduleLibrary()` of
`shared-config/vite/library.ts`, a file for each module with its stylesheet
beside it; the others by `bundledLibrary()`. The comments there say why. An application
builds from `dist/`; its dev server and the tests read the source through
the condition `@beauty-salon-frontend/source`. A package a module imports is
listed in its `package.json`; a new package's manifest is copied in
`Dockerfile.frontend`. `shared-i18n` is built first (`pnpm prepare:frontend`).

## Checks

```bash
pnpm --filter @beauty-salon-frontend/theme test   # style rules of every package and app, contrast, typefaces
pnpm test:frontend                                # every frontend test, the stories and the texts too
pnpm lint && pnpm format:check                    # Biome, the stylesheets too
pnpm build:prod && pnpm typecheck && pnpm knip
```
