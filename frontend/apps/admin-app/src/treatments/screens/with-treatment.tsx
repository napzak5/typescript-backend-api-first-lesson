import {
  UNREAD_TYPES,
  unreadMessageOf,
  whyUnread,
} from '@beauty-salon-frontend/answers'
import type {
  ModelsBookingResponse,
  ModelsCustomerResponse,
  ModelsProductResponse,
  ModelsSalonResponse,
  ModelsServiceResponse,
  ModelsStaffProfileResponse,
  ModelsTreatmentRecordResponse,
} from '@beauty-salon-frontend/api-client'
import { OtherSalonNotice } from '@beauty-salon-frontend/salon-screens'
import {
  ButtonLink,
  LoadingIndicator,
  PageHeader,
  UnreadNotice,
  useSay,
} from '@beauty-salon-frontend/ui'
import { adminTreatmentMessages } from '@beauty-salon-shared/i18n/messages/admin'
import { skipToken, useQuery } from '@tanstack/react-query'
import type { ReactNode } from 'react'
import { match, P } from 'ts-pattern'
import { bookingKeyOf, readBooking } from '../../bookings/api/bookings-api'
import { WithStaffAndServices } from '../../bookings/screens/with-booking'
import { customerKeyOf, readCustomer } from '../../customers/api/customers-api'
import { treatmentsHrefOf } from '../../navigation'
import { productsKeyOf, readProducts } from '../../products/api/products-api'
import { readTreatment, treatmentKeyOf } from '../api/treatments-api'

const { frame: FRAME, names } = adminTreatmentMessages

/** What a screen of a record names and offers, read with the record */
export type TreatmentContext = {
  record: ModelsTreatmentRecordResponse
  booking: ModelsBookingResponse
  /** The customer; `undefined` for one who left the ledger */
  customer: ModelsCustomerResponse | undefined
  staff: readonly ModelsStaffProfileResponse[]
  services: readonly ModelsServiceResponse[]
  products: readonly ModelsProductResponse[]
}

type WithTreatmentProps = {
  salon: ModelsSalonResponse
  treatmentId: string
  /** The title of the screen, in the language of the page */
  title: string
  /**
   * Whether the record is shown only once it was read anew: a screen that
   * writes it does, so that a form opens with what is stored now and is
   * not taken away by an answer nobody asked for
   */
  fresh: boolean
  /** The screen, below its heading, for the record that was read */
  children: (context: TreatmentContext) => ReactNode
}

/** What is said of a record that is not found: the way to the list */
const TreatmentNotFound = ({ salonId }: { salonId: string }) => {
  const say = useSay()

  return (
    <>
      <PageHeader
        title={say(FRAME.notFound)}
        description={say(FRAME.notFoundDescription)}
      />
      <ButtonLink href={treatmentsHrefOf(salonId)}>
        {say(FRAME.toList)}
      </ButtonLink>
    </>
  )
}

/**
 * A screen of a treatment record of the salon of the address, with what
 * it names: its booking, its customer, the members of the staff, the
 * services and the products of the salon. The booking says which salon
 * the record is of: a record of the booking of another salon is not one
 * of this salon's.
 *
 * What the record names is read once the record was. One heading stays
 * while the reads go on, so that it keeps the focus the screen gave it.
 */
export const WithTreatment = ({
  salon,
  treatmentId,
  title,
  fresh,
  children,
}: WithTreatmentProps) => {
  const say = useSay()
  const read = useQuery({
    queryKey: treatmentKeyOf(treatmentId),
    queryFn: () => readTreatment(treatmentId),
    staleTime: 0,
    refetchOnWindowFocus: !fresh,
    refetchOnReconnect: !fresh,
  })
  const shown = !fresh || read.isFetchedAfterMount ? read.data : undefined
  const record = shown?.type === 'found' ? shown.record : undefined
  const booking = useQuery({
    queryKey: bookingKeyOf(record?.bookingId ?? ''),
    queryFn:
      record === undefined ? skipToken : () => readBooking(record.bookingId),
  })
  const customer = useQuery({
    queryKey: customerKeyOf(record?.customerId ?? ''),
    queryFn:
      record === undefined ? skipToken : () => readCustomer(record.customerId),
  })
  const products = useQuery({
    queryKey: productsKeyOf(salon.id),
    queryFn: record === undefined ? skipToken : () => readProducts(salon.id),
    refetchOnReconnect: false,
  })
  const header = <PageHeader title={title} description={salon.name} />
  const loading = (
    <>
      {header}
      <LoadingIndicator label={say(FRAME.loading)} />
    </>
  )

  return (
    match([shown, booking.data, customer.data, products.data])
      .with([undefined, P._, P._, P._], () => loading)
      .with([{ type: 'notFound' }, P._, P._, P._], () => (
        <TreatmentNotFound salonId={salon.id} />
      ))
      // To a member of another salon the record is not found: a 403 is the answer to an account of no salon
      .with([{ type: 'forbidden' }, P._, P._, P._], () => (
        <>
          {header}
          <OtherSalonNotice what={names.recordsOfTheSalon} />
        </>
      ))
      .with([{ type: P.union(...UNREAD_TYPES) }, P._, P._, P._], ([reason]) => (
        <>
          {header}
          <UnreadNotice
            message={say(unreadMessageOf(names.record, reason))}
            onRetry={() => void read.refetch()}
            pending={read.isFetching}
          />
        </>
      ))
      .with(
        [{ type: 'found' }, undefined, P._, P._],
        [{ type: 'found' }, P._, undefined, P._],
        [{ type: 'found' }, P._, P._, undefined],
        () => loading,
      )
      .with(
        [
          { type: 'found' },
          { type: 'found', booking: { salonId: salon.id } },
          { type: P.union('found', 'notFound') },
          { type: 'found' },
        ],
        ([{ record: found }, ofBooking, ofCustomer, ofProducts]) => (
          <>
            {header}
            <WithStaffAndServices salonId={salon.id}>
              {(staff, services) =>
                children({
                  record: found,
                  booking: ofBooking.booking,
                  customer:
                    ofCustomer.type === 'found'
                      ? ofCustomer.customer
                      : undefined,
                  staff,
                  services,
                  products: ofProducts.items,
                })
              }
            </WithStaffAndServices>
          </>
        ),
      )
      // The booking of a record stays while the record does: a record of a booking of another salon is not this salon's
      .with(
        [
          { type: 'found' },
          { type: 'found' },
          { type: P.union('found', 'notFound') },
          { type: 'found' },
        ],
        [
          { type: 'found' },
          { type: P.union('notFound', 'forbidden') },
          P._,
          P._,
        ],
        () => <TreatmentNotFound salonId={salon.id} />,
      )
      .with(
        [{ type: 'found' }, { type: P.union(...UNREAD_TYPES) }, P._, P._],
        // The customer is read behind the record, whose read tells an account
        // that belongs to no salon so: a 403 here is a salon it left meanwhile
        [
          { type: 'found' },
          P._,
          { type: P.union(...UNREAD_TYPES, 'forbidden') },
          P._,
        ],
        [
          { type: 'found' },
          P._,
          P._,
          { type: P.union(...UNREAD_TYPES, 'notFound') },
        ],
        ([, ...reads]) => (
          <>
            {header}
            <UnreadNotice
              message={say(unreadMessageOf(names.record, whyUnread(reads)))}
              onRetry={() => {
                void booking.refetch()
                void customer.refetch()
                void products.refetch()
              }}
              pending={
                booking.isFetching || customer.isFetching || products.isFetching
              }
            />
          </>
        ),
      )
      .exhaustive()
  )
}
