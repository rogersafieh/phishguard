# Feature 005 — security review (for gate G2)

**Status:** on 2026-11-24 the owner approved O1 (quarantine) in principle. On
2026-11-25 the owner approved the G2a/G2b split and **decided the open
quarantine design items** (§3). **Neither G2a sign-off of this document nor G2b
verification is recorded.** Local implementation on synthetic data is
authorised. That's a design authorisation, not a security approval for
production.
**Scope:** feed synchronisation, the per-source stores, quarantine and review,
the `/v1/intel/check-url` endpoint, and the hidden client flow. FR-24 is out of
scope, except as a boundary that must not move.

---

## 1. Assets and trust boundaries

| Asset | Why it matters |
|---|---|
| The user's pasted text and link | Stays on the device. Only the hostname is sent ([privacy-review.md](privacy-review.md)) |
| The transmitted hostname | May itself be identifying (privacy-review §2) |
| The active generation of each source | What users are told. Corrupting it means false accusations or false reassurance |
| Pending holds and review decisions | Decide whether an accusation against an official site is shown |
| Third-party reputations | A wrong listing shown as fact harms an innocent domain owner |
| The HMAC key | Lets its holder test candidate values against the stores |
| Hosting quota and budget | An abuse target, even with no AI cost |

| Boundary | Trust |
|---|---|
| Feed operator → sync job | **Untrusted input.** HTTPS authenticates the host, not the correctness of the content |
| Client → endpoint | Untrusted, as for FR-24. A modified client can send anything |
| Owner → review action | Trusted, authenticated, audited |
| Sync job ↔ store | Trusted code, but concurrent and interruptible |
| Store → lookup | Trusted only for what the active generation and pending holds say |

---

## 2. Threats and mitigations

