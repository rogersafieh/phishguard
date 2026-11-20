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
//     before returning it. We mask long digit runs (card numbers, OTPs, phone
//     numbers), mirroring the client's maskDigits intent.

import { ApiError } from '../errors.ts';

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

/// Masks runs of 4 or more digits so card numbers, OTPs and phone numbers
/// cannot survive inside an evidence snippet.
export function redactSnippet(snippet: string): string {
  return snippet.replace(/\d{4,}/gu, (run) => '•'.repeat(run.length));
}
