import { createServer } from 'node:http'
import { connect } from 'node:net'
import { setTimeout } from 'node:timers/promises'
import { users } from '@beauty-salon-backend/database'
import { eq } from 'drizzle-orm'
import type { Express } from 'express'
import { match, P } from 'ts-pattern'
import { describe, expect, it } from 'vitest'
import {
  AUTH,
  insertUser,
  loginBody,
  storedSessions,
} from '../../__tests__/_shared/auth-helpers'
import { LOOPBACK, listen } from '../../__tests__/_shared/listening'
import {
  createTestApp,
  getTestDb,
  request,
} from '../../__tests__/_shared/test-helpers'

/** A login with the body, as the text of an HTTP request. */
const loginRequest = (body: Record<string, unknown>): string => {
  const sent = JSON.stringify(body)
  return [
    `POST ${AUTH}/login HTTP/1.1`,
    'Host: localhost',
    'Content-Type: application/json',
    `Content-Length: ${Buffer.byteLength(sent)}`,
    'User-Agent: SalonTest/1.0',
    '',
    sent,
  ].join('\r\n')
}

/** Whether a line of the log is the line of a request. */
const isRequestLine = (line: unknown): boolean =>
  match(line)
    .with({ res: P.any }, () => true)
    .otherwise(() => false)

/**
 * Sends the request to the app and resets the connection as soon as it is
 * written, before the server has read where it came from, so that the server
 * knows no address of it. Resolves once the app has logged the line of the
 * request, and its server has closed.
 */
const sendAndHangUp = async (
  app: Express,
  logs: unknown[],
  sent: string,
): Promise<void> => {
  const server = createServer(app)
  const port = await listen(server)
  await new Promise<void>((resolve, reject) => {
    const socket = connect(port, LOOPBACK, () => {
      socket.write(sent, () => {
        socket.resetAndDestroy()
        resolve()
      })
    })
    socket.once('error', reject)
  })
  const untilLogged = async (): Promise<void> => {
    if (logs.some(isRequestLine)) {
      return
    }
    await setTimeout(10)
    return untilLogged()
  }
  await untilLogged()
  await new Promise((resolve) => server.close(resolve))
}

describe('a request whose connection closed before its address was read', () => {
  it('should be answered with 400 by the rate limit, logged as a warning without an error, and start no session', async () => {
    const logs: unknown[] = []
    const app = createTestApp({ logs })
    const db = getTestDb()
    const user = await insertUser(db)

    await sendAndHangUp(app, logs, loginRequest(loginBody(user.email)))

    expect(logs).toEqual([
      expect.objectContaining({
        level: 'warn',
        req: expect.objectContaining({ method: 'POST', url: `${AUTH}/login` }),
        res: { statusCode: 400 },
      }),
    ])
    expect(logs[0]).not.toHaveProperty('err')
    expect(await storedSessions(db)).toEqual([])
    const [account] = await db.select().from(users).where(eq(users.id, user.id))
    expect(account).toMatchObject({ lastLoginAt: null, lastLoginIp: null })
  })

  it('should leave the failed logins of the account as they were', async () => {
    const logs: unknown[] = []
    const app = createTestApp({ logs })
    const db = getTestDb()
    const user = await insertUser(db, { failedLoginAttempts: 2 })

    await sendAndHangUp(
      app,
      logs,
      loginRequest(loginBody(user.email, { password: 'a wrong password' })),
    )

    expect(logs).toEqual([
      expect.objectContaining({ res: { statusCode: 400 } }),
    ])
    const [account] = await db.select().from(users).where(eq(users.id, user.id))
    expect(account).toMatchObject({ failedLoginAttempts: 2, lockedUntil: null })
  })

  it('should be counted against no address', async () => {
    const logs: unknown[] = []
    const app = createTestApp({
      logs,
      rateLimit: { windowMs: 60_000, maxRequests: 1 },
    })
    const user = await insertUser(getTestDb())
    await sendAndHangUp(app, logs, loginRequest(loginBody(user.email)))

    const response = await request(app).get('/api/v1/salons')

    expect(response.status).toBe(200)
    expect(response.headers['ratelimit']).toContain('r=0')
    expect(response.headers['ratelimit-policy']).toContain('q=1')
  })
})
