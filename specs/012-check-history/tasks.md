# Tasks: Check history (S04) and history settings (S06)

**Input**: [spec.md](./spec.md), [plan.md](./plan.md), [research.md](./research.md),
[data-model.md](./data-model.md), [contracts/](./contracts/), [quickstart.md](./quickstart.md)

**Responsible student**: Fares Elias.

**Format**: `[ID] [P?] [Story] Description`. `[P]` = can run in parallel (different files).

## Phase 1: Setup

- [ ] T001 Add `cryptography` and `flutter_secure_storage` to pubspec.yaml, pinned to exact versions, each with a comment naming the FR it serves (FR-005, Constitution VI).
- [ ] T002 [P] Add all Hebrew strings for S01 changes, S04, saved report and S06 to lib/l10n/app_he.arb, and the English ones to lib/l10n/app_en.arb (contracts/screens.md).

## Phase 2: Foundational (blocks all stories)

- [ ] T003 [P] Create lib/domain/history/saved_report.dart: `InputKind`, `SavedFinding`, `SavedReport` with JSON helpers (data-model.md).
- [ ] T004 [P] Write unit tests in test/domain/history/history_masking_test.dart: emails, phones, digit runs, `https://…`, `www.…`, bare `paypa1.com`-style hostnames are masked; ordinary Hebrew and English words are not; snippets truncated to 120.
- [ ] T005 Implement `maskForHistory` and `savedReportFromRiskReport` in lib/domain/history/history_masking.dart (research R5); make T004 pass. URL hostnames are dropped, only flags kept.
- [ ] T006 [P] Write unit tests in test/domain/history/retention_test.dart for `purgeExpired` (29 days kept, 31 removed, future-dated kept) and `applyFilter` (levels, date range, both, none).
- [ ] T007 Implement lib/domain/history/retention.dart and lib/domain/history/history_repository.dart (interface + `HistoryFilter`), making T006 pass.
- [ ] T008 [P] Create lib/data/history/key_store.dart: `KeyStore` interface, `SecureKeyStore` (flutter_secure_storage) and `InMemoryKeyStore` for tests.
- [ ] T009 [P] Write tests in test/data/history/file_history_repository_test.dart (temp dir + `InMemoryKeyStore`): save/reload round-trip, newest first, delete one, delete all rotates the key and old file can't be read, corrupt file → empty history + reset flag, purge on open and on save, the file contains no plaintext of a saved reason.
- [ ] T010 Implement lib/data/history/history_cipher.dart (AES-256-GCM, versioned header) and lib/data/history/file_history_repository.dart (atomic writes), making T009 pass.
- [ ] T011 Create lib/features/history/history_settings.dart (`saveHistory`, `historyNoticeSeen` in shared_preferences) and lib/features/history/history_providers.dart (repository, settings, live report list and count providers).
- [ ] T012 Open the repository and purge before the first frame in lib/main.dart, overriding the providers in the `ProviderScope`.

## Phase 3: User Story 1 — reports are kept on this phone (P1)

- [ ] T013 [P] [US1] Write tests in test/features/history/report_archiver_test.dart: a DoneState report is saved once with saving on; nothing saved when saving is off, on failure or on cancel; input kind is pasted / shared / screenshot correctly.
- [ ] T014 [US1] Implement lib/features/history/report_archiver.dart (research R7) and activate it from the app root, making T013 pass.
- [ ] T015 [US1] Edit lib/features/home/home_screen.dart: saved-report count + History button, replace the "results not saved" notice with the saving-state notice, settings icon in the app bar (FR-006).
- [ ] T016 [P] [US1] Create lib/features/history/first_launch_notice.dart and show it on Home until dismissed (FR-003).
- [ ] T017 [P] [US1] Widget tests in test/features/history/home_history_test.dart: count updates, notice shown once, saving-state wording.

## Phase 4: User Story 2 — find and reopen a report offline (P1)

- [ ] T018 [P] [US2] Widget tests in test/features/history/history_screen_test.dart: newest first, level word + icon, filter by level, by date range, clear, empty state, no-match state.
- [ ] T019 [US2] Create lib/features/history/history_screen.dart (S04) and add the `/history` route in lib/app.dart, making T018 pass.
- [ ] T020 [P] [US2] Widget tests in test/features/history/saved_report_screen_test.dart: shows original time and input kind, masked content, no re-analyse action, no tappable link.
- [ ] T021 [US2] Create lib/features/history/saved_report_screen.dart and the `/history/:id` route, making T020 pass.

## Phase 5: User Story 3 — delete one or all (P2)

- [ ] T022 [P] [US3] Add tests to history_screen_test.dart and saved_report_screen_test.dart: delete with cancel keeps it, confirm removes it and updates the count; delete all empties the list.
- [ ] T023 [US3] Add the delete action and confirmation to the History row and the saved report screen, and "Delete all history" to the History menu, making T022 pass.

## Phase 6: User Story 4 — Settings & Privacy (P2)

- [ ] T024 [P] [US4] Widget tests in test/features/history/privacy_settings_screen_test.dart: toggle persists, turning off keeps reports and shows the note, delete all asks to confirm, the explanation is shown.
- [ ] T025 [US4] Create lib/features/history/privacy_settings_screen.dart (S06) with the switch, delete all, explanation and the existing language picker; add the `/settings` route, making T024 pass.

## Phase 7: User Story 5 — expiry (P3)

- [ ] T026 [US5] Confirm with a repository test (fixed clock) that a 31-day-old report is gone after `open` and after `save`; covered by T009, extended here if needed.

## Phase 8: Polish

- [ ] T027 Integration test integration_test/history_flow_test.dart: fake analysis result → report → History lists it → open → delete all in S06 (Constitution VII).
- [ ] T028 Accessibility: semantic labels on all new controls; History, saved report and S06 at 2.0× text scale without overflow (add cases to existing accessibility tests).
- [ ] T029 Run `dart format`, `flutter analyze` (zero warnings) and `flutter test`.
- [ ] T030 Manual checks H1–H12 from quickstart.md on the Android emulator; record results in specs/012-check-history/checklists/validation.md.
- [ ] T031 Update README.md's feature table with the History row.

## Dependencies

Setup → Foundational → US1 → US2 → US3 → US4; US5 is covered by Foundational tests.
Tasks marked [P] within a phase can run in parallel.
