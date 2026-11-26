# Feature 006 approval checkpoint (round 11)

**Status, 2026-11-26 (updated after the owner's review): DECIDED.** The owner
reviewed this packet and approved PRD Amendment 004 and constitution v2.4.0
**subject to corrections**, ruled Reading 1 (round 12), answered D-006-1 to D-006-5
and O-1 to O-5, and G-006-1 was recorded. The outcome, and where each correction was
applied, is in [g-006-1-record.md](g-006-1-record.md). **The verbatim texts below are
the packet as reviewed on 2026-11-25 and are superseded where the corrections
differ**; the authoritative texts are the current PRD amendment, spec, plan, tasks and
`.specify/memory/constitution.md` (v2.4.0). T442 remains pending.

Written for: the project owner.

## 1. How Principle VIII and the pending PRD revision affect authorization

**The rule (Principle VIII as in the working tree: v2.3.1 text plus the proposed v2.3.2 sentence, last three lines of the paragraph; verbatim):**

~~~~markdown
### VIII. MVP Scope Discipline
The MVP MUST implement screens S01 (Home), S02 (Input & Scan), S03 (Report),
S04 (History), and S06 (Settings & Privacy), plus FR-01 through FR-17, FR-23
(inbound shared-text intake, per PRD Amendment 001), FR-24 (AI-free URL
structural check, per PRD Amendment 002), and NFR-01 through
NFR-15. The AI consultation chat (S05, FR-19), QR camera scanning (FR-18), history
free-text search (FR-20), statistics (FR-21), and fraud-alert feed (FR-22) are
post-MVP ("Should" / "Could" in PRD §7) and MUST NOT be implemented, shipped, or exposed
as inactive buttons in the MVP. iOS and Web are out of scope for the MVP (PRD §12).
FR-25 (threat-intelligence link check, per PRD Amendment 003) is a `Should`: it MAY
be developed, evaluated and tested, but MUST NOT be shipped or exposed in any user
surface — including as an inactive button or a "coming soon" label — until its
production-enablement gate (G9 in specs/005-threat-intelligence/tasks.md) is
recorded by the project owner. It is not an MVP release gate, and its absence MUST
NOT block an MVP release.
Any request to add work outside this envelope requires an amendment to this constitution
and a PRD revision before Spec Kit specs for it may be created. An explicitly
owner-approved PRD Amendment file (docs/PRD_AMENDMENT_NNN_*.md) constitutes a PRD
revision for the purposes of this principle; the consolidation of the PRD (T442)
remains separately required before academic submission and does not gate Spec Kit
specs.
**Rationale:** The single-developer timeline (PRD §14, §15) only permits the Must slice
to reach KPI quality. Visible-but-dead features mislead evaluators during the demo.
~~~~

**What it means for FR-26.** FR-26 is outside the MVP envelope, and, unlike
FR-25, no constitutional text accommodates it. So **two prerequisites** apply
*before Spec Kit specs for it may be created*:

1. **An amendment to the constitution.** Proposed as v2.4.0 (MINOR), §3 below.
   Not applied: `.specify/memory/constitution.md` is unchanged at v2.3.1.
2. **A PRD revision.** The PRD of record is a PDF at v1.0 (18.11.2026) that the
   repository cannot regenerate. PRD Amendments 001 to 003 are Markdown files that
   *govern the sections they name*. **T442**, the consolidation of the amendments
   into the PRD, is **pending, and which of its two paths applies is itself
   open** (tasks.md of milestone 004). PRD Amendment 004 is drafted (§2 below),
   **not approved**.

**Owner ruling, round 12: Reading 1.** An explicitly owner-approved PRD Amendment
file constitutes a PRD revision for Principle VIII; T442 remains pending and the
consolidated PRD remains required before academic submission. **The ruling does not
approve PRD Amendment 004 or constitution v2.4.0.** The two readings, for the record:

| Reading | Meaning | Consequence |
|---|---|---|
| **1. Precedent** | An approved PRD Amendment file is a PRD revision, as accepted for FR-23, FR-24 and, with constitution v2.3.0, FR-25 (Feature 005 proceeded while T442 was open). T442 stays a separate, pending consolidation that gains FR-26 rows (T602 records them) | Milestone 006 may start its specification phase once the owner approves Amendment 004 and constitution v2.4.0 and records G-006-1. **T442 is not complete and is not marked so** |
| **2. Strict** | "PRD revision" means the consolidated PRD, so T442 must be done first | Milestone 006 specs cannot take effect until T442's open path question is answered and the consolidation is done. This blocks 006 on a document task whose route is unresolved |

**Recording.** The ruling is recorded in the constitution as v2.3.2 (committed as
`8d8c713`), in PRD Amendment 004's header, in the milestone 006 spec,
tasks and constitution proposal, and in Feature 005's tasks.md (round 12). The drafts
are still excluded from the Feature 005 commits. **T442 is not marked complete.**

## 2. PRD Amendment 004 and FR-26 (proposed): full text

~~~~markdown
# PRD Amendment 004 — Israeli Scam Intelligence (FR-26)

**Status, 2026-11-25: PROPOSED.** Drafted at the owner's instruction (round 10:
"Authorize Feature 006 specification drafting"). **Not approved.** Under
Constitution Principle VIII, a Spec Kit specification for this work takes effect
only once this amendment and the constitutional change proposed beside it
([specs/006-israeli-scam-intelligence/constitution-proposal.md](../specs/006-israeli-scam-intelligence/constitution-proposal.md))
are approved. No implementation is authorised.

