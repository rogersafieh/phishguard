# Feature 005 — Threat-intelligence hostname check

**Covers:** FR-25 (new, PRD Amendment 003), FR-01 (a third home action, hidden
until G9), FR-04 (consent before transmission), FR-07 (non-clickable host),
FR-12 (failures shown as failures), NFR-07, NFR-13, NFR-14, NFR-15, US-01.
**Does not change:** FR-24 — endpoint, request, response, consent, screens,
client code or tests (D9, option B).
**Constitution:** v2.3.0 (text pending G1).
**Priority:** `Should`. Not an MVP release gate. Not exposed before G9.
**Status:** local implementation on synthetic data is authorised by the owner
(2026-11-25). M2-L code exists, but **no endpoint is wired, nothing is exposed,
and nothing is approved for production.** Gate status is in
[tasks.md](tasks.md).

Companion documents: [plan.md](plan.md) ·
[evaluation-plan.md](evaluation-plan.md) ·
[licence-register.md](licence-register.md) ·
[security-review.md](security-review.md) ·
[privacy-review.md](privacy-review.md) ·
[consent-wording.md](consent-wording.md) ·
[contracts/intel-check-url.openapi.yaml](contracts/intel-check-url.openapi.yaml) ·
[contracts/hostname-vectors.v2.json](contracts/hostname-vectors.v2.json)

---

## 1. Problem and scope

FR-24 reports what a link's *structure* shows; a phishing link on an ordinary
new domain produces no FR-24 finding. Threat-intelligence lists record that a
named party *reported* a domain. FR-25 checks a **hostname** against such lists,
held on our own server, and shows exactly what each list says and how current it
is.

### Hostname-only, by design (D10)

The device extracts and normalises the **complete hostname**, subdomains
included, and sends only that. It never sends the path, query, fragment,
userinfo, port, the rest of the link, or the message.

- **What this protects:** one-time codes, reset tokens and identifiers usually
  live in the path or query, and they never leave the device on this path.
- **What it costs:** **threats specific to a path on a shared host can't be
  identified by this check.** A malicious page at
  `sites.example-host.com/evil` and a harmless one on the same host have the
  same hostname. The consent screen and results say so.
- **What it doesn't guarantee:** **a hostname can itself carry identifying
  information** — a personalised subdomain (`dana-cohen.example.com`), a
  tracking token embedded as a label (`a83f9c.track.example`), or an
  organisation's internal name. The user sees the exact hostname before sending.
- **Exact-URL intelligence** is outside Feature 005 and needs its own
  assessment and authorisation.

### Not in scope

Not a verdict, not a guarantee, not a replacement for FR-24 or the AI analysis.
It answers one question: *has a named source listed this hostname?*

---

## 2. User flow (D9, option B — a separate entry point)

```
S01 Home ──"בדיקה מול רשימות איומים"──▶ /intel          paste a link or a message
  (hidden until G9)                       │  on-device: extract links → hostnames
                                          │  0 links    → "no link found", nothing sent
                                          │  1 link     → that hostname
                                          │  ≥2 links   → the user picks ONE hostname
                                          │  malformed / unsupported scheme / IP address /
                                          │  not reliably processable → said so, nothing sent
                                          ▼
                                   consent: shows the EXACT hostname to be sent
                                          │  confirm (single-use ConsentDecision)
                                          ▼
                                   /intel/result   outcome, per-source states, matches
```

FR-24's screens and code are untouched. A unified link-check experience remains
a future goal and needs its own decision.

Acceptance scenarios:

1. **Given** I paste text containing no link, **then** I'm told no link was
   found and **nothing is sent**.
2. **Given** I paste a link with a path and a token, **when** I confirm,
   **then** only its hostname is sent, and the consent screen showed exactly
   that hostname.
3. **Given** text with several links, **then** I choose one hostname, and only
   that one is sent.
4. **Given** a malformed link, an unsupported scheme, an IP address, or a host
   the device can't normalise reliably, **then** I'm told so, and nothing is
   sent.
5. **Given** a valid hostname that can't be checked (an unknown suffix, or a
   public suffix itself), **then** I'm told it **couldn't be checked**
   — never that it wasn't found.
