# Feature Specification: Report draft (S12)

**Feature Branch**: `017-report-draft`
**Created**: 2026-12-28
**Owner**: Rojeh Safieh
**Status**: Ready for review
**Covers**: FR-35 (PRD Amendment 010), US-14, screen S12 (reached from S01),
NFR-08 and NFR-09 (accessibility), NFR-14 (numbers left to right).
**Constitution**: Principles I, II, IV, V, VI, VII.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Get an organised description of what happened (Priority: P1)

A user who was targeted by a scam opens "Prepare a report" from Home. They pick the
type of incident and how contact was made, set the date, tick what they did (clicked a
link, installed an app, gave details, entered a card, gave a code, sent money), and
optionally add an amount, the sender, a link and their own words. They tap "Create the
draft" and read an organised text.

**Independent Test**: fill the form with a parcel scam over WhatsApp, a clicked link and
350 shekels paid, and confirm the draft lists each fact once, in Hebrew.

**Acceptance Scenarios**:

1. **Given** an empty form, **When** the user creates the draft, **Then** a valid draft
   appears that says no details were given and no money was sent.
2. **Given** a link, **Then** the draft writes it as `hxxps://a[.]example` so it cannot
   be tapped by mistake, and the screen says so.
3. **Given** a 16-digit card number or a 9-digit ID number in the sender, link or description, **Then**
   the draft replaces it with a note, and the screen says other details remain.
4. **Given** the English interface, **Then** the draft is in English.

### User Story 2 - Copy or share it (Priority: P1)

The user taps Copy and the whole draft is on the clipboard, or taps Share and the system
share sheet opens with the same text. The user picks the recipient. If the share sheet
cannot open, the screen says so and suggests Copy.

### User Story 3 - Go back and change it (Priority: P2)

"Back to editing" returns to the form with everything still filled in. "Who to report
to" opens the help screen (S09).

## Edge Cases

- Allow up to nine whole shekel digits and up to two decimal places.
  Preserve 9.90, accept 9,90 and grouped 1,200, and omit blank or zero amounts.
  Invalid input blocks the preview and shows a localised correction hint.
- Direction marks and zero-width characters carried by a paste are removed.
- Fields are cut to fixed limits (sender 100, link 200, description 600).
- A 10-digit phone number is not mistaken for an ID, and 12 or 20 digits are not a card.
- Leaving the screen discards the draft; nothing is saved.

## Requirements *(mandatory)*

- **R1**: the draft is made only from what the user entered and fixed sentences.
- **R2**: the app sends nothing; the only outward paths are Copy and the share sheet,
  both started by a tap.
- **R3**: the draft says it is a draft and not an official complaint, and never says it
  is anonymous.
- **R4**: nothing is stored or logged.
- **R5**: Hebrew (default) and English, 200% text size without overflow.

## Success Criteria

- **SC-1**: the builder has unit tests for every field, for masking and for cleaning.
- **SC-2**: a source scan fails the build on a network, storage or telemetry import, on
  logging, on a second clipboard use, or on any share path other than the existing one.
- **SC-3**: widget tests cover the form, the draft, Copy, Share, a share failure and
  200% text size.
