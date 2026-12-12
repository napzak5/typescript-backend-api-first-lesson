import type { Meta, StoryObj } from '@storybook/react-vite'
import { NoSalonNotice } from './no-salon-notice'

const meta: Meta<typeof NoSalonNotice> = {
  title: 'Session/NoSalonNotice',
  component: NoSalonNotice,
}

export default meta

type Story = StoryObj<typeof meta>

/** Below the heading of a screen whose first read was refused: the customer ledger */
export const InPlaceOfContent: Story = {}

/** The start of an application, which the notice is */
export const OwnScreen: Story = {
  args: { kind: 'screen' },
}
