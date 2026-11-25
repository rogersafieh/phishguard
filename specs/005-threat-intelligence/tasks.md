# Feature 005 — tasks

**Spec:** [spec.md](spec.md) · **Plan:** [plan.md](plan.md) ·
**Contracts:** [contracts/](contracts/) ·
**Branch:** `005-threat-intelligence` (from `004-link-check-flow` at `353399c`)

**Spec Kit note (Constitution, "Spec-driven flow"):** the spec, plan and tasks
were written directly from owner reviews rather than through `/speckit-specify`
and `/speckit-plan`. `/speckit-clarify` was skipped because the owner's
decisions settled the open questions. `/speckit-analyze` ran on 2026-11-25
(T514). Its findings are listed under T514 below.

---

## Approvals actually given

Recorded with dates. **Nothing here is a gate approval unless it says so.**
Three kinds of approval are kept distinct throughout:

- **Direction or design authorisation:** the owner agrees with the approach.
- **Gate completion:** the formal sign-off of a gate's document or evidence.
- **Production approval:** G8 and G9, per source.

### Round 2 (2026-11-24)

| Owner decision | Recorded as |
|---|---|
| *"I approve its general architecture and governance direction."* | Direction approved |
| PRD Amendment 003, FR-25 as `Should`; Constitution v2.3.0 (MINOR) | **Decisions approved; texts pending G1** |
| Separate endpoint, separate consent and bucket, `threat_intelligence_match` findings | Approved |
| CERT Polska as the first evaluation candidate | Approved as a candidate |
| Defer Web Risk and all licensing-ambiguous providers | Approved |
| U14: sync falls under the five preconditions | Approved; encoded in v2.3.0 |

### Round 3 (2026-11-24)

| Owner decision | Recorded as |
|---|---|
| D1–D5 and D7 confirmed, *"subject to previous conditions"* | Confirmed. D1's location is superseded by D9 |
| D6: evaluation downloads of CERT Polska *"once the required governance gates are complete"* | **Conditional; not effective** |
| D8: INCD inquiry stays unsent | **Not sent** |
| D9: option B (a separate entry point); D10: hostname-only transmission | Approved |
| G1: *"architectural direction approved"* | **Direction only; text not approved** |
| G2: quarantine approved, *"subject to documented matching rules and human review"* | **O1 in principle** |
| G4: CERT Polska *"approved in principle for evaluation"* | **In principle; final not recorded** |
| Strategic Feature 6, Official Reference Verification (future milestone 009, provisional): future research only | Recorded in [docs/FUTURE_RESEARCH.md](../../docs/FUTURE_RESEARCH.md) |

### Round 4 (2026-11-25)

| Owner decision | Recorded as |
|---|---|
| *"The revised Feature 005 direction is approved."* | Direction approved. **Not G1 text approval** |
| Approve the G2a/G2b and G3a/G3b splits | **Splits approved.** Neither G2a nor G3a sign-off is recorded |
| Protected government zones approved, *"subject to verification of their official namespace definitions. Do not assume unverified .ישראל equivalents."* | `gov.il`, `idf.il`, `muni.il`: **verified** (ISOC-IL v1.11 §4.3) and in use. **The `.ישראל` equivalents are excluded:** the binding text couldn't be read (T557) |
| Review escalation deadline: 72 hours; expiry never approves or rejects | Implemented (`review/deadline.ts`) |
| The owner is initially the only authorised reviewer | Implemented (`AUTHORISED_REVIEWERS`) |
| Local administrative alerts, source-side only | Implemented (`alerts.ts`) |
| Restricted, authenticated, operator-only tooling; no public administration endpoint | No route exists; enforced by a test. Staging tooling is T556 |
| Provisional brand registry stays excluded from ownership verification | Enforced by a test (S26) |
| Hostname-only consent direction approved; two corrections | **Direction approved; corrections applied. G5 text approval not recorded** |
| D11: evaluate maintained implementations; no custom Punycode or IDNA | Evaluated (plan §6.1). **ada 3.4.4 chosen** |
| *"I explicitly authorize local Feature 005 development using synthetic data only."* | **Implementation authorisation (precondition 5), scoped to local + synthetic.** Not authorisation for staging, real data, downloads or production |
| Run T514, complete M1, then M2-L T530–T540 | Done, as recorded below |

### Round 5 (2026-11-25)

| Owner decision | Recorded as |
|---|---|
| *"The M1 and M2-L implementation report is accepted as successful progress, subject to final security verification."* | **Progress accepted. Not a gate approval**, and not security verification |
| Resolve the server-side `xn--zz.com` discrepancy; review the native dependency; run a focused M2-L security review; prepare staging authorisation | Done within the local synthetic scope: T541–T544 below, and [staging-approval-packet.md](staging-approval-packet.md) |
| Reading documentation is authorised; downloading the live feed is not | CERT Polska's English and Polish pages and the tools README were read. **No list file was requested** |

### Round 6 (2026-11-25)

