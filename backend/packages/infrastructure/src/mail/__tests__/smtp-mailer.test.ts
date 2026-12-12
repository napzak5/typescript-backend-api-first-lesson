import { type AddressInfo, createServer, type Server } from 'node:net'
import type { Mail } from '@beauty-salon-backend/domain'
import { afterEach, beforeEach, describe, expect, it } from 'vitest'
import { createLogger } from '../../logging/logger'
import { SmtpMailer, type SmtpSettings } from '../smtp-mailer'

/** A server nobody listens on: every connection is refused at once. */
const unreachable: SmtpSettings = {
  host: '127.0.0.1',
  port: 1,
  tls: 'none',
  user: 'salon-api',
  password: 'smtp-password',
  from: 'Beauty Salon <no-reply@salon.example>',
}

const TOKEN = 'Xq3vT0kEnFr0mTh3Ma1lXq3vT0kEnFr0mTh3Ma1lAb'

const LINK = `https://app.salon.example/verify-email#token=${TOKEN}`

/** A mail in Japanese, whose subject and text are written in every language */
const mail = (overrides: Partial<Mail> = {}): Mail => ({
  to: 'hanako@example.com',
  language: 'ja',
  subject: { en: 'Confirm your email address', ja: 'メールアドレスの確認' },
  text: {
    en: `Open the following link.\n\n${LINK}\n`,
    ja: `次のリンクを開いてください。\n\n${LINK}\n`,
  },
  ...overrides,
})

/** A mailer whose logger writes into `lines`, one parsed object per line. */
const recordingMailer = (settings: SmtpSettings = unreachable) => {
  const lines: unknown[] = []
  const logger = createLogger(
    { level: 'info', format: 'json', environment: 'test' },
    { write: (line) => lines.push(JSON.parse(line)) },
  )
  return { mailer: new SmtpMailer(settings, logger), lines }
}

/**
 * The reply of an SMTP server to a command: every recipient is refused as
 * Postfix refuses an unknown one, naming the address; everything else is
 * accepted. The greeting names no extension, so nothing asks for AUTH or
 * STARTTLS.
 */
const replyTo = (command: string): string => {
  const verb = command.slice(0, 4).toUpperCase()
  if (verb === 'RCPT') {
    const address = /<([^>]*)>/.exec(command)?.[1] ?? ''
    return `550 5.1.1 <${address}>: Recipient address rejected: User unknown in local recipient table`
  }
  if (verb === 'QUIT') {
    return '221 2.0.0 Bye'
  }
  return '250 mail.salon.example'
}

/** An SMTP server on this machine that refuses every recipient by name. */
const recipientRefusingServer = (): Promise<Server> =>
  new Promise((resolve) => {
    const server = createServer((socket) => {
      let received = ''
      socket.setEncoding('utf8')
      socket.on('data', (chunk: string) => {
        received += chunk
        const lines = received.split('\r\n')
        received = lines.pop() ?? ''
        for (const line of lines) {
          socket.write(`${replyTo(line)}\r\n`)
          if (line.toUpperCase().startsWith('QUIT')) {
            socket.end()
          }
        }
      })
      socket.write('220 mail.salon.example ESMTP\r\n')
    })
    server.listen(0, '127.0.0.1', () => resolve(server))
  })

const portOf = (server: Server): number => {
  const address: AddressInfo | string | null = server.address()
  if (address === null || typeof address === 'string') {
    throw new Error('The server listens on no port')
  }
  return address.port
}

/** Lets the event loop run once, so that a rejection nobody handles is reported. */
const nextTurn = (): Promise<void> =>
  new Promise((resolve) => setImmediate(resolve))

describe('SmtpMailer', () => {
  const unhandled: unknown[] = []
  const recordUnhandled = (reason: unknown): void => {
    unhandled.push(reason)
  }

  beforeEach(() => {
    unhandled.length = 0
    process.on('unhandledRejection', recordUnhandled)
  })

  afterEach(() => {
    process.off('unhandledRejection', recordUnhandled)
  })

  it('returns from deliver at once, without a value, before anything is sent', () => {
    const { mailer, lines } = recordingMailer()

    const returned = mailer.deliver(mail())

    expect(returned).toBeUndefined()
    expect(lines).toEqual([])
    return mailer.close()
  })

  it('logs a delivery the server refused, with the English subject, the language of the mail and the stage of the SMTP dialogue, once close resolves', async () => {
    const { mailer, lines } = recordingMailer()

    mailer.deliver(mail())
    await mailer.close()

    expect(lines).toEqual([
      expect.objectContaining({
        level: 'error',
        msg: 'Failed to deliver mail',
        subject: 'Confirm your email address',
        language: 'ja',
        failure: {
          code: 'ESOCKET',
          command: 'CONN',
          responseCode: null,
        },
      }),
    ])
  })

  it('logs a recipient the server refuses by the stage and the verdict alone, though the reply of the server names the recipient', async () => {
    const server = await recipientRefusingServer()
    const { mailer, lines } = recordingMailer({
      ...unreachable,
      port: portOf(server),
    })

    mailer.deliver(mail())
    await mailer.close()
    server.close()

    expect(lines).toEqual([
      expect.objectContaining({
        level: 'error',
        msg: 'Failed to deliver mail',
        subject: 'Confirm your email address',
        language: 'ja',
        failure: { code: 'EENVELOPE', command: 'RCPT TO', responseCode: 550 },
      }),
    ])
    expect(JSON.stringify(lines)).not.toContain('hanako')
  })

  it('keeps the recipient, the text, the token, the credentials and what the mail says in its language out of the log', async () => {
    const { mailer, lines } = recordingMailer()

    mailer.deliver(mail())
    await mailer.close()

    const logged = JSON.stringify(lines)
    expect(lines).toHaveLength(1)
    for (const secret of [
      'hanako@example.com',
      'hanako',
      TOKEN,
      '次のリンクを開いてください',
      'Open the following link',
      'メールアドレスの確認',
      'verify-email',
      'smtp-password',
    ]) {
      expect(logged).not.toContain(secret)
    }
  })

  it('never rejects a delivery that fails', async () => {
    const { mailer } = recordingMailer()

    mailer.deliver(mail())
    await mailer.close()
    await nextTurn()

    expect(unhandled).toEqual([])
  })

  it('waits in close for every delivery under way', async () => {
    const { mailer, lines } = recordingMailer()
    const subjects = [
      'Confirm your email address',
      'Reset your password',
      'Your password was changed',
    ]

    for (const subject of subjects) {
      mailer.deliver(mail({ subject: { en: subject, ja: 'メール' } }))
    }
    await mailer.close()

    expect(lines).toHaveLength(3)
    expect(lines).toEqual(
      expect.arrayContaining(
        subjects.map((subject) =>
          expect.objectContaining({
            level: 'error',
            msg: 'Failed to deliver mail',
            subject,
          }),
        ),
      ),
    )
  })

  it.each<SmtpSettings['tls']>(['implicit', 'starttls', 'none'])(
    'logs a refused connection with tls %s',
    async (tls) => {
      const { mailer, lines } = recordingMailer({ ...unreachable, tls })

      mailer.deliver(mail())
      await mailer.close()

      expect(lines).toEqual([
        expect.objectContaining({
          level: 'error',
          msg: 'Failed to deliver mail',
          failure: expect.objectContaining({ code: 'ESOCKET' }),
        }),
      ])
    },
  )

  it('resolves close when nothing was sent', async () => {
    const { mailer, lines } = recordingMailer()

    await mailer.close()

    expect(lines).toEqual([])
  })
})
