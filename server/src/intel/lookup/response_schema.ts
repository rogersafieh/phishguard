// The FR-25 response shape (contract intel-check-url.openapi.yaml), strict.
//
// Every response the lookup produces must parse against this schema; the
// tests assert it. Strictness is the point: a `riskLevel`, a score, or any
// field the contract does not define fails the parse (AC-05-10).

import { z } from 'zod';

const isoDate = z.string().datetime();

const Condition = z.discriminatedUnion('code', [
  z.object({ code: z.literal('stale'), ageSeconds: z.number().int(), thresholdSeconds: z.number().int() }).strict(),
  z
    .object({
      code: z.literal('incomplete'),
      reason: z.enum(['mass_delisting_unconfirmed', 'mass_addition_unconfirmed', 'resource_cap']),
    })
    .strict(),
  z.object({ code: z.literal('pending_review') }).strict(),
]);

const SourceResult = z
  .object({
    sourceId: z.string(),
    displayName: z.string(),
    state: z.enum(['checked', 'degraded', 'unavailable']),
    conditions: z.array(Condition).min(1).optional(),
    unavailableReason: z
      .enum(['not_yet_synchronised', 'disabled', 'licence_review_overdue', 'query_failed', 'timeout'])
      .optional(),
    generation: z.number().int().optional(),
    snapshotFetchedAt: isoDate.optional(),
    sourcePublishedAt: isoDate.nullable().optional(),
  })
  .strict()
  .refine((s) => (s.state === 'degraded') === (s.conditions !== undefined), 'degraded ⇔ conditions')
  .refine((s) => (s.state === 'unavailable') === (s.unavailableReason !== undefined), 'unavailable ⇔ reason');

const Match = z
  .object({
    kind: z.literal('threat_intelligence_match'),
    sourceId: z.string(),
    sourceCategory: z.string().nullable(),
    displayDescription: z.string(),
    matchType: z.enum(['exact_host', 'domain_and_subdomains']),
    listedValue: z.string(),
    sourceListedAt: isoDate.nullable(),
    firstObservedAt: isoDate,
    generation: z.number().int(),
  })
  .strict();

const common = {
  requestId: z.string(),
  policyVersion: z.literal('intel-check-1'),
  checkedAt: isoDate,
  hostname: z.string(),
};

export const IntelCheckResponseSchema = z.union([
  z
    .object({
      ...common,
      outcome: z.literal('checked'),
      registrableDomain: z.string(),
      // Never empty: a check that consulted nothing is a 503 (F1).
      sources: z.array(SourceResult).min(1),
      matches: z.array(Match),
    })
    .strict(),
  z
    .object({
      ...common,
      outcome: z.literal('unsupported'),
      unsupportedReason: z.enum(['ip_literal', 'non_ldh_label', 'no_listed_public_suffix', 'is_public_suffix']),
    })
    .strict(),
]);
