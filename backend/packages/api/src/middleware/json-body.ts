import type { Request, RequestHandler } from 'express'
import express from 'express'
import { BODY_LIMIT_BYTES } from '../shared/problem-details'
import { sendProblem } from '../shared/responses'

/**
 * Whether a request carries a body: it says how long the body is, or that
 * the body comes in chunks. A length of 0 is what a client sends with a
 * request it gave no body.
 */
const carriesBody = ({ headers }: Pick<Request, 'headers'>): boolean =>
  headers['transfer-encoding'] !== undefined ||
  Number(headers['content-length'] ?? 0) > 0

/**
 * Rejects a body that is not said to be JSON, also one that says nothing of
 * what it is. Without this the body parser skips it and the request fails
 * later as if the body were missing.
 */
const requireJson: RequestHandler = (req, res, next) => {
  if (carriesBody(req) && req.is('application/json') === false) {
    sendProblem(req, res, { type: 'unsupportedMediaType' })
    return
  }
  next()
}

/**
 * Reads the JSON body of a request. The route of an operation that defines
 * a body has it before its handler, and no other route has it: an operation
 * without a body does not read what a client sends as one, so nothing a
 * client sends there is refused as a body.
 *
 * It is on the route and not on the application for that reason. The handler
 * comes after it, so a body that cannot be read is answered before the
 * access token is looked at.
 */
export const jsonBody: RequestHandler[] = [
  requireJson,
  express.json({ limit: BODY_LIMIT_BYTES }),
]