| Owner decision | Recorded as |
|---|---|
| *"The security review and reported fixes are accepted."* | Accepted. **Not G2a sign-off, and not G2b** |
| *"Approve tr46 as a pinned server-side dependency."* | **Approved:** tr46 7.0.0, pinned exactly (S19, S30) |
| *"Approve the security and privacy design direction."* | **Direction approved.** This is **not** the G2a or G3a sign-off of the review documents. Those stay open in the checkpoint ([staging-approval-packet.md](staging-approval-packet.md) §1) |
| *"Set the CERT Polska licence review interval to 90 days."* | **Decided:** `reviewDueOn` = the final G4 approval date + 90 days. The date itself is set only when final G4 is recorded |
| *"Choose local-first staging."* | **S-I = L (local only).** No cloud resource, remote Worker or subscription |
| *"Approve a separate local-only test Worker for intelligence lookups."* | **S-E = local-only:** `server/staging/local_worker.ts` with `server/staging/env/wrangler.toml`. It answers only on localhost. Never deployed |
| *"Keep T541 as a release requirement."* | Kept |
| *"Add open-source licence presentation and Unicode notice verification as release requirements."* | Added as **T545** and **T546** |
| *"Keep the INCD inquiry unsent."* | Unsent |
| G6 becomes effective once G1, G2a, G3a and final G4 are explicitly approved and recorded; G5 before any user-facing testing | Recorded as the G6 condition. **None of the four is recorded yet, so G6 is not effective** |
| Real-feed evaluation needs G6 **and** a separate explicit authorisation | Enforced by the downloader: it refuses unless the licence gate passes **and** this file records the marker line in §M2-S |

### Round 7 (2026-11-25): gate approvals

**Corrections the owner required first, all applied before the approvals were
recorded:**

1. Packet §0: G6 = G1 + G2a + G3a + final G4. G5 is needed before
   user-facing testing, not local feed evaluation.
2. FR-25.5 (and constitution clause 2a): documented client/server
   disagreements are allowed only if recorded in the vectors and failing
   closed. Server validation is not relaxed.
3. FR-25.3 (and clause 2a, privacy-review §1): "only the hostname" refers to
   user-submitted content, as distinct from request metadata and
   network-level processing.
4. The local test Worker binds to loopback only. Pinned in
   `staging/env/wrangler.toml` (`ip` and `inspector_ip` = `127.0.0.1`) and
   measured: every listener was on 127.0.0.1, and connections to the LAN
   address were refused (local-staging §1).

| Owner statement (verbatim) | Recorded as |
|---|---|
| *"G1: I approve the FR-25 normative text with the specified corrections."* | **G1 approved, 2026-11-25.** Constitution v2.3.0 marked approved |
| *"G2a: I sign off the Feature 005 security design."* | **G2a signed off, 2026-11-25** |
| *"G3a: I sign off the Feature 005 privacy design."* | **G3a signed off, 2026-11-25** |
| *"G4: I give final approval to licence-register entry 1 (CERT Polska), with its evaluationUseLimits, on 2026-11-25. The next licence review is due on 2027-02-23."* | **Final G4, 2026-11-25**, evaluation only. `reviewDueOn` = 2027-02-23 |
| *"G5: I approve the consent screen presented in the packet. Keep approval of the remaining result strings pending until reviewed before user-facing testing."* | **G5 partial:** the consent screen (packet §6) approved. **The result strings stay pending**, required before user-facing testing |
| *"I confirm that G6 becomes effective once G1, G2a, G3a and final G4 are recorded."* | All four recorded, so **G6 is effective, 2026-11-25** |
| *"I authorise real-feed evaluation of CERT Polska. This authorization is limited to local staging and the approved evaluation-use limits."* | **Real-feed evaluation authorised, local staging only.** The marker line is written in §M2-S |

**Still pending:** G2b, G3b, G7, G8, G9; the rest of G5; T442, T443, T590.

### Round 8 (2026-11-25): the real-feed report accepted; defects fixed; T522 authorised

The owner accepted the completed local CERT Polska evaluation report and gave
seven instructions. **Verbatim, in brief, with how each was handled:**

| Owner instruction | Recorded as |
|---|---|
| *"Fix staging credential isolation. The unexpected loading of .dev.vars is unacceptable. … Use a dedicated working directory, explicit staging configuration and a restricted environment. Add a synthetic canary test…"* | **Done.** Cause: wrangler skips the `.dev.vars` lookup only for a **non-empty** `envFiles`; `envFiles: []` did not. Staging config moved to `staging/env/`, explicit empty env file, restricted process environment, runtime binding check, canary tests ([local-staging.md](local-staging.md) §6) |
| *"Resolve the local D1 crash. … Implement a targeted fix if a cause is established. Verify it with a smaller controlled run…"* | **Trigger established, mechanism not.** Two simultaneous local D1 instances failed 4 of 40 batches (`ECONNRESET`); one instance never did. Fix: one-instance lock, typed transport error, scheduler recovery (§9). Verified with a smaller run. **No full real-data repeat** |
| *"Correct mass-delisting behavior. … Reconcile these findings … Unconfirmed suspicious mass removals must not remove previously trusted indicators from active matching."* | **Done.** The detailed report was right and the summary was incomplete: the cut-off, no-length download removed 50,880 indicators because the design applied removals eagerly. Now **`withheld`**: nothing applied until K identical re-fetches; documented confirmation procedure (plan §4.7); security-review **F9** (reported as "F6"). **This reverses part of the G2a-approved design: please re-confirm** |
| *"Use a nullable sourceCategory rather than inventing a source-provided category. … Keep the lightweight TXT feed … Use JSON for source listing timestamps … Never fabricate timestamps."* | **Done.** `sourceCategory` nullable end to end; `displayDescription` is a separate, identified field; spec FR text and the contract updated. The constitution's clause 5 ("preserving the source's own category verbatim") is **unchanged**: a null preserves nothing invented. Say if you want an amendment. JSON listing-time tooling and a gated observer added |
| *"Authorize T522 … public, appropriately licensed evidence only. … Do not evaluate the sealed holdout until thresholds are frozen and G7 is approved."* | **Authorised and run, within limits.** 11 curated records (6 hostname-level phishing), 153,030 unannotated CrUX candidates. **Insufficient for a holdout; nothing manufactured, nothing split or sealed** ([corpus-sources.md](corpus-sources.md)) |
| *"Record the actual evaluation results in local-staging.md and tasks.md … Propose explicit retention and deletion periods … Continue authorized feed observations … Do not extrapolate two hours of observations into a verified daily churn rate."* | **Done.** local-staging §7 to §13. Observations continue; **no daily rate is stated** |
| Restrictions: no paid accounts, hosted resources, production activation, external correspondence, commit, push or deployment; FR-24 unchanged; keep G2b, G3b, the rest of G5, G7 to G9, T442, T443, T590 pending | **Observed.** The INCD inquiry stays unsent |

