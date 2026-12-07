# Research: official reference verification (Feature 009)

**Date:** 2026-12-08. Only the source verification the implementation needs (owner
boundary 4). Every source below is named with what was and was not read.

## R1. Mixed-direction display of links and placeholders (done)

**Problem.** In a right-to-left paragraph, `https://parcel-il.example/[נתיב קישור הוסר]`
is split by the bidi algorithm. The left-to-right link is drawn, then the neutral `/[`
takes the paragraph direction, and the Hebrew placeholder is drawn to the link's
**left**, so the removed path appears before the scheme. Two adjacent placeholders run
together across a line break (screenshot `008-community-reports/flow/he-07-confirm.png`).

**Decision.** `isolateForDisplay(text)` in `lib/core/utils/bidi.dart` handles each link
and each placeholder:
- **A link:** each `http(s)://` link, extended over any bracketed placeholder directly
  attached to it, is wrapped in LRI…PDI. A link stops at whitespace and at any
  directional control from the message, so no isolate it opens can contain an
  attacker's control. Sentence punctuation stays outside.
- **A placeholder:** each bracketed token is wrapped in FSI…PDI.

**Display only.** It is used in read-only, non-selectable `Text` only: the FR-28
confirm step, the moderation list and the moderation detail. These are not changed:
- the editable fields, whose text is the evidence, and where invisible marks would
  shift the caret;
- the stored report;
- the FR-07 view-text modal, which is selectable, so copying would carry the marks.

**Evidence.** `test/unit/bidi_display_test.dart` covers:
- the exact marks, and that removing them returns the input;
- balance, and untrusted directional controls;
- the glyph order, laid out by the real paragraph engine. Without isolates the removed
  path sits left of the scheme; with them, the order is scheme, host, path, query.

The widget test asserts that the submitted report equals the editable text and holds no
marks.

**Alternatives rejected.**
- Changing the placeholder text inside links: that changes the evidence.
- A `TextEditingController.buildTextSpan` with marks: the caret offsets break.
- Per-span direction: Flutter has no per-span bidi isolation.

## R2. Postal item numbers: UPU S10 (documented)

**Source.**
- **The standard:** UPU standard S10, "Identification of postal items: 13-character
  identifier". The UPU publishes S10-12; the UPU catalogue lists a later revision,
  S10-13.
- **Read:** the public summary, en.wikipedia.org, "S10 (UPU standard)", revision
  1373861781, read 2026-12-08.
- **Not read:** the UPU's own PDF.

**Format as documented:**
- a two-letter service indicator;
- an eight-digit serial number;
- one check digit;
- a two-letter ISO 3166-1 alpha-2 country code.

**Check digit as documented:**
- weights 8, 6, 4, 2, 3, 5, 9, 7 on the serial, left to right;
- S = Σ digit × weight; C = 11 − (S mod 11); C = 10 → 0; C = 11 → 5.

The worked example 47312482 gives S = 200 and C = 9. The page's example RR 28704377 5 IN
gives S = 231 and C = 5. Both are unit tests.

**Decision.** Check the structure and the check digit only:
- **Country code:** not checked against a country list. The project has no maintained
  copy of the ISO list, and none is invented.
- **Service indicator:** not interpreted. The standard's allocation rules are not
  reproduced here.
- **What the result says:** a match means "well formed", not "exists".

**Recognition.**
- An uppercase S10 shape, optionally spaced as printed (`RR 123 456 785 IL`).
- A contiguous 13-character S10 in any case.
- A spaced lower-case form is not recognised, because English words around a
  nine-digit number would match.

**Who tracks it.** Recognition as an Israel Post item: Israel Post is the Israeli
postal operator that tracks S10 items in Israel. Third-party tracking sites say the same
(search results, 2026-12-08), but they are not authoritative. The wording therefore
says "a postal item number, which Israel Post tracks in Israel", not "issued by Israel
Post".

## R3. No documented format for Israel Police fine numbers or Israel Post domestic numbers

**Searched (2026-12-08).** A web search found the gov.il service page "תשלום קנסות
תעבורה" (`https://www.gov.il/he/service/police_fine_payment`) and related gov.il pages.
- **What the index shows:** the summaries say a payer needs the report number or the
  collection-file number.
- **What it doesn't show:** no summary states a length, structure or check digit.
- **Not read:** the pages themselves return HTTP 403 to automated reading, as recorded
  for gov.il since Feature 006 (`specs/006-israeli-scam-intelligence/source-register.md`).
- **Domestic postal numbers:** third-party tracking sites disagree on Israel Post's
  domestic formats (one gives an eight-digit number). They are not authoritative.

**Decision.** No format check for either. Both are found only by context, and the
result is "no documented format to check against". No length, prefix or checksum is
used, as owner boundary 1 requires. G-009-R item 2 asks the owner to re-check by hand.

## R4. Official destinations