| # | Threat | Mitigation | Evidence (planned test) |
|---|---|---|---|
| S1 | **Feed tampering in transit** | HTTPS only; a fixed hostname per source descriptor; **no cross-host redirects**; a content hash recorded per generation | A redirect to another host → `failed` |
| S2 | **A truncated or corrupt download activates** | Structural gates: status, `Content-Length` against bytes, compression integrity, format, parse-error rate (plan §4.7) | Truncated fixtures → `failed`, active untouched |
| S3 | **Replay of old content** (a stale mirror, a compromised CDN) | Refuse a source timestamp older than the active one; record rolled-back hashes in `rejected_content` | A replayed file → refused |
| S4 | **Poisoning: a mass addition** | Additions above A%, or above the 24 h window limit, are withheld (`removals_only`), the source is flagged incomplete, and the owner is alerted. They apply only after persistence over K counted observations **plus** JSON corroboration (active and newly inserted), or an operator acceptance; high-impact entries still become holds (plan §4.7.3, F10, F11) | A sudden +60% fixture → additions withheld; a frozen source repeating the file never confirms them |
| S5 | **Poisoning: a targeted false accusation of an important official site** | **Quarantine** (plan §5): a new listing in the high-impact set becomes a pending hold. Affected lookups report `pending_review`, never a no-match. Release or rejection is a recorded human decision. No whitelisting | A fixture listing a `gov.il` host → held; lookup → `pending_review`; owner release → match shown |
| S6 | **A public suffix or hosting root is listed** (`github.io`, `co.il`) | Rejected at ingestion; such an entry would otherwise accuse every tenant | Fixture → entry rejected, generation still valid |
| S7 | **Granularity promotion** | Upward-only candidate keys stopping at the registrable domain; never a parent or sibling (spec §5) | A matrix of listing × host cases |
| S8 | **Malformed feed content** (control characters, bidi, over-long lines, odd Unicode) | A strict parser; every entry must be a canonical hostname under the server rules of `hostname-vectors.v2.json`; rejection rather than repair | Fuzzed fixtures |
| S9 | **SQL injection via the feed or the request** | Bound parameters only; no string-built SQL; indicators matched by HMAC | Static check: no template-literal SQL |
| S10 | **Concurrent or stale-lease writers** | Lease CAS plus fencing on every write (plan I5) | The stolen-lease test |
| S11 | **A partial update is exposed** | Staged data is invisible by construction; one-transaction CAS activation (plan I1–I4) | The kill-at-every-chunk test |
| S12 | **Resource exhaustion** (a huge file, runaway growth) | Per-source byte, entry and line caps; streaming parse; bounded GC; storage watermarks | Oversized fixtures |
| S13 | **Endpoint abuse** | Its own rate-limit bucket; a strict schema with `additionalProperties: false`; hostname ≤ 255 characters; validation before the limiters, as in FR-24 | Bucket tests, mirroring FR-24's |
| S14 | **Information disclosure through the lookup** | A read-only path (I8); no logging of input; HMAC-keyed queries; 400 messages never echo the value; `pending_review` discloses nothing about the hold | A planted-hostname sweep across logs, analytics and rows |
| S15 | **HMAC key exposure** | Workers secrets store only; per environment; rotation by a re-key generation (plan §3.5) | The key is absent from code, logs and responses; the rotation test |
| S16 | **One source's failure cascades** | One database per source; a per-source timeout; a failure makes that source `unavailable` only | Fault one source; the others are unaffected |
| S17 | **Over-trusting a listing** | `threat_intelligence_match` vocabulary; source category verbatim; *"listed by"* copy | A vocabulary test, like FR-24's no-risk-words test |
| S18 | **Licence breach** | Licence register plus a build gate; an overdue review makes a source unavailable | The build refuses an unregistered source |
| S19 | **Supply chain** | Hand-written, tested parsers for feeds. **One new server runtime dependency, added 2026-11-25 for S30: `tr46` 7.0.0**, pinned exactly (MIT; the jsdom project; its only dependency is `punycode` 2.3.1, MIT). `npm audit --omit=dev` reported 0 vulnerabilities on 2026-11-25. On the client, D11 vendors **ada 3.4.4** (S27). No pub.dev package is added; `package:ffi` was already a transitive dependency | The dependency diff, reviewed at each milestone; a test pins tr46's version to the contract's `referenceTr46Version` |
| **S20** | **Smuggling more than a hostname** — a modified client puts a path, query, userinfo, port, percent-escape or message text in the `hostname` field | The server requires the value to **equal its own canonical form**. Any `/ ? # @ \ %`, whitespace, a colon outside an IPv6 literal, a trailing dot, uppercase or Unicode is a 400, and the value is never echoed or logged | Every `serverOnlyVectors` entry; a fuzzed-field test |
| **S21** | **Client and server canonicalisation diverge** (IDNA versions, mapping, fullwidth forms) — a host the user saw is not the host checked | Both run the same vectors (plan §6, A12, A13); the server refuses non-canonical input rather than re-canonicalising it, so a divergent client fails loudly, never silently | The vector suites in CI; a deliberate divergence → 400. **Resolved 2026-11-25 by S30.** Local workerd 1.20260815.1 accepted `xn--zz.com`, and further investigation found it accepts **every** malformed A-label in the contract (19 cases). The server no longer relies on the runtime for this: with the tr46 check, workerd gives the contract's answer on every vector. Production workerd's own behaviour is still recorded in staging (T551) |
| **S30** | **The runtime's `URL` is more permissive than the URL Standard.** A modified client or a direct API call submits an invalid A-label that the runtime treats as canonical | `validateHostname` also requires the value to equal its own domain-to-ASCII under **tr46** (UTS #46 with the URL Standard's options). Both must agree, so if either refuses, the value is a 400, never a no-match. No Punycode or IDNA code is written in this project (D11). Where ada 3.4.4 (the client) is more permissive than tr46 (four Bidi cases), the server refuses, so the client shows an explicit failure | `hostname.test.ts`: the reference vectors re-derived from ada and tr46; every disagreement fails closed; a simulated permissive `URL` still refuses all malformed A-labels (a mutation run showed the tests fail without the check). `intel.spec.ts`: zero mismatches under workerd, with workerd's own `URL` behaviour recorded for T551 |
| **S22** | **Homograph and mixed-script hostnames** | The value is the A-label form. The consent shows it, with its Unicode form only as a secondary line. Feed entries and candidates are compared as A-labels only | The Cyrillic-homograph vector |
| **S23** | **Quarantine misuse to bury an accusation** — a hold left unreviewed indefinitely | An overdue hold stays `pending_review` and never lapses (I9); age alerts; rejection needs a recorded reason; no automatic decision path exists | An ageing test: past the limit, still pending, alert fired |
| **S24** | **Unauthorised review decisions** | Release and reject are owner-only actions, authenticated separately from the app's install tokens, audited in `intel_control` with identity and time. No public endpoint can decide a hold | An unauthenticated decision → refused; the audit row is written on success |
| **S25** | **Hold flooding** — a feed that lists many official hosts at once, to exhaust the reviewer | Holds count toward the A% mass-addition gate; past a hold-count threshold, the generation goes `removals_only` with the owner alerted | A fixture with many restricted-zone additions → `removals_only` |
| **S26** | **Ownership spoofing via the registry** — a provisional registry record used to quarantine, or vouch for, a domain | Provisional records never populate the high-impact set and are never shown as ownership evidence (FR-25.18) | A static test: the intel module doesn't import the brand registry |
| **S27** | **Native code on the device** (vendored ada) — memory-safety bugs, or a tampered copy | Vendored at an exact release, **v3.4.4**, from the project's official GitHub release, with the SHA-256 of every file recorded in `third_party/ada/README.md` and checked by a test. Compiled from source by the NDK; no prebuilt binary. ada is fuzzed upstream (OSS-Fuzz) and runs in Node. The FFI boundary passes only a length-delimited UTF-8 buffer, and every `ada_url` is freed in a `finally`. **Reviewed 2026-11-25:** the library exports exactly the five bound functions (a version script); full RELRO, `BIND_NOW`, stack protector, `_FORTIFY_SOURCE=2`, 16 KB pages; a non-ASCII host fails closed; the build is reproducible byte-for-byte, including from another checkout path | The hash test; the export-list test; the device vector, IDNA and hostile-input tests. **Not established: execution on arm64-v8a or armeabi-v7a.** Only x86_64 has run; a physical arm64 device run is required (T541) |
| **S28** | **Review tooling exposed on the internet** | **No administration route exists in the Worker** (owner decision, 2026-11-25). Decisions are made by local operator tooling using the operator's own Cloudflare credentials, and the reviewer allow-list contains only the owner | A static test: the router registers no intel review route; a decision by an unlisted reviewer → refused |
| **S29** | **An alert leaks user data** | The `AdminAlert` type carries only source-side fields; the lookup module can't import the alert sink | Static tests on imports and the alert type |
| **S31** | **A feed sets its own clock** — a far-future `published-at` freezes the source through the replay check (S3) | A timestamp more than 1 hour ahead of our clock fails the fetch (F4) | `security_review.test.ts` F4 |
| **S32** | **Audit loss** — a revert erases a recorded human decision | Append-only `hold_decisions`, outside generation versioning (F2) | `security_review.test.ts` F2; on local D1 in `intel.spec.ts` |

