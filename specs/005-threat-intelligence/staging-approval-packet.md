# Feature 005 — owner approval checkpoint (G1, G2a, G3a, G4, G5)

**Prepared:** 2026-11-25, for the project owner; revised after round 6.
**None of the five approvals below has been given.** Each is recorded only
when you give it, in [tasks.md](tasks.md), with its date.

## The checkpoint

**Already decided (round 6):** tr46 approved; security and privacy design
*direction* approved; a 90-day licence review interval; local-first staging; a
local-only test Worker; T541, T545 and T546 as release requirements; INCD
unsent; the G6 condition.

**To approve. Each is one statement, recorded verbatim:**

| # | Gate | The statement you'd give | What it covers | Text in this file |
|---|---|---|---|---|
| 1 | **G1** | "I approve the FR-25 normative text." | Constitution v2.3.0's FR-25 constraint and Logging; spec FR-25.1–FR-25.18, including today's amendments to .2, .4 and .6; both contracts | §2 |
| 2 | **G2a** | "I sign off the Feature 005 security design." | security-review.md S1–S32, the quarantine rules, §6 (findings F1–F8 and their fixes), and the methods for O2–O5 | §3 |
| 3 | **G3a** | "I sign off the Feature 005 privacy design." | privacy-review.md: the data flow, the hostname-sensitivity statement, and the methods for P1–P9 | §4 |
| 4 | **G4 final** | "I give final approval to licence-register entry 1 (CERT Polska), with its evaluationUseLimits, on <date>." | The entry and limits in §5. `reviewDueOn` becomes that date + 90 days | §5 |
| 5 | **G5** | "I approve the FR-25 consent and result text." | consent-wording.md. **Required before any user-facing testing.** Not needed for G6 | §6 |

**Effect:**

- Approvals 1–4, recorded, make **G6 effective**. The licence gate then allows
  `evaluation_sync`.
- A real feed is downloaded only after a **separate** statement:
  *"I authorise real-feed evaluation of CERT Polska."* It's recorded as the
  marker line in tasks.md. Until then, the downloader refuses.
- No approval here authorises production, any hosted resource, user-facing
  testing without G5, or correspondence.

Sections 2–8 below are the quoted texts and conclusions. Sections 9–11 are
background.

---

**Three kinds of approval stay distinct:**

- *design authorisation*, which you have given for local, synthetic work;
- *gate completion*, which this packet asks for;
- *production approval*, which is G8 and G9 and is **not** requested here.

---

## 0. What approving this packet would and would not authorise

