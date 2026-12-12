import { match, P } from 'ts-pattern'

/**
 * What a failed delivery leaves for the log: the stage of the SMTP dialogue
 * and the server's verdict, never the message or its recipient. The text of
 * the error is left out as well: nodemailer appends the reply of the server
 * to it, and a server that refuses a recipient commonly names the address in
 * that reply (`550 5.1.1 <hanako@example.com>: Recipient address rejected`).
 */
export const describeMailFailure = (error: unknown) => ({
  code: match(error)
    .with({ code: P.string }, ({ code }) => code)
    .otherwise(() => null),
  command: match(error)
    .with({ command: P.string }, ({ command }) => command)
    .otherwise(() => null),
  responseCode: match(error)
    .with({ responseCode: P.number }, ({ responseCode }) => responseCode)
    .otherwise(() => null),
})