---

## 3. O1 — quarantine: approved in principle, with conditions

**Recorded on 2026-11-24:** the owner approved quarantine of suspicious new
listings affecting important official domains, *"subject to documented matching
rules and human review."* The owner's conditions, and where each is met:

| Condition | Met by |
|---|---|
| Documented matching rules | plan §5.1 (the high-impact set) and §5.2 (what a hold does) |
| Human review | plan §5.3; S24 |
| No automatic whitelisting | plan §5.3; Constitution v2.3.0 constraint item 9 |
| No suppression of evidence about compromised legitimate sites | A release shows the listing like any other match; only a recorded rejection excludes it |
| Quarantined records never silently become negative findings | `pending_review` (spec §6, I9, S23) |
| Report the uncertainty | `pending_review` copy ([consent-wording.md](consent-wording.md) §6) |
| No provisional registry records as ownership evidence | plan §5.1; S26 |

**Decided on 2026-11-25** (plan §5.4):

- **Zones:** `gov.il`, `idf.il` and `muni.il`, verified; the `.ישראל`
  equivalents are held back until verified.
- **Deadline:** 72 hours. Expiry escalates and never decides.
- **Reviewers:** the owner only.
- **Alerts:** local administrative records, source-side only.
- **Tooling:** operator-only and authenticated, with no public endpoint.

