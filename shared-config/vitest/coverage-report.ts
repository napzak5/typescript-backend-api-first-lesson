/**
 * The coverage of the packages, as a pull request is told it: a row for
 * each package with its four measures, what changed since the last run on
 * the main branch, and the files of a package below 100% that are not
 * covered. `scripts/coverage-report.ts` reads what Vitest wrote
 * (`coverage/coverage-summary.json` of each package) and writes what these
 * functions make of it. The sentences are Japanese, as the pull requests of
 * this repository are.
 */
import { relative } from 'node:path'

/** How much of one measure is covered. */
interface Count {
  covered: number
  total: number
}

/** The four measures of a coverage. */
export interface Totals {
  statements: Count
  branches: Count
  functions: Count
  lines: Count
}

/** What a run measured of a package. */
export interface Measured {
  totals: Totals
  /** The files that are not fully covered, by their path in the repository. */
  short: { file: string; totals: Totals }[]
}

/** The totals of the packages of an earlier run, and the commit it measured. */
export interface Baseline {
  commit: string
  packages: Record<string, Totals>
}

/** A run of the tests, and what there is to compare it with. */
export interface Run {
  /** Whether the tests passed: when they did not, nothing is measured. */
  testsPassed: boolean
  /**
   * What was measured of each package that was tested, by its path in the
   * repository; `null` for a package whose measuring left no summary.
   */
  measured: Record<string, Measured | null>
  /** The last run on the main branch, when its totals are still kept. */
  baseline: Baseline | null
}

/** The measures, in the order Vitest reports them. */
const MEASURES = [
  'statements',
  'branches',
  'functions',
  'lines',
] satisfies (keyof Totals)[]

/** The comment of a pull request that holds the report starts with this line. */
export const REPORT_MARK = '<!-- coverage-report -->'

/** No more files than this are listed: a comment of GitHub has a limit. */
const FILES_LISTED = 50

/** The packages of the backend and of the frontend; every other package is shared. */
const SIDES = [
  { title: 'バックエンド', prefix: 'backend/' },
  { title: 'フロントエンド', prefix: 'frontend/' },
]
const SHARED = '共有'

/** The properties of a value that is read from a file. */
const propertiesOf = (value: unknown): Map<string, unknown> =>
  new Map(
    typeof value === 'object' && value !== null ? Object.entries(value) : [],
  )

const countOf = (value: unknown): Count | null => {
  const properties = propertiesOf(value)
  const covered = properties.get('covered')
  const total = properties.get('total')

  return typeof covered === 'number' && typeof total === 'number'
    ? { covered, total }
    : null
}

const totalsOf = (value: unknown): Totals | null => {
  const properties = propertiesOf(value)
  const statements = countOf(properties.get('statements'))
  const branches = countOf(properties.get('branches'))
  const functions = countOf(properties.get('functions'))
  const lines = countOf(properties.get('lines'))

  return statements && branches && functions && lines
    ? { statements, branches, functions, lines }
    : null
}

const isFull = (totals: Totals): boolean =>
  MEASURES.every((measure) => totals[measure].covered === totals[measure].total)

/**
 * What the `coverage-summary.json` of a package says: its totals, and its
 * files that are not fully covered. `null` when the value is no such
 * summary. Vitest names a file by its absolute path; `root` is the
 * repository.
 */
export const measuredOf = (summary: unknown, root: string): Measured | null => {
  const properties = propertiesOf(summary)
  const totals = totalsOf(properties.get('total'))
  if (totals === null) {
    return null
  }

  const short = [...properties].flatMap(([file, value]) => {
    const ofFile = file === 'total' ? null : totalsOf(value)
    return ofFile === null || isFull(ofFile)
      ? []
      : [{ file: relative(root, file), totals: ofFile }]
  })

  return { totals, short }
}

/**
 * What an earlier run left for this one (`coverage-totals.json`); `null`
 * when the value is none.
 */
