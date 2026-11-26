# Feature Specification: Israeli Scam Intelligence (FR-26)

**Engineering milestone:** 006 · **Strategic feature:** 3
**Feature directory:** `specs/006-israeli-scam-intelligence/` · **Branch:** `006-israeli-scam-intelligence`
**Created:** 2026-11-25 · **Revised:** 2026-11-26 (round 13)
**Status: EFFECTIVE for local engine implementation and synthetic testing** (gate
G-006-1 recorded 2026-11-26). PRD Amendment 004
([../../docs/PRD_AMENDMENT_004_israeli_scam_intelligence.md](../../docs/PRD_AMENDMENT_004_israeli_scam_intelligence.md))
and constitution v2.4.0 are approved by the owner subject to the round 13
corrections, which this text applies. **Not effective for shipping or exposing
FR-26** (Principle VIII; G-006-5). T442 remains pending.
**Principle VIII reading:** Reading 1 (owner, round 12; constitution v2.3.2,
`8d8c713`): an explicitly owner-approved PRD Amendment file is a PRD revision.
**Supersedes:** [proposal.md](proposal.md) (kept for its research notes).

## Context

PhishGuard already has three independent ways to look at a suspicious message:
the AI analysis (FR-06, consented, server), the AI-free structural link check
(FR-24, offline, the link only) and the threat-list hostname check (FR-25,
consented, the hostname only). None of them uses what Israeli authorities
publish: **descriptions of how a campaign looks**: who it pretends to be, what it
demands, how it asks to be paid. FR-26 turns those published descriptions into
**deterministic, cited findings computed on the device**. It does not depend on
the link's domain being on any list. This specification makes **no claim about how
often** any list or check misses or catches Israeli scams.

## User Scenarios & Testing *(mandatory)*

### User Story 1 — A documented pattern is recognised in a pasted message (Priority: P1)

A user pastes an SMS saying it comes from a named authority and demands a payment
through a link. They choose "check for known Israeli scam patterns (on this
device)". Without anything leaving the phone, the app shows that the message
matches a pattern a named authority described, with the source, its date, and what
the pattern does and does not mean.

**Why this priority:** it is the capability's whole value: a cited finding that
does not rely on a list.

**Independent test:** with a synthetic rule pack holding one tier B rule, a
synthetic message that meets the rule yields exactly one `documented_pattern`
finding with its citation, and a network-recording fake observes no request.

**Acceptance scenarios:**
1. **Given** a message whose features meet a tier B rule, **when** the user runs
   the check, **then** one `documented_pattern` finding is shown with the source
   name, publication title and date, the rule's review date, the features that
   matched, and the sentence "a matching pattern is not proof that this message is
   a scam".
2. **Given** the same message, **when** the check runs, **then** no network
   request is made and nothing is written to storage.
3. **Given** a rule whose review date has passed, **when** the check runs, **then**
   that rule is not applied and the result states a coverage limitation naming the
   count of rules not applied for overdue review.

### User Story 2 — A published campaign artefact is found (Priority: P1)

A message contains a hostname, phone number or exact phrase that a source
published as part of a named campaign. The app says that the item **appears in**
that source's publication about that campaign, and explicitly not that the
message is fraudulent.

**Independent test:** a synthetic tier A artefact in the input yields one
`campaign_evidence` finding worded "appears in a publication by …". The wording
test (FR-26-04) finds no assertion of safe, malicious, verified, confirmed or
fraudulent in FR-26's own voice; the permitted negated disclaimers and attributed
source descriptions are allow-listed by template.

**Acceptance scenarios:**
1. **Given** a hostname listed by a tier A rule with `exact_host` scope, **when**
   the message contains a link to that host, **then** a `campaign_evidence`
   finding names the campaign, the source and the date.
2. **Given** a link to a **parent or sibling** of that host, **then** no tier A
   finding is produced (granularity, as in FR-25).
