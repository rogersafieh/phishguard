// T043: POST /v1/analyze. The body is already validated (T045) and the cost
// reservation already taken (T041) by the time this runs; this stage owns the
// upstream call, the output validation, and settling the reservation.
//
// Guarantees:
//  - the reservation is settled EXACTLY ONCE on every exit path (success,
//    schema failure, provider error, cancellation), from a `finally` scheduled
//    with `ctx.waitUntil` so it survives the response being sent (research §12);
//  - usage from BOTH attempts (Haiku + any Sonnet retry) is summed, including a
//    partial failure where only the first attempt billed;
//  - `requestId`, `modelVersion`, `policyVersion` and `analyzedAt` are stamped
//    by the server — the model cannot author them;
//  - a refusal, timeout, provider error or invalid output NEVER becomes a
//    confident verdict: it is either `unknown` (refusal, T044) or a failure;
//  - no submitted text appears in any log, exception or error response. Every
//    error message here is a static constant.

import { ApiError } from '../errors.ts';
import {
  LANGUAGE_SCOPE_LIMITATION,
  LANGUAGE_SCOPE_LIMITATION_EN,
  LANGUAGE_SCOPE_LIMITATION_HE,
  LANGUAGE_SCOPE_LIMITATION_KEY,
} from '../content/limitations.ts';
import type { RequestContext } from '../context.ts';
import {
  responseLanguageFor,
  type ResponseLanguage,
} from '../content/response_language.ts';
import type { Env } from '../types.ts';
import { releaseReservation } from '../middleware/limits.ts';
import { evaluateLanguageScope } from '../providers/language_scope.ts';
import { POLICY_VERSION } from '../providers/claude.ts';
import { usageToCents } from '../providers/pricing.ts';
import type {
  AnalyzeOutput,
  AnalyzeProvider,
  UsageRecord,
} from '../providers/types.ts';
import {
  type ModelAssessment,
  ModelAssessmentSchema,
  type RiskReport,
  RiskReportSchema,
} from '../schemas/risk_report.ts';
import { maskSensitiveValues } from './mask.ts';
import { normaliseHost } from './sanitize.ts';

// --- user-facing Hebrew constants --------------------------------------------

// The language-scope sentence is defined in content/limitations.ts (the stable
// import site for the T111 client parity test) and re-exported here so route
// callers keep one import.
export {
  LANGUAGE_SCOPE_LIMITATION_EN,
  LANGUAGE_SCOPE_LIMITATION_HE,
  LANGUAGE_SCOPE_LIMITATION_KEY,
};

// T044: wording for a residual refusal. It must NOT reveal that the upstream
// model refused — telling an attacker what triggers a refusal helps them.
// Feature 010: in the answer's language, like everything the model writes.
const UNEVALUATED: Readonly<
  Record<ResponseLanguage, { reason: string; action: string; limitation: string }>
> = {
  he: {
    reason: 'לא ניתן היה להעריך את ההודעה הזאת.',
    action: 'אמתו את הפנייה בערוץ רשמי ועצמאי לפני כל פעולה.',
    limitation:
      'השירות לא הצליח להעריך את ההודעה הזאת, ולכן אין קביעה לגבי רמת הסיכון.',
  },
  en: {
    reason: 'This message could not be evaluated.',
    action:
      'Verify the approach through an official, independent channel before doing anything.',
    limitation:
      'The service could not evaluate this message, so no risk level is given.',
  },
};

// --- handler -----------------------------------------------------------------

/// Runs the analysis and returns the `RiskReport` response.
export async function handleAnalyze(
  app: RequestContext,
  request: Request,
  env: Env,
  exec: ExecutionContext,
  provider: AnalyzeProvider,
): Promise<Response> {
  const body = app.body;
  if (body === undefined) {
    // Unreachable via the wired chain; validation runs before this stage.
    throw new ApiError('INTERNAL', 'Request body was not validated.');
  }

  const usage: UsageRecord[] = [];
  const { reservation } = app;
  // The user's app language, never the message's (Feature 010).
  const language = responseLanguageFor(body.localeHint);
  let output: AnalyzeOutput;

  try {
    output = await provider.analyzeText({
      requestId: body.requestId,
      text: body.text,
      language,
      signal: request.signal,
      usageSink: (record) => usage.push(record),
    });
  } catch (error) {
    throw mapProviderError(error, request.signal);
  } finally {
    // Exactly one settle per reservation, whatever happened above. `usage`
    // is complete here: the provider pushes each attempt's record before it
    // returns or throws, so partial failures still bill what they consumed.
    if (reservation !== undefined) {
      exec.waitUntil(
        releaseReservation(env, reservation, usageToCents(usage)),
      );
    }
  }

  const report = buildReport(body.requestId, body.text, language, output);
  return new Response(JSON.stringify(report), {
    status: 200,
    headers: { 'content-type': 'application/json' },
  });
}

/// Maps any upstream failure to a contract error code, never leaking the
/// underlying message (it can quote the request or the provider's response).
function mapProviderError(error: unknown, signal: AbortSignal): ApiError {
  if (error instanceof ApiError) {
    return error; // e.g. the T046 input-ceiling BAD_REQUEST.
  }
  if (signal.aborted) {
    // The client closed the connection — the only cancellation channel.
    return new ApiError('CANCELLED', 'Client closed the connection.');
  }
  if (isAbortLike(error)) {
    return new ApiError(
      'UPSTREAM_TIMEOUT',
      'Upstream call exceeded its time budget.',
    );
  }
  return new ApiError('UPSTREAM_ERROR', 'Upstream model call failed.');
}

