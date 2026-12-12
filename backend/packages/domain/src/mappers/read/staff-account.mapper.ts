import {
  SalonRoleTypeSchema,
  StaffAccountStatusTypeSchema,
} from '@beauty-salon-backend/generated'
import { Result } from '@beauty-salon-backend/utility'
import { z } from 'zod'
import type {
  ApiStaffAccountResponse,
  DbStaffAccount,
} from '../../models/staff-account'
import { type DomainError, parseStored } from '../../shared'
import { timestampSchema } from './columns'

/**
 * A row of `users` → the account of a staff member as the API shows it to
 * the salon. Property names are the column names. The properties are named
 * one by one, so that nothing a row carries beyond them is passed on.
 *
 * The column of the role also has the roles of customers and
 * administrators. A user that names a staff member has neither
 * (`users_staff_needs_salon_role`). The column of the status also has
 * `unverified` and `deleted`: an account of a staff member is made active
 * by the acceptance of an invitation, and a deleted one is not read. The
 * stored role and status are checked all the same: a row that had another
 * is a `database` error, not a response the contract does not allow.
 * `timestamptz` is read in PostgreSQL's text format and returned as
 * ISO 8601.
 */

const convertedColumnsSchema = z.object({
  role: SalonRoleTypeSchema,
  status: StaffAccountStatusTypeSchema,
  lastLoginAt: timestampSchema.nullable(),
  createdAt: timestampSchema,
  updatedAt: timestampSchema,
}) satisfies z.ZodType<
  Pick<
    ApiStaffAccountResponse,
    'role' | 'status' | 'lastLoginAt' | 'createdAt' | 'updatedAt'
  >
>

export const StaffAccountReadMapper = {
  toApiStaffAccount(
    account: DbStaffAccount,
  ): Result<ApiStaffAccountResponse, DomainError> {
    const { id, email, twoFactorStatus } = account

    return Result.map(
      parseStored(
        convertedColumnsSchema,
        account,
        `Stored account ${account.id} of a staff member does not match the API model`,
      ),
      (converted) => ({ id, email, twoFactorStatus, ...converted }),
    )
  },
}
