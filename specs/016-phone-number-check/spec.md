# Feature Specification: Phone number check (S11)

**Feature Branch**: `016-phone-number-check`
**Created**: 2026-12-28
**Owner**: Rojeh Safieh
**Status**: Ready for review
**Covers**: FR-34 (PRD Amendment 010), US-13, screen S11 (reached from S01),
NFR-08 and NFR-09 (accessibility), NFR-14 (numbers left to right).
**Constitution**: Principles I, II, IV, V, VI, VII.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - See what a number's format shows (Priority: P1)

A user got a message or a call from a number. They open "Check a phone number" from
Home, type or paste it and tap "Check the number". They see the number in a clean form,
what kind of number the format matches, what that shows, and what cannot be known.

**Independent Test**: open the screen, enter `+972 50 123 4567`, and confirm it shows
`050-1234567`, "Israeli mobile number", one observation and two limitations.

**Acceptance Scenarios**:

1. **Given** an Israeli mobile, landline, 07X, 1-800, 1-700, 1-900, `*` service or short
   number, **When** the user checks it, **Then** the kind and its explanation appear.
2. **Given** a number with a foreign country code, **When** checked, **Then** the
   screen says it is not Israeli and names the country when the app knows it.
3. **Given** any recognised number, **Then** the limitations "the number can be faked"
   and "only the format was read, nothing was looked up or sent" are always shown.

### User Story 2 - Be told when the text is not a number (Priority: P1)

An empty field, letters, a link, or digits that fit no known format give a short reason
and no result.

**Acceptance Scenarios**:

1. **Given** an empty field, **When** the user taps the button, **Then** it asks for a
   number.
2. **Given** `050-abc4567`, **Then** the reason is that a number holds digits, a `+`,
   spaces and dashes, and nothing else is shown.

### User Story 3 - Go on from the result (Priority: P2)

From a result the user can check another number, check the message itself, or open the
help screen.

## Edge Cases

- `+972 (0) 50...` and `+9720...` carry an extra 0 after the country code. It is
  dropped and the screen says so.
- `00972...` and bare `972...` get the `+` added, and the screen says so.
- Digits typed on an Arabic keyboard read the same as Latin digits.
- Zero-width and direction marks carried by a copy are ignored.
- The Palestinian territories (+970) are never read as Israel (+972).
- A number is always shown left to right, also in the Hebrew layout.

## Requirements *(mandatory)*

- **R1**: the check recognises exactly the formats named in FR-34 and nothing else.
- **R2**: it never calls a number a scam or safe.
- **R3**: it makes no network request, writes nothing to storage and logs nothing.
- **R4**: Hebrew (default) and English, 200% text size without overflow, a screen
  reader announces the number and the result.

## Success Criteria

- **SC-1**: every format in FR-34 has a unit test, and so does each wrong way to write
  the country code.
- **SC-2**: a source scan fails the build if the feature imports a network, storage or
  telemetry package, or prints.
- **SC-3**: both interface languages have text for every kind, finding and problem.