3. **Given** a phone number published by a source, **when** it appears with
   different formatting (spaces, dashes, +972 or 0 prefix, other digit systems),
   **then** it matches; a number differing by any digit does not, and neither does
   a number embedded in a longer digit sequence.

### User Story 3 — Nothing documented is found, or the check cannot say (Priority: P1)

**Acceptance:**
1. With a **valid pack and at least one applicable rule**, the result states that
   no documented pattern was found, that this does not mean the message is safe,
   which detection languages were examined, any coverage limitation, and the pack's
   version and date. It shows no reassurance, icon of safety or risk level.
2. With an **empty, invalid, unsupported, wholly expired or synthetic-in-production
   pack, or an unreliable clock**, the result is an explicit **unavailable** state
   naming the reason. It is never the "no documented pattern" result.
3. With a **valid pack that cannot examine something** (partly expired rules, a
   language no rule covers, no link-host parser on the device, text truncated by the
   field), the result lists each as a coverage limitation.

### User Story 4 — Arabic and mixed-language messages (Priority: P2)

A message in Arabic, or mixing Arabic, Hebrew and English, is examined by the
rules that have Arabic-language evidence, and the result says plainly how far
Arabic coverage goes. The interface stays Hebrew (or English).

**Acceptance:**
1. **Given** an Arabic message and a pack with no Arabic-language rule, **then**
   the result states that Arabic content was examined only for language-neutral
   artefacts (hostnames, phone numbers, exact published phrases).
2. **Given** Arabic text with tashkeel, tatweel, presentation forms or Arabic-Indic
   digits, **then** normalisation lets the same rule match as for the plain form.

### Edge cases

- A message claiming to be from a body that **genuinely** sends payment links: a
  tier B rule must distinguish it by a documented difference; if none is documented,
  no tier B rule is written (FR-26-08).
- Text with bidi controls, zero-width characters, presentation forms, fullwidth
  letters or mathematical alphanumerics inserted to evade matching: normalised for
  matching; the displayed text keeps its original order (NFR-14).
- A message over the engine's input bound: the check runs on the bounded prefix and
  says so as a coverage limitation.
- An empty or link-only input: the check runs; only artefact rules can apply, and
  the result says so.
- A rule pack that fails its integrity check: the check refuses to run
  (**unavailable**) and never runs with a partial pack.
- The device clock is wrong: review dates are judged against the **latest** of the
  device clock, the pack's build date, any trusted floor the app supplies and the
  latest time already judged in this process. A rollback cannot reach before those
  bounds; **it can still revive a rule whose real expiry has passed if the clock is
  set to a date after every bound and before its review-due date** (offline, nothing can
  detect this; repeated in each fresh process it keeps the rule active **indefinitely in
  real time**; the 180-day cap limits a rule's validity by its own dates, not what a
  rolled-back clock can do; only a newer app build ends it). The date
  used is part of the result. A clock behind a bound is a coverage limitation, and an
  unreadable clock is **unavailable** (plan §5a).

## Requirements *(mandatory)*

### Functional requirements

- **FR-26-01 (trigger):** The check MUST run only on an explicit user action on
  text already in the input field (S02), including text shared in under FR-23.
- **FR-26-02 (no transmission):** The check MUST make no network request and MUST
  NOT persist the message, any excerpt or any finding. No finding or message
  content is saved to history in the first release (D-006-4).
- **FR-26-03 (tiers):** Every finding MUST carry exactly one tier:
  `campaign_evidence` or `documented_pattern`. `similarity_observation` is
  **reserved** (D-006-2): a rule of that tier is invalid in the first pack schema
  and the engine never emits it.
