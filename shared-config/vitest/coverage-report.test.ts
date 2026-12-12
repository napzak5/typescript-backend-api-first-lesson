import { describe, expect, it } from 'vitest'
import {
  baselineOf,
  coverageReport,
  type Measured,
  measuredOf,
  REPORT_MARK,
  type Totals,
  totalsToKeep,
} from './coverage-report'

/** Totals of which so many of each measure are covered, of so many. */
const totals = (covered: number, total: number): Totals => ({
  statements: { covered, total },
  branches: { covered, total },
  functions: { covered, total },
  lines: { covered, total },
})

/** A package of which everything is covered. */
const full = (total: number): Measured => ({
  totals: totals(total, total),
  short: [],
})

/** A count as Vitest writes it. */
const counted = (covered: number, total: number) => ({
  total,
  covered,
  skipped: 0,
  pct: 100,
})

/** The totals of a file or of a package as Vitest writes them. */
const summarized = (covered: number, total: number) => ({
  lines: counted(covered, total),
  statements: counted(covered, total),
  functions: counted(covered, total),
  branches: counted(covered, total),
})

describe('measuredOf', () => {
  it('should read the totals of a package, and its files that are not fully covered by their path in the repository', () => {
    // Arrange
    const summary = {
      total: { ...summarized(9, 10), branchesTrue: counted(0, 0) },
      '/work/repository/backend/packages/api/src/covered.ts': summarized(6, 6),
      '/work/repository/backend/packages/api/src/short.ts': summarized(3, 4),
    }

    // Act
    const measured = measuredOf(summary, '/work/repository')

    // Assert
    expect(measured).toEqual({
      totals: totals(9, 10),
      short: [
        { file: 'backend/packages/api/src/short.ts', totals: totals(3, 4) },
      ],
    })
  })

  it('should leave out a file whose counts are none', () => {
    // Arrange
    const summary = {
      total: summarized(4, 4),
      '/work/repository/src/odd.ts': { lines: counted(1, 2) },
    }

    // Act
    const measured = measuredOf(summary, '/work/repository')

    // Assert
    expect(measured).toEqual({ totals: totals(4, 4), short: [] })
  })

  it.each([
    ['nothing', null],
    ['a text', 'total'],
    ['a value without totals', {}],
    ['totals that lack a measure', { total: { lines: counted(1, 1) } }],
    [
      'a count that is no number',
      { total: { ...summarized(1, 1), lines: { covered: '1', total: 1 } } },
    ],
    [
      'a count without its total',
      { total: { ...summarized(1, 1), lines: { covered: 1 } } },
    ],
  ])('should be null for %s', (_, summary) => {
    // Act
    const measured = measuredOf(summary, '/work/repository')

    // Assert
    expect(measured).toBeNull()
  })
})

describe('baselineOf', () => {
  it('should read the commit and the totals of the packages, without a package whose totals are none', () => {
    // Arrange
    const kept = {
      commit: 'dd5b97f7c0ffee',
      packages: {
        'backend/packages/api': totals(10, 10),
        'frontend/packages/ui': { lines: { covered: 1, total: 1 } },
      },
    }

    // Act
    const baseline = baselineOf(kept)

    // Assert
    expect(baseline).toEqual({
      commit: 'dd5b97f7c0ffee',
      packages: { 'backend/packages/api': totals(10, 10) },
    })
  })

  it('should read no package from a value that names none', () => {
    // Act
    const baseline = baselineOf({ commit: 'dd5b97f7c0ffee' })

    // Assert
    expect(baseline).toEqual({ commit: 'dd5b97f7c0ffee', packages: {} })
  })

  it.each([
    ['nothing', null],
    ['a value without a commit', { packages: {} }],
    ['a commit that is no text', { commit: 1, packages: {} }],
  ])('should be null for %s', (_, kept) => {
    // Act
    const baseline = baselineOf(kept)

    // Assert
    expect(baseline).toBeNull()
  })
})

