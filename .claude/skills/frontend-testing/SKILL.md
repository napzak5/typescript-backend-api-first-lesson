---
name: frontend-testing
description: "How frontend code of this repository is tested: which kind of test a subject gets (a component from its stories with an accessibility test for each, a pure function or a hook, code that calls the API with a made-up answer, a screen or a function against the real API on a real database, a browser test of the built applications), the rules of each kind, the tools of @beauty-salon-frontend/testing, the commands and the test to read as the model, and the checks of the style rules, the texts and the token contrast. Use it before writing or changing a story, a *.test.tsx, a Vitest configuration, a browser test or the test helpers under frontend/."
---

# Frontend Testing

What a user meets is tested as the user meets it: a component from the
stories the catalogue shows, a screen against the real API on a real
database, a critical path through the built applications in a real browser.
Where the real API can give an answer, nothing stands in for it. This skill
says which kind of test a subject gets and the rules of each; it carries no
code. The model named for each kind is the test to read, and the tools of
`frontend/packages/testing` and `frontend/e2e/src/support` say in their
comments what they do and why.

Elsewhere: how components and screens are built, the skill `frontend-ui`;
how frontend code calls the API, `frontend-api`; messages and languages,
`i18n`; the tests of the backend, `backend-testing`.

## Which kind of test

| Subject | Kind | Model |
|---------|------|-------|
| A component | Its stories, composed and run by Vitest in jsdom, an accessibility test for each | `frontend/packages/ui/src/components/button/button.test.tsx` |
| A pure function: what a form does with its values and the answer, what a screen makes of its address and of what it read | Unit test | `frontend/packages/session/src/utils/sign-in-flow.test.ts`, `frontend/apps/portal-app/src/salons/utils/salon-format.test.ts` |
| A module without markup (configuration) | Unit test in Node | `frontend/packages/config/src/env/env.test.ts` |
| Code that calls the API, for answers the real API cannot be made to give | Unit test, `fetch` stubbed | `frontend/packages/session/src/session.test.tsx`, `frontend/apps/portal-app/src/account/api/account-api.test.ts` |
| A screen, an application with somebody signed in, code as it meets the API | `*.integration.test.tsx`, against the real API | `frontend/packages/session/src/screens/sign-in.integration.test.tsx` |
| What somebody who is not signed in sees of an application; its start; its entry | `App.test.tsx` in a `MemoryRouter`; started in jsdom; no API | `frontend/apps/portal-app/src/App.test.tsx`, `frontend/packages/app-frame/src/screens/start-application.test.tsx`, `frontend/apps/portal-app/src/main.test.tsx` |
| A critical path once, and what only a browser shows | `frontend/e2e`, `*.e2e.test.ts`, Playwright | `frontend/e2e/src/admin/sign-in.e2e.test.ts` |
| The style rules, the texts as messages, the contrast of the tokens | The checks, below | |

## Every test

