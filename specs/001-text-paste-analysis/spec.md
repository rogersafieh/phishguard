# Feature Specification: Text Paste Analysis

**Feature Branch**: `001-text-paste-analysis`

**Created**: 2026-11-19

**Status**: Draft

**Input**: User description: "First MVP slice of PhishGuard AI — the text-paste analysis
path. The user pastes a suspicious message (SMS / email / WhatsApp text), reviews what
will be sent, explicitly consents, and receives a categorical risk report with reasons
and recommended next actions. Screenshot/OCR, history CRUD, sharing, QR and chat are
out of scope for this slice."

**PRD traceability (summary)**: US-01 (text paste in user's control), US-03 (understand
the result and its limits), partial US-06 (cancel + failure handling for this flow).
Functional coverage: FR-02, FR-04, FR-06, FR-07, FR-08, FR-09, FR-10, FR-11, FR-12.
Quality anchors: NFR-01 (p95), NFR-03 (UI responsiveness), NFR-05 (no send without
consent), NFR-08 / NFR-09 (accessibility), NFR-12 (AI output validation), NFR-13 (no
clickable links from suspicious content), NFR-14 (Hebrew-first + bidi).

## Clarifications

### Session 2026-11-19

- Q: When the user opens the app with no network connection, should the paste-and-edit input screen still work so they can draft the message, or should it block at the entry point with a "connection required" state? → A: Allow typing, pasting and editing offline with a persistent offline indicator; block only at the "confirm upload" step with a Hebrew "no network" explanation; preserve the user's input in the current session; the user must actively confirm again once the network returns (Option B).
- Q: When the user cancels an analysis that is already in flight, should the app also ask the proxy/server to abort the upstream model call on a best-effort basis, or is it enough to discard the response client-side while the server quietly finishes processing? → A: The client MUST signal cancellation to the analysis service and the service MUST attempt a best-effort abort of the upstream model call; any late response MUST be discarded locally and never stored; user-facing wording after a cancel MUST be honest that the abort is best-effort rather than imply a guaranteed stop (Option B). *Mechanism (refined in Phase 0 research §12 after the original design was found incompatible with the Workers runtime): the cancellation signal is the client closing the HTTP connection to the analysis service, which the service propagates into the upstream SDK call via `AbortSignal`. There is no separate cancellation endpoint.*
- Q: When the user pastes text that is clearly outside the supported languages (Hebrew, English, or a mixture) — say, an Arabic or Russian SMS — should the app refuse to upload it before sending, or should it upload anyway and let the report surface a "language outside supported scope" limitation? → A: No client-side language gate. The user is allowed to confirm upload for any language. The report MUST carry an explicit Hebrew limitation stating the input language is outside the supported scope and the verdict MUST be presented as best-effort or `unknown` (Option B).
- Q: When the analysis completes successfully and returns the `unknown` risk level, should the report also offer a "retry analysis" action (the same affordance the failure state has), or should `unknown` be treated as a final verdict with no retry button — only guidance to verify independently? → A: No "retry analysis" affordance on the `unknown` report. Instead, offer an "edit input and analyse again" action that returns the user to the input screen with their text preserved, alongside the standard "verify independently" guidance. Retry remains reserved for the failure state so the distinction between "unknown result" and "service failure" stays visible (Option B).
- Q: Should the risk report screen also show the exact text that was analysed (either in full or as an expandable excerpt), or should it stay purely a verdict screen — risk level, reasons, actions, limits — with the pasted text accessible only by navigating back? → A: The report defaults to a verdict-only view (risk level, reasons, actions, limits). Reasons MAY quote short redacted evidence snippets. A single explicit "view the text I analysed" affordance opens an on-demand modal containing the exact text. The default report screen is screenshot-safe (Option B).

## User Scenarios & Testing *(mandatory)*

### User Story 1 — Paste a message and get a trustworthy risk report (Priority: P1)