**Proposed G7 acceptance thresholds:** [g7-proposal.md](g7-proposal.md), for
review. Nothing is frozen.

**Regression, 2026-11-25 (end of round 8):** server Node suite **890 tests: 887 pass, 0 fail, 3 to-do**;
typecheck exit 0; workerd suite **122 of 122**; Flutter not re-run (no Dart changed this round; last result 453 pass).
New this round: isolation canary and guard tests, withheld-delisting tests, nullable-category tests, corpus-record tests,
listing-time and observation tests. No commit, push, deployment, hosted resource or external correspondence.

### Round 9 (2026-11-25): decisions recorded; G7 method corrected; corpus feasibility; checkpoint; Feature 006 proposal

The owner accepted the round 8 report. **Decisions given, as instructed** (these
are direction and design decisions; **none is a gate completion**):

| Owner instruction | Recorded as |
|---|---|
| Re-confirm G2a for the revised mass-delisting design; preserve the last trusted generation | **Re-confirmed** (security-review **F9**, called "F6" in the reports; renumbered because F6 already named the quarantine hardening) |
| K = 3 provisionally; identical downloads alone are not proof of completeness; assess persistent truncation and independent-format corroboration | **Accepted provisionally.** Assessment: plan §4.7.1. **Finding: all 9 real TXT snapshots differ, so identical-content confirmation would never fire against this source and would confirm only a frozen one.** A persistence-plus-JSON-corroboration rule is **proposed, not built**; **G9 must not be requested before this is decided** |
| Approve nullable sourceCategory and a separate displayDescription | **Approved** |
| Clarify Constitution clause 5 | **Done: constitution v2.3.1 (PATCH).** Verbatim where published, otherwise null; never invented, inferred or defaulted; added wording travels as a separate, source-identifying display description |
| Approve the proposed retention periods, with earlier deletion when the evaluation-use limits require | **Approved** (local-staging §13): the periods are maxima; no deletion pass has run yet |
| Continue authorised local observation | **Continuing** (local-staging §8): 9 snapshots over 7.9 h; still no daily rate |
| Keep paid infrastructure deferred | **Observed** |
| Correct the G7 statistics: one-sided exact, not two-sided Wilson; campaign dependence; sample sizes; coverage thresholds are experimental candidates; G7 pending | **Done**: [g7-proposal.md](g7-proposal.md) §1 to §2; `server/src/intel/eval/intervals.ts` with 15 tests; evaluation-plan §6.3 corrected. **G7 stays pending** |
| Focused feasibility investigation of independently documented Israeli phishing indicators; licensing and independence before collecting; do not weaken standards | **Done, nothing collected**: [corpus-feasibility.md](corpus-feasibility.md). **Public data is insufficient** (about 8 hostname-level items against 200). Options A to D for the owner |
| Close the engineering checkpoint; do not commit | **Done**: [commit-proposal.md](commit-proposal.md). Not committed |
| Prepare Feature 006: Israeli Scam Intelligence, proposal only | **Done**: [../006-israeli-scam-intelligence/proposal.md](../006-israeli-scam-intelligence/proposal.md). Not implemented |
| Restrictions: no production activation, paid resources, hosted deployment, external correspondence, commit or push; FR-24 unmodified; G2b, G3b, the rest of G5, G7 to G9, T442, T443, T590 pending; Official Reference Verification preserved | **Observed.** The INCD inquiry stays unsent |

**Regression, 2026-11-25 (end of round 9):** server Node suite **905 tests: 902
pass, 0 fail, 3 to-do** (pre-existing FR-24 `todo` tests); typecheck exit 0;
workerd **122 of 122**; `flutter analyze` **no issues**; `flutter test` **453
pass**; emulator integration tests not run (no Dart changed). Diff review: no
secret, no downloaded indicator and no evaluation database in the working tree;
four generated platform files differ only in line endings and should not be staged.

**Open items created by round 9:** (1) decide the confirmation rule (plan §4.7.1)
before G9; (2) reconcile the Feature 006 / "sixth strategic capability" labels
(proposal §10.1); (3) choose corpus option A to D; (4) a deletion pass at the end
of the observation window; (5) the 7-day observation is not yet reached.

### Round 10 (2026-11-25): mass-delisting rule implemented; G7 wording corrected; numbering; checkpoint; milestone 006 drafted