- Names are English sentences that begin with `should`; the body has `// Arrange`, `// Act`, `// Assert`.
- A test is beside the module it tests, in the folder of the module's kind ("Folders" in `frontend-ui`); the integration test of a screen is in `screens/`. What the tests of an area share is in its `__tests__/` (`arrangements.ts`, `screens.ts`); what packages share is a tool of `@beauty-salon-frontend/testing`, imported by a name of `exports` in its `package.json`, and never written again in a test file.
- Elements are found as assistive technology finds them: `getByRole` with the accessible name, `getByLabelText` (an input of type `password`, `date` or `time` has no role), `getByText`. No test ID, no query by class.
- What is said about a value is asserted as assistive technology hears it: `toHaveAccessibleDescription`, `aria-invalid`, `toBeRequired`; an error of a radio group on the group, the focus on its first button.
- Act through user-event, and cover with the keyboard everything a pointer does. A date is set on its control with `fireEvent.change` (jsdom has no picker), and so is a value too long to type.
- No module is replaced: no `vi.mock`. A dependency is a prop, or the provider the component really uses. An environment variable is set with `vi.stubEnv`.
- Wait for what appears (`findBy…`, `waitFor`), never for a duration. Assert on an element when it is found: after the next action it may be gone, so two moments are two tests, or values kept before the action.
- jsdom applies no stylesheet, lays nothing out and paints nothing: assert the attribute or the class a style hangs on, and leave the look to the catalogue and the browser tests. What the setup gives jsdom, and what it leaves to a browser, is said in each file of `frontend/packages/testing/src/setup/`.
- The page of a test has chosen no language and its browser is set to `ja-JP` (`frontend/packages/testing/src/setup/browser-languages.ts`), so a test names what it finds in Japanese. A component whose texts are messages is tested in English as well: `languageStore.choose('en')` before it is drawn, `localStorage.clear()` after. A day or a time expected in English is written by the test with `Intl`, never with the format the screen uses.
- A function that reads the values of a form or the answer to it is tested against the sentences of both languages written out, not against the message it should return: a test that compares the message with itself misses a wrong sentence.
- The longest text a form takes is written in characters outside the basic plane (`'𠮷'.repeat(255)`): the API counts each as one (`frontend/packages/fields/src/lengths.test.ts`).
- A parameter of a test file is never named `after` or `before`: Biome (`noDuplicateTestHooks`) takes a call of it for a hook.
- A new check is shown to fail before it is trusted: break what it guards (write the flex, remove the label, pale the token). A new integration or browser test is run a few times: one that waits for the wrong thing passes once and fails the next.

## A component, from its stories

Every component. A story is one state of it: the catalogue shows it and the
test renders the same story, so what is tested is what is shown.

1. Write `<name>.stories.tsx`: one story for each state worth seeing (a state a test needs and no story shows is a missing story), the meta annotated with its type (`Meta<typeof X>`, not `satisfies`), every callback `fn()`, the texts as the interface says them in Japanese.
2. In `<name>.test.tsx`, compose the stories (`composeStories`); the first line of the `describe` is `itShouldBeAccessibleInEveryStory(stories)`.
3. Draw with `await Story.run()` (it runs the play function, and replaces what was drawn before; `run({ args })` changes an arg), act with `userEvent` of `storybook/test`, assert.
4. A form with a one-line control declares `itShouldBeSentByTheEnterKey(story, control)`. A form that the copy of user-event cannot send that way (`frontend/packages/testing/src/stories/enter-key.ts` says which) is sent with Enter in a browser test, or in the integration test of its screen.