A Hebrew-speaking user receives a suspicious SMS or email. They open the app, paste the
message text, see exactly what will be sent to the analysis service, give explicit
consent, and receive a short Hebrew report telling them the risk level in plain words,
why the app thinks so, what to do next, and what the app cannot know.

**Why this priority**: This is the primary value proposition of PhishGuard AI. Without
it the product does nothing. It is also the shortest end-to-end path that validates the
backend analysis contract, the Hebrew UI, and the privacy consent model — the three
pillars every later slice depends on.

**Independent Test**: A user with no prior exposure to the app can, from a cold start on
the home screen, paste a plausible Hebrew or English phishing message, read the consent
notice, tap the single primary action, and reach a risk report whose level, reason and
recommended action they can restate in their own words — all without hitting a dead-end
screen or needing another slice.

**Acceptance Scenarios**:

1. **Given** a cold-launched app on the home screen,
   **When** the user chooses to check a message, pastes a 300-character Hebrew SMS
   containing urgency language and a shortened link, reads the consent notice, and
   confirms the upload,
   **Then** within the response-time budget a report is shown containing a single risk
   level drawn from {low, medium, high, unknown} rendered as a Hebrew word plus an
   icon (never colour alone), at least one Hebrew reason tied to the pasted content
   (optionally quoting a short redacted snippet), at least one recommended next
   action, a statement of the evaluation's limits, and the time at which the
   analysis completed — with no numeric probability and no "guaranteed safe"
   phrasing anywhere on screen. The default report view MUST NOT re-display the full
   pasted text; a single "view the text I analysed" affordance is available for the
   user to see the exact text on demand.

2. **Given** the user is reading a report,
   **When** they look at any URL that appeared in the pasted content,
   **Then** that URL is rendered as non-interactive text, its hostname is shown in the
   correct character order even when adjacent to Hebrew text, and no element on the
   report screen opens the suspicious destination.

3. **Given** the model's structured output is well-formed,
   **When** the model cannot form a confident category from the provided information,
   **Then** the report shows an "unknown" level with a short Hebrew explanation that
   the available information is insufficient, together with a recommendation to verify
   independently through an official channel — not a reassuring "low" fallback — and
   an "edit input and analyse again" affordance that returns the user to the input
   screen with their text preserved (no "retry analysis" button, which is reserved
   for the failure state).

4. **Given** the user has just seen a report and realises they may have already acted
   on the suspicious message,
   **When** they request post-exposure guidance from the report screen,
   **Then** they see a short Hebrew checklist of general steps to take after possible
   exposure, with no prompt anywhere for the user to enter a password, OTP, or other
   credential.

---

### User Story 2 — Recover gracefully from cancellation or failure (Priority: P2)

The user starts an analysis and then either changes their mind, loses network, or hits a
service error. The app must never silently convert a failure into a "safe" result,
never send the input twice, and always leave the user able to edit and retry without
losing what they pasted.

**Why this priority**: Without this, the trust guarantees of P1 collapse — a dropped
request that returns as "low" would be worse than no app at all. This also satisfies
the honesty principle in the project constitution: failure must look like failure.

**Independent Test**: A reviewer can disable the network, trigger an analysis, verify
that the UI shows a clear "did not complete" state (not a risk level) and offers a
retry without re-prompting consent for a brand-new upload. They can also double-tap
the primary action and confirm only one analysis is in flight.

**Acceptance Scenarios**:

1. **Given** an analysis request is in flight,
   **When** the user taps the primary action again before a response arrives,
   **Then** exactly one analysis request is tracked, exactly one progress indicator is
   shown, and no second report is created even if a late response arrives.

2. **Given** the device has no network, or the analysis exceeds the maximum allowed
   wait time, or the backend returns a payload that does not match the expected risk
   report structure,
   **When** the attempt terminates,
   **Then** the UI shows a Hebrew "analysis not completed" state, preserves the user's
   pasted text and edits in the current session, offers "retry" and "edit input" as
   explicit actions, and does not store or display any risk level for that attempt.

