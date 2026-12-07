# Feature Specification: Community scam reports (foundation) and interface language

**Feature Branch**: `008-community-reports`

**Created**: 2026-12-07

**Status**: Draft. Governed by PRD Amendment 006 (FR-28, FR-29), authorised 2026-12-07
**for local development and synthetic testing only**, and constitution v2.6.0.

**Covers**: FR-28 (community scam reports), FR-29 (interface language), US-09, S01
(language control and development entry), S07a to S07d, the development moderation
tool. Touches FR-04 and Constitution II (consent), IV (no false certainty), V (Hebrew
first, accessibility, NFR-08, NFR-09, NFR-14) and VI (data minimisation).

**Input**: owner instruction of 2026-12-07: "Implement an accessible in-app
Hebrew/English language switch. Preserve the selected language across app restarts
without storing sensitive user content. … Feature 008: Community Scam Detection … the
foundation of an independent, privacy-preserving Israeli community scam intelligence
system. Implement: a voluntary Report a Scam flow; local detection and removal of
sensitive personal information; a sanitized report preview that the user can review and
edit before consenting; a structured report model with evidence provenance; a local
development-only reporting and moderation workflow; duplicate detection, abuse
prevention and campaign grouping using synthetic test data; clear distinctions between
unverified community reports, reviewed evidence and verified intelligence; Hebrew and
English interfaces and Android emulator tests."

**Owner boundaries (2026-12-07):**

1. Never automatically upload user messages, collect background SMS, expose personal
   information, or treat community reports as verified evidence.
2. Real community data collection, external submissions, hosted storage and production
   deployment require separate explicit approval after a privacy review and a security
   review (gate G-008-R).
3. Feature 005 and 006 release gates stay intact.
4. No paid service, push, merge or production deployment.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Choose the interface language (Priority: P1)

A user who prefers English opens the app (Hebrew by default), taps the language control
on the home screen, and chooses English. The whole app switches to English, laid out
left to right. When they open the app again the next day, it is still in English. A
Hebrew message they paste is still shown right to left.

**Why this priority**: the owner asked for it first, and the community flow must work in
both languages.

**Independent Test**: start the app (Hebrew, right to left), switch to English, restart,
and confirm English, left to right. Switch back to Hebrew, restart, and confirm Hebrew.
Confirm that only the language code is stored.

**Acceptance Scenarios**:

1. **Given** a first start, **When** the home screen appears, **Then** it is in Hebrew,
   right to left.
2. **Given** the picker, **When** the user chooses English, **Then** every screen shows
   English text laid out left to right, and the picker closes.
3. **Given** English was chosen, **When** the app restarts, **Then** it starts in
   English.
4. **Given** either language, **When** a message is typed or pasted, **Then** the field
   takes the message's own direction (its first strong character). An empty field
   follows the interface.
5. **Given** a screen reader, **When** the user reaches the control, **Then** it is
   announced in both languages. The options announce their language names in their own
   language and say which one is selected.

---

### User Story 2 - Report a scam without exposing personal details (Priority: P1)

In a development build, a user who received a scam SMS chooses "Report a scam", pastes
the message and picks the channel, who it claimed to be from, and when it arrived. The
app removes personal details on the device: their name in the greeting, their ID number,
a card number, a one-time code, phone numbers and the personal part of a link. It then
shows exactly what the report would contain.

**Why this priority**: removal of personal details before any preview is the core
privacy promise of FR-28.

**Independent Test**: paste a synthetic message containing a greeting name, an ID
number, a card number, a phone number and a tracking link. On the review screen,
confirm each is replaced by a labelled placeholder, the removals are listed by category
and count, and the domain of the link is kept.

**Acceptance Scenarios**:

1. **Given** a message with an Israeli ID number (valid check digit), a payment card
   (valid Luhn), an IBAN, a one-time code near a code word, a greeting name, or a vehicle
   plate near a vehicle word, **When** the user continues to review, **Then** each is
   replaced by a placeholder and cannot be kept.
2. **Given** a phone number, an e-mail address or a link path, **When** the review
   appears, **Then** each is removed by default and offered with "Keep, it belongs to the
   sender, not to me".
3. **Given** a link, **When** the review appears, **Then** its domain is kept, and its
   query, fragment and user information are always removed.
4. **Given** the review, **Then** a notice says automatic removal can miss details and
   asks the user to read the text and delete anything personal.

---

### User Story 3 - Review, edit and consent to one report (Priority: P1)

On the review screen, the user edits the text and decides what to keep. They continue to
a confirmation that names the destination: the development queue in the app's memory,
from which nothing leaves the device. They tick an unticked confirmation and submit. The
submitted screen says the report is an unverified community report, and offers to
withdraw it.

**Independent Test**: from the review, edit the text, continue, and confirm the box is
unticked and submit is disabled. Go back and confirm nothing was submitted. Continue,
tick, submit, and confirm the queue holds exactly the reviewed text with tier
"unverified community report". Withdraw, and confirm the queue no longer holds it.