- `storybook/test` has no `render`: a state that other props reach is a story of its own (`WithChoiceRefused` in `frontend/packages/ui/src/components/form/form.stories.tsx`), a state that needs a step a `play` function; one shared by stories is a `NonNullable<Story['play']>`.
- The catalogue of `ui` shows the stories of every package and application (`frontend/packages/ui/.storybook/main.ts`); the title of a story of an application names it. A component that shows a model of the API takes its examples from `components/examples.ts` of its area, typed as the generated models (`frontend/apps/portal-app/src/salons/components/examples.ts`).
- A component generic in its data is shown through a wrapper with the type filled in (`BookingTable` in `frontend/packages/ui/src/components/table/table.stories.tsx`).
- A story the catalogue shows at the width of a phone is drawn at that width in its test (`atTheWidthOfTheStory`); a test sets a width with `setWindowWidth`.
- A `label` is pressed with `fireEvent.click`: user-event copies the click with the `view` of the document, which under Vitest is the global object of Node, and jsdom refuses it. That the focus then moves to the control is seen in a browser.
- In a dialog, look inside it (`within(getByRole('dialog', { name }))`); Escape is the `cancel` event; a closed dialog stays in the document, so what is counted is counted inside the element meant. The focus kept inside, the inert page and the focus given back are browser tests.
- A component that moves the focus after a press is also shown a change no press asked for: a second button in the wrapper of its story, pressed with `fireEvent.click`, which moves no focus (`frontend/apps/portal-app/src/bookings/components/booking-list/booking-list.test.tsx`). That the focus moved in the commit that showed the change is tested from a layout effect (`frontend/packages/ui/src/components/app-shell/app-shell.test.tsx`).
- What moves the focus in a dialog is shown by a story that opens it and sends its form as the screen does (`Answering` in `frontend/apps/portal-app/src/reviews/components/review-report/review-report.stories.tsx`).
- testing-library takes every `header` for a banner. Where a page has several regions of one role, or the header has the same link, look inside `within(screen.getByRole('main'))`.
- A link of a story has no router: assert its `href`. A name is never built from text that a stylesheet hides: jsdom and a browser join it differently.
- A button that is on or off is found by `pressed`, or asserted on `aria-pressed`; a heading that takes the focus with `toHaveFocus()` and `tabindex='-1'`.
- A file a link saves is read with `savedFiles()`; a table that scrolls is given a size (`vi.spyOn(HTMLElement.prototype, 'scrollWidth', 'get')`, then `vi.restoreAllMocks()`).
- A play function finds what a component of `ui` says itself by its name in the language of the page (`frontend/packages/ui/src/__stories__/said.ts`); a story whose play function presses a Japanese name is drawn first and English chosen inside `act` after it (`frontend/apps/portal-app/src/reviews/components/review-report/review-report.test.tsx`).
- A form whose texts are messages says its errors anew, without moving the focus, when the language changes (`frontend/packages/session/src/components/sign-in-form/sign-in-form.test.tsx`). That a component says its texts anew is shown once, for the hook (`frontend/packages/ui/src/components/not-recorded/not-recorded.test.tsx`).
- A chart hidden from assistive technology is tested from its story (`frontend/apps/dashboard-app/src/reports/components/trend-chart/trend-chart.test.tsx`), its table on the screen.

## Accessibility

- Every story: `itShouldBeAccessibleInEveryStory`. Every state a screen reaches in an integration test: `findAccessibilityViolations()` is `[]`; the stories cover the parts, the screen the whole. Every screen a browser test reaches: `expectSoundPage(page)`.
- The rules are WCAG 2.2 AA (`frontend/packages/testing/src/accessibility/accessibility.ts`). Contrast is off in jsdom; it is checked on the tokens and in the browser (below), and the accessibility panel of the catalogue shows it for one story.

## A pure function, a hook, a module without markup

- The values a form was sent with are `formOf` and `formOfEntries` of `@beauty-salon-frontend/testing/forms`; a test lays out a `FormData` itself only for a form whose rows it has to lay out.
- A hook is drawn with `renderHook` inside a `QueryClientProvider` of `queryClientOfATest()`. For what must never be shown, keep every value the hook returned and assert on all of them.
- `App.test.tsx` keeps what needs no API; everything behind the sign-in, and a route that reads as it opens, is in `App.integration.test.tsx`.

## Code that calls the API, with a made-up answer

Only for what the real API cannot be made to give: the order and the number
of requests, the renewal of a session, too many requests, an error of the
server, no answer, a status the contract does not name (502 to 504 with a
body that is no JSON), for which a function answers `failed` and does not
reject, and a change between two reads that a screen test cannot arrange
(`frontend/apps/admin-app/src/products/api/products-api.test.ts`). What a
user does on a screen is tested against the real API.