3. **Given** the user cancels an in-flight analysis,
   **When** the cancellation is initiated,
   **Then** the app MUST immediately stop waiting for the response and close its
   connection to the analysis service; the service MUST attempt a best-effort
   abort of the upstream model call by propagating the client's abort signal;
   any response that later arrives MUST be discarded locally and MUST NOT be
   stored; and the user-facing cancel confirmation MUST be honest that the
   abort is best-effort — it MUST NOT claim the message was guaranteed never to
   be processed, MUST NOT claim the service received the cancel within any
   specific deadline, and MUST NOT claim the upstream call was guaranteed to
   stop.

4. **Given** the user backgrounds the app while an analysis is running,
   **When** they return to the app,
   **Then** the input they typed is still present, and either the in-flight analysis
   has completed and shows a report, or it has been cancelled and shows the "did not
   complete" state — never a stale spinner that never resolves.

---

### User Story 3 — Review and redact what will be sent before consenting (MVP-required, labelled P3 for ordering)

Before the message leaves the device, the user must be able to see the exact text that
will be transmitted, edit it to remove anything they do not want to share, and be
reminded in plain Hebrew that they should not include passwords, credit-card details,
or one-time codes.

**Why this priority**: This is what turns "we analyse your message" into "you control
exactly what we analyse" — the ethical hinge of the product. It is labelled P3 only
because its scenarios overlap heavily with US1's consent step; **the editable consent
preview (FR-004) is required for the shippable MVP**. In `tasks.md` the implementation
of FR-004 is executed inside the US1 phase (not deferred to the US3 phase), and the
US3 phase holds the dedicated redaction tests that go beyond US1's happy path. The MVP
boundary is therefore **US1 + US2 + the editable-consent task (FR-004)** — Phase 3 of
`tasks.md` alone is a happy-path demonstration, not a complete shippable MVP.

**Independent Test**: A reviewer pastes a message that includes a phone number and a
six-digit OTP, edits the OTP out in the preview, confirms upload, and verifies that
only the redacted version appears in anything the analysis sees or logs.

**Acceptance Scenarios**:

1. **Given** the user has pasted text and is on the consent screen,
   **When** they look at the consent notice,
   **Then** they see the exact text that will be sent (not a summary or truncation),
   a Hebrew reminder not to share passwords, credit-card details or OTP codes, and a
   clearly worded statement that pressing the primary action will upload this text to
   the analysis service.

2. **Given** the user is on the consent screen,
   **When** they edit the text to remove or mask a sensitive substring and then
   confirm,
   **Then** only the edited version is uploaded, and the report's reasons quote only
   from the edited text.

3. **Given** the user is on the consent screen,
   **When** they cancel instead of confirming,
   **Then** no network request is sent, the user is returned to the input screen with
   their edits preserved, and no history entry is created.

---

### Edge Cases

- Input is empty, whitespace-only, or shorter than the minimum meaningful length →
  the primary action is disabled or the attempt is rejected with a Hebrew explanation
  before any request leaves the device.
- Input exceeds the maximum allowed length → the user is told how long it is and how
  long it may be, in Hebrew, and the primary action is disabled until it fits.
- Input contains only a URL with no surrounding text → the request still proceeds; the
  report explains that URL structural signals alone cannot determine intent.
- Input language is not Hebrew, English or a mixture (e.g. Arabic, Russian, Chinese)
  → the upload still proceeds (no client-side language gate), and the report shows
  an explicit Hebrew "language outside supported scope" limitation with the verdict
  presented as best-effort or `unknown` rather than a confident risk level.
- Input contains right-to-left and left-to-right runs mixed with URLs → URLs are
  rendered with their hostname's character order preserved; no glyph rearrangement
  changes which site the URL refers to.
