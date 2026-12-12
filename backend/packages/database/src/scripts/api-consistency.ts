/**
 * Compares API models with the database tables they are backed by.
 *
 * The database is the source of truth, so for every API property that has a
 * column the two must agree on the name, on whether null is allowed and, for
 * a column of an enum type, on the values. A rule can say that a property has
 * only some of those values. The functions here are pure;
 * `check-api-consistency.ts` feeds them the Drizzle schema and the generated
 * OpenAPI document.
 */

/** What the comparison needs to know about a column. */
export type ColumnInfo = {
  notNull: boolean
  /** The values of the column's enum type; null when it is not an enum. */
  enumValues: readonly string[] | null
}

/** What the comparison needs to know about a property of an API model. */
export type ApiProperty = {
  nullable: boolean
  required: boolean
  /** The values the property is limited to; null when it is not an enum. */
  enumValues: readonly string[] | null
}

/**
 * How a model relates to its table:
 * - `response`: every property is required
 * - `create`: every property is required (nullable columns accept null)
 * - `update`: every property is optional
 */
export type ModelKind = 'response' | 'create' | 'update'

export type ModelRule = {
  /** OpenAPI schema name, e.g. `Models.SalonResponse` */
  model: string
  /** Export name of the table in the Drizzle schema, e.g. `salons` */
  table: string
  kind: ModelKind
  /**
   * API properties that are not columns of the table by design: rows of a
   * child table embedded in the model.
   */
  embedded?: readonly string[]
  /**
   * API properties that are not columns of the table by design: values the
   * server works out for the response and stores nowhere.
   */
  computed?: readonly string[]
  /**
   * Columns the model leaves out on purpose. When given, any other column
   * missing from the model is reported, so that leaving one out is a decision
   * and not an oversight. A name that is not a column of the table is
   * reported as well: it is left over from a column that is gone.
   */
  omittedColumns?: readonly string[]
  /**
   * Properties limited to some of the values of the enum type of their
   * column, because the rows the model is about have only those. Such a
   * property must have some of the values and not all of them. Every other
   * property of an enum column must have exactly its values.
   */
  narrowed?: readonly string[]
  /**
   * Properties that never take null in the model although their column
   * allows it, because the rows the model writes, or the rows it is read
   * from, always have a value: the column refers to another row and
   * becomes null only when that row is removed (`ON DELETE SET NULL`), and
   * the model writes a row that names one, or is read only together with
   * the row it names. Such a property must not allow null, and its column
   * must allow it.
   */
  nonNullable?: readonly string[]
}

type FindingKind =
  | 'unknownProperty'
  | 'missingColumn'
  | 'omittedUnknownColumn'
  | 'shouldBeRequired'
  | 'shouldBeOptional'
  | 'shouldBeNullable'
  | 'shouldNotBeNullable'
  | 'enumMismatch'
  | 'enumNotNarrowed'
  | 'nullNotNarrowed'

export type Finding = { model: string; property: string; kind: FindingKind }

const compareText = (left: string, right: string): number =>
  Number(left > right) - Number(left < right)

/** Text form of a finding, used to report findings in a stable order. */
const formatFinding = (finding: Finding): string =>
  `${finding.kind}:${finding.property}`

export const describeFinding = (finding: Finding): string => {
  const descriptions: Record<FindingKind, string> = {
    unknownProperty: 'has no column in the table',
    missingColumn: 'is a column that the model neither exposes nor omits',
    omittedUnknownColumn:
      'is left out by the rule of the model, and the table has no such column',
    shouldBeRequired: 'must be required',
    shouldBeOptional: 'must be optional',
    shouldBeNullable: 'must allow null because the column does',
    shouldNotBeNullable: 'must not allow null because the column is NOT NULL',
    enumMismatch: 'must have exactly the values of the enum type of its column',
    enumNotNarrowed:
      'must have some of the values of the enum type of its column, and not all of them',
    nullNotNarrowed:
      'must not allow null, and its column must allow it: the model never takes the null of its column',
  }
  return `${finding.model}.${finding.property} ${descriptions[finding.kind]}`
}

/** Whether the property is limited to exactly the values of the enum type. */
const hasValuesOf = (
  enumValues: readonly string[],
  property: ApiProperty,
): boolean =>
  property.enumValues !== null &&
  new Set(enumValues).symmetricDifference(new Set(property.enumValues)).size ===
    0

/**
 * Whether the property is limited to some of the values of the enum type,
 * and not to all of them.
 */
const hasPartOfValuesOf = (
  enumValues: readonly string[],
  property: ApiProperty,
): boolean => {
  if (property.enumValues === null) {
    return false
  }
  const allowed = new Set(property.enumValues)
  const known = new Set(enumValues)

  return (
    allowed.size > 0 && allowed.size < known.size && allowed.isSubsetOf(known)
  )
}

