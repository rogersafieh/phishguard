# Feature Specification: Scam quiz (S08)

**Feature Branch**: `013-scam-quiz`
**Created**: 2026-12-23
**Owner**: Fares Elias
**Status**: Ready for review
**Covers**: FR-31 (PRD Amendment 009), US-10, screen S08 (quiz, reached from S01),
NFR-08 and NFR-09 (accessibility), NFR-13 and NFR-14 (no active links, bidi isolation).
**Constitution**: v2.8.0 — Principles I, II, IV, V, VII, VIII.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Practise on example messages (Priority: P1)

A user opens "Scam quiz" from Home. They see an example message and two choices,
"Scam" and "Legitimate". After choosing, they see at once whether they were right, a
short explanation and the signs they could have spotted. "Next" moves to the next
message.

**Independent Test**: open the quiz, answer the first question both ways in two runs,
and confirm the feedback says right or wrong correctly and shows the explanation.

**Acceptance Scenarios**:

1. **Given** the quiz is open, **When** it starts, **Then** it shows question 1 of N,
   the example message as plain text, and the two answer buttons.
2. **Given** a question, **When** the user answers, **Then** the buttons are replaced
   by feedback: right or wrong (word and icon), whether the message was a scam, the
   explanation and the signs, and a "Next" button.
3. **Given** feedback is shown, **When** the user taps "Next", **Then** the next
   question appears.

### User Story 2 - See the score and try again (Priority: P2)

After the last question the user sees how many they got right out of N, a line that
matches the score, and a reminder that the quiz cannot cover every scam. "Try again"
restarts from question 1; "Back to home" leaves.

**Acceptance Scenarios**:

1. **Given** the last feedback, **When** the user taps "See my score", **Then** the
   score screen shows "X of N" and the matching line.
2. **Given** the score screen, **When** the user taps "Try again", **Then** the quiz
   restarts with no answers.
3. **Given** the user leaves and comes back, **Then** the quiz starts fresh: nothing
   was stored.

### Edge Cases

- The example messages contain addresses: they are invented, plain text and isolated
  left to right, never links.
- A Hebrew example in the English interface keeps its own direction, and the
  reverse.
- 200% text: the message, buttons and feedback scroll; nothing is cut off.

## Requirements *(mandatory)*

- **FR-001**: Home MUST offer an entry to the quiz.
- **FR-002**: The quiz MUST contain at least 8 invented example messages, with both
  scams and legitimate messages, each in Hebrew and English.
- **FR-003**: For each question the user MUST choose "Scam" or "Legitimate"; the
  answer is final for that question.
- **FR-004**: After an answer the app MUST show right or wrong in words and with an
  icon (never colour alone), the correct answer, an explanation and the signs.
- **FR-005**: Feedback MUST NOT state or imply that a message without those signs is
  safe (Constitution IV). Legitimate examples still remind the user to verify through
  an official channel when in doubt.
- **FR-006**: The end screen MUST show the score as "X of N", a line matching the
  score band, and "Try again" and "Back to home".
- **FR-007**: The quiz MUST work offline and MUST NOT store answers or scores.
- **FR-008**: No address in an example may be a link; addresses are bidi-isolated.
- **FR-009**: Hebrew first (right to left) with English, 200% text, labelled
  controls, 48 dp tap targets.

### Key Entities

- **Quiz question**: id, the example message (Hebrew and English), whether it is a
  scam, an explanation and a list of signs (Hebrew and English).
- **Quiz progress** (memory only): the current question and the answers so far.

## Success Criteria *(mandatory)*

- **SC-001**: A user can finish the whole quiz in under 3 minutes.
- **SC-002**: Every question gives feedback that matches its answer key, in both
  languages (automated test over the whole bank).
- **SC-003**: After leaving the quiz, nothing about it remains on the phone.
- **SC-004**: The quiz screens pass the accessibility guideline tests in both
  languages.

## Assumptions

- The example messages are written for this project and are not real messages.
- Questions are shown in a fixed order, so the score is comparable between tries.