6. **Given** a hostname a source lists, **then** I see a threat-intelligence
   match: the source, **the source's own category verbatim when it publishes
   one (otherwise none is shown, never an invented one)**, granularity and
   timestamps, and *"listed by"*, never *"malicious"*. A short description in
   PhishGuard's own words (for example, *"This domain appears on the CERT Polska
   Warning List"*) may accompany it, **identified as ours** and never as the
   source's category.
7. **Given** a hostname no source lists, **then** I see each source's state and
   an explicit statement that absence isn't safety.
8. **Given** a source whose copy is out of date, partial, or both, **then** every
   applicable condition is shown, with its age.
9. **Given** a quarantined entry that may concern this hostname, **then** I'm
   told information is awaiting review — **never** shown as a no-match.
10. **Given** a listing of `a.evil.example`, **when** I check `evil.example` or
    `b.evil.example`, **then** no match is shown.

---

## 3. Functional requirements

| ID | Requirement |
|---|---|
| **FR-25.1** | Endpoint `POST /v1/intel/check-url` accepting **one hostname**. `/v1/check-url` is untouched |
| **FR-25.2** | **On-device extraction and normalisation** to the WHATWG-canonical host: lowercase; IDNA A-labels (**nontransitional** UTS-46); percent-decoding; one trailing dot removed; **all subdomains preserved**; never reduced to the registrable domain. Performed by **ada 3.4.4**, the engine of the reference runtime that generated the vectors (D11, plan §6.1). An **IP literal** (IPv4 in any form, or IPv6) is classified on the device and **not sent**. A host the device can't normalise reliably is rejected, and nothing is sent |
| **FR-25.3** | **Never transmitted:** path, query, fragment, userinfo, port, any other part of the link, or the message. "Only the hostname" refers to the **user-submitted content**. It doesn't describe the request metadata every call carries (`X-Install-Token`, `X-Client-Version`, a request identifier) or network-level processing (the device's IP address; transport and TLS handled by Cloudflare). That metadata carries nothing else derived from the submission. Both are described in privacy-review §1 (clarified at G1, 2026-11-25) |
| **FR-25.4** | **Server re-validation, independent of the runtime.** The submitted value must equal its own canonical form under the runtime's WHATWG `URL` **and** its own domain-to-ASCII under an independent UTS #46 implementation (tr46, with the URL Standard's options). If either disagrees, the response is 400, with a static message that never echoes the value. Never a no-match (security review S30; amended 2026-11-25) |
| **FR-25.5** | **Agreement through shared vectors.** Client and server both pass every vector in [contracts/hostname-vectors.v2.json](contracts/hostname-vectors.v2.json), generated from the server reference. **Documented disagreements:** where the client's engine (ada) and the server's independent check (tr46) differ, the case is recorded explicitly in the contract's `idnaReferenceVectors` (`agree: false`, with the reason). Today that's four RFC 5893 Bidi cases. Each must **fail closed**: the server answers 400 and the client shows `intelRequestRejected`, never a no-match. Server validation is **never relaxed** to remove a disagreement, and an unrecorded one fails the generator and the tests (clarified at G1, 2026-11-25) |
| **FR-25.6** | **Distinct outcomes:** *malformed*, *unsupported scheme*, *IP address* and *not processable* (client, nothing sent); *bad request* (server, 400); *no source configured* (server, 503; added 2026-11-25, F1); *unsupported* (200, `outcome: unsupported` with a reason); *checked* with matches; *checked* with no match. **Unsupported, 400 and 503 are never rendered as a no-match.** A `checked` response always lists at least one source |
| **FR-25.7** | Separate single-use consent ([consent-wording.md](consent-wording.md)) showing the exact hostname; FR-24's consent can't authorise it |
| **FR-25.8** | Own rate-limit bucket: 30 per 10 min per install token, 180 per hour per IP, `urlintel:` prefix |
| **FR-25.9** | The lookup runs on our server against synchronised copies. **The hostname is never sent outside our infrastructure** |
| **FR-25.10** | The lookup path is **read-only**: no log, cache, audit row or analytics event containing the hostname |
| **FR-25.11** | Findings are `threat_intelligence_match` items (§4). No risk level, score, "verified", "malicious" or "safe" |
| **FR-25.12** | Matching follows each source's own granularity, upward only, stopping at the registrable domain (§5) |
| **FR-25.13** | Every enabled source is reported with its state and conditions (§6); one source's failure never fails the response |
| **FR-25.14** | **Quarantine:** a new listing in the high-impact set is withheld for human review; while pending, an affected lookup reports `pending_review` uncertainty (§7) |
| **FR-25.15** | No source is consulted unless its licence entry is current and owner-approved |
| **FR-25.16** | Hidden from every surface before G9 |
| **FR-25.17** | No AI key required; no AI-provider cost booked |
| **FR-25.18** | Provisional brand-registry records are **never** shown or used as ownership evidence |