**It would authorise**, once G1, G2a, G3a and final G4 are recorded, which
makes G6 effective (G5 isn't part of G6; it's required before any
**user-facing testing**, not before local feed evaluation; corrected at the
owner's instruction, 2026-11-25):

- the **local** staging tasks (T552, T553, T555 locally, T556, T558), on the
  operator machine only;
- evaluation downloads of the CERT Polska Warning List, within
  `evaluationUseLimits` (§5), **once you also give the separate real-feed
  authorisation**.

**It would not authorise:**

- production use, the `/v1/intel/check-url` route, or any UI (M4, G8, G9);
- any **paid** account (decision S-P, §9);
- collecting a real corpus (T522) or any user data;
- contacting INCD or anyone else;
- changes to FR-24.

---

## 1. (Superseded by "The checkpoint" above)

S-I and S-E were decided in round 6: local-first, and a local-only test
Worker. The G6 condition is decided too.

---

## 2. G1 — the normative wording

### 2.1 Constitution v2.3.0, "Threat-intelligence sources (FR-25)", verbatim

> Server-side feed synchronisation IS network-based verification for this purpose, so:
> 1. **Per named source.** The five preconditions apply to EACH source separately. A source MAY be downloaded — even for evaluation only — or synchronised only after its own licence entry, security and privacy coverage, and a recorded owner approval for that use. Approving one source approves no other.
> 2. **No user data in synchronisation.** A sync job MUST transmit nothing derived from any user. The checked hostname MUST NOT be sent to a feed operator or any other outside party, including through a passive lookup (RDAP, DNS, certificate transparency).
> 2a. **Hostname-only transmission.** The client MUST extract and normalise the complete hostname on the device — every subdomain preserved, IDNA applied, never reduced to the registrable domain — and MUST transmit only that hostname. The path, query, fragment, userinfo, port, any other part of the link, and the message MUST NOT be transmitted on this path. "Only the hostname" governs what is taken from the content the user submits. It does not describe the request metadata every call carries (the install token, the client version and a request identifier) or network-level processing (the device's IP address, and transport and TLS handling by the infrastructure provider). That metadata MUST be limited to what the request needs and MUST carry nothing else derived from the submitted content; network-level processing is governed by the privacy review, not by this clause. The consent MUST show the exact hostname to be sent. The server MUST re-validate the hostname and reject any value not in canonical form. Client and server MUST pass the same shared test vectors; a case where they differ MUST be recorded explicitly in those vectors and MUST fail closed (an explicit rejection, never a no-match), and the server's validation MUST NOT be relaxed to remove a difference. No document may claim that a hostname cannot contain personal or sensitive information. Any capability that would transmit more than the hostname, including exact-URL intelligence, requires its own assessment under the five preconditions.
> 3. **Isolation and integrity.** Each source MUST live in its own store. A new generation MUST become visible only through a single atomic activation after validation; a failed, interrupted or concurrent synchronisation MUST NEVER alter the active generation or expose staged data. Generation identifiers MUST NEVER be reused.
> 4. **Licence register.** A source MUST NOT be enabled without an entry naming its terms URL, the governing quotation, the verification date, the owner's approval and a review-due date. A source whose review is overdue MUST be treated as unavailable.
> 5. **Vocabulary.** A finding MUST be recorded as a source-attributed `threat_intelligence_match`, preserving the source's own category verbatim. It MUST NOT be labelled verified, confirmed, malicious or safe, and MUST NOT be combined with FR-24 indicators into a score or level.
> 6. **Granularity.** A listing MUST match only within the scope its source defines. A listed subdomain MUST NEVER be promoted into an accusation against its parent domain or a sibling, and a public suffix MUST NEVER be accepted as an indicator.
> 7. **Source states and outcomes.** Unavailable, stale, incomplete, pending review and checked MUST be reported as distinct conditions; any of stale, incomplete and pending review MAY co-occur and MUST then all be shown. Malformed input, an unsupported hostname, no match and a match MUST be distinct results, and an unsupported hostname MUST NEVER be rendered as no match. Absence from every source MUST NEVER be rendered as safe (Principle IV).
> 8. **Hash-prefix disclosure**, if any future capability uses it, MUST NOT be described as anonymous or irreversible: candidate enumeration and correlation remain possible.
> 9. **Quarantine without whitelisting.** A new listing that falls within a documented high-impact set of official domains MAY be withheld from matching pending human review, under documented matching rules. While it is withheld, a lookup it would affect MUST report that information is pending review, and MUST NEVER report no match. Release and rejection MUST be recorded human decisions; a rejection MUST record its reason. No domain MAY be exempted from listings because it is official, and evidence that a legitimate site has been compromised MUST NOT be suppressed.
> 10. **Ownership evidence.** Records the project has not verified — including every provisional brand-registry entry — MUST NOT be used or presented as evidence of who owns a domain, and MUST NOT populate the high-impact set.
>
> **Logging.** Request logs MUST contain only `requestId`, duration, and error code — never content, full URLs, or secrets (NFR-07). Feed-synchronisation jobs MAY additionally record operational facts about the SOURCE — source id, generation id, content hash, entry and change counts, durations and error codes — and nothing derived from any user. User URLs, user-submitted hostnames, private tokens and message contents MUST NOT appear in any log, analytics event, persistent lookup cache or database record; a lookup path MUST be read-only with respect to persistent storage.

### 2.2 Spec FR-25 requirements, verbatim ([spec.md](spec.md) §3)

| ID | Requirement |
|---|---|
| FR-25.1 | Endpoint `POST /v1/intel/check-url` accepting **one hostname**. `/v1/check-url` is untouched |
| FR-25.2 | **On-device extraction and normalisation** to the WHATWG-canonical host: lowercase; IDNA A-labels (**nontransitional** UTS-46); percent-decoding; one trailing dot removed; **all subdomains preserved**; never reduced to the registrable domain. Performed by **ada 3.4.4**, the engine of the reference runtime that generated the vectors (D11, plan §6.1). An **IP literal** (IPv4 in any form, or IPv6) is classified on the device and **not sent**. A host the device can't normalise reliably is rejected, and nothing is sent |
| FR-25.3 | **Never transmitted:** path, query, fragment, userinfo, port, any other part of the link, or the message. "Only the hostname" refers to the **user-submitted content**. It doesn't describe the request metadata every call carries (`X-Install-Token`, `X-Client-Version`, a request identifier) or network-level processing (the device's IP address; transport and TLS handled by Cloudflare). That metadata carries nothing else derived from the submission. Both are described in privacy-review §1 (clarified at G1, 2026-11-25) |
| FR-25.4 | **Server re-validation, independent of the runtime.** The submitted value must equal its own canonical form under the runtime's WHATWG `URL` **and** its own domain-to-ASCII under an independent UTS #46 implementation (tr46, with the URL Standard's options). If either disagrees, the response is 400, with a static message that never echoes the value. Never a no-match (security review S30; amended 2026-11-25) |
| FR-25.5 | **Agreement through shared vectors.** Client and server both pass every vector in `contracts/hostname-vectors.v2.json`, generated from the server reference. **Documented disagreements:** where the client's engine (ada) and the server's independent check (tr46) differ, the case is recorded explicitly in the contract's `idnaReferenceVectors` (`agree: false`, with the reason). Today that's four RFC 5893 Bidi cases. Each must **fail closed**: the server answers 400 and the client shows `intelRequestRejected`, never a no-match. Server validation is **never relaxed** to remove a disagreement, and an unrecorded one fails the generator and the tests (clarified at G1, 2026-11-25) |
| FR-25.6 | **Distinct outcomes:** *malformed*, *unsupported scheme*, *IP address* and *not processable* (client, nothing sent); *bad request* (server, 400); *no source configured* (server, 503; added 2026-11-25, F1); *unsupported* (200, `outcome: unsupported` with a reason); *checked* with matches; *checked* with no match. **Unsupported, 400 and 503 are never rendered as a no-match.** A `checked` response always lists at least one source |
| FR-25.7 | Separate single-use consent ([consent-wording.md](consent-wording.md)) showing the exact hostname; FR-24's consent can't authorise it |
| FR-25.8 | Own rate-limit bucket: 30 per 10 min per install token, 180 per hour per IP, `urlintel:` prefix |
| FR-25.9 | The lookup runs on our server against synchronised copies. **The hostname is never sent outside our infrastructure** |
| FR-25.10 | The lookup path is **read-only**: no log, cache, audit row or analytics event containing the hostname |
| FR-25.11 | Findings are `threat_intelligence_match` items (§4). No risk level, score, "verified", "malicious" or "safe" |
| FR-25.12 | Matching follows each source's own granularity, upward only, stopping at the registrable domain (§5) |
| FR-25.13 | Every enabled source is reported with its state and conditions (§6); one source's failure never fails the response |
| FR-25.14 | **Quarantine:** a new listing in the high-impact set is withheld for human review; while pending, an affected lookup reports `pending_review` uncertainty (§7) |
| FR-25.15 | No source is consulted unless its licence entry is current and owner-approved |
| FR-25.16 | Hidden from every surface before G9 |
| FR-25.17 | No AI key required; no AI-provider cost booked |
| FR-25.18 | Provisional brand-registry records are **never** shown or used as ownership evidence |

