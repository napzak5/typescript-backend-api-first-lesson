import type { RequestHandler } from 'express'

/**
 * Takes the condition off a request that asks for an answer only if it has
 * no copy (`If-None-Match`): the contract has no conditional request, and
 * every request is answered in full.
 */
export const unconditional: RequestHandler = (req, _res, next) => {
  req.headers['if-none-match'] = undefined
  next()
}
