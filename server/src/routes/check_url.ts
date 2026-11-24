// T411: POST /v1/check-url (FR-24) — the AI-free structural link check.
//
// WHAT MAKES THIS ROUTE DIFFERENT FROM /v1/analyze
// ------------------------------------------------
//  - **No AI provider.** No key is read, no provider is constructed, no model
//    is called. A deployment with every AI secret empty serves this normally.
//  - **No AI cost budget.** Nothing is reserved and nothing is settled against
//    the provider ceiling, because no provider call is made. The cost-ceiling
//    Durable Object is never consulted. The request's own infrastructure cost
//    (Workers CPU, request quota, DO operations) is real and is bounded by the
//    rate-limit windows instead.
//  - **No risk level.** See below; this is the route's defining property.
//  - **No network of any kind.** The engine is pure: no fetch, no DNS, no
//    redirect expansion, no certificate retrieval, and no submission to any
//    third-party scanning service. The URL arrives here and stops.
//
// WHY THERE IS NO riskLevel
// -------------------------
// PRD §11 defines `low` as "no significant signs were detected in the input".
// A structural check reads neither the message nor any reputation source, so
// it has not established that — reporting `low` would be a reassurance the
// check did not earn, which is the specific harm Constitution IV exists to
// prevent. Reporting `unknown` for everything would be true but useless while
// still looking like a verdict. So this route returns the PRD §11 "רכיב פירוק
// כתובות" output — host, structural features, limitations — and no level.
// `test/check_url.test.ts` asserts the serialised body contains no risk
// vocabulary at all.
//
// WHY THE ENGINE'S `basis` IS DROPPED
// -----------------------------------
// `basis` is developer-facing English prose that may name the host. The client
// is Hebrew-first and localises each finding from its `code`, so shipping
// `basis` would either put English in a Hebrew UI or tempt a client into
// rendering it. Dropping it also closes one more path by which a host name
// could reach the client — and the host already has its own field.
//
// `unparsedSample` is dropped for the same reason: it is a diagnostic, the
// client has no use for it, and the smallest surface is the right one.

import { analyseUrlsInText } from '../url/index.ts';
import type {
  EvidenceCode,
  EvidenceKind,
  EvidenceSource,
  UrlEvidence,
} from '../url/index.ts';
import type { RequestContext } from '../context.ts';
import { ApiError } from '../errors.ts';

/// Version of this route's output policy — what is included, excluded and how
/// it is framed. Bumped when the wire shape or the framing changes, so a
/// stored or logged result stays traceable to the rules that produced it.
///
/// Distinct from `engineVersion` (which rules fired) and from each finding's
/// `sourceVersion` (which data file it came from).
export const URL_CHECK_POLICY_VERSION = 'url-check-1';

/// One finding, stripped to what a client can act on.
export interface CheckUrlFinding {
  readonly kind: EvidenceKind;
  readonly code: EvidenceCode;
  readonly source: EvidenceSource;
  readonly sourceVersion: string;
}

/// What the engine concluded about one URL in the submitted text.
export interface CheckUrlUrlResult {
  readonly index: number;
  readonly host: string | null;
  readonly registrableDomain: string | null;
  readonly publicSuffix: string | null;
  readonly scheme: string | null;
  readonly hadExplicitScheme: boolean;
  readonly findings: readonly CheckUrlFinding[];
}

/// The response body. Note the absence of `riskLevel`, `summary` and `score`.
export interface CheckUrlResponse {
  readonly requestId: string;
  readonly urls: readonly CheckUrlUrlResult[];
  /// Findings about the text as a whole rather than any single URL.
  readonly messageFindings: readonly CheckUrlFinding[];
  readonly engineVersion: string;
  readonly policyVersion: string;
  /// Server clock, ISO 8601. Stamped here so the client cannot author it.
  readonly checkedAt: string;
}

/// Projects engine evidence onto the wire shape, dropping `basis`.
function toFinding(item: UrlEvidence): CheckUrlFinding {
  return {
    kind: item.kind,
    code: item.code,
    source: item.source,
    sourceVersion: item.sourceVersion,
  };
}

/// Handles POST /v1/check-url.
///
/// The body is already validated (T406) and the link-check buckets already
/// charged (T410) by the time this runs. This stage owns only the engine call
/// and the projection — it contains no URL parsing, no Public Suffix logic, no
/// brand logic and no evidence construction, because the engine owns all four
/// and is tested on its own.
export function handleCheckUrl(
  app: RequestContext,
  now: () => Date = () => new Date(),
): Response {
  const body = app.checkUrlBody;
  if (body === undefined) {
    // Unreachable through the router: validation runs first and throws 400 on
    // any failure. Guarded rather than asserted so a future re-ordering of the
    // chain fails loudly here instead of serving a half-built response.
    throw new ApiError('INTERNAL', 'Unexpected server error.');
  }

  // The one call this route makes. Pure, synchronous, no I/O.
  const analysis = analyseUrlsInText(body.text);

  const response: CheckUrlResponse = {
    requestId: app.requestId,
    // An empty array when the text held no usable URL. That is a complete
    // answer, not an error and not a failure: the input was valid and there
    // was nothing to check. Saying so in words is the client's job, because
    // the client owns the Hebrew copy.
    urls: analysis.urls.map((url) => ({
      index: url.index,
      host: url.host,
      registrableDomain: url.registrableDomain,
      publicSuffix: url.publicSuffix,
      scheme: url.scheme,
      hadExplicitScheme: url.hadExplicitScheme,
      findings: url.evidence.map(toFinding),
    })),
    messageFindings: analysis.messageEvidence.map(toFinding),
    engineVersion: analysis.engineVersion,
    policyVersion: URL_CHECK_POLICY_VERSION,
    checkedAt: now().toISOString(),
  };

  return new Response(JSON.stringify(response), {
    status: 200,
    headers: { 'content-type': 'application/json' },
  });
}
