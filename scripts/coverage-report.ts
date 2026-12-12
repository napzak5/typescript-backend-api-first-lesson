/**
 * Writes what a run of the tests covered, for the job Coverage of CI: the
 * report a pull request is told (`coverage-report.md`) and the totals the
 * next runs compare with (`coverage-totals.json`), into the given folder.
 *
 * It reads the `coverage/coverage-summary.json` that `test:coverage` wrote
 * in each package. A package that was tested (the reports of its tests are
 * there, in `.vitest/blob`) and has no summary could not be measured.
 *
 * Usage: node ./scripts/coverage-report.ts <folder> <the tests passed: true or false> [<the totals of the last run on main>]
 */
import { execFileSync } from 'node:child_process'
import {
  existsSync,
  globSync,
  mkdirSync,
  readFileSync,
  writeFileSync,
} from 'node:fs'
import { resolve } from 'node:path'
import {
  baselineOf,
  coverageReport,
  measuredOf,
  type Run,
  totalsToKeep,
} from '@beauty-salon-shared/config/coverage-report'

const rootDir = resolve(import.meta.dirname, '..')
const SUMMARY = 'coverage/coverage-summary.json'
const REPORTS = '.vitest/blob'

const [folder, testsPassed, last] = process.argv.slice(2)

const read = (file: string): unknown => JSON.parse(readFileSync(file, 'utf8'))

/** The packages that have this file or folder, by their path in the repository. */
const packagesWith = (left: string): string[] =>
  globSync(
    [`{backend,frontend}/{apps,packages}/*/${left}`, `shared-*/${left}`],
    { cwd: rootDir },
  ).map((found) => found.slice(0, -(left.length + 1)))

if (folder === undefined || testsPassed === undefined) {
  console.error(
    'Usage: node ./scripts/coverage-report.ts <folder> <the tests passed: true or false> [<the totals of the last run on main>]',
  )
  process.exitCode = 1
} else {
  const packages = new Set([...packagesWith(REPORTS), ...packagesWith(SUMMARY)])

  const run: Run = {
    testsPassed: testsPassed === 'true',
    measured: Object.fromEntries(
      [...packages].map((name) => {
        const summary = resolve(rootDir, name, SUMMARY)
        return [
          name,
          existsSync(summary) ? measuredOf(read(summary), rootDir) : null,
        ]
      }),
    ),
    baseline:
      last !== undefined && existsSync(last) ? baselineOf(read(last)) : null,
  }
  const commit = execFileSync('git', ['rev-parse', 'HEAD'], {
    cwd: rootDir,
    encoding: 'utf8',
  }).trim()

  mkdirSync(folder, { recursive: true })
  writeFileSync(resolve(folder, 'coverage-report.md'), coverageReport(run))
  writeFileSync(
    resolve(folder, 'coverage-totals.json'),
    `${JSON.stringify(totalsToKeep(commit, run.measured), null, 2)}\n`,
  )
  console.log(`The coverage of ${packages.size} packages, written to ${folder}`)
}
