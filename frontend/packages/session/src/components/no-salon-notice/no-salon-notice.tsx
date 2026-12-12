import { EmptyState, PageHeader, useSay } from '@beauty-salon-frontend/ui'
import { sessionMessages } from '@beauty-salon-shared/i18n/messages/ui'
import { match } from 'ts-pattern'

type NoSalonNoticeKind = 'content' | 'screen'

export type NoSalonNoticeProps = {
  /**
   * `content` where the content of a screen would be, below the heading
   * the screen keeps: a screen whose first read the API refused the
   * account. `screen` as the screen itself, under a heading of its own:
   * the start of an application
   */
  kind?: NoSalonNoticeKind | undefined
}

/**
 * What an account of a salon role that no salon reaches is told: the
 * screens of a salon have nothing to show it until it joins one. It says
 * so, and how it joins one; nothing that reads again, which would be
 * refused again.
 */
export const NoSalonNotice = ({ kind = 'content' }: NoSalonNoticeProps) => {
  const say = useSay()
  const title = say(sessionMessages.noSalon.title)
  const description = say(sessionMessages.noSalon.description)

  return match(kind)
    .with('content', () => (
      <EmptyState title={title} description={description} />
    ))
    .with('screen', () => (
      <PageHeader title={title} description={description} />
    ))
    .exhaustive()
}
