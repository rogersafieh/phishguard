# Research: Evidence-based summary of checks

No open technical unknowns: every choice reuses the existing stack. The decisions below
record why.

## R1. Where the summary's state lives

- **Decision:** in the summary screen's `State`: the subject text, the AI request id
  and sent text, and the link request id with the addresses sent and the number left
  out. Results are read from the existing `analysisServiceProvider` and
  `urlCheckServiceProvider`, and only when the attempt's request id matches.
- **Rationale:** the state is cleared exactly when the screen leaves the stack
  (FR-27-12, Constitution VI). Matching by request id stops a result for a different
  text from appearing.
- **Alternatives:**
  - A global session provider: needs explicit clearing on every exit path, which is
    error-prone.
  - An autoDispose provider: it is disposed between being set and being first watched.

## R2. Returning from a consent screen

- **Decision:** `context.push<RunStarted>(…)`. The consent screen starts the check and
  pops with a record of what was sent.
- **Rationale:** the result travels back without shared mutable state, and each consent
  screen keeps sole ownership of its transmission.

## R3. What the link run sends

- **Decision:** only the `http(s)` addresses found locally by `extractUrls`, one per
  line, in order, up to `kMaxLinkCheckTextLength` (2,048). The rest are counted and
  disclosed.
- **Rationale:** data minimisation (Amendment 005 §B.4). The FR-24 endpoint already
  accepts text and extracts addresses itself.
- **Alternative:** send the whole message. Rejected: it discloses the message to a check
  that does not read it.

## R4. Classifying FR-24 evidence

| `UrlEvidenceKind` | Class | Attention |
|---|---|---|
| observation, attribution | verified observation | no |
| verifiedMalicious (reserved; never emitted today) | verified observation | yes |
| suspiciousIndicator | suspicious indicator | yes |
| limitation, unknown, unrecognised | limitation | no |

Each address's registrable domain is a verified observation ("the link leads to …").
`noEvidenceFound` is a limitation, as on the FR-24 screen.

## R5. Classifying AI evidence

- The level is shown with `RiskLevelBadge`, inside the AI section only.
- Reasons are AI assessments. The category word is shown; the evidence snippet is not
  (the default view never echoes the message, FR-007).
- URL findings are AI assessments, with the host as an inert value.
- Limitations are limitations.

## R6. Unavailable reasons (from `AppError`)

| Error | Status | Retry offered |
|---|---|---|
| `NotConfiguredError`, `RateLimitedError`, `RefusedError` | unavailable | no |
| `NetworkError`, `TimeoutError`, `UpstreamError`, `InternalError`, `SchemaInvalidError`, `UnauthorizedError`, `BadRequestError` | unavailable | yes, with new consent |
| `CancelledError` | not performed (cancelled) | yes, as a normal run |

Offline with the check not performed: the run is disabled, and the summary says the
check needs a connection.

## R7. Recommendations (deterministic; each with a basis)

| Trigger | Recommendation |
|---|---|
| always | verify through a channel you already know |
| link: any suspicious indicator, or AI level high or medium | don't open the link; type the address yourself or use the official app |
| link: `shortenedLink` | a short link hides its destination; ask for the full address through a known channel |
| link: `insecureScheme` | never type passwords or card details on an `http://` page |
| link: a registrable domain is known | look at where the link really leads: *domain* |
| AI reason `credential_request` | never share codes or passwords by message or phone |
| AI reason `payment_request` | don't pay from a message; check the bill in the official app |
| AI reason `urgency` | pressure to act now is a tactic; take time |
| AI `recommendedActions` | listed as given, with the basis "AI analysis" |
| nothing that needs attention | nothing found is not the same as nothing there |
