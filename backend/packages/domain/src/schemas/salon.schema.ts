import { DayOfWeekTypeSchema } from '@beauty-salon-backend/generated'
import { asOneString } from '@beauty-salon-shared/i18n'
import {
  ruleMessages,
  salonMessages,
} from '@beauty-salon-shared/i18n/messages/api'
import { parseISO } from 'date-fns'
import { z } from 'zod'
import {
  type ApiBusinessHours,
  type ApiSalonCreateRequest,
  type ApiSalonSearchRequest,
  type ApiSalonUpdateRequest,
  salonIdSchema,
} from '../models/salon'
import {
  atLeastOneProperty,
  calendarDate,
  dayOfWeekOf,
  momentInUtc,
  nonBlankText,
  orderedTimeSlot,
  phoneNumber,
  timeOfDay,
  timeSlot,
  timeZoneName,
  webAddress,
  webAddressUpTo,
  withSeconds,
} from './rules'

/**
 * Validation of salon requests. The shapes are checked against the generated
 * API types, the length limits are those of the database columns, and the
 * remaining rules are business rules.
 *
 * - `satisfies z.ZodType<...>` ties a schema to its generated type: a
 *   property that the contract adds or retypes does not compile until the
 *   schema follows.
 * - A request is a strict object: a property the model does not have
 *   (`rating`) is refused and named, never dropped in silence.
 * - A rule across properties is a `.check()` that reports under the path of
 *   the property to correct.
 */

const openingHoursSchema = z
  .strictObject({
    dayOfWeek: DayOfWeekTypeSchema,
    date: calendarDate,
    openTime: timeOfDay.nullable(),
    closeTime: timeOfDay.nullable(),
    isHoliday: z.boolean(),
    holidayName: nonBlankText.max(100).nullable(),
    notes: nonBlankText.nullable(),
  })
  .check((context) => {
    const { dayOfWeek, date, openTime, closeTime, isHoliday } = context.value

    const dayOfDate = dayOfWeekOf(date)
    if (dayOfDate !== null && dayOfDate !== dayOfWeek) {
      context.issues.push({
        code: 'custom',
        path: ['dayOfWeek'],
        message: asOneString(salonMessages.dayOfWeekOf(date)),
        input: dayOfWeek,
      })
    }

    // Only a holiday may leave both times out.
    const needsTimes = !isHoliday || openTime !== null || closeTime !== null
    if (needsTimes && openTime === null) {
      context.issues.push({
        code: 'custom',
        path: ['openTime'],
        message: asOneString(salonMessages.timesUnlessHoliday),
        input: openTime,
      })
    }
    if (needsTimes && closeTime === null) {
      context.issues.push({
        code: 'custom',
        path: ['closeTime'],
        message: asOneString(salonMessages.timesUnlessHoliday),
        input: closeTime,
      })
    }

    if (
      openTime !== null &&
      closeTime !== null &&
      withSeconds(openTime) >= withSeconds(closeTime)
    ) {
      context.issues.push({
        code: 'custom',
        path: ['closeTime'],
        message: asOneString(ruleMessages.laterThan('openTime')),
        input: closeTime,
      })
    }
  })

/**
 * The calendar holds one entry per date: the table keeps one row for a date
 * of a salon (a unique index), and what is worked out for a day, the
 * available slots for one, reads the row of that date.
 */
const openingHoursListSchema = z.array(openingHoursSchema).check((context) => {
  const seen = new Set<string>()
  context.value.forEach((entry, index) => {
    if (seen.has(entry.date)) {
      context.issues.push({
        code: 'custom',
        path: [index, 'date'],
        message: asOneString(salonMessages.noRepeatedDate),
        input: entry.date,
      })
    }
    seen.add(entry.date)
  })
})

/**
 * The period of a day of the regular week, as it is stored: two moments in
 * UTC to the millisecond, as a request leaves them.
 */
const storedDateRangeSchema = z.strictObject({
  startDate: z.iso.datetime({ precision: 3 }),
  endDate: z.iso.datetime({ precision: 3 }),
})

/**
 * Shape of the `businessHours` JSON column. Stored values are checked against
 * it when they are read, because the database cannot enforce it. It is the
 * shape without the rules of a request: the schema of a request extends it
 * with them (below), and the read mapper uses it as it is. It is strict: a
 * stored value with a key the model does not have is a salon that cannot be
 * read, so a property that leaves the model leaves the stored values in a
 * migration of the same change. A day has no time zone of its own: its slots
 * are times in the `timezone` of the salon, as the times of a calendar row
 * are, so the hours and the salon cannot disagree.
 */