**Owner ruling, round 12 (2026-11-25): Reading 1.** An explicitly owner-approved PRD Amendment file constitutes a PRD revision for the purposes of Constitution Principle VIII. T442 (the consolidated PRD) remains pending and remains required before academic submission. The ruling does **not** approve PRD Amendment 004 or constitution v2.4.0.

**Numbering** ([FUTURE_RESEARCH.md](FUTURE_RESEARCH.md)): this is **Strategic
Feature 3, Israeli Scam Intelligence**, delivered as **engineering milestone 006**
(`specs/006-israeli-scam-intelligence/`).

**Amends:** PRD §7 (new FR-26, priority `Should`), §8, §10 (S02 gains one
on-device action; one new result view), §11 (new entities, on the device and in
the app bundle only). **Does not change:** FR-01 to FR-25, the AI analysis
(FR-06), the FR-24 structural check, or the FR-25 threat-list check.

## 1. Why

Israeli scam messages are recognisable by **what they claim and what they ask
for**: a body that is being impersonated, a demand (a fine, a toll debt, a
delivery fee, a "suspended" account), and a way to pay. Official bodies publish
exactly these descriptions, usually without naming any domain. The domains
themselves are new and short-lived, so a list lookup (FR-25) usually has nothing
to say about them. FR-26 turns **published, cited descriptions** into
**deterministic findings on the device**, useful even when the link's domain is
on no list.

## 2. FR-26 (proposed)

**FR-26 — On-device Israeli scam-pattern check (`Should`).** On explicit request,
the app checks the text in the input field, **on the device, without
transmitting it**, against a bundled, versioned set of rules derived from
**published sources**, and shows any findings in three tiers that keep their
evidentiary strength:

| Tier | Code | Establishes | Does not establish |
|---|---|---|---|
| A | `campaign_evidence` | That the message contains an artefact (a hostname, a phone number, a payment destination or an exact phrase) that a named source **published as part of a documented campaign** | That this message is fraudulent |
| B | `documented_pattern` | That the message matches a **combination of features** a named source describes as characteristic of a scam type | That the message is a scam |
| C | `similarity_observation` | That the message has a feature **worth noticing** | Anything about fraud; it carries no source claim |

Binding rules:

1. **No score, no risk level, no verdict.** FR-26 output is not a report (`דוח`)
   and never uses `low`, `medium` or `high` (Constitution IV).
2. **No combination** with FR-24, FR-25 or the AI analysis into any score, level
   or merged list.
3. **Every tier A or B finding shows its source, publication date and the rule's
   review date.** A rule past its review date is not applied.