| Id | Address | Identified from | Opened by the project? |
|---|---|---|---|
| `israel-post-home` | `https://www.israelpost.co.il/` | (1) Wikipedia, "Israel Postal Company", infobox website `www.israelpost.co.il` (search index, 2026-12-08); (2) pages of the same domain in the search index (`services.israelpost.co.il/...AboutUs`); (3) gov.il's customs service page says the Israel Post tracking number is used to trace a parcel (search summary) | **No.** HTTP 403 to automated reading (also 2026-11-25, Feature 006) |
| `israel-police-fine-payment` | `https://www.gov.il/he/service/police_fine_payment` | (1) the gov.il search-index entry titled "תשלום קנסות תעבורה" at this path; (2) gov.il is the government's own portal, and Israel Police's notices are published there (Feature 006 source register, rows for Israel Police) | **No.** HTTP 403 to automated reading |

**Decision.**
- **Addresses:** the home page for Israel Post. Its tracking page's path could not be
  confirmed, so no deeper path is guessed. For the fine, the gov.il service page whose
  path the index shows.
- **The record:** each records its sources, `identifiedOn` 2026-12-08, `openedByProject:
  false`, and `reverifyBy` 2027-03-08 (90 days).
- **Release:** G-009-R item 1 requires the owner to open each by hand and record it. A
  unit test fails if `reverifyBy` has passed, which forces a re-check before any release
  candidate.

**Alternatives rejected.**
- `https://israelpost.co.il/itemtrace`: its path is not confirmed.
- `police.gov.il`: its connection was reset in Feature 006, and the payment service is a
  gov.il service.

## R5. Context recognition

- **Fine numbers:**
  - **Trigger words:** a Hebrew word for a fine or report (`דוח`, `דו"ח`, `דו״ח`,
    `קנס`), with up to two prefix letters (`ו`, `ב`, `כ`, `ל`, `מ`, `ש`, `ה`). In
    English: `fine`, `ticket`, `penalty notice`, `citation`.
  - **The value:** after up to 25 non-digit characters, 5 to 15 digits, with single
    spaces or hyphens allowed between them.
  - **Gate:** listed only if the text also names the police or traffic (`משטרה`,
    `משטרת ישראל`, `תנועה`, `תעבורה`, `police`, `traffic`).
  - **Excluded:** phone shapes (a leading `0` with 9 or 10 digits, or `972`).
- **Non-S10 postal numbers:**
  - **Trigger phrases:** a tracking phrase (`מספר משלוח`, `מספר מעקב`, `מספר חבילה`,
    `מספר פריט`, `קוד מעקב`, `tracking number|no|code`, `parcel number`,
    `item number`, `shipment number`).
  - **The value:** 8 to 30 letters and digits with at least 6 digits.
  - **Gate:** listed only if the text names Israel Post (`דואר ישראל`, `חברת הדואר`,
    `הדואר` not followed by `האלקטרוני`, or `Israel Post`).
- **Deduplication** by organisation, kind and normal form. Sorted by position.
- **Not covered:** Arabic cues, municipal parking fines and other couriers. The
  section says so.

## R6. The handoff: a platform channel, not `url_launcher`

**Decision.** Channel `phishguard/official_site`, method `open`, argument `{id}`.
- **Opening:** `MainActivity` holds the map id → URL. It opens `ACTION_VIEW` with
  `CATEGORY_BROWSABLE`, and returns `true` if an activity started, `false` on
  `ActivityNotFoundException`.
- **Refusals:** it returns `false` for an unknown id, and refuses when the app is not
  debuggable (`FLAG_DEBUGGABLE`), which mirrors the Dart release gate.
- **Dart side:** it passes only `OfficialDestination.id`. A unit test reads
  `MainActivity.kt` and asserts its map equals the registry's id → URL pairs.

**Why.** A launcher that takes a string can open whatever string reaches it. This one
cannot open an address that isn't on both lists, and it needs no new dependency.

## R7. Verification architecture

`ReferenceVerifier`:
- **What it is:** `id`, `isSynthetic`, `offersCheck`, and `verify(candidate)` returning
  a `VerificationOutcome`.
- **Outcomes:**
  - `NotChecked`;
  - `VerificationUnavailable(reason)`;
  - `NoRecord(provenance)`;
  - `RecordFound(record)`, where a record carries a `RecordProvenance` (`synthetic` or
    `authorisedIntegration`).
- **Application:** each organisation maps to `NoIntegrationVerifier`, which has
  `offersCheck: false` and `verify → unavailable(noAuthorisedIntegration)`.
- **Development** (`dev/references/mock_verifiers.dart`): synthetic verifiers with
  three scenarios each (record, no record, outage).
  - **Postal numbers** use the ISO user-assigned country code `ZZ`, which no postal
    operator uses, so a synthetic number cannot be a real item.
  - **Fine numbers** start with `99900`. They are labelled synthetic; since nothing is
    sent, a coincidence harms nobody.
- **Invariants:** `RecordProvenance.authorisedIntegration` appears in `lib/` only in its
  definition and in the strings mapping, and never in `dev/`.

## R8. The evidence summary

A development card, `references_evidence_card.dart`, follows the released sections when
`!kReleaseMode && officialReferencesEnabled`. It is not a `CheckSection`, because
`EvidenceSummary.sections` holds released checks only (FR-27-10). It adds nothing to the
overview or the recommendations, and has its own key, `evidence-section-references`.