export const storedBusinessHoursSchema = z.strictObject({
  dayOfWeek: DayOfWeekTypeSchema,
  operatingSlots: z.array(timeSlot),
  breakSlots: z.array(timeSlot).nullable(),
  isClosed: z.boolean(),
  effectivePeriod: storedDateRangeSchema.nullable(),
}) satisfies z.ZodType<ApiBusinessHours>

const businessHoursSchema = storedBusinessHoursSchema
  .extend({
    operatingSlots: z.array(orderedTimeSlot),
    breakSlots: z.array(orderedTimeSlot).nullable(),
    // Moments of a request, stored and returned to the millisecond, as
    // every moment the API is sent. Compared as times.
    effectivePeriod: z
      .strictObject({ startDate: momentInUtc, endDate: momentInUtc })
      .refine(
        (period) => parseISO(period.startDate) <= parseISO(period.endDate),
        {
          path: ['endDate'],
          message: asOneString(ruleMessages.notEarlierThan('startDate')),
        },
      )
      .nullable(),
  })
  .refine((hours) => !hours.isClosed || hours.operatingSlots.length === 0, {
    path: ['operatingSlots'],
    message: asOneString(salonMessages.emptyWhenClosed),
  })

/** The regular week holds one entry per day of the week. */
const businessHoursListSchema = z
  .array(businessHoursSchema)
  .check((context) => {
    const seen = new Set<string>()
    context.value.forEach((entry, index) => {
      if (seen.has(entry.dayOfWeek)) {
        context.issues.push({
          code: 'custom',
          path: [index, 'dayOfWeek'],
          message: asOneString(salonMessages.noRepeatedDay),
          input: entry.dayOfWeek,
        })
      }
      seen.add(entry.dayOfWeek)
    })
  })

export const salonCreateRequestSchema = z.strictObject({
  name: nonBlankText.max(255),
  nameKana: nonBlankText.max(255).nullable(),
  description: nonBlankText.nullable(),
  postalCode: nonBlankText.max(10).nullable(),
  prefecture: nonBlankText.max(50),
  city: nonBlankText.max(100),
  address: nonBlankText.max(255),
  building: nonBlankText.max(255).nullable(),
  latitude: z.number().min(-90).max(90).nullable(),
  longitude: z.number().min(-180).max(180).nullable(),
  phoneNumber,
  alternativePhone: phoneNumber.nullable(),
  email: z.email().max(255),
  websiteUrl: webAddressUpTo(500).nullable(),
  logoUrl: webAddressUpTo(500).nullable(),
  imageUrls: z.array(webAddress),
  features: z.array(nonBlankText),
  amenities: z.array(nonBlankText),
  businessHours: businessHoursListSchema.nullable(),
  timezone: timeZoneName,
  currency: z
    .string()
    .regex(/^[A-Z]{3}$/, asOneString(salonMessages.currencyCode)),
  // The column keeps two decimal places.
  taxRate: z.number().min(0).max(100).multipleOf(0.01),
  isActive: z.boolean(),
  openingHours: openingHoursListSchema,
}) satisfies z.ZodType<ApiSalonCreateRequest>

/**
 * Derived from the schema of the create: every property may be absent, and
 * one that is present is checked by the same rule as on a create.
 */
export const salonUpdateRequestSchema = salonCreateRequestSchema
  .exactPartial()
  .check(atLeastOneProperty) satisfies z.ZodType<ApiSalonUpdateRequest>

export const salonSearchRequestSchema = z.strictObject({
  limit: z.number().int().min(1).max(100).exactOptional(),
  cursor: salonIdSchema.exactOptional(),
  keyword: nonBlankText.max(100).exactOptional(),
  prefecture: nonBlankText.max(50).exactOptional(),
  city: nonBlankText.max(100).exactOptional(),
  isActive: z.boolean().exactOptional(),
  minRating: z.number().min(0).max(5).exactOptional(),
  features: z.array(nonBlankText).exactOptional(),
}) satisfies z.ZodType<ApiSalonSearchRequest>

/** A search that was checked: its cursor is the ID of a salon. */
export type SalonSearchRequest = z.infer<typeof salonSearchRequestSchema>
