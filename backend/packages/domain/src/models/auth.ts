import type { sessions, users } from '@beauty-salon-backend/database'
import type { components, operations } from '@beauty-salon-backend/generated'
import {
  type DeepRequired,
  type Omit,
  Result,
} from '@beauty-salon-backend/utility'
import { authMessages } from '@beauty-salon-shared/i18n/messages/api'
import { z } from 'zod'
import { type DomainError, parseWith, uuidSchema } from '../shared'
import { customerIdSchema } from './customer'
import { salonIdSchema } from './salon'
import { staffIdSchema } from './staff'

// IDs: UUIDs that have been checked.
export const userIdSchema = uuidSchema.brand<'UserId'>()
export type UserId = z.infer<typeof userIdSchema>

export const sessionIdSchema = uuidSchema.brand<'SessionId'>()
export type SessionId = z.infer<typeof sessionIdSchema>

const userIdParameterSchema = z.object({ userId: userIdSchema })

export const parseUserId = (userId: unknown): Result<UserId, DomainError> =>
  Result.map(
    parseWith(userIdParameterSchema, { userId }, authMessages.invalidUserId),
    (parameters) => parameters.userId,
  )

const sessionIdParameterSchema = z.object({ sessionId: sessionIdSchema })

export const parseSessionId = (
  sessionId: unknown,
): Result<SessionId, DomainError> =>
  Result.map(
    parseWith(
      sessionIdParameterSchema,
      { sessionId },
      authMessages.invalidSessionId,
    ),
    (parameters) => parameters.sessionId,
  )

// API types, generated from TypeSpec
export type ApiUserResponse = components['schemas']['Models.UserResponse']
export type ApiSessionResponse = components['schemas']['Models.SessionResponse']
export type ApiSessionSearchRequest = NonNullable<
  operations['SessionCrud_getSessions']['parameters']['query']
>
export type ApiAuthLoginRequest =
  components['schemas']['Models.AuthLoginRequest']
export type ApiAuthLoginResponse =
  components['schemas']['Models.AuthLoginResponse']
export type ApiAuthTokenRefreshRequest =
  components['schemas']['Models.AuthTokenRefreshRequest']
export type ApiAuthRegisterRequest =
  components['schemas']['Models.AuthRegisterRequest']
export type ApiAuthEmailVerificationSendRequest =
  components['schemas']['Models.AuthEmailVerificationSendRequest']
export type ApiAuthEmailVerificationConfirmRequest =
  components['schemas']['Models.AuthEmailVerificationConfirmRequest']
export type ApiAuthPasswordForgotRequest =
  components['schemas']['Models.AuthPasswordForgotRequest']
export type ApiAuthPasswordResetVerifyRequest =
  components['schemas']['Models.AuthPasswordResetVerifyRequest']
export type ApiAuthPasswordResetConfirmRequest =
  components['schemas']['Models.AuthPasswordResetConfirmRequest']
export type ApiAuthPasswordChangeRequest =
  components['schemas']['Models.AuthPasswordChangeRequest']
export type ApiAuthTwoFactorEnableRequest =
  components['schemas']['Models.AuthTwoFactorEnableRequest']
export type ApiAuthTwoFactorSetupResponse =
  components['schemas']['Models.AuthTwoFactorSetupResponse']
export type ApiAuthTwoFactorVerifyRequest =
  components['schemas']['Models.AuthTwoFactorVerifyRequest']
export type ApiAuthTwoFactorDisableRequest =
  components['schemas']['Models.AuthTwoFactorDisableRequest']
export type ApiAuthTwoFactorBackupCodesRequest =
  components['schemas']['Models.AuthTwoFactorBackupCodesRequest']
export type ApiAuthTwoFactorBackupCodesResponse =
  components['schemas']['Models.AuthTwoFactorBackupCodesResponse']

// Database types, inferred from the Drizzle schema
export type DbUser = DeepRequired<typeof users.$inferSelect>
export type DbSession = DeepRequired<typeof sessions.$inferSelect>

/** A session before it is stored; the database assigns `id` and `createdAt`. */
export type DbNewSession = DeepRequired<
  Omit<typeof sessions.$inferInsert, 'id' | 'createdAt'>
>

/**
 * A user as the authentication reads it: the row, and the salon of the staff
 * member the user is linked to. `staffSalonId` is null when the user has no
 * staff member, or when that staff member is deleted or inactive.
 */
export type UserAccount = {
  user: DbUser
  staffSalonId: string | null
}

export type SessionWithAccount = {
  session: DbSession
  account: UserAccount
}

/** What the tokens of a session become when they are issued again. */
export type SessionRotation = Pick<
  DbNewSession,
  'tokenHash' | 'refreshTokenHash' | 'expiresAt' | 'lastActivityAt'
>

/** Where a request came from; either part may be unknown. */
export type ClientInfo = {
  ipAddress: string | null
  userAgent: string | null
}

/**
 * Where a login came from, which its session records. The address is
 * known: the API answers a request without one before it gets this far. A
 * request without the header names no user agent.
 */
export type ClientWithAddress = {
  ipAddress: string
  userAgent: string | null
}

const salonRoleSchema = z.enum(['owner', 'manager', 'staff'])

/**
 * What an actor may reach:
 * - `platform`: every salon (role `admin`)
 * - `salon`: the salon of the actor's staff member (roles `owner`,
 *   `manager`, `staff`)
 * - `customer`: the actor's own customer record (role `customer`).
 *   `customerId` is null while the account has no customer record: before
 *   the user has created their profile, or after the record was deleted
 * - `none`: a staff role without the staff member it needs, for example a
 *   staff user whose staff member was removed. Such a user can sign in and
 *   reach nothing that needs a scope.
 */
export const actorScopeSchema = z.discriminatedUnion('type', [
  z.object({ type: z.literal('platform') }),
  z.object({
    type: z.literal('salon'),
    role: salonRoleSchema,
    salonId: salonIdSchema,
    staffId: staffIdSchema,
  }),
  z.object({
    type: z.literal('customer'),
    customerId: customerIdSchema.nullable(),
  }),
  z.object({ type: z.literal('none') }),
])
export type ActorScope = z.infer<typeof actorScopeSchema>

/** The signed-in user on whose behalf a request runs. */
export const actorSchema = z.object({
  userId: userIdSchema,
  sessionId: sessionIdSchema,
  scope: actorScopeSchema,
})
export type Actor = z.infer<typeof actorSchema>
