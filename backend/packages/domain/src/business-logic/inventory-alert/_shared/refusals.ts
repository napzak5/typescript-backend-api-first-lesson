import { inventoryAlertMessages } from '@beauty-salon-shared/i18n/messages/api'
import { type DomainError, DomainErrors } from '../../../shared'

/**
 * Which stock has expired and which expires soon is told by the days of
 * the salon. A salon whose time zone the runtime does not know has no day
 * they could be told by: its alerts cannot be worked out until the time
 * zone is corrected, which is the state of the salon, not an error of the
 * request.
 */
export const timeZoneUnknown = (): DomainError =>
  DomainErrors.conflict(inventoryAlertMessages.timeZoneUnknown)
