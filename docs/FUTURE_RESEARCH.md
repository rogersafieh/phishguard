# Future research and product goals

**Purpose:** record future directions the project owner has named, so they
aren't lost and aren't mistaken for approved work.
**Authority:** none. **Nothing here is specified, approved or scheduled.** Each
item needs its own PRD amendment, Spec Kit specification and governance gates
before any research or implementation begins (Constitution, "Spec-driven flow"
and the five preconditions for network-based verification).

---

## Numbering: strategic features and engineering milestones

**Recorded:** 2026-11-25, at the owner's instruction (round 10). Two numbering
schemes are kept apart. The application's name does not change.

| Scheme | What it numbers | Where it appears |
|---|---|---|
| **Strategic feature number** | A product capability on the owner's roadmap | Product and roadmap documents |
| **Engineering milestone number** | A Spec Kit feature directory and its work | `specs/NNN-*`, branches, tasks |

| Strategic feature | Engineering milestone | Status |
|---|---|---|
| **Strategic Feature 3: Israeli Scam Intelligence** | **Milestone 006** (`specs/006-israeli-scam-intelligence/`) | Specification drafting authorised 2026-11-25; **no implementation before approval** |
| **Strategic Feature 6: Official Reference Verification** | **Milestone 009** (`specs/009-official-references/`) | Specified under PRD Amendment 007, 2026-12-08: local development and on-device checks only; release needs G-009-R, any integration G-009-V |

Only the numbers the owner has assigned are recorded here; no other strategic
number is inferred. **Historical note:** earlier approved texts say "Feature 3"
for the deterministic URL evidence engine (PRD Amendment 002; the constitution's
v2.2.0 Sync Impact Report). That usage means **engineering milestone 003**
(`specs/003-url-verification`), not Strategic Feature 3. Those approved texts
are left unchanged.

---

## FR-1 — Strategic Feature 6: Official Reference Verification (future milestone 009, provisional)

**Recorded:** 2026-11-24, at the owner's instruction during Feature 005 M0.
**Status (updated 2026-12-08):** specified as milestone 009 under PRD Amendment 007
(`docs/PRD_AMENDMENT_007_official_reference_verification.md`), for local development,
on-device checks and synthetic testing only. The on-device part (extraction,
documented-format checks, official-site handoff) is built behind a development flag
(gate G-009-R). **Authorised integrations with Israel Post or Israel Police remain
unresearched and unauthorised** (gate G-009-V); the questions below still apply to
them.

### Objective

Verify references that appear in messages, such as parcel tracking numbers and
traffic-fine reference numbers, through **authorised official integrations**.
**Israel Post** and **Israel Police** are the first priorities.

This is **Strategic Feature 6**. Its engineering work, when authorised, is
provisionally **milestone 009** (owner, 2026-11-25).

### Epistemic rules (owner-stated, binding on any future specification)

1. **A valid reference doesn't establish that a message is authentic.**
   Fraudsters can quote real tracking or fine numbers, obtained from leaks or
   guessed. A successful lookup proves only that the reference exists.
2. **A missing record doesn't establish fraud.** A reference can be absent
   because of delay, a typing error, a system outage, an unsupported reference
   type, or the limits of the integration.

Any future result wording must state both rules, in the same spirit as FR-25's
*"a listing isn't proof; absence isn't safety"*.

### Questions a future specification would have to answer (not researched)

- Whether Israel Post and Israel Police offer **authorised** integrations at
  all, and on what terms. Scraping public web forms isn't an authorised
  integration.
- What leaves the device. A reference number can be personal data, linkable to
  a named recipient or a vehicle. This needs its own privacy review.
- How consent, rate limits and failures are handled.
- How the feature relates to FR-24, FR-25 and the AI analysis, without combining
  their evidence into a verdict.

---

## FR-2 — A unified link-check experience

**Recorded:** 2026-11-24 (owner decision D9).
**Status:** future goal.

FR-24 (structural check) and FR-25 (threat-list hostname check) have separate
entry points, so that FR-24 stays unchanged. Combining them into one flow is a
recorded future goal. It needs its own decision, and an amendment that says how
the two evidence types are shown together **without being merged into a score
or verdict**.

---

## FR-3 — Exact-URL threat intelligence

**Recorded:** 2026-11-24 (owner decision D10).
**Status:** not authorised.

FR-25 transmits only the hostname, so path-specific threats on shared hosts
can't be identified. Any capability that would match exact URLs transmits more
of the link. It **requires its own privacy assessment and owner authorisation**
under the five preconditions, and no part of Feature 005 provides them.

---

## Non-blocking product research already tracked elsewhere

- **T590 — Government link-check portal: competitor assessment**
  (`specs/005-threat-intelligence/tasks.md`). It doesn't block Feature 005.
- **Alternative threat-intelligence feeds, and the INCD inquiry**
  (`specs/005-threat-intelligence/licence-register.md`,
  `incd-inquiry-draft.md`, **not sent**). Neither may delay Feature 005.