export const baselineOf = (value: unknown): Baseline | null => {
  const properties = propertiesOf(value)
  const commit = properties.get('commit')
  if (typeof commit !== 'string') {
    return null
  }

  const packages = [...propertiesOf(properties.get('packages'))].flatMap(
    ([name, value]): [string, Totals][] => {
      const totals = totalsOf(value)
      return totals ? [[name, totals]] : []
    },
  )

  return { commit, packages: Object.fromEntries(packages) }
}

/** What a run leaves for the next one to compare with. */
export const totalsToKeep = (
  commit: string,
  measured: Run['measured'],
): Baseline => ({
  commit,
  packages: Object.fromEntries(
    Object.entries(measured).flatMap(([name, of]): [string, Totals][] =>
      of ? [[name, of.totals]] : [],
    ),
  ),
})

/** A package in the table. */
interface Row {
  name: string
  /** Whether this run tested the package. */
  tested: boolean
  /** What the row shows: what this run measured, or what the last one did. */
  now: Totals | null
  /** What the last run on the main branch measured. */
  before: Totals | null
}

const rowsOf = ({ measured, baseline }: Run): Row[] => {
  const before = baseline?.packages ?? {}
  const names = new Set([...Object.keys(before), ...Object.keys(measured)])

  return [...names].sort().map((name) => {
    const tested = name in measured
    const last = before[name] ?? null

    return {
      name,
      tested,
      now: tested ? (measured[name]?.totals ?? null) : last,
      before: last,
    }
  })
}

const add = (one: Count, other: Count): Count => ({
  covered: one.covered + other.covered,
  total: one.total + other.total,
})

const sumOf = (all: Totals[]): Totals => {
  const nothing = { covered: 0, total: 0 }

  return all.reduce(
    (sum, totals) => ({
      statements: add(sum.statements, totals.statements),
      branches: add(sum.branches, totals.branches),
      functions: add(sum.functions, totals.functions),
      lines: add(sum.lines, totals.lines),
    }),
    {
      statements: nothing,
      branches: nothing,
      functions: nothing,
      lines: nothing,
    },
  )
}

/**
 * The share that is covered, in percent, cut after two decimals: 100 only
 * when all is covered. The product is a whole number, so the cut is exact.
 */
const percentOf = ({ covered, total }: Count): number =>
  total === 0 ? 100 : Math.floor((covered * 10_000) / total) / 100

const written = new Intl.NumberFormat('en-US', { maximumFractionDigits: 2 })

/** A difference, with its sign. */
const signed = (difference: number): string => {
  if (difference === 0) {
    return '±0'
  }
  return difference > 0
    ? `+${written.format(difference)}`
    : `−${written.format(-difference)}`
}

/** The cells of a row after its name: the four measures, and the lines that are measured. */
const cellsOf = (now: Totals, before: Totals | null): string[] => [
  ...MEASURES.map((measure) => {
    const share = percentOf(now[measure])
    const mark = share < 100 ? ' ❌' : ''
    // The difference of what is shown, so that the two agree
    const difference =
      before && Math.round((share - percentOf(before[measure])) * 100) / 100

    return difference === null
      ? `${share}%${mark}`
      : `${share}% (${signed(difference)})${mark}`
  }),
  before
    ? `${written.format(now.lines.total)} (${signed(now.lines.total - before.lines.total)})`
    : written.format(now.lines.total),
]

const line = (cells: string[]): string => `| ${cells.join(' | ')} |`

/** The row of several packages together. */
const sumRow = (title: string, rows: Row[], compared: boolean): string =>
  line([
    `**${title}**`,
    ...cellsOf(
      sumOf(rows.flatMap(({ now }) => (now ? [now] : []))),
      compared
        ? sumOf(rows.flatMap(({ before }) => (before ? [before] : [])))
        : null,
    ),
  ])

/** What follows the name of a package: why its row has no difference, or values that are not of this run. */
const noteOf = ({ tested, before }: Row, compared: boolean): string => {
  if (!tested) {
    return ' ＊'
  }
  return compared && before === null ? '（新規）' : ''
}

