# PRD Amendment 004 — Israeli Scam Intelligence (FR-26)

**Status, 2026-11-26: APPROVED by the owner, subject to the corrections of round
13, which are applied in this text.** Approved on 2026-11-26 together with
constitution v2.4.0
([specs/006-israeli-scam-intelligence/constitution-proposal.md](../specs/006-israeli-scam-intelligence/constitution-proposal.md)).
Approval permits **local engine implementation and synthetic testing** only
(gate G-006-1). It does **not** permit shipping or exposing FR-26 in any user
surface (Constitution Principle VIII; gate G-006-5), and it approves no domain,
no channel-scope record and no genuine rule.

**Principle VIII reading (owner, round 12, Reading 1):** an explicitly
owner-approved PRD Amendment file constitutes a PRD revision for the purposes of
Constitution Principle VIII (constitution v2.3.2, commit `8d8c713`). **T442 (the
consolidated PRD) remains pending and remains required before academic
submission.**

**Numbering** ([FUTURE_RESEARCH.md](FUTURE_RESEARCH.md)): this is **Strategic
Feature 3, Israeli Scam Intelligence**, delivered as **engineering milestone 006**
(`specs/006-israeli-scam-intelligence/`).

**Amends:** PRD §7 (new FR-26, priority `Should`), §8, §10 (S02 gains one
on-device action; one new result view), §11 (new entities, on the device and in
the app bundle only). **Does not change:** FR-01 to FR-25, the AI analysis
(FR-06), the FR-24 structural check, or the FR-25 threat-list check.

## 1. Why

Israeli scam messages can be described by **what they claim and what they ask
for**: a body that is being impersonated, a demand (a fine, a toll debt, a
delivery fee, a "suspended" account), and a way to pay. Official bodies publish
descriptions of exactly these, often without naming any domain. FR-26 turns
**published, cited descriptions** into **deterministic findings on the device**.
It is a different kind of evidence from FR-24 (the link's structure) and FR-25
(a hostname's presence on a list), and it does not depend on either. This
amendment makes **no claim about how often** any list or check misses or catches
Israeli scams; that is not established.

## 2. FR-26 (approved text)

**FR-26: On-device Israeli scam-pattern check (`Should`).** On explicit request,
the app checks the text in the input field, **on the device, without
transmitting it**, against a bundled, versioned set of rules derived from
**published sources**, and shows any findings in **two tiers** that keep their
evidentiary strength. A third tier is reserved for the future.

| Tier | Code | Establishes | Does not establish | First release |
|---|---|---|---|---|
| A | `campaign_evidence` | That the message contains an artefact (a hostname, a phone number or an exact published phrase) that a named source **published as part of a documented campaign** | That this message is fraudulent | Yes |
| B | `documented_pattern` | That the message matches a **combination of features** a named source describes as characteristic of a scam type | That the message is a scam | Yes |
| C | `similarity_observation` | That the message has a feature **worth noticing**; no source claim | Anything about fraud | **Excluded** (D-006-2); reserved as a possible future capability |

Binding rules:

1. **No score, no risk level, no verdict.** FR-26 output is not a report (`דוח`)
   and never uses `low`, `medium` or `high` (Constitution IV).
2. **No combination** with FR-24, FR-25 or the AI analysis into any score, level
   or merged list.
3. **Every tier A or B finding shows its source name, publication title and date,
   and the rule's review date.** A rule past its review date is not applied.
4. **Wording.** FR-26 MUST NOT assert, in its own voice, that a message, link or
   artefact is *safe*, *malicious*, *verified*, *confirmed* or *fraudulent*.
   Accurate negations ("this does not mean the message is safe"; "not verified")
   and **attributed** descriptions of a source ("the source describes this
   campaign as fraudulent") are permitted. A tier A finding says only that the
   artefact **appears in** the named source's publication.
5. **Unavailable is not "no match".** A rule pack that is empty, invalid,
   unsupported, wholly expired, synthetic in a production build, or loaded with an
   unreliable clock produces an explicit **unavailable** state. A pack that is
   valid but partly expired, or that cannot examine some content (a language, a
   link host, truncated text), produces an explicit **coverage limitation**. Only a
   valid pack with at least one applicable rule can produce "no documented pattern
   was found", and that result says it does not mean the message is safe.
6. **Nothing leaves the device.** The rules ship with the app; updating them is an
   app release. Nothing is persisted: no message, excerpt or finding (D-006-4).
7. **No claim-versus-link finding in the first release** (D-006-5). A later one
   may be produced only where the owner has approved the body's ownership **and**
   message-channel scope evidence; provisional registry entries are not evidence.
8. **Detection-language coverage** (the languages of the *messages* the rules can
   read: Hebrew, Arabic, English) is distinct from the **interface languages**
   (Hebrew primary, English secondary). Arabic detection coverage is only as wide
   as the Arabic-language sources documented, and the result says so.
9. **Citations are text.** Source names, titles, dates and URLs are displayed as
   non-clickable text; suspicious indicators never become actionable links
   (D-006-3).

## 3. Scope of the first release

- Priority campaigns, **only where a primary source can be retrieved and cited**:
  Israel Police and traffic fines, Israel Post and parcels, Highway 6 and toll
  roads, Israeli banks and card companies, government services.
- Out of scope: reading any message store (Constitution II), screenshots and
  OCR, voice scams, sender metadata the user did not paste, any network lookup,
  tier C findings, claim-versus-link findings, saving findings or message content
  to history (masked history may be considered later), any reference-number
  verification (Strategic Feature 6, future), user-reported or community data (a
  future capability requiring separate privacy and governance approval), a
  downloadable rule pack.

## 4. Acceptance (summary; full criteria in the specification)

- **False positives:** zero observed tier A or B findings on the final held-out
  legitimate-message set, with an **upper bound of at most 0.5% at one-sided 95%
  confidence**. For independent representative observations that requires at
  least **598** legitimate messages. Messages from one template or organisation
  are **not** independent: the bound is claimed at the level the data supports
  and is labelled approximate where independence is unsupported.
- **Recognition and generalisation are different claims**, measured and reported
  separately: recognising further messages of a campaign a rule documents, and
  recognising a campaign the rules never saw. Neither is a release promise.
- **Datasets are separate:** development, rule admission, and a final held-out
  evaluation set that is never used to tune rules.
- **An empty rule pack cannot satisfy any effectiveness or release criterion.**
- Every displayed finding traceable to a retrieved, dated, licensed source.
- The check completes within **300 ms for a 2,000-character message** on the
  reference device (target approved; subject to measurement).

## 5. Dependencies and open items

- **No dependency on T443 for the first release.** FR-24's brand registry is
  provisional (13 entities, none approved, no usable domain) and is not used. A
  later claim-versus-link finding needs the owner's approval of each body's
  domains and message-channel scope
  ([ownership-evidence-proposal](../specs/006-israeli-scam-intelligence/ownership-evidence-proposal.md)).
- Primary-source retrieval: several official sites refused automated reading on
  2026-11-25. Where a page cannot be retrieved, **no rule is written from it**;
  manual retrieval by the owner is approved.
