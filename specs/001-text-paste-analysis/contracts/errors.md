# Error Envelope & Codes — 001-text-paste-analysis

Canonical reference for the error payloads the proxy returns and how the client
maps them to Hebrew UI strings. The HTTP status codes and the `code` field are the
contract; the English `message` is informational for developers and MUST NOT appear
verbatim in the user-facing UI.

## Envelope

See `analyze.openapi.yaml#/components/schemas/ErrorEnvelope`. The shape is:

```json
{
  "error": {
    "code": "RATE_LIMITED",
    "message": "Per-install rate limit exceeded.",
    "requestId": "9f4a1e02-3c14-4b9b-8a7a-9d7c0b2d3e1f",
    "retryAfterMs": 420000
  }
}
```

## Codes and client mapping

| HTTP | `code` | When | Client state | Hebrew UI string (localisation key) |
|---|---|---|---|---|
| 400 | `BAD_REQUEST` | Request did not match `AnalyzeRequest` (bad UUID, text out of bounds, forbidden extra field). | `AnalysisAttempt → failed(BadRequest)` | `analysis.error.bad_request` ("הבקשה לא תקינה — נסה לערוך את הטקסט") |
| 401 | `UNAUTHORIZED` | Install token missing or malformed. | Install token re-issued on next launch; show generic "try again" | `analysis.error.unauthorized` ("אירעה תקלה בחיבור לשירות — נסה שוב מאוחר יותר") |
| 429 | `RATE_LIMITED` | Any limiter rejects the request: `InstallRateLimiter` DO (per-install 10/600 s), `IpRateLimiter` DO (per-IP backup), or `CostCeiling` DO (global daily $ cap or in-flight reservation would push it over). Server sets `retryAfterMs` to the wait implied by whichever limiter triggered. | `AnalysisAttempt → failed(RateLimited)`; show Hebrew message with wait time derived from `retryAfterMs`. The server does NOT tell the client which limiter rejected the request — the code is uniform. | `analysis.error.rate_limited` ("הגעת למגבלת השימוש — נסה שוב בעוד {minutes} דקות") |
| 499 | `CANCELLED` | Reserved in the catalogue for symmetry; **not produced by the MVP** because cancellation is signalled by closing the HTTP connection (there is no separate cancel endpoint). An observed 499 would be an infrastructure (e.g. Cloudflare front-door) termination, handled client-side as an abort. | Client discards, no UI entry. | — |
| 502 | `UPSTREAM_TIMEOUT` | Upstream LLM call exceeded the Worker's internal budget. | `AnalysisAttempt → failed(UpstreamTimeout)` | `analysis.error.upstream_timeout` ("הניתוח לא הסתיים בזמן — נסה שוב") |
| 502 | `UPSTREAM_ERROR` | Upstream LLM returned a non-2xx or an inherently failed call. | `AnalysisAttempt → failed(UpstreamError)` | `analysis.error.upstream_error` ("השירות לא הצליח לנתח את ההודעה — נסה שוב") |
| 502 | `SCHEMA_INVALID` | Upstream returned JSON that did not match `risk-report.schema.json`. | `AnalysisAttempt → failed(SchemaInvalid)` **never** a report (NFR-12) | `analysis.error.schema_invalid` ("השירות החזיר תשובה לא תקינה — נסה שוב") |
| 504 | `REQUEST_TIMEOUT` | Whole /v1/analyze exceeded the 30 s budget. | `AnalysisAttempt → failed(Timeout)` | `analysis.error.timeout` ("הניתוח לא הסתיים בזמן — נסה שוב") |
| 503 | `NOT_CONFIGURED` | The deployment is missing a secret the analyse path needs (currently `ANTHROPIC_API_KEY`). Checked **after** validation and **before** the limiters, so the envelope carries the real `requestId` and the request spends no rate-limit quota and books no cost reservation. No model is contacted. | `AnalysisAttempt → failed(NotConfigured)` | `failureNotConfigured` ("שירות הבדיקה אינו מוגדר כראוי, ולכן לא בוצעה בדיקה. ההודעה לא הועברה למודל הניתוח.") |
| 5xx | `INTERNAL` | Worker bug, unexpected exception. | `AnalysisAttempt → failed(Internal)` | `analysis.error.internal` ("אירעה תקלה — נסה שוב מאוחר יותר") |

## Mapping rules

- The client **MUST** switch on the `code` field, never on the English `message`.
- The client **MUST** have an explicit case for every code in the table above, and
  an unrecognised code **MUST** fail closed to `Internal`. This is enforced by
  `test/unit/error_code_mapping_test.dart`, which walks the table code by code —
  added after `UPSTREAM_ERROR` was found to be specified here but missing from the
  client, where it silently fell through to `Internal` and misattributed a failed
  model call to a proxy fault.
- `NOT_CONFIGURED` is an operator-facing condition: retrying cannot help until the
  deployment is fixed. The UI still offers the standard retry/edit actions (FR-010)
  rather than special-casing it, so users meet one consistent failure surface.
- The client **MUST NOT** display `requestId` to the user; it is kept in logs for
  correlation only.
- `RATE_LIMITED` responses include `retryAfterMs`; the client rounds up to whole
  minutes before formatting (`ceil(ms/60000)`), and MUST NOT auto-retry.
- `SCHEMA_INVALID` MUST be treated identically to any other failure at the UI
  layer — do not expose "schema invalid" wording to the user. The failure wording
  is uniform ("the analysis did not complete") so that users do not learn to
  distinguish server errors in a way that could be probed.
- All failure states offer "retry analysis" and "edit input" (FR-010). `unknown`
  (which is a 200 success, not an error) offers "edit input and analyse again"
  only, no retry (FR-007, Clarification #4).

## Error logging obligations

- Client: one line per failed request containing `requestId`, `duration_ms`,
  `code`. Never `text`, never `message`, never `host` from the input.
- Worker: same three fields plus HTTP status. Nothing from the request or
  response body.
