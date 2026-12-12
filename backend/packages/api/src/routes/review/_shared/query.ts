import type { ApiReviewSearchRequest } from '@beauty-salon-backend/domain'
import { reviewMessages } from '@beauty-salon-shared/i18n/messages/api'
import { z } from 'zod'
import { numberParameter, queryDecoder } from '../../../shared/query-parameters'

/** The parameters of the review list that are not text, as their types. */
export const decodeReviewSearchQuery = queryDecoder(
  z.looseObject({
    limit: numberParameter.exactOptional(),
    minRating: numberParameter.exactOptional(),
    maxRating: numberParameter.exactOptional(),
  }) satisfies z.ZodType<
    Pick<ApiReviewSearchRequest, 'limit' | 'minRating' | 'maxRating'>
  >,
  reviewMessages.invalidReviewSearch,
)
