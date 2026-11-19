# Phase 1 Data Model — 001-text-paste-analysis

Scope: the in-memory and in-transit entities this slice touches. **No persistence**
beyond the current app session. All entities are destroyed when the app process ends
or when the user navigates home from a report (except as noted).

Durable storage for `RiskReport` is deliberately deferred to the history slice. That
slice will add a `ScanRecord` persistent projection built from `RiskReport` — the
contract defined here is forward-compatible with it.

---

## 1. Entities

### 1.1 `PastedMessage` (session, transient)

The user's input text plus the edits made at the consent step.

| Field | Type | Constraints | Notes |
|---|---|---|---|
| `text` | `String` | 1 ≤ length ≤ 5000, not whitespace-only (FR-002) | The current editable value. |
| `createdAt` | `DateTime` | monotonic, device-local | First keystroke / paste. |
| `lastEditedAt` | `DateTime` | monotonic, ≥ `createdAt` | Updated on every edit. |

**Lifecycle**: created when the user enters S02 or pastes; destroyed when they leave
the paste→report flow (navigate home) or when the process dies. Never serialised to
disk in this slice.

**Validation**:
- Reject empty / whitespace-only at UI layer and again at the service layer
  immediately before building an `AnalyzeRequest` (defence in depth).
- Reject length > 5000 at the UI level (disable primary action + show counter).

---

### 1.2 `ConsentDecision` (session, transient)

Captures the user's explicit confirmation to upload a specific version of a
`PastedMessage`.

| Field | Type | Constraints | Notes |
|---|---|---|---|
| `snapshotText` | `String` | exact text that will be uploaded | Bound by value, not by reference — later edits do NOT alter a decision already made. |
| `confirmedAt` | `DateTime` | device-local | When the user tapped "confirm upload". |
| `requestId` | `Uuid` v4 | opaque | Generated at confirmation time; keys the whole analysis attempt downstream. |

**Lifecycle**: created at the moment the user confirms; consumed by `AnalysisService`
to build an `AnalyzeRequest`. Not reusable — a new upload requires a new decision
(Principle II).

---

### 1.3 `AnalysisAttempt` (session, transient, state machine)

Tracks the lifecycle of one analysis from consent to terminal state.

| Field | Type | Notes |
|---|---|---|
| `requestId` | `Uuid` | identity |
| `state` | `AnalysisState` | sealed union, see below |
| `startedAt` | `DateTime` | when `pending` was entered |
| `endedAt` | `DateTime?` | set when a terminal state is reached |
| `cancelToken` | `CancelToken` | Dio cancellation handle |

**State machine (`AnalysisState`)**:

```text
       ┌─────────────────────────────────────┐
       │                                     │
       │                                     ▼
   ┌─idle─┐──confirm──▶─┌─pending─┐──200─▶─┌─done(report)─┐
       ▲                      │
       │                      ├──cancel (user)──▶─┌─cancelled─┐
       │                      │
       │                      ├──timeout / net err / schema err──▶─┌─failed(reason)─┐
       │                      │
       └───reset (edit again)─┴──(any state → idle on edit)
```

Rules:

- `idle` is the initial state.
- Transition to `pending` is only possible from `idle` and requires a
  `ConsentDecision`.
- From `pending` only the four terminal transitions above are legal.
- `cancelled` and `failed` MUST NOT produce a `RiskReport`.
- A late response arriving after `cancelled` or `failed` is dropped.
- Terminal states transition back to `idle` on `reset` (user chose "edit input"
  or "edit input and analyse again" or "retry analysis").
- At most one `AnalysisAttempt` is in `pending` at a time (FR-009 single-flight).

---

### 1.4 `RiskReport` (session, transient)

The successful output of one completed analysis.

| Field | Type | Constraints | Notes |
|---|---|---|---|
| `requestId` | `Uuid` | matches the `AnalysisAttempt` | Correlates to logs for debugging. |
| `riskLevel` | `RiskLevel` | enum {low, medium, high, unknown} (FR-006) | Rendered as a Hebrew word + icon. Never colour-only. |
| `reasons` | `List<RiskReason>` | ≥ 1 (FR-006) | Each item is a short Hebrew statement; may include a short redacted evidence snippet (FR-007). |
| `recommendedActions` | `List<String>` | ≥ 1 (FR-006) | Hebrew imperative sentences. |
| `limitations` | `List<String>` | ≥ 0 | Hebrew; populated for `unknown` or when the service detected a scope caveat (e.g. language outside supported scope, see FR-016). |
| `urlFindings` | `List<UrlFinding>` | ≥ 0 (FR-005) | Hostnames + structural flags detected in input; never clickable. |
| `modelVersion` | `String` | opaque | For debugging / regression analysis. |
| `policyVersion` | `String` | opaque | Prompt / schema version used by the proxy. |
| `analyzedAt` | `DateTime` | device-local | When the client decoded the response. Shown on the report. |