**Still open:** verifying the `.ישראל` definitions (T557). **None of this is
G2a sign-off.**

---

## 4. Proposed split of G2, and open items

**G2 can't be completed in one step without a circular dependency**: O2–O5 need
M2 tests in staging, and M2 needs G2. The proposed split, which needs your
confirmation:

- **G2a — design sign-off**, before M2 and G6: the threat model (§2), the
  quarantine rules (§3, with plan §5.4 settled), and the method for each open
  item below.
- **G2b — verification sign-off**, before G9: the evidence for O2–O5, and every
  test in §2 passing.

| # | Item | Proposed resolution | Needed at |
|---|---|---|---|
| O1 | Quarantine | **Approved in principle; design items decided** (§3) | G2a |
| O2 | D1 bindings can't, as far as I know, be made read-only, so I8 rests on code and tests | Verify in M2. If a read-only binding is possible, give it to the lookup Worker | G2b |
| O3 | Separate Worker scripts for sync and lookup, to narrow each one's privileges | Recommended; decided in M2 | G2b |
| O4 | The thresholds `R`, `A`, `K`, `ε`, the entry floor and the hold-count threshold (S25) | Set from M2 measurement, then reviewed | G2b, frozen by G7 |
| O5 | Plan assumptions A1–A4 and A11 (transactions, AUTOINCREMENT, snapshot reads, write serialisation, batch consistency) | Each verified by a test before code relies on it | G2b |
| O6 | The review action's authentication (S24) | **Decided (2026-11-25):** restricted, authenticated, operator-only tooling, with **no publicly accessible administration endpoint**. Staging form: a local CLI using the operator's own Cloudflare credentials (T556) | G2a |

## 5. Residual risks, accepted only with sign-off

1. **A correct listing can still be wrong.** Sources err. The vocabulary limits
   the harm but doesn't remove it.
2. **A slow source protects no one.** A campaign may run its course before it's
   listed. That's measured by coverage at report time, and the UI must say so.
3. **Path-specific threats on shared hosts are invisible** to a hostname-only
   check. This was accepted by design (D10), and is stated in the consent and
   results.
4. **A pending hold delays a true accusation** against a compromised official
   site until review. The user sees `pending_review`, not a match, during that
   time.
5. **Anyone with the HMAC key** can test candidate values against the stores.

---

## 6. Focused M2-L implementation review (2026-11-25)

**Method:** I read the implementation itself (`server/src/intel/**`,
`lib/domain/intel/**`, `lib/data/intel/**`, the CMake build), not the spec. For
each suspected defect, I wrote a test that failed first
(`server/test/intel/security_review.test.ts`), then fixed it within the local,
synthetic-data scope. These are **local findings and local fixes. They are not
a G2a sign-off, and they are not G2b evidence.**

### 6.1 Confirmed defects, all fixed