- The tools are `@beauty-salon-frontend/testing/answers`: `answering` stands in for `fetch`, the answers are written as the API writes them, `UNREAD`, `UNWRITTEN` and `OUTSIDE_THE_CONTRACT` are the rows of an `it.each`, `asked` and `sent` read what was asked and sent.
- One table of the operations and one of the answers show that every operation reads every answer. A function that reads is also asked its parameters and its cursor, and how it reads a list to its end (`frontend/apps/portal-app/src/salons/api/salons-api.test.ts`).
- The expectation of `asked(fetched)` is the whole list, so it also says what was not asked for. A test does not read `fetched.mock.calls` itself but for headers (the token, an upload to a storage).
- A test builds an answer itself only where the answer is its subject (a file, a body of the storage, the links of a record), and never wraps `data` itself.
- The made-up answers are compared with the generated types in `frontend/packages/api-client/src/made-up-answers.test.ts`. A schema with which a test reads an answer `satisfies` the generated type, but in `testing`, which cannot depend on the client.
- The session is written with `sessionStore.write`, and `localStorage` cleared after. Another tab is `changeInAnotherTab`, a browser that refuses its storage `refuseStorage`. Every request carries `accept-language`.
- An answer that must be seen on its way takes time (a `setTimeout` in the stand-in): TanStack Query delivers its notifications in batches.
- The module of the fetch function holds the renewal under way: a test that needs a fresh one loads it anew (`vi.resetModules()` and a dynamic `import`).
- A body cut off half way is a `Response` whose `arrayBuffer` rejects (`CutShort` in `frontend/apps/portal-app/src/share/api/share-api.test.ts`): jsdom has no `ReadableStream`.

## A screen or a function against the real API

A file `*.integration.test.tsx` runs the code as it is, against the
production application of the backend on a real PostgreSQL with the seed
data: nothing is replaced. The global setup starts the test server of the
backend (`backend/packages/api/src/__tests__/test-server/`), and
`frontend/packages/testing/src/api/setup.ts` gives every file an API of its
own, opened to no origin, and every test a fresh copy of the database. A
run needs a PostgreSQL (`TEST_DATABASE_URL`, or a container) and Docker for
the object storage; when the server cannot start, the run fails before the
first test with the reason above the error.

1. Render the application at an address (`renderAt(path)` of its `src/__tests__/screens.tsx`; `openAs` in the admin application), or a screen inside what it stands in: `queryClientOfATest()`, `NotificationProvider`, `AppShell` when the title or the focus is asserted.
2. Sign in on the screen (`signInAs`) when signing in is the subject; with `signIn(…)` of the session package when it only has to have happened.
3. Arrange what the seed data lacks as the person who would do it: through the screen, or a request with `fetch` and that person's access token, asserting its status. A statement (`testApi().query`) is for what neither can bring about: time that has passed, rows in numbers, a failure, a change between two reads; where it could be a request, its comment says why.
4. Work the screen with `userEvent.setup()` of `@testing-library/user-event`, assert what the user sees, then what is stored where no screen shows it, and `findAccessibilityViolations()` in every state the screen reaches.

