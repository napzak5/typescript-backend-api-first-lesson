import { UNREAD_TYPES, unreadMessageOf } from '@beauty-salon-frontend/answers'
import { NoSalonNotice, useOwnSalon } from '@beauty-salon-frontend/session'
import {
  LoadingIndicator,
  PageHeader,
  UnreadNotice,
  useSay,
} from '@beauty-salon-frontend/ui'
import { salonScreenMessages } from '@beauty-salon-shared/i18n/messages/ui'
import type { ReactNode } from 'react'
import { Navigate } from 'react-router'
import { match, P } from 'ts-pattern'
import { SalonChoiceScreen } from './salon-choice-screen'

export type StartScreenProps = {
  /** The title of the application, while the salon of who is signed in is read */
  title: string
  /** What an administrator chooses a salon for: 「予約台帳を開くサロンを選びます。」 */
  choice: string
  /** Where the screens of a salon begin: its bookings, its sales report */
  salonHref: (salonId: string) => string
  /** What else an administrator does where the salon is chosen: 「サロンを登録する」 */
  choiceActions?: ReactNode | undefined
}

/**
 * The start of an application of a salon. An administrator chooses a salon
 * here; a member of a salon is led on to the screens of their salon, and
 * the address of the start is replaced, so going back does not lead here
 * again.
 */
export const StartScreen = ({
  title,
  choice,
  salonHref,
  choiceActions,
}: StartScreenProps) => {
  const say = useSay()
  const { salon, readAgain, readingAgain } = useOwnSalon()

  return match(salon)
    .with(undefined, () => (
      <>
        <PageHeader title={title} />
        <LoadingIndicator label={say(salonScreenMessages.start.checking)} />
      </>
    ))
    .with({ type: 'platform' }, () => (
      <SalonChoiceScreen
        description={choice}
        salonHref={({ id }) => salonHref(id)}
        actions={choiceActions}
      />
    ))
    .with({ type: 'member' }, ({ salonId }) => (
      <Navigate to={salonHref(salonId)} replace />
    ))
    .with({ type: 'none' }, () => <NoSalonNotice kind='screen' />)
    .with({ type: P.union(...UNREAD_TYPES) }, (reason) => (
      <>
        <PageHeader title={title} />
        <UnreadNotice
          message={say(
            unreadMessageOf(salonScreenMessages.names.ownSalon, reason),
          )}
          onRetry={readAgain}
          pending={readingAgain}
        />
      </>
    ))
    .exhaustive()
}