| # | Severity | Defect | Failure it caused | Fix |
|---|---|---|---|---|
| **S30** | High | The server trusted its runtime's `URL` for IDNA validity. Local workerd accepts every malformed A-label | A modified client could submit `xn--zz.com` and the other 18 malformed A-labels and get them accepted | The independent tr46 check (§2, S30) |
| **F1** | High | `checkHostname` with no configured source answered `checked` | `sources: []`, `matches: []`: a vacuous "not listed" | It returns **503**. The contract has `minItems: 1` and a 503 response |
| **F2** | Medium | A revert deleted held listings, **with the owner's recorded decision** | A rollback erased the audit trail of a human review (plan §4.3 says decided holds are kept) | An append-only `hold_decisions` table, written in the same batch as the decision. Revert, rollback and GC never touch it |
| **F3** | High | An unconfirmed mass delisting was absorbed into the next generation's baseline. When removals and additions were both large, the addition reason was recorded and the delisting was lost | After a truncated feed, the next slightly different fetch activated as **complete**. Every removed host then read as a clean `checked` no-match | Removals are checked first. `mass_delisting_unconfirmed` is carried to every later generation until K identical re-fetches confirm it. **Superseded by F9 (2026-11-25):** the delisting is now withheld outright, so there is no shrunken baseline to absorb it into |
| **F9** | **High** | **A mass delisting applied its removals eagerly** (called "F6" in the round 8 and 9 reports; renumbered F9 because F6 was already the quarantine hardening below). Found in the real-data evaluation (2026-11-25) | A list cut off mid-download with no declared length parsed cleanly and removed **50,880 of 127,179** indicators; every one of those hosts then answered as not listed. The source reported `incomplete`, but the matches were gone. The earlier summary "failed downloads leave the active list untouched" held only for failures the sync could detect (length mismatch, invalid UTF-8, parse-error rate): this one passed every structural check | A suspected mass delisting activates a **`withheld`** generation that applies **nothing**: the last trusted list stays in force, the source reports `incomplete: mass_delisting_unconfirmed`, and the change applies only after K identical re-fetches. A delisting at or below R still applies at once. **Re-confirmed by the owner at G2a on 2026-11-25 (round 9), with K = 3 provisional.** **Round 10 (approved and implemented):** identical-content confirmation is replaced by **persistence plus JSON corroboration** (plan §4.7.2): the removals must persist over K counted observations (identical repeats never count), the JSON must corroborate them (explicit DeleteDate or absence from a complete, fresh, contemporaneous JSON), and a delisting above 10% of the list needs a recorded operator acceptance, because the JSON is independent in format, not in origin. Residual risk: a fault in both formats below that ceiling would corroborate itself; recovery is rollback. Tests: `delisting_confirmation.test.ts` (27). **G9 stays blocked until the rule is verified on real data in staging.** Tests: `security_review.test.ts` F3, `sync.test.ts`, `integrity.test.ts` §7, and the real-data fault run (`faults.truncatedNoContentLength*`) |
| **F10** | **High** | **A withheld mass addition was confirmed by receiving the identical complete file K times.** Found by the owner's round 9 assessment of the same defect in the delisting rule | On a live list (a different hash about every 30 minutes) the additions would never be applied; on a **frozen** source serving one file repeatedly they would be confirmed, which is the case to fear | Identical content never counts. A suspicion of direction `addition` is decided by persistence of the suspected additions over K = 3 counted observations plus JSON corroboration (active, newly inserted, JSON complete and fresh), with an operator above the 10% ceiling; high-impact entries are still quarantined after confirmation (plan §4.7.3; 36 tests; mutation-checked). **Provisional values; G9 blocked** |
| **F11** | **High** | **Several smaller steps bypassed the per-feed gates.** `R` and `A` bounded one feed only (owner, round 11) | Ten feeds that each removed 4% of the list were each applied: the list could be emptied without any gate firing | A 24 h rolling-window limit on the changes applied (gross, against the list at the window start); the automatic ceiling counts what the window had already applied; the first load and confirmed generations are excluded (plan §4.7.3) |
| **F4** | Medium | A feed's own `published-at` was trusted without an upper bound | One far-future timestamp made every later genuine feed a "replay", freezing the source. It showed as stale, not silent | A fetch more than 1 hour ahead of our clock fails with `published_at_in_future` |
| **F5** | High | Nothing checked that the keyring holds the key version the store's rows use. A rollback past a re-key also left `control.key_version` pointing at the new key | A keyring missing the old key, or a rollback below a re-key, gave **every** lookup a silent no-match | The reader returns `key_version`. A missing key makes the source `unavailable: query_failed`. A rollback restores the target's key version in the same compare-and-set |
| **F6** | Low (hardening) | Quarantine compared public suffixes. A future PSL entry below `gov.il` would have moved its subtree out of review | None today: the vendored PSL has no such rule, and a test now re-checks this at every PSL update | Membership is now a namespace subtree test, independent of the PSL |
| **F7** | Low (hardening) | `Hostname.toString()` printed the user's hostname | A future log line or crash report could leak it | Redacted, with a test |
| **F8** | Low (hardening) | The native library exported about 850 symbols, including the static libc++ | Symbol interposition and a wider surface | A version script exports exactly the five bound functions, with a test |

