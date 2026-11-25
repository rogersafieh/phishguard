# Feature 005 — privacy review (for gate G3)

**Status:** on 2026-11-25 the owner approved the G3a/G3b split, approved the
direction of the hostname-only consent, and gave two corrections, which are
applied here. **Neither G3a design sign-off of this document nor G3b
verification is recorded.**
**Not legal advice.** No one has reviewed Israeli privacy law, or any other
jurisdiction's. That's item P8.

---

## 1. Data flow (hostname-only, owner decision D10, 2026-11-24)

| Flow | What moves | To whom | Retained |
|---|---|---|---|
| **Pasted text → device** | The text the user pastes into FR-25's own screen | Stays on the device | Widget state only; cleared on leaving the flow |
| **Device → our server** | **User-submitted content:** one canonical hostname, nothing else. **Not** the path, query, fragment, userinfo, port, any other part of the link, or the message. A link whose host is an **IP literal** is classified on the device, and nothing is sent. **Request metadata** (not user-submitted content; FR-25.3 as clarified at G1, 2026-11-25): `X-Install-Token` (rate limiting, FR-25.8), `X-Client-Version` and a request identifier. **Network level:** the device's own IP address (also used for the per-IP rate limit) and transport and TLS handling by Cloudflare | The project's Worker, **running on Cloudflare, our infrastructure provider**. The request transits Cloudflare's network | **By our code: no.** In memory for the request only. Cloudflare's own infrastructure-level handling is governed by its terms; we make no claim about it beyond what we've verified (P1–P3) |
| **Our server → outside parties** | **Nothing derived from any user.** No list operator, and no passive lookup | — | — |
| **Feed operator → our server** | The operator's published list | Our per-source stores | Bounded (plan §4.3) |
| **Our server → feed operator** | An ordinary download request, revealing our egress IP, the timing, and a user-agent | The feed operator | By them; it contains no user data |
| **Our server → user** | The outcome, per-source states, and matches | The user's device | Not persisted by FR-25 |

**The decisive properties, for this check only:**

1. No list operator learns what any user checked, because the hostname is
   checked against copies we already hold.
2. The parts of a link most likely to carry secrets never leave the device on
   this path.

**Scope (owner correction, 2026-11-25).** Every statement in this review is
about FR-25 alone. Other features have their own data flows and consents. The
AI analysis, for example, sends consented text to an AI provider.

**Cloudflare's role.** Cloudflare hosts the Worker and its databases, and every
request transits its network. It's our infrastructure provider (a processor),
not a list operator or a recipient we choose to share data with. What we
promise is limited to what our own code does: no persistence, logging,
caching or telemetry of the hostname. Infrastructure-level behaviour is
verified, not assumed, by P1–P3. Until then, it's described only as "subject to
Cloudflare's terms".

**User lookup data stays separate from source data.** Source indicators, holds
and HMAC key rotation are written only by the sync and review paths. The lookup
path only reads, and nothing user-derived is ever written (spec FR-25.10, plan
I8).

---

## 2. What a hostname can still reveal

**A hostname isn't guaranteed to be non-personal.** It can contain:

| Case | Example | What it reveals |
|---|---|---|
| A personalised subdomain | `dana-cohen.example.com` | A person's name |
| A token embedded as a label | `a83f9c2e.track.example` | A per-recipient identifier, linkable to the sender's records |
| An organisation's internal name | `payroll-hr.internal-corp.example` | The user's employer, or their role |
| The site itself | `clinic-name.co.il` | A sensitive relationship, such as health, debt or legal matters |

Mitigations, none of which is complete:

- The consent shows **the exact hostname** before anything is sent, so the user
  can decline.
- The consent wording says plainly that a site name can include personal
  details ([consent-wording.md](consent-wording.md)).
- On the server, the hostname is held in memory only, is never logged or
  persisted, and reaches the database layer only as HMAC keys (plan §3.2).

**What is not claimed:** that hostnames are anonymous, that they can't be
sensitive, or that HMAC keying is anonymisation.

---

## 3. Relation to FR-24

FR-24 sends the consented **text** to the same Worker under its own consent.
FR-25 is a separate flow with its own paste screen (D9, option B), its own
consent and its own request, and it sends **less**: one hostname. FR-24's
consent can't authorise FR-25, and FR-25's consent mentions no path or
parameter warning, because none is sent.

---

## 4. Minimisation measures

