// T406: strict zod schema for the CheckUrlRequest body (FR-24).
//
// Mirrors `specs/004-link-check-flow/spec.md` §3.1.
//
// WHY `text` AND NOT `url`
// -----------------------
// Users paste what they received — "לחצו כאן https://…" — not a bare URL.
// Accepting text lets the engine's own extractor handle several URLs, a
// malformed candidate, and the no-URL-at-all case through one tested path,
// instead of this module inventing a second, weaker URL detector.
//
// WHY THE CAP IS 2048 AND NOT 5000
// --------------------------------
// `/v1/analyze` allows 5000 because a suspicious message is long. A link is
// not, and the smallest thing we can receive is the right thing to receive
// (Constitution VI). 2048 comfortably exceeds the longest URL any mainstream
// browser will address, with room for the surrounding sentence.
//
// PRIVACY: a validation failure NEVER carries the offending value. zod issue
// details can echo received input, so they are deliberately discarded and a
// static message is returned instead (NFR-07, Constitution VI).

import { z } from 'zod';
import { ApiError } from '../errors.ts';

/// Upper bound on the consented text for a link check (spec §3.1).
export const MAX_CHECK_URL_TEXT_LENGTH = 2048;

const UUID_V4_RE =
  /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const SEMVER_RE = /^\d+\.\d+\.\d+(\+\d+)?$/;

export const CheckUrlRequestSchema = z
  .object({
    requestId: z.string().regex(UUID_V4_RE),
    text: z
      .string()
      .min(1)
      .max(MAX_CHECK_URL_TEXT_LENGTH)
      .refine((value) => value.trim().length > 0),
    clientVersion: z.string().regex(SEMVER_RE),
  })
  .strict();

export type CheckUrlRequestBody = z.infer<typeof CheckUrlRequestSchema>;

/// Reads and validates the request body, or throws 400 `BAD_REQUEST`.
///
/// Both failure modes (unparseable JSON, schema mismatch) return a static
/// message: nothing derived from the submitted text ever leaves this function.
export async function parseCheckUrlRequest(
  request: Request,
): Promise<CheckUrlRequestBody> {
  let raw: unknown;
  try {
    raw = await request.json();
  } catch {
    throw new ApiError('BAD_REQUEST', 'Request body is not valid JSON.');
  }

  const parsed = CheckUrlRequestSchema.safeParse(raw);
  if (!parsed.success) {
    // Intentionally no issue details — they can contain the submitted value.
    throw new ApiError(
      'BAD_REQUEST',
      'Request body did not match the CheckUrlRequest contract.',
    );
  }
  return parsed.data;
}