**Owner decisions given** (direction and design; **no gate completed**):

| Owner instruction | Recorded as |
|---|---|
| Approve replacing identical-content K = 3 with persistence plus JSON corroboration; keep the last trusted generation active; track persistence of the suspected removals; thresholds provisional; define denominators, timestamps and incomplete behaviour; account for churn, DeleteDate vs absence, publication-time differences, expired indicators, stale/frozen/unavailable JSON, persistent truncation and shared-origin corruption; implement locally with synthetic fault tests and recovery procedures; keep G9 blocked | **Implemented**: plan §4.7.2; `sync/delisting.ts`, `sync/suspicion.ts`, `sync/run.ts`; 27 fault tests (`delisting_confirmation.test.ts`); real-snapshot check (local-staging §14). **Provisional automatic ceiling lowered to 10%** after the real-data check showed a fault in both formats corroborates itself. **G9 stays blocked** |
| Keep G7 pending; Clopper–Pearson accepted for independent observations; design-effect bounds are not exact; ρ = 0.5 and the 25% cap provisional; campaign-level results and sensitivity; do not weaken the protocol | **Done**: [g7-proposal.md](g7-proposal.md) rewritten; `approx*DesignEffect` names, `campaignLowerBound`, `sensitivityRows` (18 tests). **No campaign-level results exist** (3 campaigns); coverage headline is campaign level with a 30-campaign minimum. **G7 pending** |
| Continue prospective public collection; prioritise authorised (Israeli) partnerships, prepared without contact; community data future; narrow claims; do not block milestone 006 | **Done**: [partnership-opportunities.md](partnership-opportunities.md) (no one contacted); claims narrowed (g7-proposal §2) |
| Numbering: strategic features vs engineering milestones (Strategic Feature 3 = milestone 006; Strategic Feature 6 = future milestone 009) | **Done**: docs/FUTURE_RESEARCH.md and references; historical "Feature 3" (= milestone 003) noted, approved texts unchanged |
| Complete the fix and regression; review the four-commit structure for buildability; update the commit proposal; do not commit | **Done**: each commit state built and tested in a temporary worktree (removed). **The original split was not buildable** and was corrected; a latent fresh-checkout failure was found and fixed by `.gitattributes`. [commit-proposal.md](commit-proposal.md). Not committed |
| Authorise milestone 006 specification drafting | **Drafted, not effective** (Principle VIII): docs/PRD_AMENDMENT_004, [../006-israeli-scam-intelligence/](../006-israeli-scam-intelligence/spec.md) spec, plan, tasks, source register, constitution proposal. No implementation |
| Restrictions | **Observed.** FR-24 unchanged; observation continues within limits; INCD inquiry unsent |

**Open items from round 10:** a withheld **mass addition** still confirms by
identical content and has the same liveness defect (plan §4.7.2, "Not covered");
the confirmation rule awaits real-data verification in staging; milestone 006
waits on G-006-1.

### Round 11 (2026-11-25): checkpoint committed locally; mass-change follow-up; Feature 006 approval packet

**Owner decisions given** (direction and design; **no gate completed**):

| Owner instruction | Recorded as |
|---|---|
| Authorise the four proposed local commits (buildable structure, `.gitattributes` included; exclude generated platform files, secrets, indicators, evaluation databases and unapproved Feature 006 drafts; verify each staged diff; no push, merge or deploy; no production-ready or independently-validated claim) | **Done, locally**: `f4bbad7` docs, `9d7d6a2` server core, `5b010df` client, `429b9fb` staging harness. Each staged diff inspected (file list, secrets pattern scan, no data files). **Feature 006 drafts and PRD Amendment 004 were NOT committed** (preserved untracked, hash manifest outside the repository, verified unchanged). The four generated platform files were not staged. Not pushed |
| Approve the provisional 10% automatic mass-delisting ceiling | **Recorded as provisional** (plan §4.7.2). Not a production threshold |
| Cumulative suspicious changes must not bypass the ceiling through several smaller steps | **Implemented locally** (plan §4.7.3 A): 24 h rolling-window limit on applied changes; the ceiling counts what the window had already applied. Security review F11 |
| Fix the mass-addition confirmation as a separate follow-up: persistence plus corroboration, FP consequences considered, last trusted generation kept, isolation per source, regression tests, separate commit proposal | **Implemented locally, not committed** (plan §4.7.3 B and C; security review F10): 36 new tests, mutation-checked; [commit-proposal-followup.md](commit-proposal-followup.md). Production thresholds provisional; **G9 blocked** |
| Feature 006: approve the general direction (deterministic, on-device, no AI or network; Hebrew and Arabic analysis with Hebrew and English interface; three tiers; generic urgency is not campaign evidence) | **Recorded as direction only**; drafts remain not effective (Principle VIII) |
| Official-domain ownership: provisional FR-24 entries are not evidence; no claim-versus-link finding without verified ownership and scope; no divergent registry; do not approve domains | **Done as a proposal**: [../006-israeli-scam-intelligence/ownership-evidence-proposal.md](../006-israeli-scam-intelligence/ownership-evidence-proposal.md); FR-26-10 redrafted as unavailable by default; **no domain approved**; FR-24 files unchanged (hash recorded) |
| Present the Feature 006 approval checkpoint; explain Principle VIII; do not silently mark T442 complete | **Done**: [../006-israeli-scam-intelligence/approval-checkpoint.md](../006-israeli-scam-intelligence/approval-checkpoint.md). **T442 stays pending**; G-006-1 not recorded |
| Continue bounded authorised CERT Polska observation; no indefinite follow-on jobs; keep the Israeli effectiveness claim unmeasured; the corpus shortage blocks nothing else | Observation continues within the 30-minute spacing; the one queued follow-on run is bounded (48 cycles) and chains no further. **No Israeli effectiveness claim is made** |
| Restrictions | **Observed.** No paid infrastructure, deployment, activation, external correspondence or push; FR-24 unmodified; G2b, G3b, the rest of G5, G7, G8, G9 and T442, T443, T590 pending |

