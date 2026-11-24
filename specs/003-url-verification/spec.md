# Feature Specification: 003 — Real URL and Domain Verification

**Traces to:** FR-07 (+ its footnote), FR-08, FR-09, NFR-12, NFR-13, US-01, S03
**Constitution:** v2.1.0 — Principles II, III, IV, VI, VII, IX
**Research:** `specs/003-url-verification/research.md`
**Status:** M1 implemented and tested; M2+ specified but not started.

---

## Why this feature exists

Today the risk report's `urlFindings` are written by the language model from
the message text. The model is both the observer and the judge, and nothing it
says about a domain can be checked. FR-07's own footnote already forbids the
conclusion that follows from that:

> דמיון בשם דומיין או כתובת מקוצרת אינם מוכיחים התחזות; **ללא מקור מאמת** לא
> תוצג קביעה שהדומיין שייך או אינו שייך לארגון מסוים.

This feature builds the verifying source. The goal is not "more findings" but
**checkable** findings: every statement about a URL carries the source and the
version of the source that produced it.

## Owner decisions this spec is built on

| | |
|---|---|
| **Q1** | PhishGuard is intended to become commercial → non-commercial-only data sources are excluded, which rules out Safe Browsing, VirusTotal's public API, OpenPhish and the URLhaus community tier |
| **Q2** | Design for Cloudflare Workers **Free** limits; benchmark CPU, memory and bundle size; no paid services |
| **Q3** | `.il` WHOIS / domain age deferred until technically and legally verified |
| **Q4** | The brand registry will be evidence-backed and versioned, with documented sources, review and correction |
| **Q5** | M1 is a **pure, reusable backend engine with no public API change**; an independent URL-check endpoint that works without Anthropic credentials comes later |

## The eight corrections, as binding requirements

| # | Correction | Where it is enforced |
|---|---|---|
| 1 | A brand match verifies **ownership association**, not safety | There is no `verified_benign` kind. The strongest positive kind is `attribution`, documented as an ownership statement only |
| 2 | A clean threat-intel lookup does not prove safety | No feed is integrated; a URL with no indicators gets `unknown` / `no_evidence_found`, whose own text says it is not a safety claim |
| 3 | Punycode, shortened links, unfamiliar domains and random identifiers are not evidence of phishing | All are `observation` at most. Four executable assertions in `corpus.test.ts` fail if any becomes an indicator |
| 4 | No permanent rule that only feed hits justify high risk; defer scoring | **M1 emits no risk score at all.** A test asserts the output contains no `score`/`risk`/`confidence`/`probability` |
| 5 | Never silently discard malformed or deceptive URLs | Parse failures and unsupported schemes become evidence. The one deliberate exception — bare prose whose suffix is not in the PSL — is pinned by the PROSE corpus |
| 6 | Zero network in M1 | Asserted twice: the corpus runs with `fetch`/`WebSocket`/`XMLHttpRequest`/`connect` sabotaged, and a static scan rejects any source reference to them |
| 7 | Evidence separate from AI opinion, carrying source and version | `UrlEvidence` requires `source` + `sourceVersion`; the engine is not wired to the model at all in M1 |
| 8 | Preserve privacy, consent, auth, rate limits, cost controls | M1 adds no route, no middleware, no provider call and no new field to any response. Nothing on the request path changed |

---

## The evidence model

```jsonc
UrlEvidence {
  kind:          "verified_malicious" | "suspicious_indicator" | "attribution"
                 | "observation" | "limitation" | "unknown",
  code:          "embedded_domain_in_subdomain",
  source:        "public_suffix_list",
  sourceVersion: "2026-11-21_04-33-45_UTC",
  basis:         "…why this fired, in words"
}
```

Mapping to the four categories the owner asked for:

| Asked for | Modelled as |
|---|---|
| verified malicious | `verified_malicious` — reserved; **nothing in M1 can produce it** |
| suspicious indicators | `suspicious_indicator` |
| verified benign | **deliberately absent.** `attribution` replaces it: ownership, never safety (correction 1) |
| unknown | `unknown`, plus `observation` for neutral facts and `limitation` for gaps |

**Absence is explicit.** A URL with no indicators receives an `unknown` /
`no_evidence_found` item rather than an empty list, because an empty list reads
as "clean" to whoever sees it next.

---

## M1 — scope, as built

### Functional requirements

- **FR-U1** Canonicalise every extracted URL with the WHATWG parser, including
  IDNA, before any rule inspects it.
- **FR-U2** Determine the registrable domain from the vendored Public Suffix
  List.
- **FR-U3** Extract URLs from Hebrew, Arabic and English text, with and without
  a scheme.
- **FR-U4** Emit structural evidence, each item carrying `kind`, `code`,
  `source`, `sourceVersion` and `basis`.
- **FR-U5** Never discard a URL-shaped string; report parse failures and
  unsupported schemes as evidence.
- **FR-U6** Perform zero network requests.
- **FR-U7** Never place a URL's path, query, fragment or **userinfo** in any
  output field. Userinfo is `user:password@`, so it is a credential, not a
  locator: its presence is reported (`userinfo_present`) and its content is
  replaced with `[userinfo-removed]@` wherever a sample is shown.
- **FR-U8** Emit no risk level, score, confidence or probability.

### Acceptance criteria

> **What "zero" means here.** Every rate below is measured **against this
> fixed corpus only**. It is a regression ratchet, not a measurement of
> real-world accuracy: the corpus is small, hand-written, and chosen by the
> same person who wrote the rules. Nothing in M1 licenses a claim about
> detection rates on live phishing. Measuring that needs a labelled sample of
> real messages, which is KPI-2/KPI-3 work and has not been done.

