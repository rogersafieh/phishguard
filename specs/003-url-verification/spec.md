# Feature Specification: 003 — Real URL and Domain Verification

**Traces to:** FR-07 (+ its footnote), FR-08, FR-09, NFR-12, NFR-13, US-01, S03
**Constitution:** v2.1.0 — Principles II, III, IV, VI, VII, IX
**Research:** `specs/003-url-verification/research.md`
**Status:** M1 committed (`4e09271`). M2a implemented and tested, awaiting
review. M2b+ specified but not started.
**M2 research:** `research-m2.md` (note: its §2.1 conclusion about `m`/`rn`
was wrong and is corrected in §M2a below).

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

---

> **Update, 2026-11-24:** the engine is now reachable from the client through
> `POST /v1/check-url` (FR-24, `specs/004-link-check-flow/`). The M2a
> evidence gates are **unchanged** by that work, and because no registry record
> has cleared human review, the user-facing flow currently produces no brand
> attribution and no impersonation finding for any URL — only M1's structural
> findings and the `.il` zone observations. Owner review of the registry
> (T383) is what activates brand detection in the product.

## M2a — brand impersonation, as built

### What it adds

| | |
|---|---|
| **Attribution** | `brand_domain_attribution` (kind `attribution`) when the registrable domain is in the registry with ≥2 distinct sources. States ownership, never safety; the clause "not a statement that the link is safe" is regex-asserted |
| **Impersonation** | `brand_confusable_host` (`suspicious_indicator`) when the registered label is skeleton-equal to a verified brand's but the domain is not that brand's |
| **Zone policy** | `il_restricted_zone` (`observation`) and `invalid_hebrew_il_label` (`suspicious_indicator`), from ISOC-IL rules **v1.11** |
| **Coverage** | `brand_registry_coverage` on every host, so silence is never read as "checked and fine" |

### The two evidence gates

A domain is **usable** — able to attribute or to anchor a finding — only when
**both** pass. Either alone leaves it provisional, and `blockedBy` records
every unmet gate.

1. **Corroboration**, in two parts:
   - **1a, independence:** ≥2 sources with distinct `publisherId`. Counted over
     publishing *institutions*, not documents, because two publications of one
     body can repeat the same record and inherit the same error.
   - **1b, at least one third party:** at least one of those publishers must
     not be the organisation the claim is about. An organisation's own filings
     may corroborate a third party; they can never be the only voices.
2. **Human review:** `review.status: "approved"` with a named reviewer and
   `evidenceInspected: true`. The build rejects an approval missing any of
   those, so approval cannot be implied or filled in on someone's behalf.

**Current state: 0 usable, 15 listed-only; 3 have cleared gate 1.**
`bankhapoalim.co.il`, `leumi.co.il` and `fibi.co.il` each rest on a Bank of
Israel publication plus the bank's own securities filing — two institutions,
one of them a third party. Nothing has cleared review. The registry is
therefore silent: it produces no attribution and anchors no finding, while
still protecting every listed domain from being flagged (G1). The engine says
which gates are missing rather than only staying quiet.

> Three governance defects were found in review and are logged in
> `data/brands/CORRECTIONS.md`: counting two Bank of Israel publications as
> independent sources; recording `reviewedBy: "project owner"` on records the
> owner had never seen; and having no way to express that a source is the
> subject of its own claim, which gate 1b now covers. No evidence or domain was
> deleted in fixing any of them.

### Securities filings as evidence

The owner supplied three MAGNA filings. What they are, and what they are not:

| | |
|---|---|
| **Publisher** | The **filing company**, not the Israel Securities Authority. Each document reads `לכבוד: רשות ניירות ערך` — "To: the ISA". The ISA is the addressee, MAGNA its platform, and `אתר החברה` ("the company's website") a field the filer completes. Attributing them to the ISA would have collapsed all three into one publisher |
| **Proves** | What the organisation stated, on a given date, in a document filed under a statutory duty and signed by named authorised signatories. Materially stronger than a web-page claim, and a different institution from the Bank of Israel — hence a different error path |
| **Does not prove** | Current control of the domain. Each item carries `publishedOn`, the build warns above `EVIDENCE_WARN_AFTER_YEARS` (the 2010 FIBI filing triggers it), and the attribution text states it is "not a live ownership check" |
| **Encoding** | The pages declare `windows-1255`. A UTF-8 fetch renders the Hebrew **labels** unreadable, which is the whole evidentiary question — an unlabelled `www.fibi.co.il` beside `www.isa.gov.il` and `www.tase.co.il` could be any link. Every value was read from a windows-1255 decode, with the digest recorded |
| **Privacy** | These filings also carry officers' names, national ID numbers, dates of birth and home addresses. None is transcribed into the registry |

### The three research corrections that changed the design

1. **The Bank of Israel does publish bank websites** — on the Zahav
   participants page and in the open-data banking dataset, neither of which I
   had found. M2a's registry rests on both. The supervised-banking list, which
   I had found, publishes no addresses and is declared as entity-only evidence.
2. **ISOC-IL rules are v1.11 (September 2026), not v1.9.** Rechecked: the
   restricted zones are unchanged, but §4.3(a) `net.il` was broadened to an
   "Authorized Provider" under the Communications Law. The table encodes v1.11.
3. **`.ישראל` is a separate ccTLD**, IANA-delegated 2021-02-10 with its own
   rules document (v1.2), distinct from the suspension of Hebrew names under
   `.il`. Its four restricted zones — `ממשל`, `צהל`, `אקדמיה`, `ישוב` — are in
   the policy table; §5.3's Hebrew character rule is applied **only** to `.il`.