**Open items after round 11:** the mass-change rule has still not been verified on
a **real** mass change (none has occurred), so **G9 stays blocked**; the
follow-up commit awaits the owner's approval; milestone 006 waits on G-006-1.
The round 10 open item (mass-addition confirmation by identical content) is
**resolved locally** by plan §4.7.3.

### Round 12 (2026-11-25): follow-up approved; governance ruling; observation; Feature 006 direction

| Owner instruction | Recorded as |
|---|---|
| Approve the provisional 10% ceiling and the 24-hour cumulative protection; accept the mass-addition delay as a security trade-off; unresolved additions must read as incomplete intelligence; verify in a clean temporary worktree; commit 5 locally if it succeeds; no push, merge or deploy | **Recorded as provisional**, not production thresholds. Unresolved additions are reported as `degraded` with condition `incomplete: mass_addition_unconfirmed` (asserted in `sync.test.ts` and `mass_change_confirmation.test.ts`). Verification and commit 5: see the final report; hash in the repository history |
| **Governance ruling: Reading 1** | **Recorded**: an explicitly owner-approved PRD Amendment file constitutes a PRD revision for Principle VIII. **T442 remains pending** and the consolidated PRD remains required before academic submission. **The ruling does not approve PRD Amendment 004 or constitution v2.4.0.** Recorded in the constitution as a proposed PATCH v2.3.2 (separate, uncommitted), in the 006 drafts and in the approval packet |
| Let the existing bounded 48-cycle observation run finish within the licensing and retention limits; schedule no further follow-on runs | **Observed.** The queued 48-cycle run is the last; nothing further is scheduled |
| Feature 006: keep the deterministic on-device architecture and the three-tier standard; approve the shared ownership-evidence ledger direction; keep provisional domains unverified; no claim-versus-link without approved ownership and channel scope; do not implement Feature 006 | **Recorded as direction only** (ownership proposal O-1). Nothing built; no domain approved; FR-24 unchanged |
| Restrictions | **Observed.** G2b, G3b, the rest of G5, G7, G8, G9 and T442, T443, T590 remain pending |

---

## Decisions

| # | Decision | Status |
|---|---|---|
| D1 | A separate, separately consented entry point | Confirmed; location superseded by D9 |
| D2 | FR-24's dormant `verified_malicious` kind left untouched | Confirmed |
| D3 | A separate bucket, the same sizes as FR-24 | Confirmed |
| D4 | Stale-source matches shown, with their age | Confirmed; implemented |
| D5 | Corpus restricted, defanged, time-limited, outside the public repository | Confirmed; encoded in corpus-protocol §2 |
| D6 | Evaluation downloads of CERT Polska | **Effective 2026-11-25**, local staging only (round 7) |
| D7 | FR-25 as `Should` | Confirmed |
| D8 | INCD inquiry | **Unsent** |
| D9 | Option B: S01 → FR-25's own paste screen | Approved; the screens are M4 |
| D10 | Hostname only | Approved; implemented on client and server |
| D11 | IDNA on the device | **ada 3.4.4 via dart:ffi** (plan §6.1) |

---

## Approval gates

**Everything still outstanding for G1–G6 is consolidated, with the normative
text quoted, in [staging-approval-packet.md](staging-approval-packet.md).**

| Gate | Status | What's still required |
|---|---|---|
| **G1** text | ✅ **Approved 2026-11-25** (round 7), with the owner's corrections applied | — |
| **G2a** security design | ✅ **Signed off 2026-11-25** (round 7) | — |
| **G2b** security verification | ⬜ Not reachable | Hosted evidence for O2–O5 (T551), not authorised under local-first |
| **G3a** privacy design | ✅ **Signed off 2026-11-25** (round 7) | — |
| **G3b** privacy verification | ⬜ Not reachable | P1–P3 evidence and the P4 test in staging (T554, T555), not authorised under local-first |
| **G4** licence | ✅ **Final for CERT Polska, evaluation only, 2026-11-25.** Review due 2027-02-23 | Production is G8/G9 |
| **G5** consent text | ◐ **Consent screen approved 2026-11-25** (packet §6). **Result strings pending** | Review and approve the remaining strings in [consent-wording.md](consent-wording.md). **Required before any user-facing testing** |
| **G6** evaluation downloads | ✅ **Effective 2026-11-25.** Real-feed evaluation authorised, **local staging only** | — |
| G7, G8, G9 | ⬜ Not reachable | After measurement and the holdout. **No production enablement** |

---

## Phase M0 — governance and documentation

- [X] T501–T512, T515–T519 (see the M0 report)
- [ ] T513 Owner decisions still open: G1 text, G2a and G3a sign-off, final G4,
  G5 text, G6's effective condition
