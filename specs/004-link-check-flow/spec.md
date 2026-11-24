# Feature 004 — AI-free URL check

**Covers:** FR-24 (new, PRD Amendment 002), FR-01 (second home action),
FR-04 (consent before transmission), FR-07 (URL structure, non-clickable host),
FR-12 (failures shown as failures), NFR-04, NFR-07, NFR-13, NFR-14, NFR-15,
US-01.
**Constitution:** v2.2.0. Principles touched: II, III, IV, V, VI, VII, VIII.
**Depends on:** Feature 003 M1 (`4e09271`) and M2a (`0784be6`) — the URL
evidence engine, used as-is.
**Status:** implemented, awaiting owner review. Not committed, not deployed.

---

## 1. Why this exists

Every analysis path in the product currently depends on an Anthropic API key.
With no key the app can do nothing but report FR-12 "check not completed" —
even though the repository already contains a deterministic, offline,
fully-tested URL evidence engine that needs no key, no network and no model.

This feature connects the engine the project already owns to the user who
already pasted a link.

### What it is not

It is **not** a cheaper substitute for the AI message analysis. It examines the
*structure of an address*. It does not read the message, does not weigh
persuasion or urgency, and consults no reputation data. The UI says so.

---

## 2. The one design decision that governs everything else

**The output carries no risk level.**