4. **No match is never safe.** The empty result says that no documented pattern
   was found and that this does not mean the message is safe.
5. **Nothing leaves the device.** The rules ship with the app; updating them is an
   app release.
6. **No claim-versus-link finding without verified ownership.** A finding that a
   link's host does not belong to the body a message claims to be from may be produced
   only where the owner has approved that body's domains **and** its message-channel
   scope. Provisional registry entries are not evidence. Otherwise the result says the
   check could not be made.
7. **Detection-language coverage** (the languages of the *messages* the rules can
   read: Hebrew, Arabic, English) is distinct from the **interface languages**
   (Hebrew primary, English secondary). Arabic detection coverage is only as
   wide as the Arabic-language sources documented, and the result says so.

## 3. Scope of the first release

- Priority campaigns, **only where a primary source can be retrieved and cited**:
  Israel Police and traffic fines, Israel Post and parcels, Highway 6 and toll
  roads, Israeli banks and card companies, government services.
- Out of scope: reading any message store (Constitution II), screenshots and
  OCR, voice scams, sender metadata the user did not paste, any network lookup,
  any reference-number verification (Strategic Feature 6, future), user-reported
  or community data (a future capability requiring separate privacy and
  governance approval).

## 4. Acceptance (summary; full criteria in the specification)

- Zero tier A or B findings on the legitimate-message evaluation set, with the
  sample size the exact one-sided bound requires.
- Recall reported per campaign, evaluated leave-campaign-out; **not** a release
  promise.
- Every displayed finding traceable to a retrieved, dated, licensed source.

## 5. Dependencies and open items

- **No dependency on T443 for the first release.** FR-24's brand registry is
  provisional (13 entities, none approved, no usable domain) and is not used. A
  later claim-versus-link finding needs the owner's approval of each body's
  domains and message-channel scope
  ([ownership-evidence-proposal](../specs/006-israeli-scam-intelligence/ownership-evidence-proposal.md)).
- Primary-source retrieval: several official sites refused automated reading on
  2026-11-25. Where a page cannot be retrieved, **no rule is written from it**.
~~~~

## 3. Proposed constitution v2.4.0 changes: full text

~~~~markdown
# Proposed constitutional changes for FR-26 (v2.3.2 → v2.4.0, MINOR)

**Status, 2026-11-25: PROPOSED, NOT APPLIED.** `.specify/memory/constitution.md`
is unchanged. The owner approves or amends this text; only then is it applied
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
~~~~

## 4. G-006-1: gate list and the proposed decision text

**The gate table as drafted (verbatim):**

~~~~markdown
## Gates

| Gate | Decision | Status |
|---|---|---|
| **G-006-1** | PRD Amendment 004, constitution v2.4.0, spec and plan approved; D-006-1 to D-006-5 answered. **Principle VIII reading: ruled, Reading 1 (round 12)**: an approved amendment is the PRD revision; T442 stays pending | **Pending** (the ruling does not approve Amendment 004 or v2.4.0) |
| **G-006-2** | Engine reviewed: normaliser, extractors, matcher, pack loader, on synthetic tests | Pending |
| **G-006-3** | Each admitted rule reviewed against its retrieved source | Pending |
| **G-006-4** | Legitimate-message set and thresholds frozen before the held-out run | Pending |
| **G-006-5** | Release decision | Pending |
| **G-006-6** | Ownership evidence: the owner has approved each body's domains and message-channel scope that FR-26-10 may use. **Optional for the first release** | Pending |
~~~~

**G-006-1, proposed text of the decision the owner would record:**

> **G-006-1 (governance).** Recorded only when the owner has: (a) approved PRD
> Amendment 004 (FR-26); (b) approved constitution v2.4.0 and had it applied with
> its Sync Impact Report; (c) [done: Reading 1 ruled in round 12] and (d)
> answered D-006-1 to D-006-5. G-006-1 **does not complete T442**, **does not
> approve any domain**, and **does not authorise implementation**: each of
> G-006-2 to G-006-6 needs its own recorded decision. Until it is recorded, no
> Spec Kit specification for milestone 006 takes effect, nothing about milestone
> 006 is committed as governance, and no code is written.

