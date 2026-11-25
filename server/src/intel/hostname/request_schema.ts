// T530: strict schema for the FR-25 request body (contract IntelCheckRequest).
//
// Exactly three fields. `additionalProperties: false` is enforced by
// `.strict()`, so a client cannot smuggle a `url`, `text` or `message` field
// alongside the hostname (FR-25.3, AC-05-3). The hostname itself is checked by
// validateHostname(); this schema only bounds its type and length.
//
// Not wired to any route before M4 (T570).
//
// PRIVACY: callers must discard zod's issue details, which can echo input.

import { z } from 'zod';

import { MAX_HOSTNAME_FIELD_LENGTH } from './validate.ts';

const UUID_V4_RE =
  /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const SEMVER_RE = /^\d+\.\d+\.\d+(\+\d+)?$/;

export const IntelCheckRequestSchema = z
  .object({
    requestId: z.string().regex(UUID_V4_RE),
    hostname: z.string().min(1).max(MAX_HOSTNAME_FIELD_LENGTH),
    clientVersion: z.string().regex(SEMVER_RE),
  })
  .strict();

export type IntelCheckRequestBody = z.infer<typeof IntelCheckRequestSchema>;

/// Parses an already-decoded JSON body. Returns null on any mismatch, never
/// the offending value.
export function parseIntelCheckRequest(raw: unknown): IntelCheckRequestBody | null {
  const parsed = IntelCheckRequestSchema.safeParse(raw);
  return parsed.success ? parsed.data : null;
}