This is settled in PRD Amendment 002 §B and Constitution IV ("No level is also
an answer"). Restated here because every other decision follows from it:

| Tempting | Why rejected |
|---|---|
| `low` when no indicator fired | §11 defines `low` as "no significant signs were detected in the input". A structural check never looked for most of them. This is the false reassurance the product exists to prevent. |
| `unknown` always | Literally true, operationally useless, and still dressed as a verdict. |
| A count, score or "3 of 7 checks passed" | A numeric confidence by another name (Constitution IV). |
| An empty result when nothing fired | Reads as "clean". The engine already emits `no_evidence_found` precisely so silence is never mistaken for safety. |

So the response is the PRD §11 component's declared output — host, structural
features, limitations — classified by evidence kind, and the screen is titled
**בדיקת קישור** (link check), never **דוח** (report).

---

## 3. Server: `POST /v1/check-url`

### 3.1 Request

```json
{
  "requestId": "f81d4fae-7dec-41d0-a765-00a0c91e6bf6",
  "text": "לחצו כאן https://bankleumi.co.il.evil.ru/login?token=abc",
  "clientVersion": "1.0.0"
}
```

| Field | Rule | Rationale |
|---|---|---|
| `requestId` | UUIDv4, required | Matches `/v1/analyze`; carries the log line and the error envelope |
| `text` | 1–**2048** chars, not whitespace-only, required | Data minimisation. `/v1/analyze` allows 5000 because a message is long; a link is not. A smaller cap means less received |
| `clientVersion` | semver, required | Same as `/v1/analyze` |
| anything else | **rejected** (`.strict()`) | An unexpected field is a contract mismatch, not something to ignore |

`text` rather than `url` deliberately: users paste "לחצו כאן https://…", not a
bare URL. Accepting text means the engine's extractor handles multiple URLs, no
URL, and malformed candidates through one tested path (requirement 10).

**A validation failure never echoes the submitted value.** zod issue details
can contain the input, so they are discarded and a static message is returned
(as in `analyze_request.ts`).

### 3.2 Response (200)

```json
{
  "requestId": "…",
  "urls": [
    {
      "index": 0,
      "host": "bankleumi.co.il.evil.ru",
      "registrableDomain": "evil.ru",
      "publicSuffix": "ru",
      "scheme": "https",
      "hadExplicitScheme": true,
      "findings": [
        { "kind": "suspicious_indicator", "code": "embedded_domain_in_subdomain",
          "source": "public_suffix_list", "sourceVersion": "psl-2026-11-10" }
      ]
    }
  ],
  "messageFindings": [],
  "engineVersion": "url-engine-m1",
  "checkedAt": "2026-11-24T10:00:00.000Z",
  "policyVersion": "url-check-1"
}
```

**No `riskLevel`. No `summary`. No score.** A test asserts the serialised
response contains none of `riskLevel`, `score`, `risk`, `confidence`,
`probability`, `safe`, `clean`, `trusted`.

#### `basis` is deliberately **not** returned

The engine's `basis` is developer-facing English prose. Returning it would
either ship English into a Hebrew-first UI (Constitution V) or tempt a client
into rendering an unlocalised string. The client receives `code` and localises
it into Hebrew itself, so:

- the user-facing wording is reviewable in the ARB files, not scattered in
  server strings;
- an unknown future `code` degrades to a named-but-unexplained finding rather
  than to English text;
- one more path by which a host name could reach the client is closed —
  `basis` may name the host, and the host already has its own field.

#### Privacy of the response

The engine guarantees no path, query, fragment or userinfo in any output field,
and M1's `unparsedSample` redacts userinfo. `unparsedSample` is **omitted from
this endpoint's response entirely**: it exists for developer diagnosis, the
client has no use for it, and the smallest surface is the right one. A test
asserts the response body contains no `?`-query or path segment from the input.

### 3.3 Middleware chain

```
cors → withContext → auth → validate → limits(url-check bucket) → handler
```

Versus `/v1/analyze`, two stages are **absent and must stay absent**:

| Stage | Why omitted |
|---|---|
| `requireProviderConfigured` | The entire point: this must serve with no `ANTHROPIC_API_KEY` (Constitution, amended). A test asserts 200 with every AI secret empty |
| `COST_CEILING.reserve()` / `releaseReservation` | That ceiling meters AI-provider spend, and there is no provider call to pay for. Reserving would let AI-free traffic exhaust the AI budget — exactly what requirement 4 forbids. A test asserts the cost DO is never touched. The request's own infrastructure cost is real and is bounded by the rate-limit windows instead |

Validation stays **before** the limiters, so a malformed request costs no quota
and the real `requestId` reaches the log line.

### 3.4 Rate limiting — separate buckets

| Bucket | Key | Limit |
|---|---|---|
| Install | `urlcheck:<installToken>` | 30 / 10 min |
| IP | `urlcheck:<clientIp>` | 180 / hour |

Implemented by reusing the existing `InstallRateLimiter` and `IpRateLimiter`
Durable Object **classes** with a distinct instance name and explicit
`limit`/`windowMs` overrides. No new DO class, therefore **no new Wrangler
migration** — which matters because a migration is a deploy-time operation and
this milestone does not deploy.

The `urlcheck:` prefix is what makes the bucket separate: `idFromName` maps a
different name to a different instance, so a link check cannot consume the
analysis allowance and vice versa. A test asserts an exhausted analyze bucket
still permits a link check.

Limits are higher than analyze's because the marginal cost is infrastructure —
Workers CPU, request quota, Durable Object operations — rather than metered AI
tokens. That is orders of magnitude cheaper per request, **not free**, which is
why they are finite: the daily hosting allowance is finite, and an endpoint
with no AI cost is still an abuse surface.

### 3.5 Error behaviour

| Condition | Result |
|---|---|
| Missing/malformed install token | 401 `UNAUTHORIZED` |
| Bad JSON, missing field, over 2048, unknown field | 400 `BAD_REQUEST`, static message, no quota consumed |
| Bucket exhausted | 429 `RATE_LIMITED` + `retryAfterMs` |
| **No usable URL in the text** | **200** with `urls: []`. Not an error: the input was valid and "there is nothing here to check" is a complete answer. The *explicit statement* is the client's job, because the client owns the Hebrew copy — the server does not invent a new evidence code for it (that would need an engine change and a corpus case to satisfy M1's code-reachability test, for no gain) |
| No AI key configured | **200.** Never 503 |

---

## 4. Client: the "Check a Link" flow