export const compareModel = (
  rule: ModelRule,
  columns: ReadonlyMap<string, ColumnInfo>,
  properties: ReadonlyMap<string, ApiProperty>,
): Finding[] => {
  const withoutColumn = new Set([
    ...(rule.embedded ?? []),
    ...(rule.computed ?? []),
  ])
  const narrowed = new Set(rule.narrowed ?? [])
  const nonNullable = new Set(rule.nonNullable ?? [])
  const findings: Finding[] = []
  const report = (property: string, kind: FindingKind): void => {
    findings.push({ model: rule.model, property, kind })
  }

  for (const [name, property] of properties) {
    if (rule.kind === 'update' && property.required) {
      report(name, 'shouldBeOptional')
    }
    if (rule.kind !== 'update' && !property.required) {
      report(name, 'shouldBeRequired')
    }
    if (withoutColumn.has(name)) {
      continue
    }
    const column = columns.get(name)
    if (column === undefined) {
      report(name, 'unknownProperty')
      continue
    }
    if (column.notNull && property.nullable) {
      report(name, 'shouldNotBeNullable')
    }
    if (nonNullable.has(name)) {
      if (column.notNull || property.nullable) {
        report(name, 'nullNotNarrowed')
      }
    } else if (!column.notNull && !property.nullable) {
      report(name, 'shouldBeNullable')
    }
    if (column.enumValues !== null) {
      if (narrowed.has(name)) {
        if (!hasPartOfValuesOf(column.enumValues, property)) {
          report(name, 'enumNotNarrowed')
        }
      } else if (!hasValuesOf(column.enumValues, property)) {
        report(name, 'enumMismatch')
      }
    }
  }

  if (rule.omittedColumns !== undefined) {
    const omitted = new Set(rule.omittedColumns)
    for (const name of columns.keys()) {
      if (!properties.has(name) && !omitted.has(name)) {
        report(name, 'missingColumn')
      }
    }
    for (const name of omitted) {
      if (!columns.has(name)) {
        report(name, 'omittedUnknownColumn')
      }
    }
  }

  return findings.toSorted((left, right) =>
    compareText(formatFinding(left), formatFinding(right)),
  )
}

/** The parts of an OpenAPI 3.0 schema object that the comparison reads. */
export type OpenApiSchema = {
  $ref?: string | undefined
  allOf?: OpenApiSchema[] | undefined
  properties?: Record<string, OpenApiSchema> | undefined
  required?: string[] | undefined
  nullable?: boolean | undefined
  enum?: unknown[] | undefined
  items?: OpenApiSchema | undefined
}

const SCHEMA_REF_PREFIX = '#/components/schemas/'

/**
 * Properties of a model, including those it inherits through `allOf`.
 * Returns null when the document has no schema of that name.
 */
export const modelProperties = (
  schemas: Readonly<Record<string, OpenApiSchema>>,
  model: string,
): ReadonlyMap<string, ApiProperty> | null => {
  const root = schemas[model]
  if (root === undefined) {
    return null
  }

  const referencedBy = (schema: OpenApiSchema): OpenApiSchema | undefined =>
    schema.$ref === undefined
      ? undefined
      : schemas[schema.$ref.replace(SCHEMA_REF_PREFIX, '')]

  /**
   * The enum values of a property: its own, those of the schema it refers to
   * (directly or through `allOf`, which is how a nullable reference is
   * written), or those of its items when it is a list.
   */
  const enumValuesOf = (schema: OpenApiSchema): readonly string[] | null =>
    schema.enum !== undefined
      ? schema.enum.map(String)
      : ([referencedBy(schema), schema.items, ...(schema.allOf ?? [])]
          .flatMap((part) => (part === undefined ? [] : [enumValuesOf(part)]))
          .find((values) => values !== null) ?? null)

  const found = new Map<
    string,
    { nullable: boolean; enumValues: readonly string[] | null }
  >()
  const required = new Set<string>()
  const visit = (schema: OpenApiSchema): void => {
    for (const part of [referencedBy(schema), ...(schema.allOf ?? [])]) {
      if (part !== undefined) {
        visit(part)
      }
    }
    for (const [name, property] of Object.entries(schema.properties ?? {})) {
      found.set(name, {
        nullable: property.nullable === true,
        enumValues: enumValuesOf(property),
      })
    }
    for (const name of schema.required ?? []) {
      required.add(name)
    }
  }
  visit(root)

  return new Map(
    [...found].map(([name, property]) => [
      name,
      { ...property, required: required.has(name) },
    ]),
  )
}

/** What the comparison of the rules found. */
export type ConsistencyReport = {
  /** The rules whose table or model does not exist */
  unknownRules: string[]
  /** The differences between the models and their tables */
  findings: Finding[]
}

/** Compares the model of every rule with its table. */
export const checkModels = (
  rules: readonly ModelRule[],
  tables: ReadonlyMap<string, ReadonlyMap<string, ColumnInfo>>,
  schemas: Readonly<Record<string, OpenApiSchema>>,
): ConsistencyReport => {
  const report: ConsistencyReport = { unknownRules: [], findings: [] }
  for (const rule of rules) {
    const columns = tables.get(rule.table)
    const properties = modelProperties(schemas, rule.model)
    if (columns === undefined) {
      report.unknownRules.push(
        `${rule.model}: no table "${rule.table}" in schema.ts`,
      )
    } else if (properties === null) {
      report.unknownRules.push(
        `${rule.model}: no such model in the OpenAPI document`,
      )
    } else {
      report.findings.push(...compareModel(rule, columns, properties))
    }
  }
  return report
}