function isAbortLike(error: unknown): boolean {
  if (!(error instanceof Error)) {
    return false;
  }
  return (
    error.name === 'AbortError' ||
    error.name === 'TimeoutError' ||
    error.name === 'APIUserAbortError'
  );
}

/// Validates the model's assessment, applies the language-scope net, sanitises
/// the model-authored fields, and stamps the server-authoritative ones.
function buildReport(
  requestId: string,
  text: string,
  language: ResponseLanguage,
  output: AnalyzeOutput,
): RiskReport {
  const assessment = output.refused
    ? refusalAssessment(language)
    : parseAssessment(output.report);

  const scoped = applyLanguageScope(assessment, text, language);
  const sanitised = sanitiseAssessment(scoped);

  const final = RiskReportSchema.safeParse({
    ...sanitised,
    requestId,
    modelVersion: output.modelVersion,
    policyVersion: POLICY_VERSION,
    analyzedAt: new Date().toISOString(),
  });
  if (!final.success) {
    throw new ApiError(
      'SCHEMA_INVALID',
      'Analysis result failed final validation.',
    );
  }
  return final.data;
}

/// Strictly validates the model-authored fields. Any missing field, bad enum
/// value, or invented key (a numeric `probability`, a forged `analyzedAt`, …)
/// is a failure — never a report (NFR-12).
function parseAssessment(raw: unknown): ModelAssessment {
  const parsed = ModelAssessmentSchema.safeParse(raw);
  if (!parsed.success) {
    // No issue details: they can quote the submitted text back.
    throw new ApiError(
      'SCHEMA_INVALID',
      'Upstream returned a report that failed validation.',
    );
  }
  return parsed.data;
}

/// T044: a residual refusal becomes an honest `unknown`, not an error and
/// never a confident verdict.
function refusalAssessment(language: ResponseLanguage): ModelAssessment {
  const wording = UNEVALUATED[language];
  return {
    riskLevel: 'unknown',
    reasons: [{ category: 'other', text: wording.reason }],
    recommendedActions: [wording.action],
    limitations: [wording.limitation],
    urlFindings: [],
  };
}

/// T102: surface the FR-016 language limitation and force `unknown`.
///
/// Two independent triggers: the model already reported the caveat, or the
/// server-side Unicode script net fired. The limitation is appended only once
/// and the array is kept within its 6-entry bound.
function applyLanguageScope(
  assessment: ModelAssessment,
  text: string,
  language: ResponseLanguage,
): ModelAssessment {
  const existing = assessment.limitations ?? [];
  const modelReported =
    existing.includes(LANGUAGE_SCOPE_LIMITATION_HE) ||
    existing.includes(LANGUAGE_SCOPE_LIMITATION_EN);
  const net = evaluateLanguageScope(text);

  if (!modelReported && !net.shouldOverrideToUnknown) {
    return assessment;
  }

  const limitations = modelReported
    ? existing
    : [...existing.slice(0, 5), LANGUAGE_SCOPE_LIMITATION[language]];

  return { ...assessment, riskLevel: 'unknown', limitations };
}

/// Applies the T117 masking policy to every human-readable field the MODEL
/// authored, and forces URL findings to inert bare hostnames.
///
/// This runs before the report is validated and serialised, so nothing the
/// model wrote reaches the client unmasked. Every model-authored prose field
/// is covered — `reasons[].text` and `evidenceSnippet`, `recommendedActions`,
/// `limitations`, and a finding's `limits` — because a model that quotes a
/// one-time code into its reason sentence leaks it just as surely as one that
/// puts it in an evidence quote.
///
/// `host` is deliberately NOT masked: digits are legitimate in a domain, and
/// mangling one would destroy the look-alike signal the finding exists to
/// report. It is instead constrained to a bare lowercase hostname by
/// [normaliseHost], which is what keeps it inert.
///
/// Masking is length-preserving, so every schema bound still holds (see
/// mask.ts).
function sanitiseAssessment(assessment: ModelAssessment): ModelAssessment {
  const reasons = assessment.reasons.map((reason) => ({
    ...reason,
    text: maskSensitiveValues(reason.text),
    ...(reason.evidenceSnippet === undefined
      ? {}
      : { evidenceSnippet: maskSensitiveValues(reason.evidenceSnippet) }),
  }));

  const recommendedActions =
      assessment.recommendedActions.map(maskSensitiveValues);
  const limitations = assessment.limitations?.map(maskSensitiveValues);

  const urlFindings = assessment.urlFindings?.map((finding) => ({
    ...finding,
    host: normaliseHost(finding.host),
    ...(finding.limits === undefined
      ? {}
      : { limits: finding.limits.map(maskSensitiveValues) }),
  }));

  return {
    ...assessment,
    reasons,
    recommendedActions,
    ...(limitations === undefined ? {} : { limitations }),
    ...(urlFindings === undefined ? {} : { urlFindings }),
  };
}
