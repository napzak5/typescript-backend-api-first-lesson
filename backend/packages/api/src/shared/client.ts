import type {
  ClientInfo,
  ClientWithAddress,
} from '@beauty-salon-backend/domain'
import type { Request, Response } from 'express'
import type { ProblemDetails } from './problem-details'
import { sendProblem } from './responses'

/**
 * Where a request came from: the address of the client, as the proxies the
 * server trusts tell it (`trust proxy`), and its user agent. A request
 * without the header names no user agent.
 *
 * Node knows no address of a connection that closed before anything read
 * it. The rate limit reads the address of every request first and answers a
 * request without one itself (`withAddress`), and Node keeps an address once
 * it has read it: a handler behind the rate limit always has one.
 */
export const clientOf = (req: Pick<Request, 'ip' | 'headers'>): ClientInfo => ({
  ipAddress: req.ip ?? null,
  userAgent: req.headers['user-agent'] ?? null,
})

/**
 * Goes on with where the request came from, once its address is known. A
 * request whose address Node does not know is answered with 400 instead: its
 * connection has closed, so nobody reads the answer, and what it asks for is
 * not done.
 *
 * The rate limit goes through here first, for every request. A handler that
 * records the address goes through here again, because Express types the
 * address as possibly unknown; behind the rate limit it always has one.
 */
export const withAddress = async (
  req: Pick<Request, 'ip' | 'headers' | 'id' | 'log' | 'originalUrl'>,
  res: Response<ProblemDetails>,
  goOn: (client: ClientWithAddress) => unknown,
): Promise<void> => {
  const { ipAddress, userAgent } = clientOf(req)
  if (ipAddress === null) {
    sendProblem(req, res, { type: 'badRequest' })
    return
  }
  await goOn({ ipAddress, userAgent })
}