**Acceptance Scenarios**:

1. **Given** the user typed a new phone number into the reviewed text, **When** they try
   to continue, **Then** the app names the unresolved item and blocks continuing until
   it is removed or kept (where keeping is allowed).
2. **Given** the confirmation, **Then** its box is unticked, submit is disabled until it
   is ticked, and the screen shows the exact report.
3. **Given** the user cancels the confirmation, **Then** they return to the editable
   review and the queue is unchanged.
4. **Given** a submitted report, **Then** its tier is "unverified community report",
   shown by word and icon, and the user can withdraw it, which removes it from the
   queue.
5. **Given** too little content after removal, or the reporter's submission limit
   reached, **When** the user submits, **Then** the report is refused with the reason,
   and nothing is queued.

---

### User Story 4 - Moderate reports: duplicates, campaigns, tiers (Priority: P2)

A developer opens the development moderation tool. It shows synthetic reports, each
labelled synthetic, and the reports submitted in this session. Reports are grouped into
campaigns by shared domains and similar text. Each campaign shows how many distinct
reporters it has, per tier. Duplicates from the same reporter count once. Reports
naming a high-impact domain are held for review. A reviewer marks a report "reviewed
evidence" with reasons. A second, different reviewer marks it "verified intelligence"
by citing an authoritative published source.

**Independent Test**: with the synthetic queue, confirm the campaign grouping and the
per-tier distinct-reporter counts. Review a report as reviewer A. Try to verify it as
reviewer A and confirm it is refused. Verify it as reviewer B with a citation. Confirm
that adding more unverified duplicates never changes any tier.

**Acceptance Scenarios**:

1. **Given** two near-identical reports from one reporter, **Then** they are marked
   duplicates and the campaign counts one reporter.
2. **Given** reports sharing a link domain, or with similar text after removal of
   personal details, **Then** they are in one campaign.
3. **Given** a pending report, **When** a reviewer records a decision with at least one
   reason, and the residual personal-details check is clean, **Then** its tier is
   "reviewed evidence".
4. **Given** a reviewed report, **When** the same reviewer tries to verify it, **Then**
   it is refused. **When** a different reviewer verifies it with a complete citation,
   **Then** its tier is "verified intelligence" and the citation is shown with it.
5. **Given** any number of unverified reports in a campaign, **Then** no report's tier
   changes because of the count.