- Seed data is named by the constants of `@beauty-salon-frontend/testing/seed`, which `frontend/packages/testing/src/fixtures/seed.integration.test.ts` holds against the seed data, never by a name or an address written in the test; the password is `testApi().seedPassword`. A record the seed data has in a state is looked for, not named (`visitToReview` in `frontend/apps/portal-app/src/reviews/__tests__/arrangements.tsx`). What a test counts leaves out what the seed data had before it began.
- What a test reads from its database is `idOf`, `idsOf`, `countOf`, `dayFromToday` or `salonIdOf` of `@beauty-salon-frontend/testing/api`, or a Zod schema of its own. Values go in `values` (`$1`), never into the text. No statement drops a constraint: what the database refuses, the application could not have stored.
- A failure is arranged in the database, never in the answer: `refuse`, `takeAway`, `giveBack`, `unreadable`, `whenAskedFor` (`frontend/packages/testing/src/api/failures.ts`). Which table to take away is read from the repository of the operation; the column made unreadable is one that keeps the order of the list and that no check of the table ties to another. After `giveBack`, the test reads again as the user does (`readAgain(user)` of the screen tools) and sees the content.
- A date is relative to today in the database (`dayFromToday`, `(now() at time zone 'Asia/Tokyo')::date + n`) and never written out; times are worked out for the time zone of the salon.
- An order is never that of rows written at one moment: give the rows moments of their own, or read the expected order from the database as the API orders it.
- The tools of `@beauty-salon-frontend/testing/screens` read a screen (`rowsOf`, `columnsOf`, `termsOf`, `optionsOf`, `notifications`, `address()`, `firstSight()`); a test that leaves a cell out says which and why in a function of its own over `rowsOf`. A row with a checkbox holds its hidden label in the first cell.
- What waits its turn, or an `Alert`, is found by its role on the element around the text, or by its text (`getByText(…)`, `toHaveRole('status')`): the frame keeps an empty `status` region in `main`.
- Two answers come in either order: wait for each part that is asserted, and find a link of the header of a page shown without a session before pressing it.
- A wait for a text waits for the whole text: `toHaveTextContent` takes a part, so wait with `findByText` or compare `textContent` with `toBe`.
- The waits and timeouts of these tests are set in `api/setup.ts`. Wait with `findBy…` and `waitFor` of Testing Library, never with `vi.waitFor`: it reads none of these settings and gives up after one second, which a request to the real API can take on a busy machine.
- A request may be watched (`vi.spyOn(globalThis, 'fetch')`, which calls the real one) and read with `asked` and `sent`, also to show that opening a screen asks for nothing; it is never answered by the test. The test keeps the lines it is about with `filter`, and a file that keeps the same lines more than once names its filter (`ofThePreferences`).
- An area whose texts are messages has one `describe` of its integration tests on a page in English (`frontend/apps/portal-app/src/bookings/screens/bookings.integration.test.tsx`): English is chosen before the page is drawn and `signInAs(email, 'en')` signs in on it (`frontend/apps/dashboard-app/src/App.integration.test.tsx`), or chosen inside `act` after the sign-in (`frontend/apps/admin-app/src/App.integration.test.tsx`).
- What only a role is refused is asserted at its address too (`frontend/apps/admin-app/src/sales/screens/sale-changes.integration.test.tsx`).
- The focus is asserted as soon as what it goes to is there; the focus on the heading of a screen once the screen shows what it read.
- Somebody who is offered nothing has nothing to wait for: first wait for what decides it (`frontend/apps/portal-app/src/reviews/screens/review-readers.integration.test.tsx`).
- A test that spies restores in `afterEach` (`vi.restoreAllMocks()`).
- A refusal the screen cannot bring about is tested where the answer can be made up, and the comment at the top of the file says what is not met there and where it is (`frontend/apps/portal-app/src/preferences/screens/preferences.integration.test.tsx`).
- A screen of a package that every application uses is tested in that package, its callbacks `vi.fn()` (`frontend/packages/session/src/security/screens/security.integration.test.tsx`); the applications test where it stands and the ways to it. What every application behind a session does is tested once (`frontend/packages/app-frame/src/screens/staff-application.integration.test.tsx`).
- Every test costs a reset of the database: what needs no API stays a test of the stories.