## 5. Open decisions D-006-1 to D-006-5 (verbatim, as revised in round 11)

~~~~markdown
## Open decisions for the owner

- **D-006-1:** the false-positive limit for SC-26-2 (candidate 0.5%, as Feature 005).
- **D-006-2:** whether tier C is shown at all in the first release (proposed:
  collapsed, off by default).
- **D-006-3:** whether citation links may be opened from the app (proposed: no,
  text only, first release).
- **D-006-4:** whether findings may later be saved to history (masked) or never.
- **D-006-5 (revised, round 11):** FR-24's registry holds **13 entities** (11 banks,
  the Postal Bank, Israel Post) and **no approved entity and no usable domain**; it
  has no Israel Police, Highway 6 operator or government body. It is therefore
  **not verified ownership evidence**, and FR-26-10 is unavailable for every body.
  The ledger design, the evidence rules and the owner's decisions O-1 to O-5 are in
  [ownership-evidence-proposal.md](ownership-evidence-proposal.md). Recommended:
  ship the first release **without** claim-versus-link (tier A and B only) and build
  the ownership track under its own gate (G-006-6). No domain is approved by this
  specification.
~~~~

## 6. The three-tier evidence requirements

**The tier table (PRD Amendment 004 §2, verbatim) is in §2 above.** The
requirements that bind each tier (spec FR-26-03 to FR-26-09, verbatim):

~~~~markdown
- **FR-26-03 (tiers):** Every finding MUST carry exactly one tier:
  `campaign_evidence`, `documented_pattern` or `similarity_observation`.
- **FR-26-04 (wording):** Tier A wording states correspondence with a published
  campaign artefact ("appears in …"); tier B wording states a match with a
  described pattern and that a match is not proof; tier C is shown only as
  "something to notice". No surface may use verified, confirmed, malicious,
  fraudulent or safe for FR-26 output, and FR-26 MUST NOT emit a risk level.
- **FR-26-05 (citations):** Every tier A or B finding MUST show the source's name,
  the publication's date, and the rule's review-due date, from the rule pack.
- **FR-26-06 (expiry):** A rule past its review-due date MUST NOT be applied
  (clock rule in Edge cases).
- **FR-26-07 (admission):** A tier A or B rule MUST NOT enter the pack without a
  retrieved primary source, a recorded licence or reuse basis, and an owner
  review. A rule MUST NOT be written from an inaccessible source, and MUST NOT
  state campaign details the source does not state.
- **FR-26-08 (false-positive prevention):** A tier B rule MUST state the
  distinguishing feature that separates it from the impersonated body's genuine
  messages, and MUST produce no finding on the legitimate-message set before
  admission.
- **FR-26-09 (granularity):** A tier A hostname matches only within the scope the
  source states (`exact_host` by default); a phone number matches only after
  canonicalisation to E.164; nothing is promoted to a parent domain.
~~~~

**The admission workflow every rule must pass (plan §5, verbatim):**

~~~~markdown
## 5. Evidence admission workflow (for each rule)

1. Retrieve the primary source; record URL, publisher, publication date,
   retrieval date and a SHA-256 of the retrieved copy (kept outside the repo).
2. Record the licence or reuse basis, quoted (facts and citations only; no text
   copied beyond a published phrase a tier A rule needs).
3. Record independence (the source's own body, a regulator, or a researcher; not
   derived from CERT Polska or any feed under evaluation).
4. Write the rule **only to what the source states**; write the distinguishing
   feature (tier B).
5. Run it against the legitimate-message set: any finding blocks admission.
6. Owner review, recorded in the pack (`reviewedBy`, `reviewedOn`); set the
   review-due date (proposed: 6 months for tier B, 3 months for tier A).

**An inaccessible source produces no rule.** It stays in
[source-register.md](source-register.md) as a lead.
~~~~

## 7. Initial campaign source register (verbatim)

~~~~markdown
# Milestone 006 — source register (leads, not rules)

