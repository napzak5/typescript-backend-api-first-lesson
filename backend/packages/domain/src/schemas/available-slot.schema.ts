import { asOneString } from '@beauty-salon-shared/i18n'
import { availableSlotMessages } from '@beauty-salon-shared/i18n/messages/api'
import { z } from 'zod'
import { slotPositionOf } from '../business-logic/available-slot/_shared/page'
import type {
  ApiAvailableSlotCheckRequest,
  ApiAvailableSlotSearchRequest,
} from '../models/available-slot'
import { serviceIdSchema } from '../models/service'
import { staffIdSchema } from '../models/staff'
import { minuteInUtc } from './booking.schema'
import { calendarDate } from './rules'

/**
 * Validation of the requests for the available slots of a salon. The
 * shapes are checked against the generated API types. Whether the service
 * and the staff member are the salon's is the repository's to say.
 */

/** A treatment takes no longer than a day, in minutes. */
const MAX_DURATION = 1440

/**
 * The cursor of a page of slots is a position, `<startTime>_<staffId>`,
 * not an ID: a string that is not in that form breaks its format, as an
 * ID that is no UUID breaks the format of the cursor of every other list.
 */
const slotCursor = z.string().check((context) => {
  if (slotPositionOf(context.value) === null) {
    context.issues.push({
      code: 'invalid_format',
      format: 'slot_position',
      input: context.value,
      message: asOneString(availableSlotMessages.cursorOfAPage),
    })
  }
})

export const availableSlotSearchRequestSchema = z.strictObject({
  limit: z.number().int().min(1).max(100).exactOptional(),
  cursor: slotCursor.exactOptional(),
  staffId: staffIdSchema.exactOptional(),
  serviceId: serviceIdSchema,
  date: calendarDate,
  duration: z.number().int().min(1).max(MAX_DURATION).exactOptional(),
}) satisfies z.ZodType<ApiAvailableSlotSearchRequest>

/** A search request that passed the rules of its own. */
export type AvailableSlotSearchRequest = z.infer<
  typeof availableSlotSearchRequestSchema
>

export const availableSlotCheckRequestSchema = z.strictObject({
  staffId: staffIdSchema,
  serviceId: serviceIdSchema,
  startTime: minuteInUtc,
}) satisfies z.ZodType<ApiAvailableSlotCheckRequest>

/** A check request that passed the rules of its own. */
export type AvailableSlotCheckRequest = z.infer<
  typeof availableSlotCheckRequestSchema
>
