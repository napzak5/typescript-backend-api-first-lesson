import type { RequestHandler } from 'express'
import { rateLimit } from 'express-rate-limit'
import type { AppSettings } from '../settings'
import { withAddress } from '../shared/client'
import { sendProblem } from '../shared/responses'

/**
 * Limits how many requests one client address makes per window. The limit
 * and what is left of it are in the `RateLimit` response headers.
 *
 * Counts are kept in the memory of this process, so each instance of the
 * server enforces the limit on its own.
 *
 * A request whose address Node does not know, because its connection closed
 * before anything read the address, is counted against no address: it is
 * answered with 400 (`withAddress`), which nobody reads, and nothing after
 * the rate limit runs.
 */
export const rateLimiting = ({
  windowMs,
  maxRequests,
}: AppSettings['rateLimit']): RequestHandler => {
  const limit = rateLimit({
    windowMs,
    limit: maxRequests,
    standardHeaders: 'draft-8',
    legacyHeaders: false,
    handler: (req, res) => {
      sendProblem(req, res, { type: 'rateLimited' })
    },
  })

  return (req, res, next) => withAddress(req, res, () => limit(req, res, next))
}