### 6.2 Reviewed, no defect found

- **Generation isolation:** every staged row carries a generation number above
  `active_gen`, and readers resolve `active_gen` inside the same statement.
- **Locking:**
  - every write carries the fence;
  - lease acquisition is a compare-and-set that increments the fence;
  - renewal between chunks stops a job that has lost its lease;
  - a stale holder's writes are no-ops, including its activation, which then
    reports `lease_lost`.
- **Atomic activation:** one batch. Every statement after the compare-and-set
  is conditional on it, and a retry is idempotent. Observations are written in
  the same batch.
- **Rollback:**
  - an ancestor check;
  - a target that is retained, complete and not rejected;
  - one compare-and-set batch, then physical revert newest-first;
  - I4 blocks allocation until recovery finishes.
- **Re-key:** dual-key lookups during rotation, and a revert restores the
  old-key rows. `finishRotation` requires no old rows to remain.
- **Licence enforcement:**
  - every real use requires final G4;
  - evaluation requires effective G6, and production requires per-source
    approval;
  - an overdue review makes the source unavailable;
  - synthetic and real entries can't be swapped.
- **Fail-closed lookups:** `unsupported` is never a no-match. Unavailable
  sources carry a reason. Stale, incomplete and pending-review conditions are
  all reported together.
- **No user-derived data in storage, logs, analytics or caches:**
  - the lookup path issues SELECT statements only;
  - it binds HMAC values only, and has no console or alert import (static
    tests, plus a planted-hostname sweep of every table);
  - the client intel code has no logging, persistence or cache calls;
  - nothing in the app outside the intel folders references FR-25, apart
    from the licence registration.

### 6.3 Residual risks found, not defects, recorded for T553 and G7

1. **Gradual ("salami") changes.** The ratio gates compare each fetch only with
   its parent. A feed that removes or adds just under R or A per fetch is
   never flagged. Measure real churn in T553, and consider a baseline anchored
   to the last confirmed generation if it matters.
2. **A feed that changes on every fetch never confirms** a withheld change.
   That's fail-safe, because the source stays flagged, but it's a liveness
   problem. T553 measures how often CERT Polska's content changes, against K
   and the sync interval.
3. **A re-key resets the confirmation count** of a pending mass change, because
   its content hash is synthetic. It costs liveness only.
4. **A hold withdrawn in a staged generation isn't escalated** until that
   generation activates. Staged generations exist only during a run.
5. **Decisions aren't fenced against a concurrent sync.** A decision made
   during a run takes effect at the next run. That's benign: the hold stays
   `pending_review` meanwhile.

### 6.4 Evidence, 2026-11-25

| Suite | Result |
|---|---|
| Server, Node (`npm test`) | 821 tests: 818 pass, 0 fail, 3 pre-existing todo |
| Server, workerd with local D1 (`npm run test:workers`) | 120 of 120 pass |
| Server typecheck | Clean |
| Flutter host (`flutter test`) | 453 pass; `flutter analyze` clean |
| Emulator, x86_64: hostname, IDNA and FFI tests | 5 of 5 pass |
| Emulator: FR-24 and paste flows | 27 of 27 pass |
