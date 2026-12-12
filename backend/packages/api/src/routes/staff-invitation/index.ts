import type { StaffInvitationUseCaseDependencies } from '@beauty-salon-backend/domain'
import { Router } from 'express'
import { jsonBody } from '../../middleware/json-body'
import type { Authenticated } from '../../shared/authentication'
import { neverStored } from '../../shared/never-stored'
import { acceptStaffInvitationHandler } from './accept-staff-invitation.handler'
import { createStaffInvitationHandler } from './create-staff-invitation.handler'
import { deleteStaffInvitationHandler } from './delete-staff-invitation.handler'
import { getStaffInvitationHandler } from './get-staff-invitation.handler'
import { joinStaffInvitationHandler } from './join-staff-invitation.handler'
import { verifyStaffInvitationHandler } from './verify-staff-invitation.handler'

/**
 * Routes of the invitation of a staff member for whoever invites, relative
 * to where the router is mounted, which is below a staff member of a salon
 * (`/salons/:salonId/staff/:id/invitation`): the router takes `salonId`
 * and `id` from there. One handler per operation of `StaffInvitations` in
 * the TypeSpec definition. All need a signed-in user:
 *
 * - GET    /  get
 * - POST   /  create (in the place of the invitation the staff member holds)
 * - DELETE /  delete
 */
export const createStaffInvitationRouter = (
  dependencies: StaffInvitationUseCaseDependencies,
  authenticated: Authenticated,
): Router => {
  const router = Router({ mergeParams: true })

  router.get('/', getStaffInvitationHandler(dependencies, authenticated))
  router.post(
    '/',
    jsonBody,
    createStaffInvitationHandler(dependencies, authenticated),
  )
  router.delete('/', deleteStaffInvitationHandler(dependencies, authenticated))

  return router
}

/**
 * Routes of an invitation for whoever was invited, relative to where the
 * router is mounted (`/auth/staff-invitation`). They are operations of
 * `AuthCrud` in the TypeSpec definition. The holder of a token has no
 * account to sign in to yet, or has one that joins, and only joining needs
 * a signed-in user:
 *
 * - POST /verify  verifyStaffInvitation
 * - POST /accept  acceptStaffInvitation
 * - POST /join    joinStaffInvitation (signed in)
 */
export const createStaffInvitationAcceptanceRouter = (
  dependencies: StaffInvitationUseCaseDependencies,
  authenticated: Authenticated,
): Router => {
  const router = Router()

  // The answers tell what a mailed token gives access to. The router of
  // the authentication, mounted at a prefix of this path, sets the header
  // for every path below `/auth` already; set here as well, the answers do
  // not depend on which of the two routers is mounted first.
  router.use(neverStored)

  router.post('/verify', jsonBody, verifyStaffInvitationHandler(dependencies))
  router.post('/accept', jsonBody, acceptStaffInvitationHandler(dependencies))
  router.post(
    '/join',
    jsonBody,
    joinStaffInvitationHandler(dependencies, authenticated),
  )

  return router
}