- **FR-26-04 (wording):** Tier A wording states correspondence with a published
  artefact ("appears in …"); tier B wording states a match with a described pattern
  and that a match is not proof. FR-26 MUST NOT assert in its own voice that a
  message, link or artefact is safe, malicious, verified, confirmed or fraudulent,
  and MUST NOT emit a risk level. **Permitted:** accurate negations ("does not mean
  the message is safe"; "not verified") and attributed source descriptions ("the
  source describes the campaign as fraudulent"). A wording test enumerates every
  string and checks it against the prohibited words with an explicit allow-list of
  the two permitted template families.
- **FR-26-05 (citations):** Every tier A or B finding MUST show the source's name,
  the publication's title and date, and the rule's review-due date, from the pack.
  Citation information is **non-clickable text**; a suspicious indicator is never an
  actionable link (D-006-3).
- **FR-26-06 (expiry):** A rule past its review-due date MUST NOT be applied
  (clock rule in Edge cases). A rule's review-due date MUST NOT be more than 180
  days after its review date.
- **FR-26-07 (admission):** A tier A or B rule MUST NOT enter the **production**
  pack without a retrieved primary source, a recorded licence or reuse basis, and a
  separate owner review. A rule MUST NOT be written from an inaccessible source,
  and MUST NOT state campaign details, channel scope or ownership the source does
  not state (for example, an email-specific warning is not an SMS rule). Synthetic
  rules MUST NEVER be bundled as genuine campaign intelligence.
- **FR-26-08 (false-positive prevention):** A tier B rule MUST state the
  distinguishing feature that separates it from the impersonated body's genuine
  messages, MUST contain at least one condition on **sourced** content (a lexicon,
  a phrase or an artefact), and MUST produce no finding on the **rule-admission**
  legitimate set before admission. Generic urgency, a payment request or the mere
  presence of a link is **never** documented campaign evidence on its own.
- **FR-26-09 (granularity):** A tier A hostname matches only within the scope the
  source states (`exact_host` by default); a phone number matches only after
  canonicalisation to E.164 and not inside a longer digit sequence; nothing is
  promoted to a parent domain.
- **FR-26-10 (claim versus link):** **No claim-versus-link finding in the first
  release** (D-006-5). A later one is permitted only for a body whose ownership
  (its domains) **and** message-channel scope are verified and approved by the
  owner, with organisation-owned domains kept distinct from authorised third-party
  message hosts; provisional or unreviewed FR-24 registry entries are not evidence;
  no second registry of domains is kept; FR-24 is not modified (see
  [ownership-evidence-proposal.md](ownership-evidence-proposal.md)).
- **FR-26-11 (no duplication or combination):** FR-26 MUST NOT re-implement FR-24
  indicators or FR-25 lookups, and MUST NOT combine with them or with the AI
  analysis into any score, level or merged list. It reuses the existing Feature 005
  link-candidate extraction and host parser, unmodified.
- **FR-26-12 (absence, unavailability and incompleteness):** The "nothing
  documented found" result is available **only** for a valid pack with at least one
  applicable rule **and a fully examined message**, and MUST state that this does not
  mean the message is safe. Every other pack state is an explicit unavailable state or
  coverage limitation (User Story 3). **Exceeding any extraction or processing bound**
  (input, link candidates, phone-number runs, token length), or links present with no
  host parser, makes the analysis **incomplete**: findings found are reported, but the
  result MUST NOT offer the "nothing documented found" form.
- **FR-26-13 (languages):** The result MUST state the detection languages examined
  (Hebrew, Arabic, English) and any coverage limit, separately from the interface
  language.
- **FR-26-14 (normalisation and identifiers):** Natural-language matching MUST use one
  documented normalisation for rules and input (plan §3), **standards-compliant before
  release** (the current subset is temporary, synthetic development only).
  **Identifier canonicalisation is separate from natural-language normalisation:**
  hostnames are taken from the original text through the standards-based host parser,
  phone numbers by digit, space and dash folding only; natural-language folding MUST NOT
  merge distinct hostnames or numbers. Cross-script confusable observations MUST stay
  separate from exact artefact matching; displayed text MUST keep its original characters and
  order. Processing MUST be bounded in time and memory for any input.
- **FR-26-15 (integrity, not authenticity):** The bundled pack MUST carry a schema
  version, a build date and a SHA-256 checked at load against a constant compiled into
  the app; a failing, empty, unsupported or malformed pack MUST make the check
  unavailable. **The checksum establishes integrity only; it does not authenticate a
  publisher.** Authenticity rests on the pack shipping inside the signed app build; a
  pack delivered any other way needs a signature scheme and its own amendment.
- **FR-26-16 (inert links):** Links in the message stay non-clickable (NFR-13).
- **FR-26-17 (accessibility):** Hebrew-first RTL, TalkBack labels, 200% scaling,
  tier conveyed by word and icon, never colour alone (NFR-08, NFR-09, NFR-14).
- **FR-26-18 (hidden until release):** The capability MUST NOT be reachable from
  any public-facing surface until G-006-5 (Principle VIII).
- **FR-26-19 (scoped negation):** A rule that asks "is this message requesting X?"
  MUST scope any cancelling condition (a negation, reported speech, an in-application
  cue) to the **clause** that holds the request. A cancelling cue elsewhere in the
  message MUST NOT veto the request, and a request inside a quotation MUST NOT count.
  A message-wide negation MUST NOT be a rule's only protection against matching a
  warning. A negation is never evidence by itself.

### Key entities (on the device and in the bundle only)

- **Source:** publisher, title, URL, publication date, retrieval date, licence or
  reuse basis (quoted), independence note, archive hash of the retrieved copy.
- **Campaign:** id, impersonated body, sector, first documented date, sources.
- **Rule:** id, tier (A or B), campaign (A), conditions, scope, languages,
  distinguishing feature (B), review date, review-due date, reviewer, sources.
- **Pack:** schema version, pack version, build date, kind (`production` or
  `synthetic`), lexicons, rules, sources.
- **Finding (transient):** tier, rule id, matched features, citation; never stored.
- **Coverage limitation (transient):** a typed reason the check could not examine
  something.
- **Ownership record** (later, outside the first release): a reference to the
  shared ledger, never a copy of domains.

## Success Criteria *(mandatory)*

Three **separate** datasets are kept, with their separation recorded by hash list:
**development** (texts used to write rules), **rule admission** (legitimate and
other messages used to test a rule before admission), and a **final held-out
evaluation** set that is used once and **never to tune rules**.

- **SC-26-1:** Zero network requests and zero writes during any check
  (instrumented test); no AI dependency; no telemetry carrying user content.
- **SC-26-2 (false positives):** Zero observed tier A or B findings on the **final
  held-out legitimate-message set**, and a one-sided 95% upper bound of **at most
  0.5%** (D-006-1). For independent representative observations that needs at least
  **598** legitimate messages. Messages from one template or organisation are
  **dependent**: independence is established per template and per organisation
  cluster, the exact bound is claimed only at the level the data supports (for
  example per distinct template or organisation), and a figure obtained by a
  design-effect adjustment is labelled **approximate**, never exact. If the data
  cannot support the target, the claim is limited to what was measured.
- **SC-26-3a (recognition):** Recognition of **further messages of a campaign the
  pack documents**, on messages not used to write the rule, reported per campaign
  with its method label.
- **SC-26-3b (generalisation):** Recognition of **campaigns the pack never saw**
  (leave-campaign-out), reported separately and honestly, including a result of
  none. Neither 3a nor 3b is a release promise.
- **SC-26-4:** 100% of displayed tier A or B findings trace to a retrieved, dated,
  licensed source (audit test over the pack).
- **SC-26-5:** The check completes within **300 ms** on the reference device for a
  2,000-character message (target approved; **measured on the reference device,
  not assumed**; desktop test timings are not that measurement).
- **SC-26-6:** No claim-versus-link finding can be produced in the first release
  (test over the engine: no such rule kind exists).
- **SC-26-7:** An **empty, invalid, unsupported, wholly expired or
  synthetic-in-production** pack yields an unavailable state in every case (test),
  and **cannot satisfy SC-26-2, SC-26-3a, SC-26-3b or any release criterion**
  (an evaluation run over such a pack is recorded as "not evaluated").

## Assumptions

- Message text is available only as the user pasted or shared it; sender metadata
  is not available.
- A bundled pack is acceptable for the first release; freshness depends on app
  releases and the expiry rule shrinks coverage visibly if releases stop.
- **None of FR-24's registry is verified today**; the first release does not use
  it.

## Out of scope

Background reading of messages; OCR; voice; sender metadata; any network lookup;
tier C findings (D-006-2); claim-versus-link findings (D-006-5); saving findings or
message content to history (D-006-4); reference-number verification (Strategic
Feature 6, future milestone 009); user-reported or community-derived data (future,
separate approval); a merged verdict with FR-24, FR-25 or the AI analysis; a
downloadable rule pack.

## Owner decisions, round 15 (2026-11-26)

- `ScamCheckIncomplete` and the identifier-canonicalisation trade-off are **approved**;
  the 1,024-character token clamp and the other limits stay **provisional**.
- The offline clock design is accepted, **with a correction**: repeated rollback in fresh
  processes can keep an expired rule active **indefinitely in real time**; the 180-day cap
  limits a rule's validity by its own dates, not what a rolled-back clock can do. No
  network access or persistence is introduced (plan §5a).
- Full Unicode normalisation (T651) and physical-device performance verification (T652)
  remain **release requirements**.
- Proposal 1 (verification-code request) is approved **for continued research and
  synthetic testing, not admission or distribution**. **Negative conditions are scoped to
  the relevant clause, never a message-wide veto** (FR-26-19). A documented pattern is not
  proof of fraud.
- Language versions of a publication are **not** independent publishers.
- Commercial distribution stays **pending** until a defensible reuse basis exists; a
  permission request to the Bank of Israel was **submitted by the owner on 26 November 2026**; only an automated acknowledgment has been received, which is **not approval**.
- Genuine rule admission, corpus evaluation and production release stay separate from
  engine approval (G-006-2); unavailable sources must not indefinitely block the
  synthetic engine checkpoint.

## Owner decisions, round 14 (2026-11-26)

- The documented NFKC **subset** is accepted **temporarily, for synthetic engine
  development only**. **Standards-compliant Unicode normalisation is required before
  release** (an established, licensed implementation or reproducibly generated Unicode
  tables, not handwritten mappings): task T651.
- `crypto` 3.0.8 is approved as a runtime dependency; **no custom SHA-256**.
- Provisional limits approved: 20,000 code units, 500 rules, 64 candidates and
  1,024-character tokens.
- Payment-destination artefacts are **deferred** until their formats are specified.
- Cross-script confusable observations stay **separate** from exact artefact matching.
- **Reuse:** independently expressed factual descriptions and citations are approved
  for internal research; protected source expression is not reproduced and source
  documents are not distributed; where commercial reuse is uncertain a candidate stays
  **pending** (source-register §3). No organisation is contacted.

## Owner decisions (recorded 2026-11-26)

- **D-006-1:** maximum false-positive rate **0.5% at one-sided 95% confidence**,
  with the zero-observed-false-positive release requirement preserved; at least 598
  independent representative legitimate messages (SC-26-2).
- **D-006-2:** tier C **excluded** from the first release; preserved as a possible
  future capability.
- **D-006-3:** display source names, publication titles, dates and non-clickable
  citation information; suspicious indicators are never actionable links.
- **D-006-4:** no saving of FR-26 findings or message content to history in the
  first release; masked history may be considered later.
- **D-006-5:** no claim-versus-link findings in the first release.
- **SC-26-5:** the 300 ms target for 2,000 characters is approved, subject to
  measurement on the reference device.
