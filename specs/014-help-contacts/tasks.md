# Tasks: Help and emergency contacts (S09)

Skipped steps (Constitution, Spec-driven flow): `/speckit-clarify` was not needed;
`/speckit-analyze` was replaced by a manual cross-check of spec, plan and tasks.

- [X] T001 `lib/domain/help/help_content.dart` (steps, 100 and 119)
- [X] T002 `lib/domain/help/trusted_contact.dart` (name and phone validation)
- [X] T003 [P] `test/unit/help/trusted_contact_test.dart`
- [X] T004 `lib/data/help/dialer.dart` and the `phishguard/dialer` channel in
  `android/app/src/main/kotlin/com/example/phishguard/MainActivity.kt`
- [X] T005 `lib/data/help/trusted_contact_store.dart`, override in `lib/main.dart`
- [X] T006 [P] `test/unit/help/trusted_contact_store_test.dart`
- [X] T007 `lib/features/help/help_providers.dart`, `lib/features/help/help_screen.dart`
- [X] T008 Interface strings in `lib/l10n/app_he.arb` and `lib/l10n/app_en.arb`
- [X] T009 Route `/help` in `lib/app.dart`; Home entry
- [X] T010 `test/widget/help/help_screen_test.dart`: steps, dial, dial failure, add,
  invalid number, delete, English, accessibility
- [X] T011 README feature table; `flutter analyze` and `flutter test` green; emulator run
