# Tasks: Scam quiz (S08)

**Input**: spec.md, plan.md in this folder.

Skipped steps (Constitution, Spec-driven flow): `/speckit-clarify` was not needed (no
open questions in the spec); `/speckit-analyze` was replaced by a manual cross-check of
spec, plan and tasks before implementation.

## Phase 1: Governance

- [X] T001 PRD Amendment 009 in `docs/PRD_AMENDMENT_009_learn_and_help.md`
- [X] T002 Constitution v2.8.0: FR-31 to FR-33 in Principle VIII

## Phase 2: Domain

- [X] T003 `lib/domain/learn/localized_text.dart`
- [X] T004 `lib/domain/quiz/quiz_question.dart` and `lib/domain/quiz/quiz_bank.dart`
  (10 questions, Hebrew and English)
- [X] T005 [P] `test/domain/quiz/quiz_bank_test.dart`: both answers present, every
  text non-empty in both languages, unique ids, invented hosts only

## Phase 3: User Story 1 and 2

- [X] T006 `lib/features/quiz/quiz_controller.dart`
- [X] T007 [P] `test/features/quiz/quiz_controller_test.dart`
- [X] T008 `lib/features/quiz/quiz_screen.dart`
- [X] T009 Interface strings in `lib/l10n/app_he.arb` and `lib/l10n/app_en.arb`
- [X] T010 Route `/quiz` in `lib/app.dart`; Home entry in `lib/features/home/home_screen.dart`
- [X] T011 `test/widget/quiz/quiz_screen_test.dart`: question, feedback, next, score,
  try again, English layout, accessibility guidelines

## Phase 4: Polish

- [X] T012 README feature table
- [X] T013 `flutter analyze` and `flutter test` green; manual run on the emulator