- [X] **T514** `/speckit-analyze`, run on 2026-11-25. Findings and resolutions:
  - **I1 (HIGH):** a released hold went silent before materialisation. Fixed by
    `materialised_gen`; the test is in `quarantine.test.ts`.
  - **I2 (HIGH):** hold withdrawals weren't versioned by generation. Fixed by
    `withdrawn_gen`; tested.
  - **I3 (HIGH):** an unsupported "no one else" privacy claim. Rewritten: scoped
    to this check, Cloudflare named.
  - **I4 (HIGH):** D11 recommended a custom subset. Re-evaluated; ada chosen.
  - **I5 (HIGH):** unverified `.ישראל` zones. Excluded.
  - **I6 (HIGH):** a review route option. Removed; enforced by a test.
  - **I7 (HIGH):** the M2-L precondition was stale. The authorisation is
    recorded above.
  - **C1:** IP literals are now decided on the device.
  - **C2:** the vectors were expanded to v2.
  - **U1:** hold keys under rotation (`hold_keys.added_gen`).
  - **U2:** deadline semantics.
  - A1 and A2: LOW; resolved or left in place.
  - Also fixed: plan §4.7 contradicted spec §5 on public-suffix entries; they're
    now rejected individually, not fatally.

## Phase M1 — evaluation design (synthetic scope)

- [X] T520 Provenance graph from recorded facts, in
  [provenance-graph.md](provenance-graph.md). Unknown dependencies are treated as
  dependencies; no new research
- [X] T521 Corpus protocol, annotator guide, campaign rules, holdout
  requirements, in [corpus-protocol.md](corpus-protocol.md)
- [ ] T522 **Collection authorised 2026-11-25 (round 8) and run; insufficient for a
  holdout.** 11 curated records, 6 hostname-level phishing items (shortfall 194
  against 200 for two splits), 3 confirmed legitimate items (shortfall 797 of
  800), 0 Arabic, 5 of 11 undated, none double-annotated; 153,030 unannotated
  CrUX candidates. Open until the minimums are met. **Round 9 feasibility:
  public data is insufficient** ([corpus-feasibility.md](corpus-feasibility.md)). See
  [corpus-sources.md](corpus-sources.md); readiness checklist corpus-protocol §8
- [X] T523 Group-aware, time-split partition and SHA-256 seal, **implemented and
  tested on synthetic corpora** (`server/src/intel/eval/partition.ts`, 9 tests).
  No real holdout exists or is sealed
- [X] T524 Licences checked at source on 2026-11-25. CrUX is CC BY 4.0: usable
  with attribution. Majestic is **excluded** (conflicting site terms) unless it
  confirms in writing

## Phase M2-L — local implementation, synthetic data (authorised 2026-11-25)

All code is under `server/src/intel/`, `lib/domain/intel/` and
`lib/data/intel/`. Nothing is wired to a route, a screen or a scheduler.

- [X] T530 Server hostname validator and request schema. Since T543, every
  vector in `hostname-vectors-2.1` gives the recorded answer in Node **and** in
  workerd, with zero mismatches
- [X] T531 Static boundary tests (`boundaries.test.ts`, 9 checks)
- [X] T532 Per-source schema and migrations (`store/schema.ts`), on node:sqlite
  and local D1
- [X] T533 Lease and fencing (I5), recovery (I6), linear-history allocation (I4)
- [X] T534 Staging, structural and activation gates, CAS activation (I3)
- [X] T535 Quarantine: the verified protected zones, holds, `pending_review`,
  owner-only decisions, 72-hour escalation, flood gate (S25)
- [X] T536 Rollback with `rejected_content`; bounded GC; key rotation (P4 design)
- [X] T537 The single-snapshot reader query (including `pending_review` and
  long-hostname batching), per-source states, and the strict response schema
- [X] T538 Tests for all nine integrity scenarios
  (`integrity.test.ts`), plus quarantine, lookup, rotation and sync suites
- [X] T539 The licence-register mirror and gate. CERT Polska is refused for
  every real use, and nothing is fetched
- [X] T540 Flutter hostname extraction and normalisation over ada (vendored
  3.4.4, NDK build), plus the `IntelCheckRequest` body. **On the x86_64
  emulator (emulator-5554), every client vector matches under the real ada
  library**: 102 since v2.1. 5,000 consecutive parses run cleanly, and FR-24's
  existing device flows still pass (27 tests). The contract is embedded as
  base64, so no bidi-control code point appears in Dart source
- [ ] **T541 Physical-device run, owner-run.** Run
  `flutter test integration_test/intel_hostname_vectors_test.dart -d <device>`
  on at least one **physical arm64-v8a** Android device. Today only x86_64 has
  executed the library; arm64-v8a and armeabi-v7a are built and checked
  statically only. Emulator success doesn't establish physical-device
  compatibility. **Required before FR-25 ships.** Not blocked by staging
- [X] **T542 Focused M2-L security review** of the implementation
  (security-review §6). Five confirmed defects, F1–F5, plus hardening F6–F8.
  Each had a failing test first, and each is fixed
  (`test/intel/security_review.test.ts`; on local D1 in `intel.spec.ts`)
- [X] **T543 Server-side IDNA independent of the runtime (S30).**
  - tr46 7.0.0 is pinned exactly.
  - Local workerd's `URL` was found to accept all 19 malformed A-labels; the
    server now refuses them under workerd too.
  - Four ada/tr46 Bidi disagreements are recorded; each fails closed.
  - Contract `hostname-vectors-2.1`: 102 client, 63 server-only and 31 IDNA
    reference vectors.
  - No Punycode or IDNA code was written