4. **Restricted registration is not safety.** Per the owner's correction, zone
   findings are `observation` and say so: "a fact about who could register the
   name — NOT a statement that the site is safe, uncompromised, or still
   controlled by that body".

### Correction to research-m2.md §2.1

That section concluded UTS-39 does not relate `m` and `rn`, from a partial
read of the data file. **It is wrong.** Line 4195 is
`006D ; 0072 006E ; MA # ( m → rn )`. `bankleumi` and `bankleurni` therefore
share a skeleton, so the `rn`/`m` class is caught by **exact equality** — no
edit-distance threshold, and the digraph table proposed in §4.4 is unnecessary.
A test pins the mapping.

### A finding that changed the implementation

Skeletonising the **canonical** host cannot detect a cross-script homograph,
because IDNA has already turned it into punycode: `аррӏе.com` arrives as
`xn--80ak6aa92e.com`, whose skeleton resembles nothing. Matching is therefore
done against the host **as the message spelled it** as well as the canonical
form. Without this the headline capability would not work at all.

### Acceptance criteria

| ID | Criterion | Status |
|---|---|---|
| AC-M2-1 | Gap 1 (`аррӏе.com`) detected | **Algorithm proven, blocked on evidence.** `apple.com` has no source at all — crt.sh returned 502. Proven via an approved test fixture; corpus test stays `todo` |
| AC-M2-2 | Gap 2 (`bank-leumi-secure.xyz`) | Deferred to M2b (token matching), asserted out of scope |
| AC-M2-3 | Gap 3 (`bankleurni.co.il`) detected | **Algorithm proven, blocked on evidence.** The skeleton of `bankleumi` is `bankleurni`, so the anchor needed is `bankleumi.co.il` — the one Leumi domain still short of an independent publisher. The bank's own 2024 filing names `leumi.co.il`, which cleared gate 1 but is a different skeleton. Needs a non-BOI source naming `bankleumi.co.il` specifically |
| AC-M2-4 | **Zero new indicators on the untouched M1 legitimate corpus** | **Met**, asserted directly |
| AC-M2-5 | Zero M2a indicators on the new legitimate-brand corpus (13 cases) | **Met** |
| AC-M2-6 | Every domain's evidence declared, with publisher, `publishedValue` and retrieval date; enforced by the build | **Met** |
| AC-M2-7 | No attribution claims safety | **Met**, regex-asserted |
| AC-M2-8 | Zero network, re-asserted in Node and workerd | **Met** |
| AC-M2-9 | No path/query/fragment/userinfo in any output | **Met**, unchanged from M1 |
| AC-M2-10 | Provisional records emit no attribution and anchor nothing | **Met** |
| AC-M2-14 | Source independence is counted over publishing institutions, not publications | **Met**, asserted by test and by the build |
| AC-M2-15 | No record is approved without a named human reviewer who inspected the evidence | **Met**; every shipped record is `pending` |
| AC-M2-16 | Self-attestation cannot make a domain usable, however formally filed | **Met**; gate 1b, proven both on constructed data and by stripping the BOI sources from the real file |
| AC-M2-17 | No attribution claims current ownership or control | **Met**; the text says "not a live ownership check", and a test forbids the word "owns" |
| AC-M2-18 | Evidence age is surfaced to the reviewer rather than silently passing or failing | **Met**; `publishedOn` per item, `oldestEvidenceOn`/`newestEvidenceOn` per domain, build warning at 5 years |
| AC-M2-11 | Workers Free budget | **Met with headroom**: typical 0.034 ms (0.34%), worst case 2.06 ms (20.6%) |
| AC-M2-12 | Every new code keeps its designed kind | **Met**, via M1's `EXPECTED_KIND` table incl. reachability |
| AC-M2-13 | Determinism | **Met** — the engine reads no clock; staleness is caller-supplied |

> The corpus-only caveat from M1 applies unchanged: these rates are a
> regression ratchet against a fixed, hand-written corpus, not a measurement
> of real-world phishing accuracy.

### Guards between a resemblance and an accusation

| ID | Guard |
|---|---|
| G1 | A registry domain is never an imitation of its own brand — asserted for **every** listed domain, at any evidence level |
| G4 | Labels shorter than 4 characters are not compared |
| G5 | A look-alike inside a restricted Israeli zone is an observation, not an indicator: only an authorised body can register there |
| G6 | Under-evidenced records attribute nothing and anchor nothing |
| G9 | Same label under a different suffix is an `observation` — brands commonly hold their name in several zones |
| — | **No CDN allowlist is needed in M2a**: only the registrable label is compared, so a brand name in a *subdomain* cannot produce a brand false positive |

### Measured in workerd

| | M1 | M2a |
|---|---|---|
| typical message (3 URLs) | 0.028 ms | **0.034 ms** (0.34% of the 10 ms budget) |
| worst case (5,000 chars, 25 URLs) | 0.72 ms | **2.06 ms** (20.6%) |
| bundle: generated data | 0.15 MiB (PSL) | **+0.09 MiB** (confusables) |

The worst case tripled, which is the real cost of M2a. It was 2.43 ms before
two fixes: an ASCII fast path around NFD (ASCII has no canonical
decomposition, so this is exact, not an approximation) and skipping the raw
label's skeleton when it equals the canonical one. 95 workerd tests pass.

## Milestones after M2a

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