| When | Model |
|------|-------|
| A search or a record at an address: what is shown and `address()`; an address typed by hand or naming nothing; another record or a search read before shows nothing of the first | `frontend/apps/portal-app/src/salons/screens/salons.integration.test.tsx` |
| More rows than the seed data has: one statement with `generate_series`, the rows they stand on in the same statement, a moment apart | `insertReviews` in `frontend/apps/portal-app/src/reviews/__tests__/arrangements.tsx` |
| A list that grows in steps is read when whole | `listNamed` in `frontend/apps/portal-app/src/bookings/screens/own-bookings.integration.test.tsx` |
| A time to book: the day arranged in the database; another customer books meanwhile through the API | `frontend/apps/portal-app/src/bookings/screens/bookings.integration.test.tsx` |
| A form that changes a record: what another wrote meanwhile stays, a form sent as opened writes nothing, it opens with what is stored now, nothing is read behind it | `frontend/apps/portal-app/src/profile/screens/profile.integration.test.tsx` |
| What a write made, in the commit that shows the next screen (`firstSight()`), with the client that keeps what it read (`asTheApplicationKeeps()`) | `profile.integration.test.tsx`, `expectListReadAnew` in `own-bookings.integration.test.tsx` |
| A reading the first sight races is held until it was asserted | `holdReadingsOf` in `frontend/apps/admin-app/src/customers/screens/customer-points.integration.test.tsx` |
| A change between two reads, made as the second is asked for; a read held until the test lets it, or until the screen drew the answer before it | `removeTheSalonWhenAskedFor` in `frontend/apps/portal-app/src/reviews/screens/own-reviews.integration.test.tsx` |
| A role, a member or a salon changed meanwhile | `frontend/apps/admin-app/src/customers/__tests__/arrangements.ts` |
| The page after the first fails where its order puts the failure | `frontend/apps/admin-app/src/inventory/screens/movement-failures.integration.test.tsx` |
| A record in a state, or gone, is a row as the operation that led to it writes it | `frontend/apps/admin-app/src/bookings/__tests__/arrangements.ts` |
| Rows written at one moment compared sorted; a range of days asserted at both ends | `frontend/apps/admin-app/src/customers/screens/customers.integration.test.tsx` |
| A screen that swaps what it shows at one address (removed, brought back), asserted on both sides | `frontend/apps/admin-app/src/customers/screens/customer-history.integration.test.tsx` |
| What a form offers, against the database in the order of the form; the requests of a form that reads several things (`asked(fetched)` filtered) | `frontend/apps/portal-app/src/preferences/screens/preferences.integration.test.tsx` |
| What a change sent (`sent(fetched)`): what was changed and nothing else; a removal: what is said, the row gone, the rows left and their count, the focus | `own-reviews.integration.test.tsx` |
| A press the API counts: the row, the table, the requests; an order arranged with a tie; what an account did before, asked of the API | `review-readers.integration.test.tsx` |
| An area in several files with one module of arrangements; who the screens are for (`describe.each`) | `frontend/apps/portal-app/src/reviews/screens/review-screens.integration.test.tsx` |
| A write the API keeps a version or a balance of, arranged with it | `recordVersion`, `arrangePoints` in `frontend/apps/admin-app/src/customers/__tests__/arrangements.ts` |
| A file read late or refused; a write of many asserted on the rows it left alone | `frontend/apps/admin-app/src/customers/screens/customer-bulk.integration.test.tsx` |
| Sales arranged as the checkout writes them; printing (`window.print`) | `frontend/apps/admin-app/src/sales/screens/sales.integration.test.tsx` |
| Sums of a report written out from sales the test wrote; days by the clock of the API | `frontend/apps/dashboard-app/src/reports/screens/sales-report.integration.test.tsx` |
| A screen a mailed link opens: rendered at the path and fragment of `testApi().mailedLink(to)` | `frontend/apps/portal-app/src/account/screens/account.integration.test.tsx` |
| Two-factor authentication: `testApi().authenticatorCode(secret, 1)` | `frontend/packages/session/src/security/screens/two-factor.integration.test.tsx` |
| Another device, a change made elsewhere, nothing sent | `frontend/packages/session/src/security/screens/security.integration.test.tsx` |
| A file uploaded and read back from its link; a kind the control refuses (`applyAccept: false`) | `frontend/apps/admin-app/src/attachments/screens/attachments.integration.test.tsx` |
| A file the page saves (`savedFiles()`) | `frontend/apps/admin-app/src/customers/screens/customer-export.integration.test.tsx` |
| The clipboard of `userEvent.setup()`; a share link | `frontend/apps/admin-app/src/share-links/screens/share-links.integration.test.tsx`, `frontend/apps/portal-app/src/share/__tests__/arrangements.ts` |

## A browser test

The slowest test, and the one that says least about where a fault is. A
behaviour is tested here when jsdom cannot show it, or once as a whole path:

| In a browser test | In an integration test |
|-------------------|------------------------|
| A critical path, once, from the address bar to the database | Every state of a screen: each message, refusal and role |
| What is laid out and painted: the width of a phone, nothing sticking out, no flex, contrast, a dialog over its page | The accessibility rules that need no layout |
| The focus as the browser moves it: Tab through a form, a dialog, the heading after a change | Which element has the focus after an action |
| A reload, a second tab, the address bar, back and forward | |
| A link that leaves the page: a mail, another application | The screen it opens, rendered at its path |
| That a page may call the API at all (CORS), and that a build calls the API it was built for | |

