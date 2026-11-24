# Tasks: 003 — Real URL and Domain Verification

**Spec:** `spec.md` · **Plan/evidence:** `research.md`
**Traces to:** FR-07, FR-08, FR-09, NFR-12, NFR-13, US-01

Numbered from T301 so IDs never collide with features 001 (T001–T117) or 002
(T201–T216).

## Phase 0: Research (done before any code)

- [X] T301 Compare threat-intelligence providers on cost, commercial licence,
  rate limits and URL disclosure; record the result in `research.md` §2
- [X] T302 Measure the shipped client's URL handling against the WHATWG parser
  and record the defects in `research.md` §1
- [X] T303 Verify RDAP coverage for `.il` against the IANA bootstrap file
- [X] T304 Establish the Workers Free limits that bind the design

## Phase 1: M1 — deterministic, offline engine

- [X] T305 Vendor the Public Suffix List with its MPL-2.0 header intact, and
  the list's own test vectors, in `src/url/data/` and `test/url/fixtures/`
- [X] T306 Write `scripts/build_psl.mjs`: strip comments, convert IDN rules to
  punycode at build time, emit `src/url/data/psl_rules.ts` with version,
  commit and source digest
- [X] T307 Implement the PSL algorithm (exception → longest match → implicit
  `*`) in `src/url/psl.ts`, including IP-literal rejection
- [X] T308 Define the evidence vocabulary in `src/url/evidence.ts`: six kinds,
  with no `verified_benign` (correction 1) and mandatory `source` +
  `sourceVersion` (correction 7)
- [X] T309 Implement WHATWG + IDNA canonicalisation in `src/url/normalise.ts`,
  exposing host-level facts only and never the path, query or fragment
  (FR-U7)
- [X] T310 Implement mixed-script detection in `src/url/script.ts`; single-
  script Hebrew/Arabic/Latin labels are normal and must not be flagged
- [X] T311 Implement extraction in `src/url/extract.ts` for Hebrew, Arabic and
  English, with and without a scheme, surfacing bidi controls and never
  discarding a URL-shaped string (FR-U3, FR-U5)
- [X] T312 Compose the engine in `src/url/analyse.ts`: structural evidence,
  the explicit `no_evidence_found` item, and **no risk score** (correction 4)
- [X] T313 Add `embedded_domain_in_subdomain`, decided from the PSL alone, so
  the deceptive-subdomain class is caught without a brand registry
- [X] T314 Curate `src/url/data/url_shorteners.ts` as an `observation` +
  `limitation` source, explicitly not an indicator (correction 3)
- [X] T315 Document provenance, licence, update procedure and the Q4
  governance rules in `src/url/data/README.md`
- [X] T316 Expose the module surface in `src/url/index.ts`; **do not** wire it
  into the router or `/v1/analyze` (Q5)

## Phase 2: M1 tests

- [X] T317 Run the PSL's own 78 published vectors in `test/url/psl.test.ts`,
  plus the `.il` cases this product depends on
- [X] T318 Assert the generated PSL module matches the vendored `.dat` by
  digest and by regeneration in `test/url/psl_generated.test.ts`
- [X] T319 Pin the three measured client defects in `test/url/normalise.test.ts`
- [X] T320 Cover extraction in `test/url/extract.test.ts`: RTL messages,
  schemeless links, emails, duplicates, the volume cap
- [X] T321 Build the adversarial, legitimate, prose and known-gap corpora in
  `test/url/corpus.ts` and assert the budgets in `test/url/corpus.test.ts`
  (AC-U1, AC-U2, AC-U3)
- [X] T322 Assert zero network and zero secret leakage over the whole corpus
  in `test/url/boundaries.test.ts` (AC-U5, AC-U6)
- [X] T323 Turn the owner's corrections 2, 3 and 4 into executable assertions
- [X] T324 Benchmark against Workers Free in `scripts/bench_url.mjs` (AC-U7)

## Phase 2b: pre-commit verification

- [X] T335 Run the engine inside workerd via `@cloudflare/vitest-pool-workers`
  (`vitest.config.ts`, `test-workers/url_engine.spec.ts`): IDNA, host
  canonicalisation, Unicode script escapes, PSL behaviour, the whole corpus
  (AC-U9)
- [X] T336 Benchmark engine-only CPU inside workerd with batch timing, since
  the runtime quantises `performance.now()` to 1 ms
  (`test-workers/url_engine.perf.spec.ts`)
- [X] T337 Fix the `unparsedSample` leak: strip the path, not only the query
  and fragment, and keep nothing after the colon for non-http schemes
- [X] T338 Remove the per-pass `split('')`/`join('')` masking in extraction —
  1.65 ms → 0.12 ms on 4,500 characters of Hebrew prose, in workerd
- [X] T339 Acknowledge CDN and reverse-proxy causes in the
  `embedded_domain_in_subdomain` basis, and test both the false-positive mode
  and the cases the Public Suffix List already resolves