### 4.1 Two screens, and why not three

The message flow is S02 input → S02b consent → S03 report, because 5000
characters of pasted message need their own screen to be read before sending.

A link is short enough to display in full directly above the send button. So
this flow is **two** screens, with the consent preview inline:

```
S01 Home ──"בדיקת קישור"──▶ /link  (paste + inline consent + the one send action)
                                 └──confirm──▶ /link/result  (findings)
```

Constitution II is satisfied literally: before anything leaves the device the
user sees **exactly** what will be sent (their own text, echoed read-only in a
bordered block under the field), to **which** service, and must actively tap a
button that is disabled until the input is valid. Consent is minted fresh per
send via the existing `ConsentDecision.create` — single-use, new `requestId`,
snapshot bound by value — so a previous confirmation can never authorise a
different text.

Adding a third screen would add a step without adding information. The
rationale is recorded here so a reviewer comparing the two flows finds the
decision rather than an inconsistency.

### 4.2 The disclosure (requirement 6)

The consent block states, in Hebrew, that:

1. the address is sent to the project's own server;
2. **it may contain a private path or parameters** — a one-time code, a
   password-reset token, a session identifier — and those are sent too;
3. the server does not open the link, does not query DNS, and does not pass it
   to any external scanning service;
4. nothing is stored.

Point 2 is the one the user cannot be expected to think of unprompted, and it
is emphasised rather than buried.

### 4.3 Presenting evidence (requirement 7)

Four sections, in this order, each omitted when empty:

| Section | Kinds | Framing |
|---|---|---|
| **הדומיין שנבדק** | — | `registrableDomain` prominently, with the full `host` beneath it. Both inert, both bidi-isolated |
| **ממצאים שדורשים תשומת לב** | `suspicious_indicator`, `verified_malicious` | "worth checking" — never "malicious" |
| **ייחוס בעלות מאומת** | `attribution` | Only from a gate-cleared record. **Currently always empty** |
| **עובדות על הכתובת** | `observation` | Neutral facts, explicitly not findings |
| **מה לא נבדק** | `limitation`, `unknown` | The limits, including `no_evidence_found` |

The registrable domain leads because it is the single most useful fact: for
`bankleumi.co.il.evil.ru` the answer to "whose site is this?" is `evil.ru`, and
that is what the user needs to see first.

Every finding is rendered from its **`code`**, via an ARB key, in Hebrew. An
unrecognised code renders a neutral "finding recorded, no description available
in this version" row plus the raw code — never English prose, never silence.

A standing notice sits above the sections: this is a structural check, nothing
found is not the same as nothing present, and it is not a safety determination.

### 4.4 Non-clickability (NFR-13)

Hosts and domains are plain `Text` inside `bidiIsolateHost`. No
`TextSpan.recognizer`, no `Linkify`, no `url_launcher`, no gesture handler.
Identical to the treatment already asserted for S03.

---

## 5. Acceptance criteria

