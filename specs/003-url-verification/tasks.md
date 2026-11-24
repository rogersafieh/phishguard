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

## Phase 3: M2 and beyond — NOT STARTED

- [ ] T325 Brand registry v1 with sources, review and correction procedure (Q4)
- [ ] T326 UTS-39 confusable skeletons + edit distance against the registry
- [ ] T327 `attribution` evidence — ownership association only, never safety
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