- [X] T340 Convert the known gaps from pinned behaviour into `todo`
  acceptance tests that assert what M2 owes (AC-U10 table added alongside)
- [X] T341 State in `spec.md` that the zero-FP/FN results hold for the fixed
  corpus only and license no claim about real-world accuracy
- [X] T342 Verify PSL licence, provenance, snapshot version and byte-identical
  reproducible generation
- [X] T345 Redact userinfo from `unparsedSample`: the authority is
  `user:password@host`, so "scheme + authority" still carried a credential on
  every candidate that failed to parse. Replace it with
  `[userinfo-removed]@`, keeping the structural fact; regression tests in
  `test/url/boundaries.test.ts` and `test-workers/url_engine.spec.ts`

## Phase 3: M2a — brand impersonation (implemented, awaiting review)

- [X] T345 Read and record the Unicode Terms of Use; confirm commercial use,
  redistribution and attribution requirements (UNICODE LICENSE V3)
- [X] T346 Vendor `confusables.txt` 18.0.0 + `LICENSE-unicode.txt` with
  notices preserved; record digest and provenance in `data/unicode/README.md`
- [X] T347 Confirm by local scan of the WHOLE file: single-code-point sources
  (6,712/6,712), multi-code-point targets, and the `m → rn` mapping that the
  earlier partial read missed
- [X] T348 `scripts/build_confusables.mjs` → `confusables_map.ts`, hex-encoded
  because the data contains backticks, backslashes and dollar signs
- [X] T349 `src/url/skeleton.ts`: UTS-39 skeleton transform, with an
  ASCII fast path for NFD
- [X] T350 Registry schema + `brands.source.json` + validating
  `scripts/build_brands.mjs` (rejects non-listed suffixes, non-registrable
  domains, missing evidence, generic tokens, missing review records)
- [X] T351 `data/brands/README.md`: provenance, the two-source rule, known
  defects in authoritative sources, review and dispute/correction procedure
- [X] T352 Verify and record the initial set: 13 brands, 15 domains, 7 usable
- [X] T353 Stage 0 exact-domain attribution, with the mandatory "not a
  statement that the link is safe" clause asserted by test
- [X] T354 Stage 1 skeleton matching, against the host AS WRITTEN as well as
  the canonical host (cross-script homographs are punycode by the time they
  reach the engine)
- [X] T355 `src/url/il_zones.ts`: restricted-zone observations and ISOC-IL
  §5.3 Hebrew label validation, from rules **v1.11** (September 2026)
- [X] T356 Guards G1, G4, G5, G6, G9; no CDN allowlist needed in M2a because
  only the registrable label is compared
- [X] T357 `brand_registry_coverage` and `brand_registry_stale`; the engine
  reads no clock, so staleness is caller-supplied and CI-asserted
- [X] T358 Extend `EXPECTED_KIND`; update the two M1 tests named in
  research-m2.md §4.1
- [X] T359 `BRAND_ADVERSARIAL`, `BRAND_LEGITIMATE`, `BRAND_OBSERVATIONS`
  corpora; registry governance tests incl. build-rejection cases
- [X] T360 Re-run AC-M2-4 against the untouched M1 legitimate corpus
- [X] T361 workerd runtime tests (95 passing) and perf re-measurement
- [X] T365 `RESEARCH_TARGETS.md` + `CORRECTIONS.md` for the organisations that
  did not clear the evidence bar

### M2a open items

- [ ] T366 Admit the merchant acquirers (Cal, Max, Isracard): entity verified
  from the BOI supervised list, but **no source consulted publishes their
  addresses**
- [ ] T367 Admit Israel Post from a source whose subject is the postal
  operator rather than the Postal Bank — the highest-value gap, since a
  waiting-parcel lure is the dominant Israeli smishing pretext
- [ ] T368 Retry Certificate Transparency for Apple/Google/Microsoft/PayPal
  (crt.sh returned 502 at verification time). **Blocks AC-M2-1 / gap 1**
- [ ] T369 Owner decision on Bank Leumi: two sources attest the brand but name
  different domains, so neither domain clears the per-domain bar.
  **Blocks AC-M2-3 / gap 3** — see RESEARCH_TARGETS.md §4 for three options
- [ ] T370 Repository-level `THIRD_PARTY_NOTICES.md` (Unicode License v3 +
  PSL MPL-2.0). Release blocker
- [ ] T371 Publish a contact channel for brand-owner disputes. Release blocker

## Phase 4: M2b and beyond — NOT STARTED

- [ ] T326 Edit distance / token matching against the registry (M2b).
  Skeleton matching already covers the `rn`/`m` class, so the digraph table
  proposed in research-m2.md §4.4 is **not needed**
- [ ] T372 Combosquat tokenisation using `distinctiveTokens` (gap 2), with the
  CDN/infrastructure allowlist that subdomain matching will require
- [ ] T328 Calibrated, tested evidence → risk-level mapping (deferred per
  correction 4; needs M2 data before it can be calibrated)
- [ ] T329 Independent URL-check endpoint that runs without Anthropic
  credentials (Q5) — needs a PRD amendment for PRD §11
