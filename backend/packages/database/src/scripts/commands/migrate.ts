import * as fs from 'node:fs'
import * as path from 'node:path'
import { match } from 'ts-pattern'
import { z } from 'zod'
import { type Command, type CommandContext, withDatabase } from '../command'
import { migrate, readBaseline, readMigrationFiles } from '../migrations'

/**
 * Executes one SQL file without recording it, for trying out a migration
 * while it is written.
 */
const executeFile = async (
  context: CommandContext,
  file: string,
): Promise<number> => {
  const sqlPath = path.resolve(file)
  context.say(`📄 Executing single SQL file: ${sqlPath}`)
  if (!fs.existsSync(sqlPath)) {
    context.complain(`❌ SQL file not found: ${sqlPath}`)
    return 1
  }
  const sqlContent = fs.readFileSync(sqlPath, 'utf8')
  context.say(`📝 Executing SQL file (${sqlContent.length} characters)...`)
  await withDatabase(context, (sql) => sql.unsafe(sqlContent))
  context.say('✅ SQL file executed successfully (not recorded as applied)')
  return 0
}

/** What PostgreSQL adds to the message of an error, where it adds it. */
const explanationSchema = z.object({
  detail: z.string().optional(),
  hint: z.string().optional(),
})

/**
 * Why a migration failed, line by line: the message, and the detail and the
 * hint the database gave, which say what to correct.
 */
const linesOf = (error: Error): string[] => {
  const { detail, hint } = explanationSchema.parse(error)
  return [
    error.message,
    ...(detail === undefined ? [] : [`DETAIL: ${detail}`]),
    ...(hint === undefined ? [] : [`HINT: ${hint}`]),
  ].flatMap((text) => text.split('\n'))
}

/**
 * Brings the database up to date: the baseline on an empty database,
 * otherwise the migrations that have not been applied yet. A migration that
 * fails stops the run, which says which one it was and which were applied
 * before it.
 */
const applyPendingMigrations = async (
  context: CommandContext,
): Promise<number> => {
  const migrations = readMigrationFiles(
    path.join(context.paths.sql, 'migrations'),
  )
  context.say(`📝 Found ${migrations.length} SQL migration files`)

  const outcome = await withDatabase(context, (sql) =>
    migrate(sql, {
      baseline: readBaseline(path.join(context.paths.sql, 'setup.sql')),
      migrations,
    }),
  )

  const sayApplied = (applied: string[]): void => {
    for (const name of applied) {
      context.say(`  ✅ Applied: ${name}`)
    }
  }

  return match(outcome)
    .with({ type: 'initialized' }, ({ recorded }) => {
      context.say('🆕 Empty database: created the schema from sql/setup.sql')
      context.say(
        `✅ Recorded ${recorded.length} migrations as already applied`,
      )
      return 0
    })
    .with({ type: 'migrated', applied: [] }, () => {
      context.say('✅ Database is up to date, nothing to apply')
      return 0
    })
    .with({ type: 'migrated' }, ({ applied }) => {
      sayApplied(applied)
      context.say(`✅ Applied ${applied.length} migrations`)
      return 0
    })
    .with({ type: 'failed' }, ({ applied, failed, error }) => {
      sayApplied(applied)
      context.complain(
        `❌ Failed: ${failed}. It was rolled back, and no migration after it was tried:`,
      )
      for (const line of linesOf(error)) {
        context.complain(`   ${line}`)
      }
      context.complain(
        applied.length === 0
          ? '❌ No migration was applied before it'
          : `❌ Applied ${applied.length} migrations before it: ${applied.join(', ')}`,
      )
      return 1
    })
    .exhaustive()
}

/** `pnpm db:migrate`: brings the database up to date, or executes one SQL file. */
export const migrateCommand: Command = {
  name: 'migrate',
  help: `
Database Migration

Usage:
  pnpm db:migrate                     # Bring the database up to date
  pnpm db:migrate [sql-file-path]     # Execute one SQL file, without recording it

Without an argument:
  - An empty database is created from sql/setup.sql, and every file in
    sql/migrations/ is recorded as applied (setup.sql already contains them).
  - Otherwise the files in sql/migrations/ that have not been applied yet are
    applied in the order of their names, each in its own transaction.
  - What has been applied is recorded in migration_history.applied_migrations.
  - Concurrent runs wait for each other; a migration is never applied twice.

A migration that has been applied anywhere must not be edited: write a new
one. To try out a migration while writing it, pass its path as the argument.

Examples:
  pnpm db:migrate
  pnpm db:migrate ./sql/migrations/202601011200_add_column.sql
`,
  run: (context) => {
    context.say(
      `🚀 Starting database migration in ${context.environment.toUpperCase()} environment...`,
    )
    const [file] = context.args
    return file === undefined
      ? applyPendingMigrations(context)
      : executeFile(context, file)
  },
}
