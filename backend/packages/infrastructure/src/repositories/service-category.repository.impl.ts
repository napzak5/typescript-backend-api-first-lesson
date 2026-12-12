import { serviceCategories, services } from '@beauty-salon-backend/database'
import {
  type CategoryId,
  type DbNewServiceCategory,
  type DbServiceCategory,
  type DbServiceCategoryChanges,
  type DomainError,
  type IServiceCategoryRepository,
  isWithinSubtree,
  type SalonId,
  type ServiceCategoryCreation,
  type ServiceCategoryList,
  type ServiceCategoryListCriteria,
  type ServiceCategoryUpdate,
} from '@beauty-salon-backend/domain'
import { Result } from '@beauty-salon-backend/utility'
import { and, asc, count, eq, isNull, sql } from 'drizzle-orm'
import { attempt } from '../database/attempt'
import { CLOCK } from '../database/clock'
import { totalOf } from '../database/count'
import type { Database, DatabaseExecutor } from '../database/index'
import { AT_ONE_MOMENT } from '../database/snapshot'
import { written } from '../database/written'

const ofSalon = (salonId: SalonId, id: string) =>
  and(eq(serviceCategories.id, id), eq(serviceCategories.salonId, salonId))

/**
 * Locks every category of the salon, in the order of their IDs, and returns
 * the parent of each. Whoever is about to change the shape of the hierarchy
 * takes these locks first, always in this order: two such writes then run
 * one after the other, and neither waits for a row the other holds.
 */
const lockHierarchy = async (
  executor: DatabaseExecutor,
  salonId: SalonId,
): Promise<Map<string, string | null>> => {
  const rows = await executor
    .select({
      id: serviceCategories.id,
      parentId: serviceCategories.parentId,
    })
    .from(serviceCategories)
    .where(eq(serviceCategories.salonId, salonId))
    .orderBy(asc(serviceCategories.id))
    .for('update')

  return new Map(rows.map((row) => [row.id, row.parentId]))
}

export class ServiceCategoryRepository implements IServiceCategoryRepository {
  constructor(private readonly db: Database) {}

  async create(
    salonId: SalonId,
    category: DbNewServiceCategory,
  ): Promise<Result<ServiceCategoryCreation, DomainError>> {
    const created = await attempt('Failed to create service category', () =>
      this.db.transaction(
        async (tx): Promise<ServiceCategoryCreation | null> => {
          if (category.parentId !== null) {
            // The lock keeps the parent from being deleted before the
            // category is stored below it.
            const [parent] = await tx
              .select({ id: serviceCategories.id })
              .from(serviceCategories)
              .where(ofSalon(salonId, category.parentId))
              .for('key share')
            if (parent === undefined) {
              return { type: 'parentNotFound' }
            }
          }

          const [inserted] = await tx
            .insert(serviceCategories)
            .values({ ...category, salonId })
            .returning()

          return inserted === undefined
            ? null
            : { type: 'created', category: inserted }
        },
      ),
    )

    return Result.flatMap(created, written('Insert of service category'))
  }

  async findById(
    salonId: SalonId,
    id: CategoryId,
  ): Promise<Result<DbServiceCategory | null, DomainError>> {
    return attempt('Failed to find service category', async () => {
      const [category] = await this.db
        .select()
        .from(serviceCategories)
        .where(ofSalon(salonId, id))
        .limit(1)

      return category ?? null
    })
  }