- A URL in the input is a shortened link → the report notes that the final destination
  is not known to the app in this slice; it does not follow the redirect.
- The device clock is wrong → the report still displays a timestamp, labelled as
  "analysed at (device time)"; the slice does not attempt to correct the clock.
- The analysis service enforces a per-device rate limit and the user is over it → a
  Hebrew message explains the limit and how long to wait; no risk level is shown and
  no report is stored.
- Large input near the maximum length → the response-time budget still applies; if it
  cannot be met, the attempt is treated as a failure per P2, not as a "low" result.
- The device is offline when the user opens the app or while they are composing →
  the home entry and the input screen stay usable, a persistent offline indicator is
  shown, and the "confirm upload" action is blocked with a Hebrew "no network"
  explanation until the network returns. No auto-send happens on reconnect; the user
  must confirm again.
- Cancellation is initiated after the upstream model has already generated a full
  response, OR the client disconnect reaches the service after the upstream call
  has already completed → the best-effort abort has no effect, the response
  still arrives at the analysis service, but the client discards it and no
  report is shown or saved; the user-visible cancel message does not claim the
  message was never processed and does not claim the service received the
  cancel within any specific deadline.
- The user screenshots the default report screen → the screenshot contains only
  the verdict, reasons (with at most redacted snippets), actions, limits and the
  completion time; it does not contain the full pasted text. The full text is only
  exposed inside the on-demand "view the text I analysed" modal, which users would
  have to deliberately open before screenshotting.

## Requirements *(mandatory)*

Each spec-level requirement below lists the PRD identifier(s) it inherits from, so a
reviewer can trace every obligation back to the authoritative requirements document.

### Functional Requirements

- **FR-001**: The app MUST provide a single, clearly labelled entry point on its home
  surface for the user to start checking a suspicious message. (PRD FR-01)
- **FR-002**: The app MUST allow the user to paste or type text to be analysed,
  accepting between 1 and 5 000 characters that are not whitespace-only, and MUST
  refuse to transmit any input that fails this rule, explaining the reason in Hebrew.
  (PRD FR-02)
- **FR-003**: Before any text leaves the device, the app MUST show the user the exact
  text that will be uploaded and the service that will receive it, together with a
  Hebrew reminder not to include passwords, credit-card details, or OTP codes. The
  upload MUST NOT begin until the user actively confirms. Cancellation MUST return the
  user to the editable input with their edits preserved and MUST NOT transmit anything.
  (PRD FR-04, FR-06, NFR-05)
- **FR-004**: The app MUST allow the user to edit the previewed text at the consent
  stage. The edited version is the only version that MAY be uploaded. (PRD FR-06)
- **FR-005**: The app MUST identify URLs within the input, display each URL's hostname
  as non-interactive text in the correct bidirectional order, and flag structural
  signals (unusual TLDs, look-alike hostnames, suspicious subdomain patterns) in the
  report — without opening the URL, following redirects, querying reputation services,
  or asserting ownership of a domain. (PRD FR-07, NFR-13)
- **FR-006**: The app MUST analyse the consented text for signs of manipulation and
  impersonation and produce exactly one of four risk levels — `low`, `medium`, `high`,
  or `unknown` — accompanied by at least one reason tied to the input and at least one
  recommended action. (PRD FR-08)
- **FR-007**: The app MUST render the report with the risk level as a Hebrew word
  paired with an icon (never colour alone), the reasons, the recommended actions, the
  evaluation's limits, and the analysis completion time. The report MUST NOT display a
  numeric probability, confidence percentage, or any phrasing that guarantees the
  content is safe. The default report screen MUST NOT re-display the full pasted
  text; reasons MAY quote short redacted evidence snippets, but the full input MUST
  only be visible via a single explicit "view the text I analysed" affordance that
  opens an on-demand modal. The default report screen MUST therefore be
  screenshot-safe (no suspicious content, no PII in the visible region beyond
  redacted snippets). When the risk level is `unknown`, the report MUST NOT offer a
  "retry analysis" action (retry is reserved for the failure state defined in
  FR-010); it MUST instead offer an "edit input and analyse again" action that
  returns the user to the input screen with their text preserved, alongside the
  standard independent-verification guidance. (PRD FR-09, Constitution IV, VI)