| ID | Criterion | How verified |
|---|---|---|
| AC-04-1 | `/v1/check-url` returns 200 with `ANTHROPIC_API_KEY` and every AI secret empty | Node test + workerd test + emulator run |
| AC-04-2 | The response contains no `riskLevel`, score, confidence or safety wording | Serialised-body assertion over the whole corpus |
| AC-04-3 | The cost-ceiling DO is never consulted | Fake env whose `COST_CEILING` throws on access |
| AC-04-4 | An exhausted `/v1/analyze` install bucket still permits a link check | Node test driving both buckets |
| AC-04-5 | No path, query, fragment or userinfo appears in any response field | Corpus assertion incl. credential-bearing URLs |
| AC-04-6 | Text with no usable URL returns 200 and says so explicitly | Node + widget test |
| AC-04-7 | Malformed URL, unsupported scheme, Unicode host, shortened link, bidi controls, raw IP each produce a stated finding rather than an error | Node test per shape |
| AC-04-8 | Nothing is transmitted until the confirm button is tapped | Widget test with a recording fake API |
| AC-04-9 | Cancelling / leaving returns without transmission and clears the text | Widget test |
| AC-04-10 | The consent copy names the path/query-token risk | Widget test asserting the ARB string is on screen |
| AC-04-11 | Provisional registry records produce no attribution | Covered by M2a tests; re-asserted end-to-end |
| AC-04-12 | No clickable link anywhere in the new screens | Widget test: no recogniser, no tap target |
| AC-04-13 | Every emitted evidence code has a Hebrew string; unknown codes degrade safely | Unit test over the full `EvidenceCode` union |
| AC-04-14 | The flow works against a local Worker with no key, on the Pixel 8 emulator | **Met** — 4/4 on device, §5.2 |
| AC-04-15 | Worker CPU stays within the Free budget | Existing perf harness (engine 2.06 ms worst case) |
| AC-04-16 | The endpoint performs **no** network I/O — no fetch, DNS, redirect or third-party submission | Node test that replaces `fetch` and `WebSocket` with throwing stubs and still gets 200 |

**Excluded from KPI-2, KPI-3, KPI-4 and KPI-5** per Amendment 002 §G: those
measure the AI analysis and presuppose a risk level. **KPI-6 applies** — this
is a new transmission path, so its consent gate joins the refusal scenarios.

### 5.1 Measured against the live local Worker

Recorded from `wrangler dev` with `ANTHROPIC_API_KEY=` (empty), via the real
HTTP endpoint. These are observations, not test assertions, kept because they
are what the endpoint actually produced.

| Input | `registrableDomain` | Findings |
|---|---|---|
| `https://bankleumi.co.il.evil.ru/login?token=SECRET123` | **`evil.ru`** | `embedded_domain_in_subdomain` (indicator), `subdomain_depth`, `brand_registry_coverage` |
| `https://bit.ly/3xYzAbC` | `bit.ly` | `shortened_link`, `destination_not_visible`, `brand_registry_coverage`, `no_evidence_found` — **no indicator** |
| `ht!tp://[not a url` | `null` | `url_parse_failed` |
| `javascript:alert(1)` | `null` | `unsupported_scheme` |
| `https://аррӏе.com/login` | `xn--80ak6aa92e.com` | `punycode_host` |
| `https://מרכנתיל.gov.il/` | `xn--eebdefl0cq.gov.il` | `punycode_host`, **`il_restricted_zone`** |
| `https://bank‮moc.li‬/x` | `null` | **`bidi_control_in_url`** (indicator), `url_parse_failed` |
| `https://alice:SECRET_PW@bank.example/private?otp=558211` | `bank.example` | **`userinfo_present`** (indicator), `public_suffix_unknown` |
| `http://192.0.2.10/login` | `null` | **`raw_ip_host`** (indicator), `insecure_scheme` |
| `אין כאן קישור בכלל` | — | `urls: []` |
| `https://www.fibi.co.il/private` | `fibi.co.il` | `brand_registry_coverage`, `no_evidence_found` — **no attribution**, as the registry is unreviewed |
| `https://bankleurni.co.il/` | `bankleurni.co.il` | `brand_registry_coverage` — **no accusation**, the rn/m anchor has not cleared the gates |

**No response contained** `SECRET123`, `SECRET_PW`, `otp=`, `token=`, `alice`,
`private`, `login`, `basis` or `unparsedSample`.

**Contrast, same deployment, same moment:** `POST /v1/analyze` returned
**503 `NOT_CONFIGURED`**. That is the single clearest statement of what this
milestone bought — one endpoint is unusable without a paid key, and the other
is not.

**Bucket separation, measured:** 30 consecutive link checks returned 200; the
31st returned **429** with `retryAfterMs: 594671`. Immediately afterwards
`/v1/analyze` still reached its configuration gate (503, not 429), proving the
link check had not consumed the analysis allowance.

