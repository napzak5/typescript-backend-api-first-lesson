import type {
  AuthUseCaseDependencies,
  IFileStorage,
  IMailer,
  ITwoFactorAuthenticator,
  ShareLinkUseCaseDependencies,
  StaffInvitationUseCaseDependencies,
} from '@beauty-salon-backend/domain'
import {
  Argon2PasswordHasher,
  AttachmentRepository,
  AvailableSlotRepository,
  BookingRepository,
  CustomerAllergyRepository,
  CustomerDeletionRequestRepository,
  CustomerPreferencesRepository,
  CustomerRepository,
  CustomerStatisticsRepository,
  CustomerVersionRepository,
  type Database,
  InventoryAlertRepository,
  InventoryRepository,
  type Logger,
  MedicalChartRepository,
  PaymentMethodRepository,
  PaymentRepository,
  PointRepository,
  ProductRepository,
  PurchaseOrderRepository,
  RandomBookingNumberIssuer,
  RandomPaymentNumberIssuer,
  RandomPurchaseOrderNumberIssuer,
  RandomSaleNumberIssuer,
  RandomTokenIssuer,
  ReviewReportRepository,
  ReviewRepository,
  SaleRepository,
  SalesReportRepository,
  SalonRepository,
  ServiceCategoryRepository,
  ServiceRepository,
  SessionRepository,
  ShareLinkRepository,
  StaffAccountRepository,
  StaffInvitationRepository,
  StaffProfileRepository,
  StaffRepository,
  StaffScheduleRepository,
  TreatmentRecordRepository,
  UserRepository,
} from '@beauty-salon-backend/infrastructure'
import compression from 'compression'
import cors from 'cors'
import express, { type Express } from 'express'
import helmet from 'helmet'
import { errorHandler, notFoundHandler } from './middleware/errors'
import { rateLimiting } from './middleware/rate-limiting'
import { requestLogging } from './middleware/request-logging'
import { unconditional } from './middleware/unconditional'
import { createAdminAuthRouter } from './routes/admin-auth'
import { createAttachmentRouter } from './routes/attachment'
import { createAuthRouter } from './routes/auth'
import { createAvailableSlotRouter } from './routes/available-slot'
import { createBookingRouter } from './routes/booking'
import { createBookingServiceRouter } from './routes/booking-service'
import { createCustomerRouter } from './routes/customer'
import { createCustomerBookingRouter } from './routes/customer-booking'
import { createCustomerDeletionRequestRouter } from './routes/customer-deletion-request'
import {
  createCustomerPreferencesRouter,
  createOwnCustomerPreferencesRouter,
} from './routes/customer-preferences'
import { createCustomerStatisticsRouter } from './routes/customer-statistics'
import { createCustomerVersionRouter } from './routes/customer-version'
import { createInventoryRouter } from './routes/inventory'
import { createInventoryAlertRouter } from './routes/inventory-alert'
import { createMedicalChartRouter } from './routes/medical-chart'
import { createPaymentRouter } from './routes/payment'
import { createPaymentMethodRouter } from './routes/payment-method'
import { createPointRouter } from './routes/point'
import { createProductRouter } from './routes/product'
import { createPurchaseOrderRouter } from './routes/purchase-order'
import {
  createReviewRouter,
  createSalonReviewRouter,
  createStaffReviewRouter,
} from './routes/review'
import { createReviewReportRouter } from './routes/review-report'
import { createSaleRouter } from './routes/sale'
import { createSalesReportRouter } from './routes/sales-report'
import { createSalonRouter } from './routes/salon'
import { createServiceRouter } from './routes/service'
import { createServiceCategoryRouter } from './routes/service-category'
import { createShareLinkRouter } from './routes/share-link'
import { createSharedFileRouter } from './routes/shared-file'
import { createStaffRouter } from './routes/staff'
import { createStaffAccountRouter } from './routes/staff-account'
import {
  createStaffInvitationAcceptanceRouter,
  createStaffInvitationRouter,
} from './routes/staff-invitation'
import { createStaffProfileRouter } from './routes/staff-profile'
import { createStaffScheduleRouter } from './routes/staff-schedule'
import { createSystemRouter } from './routes/system'
import { createTreatmentRecordRouter } from './routes/treatment-record'
import type { AppSettings } from './settings'
import { API_BASE_PATH, SYSTEM_BASE_PATH } from './shared/api-version'
import { createAuthenticated } from './shared/authentication'

