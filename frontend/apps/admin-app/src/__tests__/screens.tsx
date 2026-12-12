import { signInAs } from '@beauty-salon-frontend/testing/api'
import {
  type ApplicationAt,
  renderApplicationAt,
} from '@beauty-salon-frontend/testing/screens'
import type { Locale } from '@beauty-salon-shared/i18n'
import type { RenderResult } from '@testing-library/react'
import { App } from '../App'

/*
 * The application in the tests of its screens. What the tests read of a
 * screen is in `@beauty-salon-frontend/testing/screens`.
 */

/** What a list says of a page after the first that did not come */
export const REST_UNREAD =
  '続きを読み込めませんでした。通信の状態を確かめて、もう一度お試しください。'

/**
 * What the screens of the customers and the charts say in place of what
 * they read to an account that belongs to no salon any more, as the start
 * of the application says it
 */
export const NO_SALON = {
  title: 'どのサロンにも属していません',
  description:
    'このアカウントは、いま、どのサロンのスタッフにもなっていません。サロンから招待のメールを受け取り、そのリンクから参加すると、サロンの画面を使えるようになります。',
}

/** The application at an address. */
export const renderAt = (path: string, options?: ApplicationAt): RenderResult =>
  renderApplicationAt(<App />, path, options)

/**
 * The application at an address, with an account of the seed data signed
 * in on its screen, which is in the language of the page: Japanese unless
 * the test chose another.
 */
export const openAs = async (
  path: string,
  email: string,
  language: Locale = 'ja',
): Promise<RenderResult> => {
  const rendered = renderAt(path)
  await signInAs(email, language)

  return rendered
}