- [X] **T544 Native dependency review** (`third_party/ada/README.md`):
  - licence: MIT elected, and the notice is registered in the app;
  - the exports reduced to five symbols;
  - path-free, reproducible builds, verified across a clean rebuild and a
    second checkout path;
  - ELF hardening and ABIs checked;
  - the FFI boundary hardened (non-ASCII fails closed);
  - an update procedure written.

  **Open, for the owner:** the app-wide licences screen, the Unicode-notice
  check, and T541
- [ ] **T545 Release requirement (round 6): open-source licence presentation.**
  The app shows every bundled licence, including ada's registered notice, on
  a reachable screen (for example `showLicensePage` from settings or about).
  This applies app-wide, not only to FR-25. Required before any release that
  contains `libphishguard_url.so`
- [ ] **T546 Release requirement (round 6): Unicode notice verification.**
  Decide, with a licence check, whether ada's Unicode-derived IDNA tables
  require the Unicode License v3 notice. If they do, register it alongside
  ada's MIT notice. Required before release

**Local evidence only.** node:sqlite and miniflare's D1 aren't production D1
(plan A14). Every assumption is re-verified in staging before G2b.

## Phase M2-S — staging (after G6 is effective, and with separate authorisation)

### Local-first (S-I = L, decided 2026-11-25), prepared on synthetic data

See [local-staging.md](local-staging.md).

- [X] **T547 Local staging environment, synthetic.**
  - The local-only test Worker (`staging/local_worker.ts`,
    `staging/env/wrangler.toml`): localhost only, local D1, `wrangler dev`
    smoke-tested.
  - The evaluation runner, with D1 write metering and fault injection.
  - Isolated out-of-repo storage, with `.gitignore` as a second defence.
  - The gated downloader, which currently refuses with `licence_not_final`.
  - The holdout guard.
  - Synthetic measurements at 10k, 50k and 150k (local-staging §2), and the
    free-plan projection (§3).
- [X] **T548 T522 work package prepared** (corpus-protocol §8.1). Collection
  isn't authorised; public evidence only.

**Real-feed evaluation: all preconditions recorded on 2026-11-25** (round 7).
G1, G2a, G3a and final G4 are recorded, so G6 is effective; the licence
register is updated; and the owner gave the separate authorisation, limited to
local staging and the approved `evaluationUseLimits`. The downloader reads
this marker line, which was written because the owner gave it:

REAL-FEED EVALUATION AUTHORISED BY OWNER ON 2026-11-25

**Not authorised under local-first:** T550, T551 and T554, which need a hosted
Cloudflare environment. **Without them, G2b and G3b can't be completed**,
unless you approve an alternative.

**Common precondition for every task below:** G1, G2a, G3a and final G4 are
recorded, which makes G6 effective (packet §7). Then there's an
infrastructure decision. **S-I** selects option L (local) and then F (a
Cloudflare Free account with a local sync). **S-E** allows the staging-only
lookup script. Option P (Workers Paid, $5 a month) needs a separate approval,
taken after T553. **No account is created by the assistant.** Order: L first
(T552, T553, T556, T558, a local T555), then F (T550, T551, T554, T555). T557
is independent.

**Stop conditions for every task:**

- any request would carry user-derived data;
- a feed response is outside `evaluationUseLimits`;
- a gate test fails;
- a cost appears that isn't in packet §9.

- [ ] **T550 Staging environment (option F)**
  - **Preconditions:** S-I = F, and S-E allowed. You create a Cloudflare
    **Free** account (or use an existing one) and give the operator machine a
    scoped API token.
  - **Steps:**
    1. A **separate** Worker script, `phishguard-intel-staging`, with its own
       `wrangler.staging.toml`. It never appears in the production
       `wrangler.toml`.
    2. Its entry exposes only the lookup over `lookup/check.ts` for synthetic
       load. It has no review or administration route, and no rate-limit
       Durable Objects.
    3. One D1 database, `intel-cert-pl-staging`.
    4. A staging-only HMAC key as a Workers secret.
    5. `workers.dev` only; no custom domain or zone.
    6. Workers Logs off, or limited to `requestId`, duration and error code.
  - **Evidence:**
    - the config files;
    - the dashboard settings, dated;
    - `boundaries.test.ts` extended to prove the production router still has
      no intel route.
  - **Exit:** `wrangler deploy --config wrangler.staging.toml --dry-run` is
    clean, then the deploy itself, with your go-ahead.
- [ ] **T551 Re-verify A1–A15 on production D1 and workerd (G2b evidence)**
  - Run `test-workers/intel.spec.ts`'s D1 cases (A1, A2, A11, rollback,
    quarantine, F2, F3) and the integrity scenarios against the remote D1.
  - Run the hostname contract through the deployed staging Worker, using
    synthetic hostnames only.
  - **Record production workerd's own `URL` behaviour** in the same form as
    `WORKERD_1_20260815_1_URL_BEHAVIOUR`.
  - **Exit:**
    - the server answers match the contract exactly;
    - every assumption is recorded true or false, with a date;
    - any false one comes back to you before G2b.
