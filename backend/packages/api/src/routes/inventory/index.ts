import type { InventoryUseCaseDependencies } from '@beauty-salon-backend/domain'
import { Router } from 'express'
import { jsonBody } from '../../middleware/json-body'
import type { Authenticated } from '../../shared/authentication'
import { createInventoryHandler } from './create-inventory.handler'
import { deleteInventoryHandler } from './delete-inventory.handler'
import { getInventoryHandler } from './get-inventory.handler'
import { getInventoryValueReportHandler } from './get-inventory-value-report.handler'
import { listExpiringInventoryHandler } from './list-expiring-inventory.handler'
import { listInventoryHandler } from './list-inventory.handler'
import { listInventoryMovementsHandler } from './list-inventory-movements.handler'
import { listLowStockInventoryHandler } from './list-low-stock-inventory.handler'
import { performStockCountHandler } from './perform-stock-count.handler'
import { recordInventoryMovementHandler } from './record-inventory-movement.handler'
import { updateInventoryHandler } from './update-inventory.handler'

/**
 * Inventory routes, relative to where the router is mounted. One handler
 * per operation of `InventoryCrud` in the TypeSpec definition that is
 * implemented; every one of them needs a signed-in user, and the use cases
 * decide who may:
 *
 * - GET    /                list
 * - POST   /                create
 * - GET    /low-stock       listLowStock
 * - GET    /expiring        listExpiring
 * - POST   /movement        recordMovement
 * - POST   /stock-count     performStockCount
 * - GET    /value-report    getValueReport
 * - GET    /:id             get
 * - PATCH  /:id             update
 * - DELETE /:id             delete
 * - GET    /:id/movements   listMovements
 *
 * The operations with a path of their own come before `/:id`, which would
 * take their names for IDs.
 */
export const createInventoryRouter = (
  dependencies: InventoryUseCaseDependencies,
  authenticated: Authenticated,
): Router => {
  const router = Router()

  router.get('/', listInventoryHandler(dependencies, authenticated))
  router.post(
    '/',
    jsonBody,
    createInventoryHandler(dependencies, authenticated),
  )
  router.get(
    '/low-stock',
    listLowStockInventoryHandler(dependencies, authenticated),
  )
  router.get(
    '/expiring',
    listExpiringInventoryHandler(dependencies, authenticated),
  )
  router.post(
    '/movement',
    jsonBody,
    recordInventoryMovementHandler(dependencies, authenticated),
  )
  router.post(
    '/stock-count',
    jsonBody,
    performStockCountHandler(dependencies, authenticated),
  )
  router.get(
    '/value-report',
    getInventoryValueReportHandler(dependencies, authenticated),
  )
  router.get('/:id', getInventoryHandler(dependencies, authenticated))
  router.patch(
    '/:id',
    jsonBody,
    updateInventoryHandler(dependencies, authenticated),
  )
  router.delete('/:id', deleteInventoryHandler(dependencies, authenticated))
  router.get(
    '/:id/movements',
    listInventoryMovementsHandler(dependencies, authenticated),
  )

  return router
}
