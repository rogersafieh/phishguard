# Tasks: Scam types guide (S10)

Skipped steps (Constitution, Spec-driven flow): `/speckit-clarify` was not needed;
`/speckit-analyze` was replaced by a manual cross-check of spec, plan and tasks.

- [X] T001 `lib/domain/guide/scam_type.dart` and `lib/domain/guide/scam_types.dart`
  (six types, Hebrew and English)
- [X] T002 [P] `test/unit/guide/scam_types_test.dart`: complete, unique, reserved hosts,
  no "safe" wording
- [X] T003 `lib/features/guide/scam_guide_screen.dart` and
  `lib/features/guide/scam_type_screen.dart`
- [X] T004 Interface strings in `lib/l10n/app_he.arb` and `lib/l10n/app_en.arb`
- [X] T005 Routes `/guide` and `/guide/:id` in `lib/app.dart`; Home entry
- [X] T006 `test/widget/guide/scam_guide_test.dart`: list, detail, links to quiz and
  help, unknown id, English, accessibility
- [X] T007 README feature table; `flutter analyze` and `flutter test` green; emulator run