The other G1 documents are the PRD amendment, the plan, the tasks, both
contracts, corpus-protocol.md and provenance-graph.md. Their decisions are
summarised in [tasks.md](tasks.md) under "Decisions".

### 2.3 Normative changes since your last review (2026-11-25, round 4)

1. **FR-25.4:** the server also requires agreement with tr46. The contract gives
   the exact options.
2. **FR-25.6:** a new **503** outcome ("no source configured"). A `checked`
   response is never empty.
3. **FR-25.2:** "the server's own WHATWG engine" became "the engine of the
   reference runtime". Local workerd's `URL` was found not to behave like ada.
4. **Contract** `intel-check-url.openapi.yaml`: the 503 response,
   `sources.minItems: 1`, and the tr46 rule in the hostname description.
5. **Vectors:** `hostname-vectors-2.1`. That's 102 client, 63 server-only and 31
   IDNA reference vectors (it was 69 and 39). Every earlier expectation is
   unchanged. One new client vector now gives a server 400: a Hebrew label
   that starts with a digit (§3.2).
6. **Plan:** the F3 gate rule, the F4 timestamp bound, `hold_decisions`, A13
   (false locally) and A15 (new).

---

## 3. G2a — security conclusions

### 3.1 Design

The threat model is S1–S32 in [security-review.md](security-review.md) §2:
feed tampering, truncation, replay, poisoning in both directions, targeted
false accusations, public-suffix listings, granularity promotion, malformed
feeds, injection, concurrent writers, partial exposure, exhaustion, endpoint
abuse, disclosure, key exposure, cascade, over-trust, licence breach, supply
chain, smuggling, canonicalisation divergence, homographs, quarantine misuse,
unauthorised review, hold flooding, ownership spoofing, native code, exposed
tooling, alert leaks, runtime IDNA leniency, a feed-set clock, and audit loss.