**Rejection paths, measured:** `GET /v1/check-url` → 400 "Unknown route";
a body carrying an injected `riskLevel` → 400 (the strict schema refuses it,
so a client cannot smuggle a level in); `text` of 2049 characters → 400;
an 8-character install token → 401.

### 5.2 On the Pixel 8 emulator

`flutter test integration_test/link_check_live_worker_test.dart -d
emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8787`, against the
same local Worker, AVD `Pixel_8` (Android 17, API 37).

**`All tests passed!` — 4/4, in 1 m 24 s** (APK built in 56 s, installed in
15 s).

| Case | Result |
|---|---|
| Deceptive subdomain end to end — home → link → paste → confirm → findings | **passed.** `evil.ru` shown, `embedded_domain_in_subdomain` rendered in Hebrew, the not-a-verdict notice present, and neither `LIVE_SECRET_42` nor `token=` anywhere on screen |
| Text with no usable URL | **passed.** The explicit "no link found" message |
| Unicode homograph round trip | **passed.** `xn--80ak6aa92e.com` on screen, so Flutter's `enterText`, Dio, the Worker and workerd's IDNA all agree |
| Shortened link | **passed.** `destination_not_visible` in Hebrew, and **no** "needs attention" section |

Confirmed in the Worker's own log: requests arriving with app-generated
UUIDv4s (`d1fa1262-…`, `ada905b9-…`, `65680e0e-…`) returning 200, each logged
as exactly `{"requestId": …, "duration_ms": …, "status": 200}` — no URL, no
host, no path (NFR-07).

> **A test defect worth recording.** The Unicode case failed on the first
> on-device run with "IDNA did not survive the round trip". It was not a
> product fault: the Cyrillic host was written as a **source literal** in the
> test file and did not reach the device intact. Rebuilding it from explicit
> code points — `String.fromCharCodes([0x0430, 0x0440, 0x0440, 0x04cf,
> 0x0435])` — made it pass. The test now also asserts the field's content
> before sending and that navigation happened before asserting on content, so
> a mangled input or a missed tap reports itself instead of being blamed on
> the server. The same class of artefact bit the `curl` probes in §5.1 until
> `PYTHONIOENCODING=utf-8` was set: **on Windows, a non-ASCII test fixture is
> guilty until proven innocent.**

---

## 6. Non-goals

1. No network access to the checked URL — no fetch, DNS, redirect expansion or
   certificate retrieval.
2. No third-party submission (VirusTotal, Safe Browsing, PhishTank, urlscan).
3. No risk level, score or safety claim.
4. No history persistence; `ScanRecord` untouched.
5. No QR scanning (FR-18, post-MVP).
6. No change to `/v1/analyze`, to the AI prompt, or to the M2a evidence gates.
7. No M2b combosquatting work.
8. No deployment, and no new Wrangler migration.

---

## 7. Known limitations, stated plainly

These are properties of the design, not defects, and the UI surfaces each one.

1. **The registry is silent.** 0 of 15 domains have cleared human review, so no
   attribution is produced for any URL, including a real bank's real domain.
   Brand impersonation detection is therefore **inactive** in this flow; what
   works today is M1's structural analysis plus the `.il` zone observations.
   This is the single biggest gap between what the flow can do and what it will
   do once the owner reviews the registry.
2. **A shortened link is opaque.** `destination_not_visible` is reported; the
   engine will not expand it.
3. **The server receives the full URL, including path and query.** Unavoidable
   for an endpoint that analyses a URL. Mitigated by the disclosure, by not
   logging it, by not persisting it, and by never returning it.
4. **A structurally ordinary phishing URL produces nothing.**
   `secure-login-verify.com` is structurally unremarkable. The flow will say it
   found nothing — which is why "nothing found is not nothing present" is
   stated on screen rather than in a footnote.
5. **The install token is not a credential.** It bounds casual abuse. A
   determined caller can rotate it; the IP bucket is the backstop.