- [ ] **T552 First CERT Polska evaluation downloads (option L)**
  - **Status, 2026-11-25:** items 1 to 4 done on the first downloads
    (local-staging §7); A8 settled (the JSON carries `InsertDate`/`DeleteDate`);
    the category is **absent**, so `sourceCategory` is null. **Longitudinal
    observation continues** (§8); open until the churn has a week behind it.
  - **Within `evaluationUseLimits`:** at most one download per 30 minutes; the
    v2 `domains.txt`; the copy kept locally and never redistributed.
  - Then:
    1. Confirm A10 (the endpoint) and the format against `parseDomainList`.
    2. Settle **A8**: does any format, or `actions.log`, give per-entry listing
       times?
    3. Record the entry count N, the churn per fetch, and how often the content
       changes.
    4. Confirm the category wording.
  - **Stop if:**
    - the terms page has changed since 2026-11-25 (re-read it first);
    - the format isn't one domain per line;
    - the parse-error rate is above 1%. Report it; don't tune silently.
- [ ] **T553 Measured cost and thresholds (plan §7)**
  - **Status:** costs measured locally on real data (local-staging §7.1, §12),
    **not** hosted. Thresholds **proposed, not set**: [g7-proposal.md](g7-proposal.md) §3.
    R and A wait for ≥ 7 days of observation.
  - **Measure:**
    - CPU-ms and rows read and written per sync (initial, changed, unchanged);
    - the same per lookup, at p50 and p99, with synthetic load at 1k and 10k
      (100k only within the quota);
    - startup time with tr46.
  - **Set:** R, A, K, ε, the floor, the hold-flood limit, the size limits and
    the horizon H, from the T552 churn. Also decide residual risks 1–3
    (security-review §6.3).
  - **Output:** the cost model at 1k, 10k, 100k and 1M checks, and a
    recommendation on whether option F suffices or P is needed.
- [ ] **T554 P1–P3 evidence (G3b)**
  - Send a planted canary hostname (synthetic, e.g.
    `canary-<random>.example.com`) through the staging Worker.
  - Search Workers Logs, traces, analytics, D1 insights and query history for
    it.
  - Inventory every product enabled on the account.
  - **Exit:** the canary is found nowhere, and the inventory is dated.
- [ ] **T555 P4 rotation in staging, and P7 retention**
  - **Local status:** rotation run on real data (Node SQLite): 200 of 200 lookups
    matched; early key removal made the source unavailable. P7 retention periods
    **proposed** in local-staging §13. The remote-D1 part is not authorised.
  - `beginRotation`, then `runRekey`, then GC past H, then `finishRotation`,
    against the remote D1. Lookups must succeed throughout.
  - Removing the old key early must make the source *unavailable*, not
    silent (F5).
  - Propose P7, the retention period for tombstones and `rejected_content`.
- [ ] **T556 Operator-only review CLI**
  - **Local status:** done (`staging/eval/review_cli.ts`); local store only.
  - A local Node script that uses `review/decisions.ts` and
    `review/deadline.ts` through a D1 adapter (wrangler's remote binding),
    authenticated by the operator's own Cloudflare credentials.
  - It lists holds, releases or rejects them (a reason is required), and runs
    escalation.
  - **No Worker route.** The reviewer identity comes from the configured owner
    identity, never from user input.
- [ ] **T557 `.ישראל` zones**
  - Read ISOC-IL's binding rules for the Hebrew IDN TLD (v1.2) **as text**. The
    PDF couldn't be extracted on 2026-11-25.
  - Add a zone only with a section citation, and only with your approval.
  - Documents only; independent of staging.
- [ ] **T558 Scheduled sync, staging only**
  - **Local status:** done (`staging/eval/scheduled_sync.ts`); two cycles ran on
    local D1. It now survives a local transport error (§9).
  - **Option L or F:** a local scheduler calls the local Worker's
    `/__scheduled` handler (`wrangler dev --test-scheduled`) every 30 minutes,
    within `evaluationUseLimits`.
  - **Option P only:** a Cloudflare cron trigger on the staging script.
  - The production `wrangler.toml` stays without a cron.
  - Alerts go to the local sink.

## Phase M3 — evaluation

- [ ] T560 Development-set measurement
- [ ] T561 Propose production thresholds; **G7**
- [ ] T562 Holdout run, once; **G8** per source

## Phase M4 — endpoint and client (after G5 and G8)

- [ ] T570 The `/v1/intel/check-url` route over `lookup/check.ts`, with its own bucket
- [ ] T571 Client flow per D9-B: S01 action, paste, host choice, consent, result.
  **Hidden until G9**
- [ ] T572 A recording-fake test at the HTTP layer: only the hostname is ever sent
- [ ] T573 FR-24's regression suite byte-identical (AC-05-1)
- [ ] T574 Privacy item P5: dispute route

## Phase M5 — operations

- [ ] T580 Staleness monitoring, storage watermarks, billing and hold-age alerts
- [ ] T581 Licence re-verification cadence
- [ ] T582 Legal review (P8); G2b; G3b; **G9**

---

## Separate, non-blocking

- **T590** Government link-check portal: competitor assessment. **Future
  research; doesn't block Feature 005.**
- **Strategic Feature 6**, Official Reference Verification (future milestone 009, provisional): future research only.
- INCD inquiry and alternative-feed research **may not delay Feature 005.**

## Carried, unchanged

- **T442** (PRD PDF consolidation): pending.
- **T443** (brand-registry review): pending. All 15 registry domains remain
  provisional and are never ownership evidence.