---

## 4. Response contract

Normative draft: [contracts/intel-check-url.openapi.yaml](contracts/intel-check-url.openapi.yaml).

```jsonc
// request
{ "requestId": "…uuid-v4…", "hostname": "a.evil.example", "clientVersion": "1.0.0" }

// response — checked
{
  "requestId": "…", "policyVersion": "intel-check-1", "checkedAt": "…",
  "hostname": "a.evil.example",
  "outcome": "checked",
  "registrableDomain": "evil.example",
  "sources": [
    { "sourceId": "cert-pl-warning-list", "displayName": "CERT Polska — Warning List",
      "state": "degraded",
      "conditions": [ { "code": "stale", "ageSeconds": 5400, "thresholdSeconds": 1800 },
                      { "code": "pending_review" } ],
      "generation": 1234, "snapshotFetchedAt": "…", "sourcePublishedAt": null }
  ],
  "matches": [
    { "kind": "threat_intelligence_match", "sourceId": "cert-pl-warning-list",
      "sourceCategory": null,       // the source's own category verbatim, or null when it publishes none
      "displayDescription": "…",     // PhishGuard's OWN wording; never the source's category
      "matchType": "domain_and_subdomains",
      "listedValue": "evil.example",
      "sourceListedAt": null,        // the SOURCE's time, only if published
      "firstObservedAt": "…",        // OUR first activated observation
      "generation": 1234 }
  ]
}

// response — unsupported (NOT a no-match)
{ "requestId": "…", "policyVersion": "intel-check-1", "checkedAt": "…",
  "hostname": "192.0.2.10", "outcome": "unsupported", "unsupportedReason": "ip_literal" }
```

- `sourceListedAt` and `firstObservedAt` are never substituted for each other.
- `pending_review` discloses nothing about the quarantined entry: an unreviewed
  listing is not presented as a claim.
- No `riskLevel`, `summary` or score; a test asserts it, as for FR-24.

---

## 5. Matching semantics

Candidate keys run **upward** from the submitted hostname and **stop at the
registrable domain** (PSL, including the private section).

| Listing | Matches | Never matches |
|---|---|---|
| `exact_host b.evil.example` | `b.evil.example` | `evil.example`, `a.b.evil.example`, `c.evil.example` |
| `domain_and_subdomains b.evil.example` | `b.evil.example`, `a.b.evil.example` | `evil.example`, `c.evil.example` |
| `exact_host x.github.io` | `x.github.io` | `github.io`, `y.github.io` |
| An entry equal to a public suffix (`github.io`, `co.il`) | — | **rejected at ingestion** |

Feature 005 has **no exact-URL match type**. CERT Polska's guidance asks that
subdomains of listed domains be blocked too, so its entries ingest as
`domain_and_subdomains`.

---

## 6. Source states

| | Meaning |
|---|---|
| **unavailable** | Not consulted: not yet synchronised, disabled, licence review overdue, query failed, or timed out |
| **stale** (condition) | Consulted; the copy is older than the source's threshold |
| **incomplete** (condition) | Consulted; the active generation is flagged partial |
| **pending_review** (condition) | Consulted; a quarantined entry may concern this hostname |
| **checked** | Consulted, with no condition |

Conditions are independent and **all applicable ones are reported together**.
A match from a degraded source is still shown, with its conditions (D4). No
match from a degraded source is a limitation naming each condition.

---

## 7. Quarantine of high-impact listings (G2, approved in principle)

**Purpose:** stop a tampered or erroneous feed from instantly presenting an
accusation against an important official site, **without hiding evidence of a
real compromise.**