**Status, 2026-11-25.** **No rule has been admitted.** Every row below is a
**lead**: a place where a primary source may exist. A rule is written only after
the admission workflow ([plan.md](plan.md) §5) has retrieved, dated and licensed
the primary source. **Where a source could not be read, nothing is inferred
from it**, and its details are not filled in from press summaries.

Pages were read with a fetch-only helper; no suspicious destination was visited.

## Priority campaigns

| Priority | Lead | What is known, and from where | Primary source read? | Can a rule be written today? |
|---|---|---|---|---|
| Israel Police / traffic fines | Police warning on SMS impersonating the police and the traffic-fines centre; press on a fictitious "Israel Traffic Authority" and a 100-shekel fine | Press and search summaries only | **No**: the police site reset the connection twice; no police page read | **No** |
| Israel Post / parcels | Unit 42 global smishing report (2025-10-23) lists Israel among countries, with 1 Israel Post-branded indicator; Operation Red Deer (2022 to 2023, email and malware) | Unit 42 page read; Red Deer via press | **Partly**: Unit 42 read; Israel Post's own site returned 403 | Tier A for the 1 indicator **after** a licence decision (repository GPL-3.0); no tier B yet |
| Highway 6 / toll roads | National Cyber Directorate alert, 2026-06-17: a toll-debt SMS appearing inside an existing GOV.IL thread | Srugim's report, read | **No**: the Directorate's page was not reachable (gov.il 403) | **No** (and the thread feature is invisible to a text check) |
| Banks and card companies | Bank of Israel phishing page (last updated 11/05/2026, day and month order ambiguous): pretexts and requested details; Check Point 2019 Israeli-bank smishing report | Bank of Israel page read | **Yes** (Bank of Israel) | Tier B **candidate**: the page states banks never ask for such details by email; needs a distinguishing feature and the legitimate-set test |
| Government services | National Insurance warnings ("an address not ending in gov.il is not ours", via press); Cato Networks on a Tax Authority impersonation (MuddyWater, 2026) | Press; Cato via a reposting site | **No** for National Insurance (an English warning page returned 404) | **No** until a primary page is read |
| Bit / PayBox | Bank Hapoalim's Bit guidance (search summary): Bit never asks for identification details by reply; check a transfer's status before a return transfer | Search summary only | **No** | **No** |
| Arabic-language campaigns | None found | n/a | n/a | **No**: Arabic coverage starts with language-neutral features only |

## What the owner may need to supply

Official pages that refuse automated reading (gov.il, Israel Post, Israel
Police) can be saved by hand from a browser and added with their URL and date;
the admission workflow then applies unchanged.

## Licence notes

- Bank of Israel: no reuse statement in the page text read; its terms page was
  not read. **To be read before admission.**
- Unit 42: no reuse sentence found in the text read; the IOC repository is
  GPL-3.0. Owner decision on recording a published hostname as a fact.
- Press: facts and citations only, never text (round 8 register).
~~~~

## 8. Proposed acceptance criteria

**Success criteria (spec, verbatim):**

~~~~markdown
## Success Criteria *(mandatory)*

- **SC-26-1:** Zero network requests and zero writes during any check (instrumented test).
- **SC-26-2:** Zero tier A or B findings on the legitimate-message evaluation set,
  with an exact one-sided upper 95% bound at or below the owner's limit (method as
  in Feature 005's G7 proposal §1; sample size from it).
- **SC-26-3:** Per-campaign recall reported on held-out campaigns
  (leave-campaign-out), with its method label. **Not a release promise.**
- **SC-26-4:** 100% of displayed tier A or B findings trace to a retrieved,
  dated, licensed source (audit test over the pack).
- **SC-26-5:** *Candidate target, owner to confirm:* the check completes within
  300 ms on the reference device for a 2,000-character message. Measured, not
  assumed.
- **SC-26-6:** With the registry as it stands (no approved entity, no usable
  domain), **no claim-versus-link finding can be produced for any body**
  (zero-capability test), and the ownership data has no free-text domain field
  that could diverge from FR-24's registry (reference-integrity test).
~~~~

**User stories with their acceptance scenarios (spec, verbatim):**

~~~~markdown
### User Story 1 — A documented pattern is recognised in a pasted message (Priority: P1)

