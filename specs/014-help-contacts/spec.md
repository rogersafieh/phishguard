# Feature Specification: Help and emergency contacts (S09)

**Feature Branch**: `014-help-contacts`
**Created**: 2026-12-23
**Owner**: Fares Elias
**Status**: Ready for review
**Covers**: FR-32 (PRD Amendment 009), US-11, screen S09 (help, reached from S01),
NFR-08 and NFR-09 (accessibility).
**Constitution**: v2.8.0 — Principles I, II, IV, V, VI, VII, VIII.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Know what to do after a scam (Priority: P1)

A user who answered a scam message opens "Help and emergency contacts" from Home and
sees, in order, the steps that matter: stop contact, call the bank, change passwords,
report to 119, file a police complaint if money was sent, warn the family.

**Independent Test**: open the screen and confirm the steps appear in order, in Hebrew
and in English.

### User Story 2 - Reach the right number in one tap (Priority: P1)

The screen lists the official numbers (Israel Police 100, Israel National Cyber
Directorate 119), each with when to call it. Tapping "Call 119" opens the phone's
dialler with 119 filled in; the call starts only when the user presses call. For the
bank, the screen says to use the number on the back of the card, not one from a
message.

**Acceptance Scenarios**:

1. **Given** the help screen, **When** the user taps "Call 119", **Then** the dialler
   opens with 119 and no call is placed by the app.
2. **Given** no dialler can open, **When** the user taps a number, **Then** a message
   says so and shows the number to dial by hand.

### User Story 3 - Keep one trusted person at hand (Priority: P2)

The user saves one person they trust (name and Israeli phone number). It is shown on
the help screen with "Call", "Edit" and "Delete". It is stored on this phone only.

**Acceptance Scenarios**:

1. **Given** no trusted person, **When** the user adds one with a valid name and
   number, **Then** it appears on the screen and is still there after a restart.
2. **Given** an invalid number, **When** the user saves, **Then** an error explains
   the expected format and nothing is saved.
3. **Given** a trusted person, **When** the user deletes it and confirms, **Then** it
   is removed from the phone.

### Edge Cases

- Spaces and dashes in a typed number are accepted and removed.
- A stored value that is not a valid number (tampered or old) is ignored.
- 200% text: everything scrolls, nothing is cut off.

## Requirements *(mandatory)*

- **FR-001**: Home MUST offer an entry to the help screen.
- **FR-002**: The screen MUST show the after-a-scam steps in order, in Hebrew and
  English.
- **FR-003**: The screen MUST list Israel Police (100) and the Israel National Cyber
  Directorate (119), each with when to call it.
- **FR-004**: Tapping a number MUST open the system dialler with that number
  (`ACTION_DIAL`). The app MUST NOT place a call and MUST NOT request a phone
  permission.
- **FR-005**: If the dialler cannot open, the app MUST say so and show the number.
- **FR-006**: The screen MUST tell the user to call the bank on the number on the back
  of the card or from the bank's official site, not a number from a message.
- **FR-007**: The user MAY save one trusted person: a name (1 to 40 characters) and an
  Israeli phone number (`05XXXXXXXX`, a landline `0X...`, or `+972...`). It MUST be
  stored only in the app's private preferences and MUST be deletable with
  confirmation.
- **FR-008**: The screen MUST make no network request.
- **FR-009**: Hebrew first with English, 200% text, labelled controls, 48 dp targets.

### Key Entities

- **Official contact**: id, number, name and when-to-call text (Hebrew and English).
- **Trusted contact**: name and normalised phone number; stored on the phone.

## Success Criteria *(mandatory)*

- **SC-001**: From Home, a user reaches the dialler with 119 filled in within two taps.
- **SC-002**: In 100% of tests, tapping a number places no call (dialler only).
- **SC-003**: A saved trusted person survives a restart; a deleted one does not.
- **SC-004**: The screen passes the accessibility guideline tests in both languages.

## Assumptions

- 100 and 119 are the correct public numbers in Israel as of 2026-12-23.
- Android only (PRD §12); the dialler handoff is an Android intent.

## Privacy

The trusted person's name and number are personal data the user enters on purpose.
They are kept in the app's private preferences on this phone, never sent, never
logged, and deleted by "Delete" or by uninstalling the app.
