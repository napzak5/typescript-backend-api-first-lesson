import type {
  AttachmentCrudGetUploadUrl201,
  ShareLinkCrudCreate201,
} from '@beauty-salon-frontend/api-client'
import { OWNER } from '@beauty-salon-frontend/testing/seed'
import type { APIRequestContext } from '@playwright/test'
import * as z from 'zod'
import { PORTAL } from './applications'
import { salonId } from './bookings'
import { expect, type TestApi } from './fixtures'
import { accessTokenOf } from './sign-in'

/*
 * The files of the browser tests, and a file the tests of the share links
 * begin with: the owner of the salon in Tokyo uploads it as the screen of
 * the files does, through the API and the object storage of the test
 * server, and a link that shares such a file. The seed data has no file
 * and no share link.
 */

/** A PDF of one empty page */
export const PDF = Buffer.from(
  '%PDF-1.7\n1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] >>\nendobj\ntrailer\n<< /Root 1 0 R >>\n%%EOF\n',
)

/** A PNG image of one pixel */
export const PNG = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
  'base64',
)

/** The headers of a request in the name of the owner of the salon in Tokyo */
const asTheOwner = async (
  request: APIRequestContext,
  api: TestApi,
): Promise<{ Authorization: string }> => ({
  Authorization: `Bearer ${await accessTokenOf(request, api, OWNER)}`,
})

type Issued = AttachmentCrudGetUploadUrl201['data']

/** What a test reads of the URL it is given for an upload: where to send what, and the file */
const issuedSchema = z.object({
  data: z.object({
    attachment: z.object({ id: z.string() }),
    uploadUrl: z.string(),
    uploadHeaders: z.record(z.string(), z.string()),
  }),
}) satisfies z.ZodType<{
  data: Pick<Issued, 'uploadUrl' | 'uploadHeaders'> & {
    attachment: Pick<Issued['attachment'], 'id'>
  }
}>

/**
 * A file of the salon in Tokyo that its owner uploads: the URL is asked
 * for, the bytes are sent to the storage, and the upload is finished. The
 * ID of the file.
 */
export const uploadThroughApi = async (
  request: APIRequestContext,
  api: TestApi,
  file: { name: string; mimeType: string; buffer: Buffer },
): Promise<string> => {
  const headers = await asTheOwner(request, api)
  const issued = await request.post(
    `${api.origin}/api/v1/attachments/upload-url`,
    {
      headers,
      data: {
        filename: file.name,
        contentType: file.mimeType,
        size: file.buffer.length,
        salonId: await salonId(api),
      },
    },
  )
  expect(issued.status()).toBe(201)
  const { attachment, uploadUrl, uploadHeaders } = issuedSchema.parse(
    await issued.json(),
  ).data
  const stored = await request.put(uploadUrl, {
    headers: uploadHeaders,
    data: file.buffer,
  })
  expect(stored.ok()).toBe(true)
  const completed = await request.post(
    `${api.origin}/api/v1/attachments/${attachment.id}/complete`,
    { headers },
  )
  expect(completed.status()).toBe(200)

  return attachment.id
}

type Shared = ShareLinkCrudCreate201['data']

/** What a test reads of a link it made: the link and its token */
const sharedSchema = z.object({
  data: z.object({
    shareLink: z.object({ id: z.string() }),
    token: z.string(),
  }),
}) satisfies z.ZodType<{
  data: Pick<Shared, 'token'> & { shareLink: Pick<Shared['shareLink'], 'id'> }
}>

/**
 * A file the owner of the salon in Tokyo uploads and shares for a day, as
 * the screens of the salon do it, through the API and the storage: the ID
 * of the link and of its file, and the address of the portal it is given as.
 */
export const shareThroughApi = async (
  request: APIRequestContext,
  api: TestApi,
  file: { name: string; mimeType: string; buffer: Buffer },
  password: string | null,
): Promise<{ id: string; attachmentId: string; address: string }> => {
  const attachmentId = await uploadThroughApi(request, api, file)
  const shared = await request.post(
    `${api.origin}/api/v1/attachments/${attachmentId}/share-links`,
    {
      headers: await asTheOwner(request, api),
      data: {
        expiresAt: new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString(),
        maxDownloads: 3,
        password,
      },
    },
  )
  expect(shared.status()).toBe(201)
  const { shareLink, token } = sharedSchema.parse(await shared.json()).data

  return {
    id: shareLink.id,
    attachmentId,
    address: `${PORTAL.origin}/share#token=${token}`,
  }
}
