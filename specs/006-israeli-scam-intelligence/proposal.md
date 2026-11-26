> **Superseded.** Round 13 removed unsupported generalisations from the approved documents (for example claims about how often lists miss Israeli scams, and the comparison table's list-coverage row). Do not rely on this file for claims; see [spec.md](spec.md).

# Milestone 006 (proposal): Israeli Scam Intelligence

> **Superseded, 2026-11-25 (round 10)** by [spec.md](spec.md), [plan.md](plan.md), [tasks.md](tasks.md) and [source-register.md](source-register.md). Kept for its research notes. Numbering is now: **Strategic Feature 3**, engineering **milestone 006** (docs/FUTURE_RESEARCH.md). The numbering question in §10.1 is resolved.

**Status, 2026-11-25:** a **proposal for the owner's review**. **Nothing is
specified, approved or implemented.** It needs, in order: owner approval of this
scope, a PRD amendment, a constitution check, and a Spec Kit specification. No
code, no network call, no data collection and no hosted resource accompany it.
**FR-24 is not modified.** The research behind it was reading public pages only
(§9); no suspicious destination was visited.

## 1. The gap this closes

| Existing capability | Question it answers | What it cannot do |
|---|---|---|
| **FR-24** structural check (offline, per link) | Is the *link's shape* suspicious: lookalike of a verified brand, punycode, zone policy? | Say anything about what the *message* claims or asks for |
| **FR-25** threat-list check (hostname, consented) | Does a named list contain this *hostname*? | Help when the domain is new, which is the normal case for these campaigns (Unit 42 reports domains that are short-lived and churned daily) |
| **Feature 001** AI text analysis (consented, server) | A probabilistic reading of the whole text | Cite a source for what it says; be deterministic or auditable |
| **Official Reference Verification** (future, sixth strategic capability) | Does a tracking or fine *number* exist at the official body? | Not part of this proposal |

Israeli campaigns share **documented, repeatable features that do not depend on
the domain**: who the message claims to be, what it demands, how it asks to be
paid, and the structure of the message. Official bodies publish exactly these
descriptions even when they publish no hostname (the National Cyber
Directorate's Route 6 alert, the Bank of Israel's phishing guidance, police
warnings on fictitious traffic authorities). **Feature 006 would turn those
published descriptions into cited, deterministic findings**, so a user gets a
useful result for a domain that appears on no list.

## 2. The evidence standard (the core of the proposal)

Three tiers, kept apart in data, in wording and on screen. **No score, no level,
no verdict, and no tier is ever combined with another feature's evidence.**

| Tier | Name | What it is | Admission requirement | Wording rule |
|---|---|---|---|---|
| **A** | `campaign_evidence` | An artefact **in the message** that an independent authority has **published as part of a named campaign**: a sender number, a payment destination, a hostname or phrase listed in an advisory | An **official body** (INCD, police, a regulator, the impersonated organisation) or **two independent security researchers**, with date, citation and a retrieved primary copy | "This *appears in an advisory* by *X* dated *D* about *campaign C*." It **never says the message is a scam**. It says what was published |
| **B** | `documented_pattern` | A **combination of message features** that an authority describes as characteristic of a scam type | At least one authority citation **retrieved from its primary page** (a press report alone is not enough); rule written to the description, not wider | "This message *matches a pattern that X describes* (D): *a payment demand from a body that does not exist*." Then: "A matching pattern is not proof." |
| **C** | `similarity_observation` | A feature with **no citation** or a weak one: urgency words, a generic greeting, an unusual amount | None | Shown as "something to notice", **never** as a finding of fraud, and it **cannot raise or lower anything else** |

**Rules that bind every tier**

1. **A pattern match alone is never presented as proof of fraud.** Tier A and B
   wording states what was matched and who documented it.
2. **No match is never safe.** The no-match screen says documented patterns were
   not found and that this does not mean the message is safe (Principle IV).
3. **Citations are mandatory.** A rule with no citation cannot produce tier A or
   B. A finding shows its citation, date and the rule's review-due date.
4. **Independence.** Rules draw on advisories and researcher reports. They use
   **no CERT Polska data and no FR-25 listing as input**, and **do not depend on
   their effectiveness**. The corpus bottleneck in
   [corpus-feasibility.md](../005-threat-intelligence/corpus-feasibility.md)
   does not block this feature's rule admission.
5. **Rules expire.** Every rule carries a review-due date; an overdue rule is
   disabled, not shown (the licence-register discipline of Feature 005).
6. **The legitimate case is designed in.** Real Israel Post, bank, toll and
   government messages do contain links and payment requests. A rule must
   state what distinguishes the scam, and is tested against legitimate messages
   first (§7).

## 3. What would be recognised

Recognition is **deterministic and on the device**. The message text never
leaves the phone for this feature, so it needs no new transmission consent.

| Dimension | What is extracted | Example of a documented basis (to be retrieved from the primary page before admission) |
|---|---|---|
| **Claimed identity** | Which Israeli body the message says it is: Israel Post, Israel Police or the traffic-fines centre, Highway 6 / Carmel tunnels, a bank or card company, Bit / PayBox, gov.il / National Insurance / Tax Authority, Home Front Command, Yad2 | Police and press: an SMS from a fictitious "Israel Traffic Authority" demanding a 100-shekel fine; INCD: Route 6 debt SMS |
| **Claim against channel** | Whether the *link host* belongs to the claimed body, using the **existing verified-brand registry read-only** (single source of truth). **No new URL heuristics**: lookalike and zone logic stays in FR-24 | National Insurance: an address not ending in `gov.il` is not theirs; ISOC-IL, via press: genuine toll, postal and card messages come from `.il` domains. Both are **rules with exceptions** and are to be written as such |
| **Message structure** | A payment demand with a pay-now link; a small round fixed amount; a body that does not exist; an app-download request by SMS; a "your account is suspended, confirm details" notice | INCD: the Home Front Command sends no app links by SMS; Israel Police: a fake Bit or PayBox suspension notice |
| **Payment request** | The instrument and destination type: card number, OTP or CVV, a transfer to a private account for a "fine", a **return transfer of a "mistaken" payment**, gift cards, crypto, advance payment for a parcel or a sale | Bank of Israel: banks never ask for such details by email; Bank Hapoalim: check the Bit transfer status before any return transfer |
| **Campaign-specific evidence** | Exact sender identifiers, payment destinations, phrases and hostnames that an advisory published | Published IOCs, **matched locally** (§4), so no hostname is sent to anyone |

**Language.** Hebrew first, with Arabic and English rules from the start;
text normalisation covers niqqud, bidi control characters, Hebrew and Arabic
digits, and defanged forms. **Arabic rules are admitted only where a source
documents an Arabic-language campaign**; none was found in round 9
([corpus-feasibility.md](../005-threat-intelligence/corpus-feasibility.md) §1),
so Arabic starts with the identity and payment rules that are language-neutral
and is reported as a coverage gap, not hidden.

**Known blind spots, stated now:** the "message arrives inside an existing
GOV.IL thread" feature (INCD) is **invisible to a text check**; screenshots and
voice scams are out of scope; an attacker who knows the rules can reword.

## 4. Architecture sketch

- **On-device engine (Dart)**, no AI, no network at check time.
- **A signed, versioned rule pack** (declarative JSON: conditions over extracted
  entities and normalised phrases, plus citation, tier, review-due date). The
  server only **distributes** the pack as a static file; **no user data goes in
  either direction**. Adding the distribution endpoint amends the constitution's
  API-surface list.
- **Rule language, not code**, so a rule is reviewable against its citation.
  Every finding returns the rule id and the citation, so any result is
  explainable and any rule can be withdrawn without a release.
- **Separate presentation**, as FR-24 and FR-25 are: its own section and its own
  wording; no merged score. Unifying link-check experiences stays FR-2 (future).
- **Consent.** Local analysis transmits nothing, so it needs no transmission
  consent. If the user then chooses the existing AI analysis (Feature 001), that
  path keeps its own consent and is **not fed by or combined with** these findings.

## 5. How it differs from what exists (no duplication)

| | FR-24 | FR-25 | Feature 001 AI | **Feature 006** |
|---|---|---|---|---|
| Looks at | the link's structure | the hostname against lists | the whole text | **claims, demands and payment requests in the text** |
| Offline | yes | no | no | **yes** |
| Leaves the device | nothing | hostname | the text | **nothing** |
| Evidence | structural indicators | source-attributed listing | model reasoning | **cited published descriptions** |
| Works for a brand-new domain | partly | no | yes, uncited | **yes, cited** |
| Can say "verified" | no | no | no | **no**: "appears in an advisory" only |

## 6. Candidate initial campaigns (research, not admission)

From the public record read in rounds 8 and 9. **Each needs its primary page
retrieved and archived before any rule is admitted**; several official pages
returned 403 to automated reading, so the owner may need to supply them by hand.

| Campaign | Authority and date as found | Source quality today |
|---|---|---|
| Route 6 / toll debt SMS | INCD alert, 2026-06-17 | Press report (Srugim, Maariv); primary not read |
| Fictitious "traffic authority" fine, Israel Police impersonation | Police warning; press undated in results | Press; primary not read |
| Israel Post parcel (email, SMS) | Operation Red Deer 2022 to 2023 (security researchers); Unit 42, 2025-10-23 | Researcher reports read |
| Bank smishing, bank impersonation | Check Point 2019; Bank of Israel guidance (page dated 11/05/2026, day and month order ambiguous) | Primary pages read |
| Bit and PayBox suspension notices; return-transfer trap; money-mule recruitment | Israel Police (press); Bank Hapoalim guidance | Mixed |
| Yad2 impersonation with an app download | INCD, via press | Press |
| Home Front Command app-update SMS | INCD, via press | Press |
| Tax Authority and gov.il impersonation | Cato Networks 2026 on MuddyWater; National Insurance warnings | Researcher and press |

## 7. Evaluation and acceptance (proposal)

The same discipline as Feature 005, with the same statistics
([g7-proposal.md](../005-threat-intelligence/g7-proposal.md) §1: one-sided exact
bounds, cluster-adjusted):

- **First, false positives.** A corpus of **legitimate Israeli messages** (Israel
  Post, banks, toll operators, government, with links and payment requests) is
  the main test: **0 tier A or B findings** on it, with the sample size the
  exact bound requires. Legitimate message **templates published by the bodies
  themselves** are the starting point; user-donated messages need their own
  consent design and privacy review.
- **Then recall as a reported figure, not a promise.** Real scam texts are
  scarce for the same reasons as hostnames (§3 of the corpus-feasibility
  document). Evaluation is **leave-campaign-out**: a rule is tested on messages
  from a campaign it was **not** written from.
- **Synthetic tests only for rule logic** (does the engine match what the rule
  says); never as evidence of effectiveness, and never presented as such.
- **No coverage claim is made if the corpus cannot support it.** The release
  claim may be limited to "cited, documented patterns, with a measured false-
  positive bound", which is a smaller but honest claim.

## 8. Milestones (scope sizes, not dates)

| | Deliverable | Gate |
|---|---|---|
| M0 | PRD amendment, constitution check, specification; evidence standard and wording rules frozen | Owner approval |
| M1 | Rule schema, citation register, entity extractors, normalisation; synthetic tests | None needed beyond M0 |
| M2 | A first pack of **at most 8 campaigns**, each with a retrieved primary citation | Owner reviews each citation |
| M3 | Client engine and screen (Hebrew first, RTL, accessible, inert links) | Existing client gates |
| M4 | Legitimate-message corpus, false-positive bound, leave-campaign-out recall | Owner approves thresholds before any holdout run |
| M5 | Pack distribution, signing, rule expiry operations | Owner approves release |

## 9. Sources read for this proposal

Public pages only, by a fetch-only helper: Palo Alto Unit 42's global smishing
report (2025-10-23); Bank of Israel's phishing page; Srugim's report of the INCD
Route 6 alert (2026-06-17); search-result summaries of police, National
Insurance, Bank Hapoalim, Cato Networks and press reports. **Pages that returned
403 or 404 (Israel Hayom, the National Insurance English warning) were not
retried.** Press summaries are leads, not admissible citations (§2, tier B).

## 10. Risks and open questions

1. **Numbering.** `docs/FUTURE_RESEARCH.md` calls Official Reference Verification
   "Feature 6, the sixth strategic feature". You asked for this proposal as
   Feature 006 and for Official Reference Verification to stay the sixth
   strategic *capability*. I numbered this spec directory 006 as asked and
   **changed nothing** in FUTURE_RESEARCH.md. Please say how the two labels
   should be reconciled.
2. **Curation is a recurring cost.** Rules expire and campaigns change; a single
   developer must keep a pack current. The expiry rule limits the damage of
   neglect, but it makes the feature **shrink** if neglected.
3. **False-positive harm.** A wrongly matched legitimate bank notice teaches users
   to ignore the feature. This is why §7 starts with legitimate messages.
4. **Evasion.** A published pattern teaches attackers what to avoid. Tier B rules
   should be written to the documented *demand*, not to incidental wording.
5. **Quoting advisories.** Facts and citations only, never article text; terms
   differ by site and are recorded per source.
6. **Distribution endpoint** and **pack signing** need constitution and security
   review before M5.
7. **Arabic coverage** is a stated gap (§3).

## 11. Decisions requested

1. Approve the **three-tier evidence standard** and its wording rules (§2).
2. Approve **on-device, rule-based** as the architecture, with no AI in this path (§4).
3. Approve the **primary-source requirement** for tier A and B, accepting that
   some official pages must be supplied by hand (§6).
4. Reconcile the **numbering** (§10.1).
5. Authorise the PRD amendment and specification drafting, **only**, as the next step.