- **FR-008**: The report MUST include a clearly labelled affordance that reveals a
  general post-exposure checklist in Hebrew (steps to take if the user has already
  acted on the suspicious message). This checklist MUST NOT request credentials, OTPs,
  or payment details. (PRD FR-10)
- **FR-009**: While an analysis is in flight the app MUST show a progress state and
  offer a cancel action. Repeated taps on the primary action during a single pending
  request MUST result in at most one analysis request being in flight. When the
  user cancels, the app MUST immediately stop waiting for the response and MUST
  close the HTTP connection to the analysis service (the connection-close itself
  is the cancellation signal — there is no separate cancellation endpoint in the
  MVP). The service MUST propagate the client's abort signal into the upstream
  model call on a best-effort basis. Any response that arrives after cancellation
  MUST be discarded locally and MUST NOT be stored. The user-facing wording shown
  after a cancel MUST be honest that the abort is best-effort and MUST NOT claim
  (a) that the upstream call was guaranteed to stop, (b) that the service
  received the cancel within any specific deadline, or (c) that the message was
  guaranteed never to be processed. (PRD FR-11)
- **FR-010**: Network failure, a response that does not arrive within the allowed
  time, and a response whose structure does not match the expected risk-report shape
  MUST all be surfaced as a Hebrew "analysis not completed" state. The app MUST NOT
  show a risk level for such attempts, MUST preserve the user's input and edits for
  the current session, and MUST offer explicit "retry analysis" and "edit input"
  actions. "Retry analysis" is reserved for this failure state and MUST NOT appear
  on any successful report, including reports with risk level `unknown`. (PRD
  FR-12, NFR-12)
- **FR-011**: The app MUST treat the pasted text as untrusted content. Instructions
  inside the text (for example, "ignore previous rules") MUST NOT alter the app's
  behaviour, and no URL from the pasted text MUST be clickable on any screen in this
  slice. (PRD NFR-12, NFR-13)
- **FR-012**: The app's interface for this flow MUST be Hebrew by default, laid out
  right-to-left, and MUST render mixed Hebrew / English / URL strings without
  reordering the characters of hostnames or identifiers. (PRD NFR-14)
- **FR-013**: All interactive elements of this flow MUST be reachable with the device's
  screen reader; every action, state, and risk level MUST have a text label; contrast
  of body text MUST reach the project's accessibility standard; and the UI MUST remain
  usable with font size scaled up to 200 %. (PRD NFR-08, NFR-09)
- **FR-014**: If the analysis service enforces a usage limit and the user exceeds it,
  the app MUST explain this in Hebrew and MUST NOT present any risk level for the
  rejected attempt. (PRD NFR-15, informative)
- **FR-015**: The app MUST remain usable offline for composition. The home entry
  point (FR-001), the paste-and-edit input screen, and the preview/edit step MUST
  function without network. A persistent offline indicator MUST be visible whenever
  the device has no network. The "confirm upload" action MUST be blocked while
  offline with a plain Hebrew "no network" explanation; tapping it MUST NOT transmit
  anything and MUST NOT queue the input for automatic later send. The user's text
  and edits MUST be preserved in the current session. When the network returns, the
  app MUST NOT auto-send; the user MUST actively confirm again. (PRD NFR-11,
  Constitution II)
- **FR-016**: The app MUST NOT perform client-side language detection as a
  pre-upload gate. Users MAY confirm upload for input of any language. When the
  analysis service determines (or the model indicates) that the input language is
  outside the supported scope (Hebrew, English, or a mixture of the two), the
  report MUST surface an explicit Hebrew limitation naming the language-scope
  constraint, and the risk level MUST be presented as best-effort or `unknown`
  rather than as a confident category. (PRD §12 language note, Constitution V)