Quarantine is decided (§3 there): `gov.il`, `idf.il` and `muni.il`; a 72-hour
escalation that never decides; the owner as the only reviewer; source-side
alerts; operator-only tooling with no public route.

### 3.2 The server-side hostname discrepancy (your instruction 1): resolved

- **Finding:** local workerd's `URL` validates no `xn--` label at all. Every one
  of the contract's 19 malformed A-labels comes back as a canonical host,
  `xn--zz.com` included.
- **Fix:** the server also requires agreement with **tr46 7.0.0**. That's the
  UTS #46 implementation behind whatwg-url, the URL Standard's reference
  implementation, maintained by jsdom. It's MIT-licensed, its only dependency
  is punycode.js, it's pinned exactly, and `npm audit` reports 0
  vulnerabilities. **No Punycode or IDNA code was written.**
- **Under workerd:** the server's answers now match the contract on every
  vector, with **zero mismatches**.
- **Cost:** about 246 KB minified (63 KB gzipped) added to a 401 KB gzipped
  Worker, about 12 ms of one-off module load, and about 15 µs per check (Node,
  local).
- **Client/server disagreements found, all failing closed:** ada 3.4.4 accepts
  four RFC 5893 Bidi violations that tr46, correctly per the URL Standard,
  refuses. Examples are `1א.co.il` and `aא.com`. A device can send one of
  these and get a 400. The user sees "couldn't check" (`intelRequestRejected`),
  never "not listed". The contract lists them, and any new disagreement fails
  the build until it's reviewed.
- **Regression tests added:**
  - 33 new client vectors: 8 malformed A-labels, 15 Unicode edge cases and 10
    deceptive label or authority boundaries;
  - 24 new server-only vectors, 13 of them decodable but invalid A-labels;
  - 31 ada/tr46 reference cross-checks;
  - a simulated permissive runtime. A mutation run confirmed these tests fail
    without the check.

### 3.3 Native Android dependency (your instruction 2)

| Area | Conclusion |
|---|---|
| Licence | Apache-2.0 OR MIT; **MIT elected**. The notice is registered in the app's `LicenseRegistry`, verbatim, with a test. The upstream release has no `NOTICE` file. **Open for you:** the app has **no licences screen** at all, an app-wide gap that also covers Flutter's own licences. And whether ada's Unicode-derived tables need the Unicode License v3 notice needs a licence check before release |
| Integrity | The official v3.4.4 release, with a SHA-256 for every file, checked by a test |
| Reproducible build | Byte-identical across clean rebuilds for all three ABIs. arm64 is byte-identical from a different checkout path too. No absolute path in the binaries (`-ffile-prefix-map`). A second machine isn't yet shown |
| Memory safety at FFI | Signatures match `ada_c.h` exactly. The input is a length-delimited copy. Both buffers are freed in a `finally`. Host bytes are copied before they're freed, and a non-ASCII or NUL host fails closed. Exports are reduced from about 850 symbols to the **5** bound functions. Full RELRO, `BIND_NOW`, stack protector and `_FORTIFY_SOURCE=2` are on |
| ABIs | arm64-v8a, armeabi-v7a and x86_64 are built, with a correct ELF class and machine and 16 KB-aligned LOAD segments. `NEEDED` is only libc, libm and libdl |
| **Not established** | **Execution on arm64-v8a and armeabi-v7a.** Only the x86_64 emulator has run the library. A physical arm64 device run is required (**T541**, owner-run) |
| Updates | The procedure is in `third_party/ada/README.md`: official zip, hashes, exports check, regenerate the vectors with the matching Node, then emulator **and** physical-device runs. Check advisories at every milestone |

### 3.4 Implementation review (your instruction 3)

I read the code itself, wrote a failing test for each suspected defect, then
fixed it. The details are in security-review §6.

