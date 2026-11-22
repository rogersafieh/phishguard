// Defensive post-processing of model-authored report fields. Pure, so it is
// directly unit-testable.
//
// Two jobs, both narrow:
//  1. URL findings must leave the server as INERT data — a bare lowercase
//     hostname with no scheme, path, query or whitespace. The client renders
//     them as non-interactive text (FR SC-007); the server's part is to never
//     emit something that looks like a navigable URL in the first place.
//  2. `RiskReason.evidenceSnippet` is a quote from the submitted message, and
//     risk-report.schema.json requires the server to have redacted PII from it
//     before returning it. That masking is now one shared policy applied to
//     EVERY model-authored prose field, and lives in mask.ts (T117); this file
//     keeps `redactSnippet` only as the snippet-shaped entry point to it.

import { ApiError } from '../errors.ts';
import { maskSensitiveValues } from './mask.ts';

// A bare hostname: dot-separated labels, letters/digits/hyphen only.
const BARE_HOST_RE = /^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)*$/;

/// Normalises a model-reported host to lowercase and rejects anything that is
/// not a bare hostname.
///
/// A scheme, slash, port, credentials, query or whitespace means the model
/// ignored the contract; we fail the analysis (SCHEMA_INVALID) rather than
/// hand the client something that could be turned into a link.
export function normaliseHost(host: string): string {
  const lowered = host.trim().toLowerCase();
  if (lowered.length === 0 || !BARE_HOST_RE.test(lowered)) {
    throw new ApiError(
      'SCHEMA_INVALID',
      'Upstream returned a URL finding that is not a bare hostname.',
    );
  }
  return lowered;
}

/// Masks sensitive values in an evidence snippet so card numbers, OTPs and
/// phone numbers cannot survive inside it.
///
/// Delegates to the single shared policy in mask.ts (T117) — the same one the
/// route applies to every other model-authored prose field — so a snippet and
/// a reason sentence can never be sanitised to different standards.
export function redactSnippet(snippet: string): string {
  return maskSensitiveValues(snippet);
}
