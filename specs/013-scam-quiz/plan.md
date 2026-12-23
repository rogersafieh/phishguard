# Implementation Plan: Scam quiz (S08)

**Branch**: `013-scam-quiz` | **Date**: 2026-12-23 | **Spec**: [spec.md](spec.md)

## Summary

A self-contained, offline quiz. The question bank is a constant Dart list in the
domain layer; a Riverpod `Notifier` holds progress in memory; one screen renders the
question, the feedback and the score.

## Technical Context

- **Language/Version**: Dart 3, Flutter (Android).
- **Dependencies**: none new (flutter_riverpod, go_router, intl already present).
- **Storage**: none.
- **Testing**: flutter_test unit and widget tests.

## Constitution Check

| Principle | Status |
|---|---|
| I. PRD traceability | FR-31 via PRD Amendment 009 |
| II. Privacy first | No input from the user's messages, no network, nothing stored |
| IV. No false certainty | Feedback describes signs; legitimate answers still say to verify (FR-005) |
| V. Hebrew first, accessible | Hebrew default, English via FR-29, guideline tests |
| VII. Tests | Unit tests for the bank and controller, widget tests for the flow |
| VIII. Scope | Added to VIII by constitution v2.8.0 |

## Design

- `lib/domain/learn/localized_text.dart`: a small `LocalizedText(he, en)` value with
  `of(languageCode)`, shared by 013, 014 and 015.
- `lib/domain/quiz/quiz_question.dart` and `quiz_bank.dart`: the questions.
- `lib/features/quiz/quiz_controller.dart`: `QuizState` (index, answers) and
  `QuizController` (`answer`, `next`, `restart`), auto-disposed so leaving resets it.
- `lib/features/quiz/quiz_screen.dart`: S08.
- Route `/quiz` in `lib/app.dart`; Home entry in a new "Learn and get help" section.
- Interface strings in `app_he.arb` / `app_en.arb`. Question content lives in the
  Dart bank in both languages, because it is data, not interface text.

## Complexity Tracking

None.