describe('totalsToKeep', () => {
  it('should keep the totals of the packages that were measured, and none of a package that left no summary', () => {
    // Arrange
    const measured = {
      'backend/packages/api': {
        totals: totals(9, 10),
        short: [
          { file: 'backend/packages/api/src/short.ts', totals: totals(3, 4) },
        ],
      },
      'frontend/packages/ui': null,
    }

    // Act
    const kept = totalsToKeep('dd5b97f7c0ffee', measured)

    // Assert
    expect(kept).toEqual({
      commit: 'dd5b97f7c0ffee',
      packages: { 'backend/packages/api': totals(9, 10) },
    })
    expect(baselineOf(JSON.parse(JSON.stringify(kept)))).toEqual(kept)
  })
})

describe('coverageReport', () => {
  it('should say that nothing was measured when the tests did not pass', () => {
    // Act
    const report = coverageReport({
      testsPassed: false,
      measured: {},
      baseline: { commit: 'dd5b97f7c0ffee', packages: {} },
    })

    // Assert
    expect(report).toBe(
      [
        REPORT_MARK,
        '## カバレッジ',
        '',
        '❌ テストが通らなかったので、測っていません。',
        '',
      ].join('\n'),
    )
  })

  it('should show every package under its side with the sums, and what changed since the last run on main', () => {
    // Act
    const report = coverageReport({
      testsPassed: true,
      measured: {
        'shared-i18n': full(300),
        'frontend/packages/ui': full(2000),
        'backend/packages/api': full(1250),
        'backend/apps/server': full(100),
      },
      baseline: {
        commit: 'dd5b97f7c0ffee',
        packages: {
          'backend/apps/server': totals(100, 100),
          'backend/packages/api': totals(1000, 1000),
          'frontend/packages/ui': totals(2010, 2010),
          'shared-i18n': totals(300, 300),
        },
      },
    })

    // Assert
    expect(report).toBe(
      [
        REPORT_MARK,
        '## カバレッジ',
        '',
        '✅ 測った 4 パッケージは、すべて 100% です。',
        '',
        '| パッケージ | Statements | Branches | Functions | Lines | 測った行 |',
        '|---|--:|--:|--:|--:|--:|',
        '| **バックエンド** | 100% (±0) | 100% (±0) | 100% (±0) | 100% (±0) | 1,350 (+250) |',
        '| `backend/apps/server` | 100% (±0) | 100% (±0) | 100% (±0) | 100% (±0) | 100 (±0) |',
        '| `backend/packages/api` | 100% (±0) | 100% (±0) | 100% (±0) | 100% (±0) | 1,250 (+250) |',
        '| **フロントエンド** | 100% (±0) | 100% (±0) | 100% (±0) | 100% (±0) | 2,000 (−10) |',
        '| `frontend/packages/ui` | 100% (±0) | 100% (±0) | 100% (±0) | 100% (±0) | 2,000 (−10) |',
        '| **共有** | 100% (±0) | 100% (±0) | 100% (±0) | 100% (±0) | 300 (±0) |',
        '| `shared-i18n` | 100% (±0) | 100% (±0) | 100% (±0) | 100% (±0) | 300 (±0) |',
        '| **全体** | 100% (±0) | 100% (±0) | 100% (±0) | 100% (±0) | 3,650 (+240) |',
        '',
        '- 括弧の中は、`main` での前回の計測（`dd5b97f`）との差です。',
        '- どのパッケージも、Statements、Branches、Functions、Lines のすべてが 100% でなければ、チェック Coverage は失敗します。',
        '',
      ].join('\n'),
    )
  })

  it('should mark what is below 100%, name the package, and list its files with what they lack', () => {
    // Act
    const report = coverageReport({
      testsPassed: true,
      measured: {
        'backend/packages/api': {
          totals: {
            statements: { covered: 1997, total: 2000 },
            branches: { covered: 499, total: 500 },
            functions: { covered: 300, total: 300 },
            lines: { covered: 1898, total: 1900 },
          },
          short: [
            {
              file: 'backend/packages/api/src/routes/salon/list.ts',
              totals: {
                statements: { covered: 37, total: 40 },
                branches: { covered: 9, total: 10 },
                functions: { covered: 4, total: 4 },
                lines: { covered: 36, total: 38 },
              },
            },
          ],
        },
        'backend/packages/domain': full(5000),
      },
      baseline: {
        commit: 'dd5b97f7c0ffee',
        packages: {
          'backend/packages/api': totals(1890, 1890),
          'backend/packages/domain': totals(5000, 5000),
        },
      },
    })

    // Assert
    expect(report).toContain(
      '❌ 100% に届いていないパッケージがあります: `backend/packages/api`。このままでは、マージできません。',
    )
    expect(report).toContain(
      '| `backend/packages/api` | 99.85% (−0.15) ❌ | 99.8% (−0.2) ❌ | 100% (±0) | 99.89% (−0.11) ❌ | 1,900 (+10) |',
    )
    expect(report).toContain(
      '| `backend/packages/domain` | 100% (±0) | 100% (±0) | 100% (±0) | 100% (±0) | 5,000 (±0) |',
    )
    expect(report).toContain(
      [
        '- どのパッケージも、Statements、Branches、Functions、Lines のすべてが 100% でなければ、チェック Coverage は失敗します。',
        '',
        '<details>',
        '<summary>カバーされていないところがあるファイル</summary>',
        '',
        '数は、カバーされていない数です。',
        '',
        '| ファイル | Statements | Branches | Functions | Lines |',
        '|---|--:|--:|--:|--:|',
        '| `backend/packages/api/src/routes/salon/list.ts` | 3 | 1 | 0 | 2 |',
        '',
        '</details>',
        '',
      ].join('\n'),
    )
  })

  it('should show a rise since the last run with its sign', () => {
    // Act
    const report = coverageReport({
      testsPassed: true,
      measured: { 'backend/packages/api': full(200) },
      baseline: {
        commit: 'dd5b97f7c0ffee',
        packages: { 'backend/packages/api': totals(199, 200) },
      },
    })

    // Assert
    expect(report).toContain(
      '| `backend/packages/api` | 100% (+0.5) | 100% (+0.5) | 100% (+0.5) | 100% (+0.5) | 200 (±0) |',
    )
  })

  it('should not show a package as covered that lacks one line of very many', () => {
    // Act
    const report = coverageReport({
      testsPassed: true,
      measured: {
        'backend/packages/api': {
          totals: totals(999_999, 1_000_000),
          short: [],
        },
      },
      baseline: null,
    })

    // Assert
    expect(report).toContain(
      '| `backend/packages/api` | 99.99% ❌ | 99.99% ❌ | 99.99% ❌ | 99.99% ❌ | 1,000,000 |',
    )
    expect(report).toContain('❌ 100% に届いていないパッケージがあります')
  })

  it('should mark a package whose measuring left no summary, and name it', () => {
    // Act
    const report = coverageReport({
      testsPassed: true,
      measured: { 'frontend/packages/ui': null, 'shared-i18n': full(300) },
      baseline: {
        commit: 'dd5b97f7c0ffee',
        packages: {
          'frontend/packages/ui': totals(2000, 2000),
          'shared-i18n': totals(300, 300),
        },
      },
    })

    // Assert
    expect(report).toContain(
      '❌ 100% に届いていないパッケージがあります: `frontend/packages/ui`。',
    )
    expect(report).toContain(
      '| `frontend/packages/ui` ❌ 測れませんでした | — | — | — | — | — |',
    )
    expect(report).toContain(
      '| **フロントエンド** | 100% (±0) | 100% (±0) | 100% (±0) | 100% (±0) | 0 (−2,000) |',
    )
  })

  it('should show the last values of the packages the run did not test, with a mark, and a new package without a difference', () => {
    // Act
    const report = coverageReport({
      testsPassed: true,
      measured: {
        'frontend/packages/ui': full(2000),
        'frontend/packages/new': full(40),
      },
      baseline: {
        commit: 'dd5b97f7c0ffee',
        packages: {
          'backend/packages/api': totals(1000, 1000),
          'frontend/packages/ui': totals(2000, 2000),
        },
      },
    })

    // Assert
    expect(report).toContain('✅ 測った 2 パッケージは、すべて 100% です。')
    expect(report).toContain(
      '| `backend/packages/api` ＊ | 100% (±0) | 100% (±0) | 100% (±0) | 100% (±0) | 1,000 (±0) |',
    )
    expect(report).toContain(
      '| `frontend/packages/new`（新規） | 100% | 100% | 100% | 100% | 40 |',
    )
    expect(report).toContain(
      '| **フロントエンド** | 100% (±0) | 100% (±0) | 100% (±0) | 100% (±0) | 2,040 (+40) |',
    )
    expect(report).not.toContain('**共有**')
    expect(report).toContain(
      [
        '- 括弧の中は、`main` での前回の計測（`dd5b97f`）との差です。',
        '- ＊ は、この変更では測っていないパッケージで、前回の値です。',
        '- どのパッケージも、',
      ].join('\n'),
    )
  })

  it('should say that the change runs no tests, and show the last values, when no package was tested', () => {
    // Act
    const report = coverageReport({
      testsPassed: true,
      measured: {},
      baseline: {
        commit: 'dd5b97f7c0ffee',
        packages: { 'shared-i18n': totals(300, 300) },
      },
    })

    // Assert
    expect(report).toContain(
      'この変更は、どのパッケージのテストも動かさないので、測っていません。',
    )
    expect(report).toContain(
      '| `shared-i18n` ＊ | 100% (±0) | 100% (±0) | 100% (±0) | 100% (±0) | 300 (±0) |',
    )
  })

  it('should show the values without a difference, and say so, when no totals of main are kept', () => {
    // Act
    const report = coverageReport({
      testsPassed: true,
      measured: { 'backend/packages/utility': full(0) },
      baseline: null,
    })

    // Assert
    expect(report).toBe(
      [
        REPORT_MARK,
        '## カバレッジ',
        '',
        '✅ 測った 1 パッケージは、すべて 100% です。',
        '',
        '| パッケージ | Statements | Branches | Functions | Lines | 測った行 |',
        '|---|--:|--:|--:|--:|--:|',
        '| **バックエンド** | 100% | 100% | 100% | 100% | 0 |',
        '| `backend/packages/utility` | 100% | 100% | 100% | 100% | 0 |',
        '| **全体** | 100% | 100% | 100% | 100% | 0 |',
        '',
        '- 比べる前回の計測がありません（`main` での計測がまだないか、保存の期限を過ぎています）。',
        '- どのパッケージも、Statements、Branches、Functions、Lines のすべてが 100% でなければ、チェック Coverage は失敗します。',
        '',
      ].join('\n'),
    )
  })

  it('should show no table when there is nothing to show', () => {
    // Act
    const report = coverageReport({
      testsPassed: true,
      measured: {},
      baseline: null,
    })

    // Assert
    expect(report).toBe(
      [
        REPORT_MARK,
        '## カバレッジ',
        '',
        'この変更は、どのパッケージのテストも動かさないので、測っていません。',
        '',
        '- 比べる前回の計測がありません（`main` での計測がまだないか、保存の期限を過ぎています）。',
        '- どのパッケージも、Statements、Branches、Functions、Lines のすべてが 100% でなければ、チェック Coverage は失敗します。',
        '',
      ].join('\n'),
    )
  })

  it('should list no more than 50 files, and say how many more there are', () => {
    // Arrange
    const short = Array.from({ length: 53 }, (_, index) => ({
      file: `backend/packages/api/src/file-${index}.ts`,
      totals: totals(1, 2),
    }))

    // Act
    const report = coverageReport({
      testsPassed: true,
      measured: {
        'backend/packages/api': { totals: totals(53, 106), short },
      },
      baseline: null,
    })

    // Assert
    expect(report).toContain('| `backend/packages/api/src/file-49.ts` |')
    expect(report).not.toContain('file-50.ts')
    expect(report).toContain(
      ['', 'ほか 3 ファイル', '', '</details>'].join('\n'),
    )
  })
})