| ID | Criterion | How it is measured |
|---|---|---|
| AC-U1 | **Zero false negatives on the adversarial corpus** | 10 cases, each must yield ≥1 `suspicious_indicator` of the named code |
| AC-U2 | **Zero false positives on the legitimate corpus** | 14 real-world URLs, each must yield **no** indicator |
| AC-U3 | **Zero URLs found in the prose corpus** | 8 Hebrew/Arabic/English sentences containing dots |
| AC-U4 | PSL correctness | The list's own 78 published vectors pass |
| AC-U5 | Zero network | Corpus runs with every network global sabotaged; static scan of `src/url/`; repeated inside workerd |
| AC-U6 | No secret leakage | No path/query/fragment value and no userinfo appears in any output, across the whole corpus and a table of credential-bearing URLs; repeated inside workerd |
| AC-U7 | Fits Workers Free | Measured **in workerd**: worst case 0.72 ms, 7.2% of the 10 ms CPU budget |
| AC-U8 | Determinism | Same input, same output |
| AC-U9 | Same behaviour in the real runtime | The corpus and the PSL vectors re-run under workerd (T335) |
| AC-U10 | Every evidence code keeps its designed kind | A code→kind table asserted over the corpus, so an observation cannot drift into an indicator |

### Known gaps, tracked as future acceptance tests

Three attack shapes M1 provably cannot catch:

| Case | Why M1 misses it | Owed by |
|---|---|---|
| `аррӏе.com` (all-Cyrillic homograph) | one script, so script-mixing cannot see it | M2 confusable skeletons |
| `bank-leumi-secure.xyz` | structurally an ordinary domain | M2 brand registry |
| `bankleurni.co.il` (`rn` → `m`) | one edit from a real name | M2 edit distance |

Each is written as a **`todo` test asserting the behaviour M2 owes** — not as
an assertion that nothing is found. Pinning "finds nothing" would turn a
temporary gap into a permanent requirement and would have to be deleted the
day it is fixed. The suite reports them as outstanding work; they start
passing when the registry lands.

What *is* asserted today, because it is correct today: each case still
produces a URL entry with a canonicalised host. None is silently dropped.

### Documented false-positive mode

`embedded_domain_in_subdomain` fires on legitimate infrastructure whenever a
CDN, reverse proxy or hosting platform puts a customer's full domain in a
subdomain — `www.example.com.edge.acme-cdn.net`. Two consequences, both tested:

1. The finding's own `basis` says so: *"CDN, reverse-proxy and
   hosting-platform addresses look the same way, so this is a reason to look,
   not a conclusion."*
2. The mode is **narrower than it first appears**, because providers that list
   themselves in the Public Suffix List are resolved correctly with no special
   case. `www.example.com.cdn.cloudflare.net` has registrable domain
   `com.cdn.cloudflare.net`, so nothing is embedded in its subdomain and the
   rule stays silent. That is the list doing the work it exists to do.

This is also why no indicator in M1 produces a verdict.

---

### Measured in workerd (T335)

The engine was re-run inside the real Workers runtime, not just Node, because
IDNA, host canonicalisation and Unicode property escapes all come from the
runtime rather than from this code. 57 runtime tests pass, including the whole
corpus and the PSL's published vectors.

| | |
|---|---|
| typical message (3 URLs) | **0.028 ms/call** — 0.28% of the 10 ms Free budget |
| worst case (5,000 chars, 25 URLs) | **0.72 ms/call** — 7.2% |
| one URL in 4,500 chars of Hebrew prose | **0.12 ms/call** |
| cold start (first call builds the PSL tables) | under the 1 ms clock resolution |
| memory | not observable inside a Worker; ~6 MiB of PSL tables measured under Node against a 128 MB isolate limit |

All figures are **engine-only**: no auth, validation, rate limiting, Durable
Object round trip or provider call. The engine is not on the request path, so
a full-request figure would be the existing pipeline plus zero; once wired in,
the full cost is the existing pipeline plus the delta above.

workerd quantises `performance.now()` to whole milliseconds and holds it still
during synchronous execution, so every figure is a batch measurement over
thousands of iterations rather than a single timing.

**Residual item:** the installed workerd binary (1.20260815.1) refuses
compatibility dates after 2026-08-22, while `wrangler.toml` pins 2026-11-17.
The runtime tests therefore run at the older date. Nothing under test is gated
by a compatibility flag, but re-pin when the toolchain is next updated.

## Milestones after M1

| # | Milestone | Network | Needs PRD amendment |
|---|---|---|---|
| M2 | Brand registry + confusable/combosquat matching; `attribution` evidence | No | No |
| M3 | Independent URL-check endpoint, works with no Anthropic credentials (Q5) | No | Yes — PRD §11 lists the API surface |
| M4 | Flutter: four evidence states, source/version shown, "what this does not prove" | No | No |
| M5 | RDAP domain age, gTLDs only (`.il` deferred per Q3) | Yes | Yes — FR-07 forbids network resolution |
| M6 | Redirect chains behind the hardened boundary + a second consent gate | Yes | Yes |
| M7 | Optional provider adapter, hash-prefix only, owner-configured, off by default | Yes | Yes |

**Risk scoring is not a milestone of its own by accident.** Per correction 4 it
is deferred until there is enough evidence to calibrate and test it; it will
arrive with M2's data, not before.