6. **Given** a report naming a high-impact domain, **Then** it is held ("held for
   review") until a reviewer decides.
7. **Given** a rejection, **Then** it records the reviewer and the reason, and the report
   is no longer evidence of any tier.

---

### User Story 5 - Release builds cannot collect reports (Priority: P1)

In a release build, or a development build without the development flag, there is no
"Report a scam" entry, route or moderation tool, and nothing names them.

**Independent Test**: pump the app without the flag and confirm no entry or route.
Static tests confirm the flag is forced off in release mode, and that no community code
imports a network or storage package.

### Edge Cases

- The message has only personal details: the report is refused for lack of content.
- The user edits a placeholder away or types new details: the final scan catches
  numbers and addresses; names they type are not detectable, and the notice says so.
- A 9-digit number that is both a valid ID and a landline shape is treated as an ID
  (never keepable).
- A link path with a long token or 5+ digits cannot be kept.
- Mixed Hebrew and English messages, and links inside Hebrew text, keep their order
  (hosts are bidi-isolated).
- 200% text: every step still shows its primary action.
- The app process ends: the development queue is gone, and nothing remains on disk.

## Requirements *(mandatory)*

### Functional Requirements

**FR-29, interface language**

- **FR-29-01**: Hebrew is the default interface language.
- **FR-29-02**: A control on S01, labelled in both languages, opens a single-choice
  picker between Hebrew and English. The current choice is exposed to screen readers.
- **FR-29-03**: The layout direction follows the language (right to left for Hebrew,
  left to right for English).
- **FR-29-04**: The choice persists across restarts. Only the language code is stored.
- **FR-29-05**: Message text fields take the direction of the message's first strong
  character, and follow the interface when empty or neutral.

**FR-28, community reports**

- **FR-28-01**: The flow exists only in development builds started with the development
  flag. Release mode forces the flag off. Without it, there is no entry, route or tool.
- **FR-28-02**: A report starts only from the user's explicit choice. Nothing is
  pre-filled from a check.
- **FR-28-03**: An on-device, deterministic detector finds:
  - Israeli ID numbers (check digit);
  - payment cards (Luhn), including "ending in" plus four digits;
  - IBANs (mod 97) and bank accounts (in context);
  - one-time codes (in context);
  - greeting names;
  - vehicle plates (in context);
  - phone numbers (Israeli and international);
  - e-mail addresses;
  - link paths, queries, fragments and user information.
- **FR-28-04**: The always-removed categories cannot be kept. Phone, e-mail and link path
  can be kept, one item at a time. A link path is not keepable when it contains 5 or more
  consecutive digits or a token-like segment.
- **FR-28-05**: The review shows:
  - the sanitised, editable text;
  - the removals by category and count (never the removed always-removed values);
  - the keepable items with their keep switches;
  - the structured fields;
  - what is never included;
  - the detector's limitation.
- **FR-28-06**: The final text is scanned again. Any unresolved item blocks continuing,
  and is named by category.
- **FR-28-07**: The confirmation names the destination ("the development queue in this
  app's memory; nothing leaves the device"). It shows the exact report, is unticked, and
  submit is disabled until it is ticked. Cancel returns to the review with nothing
  submitted.
- **FR-28-08**: A report record holds:
  - a random report id and the schema version;
  - the creation time, truncated to the hour;
  - the approved text, channel, sanitised claimed sender and received window;
  - indicators extracted on the device from the approved text;
  - the removal counts, the kept categories and an "edited" flag;
  - the consent record (text version, destination, hour);
  - provenance (origin, client, detector and extractor versions, synthetic flag);
  - a random reporter pseudonym.

  It never holds the original text, a removed value, the install token, a device id,
  location, contacts or an exact time.
- **FR-28-09**: Every item of a report states its origin, method and version: user
  statement, user-approved text, on-device extraction, reviewer, or published source.
- **FR-28-10**: Tiers are as follows.
  - **Unverified community report:** every new report.
  - **Reviewed evidence:** a reviewer decision with one or more reasons, and a clean
    residual check.
  - **Verified intelligence:** reviewed evidence plus a complete citation (publisher,
    title, publication date, retrieval date, reference) and a second, different
    reviewer.

  Rejected and withdrawn reports have no tier. Tiers are shown by word and icon.
- **FR-28-11**: Counts of reports, reporters or duplicates never change a tier.
- **FR-28-12**: Duplicates are exact (same normalised fingerprint) or near (text
  similarity at or above the near-duplicate threshold). The same reporter's duplicates
  count once.
- **FR-28-13**: Campaigns are connected groups of reports linked by:
  - a shared host;
  - a shared kept phone or e-mail;
  - text similarity at or above the campaign threshold.

  A campaign shows its distinct reporters per tier and its shared indicators, and no
  score.
- **FR-28-14**: Abuse controls:
  - per-reporter limits (3 per 10 minutes, 10 per 24 hours);
  - minimum content (20 letters or digits outside placeholders) and a maximum length
    (2,000 characters);
  - reports naming a high-impact host are held for review;
  - a burst flag at 5 or more reports in one campaign within 10 minutes.
- **FR-28-15**: The reporter can withdraw their report in the same session. Withdrawal
  deletes it from the queue.
- **FR-28-16**: Synthetic reports are labelled synthetic wherever shown, and use only
  reserved domains (`.example`, `.test`, `.invalid`) and fabricated numbers.
- **FR-28-17**: No community code imports a network, storage, AI or telemetry package.
  The queue lives in memory only.
- **FR-28-18**: Community reports do not appear in FR-02, FR-24 or FR-27 results, and no
  code outside the community feature reads them.
- **FR-28-19**: Every new string has Hebrew and English versions. Every screen meets
  NFR-08 and NFR-09 (labels, 48 dp targets, 4.5:1 contrast, 200% text).

### Key Entities

- **SensitiveMatch**: category, span, value (in memory only), keepable.
- **SanitisedText**: text, removals per category, keepable matches, kept values.
- **CommunityReport**: the record in FR-28-08, with `items()` giving every item and its
  provenance.
- **Indicator**: host, phone or e-mail, with provenance.
- **ModerationRecord**: status (pending, held, reviewed, verified, rejected), decisions
  (reviewer, action, reasons, citation, time), and the derived tier.
- **Campaign**: member report ids, shared indicators, distinct reporters per tier, and
  flags.

## Success Criteria *(mandatory)*

- **SC-01**: On the synthetic detection set, every planted always-removed item is
  removed (zero leaks), and no placeholder appears where none was planted in the
  negative cases.
- **SC-02**: Zero reports are queued without a ticked confirmation, across the refusal
  scenarios: cancel, back, unticked, unresolved item, too little content, rate limit.
- **SC-03**: No serialised report contains a removed value, the original text, the
  install token or an exact time.
- **SC-04**: The synthetic campaigns group as designed, with per-tier distinct-reporter
  counts matching the expected values, and no tier changes with count.
- **SC-05**: The emulator journey passes in Hebrew (RTL) and English (LTR), with
  screenshots of every step.
- **SC-06**: `flutter analyze` is clean, and the full regression suite passes.

## Assumptions

- Development reviewers are synthetic pseudonyms ("Reviewer A", "Reviewer B"). No
  account system exists.
- The high-impact host list in development is synthetic. The FR-25 high-impact set is
  not used (it is server-side and gated).
- Hosts are compared as written, lowercased, without IDNA conversion; this is a stated
  limitation of the development grouping.
- Names in free text outside a greeting are not detected; the review notice says so.
