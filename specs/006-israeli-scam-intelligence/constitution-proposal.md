# Proposed constitutional changes for FR-26 (v2.3.2 → v2.4.0, MINOR)

**Status, 2026-11-26: APPROVED subject to the round 13 corrections and APPLIED** as
constitution v2.4.0 (the corrected, authoritative text is in
`.specify/memory/constitution.md`; this file keeps the proposal as reviewed on
2026-11-25, which the corrections below supersede). `.specify/memory/constitution.md`
was changed. The owner approves or amends this text; only then is it applied
with its Sync Impact Report. Rationale: PRD Amendment 004
([../../docs/PRD_AMENDMENT_004_israeli_scam_intelligence.md](../../docs/PRD_AMENDMENT_004_israeli_scam_intelligence.md)).

**Owner ruling, round 12 (2026-11-25): Reading 1.** An explicitly owner-approved PRD Amendment file constitutes a PRD revision for the purposes of Constitution Principle VIII. T442 (the consolidated PRD) remains pending and remains required before academic submission. The ruling does **not** approve PRD Amendment 004 or constitution v2.4.0. Base version for this proposal: v2.3.2 (the clarification itself, a separate PATCH).

**Why MINOR:** it adds a capability and new obligations; it removes, inverts or
relaxes nothing. FR-24's text and constraints are untouched.

## 1. Principle VIII (MVP Scope Discipline): add, after the FR-25 paragraph

> FR-26 (on-device Israeli scam-pattern check, per PRD Amendment 004) is a
> `Should`: it MAY be developed, evaluated and tested, but MUST NOT be shipped or
> exposed in any user surface, including as an inactive button or a "coming
> soon" label, until its release gate (G-006-5 in
> specs/006-israeli-scam-intelligence/tasks.md) is recorded by the project
> owner. It is not an MVP release gate.

## 2. Principle V (Hebrew-First Design): replace the last sentence

Current:
> Input analysis MUST accept Hebrew, English, and mixed text; other languages
> MUST surface a clear limitation notice.

Proposed:
> Input analysis MUST accept Hebrew, English, and mixed text; other languages
> MUST surface a clear limitation notice. **Detection-language coverage** (the
> languages of message content a capability can examine) is distinct from the
> **interface languages** (Hebrew primary, English secondary). A capability MAY
> examine Arabic content where its evidence covers Arabic, without adding Arabic
> to the interface; it MUST then state, in the interface languages, which content
> languages it examined and that its Arabic coverage is limited to what its
> sources document.

## 3. Platform, Data & Service Constraints: add a constraint

> - **Scam-pattern intelligence (FR-26).**
>   1. **On the device only.** The check MUST run locally on text the user placed
>      in the input field, on an explicit action, and MUST transmit nothing. The
>      rule set ships in the app bundle; changing it is an app release. A
>      downloadable rule set requires its own amendment.
>   2. **Three tiers, kept apart.** Findings MUST be recorded as
>      `campaign_evidence`, `documented_pattern` or `similarity_observation`, and
>      each MUST be worded only as strongly as its evidence: `campaign_evidence`
>      establishes correspondence with a documented campaign artefact, not that
>      the message is fraudulent. No finding may be labelled verified, confirmed,
>      malicious, fraudulent or safe.
>   3. **No score, no level, no combination.** FR-26 MUST NOT emit a risk level
>      and MUST NOT be combined with FR-24, FR-25 or the AI analysis into a
>      score, level or merged result.
>   4. **Cited, dated, expiring rules.** A tier A or B rule MUST cite a retrieved
>      primary source with its publication date, a recorded licence or reuse
>      basis, and a review-due date. A rule past its review date MUST NOT be
>      applied. A rule MUST NOT be written from a source that could not be
>      retrieved, and campaign details MUST NOT be inferred beyond what the source
>      states.
>   5. **Absence is not safety.** The empty result MUST say that no documented
>      pattern was found and that this does not mean the message is safe.
>   6. **No persistence of message content.** FR-26 MUST NOT store the message or
>      a matched excerpt; any later saving of findings requires masking under
>      Principle VI.
>   7. **No user or community data** in rules or evaluation without a separate
>      privacy assessment and owner approval.
>   8. **No claim-versus-link finding from unverified ownership.** A finding that
>      a link's host does not belong to the body a message claims to be from MUST
>      be produced only from domain-ownership and message-channel-scope evidence
>      that the project owner has approved for that body. Provisional or
>      unreviewed registry entries are not evidence, and FR-26 MUST NOT keep a
>      second registry of domains.

## 4. Principle I (traceability)

No change of text: FR-26 and its US/screen identifiers are added to the PRD by
Amendment 004, and Spec Kit artefacts for milestone 006 cite them.
