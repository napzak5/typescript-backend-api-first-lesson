import { Result } from '@beauty-salon-backend/utility'
import {
  ruleMessages,
  salonMessages,
} from '@beauty-salon-shared/i18n/messages/api'
import { SalonReadMapper } from '../../mappers/read/salon.mapper'
import { SalonWriteMapper } from '../../mappers/write/salon.mapper'
import type { ApiPage } from '../../models/page'
import type { ApiSalonResponse } from '../../models/salon'
import { salonSearchRequestSchema } from '../../schemas/salon.schema'
import { type DomainError, DomainErrors, parseWith } from '../../shared'
import type { SalonUseCaseDependencies } from './_shared/dependencies'

const MESSAGE = salonMessages.invalidSalonSearch

export class ListSalonsUseCase {
  constructor(private readonly dependencies: SalonUseCaseDependencies) {}

  /**
   * Lists salons newest first. The cursor of a page is the ID of its last
   * salon, so a page stays stable while salons are added or removed. A
   * cursor that names no salon is refused, as every list refuses one.
   */
  async execute(
    input: unknown,
  ): Promise<Result<ApiPage<ApiSalonResponse>, DomainError>> {
    const request = parseWith(salonSearchRequestSchema, input, MESSAGE)
    if (request.type === 'error') {
      return request
    }

    const criteria = SalonWriteMapper.fromSearchRequest(request.data)
    const listed = await this.dependencies.salonRepository.list(criteria)
    if (listed.type === 'error') {
      return listed
    }
    if (listed.data === null) {
      return Result.error(
        DomainErrors.validation(MESSAGE, [
          {
            field: 'cursor',
            rule: 'not_found',
            message: ruleMessages.aSalon,
          },
        ]),
      )
    }

    return SalonReadMapper.toApiSalonPage(listed.data, criteria)
  }
}