A user pastes an SMS saying it comes from the traffic-fines centre and demands a
small payment through a link. They choose "check for known Israeli scam
patterns (on this device)". Without anything leaving the phone, the app shows
that the message matches a pattern a named authority described, with the
source, its date, and what the pattern does and does not mean.

**Why this priority:** it is the capability's whole value: useful output for a
brand-new domain.

**Independent test:** with a rule pack holding one synthetic tier B rule, a
synthetic message that meets the rule yields exactly one `documented_pattern`
finding with its citation, and a network-recording fake observes no request.

**Acceptance scenarios:**
1. **Given** a message whose features meet a tier B rule, **when** the user runs
   the check, **then** one `documented_pattern` finding is shown with the source
   name, publication date, the rule's review date, the features that matched,
   and the sentence "a matching pattern is not proof that this message is a scam".
2. **Given** the same message, **when** the check runs, **then** no network
   request is made and nothing is written to storage.
3. **Given** a rule whose review date has passed, **when** the check runs,
   **then** that rule is not applied and the result lists it as "not applied:
   review overdue" in the details.

### User Story 2 — A published campaign artefact is found (Priority: P1)

A message contains a hostname, phone number or payment destination that a source
published as part of a named campaign. The app says that the item **appears in**
that source's publication about that campaign, and explicitly not that the
message is fraudulent.

**Why this priority:** the strongest evidence the feature can give, and the
easiest to over-state.

**Independent test:** a synthetic tier A artefact in the input yields one
`campaign_evidence` finding worded "appears in a publication by …"; the words
verified, confirmed, malicious, fraudulent and safe never appear.

**Acceptance scenarios:**
1. **Given** a hostname listed by a tier A rule with `exact_host` scope, **when**
   the message contains a link to that host, **then** a `campaign_evidence`
   finding names the campaign, the source and the date.
2. **Given** a link to a **parent or sibling** of that host, **then** no tier A
   finding is produced (granularity, as in FR-25).
3. **Given** a phone number published by a source, **when** it appears with
   different formatting (spaces, dashes, +972 or 0 prefix), **then** it matches;
   a number differing by any digit does not.

### User Story 3 — Nothing documented is found (Priority: P1)

**Acceptance:** the result states that no documented pattern was found, that
this does not mean the message is safe, which detection languages were examined,
and the rule pack's version and date. It shows no reassurance, icon of safety or
risk level.

### User Story 4 — Arabic and mixed-language messages (Priority: P2)

A message in Arabic, or mixing Arabic, Hebrew and English, is examined by the
rules that have Arabic-language evidence, and the result says plainly how far
Arabic coverage goes. The interface stays Hebrew (or English).

**Acceptance:**
1. **Given** an Arabic message and a rule set with no Arabic-language tier B
   rule, **then** the result says that Arabic content was examined only for
   language-neutral features (published artefacts, payment and link structure).
2. **Given** Arabic text with tashkeel, tatweel or Arabic-Indic digits, **then**
   normalisation lets the same rule match as for the plain form.

### User Story 5 — Things to notice (Priority: P3)

Features without a source claim (urgency wording, a generic greeting) appear only
in a separate, collapsed "things to notice" list, never as findings, and never
change anything else on the screen.
~~~~

## 9. Official-domain ownership

Separate proposal: [ownership-evidence-proposal.md](ownership-evidence-proposal.md).
It contains **no domain and approves none**; FR-24 is unmodified (registry SHA-256
and the empty diff of `server/src/url/` are stated there).

## 10. Outcome (2026-11-26)

1. PRD Amendment 004: **approved subject to corrections (applied)**.
2. Constitution v2.4.0: **approved subject to corrections (applied)**.
3. Principle VIII: **Reading 1** (constitution v2.3.2, `8d8c713`). T442 pending.
4. D-006-1 to D-006-5 and O-1 to O-5: **answered** (spec "Owner decisions";
   ownership proposal §8).
5. **G-006-1: recorded.** It permits local engine implementation and synthetic
   testing. G-006-2 to G-006-6 remain pending.