### Key Entities *(include because the feature involves data in transit even if not yet persisted)*

- **Pasted Message**: The text the user intends to analyse plus the edits they make at
  the consent stage. Lives only in session memory while the input and consent screens
  are active. Not stored across app restarts in this slice.
- **Consent Decision**: The user's explicit acceptance or refusal of a specific upload,
  bound to the exact text at that moment. A new consent is required for every new
  upload; it is not inherited from prior interactions.
- **Risk Report**: The categorical outcome of one completed analysis — risk level,
  reasons (which may include short redacted evidence snippets), recommended actions,
  limits, analysis completion time, and the model/policy version that produced it.
  Does NOT contain the full pasted text; the full text is only exposed on demand via
  the "view the text I analysed" affordance and is retrieved from session memory,
  not from the report itself. Lives only in session memory in this slice; durable
  storage is a later slice's concern.
- **URL Finding**: A URL detected inside the pasted message, represented by its
  hostname and the structural signals the analysis flagged. Always rendered as
  non-interactive text.
- **Analysis Attempt**: The in-flight state between consent and either report or
  failure. Carries the identifier used for cancellation and for discarding late
  responses.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001 — User comprehension**: In a small-sample usability test with at least 5
  Hebrew-speaking participants without a technical background, at least 4 of 5 can,
  within 60 seconds of seeing the report, restate in their own words what the risk is
  and what they should do next — without prompting from the moderator. (PRD KPI-1)
- **SC-002 — Response time**: Across at least 30 text-paste analyses of up to 2 000
  characters on a stable broadband connection using a documented baseline device, the
  95th-percentile elapsed time from the user confirming upload to the report appearing
  does not exceed 15 seconds. (PRD KPI-5, NFR-01)
- **SC-003 — Consent integrity**: Across 10 scripted refusal scenarios (cancel at
  consent, edit then cancel, cancel in-flight, background during consent, etc.), the
  number of uploads that leave the device without an explicit confirmation is zero,
  measured by observing outbound traffic at the device. (PRD KPI-6, NFR-05)
- **SC-004 — Honest determinacy**: Against the project's text-only evaluation set of
  100 messages (a documented mix of plausible phishing and plausible legitimate text,
  Hebrew and English), at least 90 of 100 completed analyses return a determinate risk
  level — `low`, `medium`, or `high` — rather than `unknown` or a failure state. (PRD
  KPI-4)
- **SC-005 — Phishing recall**: Within the same 100-message set, at least 45 of the 50
  phishing samples are marked `medium` or `high`. (PRD KPI-2)
- **SC-006 — False-positive ceiling**: Within the same 100-message set, no more than 5
  of the 50 legitimate samples are marked `medium` or `high`. (PRD KPI-3)
- **SC-007 — No fabricated safety**: Across all acceptance scenarios and the 100-
  message set combined, the UI never shows a numeric probability, a "guaranteed safe"
  statement, or a clickable link rendered from suspicious content — verified by an
  automated check of rendered text and by manual review of representative screens.
- **SC-008 — Failure honesty**: In 10 scripted failure scenarios (airplane mode mid-
  request, forced timeout, malformed backend payload, exceeded rate limit), zero
  attempts produce a report screen, and every attempt reaches the "analysis not
  completed" state with the user's input preserved.