`frontend/e2e/playwright.config.ts` says how a run is made: one API, opened
to the origins of the three applications, the applications built for it and
served on ports 4100 to 4103, one worker, no retries, a fresh database after
every test. A build reads the workspace packages as they were last built:
`pnpm test:e2e` builds them first, `playwright test` does not. A run needs
a PostgreSQL as the integration tests do, and refuses to start when one of
the ports is taken; `make ci-check` and the CI job "E2E Test" run it, and
the job keeps the report and the traces of a failed run.

1. The file is `frontend/e2e/src/<folder>/<subject>.e2e.test.ts`, in `admin/`, `dashboard/` or `portal/` for the screens of that application, `applications/` for what is asked of each, `layout/` for the shared parts. A test that ends in another application is with the screens it is about.
2. `test` and `expect` come from `src/support/fixtures.ts`, never from `@playwright/test`.
3. Arrange with the fixture `api` (what `testApi()` is in jsdom), or with the `request` fixture and a Zod schema; a statement for what neither a screen nor the API does.
4. Work the page with the locators and steps of `src/support/` (`screen.ts`, `sign-in.ts`): a control is worked with a step of `screen.ts`, and a part of the page is found with `part`, never with `getByRole('region')`. A test presses a key of its own only when the key is its subject (the order of Tab, Escape, the arrows).
5. Assert with the assertions that wait; never wait for an amount of time. Check every screen reached with `expectSoundPage(page)`, and add a new screen to `src/layout/narrow-screens.e2e.test.ts`.

- The browser is set to Japanese (`locale` in `playwright.config.ts`). A page in English is opened with `openInLanguage(page, 'en')`, or chosen in an open page with `chooseLanguage` (`src/support/language.ts`).
- Where things stand is asserted by their edges (`edgesOf`, `boundingBox()`), measured once the typefaces have come; a measure of the test's own waits for `document.fonts.ready` too. What has to fit a phone is tested at `{ width: 390, height: 844 }` on the record with the longest values; what a stylesheet draws on a part of an element is asserted on that part (`toHaveCSS`).
- The browser draws no scrollbars: what depends on their room is in a file whose browser draws them (`src/layout/dialog-scrollbar.e2e.test.ts`).
- A colour is never written into a test: compare the control with itself before the state, once it stopped changing, with the pointer moved away (`surfaceOf` in `src/portal/review-readers.e2e.test.ts`); `not.toHaveCSS` passes on a colour on its way.
- A name that is part of another name is asked for whole (`{ name, exact: true }`).
- The modules of `frontend/e2e/src` that are no tests are application code for the lint: `node:assert` stands in for `throw`.
- What several files arrange is a module of `src/support/`; what one file arranges stays in it.

