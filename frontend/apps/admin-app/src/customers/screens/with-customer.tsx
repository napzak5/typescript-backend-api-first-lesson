import { UNREAD_TYPES, unreadMessageOf } from '@beauty-salon-frontend/answers'
import type {
  ModelsCustomerResponse,
  ModelsSalonResponse,
} from '@beauty-salon-frontend/api-client'
import { NoSalonNotice } from '@beauty-salon-frontend/session'
import {
  ButtonLink,
  LoadingIndicator,
  PageHeader,
  UnreadNotice,
  useSay,
} from '@beauty-salon-frontend/ui'
import type { LocalizedText } from '@beauty-salon-shared/i18n'
import { adminCustomerMessages } from '@beauty-salon-shared/i18n/messages/admin'
import { useQuery } from '@tanstack/react-query'
import type { ReactNode } from 'react'
import { useParams } from 'react-router'
import { match, P } from 'ts-pattern'
import { customersHrefOf } from '../../navigation'
import {
  customerKanaOf,
  customerKeyOf,
  customerNameOf,
  readCustomer,
} from '../api/customers-api'

const { names, naming, notFound, customer: words } = adminCustomerMessages

export type WithCustomerProps = {
  salon: ModelsSalonResponse
  /** The title of the screen, said in the language of the page */
  title: string
  /**
   * Whether the screen shows the customer only once they were read anew:
   * a screen that writes them does, so that what it writes on is what the
   * ledger holds now. A screen that shows them shows what was read before
   * at once, and what is read anew when it comes.
   */
  fresh: boolean
  /** The screen, below its heading, for the customer of the address that was read */
  children: (customer: ModelsCustomerResponse) => ReactNode
  /**
   * The screen for a customer the ledger does not show: one who was
   * removed may still be shown from their history. `undefined` for a
   * screen that shows them as not found
   */
  removed?: ((customerId: string) => ReactNode) | undefined
}

type CustomerNotFoundProps = {
  salon: ModelsSalonResponse
  /** The account is shown the customers who were removed: none was, with the ID */
  removedShown?: boolean | undefined
}

/** What a screen of a customer says when there is none to show. */
export const CustomerNotFound = ({
  salon,
  removedShown = false,
}: CustomerNotFoundProps) => {
  const say = useSay()

  return (
    <>
      <PageHeader
        title={say(notFound.title)}
        description={say(
          removedShown ? notFound.checkTheAddress : notFound.removedNotShown,
        )}
      />
      <ButtonLink href={customersHrefOf(salon.id)}>
        {say(notFound.toLedger)}
      </ButtonLink>
    </>
  )
}

/** What a name is made of: the name, and how it is read */
type Named = Pick<
  ModelsCustomerResponse,
  'firstName' | 'lastName' | 'firstNameKana' | 'lastNameKana'
>

/** The name of a customer, with its kana when there is one: 「山田 花子（ヤマダ ハナコ）」. */
export const fullNameOf = (customer: Named): LocalizedText =>
  naming.full(customerNameOf(customer), customerKanaOf(customer))

/** The same below the heading of a screen of the customer: 「山田 花子（ヤマダ ハナコ） 様」. */
export const honoredNameOf = (customer: Named): LocalizedText =>
  naming.honoredFull(customerNameOf(customer), customerKanaOf(customer))

/**
 * A screen of a customer of the ledger, below the salon of the address.
 * The customer is read whenever the screen opens. A customer who was
 * removed from the ledger is not found, as one who never was, unless the
 * screen shows such a customer otherwise (`removed`). An account the API
 * refuses belongs to no salon any more, since a member of any salon reads
 * the ledger: it is told so, as at the start of the application, and is
 * offered nothing to read again.
 *
 * Below the heading, the customer is named as soon as they are read.
 */
export const WithCustomer = ({
  salon,
  title,
  fresh,
  children,
  removed,
}: WithCustomerProps) => {
  const say = useSay()
  const { customerId = '' } = useParams()
  const read = useQuery({
    queryKey: customerKeyOf(customerId),
    queryFn: () => readCustomer(customerId),
    // Customers are written at every salon: what is shown is read whenever the screen opens
    staleTime: 0,
    refetchOnReconnect: !fresh,
  })
  const shown = !fresh || read.isFetchedAfterMount ? read.data : undefined

  return match(shown)
    .with(undefined, () => (
      <>
        <PageHeader title={title} description={salon.name} />
        <LoadingIndicator label={say(words.loading)} />
      </>
    ))
    .with({ type: 'found' }, ({ customer }) => (
      <>
        <PageHeader title={title} description={salon.name} />
        <p>{say(honoredNameOf(customer))}</p>
        {children(customer)}
      </>
    ))
    .with({ type: 'notFound' }, () =>
      removed === undefined ? (
        <CustomerNotFound salon={salon} />
      ) : (
        removed(customerId)
      ),
    )
    .with({ type: 'forbidden' }, () => (
      <>
        <PageHeader title={title} description={salon.name} />
        <NoSalonNotice />
      </>
    ))
    .with({ type: P.union(...UNREAD_TYPES) }, (reason) => (
      <>
        <PageHeader title={title} description={salon.name} />
        <UnreadNotice
          message={say(unreadMessageOf(names.customer, reason))}
          onRetry={() => void read.refetch()}
          pending={read.isFetching}
        />
      </>
    ))
    .exhaustive()
}