- **F1 (High):** with no source configured, a lookup answered `checked` with no
  sources and no matches, which is a vacuous no-match. It now returns 503.
- **F2 (Medium):** a rollback deleted the owner's recorded review decisions. An
  append-only audit table now keeps them.
- **F3 (High):** an unconfirmed mass delisting could be absorbed into the next
  generation, which then read as "complete" while every removed host gave a
  silent no-match. The delisting flag is now carried forward until confirmed.
- **F4 (Medium):** one far-future `published-at` could freeze the source. A
  timestamp more than 1 hour ahead now fails the fetch.
- **F5 (High):** a keyring missing the store's key version, or a rollback past
  a re-key, gave every lookup a silent no-match. The source now reports
  unavailable, and a rollback restores the key version.
- **F6–F8 (hardening):** quarantine is now a namespace subtree test; a
  `Hostname` prints redacted; the native library exports only the five bound
  functions.

Reviewed with no defect found: generation isolation, locking and fencing,
atomic activation, rollback, re-key, licence enforcement, and fail-closed
states.

**Can a user-derived hostname reach storage, logs, analytics or caches?** No,
on the evidence available locally:

- the lookup path issues SELECT statements only and binds HMAC values only;
- it has no console or alert import (static tests);
- a planted-hostname sweep of every table finds nothing;
- the client intel code has no logging, storage or cache calls.

Cloudflare's own surfaces still need verifying in staging (P1–P3).

Residual risks, not defects: gradual sub-threshold changes; a feed that never
repeats can't confirm a change; a re-key resets the confirmation count. They're
recorded for T553 and G7.

### 3.5 What G2b will need (not requested now)

- O2–O5 with staging evidence (T551): D1 behaviour A1–A5 and A11 on production
  D1, separate scripts, and the thresholds;
- the T541 device run;
- the recorded production-workerd behaviour.

---

## 4. G3a — privacy conclusions

- **Data flow:**
  - one canonical hostname, a `requestId` and the client version go to our
    Worker on Cloudflare;
  - **nothing user-derived** reaches any list operator or outside party;
  - no passive lookups are made;
  - the path, query, fragment, userinfo, port and message never leave the
    device;
  - IP addresses are decided on the device and never sent.
- **Not claimed:** that hostnames are anonymous or non-sensitive. The consent
  says a site name can contain personal details (P9).
- **Cloudflare** is named as our infrastructure provider, a processor. Promises
  cover only our own code. Infrastructure behaviour is "subject to Cloudflare's
  terms" until P1–P3 are verified.
- **Separation:** user lookups are read-only. Source indicators, holds, the
  `hold_decisions` audit and HMAC rotation are written only by the sync and
  review paths. The new audit table holds source-side values only.

| Item | Status |
|---|---|
| P1 Analytics, traces and D1 insights | Design: HMAC values only, as parameters. **Needs staging:** a canary search (T554) |
| P2 Logs and traces configuration | Static tests pass locally. **Needs staging:** a run showing only the allowed fields (T554) |
| P3 Product inventory, payload logging off | **Needs staging:** the inventory (T554) |
| P4 Key rotation | Design and local tests pass, including the F5 fix. **Needs staging:** a rotation run (T555) |
| P5 Dispute route | Open (M4) |
| P6 Consent | G5 (§6) |
| P7 Retention period | Set from T553 measurement |
| P8 Legal review | Open; with counsel, before G9 |
| P9 Hostname sensitivity | Disclosed in the consent |

---

## 5. G4 — CERT Polska licence entry, proposed for final approval

From [licence-register.md](licence-register.md), entry 1. **Re-verified at
source on 2026-11-25, with no change found.** Documentation pages only; no
list file was requested.

