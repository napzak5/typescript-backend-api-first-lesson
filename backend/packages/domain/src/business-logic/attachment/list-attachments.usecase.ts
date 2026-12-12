import { Result } from '@beauty-salon-backend/utility'
import { attachmentMessages } from '@beauty-salon-shared/i18n/messages/api'
import { AttachmentReadMapper } from '../../mappers/read/attachment.mapper'
import { AttachmentWriteMapper } from '../../mappers/write/attachment.mapper'
import type { ApiAttachmentResponse } from '../../models/attachment'
import type { Actor } from '../../models/auth'
import type { ApiPage } from '../../models/page'
import { attachmentSearchRequestSchema } from '../../schemas/attachment.schema'
import { type DomainError, DomainErrors, parseWith } from '../../shared'
import { attachmentReachOf, reachesFilesOf } from './_shared/authorization'
import type { AttachmentUseCaseDependencies } from './_shared/dependencies'

const MESSAGE = attachmentMessages.invalidAttachmentSearch

export class ListAttachmentsUseCase {
  constructor(private readonly dependencies: AttachmentUseCaseDependencies) {}

  /**
   * Lists the uploaded attachments the actor reaches, the one uploaded
   * last first. The cursor of a page is the ID of its last attachment; one
   * that names no attachment that was uploaded within the reach and the
   * salon of the query is refused, and one deleted since keeps its place.
   *
   * Whether the actor reaches any attachment is decided before the request
   * is looked at, which is why the query arrives as the caller decoded it.
   * A member of a salon is listed the attachments of that salon and is
   * refused when the query names another; an administrator is listed
   * those of every salon and of none, or of the salon the query names.
   * That salon is a filter, and is not looked up: one that is not there
   * matches nothing, and one that was deleted matches the attachments it
   * left, which the administrators keep.
   */
  async execute(
    actor: Actor,
    query: Result<unknown, DomainError>,
  ): Promise<Result<ApiPage<ApiAttachmentResponse>, DomainError>> {
    const reach = attachmentReachOf(actor)
    if (reach === null) {
      return Result.error(DomainErrors.forbidden())
    }
    if (query.type === 'error') {
      return query
    }

    const request = parseWith(
      attachmentSearchRequestSchema,
      query.data,
      MESSAGE,
    )
    if (request.type === 'error') {
      return request
    }
    const criteria = AttachmentWriteMapper.fromSearchRequest(
      request.data,
      reach,
    )
    if (criteria.salonId !== null && !reachesFilesOf(reach, criteria.salonId)) {
      return Result.error(DomainErrors.forbidden())
    }

    const listed = await this.dependencies.attachmentRepository.list(criteria)
    if (listed.type === 'error') {
      return listed
    }
    if (listed.data === null) {
      return Result.error(
        DomainErrors.validation(MESSAGE, [
          {
            field: 'cursor',
            rule: 'not_found',
            message: attachmentMessages.anAttachmentOfList,
          },
        ]),
      )
    }

    return AttachmentReadMapper.toApiAttachmentPage(listed.data, criteria)
  }
}
