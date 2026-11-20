// T045: strict zod schema for the AnalyzeRequest body, mirroring
// analyze.openapi.yaml#/components/schemas/AnalyzeRequest and the bounds in
// `data-model.md: AnalyzeRequest.text` (1..5000, not whitespace-only),
// `AnalyzeRequest.requestId` (UUIDv4), `AnalyzeRequest.localeHint` (ISO 639-1,
// default `he`) and `AnalyzeRequest.clientVersion` (semver).
//
// PRIVACY: a validation failure NEVER carries the offending value. zod issue
// details can echo received input, so they are deliberately discarded and a
// static message is returned instead (NFR-07, Constitution VI).

import { z } from 'zod';
import { ApiError } from '../errors.ts';

/// Upper bound on the consented text (`data-model.md: AnalyzeRequest.text`).
export const MAX_TEXT_LENGTH = 5000;

const UUID_V4_RE =
  /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
// ISO 639-1, optionally with an ISO 3166-1 region (advisory only — FR-016
// forbids gating on it).
const LOCALE_RE = /^[a-z]{2}(-[A-Z]{2})?$/;
const SEMVER_RE = /^\d+\.\d+\.\d+(\+\d+)?$/;

export const AnalyzeRequestSchema = z
  .object({
    requestId: z.string().regex(UUID_V4_RE),
    text: z
      .string()
      .min(1)
      .max(MAX_TEXT_LENGTH)
      .refine((value) => value.trim().length > 0),
    localeHint: z.string().regex(LOCALE_RE).default('he'),
    clientVersion: z.string().regex(SEMVER_RE),
  })
  .strict();

export type AnalyzeRequestBody = z.infer<typeof AnalyzeRequestSchema>;

/// Reads and validates the request body, or throws 400 `BAD_REQUEST`.
///
/// Both failure modes (unparseable JSON, schema mismatch) return a static
/// message: nothing derived from the submitted text ever leaves this function.
export async function parseAnalyzeRequest(
  request: Request,
): Promise<AnalyzeRequestBody> {
  let raw: unknown;
  try {
    raw = await request.json();
  } catch {
    throw new ApiError('BAD_REQUEST', 'Request body is not valid JSON.');
  }

  const parsed = AnalyzeRequestSchema.safeParse(raw);
  if (!parsed.success) {
    // Intentionally no issue details — they can contain the submitted value.
    throw new ApiError(
      'BAD_REQUEST',
      'Request body did not match the AnalyzeRequest contract.',
    );
  }
  return parsed.data;
}