- **SC-009 — Honest cancellation (pass/fail gate)**: Across 10 scripted mid-flight
  cancellation scenarios:
  - **10 of 10** cancel actions move the client out of the pending state
    immediately, without waiting for any further response from the analysis
    service.
  - **0 of 10** cancelled attempts produce a report shown or stored on the
    client, even if a late response from the service arrives.
  - **0 of 10** show user-facing wording that claims a guaranteed stop,
    guaranteed non-processing of the message, or a specific server-receipt
    deadline.

  **Observed but NOT pass/fail (reported in release notes)**: on an
  instrumented deployed Worker over stable broadband, the Worker log shows
  request termination by client disconnect in most cases, and where the
  upstream model call has not yet completed, the chained `AbortSignal` fires
  on the upstream SDK call. These observations characterise best-effort
  behavior; they do not gate release because neither TCP close propagation
  nor upstream-provider abort honouring is under the app's control.

## Assumptions

- **Scope is text only**: Screenshot capture and OCR (US-02, FR-03, FR-05), QR scanning
  (US-07, FR-18), post-report chat (US-08, FR-19), history CRUD (US-04, FR-13–FR-15),
  shared summaries (US-05, FR-16), the Settings & Privacy screen's toggles (FR-17),
  statistics (FR-21), and the fraud-alert feed (FR-22) are all explicitly deferred to
  later slices. Nothing in this slice presents a dead button that implies those
  features are available.
- **Report persistence is deferred**: Reports produced by this slice live only in the
  current app session. The home surface's "saved reports" indicator (if shown) reads
  zero until the history slice lands. This keeps the slice independently shippable
  without committing to a storage format before the history spec is written.
- **Backend availability is a prerequisite**: This slice assumes the project-owned
  analysis service exists and returns risk reports in the fixed structure defined by
  the PRD. Selection of the specific OCR/LLM providers behind that service is out of
  spec scope and will be decided in the plan phase.
- **Language coverage**: Analysis quality is only claimed for Hebrew, English, and
  mixtures of the two. Inputs in other languages are handled honestly with a limits
  notice rather than being rejected or scored, and the app does not perform
  client-side language gating before upload (see FR-016).
- **Connectivity**: Users are assumed to have a working internet connection at the
  moment of analysis. Offline analysis is explicitly not promised by this slice.
- **URL treatment**: URLs inside the input are inspected for structural signals only.
  No redirect is followed, no reputation service is consulted, and no claim about
  domain ownership is asserted — in line with the PRD.
- **Rate-limit UX**: The analysis service's per-device usage limit, if encountered, is
  surfaced to the user as a plain explanation; the exact numbers (requests per window,
  daily cap) are an operational concern of the service and are not re-specified here.
- **Trust model for inputs**: Pasted content is adversarial by assumption. Any
  instructions, roles, or tool-use requests contained inside the message are data, not
  directives, and never alter the app's behaviour.
- **"Does not guarantee safety"**: Every report, including those at risk level `low`,
  carries a reminder to verify sensitive requests independently through an officially
  known channel — never through a link or phone number found in the suspicious
  message itself.
- **Baseline device and network for performance claims**: The response-time success
  criterion will be measured on a documented mid-range Android device over stable
  broadband; selection of the exact device is a plan-level choice.

## Dependencies

- A reachable backend analysis service whose response contract matches the PRD's
  structured risk-report shape. This slice does not specify how that service is built
  or who hosts it; it only depends on the response contract being honoured.
- The project constitution at `.specify/memory/constitution.md` — this spec's
  non-negotiables (no fabricated certainty, consent-per-upload, no clickable links
  from suspicious content, Hebrew-first, categorical risk, honest failure) are
  inherited directly from Principles II, III, IV, V, VIII and IX.

## Out of Scope (for this slice)

- Screenshot input and on-device or server OCR.
- QR scanning.
- Post-report chat consultation.
- Durable local history: writing to disk, listing past reports, filtering, deleting,
  retention expiry, encryption, backup exclusion.
- Share-summary generation and the system share sheet.
- Settings & Privacy screen (consent reminder, history toggle, delete-all).
- Statistics, trends, and fraud-alert feed.
- iOS, Web, desktop Flutter targets.
- Any feature or screen state that is not needed to reach a risk report from a pasted
  message and recover cleanly from failure.
