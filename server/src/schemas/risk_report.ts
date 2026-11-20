// T036: zod schema mirroring contracts/risk-report.schema.json. The proxy
// validates the model's structured output with this before returning it, and
// any payload that fails is a failure, never a report (NFR-12). A JSON-Schema
// parity test over shared fixtures is added later in T083.
//
// Format constraints (uuid, date-time) are expressed as regexes rather than
// zod's version-specific format helpers so the mirror stays robust across zod
// releases. `.strict()` mirrors `additionalProperties: false`.

import { z } from 'zod';

const UUID_RE =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
// RFC 3339 / ISO 8601 date-time (seconds + optional fraction, Z or ±hh:mm).
const DATE_TIME_RE =
  /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?(Z|[+-]\d{2}:\d{2})$/;

export const RiskReasonSchema = z
  .object({
    category: z.enum([
      'urgency',
      'credential_request',
      'impersonation',
      'url_structure',
      'payment_request',
      'other',
    ]),
    text: z.string().min(1).max(240),
    evidenceSnippet: z.string().max(120).optional(),
  })
  .strict();

export const UrlFindingSchema = z
  .object({
    host: z.string().min(1).max(253),
    flags: z.array(
      z.enum([
        'shortened',
        'look_alike_domain',
        'unusual_tld',
        'punycode',
        'suspicious_subdomain_structure',
      ]),
    ),
    limits: z.array(z.string().min(1).max(240)).max(4).optional(),
  })
  .strict();

export const RiskReportSchema = z
  .object({
    requestId: z.string().regex(UUID_RE),
    riskLevel: z.enum(['low', 'medium', 'high', 'unknown']),
    reasons: z.array(RiskReasonSchema).min(1).max(6),
    recommendedActions: z.array(z.string().min(1).max(240)).min(1).max(6),
    limitations: z.array(z.string().min(1).max(240)).max(6).optional(),
    urlFindings: z.array(UrlFindingSchema).max(20).optional(),
    modelVersion: z.string().min(1).max(128),
    policyVersion: z.string().min(1).max(32),
    analyzedAt: z.string().regex(DATE_TIME_RE),
  })
  .strict();

export type RiskReport = z.infer<typeof RiskReportSchema>;

/// The fields the MODEL is allowed to author. `requestId`, `modelVersion`,
/// `policyVersion` and `analyzedAt` are server-authoritative and are stamped by
/// the route — the model cannot set or influence them.
///
/// `.strict()` means an invented key (a numeric `probability`/`confidence`,
/// a forged `analyzedAt`, anything else) fails validation outright rather than
/// being silently dropped: output we do not fully understand becomes a failure,
/// never a report (NFR-12, Constitution IV).
export const ModelAssessmentSchema = z
  .object({
    riskLevel: z.enum(['low', 'medium', 'high', 'unknown']),
    reasons: z.array(RiskReasonSchema).min(1).max(6),
    recommendedActions: z.array(z.string().min(1).max(240)).min(1).max(6),
    limitations: z.array(z.string().min(1).max(240)).max(6).optional(),
    urlFindings: z.array(UrlFindingSchema).max(20).optional(),
  })
  .strict();

export type ModelAssessment = z.infer<typeof ModelAssessmentSchema>;