  async list({
    salonId,
    limit,
    after,
    isActive,
  }: ServiceCategoryListCriteria): Promise<
    Result<ServiceCategoryList | null, DomainError>
  > {
    const filters = and(
      eq(serviceCategories.salonId, salonId),
      isActive === null ? undefined : eq(serviceCategories.isActive, isActive),
    )

    return attempt('Failed to list service categories', () =>
      // The page and the number of categories of one moment: a category
      // written meanwhile is in both or in neither.
      this.db.transaction(async (tx) => {
        // Keyset pagination on (displayOrder, id): the page starts after the
        // category the cursor names, which must still be there to say where.
        const [cursor] =
          after === null
            ? []
            : await tx
                .select({
                  displayOrder: serviceCategories.displayOrder,
                  id: serviceCategories.id,
                })
                .from(serviceCategories)
                .where(ofSalon(salonId, after))
        if (after !== null && cursor === undefined) {
          return null
        }
        const afterCursor =
          cursor === undefined
            ? undefined
            : sql`(${serviceCategories.displayOrder}, ${serviceCategories.id}) > (${cursor.displayOrder}::integer, ${cursor.id}::uuid)`

        const page = await tx
          .select()
          .from(serviceCategories)
          .where(and(filters, afterCursor))
          .orderBy(
            asc(serviceCategories.displayOrder),
            asc(serviceCategories.id),
          )
          // One extra row tells whether another page follows.
          .limit(limit + 1)
        const counted = await tx
          .select({ total: count() })
          .from(serviceCategories)
          .where(filters)

        return {
          categories: page.slice(0, limit),
          total: totalOf(counted),
          hasMore: page.length > limit,
        }
      }, AT_ONE_MOMENT),
    )
  }

  async update(
    salonId: SalonId,
    id: CategoryId,
    changes: DbServiceCategoryChanges,
  ): Promise<Result<ServiceCategoryUpdate, DomainError>> {
    const { parentId } = changes

    return attempt('Failed to update service category', () =>
      this.db.transaction(async (tx): Promise<ServiceCategoryUpdate> => {
        if (parentId !== undefined && parentId !== null) {
          const parentOf = await lockHierarchy(tx, salonId)
          if (!parentOf.has(id)) {
            return { type: 'notFound' }
          }
          if (!parentOf.has(parentId)) {
            return { type: 'parentNotFound' }
          }
          if (isWithinSubtree(parentOf, id, parentId)) {
            return { type: 'parentWithinSubtree' }
          }
        }

        const [updated] = await tx
          .update(serviceCategories)
          .set({ ...changes, updatedAt: CLOCK })
          .where(ofSalon(salonId, id))
          .returning()

        return updated === undefined
          ? { type: 'notFound' }
          : { type: 'updated', category: updated }
      }),
    )
  }

  async delete(
    salonId: SalonId,
    id: CategoryId,
  ): Promise<Result<boolean, DomainError>> {
    return attempt('Failed to delete service category', () =>
      this.db.transaction(async (tx) => {
        // Deleting a category moves its subcategories to the top, which
        // changes the hierarchy: the same locks as for a new parent.
        const parentOf = await lockHierarchy(tx, salonId)
        if (!parentOf.has(id)) {
          return false
        }

        // The services of the category are held next, deleted ones
        // included, in the order of their IDs, as every write that holds
        // several services takes them (`lockServices` of
        // `service.repository.impl.ts`). Left to the update below and to the
        // foreign key, they would be taken in the order a scan finds them,
        // and a write that holds one of them and wants another could wait
        // for this deletion while this deletion waits for it: such a write
        // need not wait at the category first, as one that changes prices
        // names none. A write that puts a service into a category holds the
        // category before its services, as this deletion does. FOR NO KEY
        // UPDATE, the lock the update and the foreign key take: a row that
        // comes to refer to a service is written past it.
        await tx
          .select({ id: services.id })
          .from(services)
          .where(eq(services.categoryId, id))
          .orderBy(asc(services.id))
          .for('no key update')

        // The foreign keys would set these to null as well, but without
        // stamping the rows: a client that reads what changed since a time
        // would miss them. A deleted service is shown nowhere, and the
        // foreign key takes it out of the category.
        await tx
          .update(serviceCategories)
          .set({ parentId: null, updatedAt: CLOCK })
          .where(
            and(
              eq(serviceCategories.salonId, salonId),
              eq(serviceCategories.parentId, id),
            ),
          )
        await tx
          .update(services)
          .set({ categoryId: null, updatedAt: CLOCK })
          .where(and(eq(services.categoryId, id), isNull(services.deletedAt)))

        await tx.delete(serviceCategories).where(ofSalon(salonId, id))

        return true
      }),
    )
  }
}