| Rule | Specification |
|---|---|
| **High-impact set** | (1) Hosts in Israel's **protected government zones**: `gov.il`, `idf.il` and `muni.il`, each verified against ISOC-IL's `.il` rules v1.11 §4.3 (owner decision, 2026-11-25). The `.ישראל` equivalents are **not included** until their binding definitions are verified; none is assumed (plan §5.1). (2) An **owner-curated watchlist**, which **starts empty**; each entry needs its own citation and owner approval. **Provisional brand-registry records are not used to populate it** and are never ownership evidence |
| **Trigger** | A **new addition**, including any present at bootstrap, whose listed value falls within the high-impact set: the listing's registrable domain is in a restricted zone or equals a watchlist domain |
| **Effect** | The addition isn't activated as a match. It's held as a pending hold (`held_listings`, plan §3.1), keyed by HMAC like any indicator |
| **While pending** | Any lookup that the quarantined entry *would* match reports `pending_review` for that source. **Never a silent no-match** |
| **Human review** | By the **project owner only**, through restricted operator-only tooling; **no public administration endpoint**. Release activates it as a normal match through the next generation, and until then it still reports `pending_review`. Rejection needs a recorded reason (for example, a demonstrable feed error). **Neither happens automatically** |
| **No whitelisting** | Being official never suppresses a listing. A compromised official site is a real event and is shown once reviewed |
| **Ageing** | **72 hours** after it was held, an undecided hold is escalated with a local administrative alert carrying source-side information only. **Expiry never releases or rejects**: the entry stays `pending_review` and never lapses into "not listed" |

---

## 8. Non-goals

1. Any change to FR-24.
2. Transmitting anything but the hostname; exact-URL intelligence.
3. Google Web Risk, Safe Browsing, VirusTotal, or any licensing-ambiguous provider.
4. Any source beyond CERT Polska until it clears its own gates.
5. Any passive external lookup (RDAP, CT, DNS) on user-derived hostnames.
6. Persisting the hostname anywhere.
7. A risk level, a score, or a combined verdict across FR-24 and FR-25.
8. User-submitted reports or a list of our own.
9. Automatic whitelisting of official domains.
10. Exposure before G9.
11. A unified FR-24/FR-25 experience (a future goal).

---

## 9. Acceptance criteria

| ID | Criterion |
|---|---|
| AC-05-1 | FR-24's files, contract and full regression suite are byte-identical before and after |
| AC-05-2 | `src/url/` contains no network code and doesn't import the intel module (static test) |
| AC-05-3 | **The client transmits only the hostname from the submitted content** (FR-25.3). A recording fake asserts that no request body contains a path, query, fragment, userinfo, port or message text, across the whole vector set and the M1/M2a corpora |
| AC-05-4 | **Client and server pass every vector** in `hostname-vectors.v2.json` — the Flutter normaliser and the server validator, run separately |
| AC-05-5 | The server rejects every non-canonical submission with 400, and the message never echoes the value |
| AC-05-6 | Malformed, unsupported, no-match and match are four visibly distinct results; **unsupported is never rendered as a no-match** |
| AC-05-7 | With `fetch` intercepted, a lookup makes zero outbound requests |
| AC-05-8 | The lookup issues no write to D1, KV, cache or any other store (static and runtime) |
| AC-05-9 | Planted hostnames never appear in logs, analytics events or database rows |
| AC-05-10 | No response contains `riskLevel`, a score, "verified", "malicious" or "safe" |
| AC-05-11 | Every granularity rule in §5 holds, including public-suffix rejection |
| AC-05-12 | Every condition in §6 is produced, including combinations |
| AC-05-13 | Quarantine (§7): a high-impact addition is withheld; affected lookups report `pending_review`; release and rejection are recorded human actions; no official domain is ever automatically suppressed |
| AC-05-14 | Every integrity scenario in [plan.md](plan.md) §4.3 passes |
| AC-05-15 | A source with an overdue licence review is `unavailable` |
| AC-05-16 | One source's failure leaves the others intact |
| AC-05-17 | Serves with every AI secret empty, and books no AI cost |
| AC-05-18 | Not reachable from any screen before G9 |
| AC-05-19 | Detection quality meets the production thresholds frozen at G7, on the sealed holdout |