- [ ] T330 Flutter presentation of evidence with source and version (M4)
- [ ] T331 RDAP domain age for gTLDs (M5) — needs a PRD amendment
- [ ] T332 `.il` domain age — blocked on Q3 (technical and legal feasibility)
- [ ] T333 Redirect chain behind the hardened boundary + second consent gate
  (M6) — needs a PRD amendment
- [ ] T334 Optional provider adapter, hash-prefix only, off by default (M7)
- [ ] T343 Re-pin the workerd test compatibility date to 2026-11-17 once the
  toolchain ships a binary that accepts it (currently capped at 2026-08-22)
- [ ] T344 Migrate `@cloudflare/vitest-pool-workers` → `@cloudflare/vitest-plugin`;
  the installed package warns that it is renamed and frozen

## Still open from earlier features

T074 (ajv), T077 (miniflare burst), T089 (deployed Worker), T103 (live-key
eval), T116 (Durable Object runtime tests).

## Phase 3b: evidence-governance audit (implemented, awaiting review)

- [X] T373 Audit the publisher of every source behind the then-usable domains;
  all three are Bank of Israel publications, so none is independent
- [X] T374 Add `publisherId` to sources; count independence over publishing
  institutions, not documents; build requires it
- [X] T375 Remove the simulated approvals (`reviewedBy: "project owner"` on
  13 records the owner had never seen); every record is now `pending`
- [X] T376 Two-gate usability (independence AND approved review); build
  rejects an approval without a named reviewer, `evidenceInspected: true`,
  or either date
- [X] T377 Preserve all evidence and domains — 15 listed, 0 usable, each
  recording `blockedBy`
- [X] T378 Engine states which gate blocks a provisional record
- [X] T379 Regression tests: source independence, review status, provisional
  behaviour, and that one gate alone is not enough
- [X] T380 `approvedRegistryForTest()` fixture so detection logic is proven
  without weakening the shipped gates
- [X] T381 Log the audit in `data/brands/CORRECTIONS.md`

## Phase 3c: securities filings as evidence (implemented, awaiting review)

- [X] T384 Verify the three owner-supplied MAGNA filings. Decoded as
  `windows-1255` (a UTF-8 fetch makes the Hebrew field labels unreadable);
  each carries `אתר החברה` with the registrar number and transmission date
- [X] T385 Determine the actual issuer: the **filing company**, not the Israel
  Securities Authority. The ISA is the addressee (`לכבוד: רשות ניירות ערך`)
  and MAGNA its platform, so the publisher is the bank and the attestation is
  first-party. Pinned by test
- [X] T386 Add `attestation` (`first_party`/`third_party`) to every source;
  build rejects a source without it
- [X] T387 Gate 1b: at least one third-party publisher per domain, so
  self-attestation can corroborate but never stand alone. `blockedBy` becomes
  an array
- [X] T388 `publishedOn` per evidence item; `oldestEvidenceOn` /
  `newestEvidenceOn` per domain; build **warns** (never fails) above
  `EVIDENCE_WARN_AFTER_YEARS` — the 2010 FIBI filing triggers it. Blocking
  would make the reviewer's judgement call for them
- [X] T389 Attribution text no longer claims ownership: states what was
  published, by how many institutions, how many third-party, and that it is
  "not a live ownership check". Test forbids "owns"
- [X] T390 Regression tests: publisher-is-the-filer, gate 1b on constructed
  data and on the real file with the BOI sources stripped, the converse
  (removing the filings returns domains to single-publisher), and the age
  warning
- [X] T391 Log in `data/brands/CORRECTIONS.md` as `2026-11-24-3`

### Open — unblocks the registry

- [ ] T382 Find ONE source published by a body other than the Bank of Israel
  naming the five remaining two-BOI-publication domains (`discountbank.co.il`,
  `mercantile.co.il`, `bankjerusalem.co.il`, `bank-yahav.co.il`,
  `onezerobank.com`): clears gate 1 for all five at once. Each of these banks
  also files with the ISA, so the method that worked for three domains should
  extend — but those filings are first-party and need a third party alongside.
  Attempted and failed: TASE/MAYA (403, JavaScript-only), crt.sh (502).
  Untried third parties: Ministry of Communications, official app-store
  listings
- [ ] T392 Find a non-BOI source naming `bankleumi.co.il` specifically.
  **This is what AC-M2-3 is blocked on** — the rn/m attack `bankleurni.co.il`
  collides with `bankleumi`, and `leumi.co.il` clearing gate 1 does not help
  because the skeletons differ
- [ ] T393 Find a First International filing more recent than 2010 for
  `fibi.co.il`. Does not change its publisher count, but it is the registry's
  oldest evidence by twelve years and the one cheap strengthening available
- [ ] T383 Owner review of the collected evidence in `brands.source.json`,
  setting `review.status: "approved"` per record. **Owner-only; must not be
  recorded on their behalf.** Three domains now wait on this alone, so review
  — not research — is the binding constraint