| When | Model |
|------|-------|
| A form with the keyboard: Tab in reading order, Space on a box, Enter sends, Enter in a `textarea` begins a line | `src/portal/mypage.e2e.test.ts` |
| A dialog with the keyboard: Enter opens it, its first control has the focus, Escape, the focus back, Tab through its actions | `src/portal/own-bookings.e2e.test.ts`, `src/portal/two-factor.e2e.test.ts`, `tabToTheSendButton` in `src/portal/review-readers.e2e.test.ts` |
| A dialog with nothing to type | `src/portal/reviews.e2e.test.ts` |
| Rows added and taken away; controls on one row with an error; a time is filled | `src/portal/preferences.e2e.test.ts` |
| A radio group: Tab to it, Space, the arrow keys | `src/portal/reviews.e2e.test.ts`, `time` in `src/support/bookings.ts` |
| A state in the address: back, forward, reload, a second tab; `selectOption` gives no focus | `src/portal/salons.e2e.test.ts` |
| A public page that signs in on the way | `src/portal/bookings.e2e.test.ts` |
| A mailed link, into another application | `src/portal/account.e2e.test.ts` |
| Another device (`browser.newPage()`); a password or a second factor asserted at the next sign-in | `src/portal/security.e2e.test.ts` |
| Every screen 320 pixels wide; the shared parts at a width | `src/layout/narrow-screens.e2e.test.ts` |
| A dialog over its page | `src/layout/dialog.e2e.test.ts` |
| Another time zone (`timezoneId`) | `src/admin/bookings.e2e.test.ts` |
| What is printed (`page.emulateMedia`) | `src/admin/checkout.e2e.test.ts` |
| A way of several steps, the database read once at the end | `src/admin/sale-changes.e2e.test.ts` |
| A record the test makes, across two ledgers | `src/admin/customers.e2e.test.ts` |
| A file chosen with the keyboard; a download | `src/admin/attachments.e2e.test.ts` |
| An image at an address of the web (`page.route`) | `src/admin/treatment-photos.e2e.test.ts` |
| The clipboard (`grantPermissions`); a link opened in a page of its own | `src/admin/share-links.e2e.test.ts` |
| The language of the page | `src/applications/language.e2e.test.ts` |

## The checks

- The style rules, for every package and application: `frontend/packages/theme/src/style-rules.test.ts`, in `pnpm test`. The rules are in `frontend-ui`.
- The contrast of the colour tokens: `frontend/packages/theme/src/tokens.test.ts`, 4.5:1 for text on its background and 3:1 for the edge of a control. A new pair of tokens used so is added there.
- The dependencies of the typefaces, their imports and `--font-family` agree: `frontend/packages/theme/src/typefaces.test.ts`.
- Every package and application that shows a text has `src/texts.test.ts`, which calls `itShouldWriteItsTextsAsMessages(import.meta.dirname)` (`frontend/packages/ui/src/texts.test.ts`).

## Configuring a package

- `vitest.config.ts` calls `frontendTests` of `@beauty-salon-shared/config/vitest`; `shared-config/vitest/package-tests.ts` says what every package gets.
- `unit: { environment: 'jsdom' }` for markup. `stories: true` where tests compose stories, with `storybook`, `@storybook/react-vite` and `@testing-library/react` as dev dependencies; `ui` gives the preview of the catalogue in its own `vitest.setup.ts` instead.
- `pool: 'vmThreads'` where setting up the DOM for every file takes most of the run (`ui`, `admin-app`, `portal-app`); `isolate: false` will not do, as the next file sees what the last one drew. `vitest doctor` measures the pools. Integration tests keep the default.
- `integration: {}`, the script `"test:integration": "vitest run --project integration"`, and the dev dependencies `@beauty-salon-frontend/testing` and, for a screen that is worked, `@testing-library/user-event`.
- Coverage is measured over the unit and the integration tests together; below 100% `pnpm test:coverage` and the CI job Coverage fail, for every package and application, and no pull request is merged without that job. The job writes a comment on the pull request with every package and what changed since `main`. What no test reaches is reached by a test, or not written: a branch the types allow and that never happens gets a comment and optional chaining, not code. Code that only another package's tests run gets a test in its own package.

## Commands

```bash
pnpm --filter @beauty-salon-frontend/ui test            # unit tests of one package (test:watch while writing)
pnpm test:frontend                                      # unit tests of every frontend package
pnpm --filter @beauty-salon-frontend/admin-app test:integration   # against the real API, one package
pnpm test:integration                                   # every integration test, backend and frontend
pnpm --filter @beauty-salon-frontend/session test:coverage        # unit and integration tests, and their coverage
pnpm test:coverage                                      # the same for every package
pnpm test:e2e:install                                   # once, and after Playwright was updated
pnpm test:e2e                                           # builds the frontend packages, then every browser test
pnpm --filter @beauty-salon-frontend/e2e exec playwright test src/admin/sign-in.e2e.test.ts   # one file
pnpm --filter @beauty-salon-frontend/e2e exec playwright show-trace test-results/<test>/trace.zip
```