| Measure | Effect |
|---|---|
| **Hostname-only request** (spec FR-25.2–FR-25.4) | Path, query, fragment, userinfo, port and message text never leave the device |
| **Typed client API** (plan §6) | The API client accepts only a `Hostname` value; a raw string can't be sent (AC-05-3) |
| **Server re-validation** | A value that isn't a canonical hostname is refused with a static message, and isn't echoed |
| **One hostname per consent** | With several links, the user chooses one. Others aren't sent |
| Read-only lookup (plan I8) | Nothing about a check persists |
| HMAC-keyed indicators and queries (plan §3.2) | No user-derived plaintext reaches the database layer, as data or as a bound parameter |
| POST body only | The hostname never appears in a URL, so request-path logs can't capture it |
| Request logs limited to `requestId`, duration and error code | As FR-24, under Constitution v2.3.0 |
| Sync logs carry only source facts | Source id, generation, hash, counts, durations, error codes |
| No persistent lookup cache | No KV, cache API or database row keyed by anything user-derived |
| `pending_review` discloses nothing | A held listing's content isn't revealed |
| No passive lookups | No RDAP, CT or DNS query is made about a user's hostname |

---

## 5. Evaluation data

- **Feature 005 collects no new user data.** The corpus comes from public
  advisories and our existing M1/M2a corpora ([evaluation-plan.md](evaluation-plan.md)).
- A future consented user-report pipeline would be **new data collection**, and
  would need its own PRD amendment, consent and privacy review.
- **No external passive lookup** (RDAP, CT, DNS) is permitted on user-derived
  indicators without a separate privacy assessment and approval.
- Corpus items are stored defanged, in restricted storage with a retention
  limit, outside the public repository (D5).

---

## 6. People affected who are not users

**Owners of listed domains.** A listing shown to users affects a third party's
reputation. Mitigations:

- the *"listed by"* vocabulary, with the source named and the listing time shown;
- no promotion of a listing to a parent domain or a sibling;
- quarantine of high-impact additions pending human review (plan §5). This
  doesn't whitelist anything.

**Gap:** no dispute route to the source has been designed yet, because CERT
Polska's correction procedure hasn't been read (P5).

---

## 7. Open items, their resolution, and what each needs

**Proposed split of G3** (needs your confirmation). Some items can only be
verified by testing in a staging account, which needs M2, which needs G3. A
single G3 would be circular. So:

- **G3a — design sign-off**, before M2 and G6. You approve this review's data
  flow, its §2 statement, and the resolution *method* for each item below.
- **G3b — verification sign-off**, before G9. You approve the *evidence* for
  each item.

| # | Item | Resolution | Evidence required | Approval needed | Before |
|---|---|---|---|---|---|
| **P1** | Do any Cloudflare analytics, tracing or D1 insights surfaces record request bodies or bound parameter values? (plan A6) | **Design resolved:** HMAC keying means bound parameters carry no plaintext. **Still to verify:** request bodies. Send a planted canary hostname through staging, then search every enabled analytics, trace, insights and log surface for it | The canary search, with the surfaces listed and the dates | Owner, at G3b | M2 test, then G9 |
| **P2** | Are Workers Logs and traces configured so the intel route emits nothing user-derived? | **Design resolved:** the route logs only `requestId`, duration and error code; tracing is disabled for the route; and a static test forbids logging calls that take request data | The static test passing, plus a staging run showing only allowed fields | Owner, at G3b | M2, then G9 |
| **P3** | Does any Cloudflare product in use log request bodies, such as WAF payload logging or security analytics? | **Method:** an inventory of every product enabled on the zone and account, each checked for body logging. Payload logging stays **off**, and enabling it is a privacy change | The inventory, dated | Owner, at G3b | M2, then G9 |
| **P4** | HMAC key handling and rotation | **Resolved in design** (plan §3.5): the key lives in the Workers secrets store, scoped to the intel databases. Rotation is a re-key generation through normal activation, with dual-version lookups while it's in progress, and the old key is deleted after the rollback horizon | Design approval now; a rotation test in M2 | Owner: design at **G3a**, test at G3b | G3a |
| P5 | A dispute and correction route for owners of listed domains, including CERT Polska's own procedure | Open. Read CERT Polska's published procedure; design a user-facing pointer to it | The procedure cited, plus copy for G5 | Owner | M4 |
| P6 | Consent wording approval | [consent-wording.md](consent-wording.md), revised for hostname-only | — | Owner, at **G5** | M4 |
| P7 | Retention period for source history and tombstones (plan §4.3) | Set from M2 measurement | A proposed period | Owner | M2 |
| P8 | **Legal review** of Israeli privacy law, and of any other jurisdiction where the product would be offered | Open | A written opinion | Owner, with counsel | G9 |
| P9 | **Hostname sensitivity** (§2) | Disclosed in the consent; the exact value is shown; nothing persisted. No claim of non-sensitivity | G5 approval of the wording | Owner, at G5 | M4 |

**Nothing in this table is marked resolved by approval.** "Resolved in design"
means a design exists that answers the item. It isn't approved until you sign
G3a.
