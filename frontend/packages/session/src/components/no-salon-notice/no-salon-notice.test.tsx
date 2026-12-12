import { languageStore } from '@beauty-salon-frontend/io'
import { itShouldBeAccessibleInEveryStory } from '@beauty-salon-frontend/testing'
import { composeStories } from '@storybook/react-vite'
import { screen } from 'storybook/test'
import { afterEach, describe, expect, it } from 'vitest'
import * as noSalonNoticeStories from './no-salon-notice.stories'

const stories = composeStories(noSalonNoticeStories)

describe('NoSalonNotice', () => {
  itShouldBeAccessibleInEveryStory(stories)

  it('should head a screen of its own with the account belonging to no salon, and say how it joins one', async () => {
    // Act
    await stories.OwnScreen.run()

    // Assert
    expect(
      screen.getByRole('heading', { name: 'どのサロンにも属していません' }),
    ).toBeVisible()
    expect(
      screen.getByText(/招待のメールを受け取り、そのリンクから参加すると/),
    ).toBeVisible()
  })

  it('should say the same where the content of a screen would be, under no heading of its own, with nothing to press', async () => {
    // Act
    await stories.InPlaceOfContent.run()

    // Assert
    expect(screen.getByText('どのサロンにも属していません')).toBeVisible()
    expect(
      screen.getByText(/招待のメールを受け取り、そのリンクから参加すると/),
    ).toBeVisible()
    expect(screen.queryByRole('heading')).toBeNull()
    expect(screen.queryByRole('button')).toBeNull()
  })
})

describe('NoSalonNotice on a page in English', () => {
  afterEach(() => {
    localStorage.clear()
  })

  it('should say in English that the account belongs to no salon', async () => {
    // Arrange
    languageStore.choose('en')

    // Act
    await stories.OwnScreen.run()

    // Assert
    expect(
      screen.getByRole('heading', { name: 'You do not belong to any salon' }),
    ).toBeVisible()
    expect(
      screen.getByText(/^This account is not on the staff of any salon now\./),
    ).toBeVisible()
  })
})