**Explicitly absent fields**:
- No `sourceText` / `originalMessage`. The exact pasted text is not stored on the
  report entity (Constitution VI, Clarification #5). It is available only via the
  on-demand "view the text I analysed" affordance that reads from the still-live
  `PastedMessage` in session memory.
- No numeric probability or confidence score. Any such field in a response is
  ignored (and the response is treated as `SCHEMA_INVALID` if the schema is
  extended to carry one).

**Lifecycle**: created when the client successfully decodes and validates a response;
destroyed on navigation away from the report screen or process death. No disk.

### 1.5 `RiskReason` (nested)

| Field | Type | Constraints | Notes |
|---|---|---|---|
| `category` | `String` | enum-like, server-chosen (`urgency`, `credential_request`, `impersonation`, `url_structure`, `payment_request`, `other`) | Drives the icon beside the reason. |
| `text` | `String` | Hebrew, ≤ 240 chars | The statement shown to the user. |
| `evidenceSnippet` | `String?` | ≤ 120 chars, pre-redacted by server | Optional short quote from the input; MUST already be redacted of PII. |

### 1.6 `UrlFinding` (nested)

| Field | Type | Constraints | Notes |
|---|---|---|---|
| `host` | `String` | normalised lowercase hostname, no scheme, no path | Rendered with Unicode bidi isolate wrappers (`⁨` … `⁩`) when inside a Hebrew run. |
| `flags` | `List<String>` | enum-like: `shortened`, `look_alike_domain`, `unusual_tld`, `punycode`, `suspicious_subdomain_structure` | Structural signals only (FR-005). |
| `limits` | `List<String>` | ≥ 0 | Caveats, e.g. "shortened; final destination unknown". |

---

### 1.7 `AnalyzeRequest` (DTO, transport)

Built from a `ConsentDecision` + `PastedMessage.snapshotText`. Sent as JSON body of
`POST /v1/analyze`.

| Field | Type | Constraints | Notes |
|---|---|---|---|
| `requestId` | `Uuid` v4 | required, idempotency key | Server treats re-sends with the same id as the same attempt. |
| `text` | `String` | 1–5000 chars, not whitespace-only | The consented text, verbatim. |
| `localeHint` | `String` | ISO 639-1; default `"he"` | Advisory only; does NOT gate the request (FR-016). |
| `clientVersion` | `String` | semver | For telemetry; the Worker records the major version. |

### 1.8 `AnalyzeResponse` (DTO, transport)

Returned by `POST /v1/analyze` on success. One-to-one with `RiskReport`; see the
JSON Schema in [contracts/risk-report.schema.json](./contracts/risk-report.schema.json).

### 1.9 `ErrorEnvelope` (DTO, transport)

Returned by the proxy for any non-2xx response.

| Field | Type | Notes |
|---|---|---|
| `error.code` | `String` | one of: `BAD_REQUEST`, `UNAUTHORIZED`, `RATE_LIMITED`, `UPSTREAM_TIMEOUT`, `UPSTREAM_ERROR`, `SCHEMA_INVALID`, `CANCELLED`, `INTERNAL` |
| `error.message` | `String` | human-readable, English; the client maps to a Hebrew UI string |
| `error.requestId` | `Uuid` | echoes the request id for log correlation |
| `error.retryAfterMs` | `Int?` | only on `RATE_LIMITED` |

---

## 2. Validation rules (slice-level)

| Rule | Where enforced | Trace |
|---|---|---|
| `text` length 1–5000 and not whitespace-only | UI (counter + disable), service layer | FR-002 |
| Consent required per upload; no re-use across uploads | Service layer (new `ConsentDecision` per send) | FR-003, Constitution II |
| `requestId` is a fresh UUIDv4 per confirmed send | Client at confirmation; server rejects collisions within the idempotency window | FR-009 |
| At most one `pending` attempt | Client state machine; server idempotency | FR-009 |
| Schema check on every response | Client validator + server `zod` | NFR-12, FR-010 |
| Response arriving after `cancelled` / `failed` is dropped silently | Client service layer | FR-009 |
| URL findings rendered non-interactively | UI (never wrapped in `TextSpan.recognizer`, never in `Linkify`) | FR-005, NFR-13 |
| Report never re-displays full pasted text | Report screen: default view omits it; modal reads from live `PastedMessage` | FR-007 (Clarification #5) |
| No log line contains body, text, or full URL | Dio interceptor + Worker logger (both never touch the payload) | NFR-07 |
| Offline block on the "confirm upload" action | UI + connectivity provider; HTTP failure is the ultimate fallback | FR-015 |

---

## 3. Relationships (session-scoped)

```text
PastedMessage 1 ───┬─ 0..1 ConsentDecision ─── 1 AnalysisAttempt ─── 0..1 RiskReport
                   │                                           │
                   └── 1 OfflineIndicator (shell UI)           └── 0..N RiskReason
                                                               └── 0..N UrlFinding
```

- At most one `PastedMessage` is active at a time (single input flow).
- At most one `AnalysisAttempt` is in the `pending` state at a time (FR-009).
- A `RiskReport` is always created from a terminal `done` `AnalysisAttempt`; not
  from `failed` or `cancelled`.

---

## 4. Forward-compatibility note (history slice)

When the history slice lands, it will add a `ScanRecord` entity that projects a
`RiskReport` for durable storage. The projection MUST:

- Drop `requestId` or hash it (no need for correlation on disk).
- Drop any field the response gained between now and then unless explicitly added
  to the storage schema (safe-by-default).
- Preserve `riskLevel`, `summary` (a short derived Hebrew string), `limitations`,
  `recommendedActions`, `modelVersion`, `policyVersion`, `analyzedAt`.
- Keep `evidenceSnippet`s only if they are already redacted by the server, which
  this slice's contract guarantees.
- Never persist the original pasted text (Principle VI).
