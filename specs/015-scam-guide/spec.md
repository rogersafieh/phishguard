# Feature Specification: Scam types guide (S10)

**Feature Branch**: `015-scam-guide`
**Created**: 2026-12-23
**Owner**: Fares Elias
**Status**: Ready for review
**Covers**: FR-33 (PRD Amendment 009), US-12, screens S10 (guide list) and S10a (scam
type), reached from S01. NFR-08, NFR-09, NFR-13, NFR-14.
**Constitution**: v2.8.0 — Principles I, II, IV, V, VII, VIII.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Browse the common scam types (Priority: P1)

A user opens "Common scams in Israel" from Home and sees a list of scam types, each
with a one-line summary.

**Independent Test**: open the guide and confirm every type appears with its summary.

### User Story 2 - Read one scam type (Priority: P1)

Tapping a type opens its page: what it is, an invented example message, the warning
signs and what to do. From there the user can practise in the quiz or open the help
screen.

**Acceptance Scenarios**:

1. **Given** the list, **When** the user taps a type, **Then** its page shows the
   summary, the example (labelled as invented), the signs and the steps.
2. **Given** a type's page, **When** the user taps "Practise in the quiz", **Then** the
   quiz opens; "Back" returns to the page.
3. **Given** a type's page, **When** the user taps "What to do if I was scammed",
   **Then** the help screen opens.
4. **Given** an unknown type id in the route, **Then** the page says it was not found
   and offers the list.

### Edge Cases

- Example addresses are invented, plain text and isolated left to right.
- A Hebrew example in the English interface keeps its own direction.
- 200% text: everything scrolls.

## Requirements *(mandatory)*

- **FR-001**: Home MUST offer an entry to the guide.
- **FR-002**: The guide MUST cover at least: a parcel waiting for a fee, a fine or debt
  to an authority, a blocked bank account or card, "Hi Mom, this is my new number", a
  prize or draw, and an investment with guaranteed returns.
- **FR-003**: Each type MUST have, in Hebrew and English: a title, a one-line summary,
  an invented example message, at least two warning signs and at least two steps.
- **FR-004**: No example address may be a link; addresses are bidi-isolated and use
  reserved names.
- **FR-005**: The text MUST describe signs and never say that a message without them is
  safe (Constitution IV).
- **FR-006**: Each type's page MUST link to the quiz (FR-31) and to the help screen
  (FR-32).
- **FR-007**: The guide MUST work offline and store nothing.
- **FR-008**: Hebrew first with English, 200% text, labelled controls, 48 dp targets.

### Key Entities

- **Scam type**: id, title, summary, example, signs and steps (Hebrew and English).

## Success Criteria *(mandatory)*

- **SC-001**: From Home, any scam type's page is reached in two taps.
- **SC-002**: Every type is complete in both languages (automated test).
- **SC-003**: The guide passes the accessibility guideline tests in both languages.

## Assumptions

- The content is general guidance written for this project, not legal advice.