export type { AppSettings } from './settings'

export type AppDependencies = {
  database: Database
  logger: Logger
  /** Carries the mails of the authentication flows and the invitations of staff members. */
  mailer: IMailer
  /** Holds the files of the attachments. */
  fileStorage: IFileStorage
  /** Issues and checks the codes of two-factor authentication. */
  twoFactorAuthenticator: ITwoFactorAuthenticator
  settings: AppSettings
}

/**
 * Builds the Express application. Repositories are created here, once, and
 * handed to the routes, so that a handler never reaches for a global. The
 * routes that need a signed-in user get `authenticated` to wrap their
 * handlers with.
 *
 * The order matters: every request gets its ID and logger first, the probes
 * are answered before the rate limit so that monitoring is never throttled,
 * and the two handlers at the end turn what is left over into problem
 * details.
 */
export const createApp = ({
  database,
  logger,
  mailer,
  fileStorage,
  twoFactorAuthenticator,
  settings,
}: AppDependencies): Express => {
  const app = express()

  app.set('trust proxy', settings.trustProxyHops)
  // The contract has no conditional request: an answer is never "not
  // modified", which a client that is no browser would read as an empty one.
  // Express answers so when the tag of the answer is the one a request
  // names, and to a request that names any tag at all (`*`)
  app.set('etag', false)
  app.use(unconditional)

  app.use(requestLogging(logger))
  app.use(helmet())
  app.use(
    cors({
      origin: settings.cors.origins,
      credentials: settings.cors.credentials,
      maxAge: settings.cors.maxAgeSeconds,
      // The name of a file the API answers with (the exports of the
      // customers and of the sales report): a page of another origin reads
      // it to save the file
      exposedHeaders: ['Content-Disposition'],
    }),
  )

  app.use(SYSTEM_BASE_PATH, createSystemRouter({ database }))

  app.use(rateLimiting(settings.rateLimit))
  app.use(compression())

  // One clock for every use case that needs the current time.
  const clock = (): Date => new Date()

  const authDependencies: AuthUseCaseDependencies = {
    userRepository: new UserRepository(database),
    sessionRepository: new SessionRepository(database),
    passwordHasher: new Argon2PasswordHasher(),
    tokenIssuer: new RandomTokenIssuer(),
    twoFactorAuthenticator,
    mailer,
    publicAppUrl: settings.publicAppUrl,
    clock,
  }
  const authenticated = createAuthenticated(authDependencies)

  app.use(
    `${API_BASE_PATH}/auth`,
    createAuthRouter(authDependencies, authenticated),
  )
  app.use(
    `${API_BASE_PATH}/admin/auth`,
    createAdminAuthRouter(authDependencies, authenticated),
  )
  const salonRepository = new SalonRepository(database)
  // An invitation issues a mailed token and stores the hash of a password
  // as the authentication does, so it takes its token issuer and its
  // hasher. One object serves both routers of the invitations: the one of
  // whoever was invited, below `/auth`, and the one below a staff member.
  const staffInvitationDependencies: StaffInvitationUseCaseDependencies = {
    staffInvitationRepository: new StaffInvitationRepository(database),
    salonRepository,
    passwordHasher: authDependencies.passwordHasher,
    tokenIssuer: authDependencies.tokenIssuer,
    mailer,
    publicAppUrl: settings.publicAppUrl,
    clock,
  }
  app.use(
    `${API_BASE_PATH}/auth/staff-invitation`,
    createStaffInvitationAcceptanceRouter(
      staffInvitationDependencies,
      authenticated,
    ),
  )
  app.use(
    `${API_BASE_PATH}/salons`,
    createSalonRouter({ salonRepository }, authenticated),
  )
  app.use(
    `${API_BASE_PATH}/salons/:salonId/service-categories`,
    createServiceCategoryRouter(
      {
        serviceCategoryRepository: new ServiceCategoryRepository(database),
        salonRepository,
      },
      authenticated,
    ),
  )
  app.use(
    `${API_BASE_PATH}/salons/:salonId/payment-methods`,
    createPaymentMethodRouter(
      {
        paymentMethodRepository: new PaymentMethodRepository(database),
        salonRepository,
      },
      authenticated,
    ),
  )
  app.use(
    `${API_BASE_PATH}/salons/:salonId/products`,
    createProductRouter(
      { productRepository: new ProductRepository(database), salonRepository },
      authenticated,
    ),
  )
  app.use(
    `${API_BASE_PATH}/inventory`,
    createInventoryRouter(
      {
        inventoryRepository: new InventoryRepository(database),
        salonRepository,
        clock,
      },
      authenticated,
    ),
  )
  app.use(
    `${API_BASE_PATH}/inventory-alerts`,
    createInventoryAlertRouter(
      {
        inventoryAlertRepository: new InventoryAlertRepository(database),
        salonRepository,
        clock,
      },
      authenticated,
    ),
  )
  app.use(
    `${API_BASE_PATH}/purchase-orders`,
    createPurchaseOrderRouter(
      {
        purchaseOrderRepository: new PurchaseOrderRepository(database),
        salonRepository,
        purchaseOrderNumberIssuer: new RandomPurchaseOrderNumberIssuer(),
      },
      authenticated,
    ),
  )
  app.use(
    `${API_BASE_PATH}/salons/:salonId/services`,
    createServiceRouter(
      { serviceRepository: new ServiceRepository(database), salonRepository },
      authenticated,
    ),
  )
  app.use(
    `${API_BASE_PATH}/salons/:salonId/staff`,
    createStaffRouter(
      { staffRepository: new StaffRepository(database), salonRepository },
      authenticated,
    ),
  )
  app.use(
    `${API_BASE_PATH}/salons/:salonId/staff/:id/invitation`,
    createStaffInvitationRouter(staffInvitationDependencies, authenticated),
  )
  app.use(
    `${API_BASE_PATH}/salons/:salonId/staff/:id/account`,
    createStaffAccountRouter(
      {
        staffAccountRepository: new StaffAccountRepository(database),
        salonRepository,
      },
      authenticated,
    ),
  )
  app.use(
    `${API_BASE_PATH}/salons/:salonId/staff/:id/schedules`,
    createStaffScheduleRouter(
      {
        staffScheduleRepository: new StaffScheduleRepository(database),
        salonRepository,
      },
      authenticated,
    ),
  )

  app.use(
    `${API_BASE_PATH}/salons/:salonId/available-slots`,
    createAvailableSlotRouter(
      {
        availableSlotRepository: new AvailableSlotRepository(database),
        salonRepository,
        clock,
      },
      authenticated,
    ),
  )

  app.use(
    `${API_BASE_PATH}/staff-profiles`,
    createStaffProfileRouter(
      { staffProfileRepository: new StaffProfileRepository(database) },
      authenticated,
    ),
  )
  const customerPreferencesDependencies = {
    customerPreferencesRepository: new CustomerPreferencesRepository(database),
  }
  const bookingDependencies = {
    bookingRepository: new BookingRepository(database),
    bookingNumberIssuer: new RandomBookingNumberIssuer(),
  }
  // "me" first: the router below it would take it for the ID of a customer.
  app.use(
    `${API_BASE_PATH}/customers/me/bookings`,
    createCustomerBookingRouter(
      { ...bookingDependencies, clock },
      authenticated,
    ),
  )
  app.use(
    `${API_BASE_PATH}/customers/me/preferences`,
    createOwnCustomerPreferencesRouter(
      customerPreferencesDependencies,
      authenticated,
    ),
  )
  app.use(
    `${API_BASE_PATH}/customers/:id/preferences`,
    createCustomerPreferencesRouter(
      customerPreferencesDependencies,
      authenticated,
    ),
  )
  app.use(
    `${API_BASE_PATH}/customers/:id/statistics`,
    createCustomerStatisticsRouter(
      {
        customerStatisticsRepository: new CustomerStatisticsRepository(
          database,
        ),
      },
      authenticated,
    ),
  )
  // The deletion requests, below a customer and of all customers. Any other
  // path falls through to the routers below.
  app.use(
    `${API_BASE_PATH}/customers`,
    createCustomerDeletionRequestRouter(
      {
        customerDeletionRequestRepository:
          new CustomerDeletionRequestRepository(database),
      },
      authenticated,
    ),
  )
  // Below a customer, after the routes above: the history and the versions.
  // Any other path below a customer falls through to the customer router.
  app.use(
    `${API_BASE_PATH}/customers/:id`,
    createCustomerVersionRouter(
      { customerVersionRepository: new CustomerVersionRepository(database) },
      authenticated,
    ),
  )
  app.use(
    `${API_BASE_PATH}/customers`,
    createCustomerRouter(
      { customerRepository: new CustomerRepository(database), clock },
      authenticated,
    ),
  )
  // No salon repository: the path of a booking names no salon, and whether
  // the salon of a request exists is decided in the transaction that writes.
  app.use(
    `${API_BASE_PATH}/bookings/:bookingId/services`,
    createBookingServiceRouter(bookingDependencies, authenticated),
  )
  app.use(
    `${API_BASE_PATH}/bookings`,
    createBookingRouter(bookingDependencies, authenticated),
  )
  const paymentDependencies = {
    paymentRepository: new PaymentRepository(database),
    paymentNumberIssuer: new RandomPaymentNumberIssuer(),
  }
  app.use(
    `${API_BASE_PATH}/sales`,
    createSaleRouter(
      {
        saleRepository: new SaleRepository(database),
        saleNumberIssuer: new RandomSaleNumberIssuer(),
        clock,
        ...paymentDependencies,
      },
      authenticated,
    ),
  )
  app.use(
    `${API_BASE_PATH}/payments`,
    createPaymentRouter(paymentDependencies, authenticated),
  )
  app.use(
    `${API_BASE_PATH}/sales-reports`,
    createSalesReportRouter(
      { salesReportRepository: new SalesReportRepository(database) },
      authenticated,
    ),
  )
  app.use(
    `${API_BASE_PATH}/points`,
    createPointRouter(
      { pointRepository: new PointRepository(database), clock },
      authenticated,
    ),
  )
  const reviewDependencies = {
    reviewRepository: new ReviewRepository(database),
  }
  app.use(
    `${API_BASE_PATH}/reviews`,
    createReviewRouter(reviewDependencies, authenticated),
  )
  app.use(
    `${API_BASE_PATH}/salons/:salonId/reviews`,
    createSalonReviewRouter(reviewDependencies),
  )
  app.use(
    `${API_BASE_PATH}/staff/:staffId/reviews`,
    createStaffReviewRouter(reviewDependencies),
  )
  app.use(
    `${API_BASE_PATH}/review-reports`,
    createReviewReportRouter(
      { reviewReportRepository: new ReviewReportRepository(database) },
      authenticated,
    ),
  )
  app.use(
    `${API_BASE_PATH}/medical-charts`,
    createMedicalChartRouter(
      {
        medicalChartRepository: new MedicalChartRepository(database),
        customerAllergyRepository: new CustomerAllergyRepository(database),
        clock,
      },
      authenticated,
    ),
  )
  app.use(
    `${API_BASE_PATH}/treatments`,
    createTreatmentRecordRouter(
      { treatmentRecordRepository: new TreatmentRecordRepository(database) },
      authenticated,
    ),
  )

  const attachmentRepository = new AttachmentRepository(database)
  const shareLinkDependencies: ShareLinkUseCaseDependencies = {
    shareLinkRepository: new ShareLinkRepository(database),
    attachmentRepository,
    fileStorage,
    passwordHasher: authDependencies.passwordHasher,
    tokenIssuer: authDependencies.tokenIssuer,
    clock,
  }
  // Before the routes of the attachments, which would read `share-links`
  // as the ID of one where a path has their shape
  // (`/share-links/download-url`).
  app.use(
    `${API_BASE_PATH}/attachments`,
    createShareLinkRouter(shareLinkDependencies, authenticated),
  )
  app.use(
    `${API_BASE_PATH}/attachments`,
    createAttachmentRouter(
      { attachmentRepository, salonRepository, fileStorage, clock },
      authenticated,
    ),
  )
  app.use(
    `${API_BASE_PATH}/share`,
    createSharedFileRouter(shareLinkDependencies),
  )

  app.use(notFoundHandler)
  app.use(errorHandler)

  return app
}