| Field | Value |
|---|---|
| Source | CERT Polska Warning List (NASK-PIB) · `cert-pl-warning-list` |
| Terms | https://cert.pl/en/warning-list/ ("Data usage policy"); Polish original https://cert.pl/lista-ostrzezen/ |
| Commercial use | *"may be used by any user for any purpose, including commercial purposes"* |
| Attribution | *"Attribution of the data source is not required."* Where a source is named, it *"must not imply any cooperation, partnership, endorsement, certification or support"*. *"Users are not entitled to use the names, designations, logos or other visual identifiers of NASK-PIB"* (the sentence goes on to qualify this). That's why we have `intelConsentNotAffiliated` and use no logo |
| Warranty | *"without any representation or warranty as to its completeness, accuracy or the malicious nature of the domains"*. Use is at the user's own risk; NASK-PIB accepts no liability (paraphrased) |
| Not stated | Any redistribution restriction, rate limit or user registration |
| Semantics | Domains; *"subdomains of domains present on the List should be also blocked"*, but not the parent. That's `domain_and_subdomains`, matching the spec's upward-only rule |
| Refresh / retention | *"every 5 minutes"* / *"6 months"* |
| Formats (from the page, not followed) | `/domains/v2/domains.{txt,csv,json,xml}` and others, at `hole.cert.pl`. The page mentions no v1. The earlier "v1 deprecated" note is corrected |
| Per-entry listing time (A8) | **Unknown.** The published specification PDF couldn't be read as text. Settled in T552 |
| Coverage | Built for Polish users. Israeli coverage is unknown and likely limited; the evaluation measures it |
| **`evaluationUseLimits` (for your approval)** | Staging only. At most one download per 5 minutes, and by default one per 30 minutes during evaluation. Downloaded copies are never redistributed or published. No user data in any request. The copy is deleted at the end of evaluation unless production use is approved |
| **`reviewDueOn` (for your approval)** | Approval date + 90 days |
| `g4LicenceApproval` | **In principle**, until you record final approval |
| Production | Not requested. That's G8/G9 |

---

## 6. G5 — consent screen, final bilingual text (verbatim)

The full set of strings (the entry, paste screen, device-decided results,
choosing a link, results, states and failures) is in
[consent-wording.md](consent-wording.md). The consent screen:

| Key | עברית | English |
|---|---|---|
| `intelConsentTitle` | בדיקה מול רשימות איומים | Check against threat lists |
| `intelConsentHeading` | שם האתר שיישלח | The site name that will be sent |
| *(preview)* | The exact `hostname` value: read-only, LTR, monospaced, bidi-isolated | |
| `intelConsentUnicodeForm` | באותיות המקוריות: {unicode} | In its original letters: {unicode} |
| `intelConsentIdnNote` | שם האתר כולל תווים שאינם אותיות לטיניות, ולכן הוא נשלח בצורה המקודדת שלמעלה. אתרי התחזות משתמשים לעיתים באותיות דומות ממערכות כתב אחרות. | This site name contains characters that aren't Latin letters, so it's sent in the encoded form above. Impersonation sites sometimes use look-alike letters from other alphabets. |
| `intelConsentOnlyHost` | בבדיקה הזאת יישלח לשרת של PhishGuard רק שם האתר. שאר הקישור — הנתיב, הפרמטרים וכל מה שבא אחרי שם האתר — וגם ההודעה עצמה, יישארו במכשיר שלכם. | In this check, only the site name is sent to PhishGuard's server. The rest of the link — the path, the parameters and everything after the site name — and the message itself stay on your device. |
| `intelConsentPathLimitation` | מכיוון שנשלח רק שם האתר, הבדיקה אינה יכולה לזהות איום שנמצא רק בעמוד מסוים באתר שאנשים רבים משתמשים בו, כמו שירות אחסון או טפסים משותף. | Because only the site name is sent, the check can't identify a threat that's only on one page of a site many people use, such as a shared hosting or forms service. |
| `intelConsentHostSensitive` | גם שם אתר יכול לכלול פרטים אישיים, למשל שם או קוד מזהה בתחילתו. בדקו את שם האתר שלמעלה לפני האישור. | A site name can itself contain personal details, such as a name or an identifying code at its start. Check the site name above before you confirm. |
| `intelConsentSources` | הרשימות שייבדקו: {sources}. | Lists that will be checked: {sources}. |
| `intelConsentNoListOperators` | בבדיקה הזאת שם האתר לא יישלח למפעילי הרשימות. הקוד שלנו אינו שומר אותו ואינו רושם אותו ביומנים. | In this check, the site name isn't sent to the lists' operators. Our code doesn't store it or write it to logs. |
| `intelConsentInfrastructure` | השרת של PhishGuard פועל על Cloudflare, ספקית התשתית שלנו, ולכן שם האתר עובר דרך המערכות שלה בדרך לשרת. העיבוד שם כפוף לתנאים של Cloudflare. | PhishGuard's server runs on Cloudflare, our infrastructure provider, so the site name passes through Cloudflare's systems on its way to our server. Processing there is subject to Cloudflare's terms. |
| `intelConsentMeaning` | הופעה ברשימה פירושה שמקור חיצוני רשם את האתר — זו אינה הוכחה שהאתר זדוני. היעדר הופעה אינו אומר שהאתר בטוח: אתרים חדשים לרוב עדיין אינם רשומים. הרשימות עשויות להיות לא עדכניות או חלקיות, ואם כך נציין זאת. | Appearing on a list means an outside source has listed the site — it isn't proof that the site is malicious. Not appearing doesn't mean the site is safe: new sites often aren't listed yet. The lists may be out of date or partial, and if so we'll say so. |
| `intelConsentNotAffiliated` | מפרסמי הרשימות אינם קשורים ל־PhishGuard ואינם ממליצים עליה. | The lists' publishers aren't affiliated with PhishGuard and don't endorse it. |
| `intelConsentNoAi` | הבדיקה הזאת אינה משתמשת ב־AI. | This check doesn't use AI. |
| `intelConsentNothingSentYet` | שום דבר לא נשלח עד שתאשרו. | Nothing is sent until you confirm. |
| `intelConsentConfirm` | אישור ושליחת שם האתר לבדיקה | Confirm and send the site name for checking |
| `intelConsentCancel` | חזרה בלי לשלוח | Go back without sending |