const packageRow = (row: Row, compared: boolean): string =>
  row.now === null
    ? line([`\`${row.name}\` ❌ 測れませんでした`, '—', '—', '—', '—', '—'])
    : line([
        `\`${row.name}\`${noteOf(row, compared)}`,
        ...cellsOf(row.now, row.before),
      ])

const tableOf = (rows: Row[], compared: boolean): string[] => {
  const sides = [
    ...SIDES.map(({ title, prefix }) => ({
      title,
      rows: rows.filter(({ name }) => name.startsWith(prefix)),
    })),
    {
      title: SHARED,
      rows: rows.filter(({ name }) =>
        SIDES.every(({ prefix }) => !name.startsWith(prefix)),
      ),
    },
  ]

  return [
    '| パッケージ | Statements | Branches | Functions | Lines | 測った行 |',
    '|---|--:|--:|--:|--:|--:|',
    ...sides.flatMap((side) =>
      side.rows.length === 0
        ? []
        : [
            sumRow(side.title, side.rows, compared),
            ...side.rows.map((row) => packageRow(row, compared)),
          ],
    ),
    sumRow('全体', rows, compared),
  ]
}

/** The files that are not fully covered, with how much of each measure is not. */
const filesOf = (measured: Run['measured']): string[] => {
  const files = Object.values(measured).flatMap((of) => of?.short ?? [])
  if (files.length === 0) {
    return []
  }

  return [
    '',
    '<details>',
    '<summary>カバーされていないところがあるファイル</summary>',
    '',
    '数は、カバーされていない数です。',
    '',
    '| ファイル | Statements | Branches | Functions | Lines |',
    '|---|--:|--:|--:|--:|',
    ...files
      .slice(0, FILES_LISTED)
      .map(({ file, totals }) =>
        line([
          `\`${file}\``,
          ...MEASURES.map((measure) =>
            written.format(totals[measure].total - totals[measure].covered),
          ),
        ]),
      ),
    ...(files.length > FILES_LISTED
      ? ['', `ほか ${written.format(files.length - FILES_LISTED)} ファイル`]
      : []),
    '',
    '</details>',
  ]
}

/** What the report says first: whether the change may be merged as it is. */
const verdictOf = (rows: Row[]): string => {
  const tested = rows.filter((row) => row.tested)
  const short = tested.filter(({ now }) => now === null || !isFull(now))

  if (tested.length === 0) {
    return 'この変更は、どのパッケージのテストも動かさないので、測っていません。'
  }
  return short.length === 0
    ? `✅ 測った ${tested.length} パッケージは、すべて 100% です。`
    : `❌ 100% に届いていないパッケージがあります: ${short.map(({ name }) => `\`${name}\``).join('、')}。このままでは、マージできません。`
}

/** The report of a run, as Markdown. */
export const coverageReport = (run: Run): string => {
  const title = [REPORT_MARK, '## カバレッジ', '']
  if (!run.testsPassed) {
    return [...title, '❌ テストが通らなかったので、測っていません。', ''].join(
      '\n',
    )
  }

  const rows = rowsOf(run)
  const compared = run.baseline !== null

  return [
    ...title,
    verdictOf(rows),
    '',
    ...(rows.length === 0 ? [] : [...tableOf(rows, compared), '']),
    run.baseline
      ? `- 括弧の中は、\`main\` での前回の計測（\`${run.baseline.commit.slice(0, 7)}\`）との差です。`
      : '- 比べる前回の計測がありません（`main` での計測がまだないか、保存の期限を過ぎています）。',
    ...(rows.some(({ tested }) => !tested)
      ? ['- ＊ は、この変更では測っていないパッケージで、前回の値です。']
      : []),
    '- どのパッケージも、Statements、Branches、Functions、Lines のすべてが 100% でなければ、チェック Coverage は失敗します。',
    ...filesOf(run.measured),
    '',
  ].join('\n')
}