**Changed since your direction approval:** no string. Two notes were
corrected:

- a 400 *can* now reach a correct client, through the four Bidi cases (§3.2),
  and is shown as `intelRequestRejected`;
- a 503 is shown as `intelFailureNoFindings`.

---

## 7. G6 — effective condition (decided, round 6)

The D6 evaluation-download authorisation for CERT Polska becomes **effective**
on the date when G1, G2a, G3a and final G4 are all explicitly approved and
recorded. Real-feed evaluation also needs your separate authorisation (the
checkpoint above).

It is limited to:

- the staging environment;
- `evaluationUseLimits`;
- tasks T550–T558.

G5 isn't needed for downloads, because no user sees anything before M4. It
**is** required before any user-facing testing.

---

## 8. Verification: what is done, and what needs staging

| Property | Verified locally (2026-11-25) | Needs staging |
|---|---|---|
| Hostname contract: client | x86_64 emulator, all 102 client and 31 IDNA vectors | **arm64 physical device (T541)** |
| Hostname contract: server | Node and local workerd, zero mismatches | Production workerd's own `URL`, recorded (T551) |
| D1 assumptions A1, A2, A11 | node:sqlite adapter and miniflare D1 | Production D1 (T551) |
| A3, A4 (snapshot, serialisation) | Adapter only | Production D1 (T551) |
| Integrity scenarios I1–I9, a kill at every boundary, retries, rollback then sync | Node, plus local D1 flows | Re-run against production D1 (T551) |
| Quarantine and its deadline | Node, plus local D1 | With the operator CLI (T556) |
| Key rotation P4 | Node | Staging run (T555) |
| No user data in logs, analytics or caches | Static tests and a table sweep | Canary search across Cloudflare surfaces (T554) |
| Licence gate | Refuses every real use today | Effective only after G4 and G6 |
| Feed format, size, churn, listing times (A8, A10) | **Not possible:** no download is authorised | T552 |
| Cost and thresholds R, A, K, ε, floor, horizon | Model only (§9) | T553 |
| Reproducible native build | One machine, two paths | Release pipeline, second machine |

---

## 9. Staging infrastructure (background)

**Decided: local-first (option L), at $0.** The environment is prepared on
synthetic data, and the measurements and free-plan projection are in
[local-staging.md](local-staging.md) §2–§3. They're local, and they replace
the estimates in §9.2 below. Options F and P are not authorised. No cloud
resource has been created.

### 9.1 Facts used

From Cloudflare's documentation, read 2026-11-25, with pages modified
2026-10-30 to 2026-11-20.

**Workers Free:**

- 100,000 requests a day;
- **10 ms CPU per invocation, including cron**;
- 5 cron triggers per account;
- 1 s startup;
- 128 MB per isolate.

**D1 Free:**

- 5 million rows read and 100,000 rows written a day;
- 5 GB in total, and 500 MB per database;
- 10 databases;
- 100 bound parameters per query;
- 50 queries per invocation;
- **every index update counts as an extra row written**.

**Workers Paid:**

- **$5 a month minimum**, with 10M requests and 30M CPU-ms included;
- D1: 25 billion rows read and 50 million rows written a month included, and
  5 GB;
- cron CPU up to 5 or 15 minutes.

**Wrangler** can run a Worker **locally** with a D1 binding set to
`remote: true`. The code executes on the operator's machine, while the data
and the D1 charges are Cloudflare's.

### 9.2 Load model

These are estimates from the schema, not measurements. T553 replaces them.

**Rows written per operation:**

- **Indicator insert:** about 6 rows (the table, its primary-key index and four
  secondary indexes).
- **Observation:** about 2 rows.
- **Initial sync, or a re-key:** about **8 rows per entry**.
- **Removal:** about 2 rows.
- **Sync with unchanged content:** about 4 rows (lease, heartbeat, release).

**Rows read:** a sync whose content changed reads about **N rows** (N =
visible entries) to compute the diff.

| List size N (unknown until T552) | Initial-sync writes | Fits Free's 100k writes a day? | Changed-sync reads at 1 sync per 30 min | Fits Free's 5M reads a day? | Storage (≈700 B per entry) |
|---|---|---|---|---|---|
| 10,000 | ≈ 80,000 | Yes | ≈ 0.5M a day | Yes | ≈ 7 MB |
| 50,000 | ≈ 400,000 | **No**: one initial sync can't finish in a day | ≈ 2.4M a day | Yes | ≈ 35 MB |
| 150,000 | ≈ 1.2M | **No** | ≈ 7.2M a day | **No** | ≈ 105 MB |

**CPU is the decisive constraint.** A sync parses, validates (with tr46, about
15 µs per entry) and HMACs every entry. **A real list can't sync inside Free's
10 ms per invocation, cron included.** Lookups should fit within 10 ms; T553
measures this.

### 9.3 Options

| Option | What runs where | Cost | Verifies | Doesn't verify |
|---|---|---|---|---|
| **L — local only** (recommended first) | Everything on the operator's machine: `wrangler dev` with a persisted local D1, and the sync triggered locally (`/__scheduled`) | **$0** | Feed format, size, churn and listing times (T552); CPU and rows per sync and per lookup (T553); thresholds; the operator CLI (T556); a local rotation | Production workerd or D1 (T551), and Cloudflare's logging surfaces (T554) |
| **F — Cloudflare Free account, plus a local sync** (recommended second) | A staging lookup Worker on `workers.dev` (decision S-E), one D1 database for the source, the HMAC key as a Workers secret. **The sync runs locally against the remote D1** (`remote: true`), so the 10 ms limit doesn't apply to it | **$0**, within the quotas above. Workable only if N ≤ about 12,000 (initial sync) and reads stay under 5M a day | T551 on production D1 and workerd; T554 canary and inventory on a real account; T555 rotation | A Cloudflare-hosted cron sync (T558 runs locally instead) |
| **P — Workers Paid** (only if T553 shows L and F can't carry the real list) | The same as F, plus a Cloudflare cron sync | **$5 a month**. Staging volumes fit within the included amounts; T553 confirms this | Everything F does, plus a hosted cron | — |

**Requirements, all options:**

- **No custom domain or zone.** So there's no WAF, and no payload logging to
  configure; the P3 inventory becomes short.
- Workers Logs off for the staging lookup script, or limited to `requestId`,
  duration and error code.
- A staging-only HMAC key.
- A separate Worker script name, never in the production `wrangler.toml`.
- No rate-limiter Durable Objects for staging lookups; they're synthetic only.

**You create the accounts.** I create no account, paid or free.

---

## 10. T550–T558, ready to run

The runbook is in [tasks.md](tasks.md), M2-S, and the real-feed procedure is
in [local-staging.md](local-staging.md) §4.

- **Local-first, after G6 and the real-feed authorisation:** T552, T553, T556,
  T558, and a local T555.
- **Not authorised:** the hosted tasks T550, T551 and T554.
- **T557** runs independently, from documents only.

---

## 11. Outside this packet, still open

- **T541:** a physical arm64 device run, by you (a release requirement).
- **T522:** real corpus collection, which needs its own authorisation. The
  work package is ready (corpus-protocol §8.1).
- **P8:** legal review.
- **T545**, the licences screen, and **T546**, the Unicode notice: release
  requirements.
- **G2b and G3b need hosted evidence** (T551, T554), which local-first doesn't
  provide.
- **T442 and T443:** pending.
- **T590 and Official Reference Verification:** future research.
- **INCD inquiry:** unsent.
- **FR-24:** unchanged.
