# Implementation Plan: Check history (S04) and history settings (S06)

**Branch**: `012-check-history` | **Date**: 2026-12-16 | **Spec**: [spec.md](./spec.md)

**Responsible student**: Fares Elias.

## Summary

Valid risk reports are saved automatically on the phone when saving is on (default). A
History screen lists them newest first, filters by risk level and date range, opens them
offline and deletes one or all after confirmation. A Settings & Privacy screen turns
saving on or off, deletes all history and explains what leaves the phone. Reports older
than 30 days are purged on app open and on every save.

Technical approach: an **encrypted, app-private history file** (AES-256-GCM) whose key
lives in the Android Keystore through `flutter_secure_storage`. Before saving, every
free-text field is masked (digits, phones, emails, URLs and hostnames) and URL hostnames
are dropped. A Riverpod `HistoryRepository` sits behind a domain interface, so screens and
tests never touch the file. "Delete all" also rotates the key, so old bytes on flash can't
be decrypted (crypto-erase). See [research.md](./research.md).

## Technical Context

**Language/Version**: Dart 3.13 / Flutter stable (unchanged).

**Primary Dependencies**:
- Existing: `flutter_riverpod`, `go_router`, `shared_preferences`, `intl`, `uuid`,
  `crypto`.
- New (R2, R3): `cryptography` (AES-256-GCM, Apache-2.0) and `flutter_secure_storage`
  (Android Keystore-backed key storage, BSD-3-Clause). Both pinned to exact versions at
  implementation time, per the constitution's third-party package rule.

**Storage**: one encrypted file `history.v1.bin` in the app's private support directory
(R1). The `saveHistory` setting and the first-launch notice flag in `shared_preferences`
(R6). Android backup and device transfer are already disabled app-wide
(`AndroidManifest.xml` `allowBackup="false"` + `data_extraction_rules.xml`).

**Testing**:
- Unit: masking (`history_masking_test`), retention (`retention_test`), the repository
  with an in-memory key store and temp directory (`history_repository_test`), including
  key rotation and corrupt-file recovery.
- Widget: History (list, filters, empty, no-match, delete confirm), saved report view,
  Settings & Privacy (toggle, delete all), Home count.
- Integration: S02 → S03 → S04 with a fake analysis result, and S06 delete-all
  (Constitution VII).

**Target Platform**: Android 10+ (API 29+), as the rest of the MVP. iOS out of scope.

**Project Type**: Mobile app (Flutter), layered presentation / state / domain / data.

**Performance Goals**: History with 100 reports opens in < 2 s (SC-003, NFR-03). Deleting
a report completes in < 2 s (NFR-07). Expected: a few ms to decrypt ~100 reports.

**Constraints**: no network, no new permission, no source text or picture persisted, no
hostnames or full URLs in the stored record (constitution "Logging" bullet), no active
links (NFR-13), Hebrew first, 200% font.

**Scale/Scope**: about 3 screens (History, saved report, Settings & Privacy), a first-launch
notice, a Home count, 1 repository, 2 new packages. Retention caps volume at 30 days.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-checked after Phase 1 design.*

| Principle | Check | Status |
|-----------|-------|--------|
| I. PRD compliance & traceability | Spec header lists FR-01, FR-13–FR-15, FR-17, US-04, S04, S06, NFR-03, NFR-07, NFR-13. No new FR. | ✅ |
| II. Privacy first | Saving is local and user-controlled; off-switch and delete-all in S06; turning saving off never deletes silently. No new network call. | ✅ |
| III. Security | No keys in the repo; the encryption key is generated on the phone and kept in the Keystore. Saved text is never treated as instructions or rendered as links. | ✅ |
| IV. No false certainty | Saved reports keep their limitations and show they are past results with their original time. | ✅ |
| V. Hebrew first, accessibility | All strings in `app_he.arb` first, English in `app_en.arb`; risk level in words + icon; 200% font and labels tested. | ✅ |
| VI. Data minimisation, local-only retention | Encrypted, app-private, excluded from backup, 30-day purge on open and on save, masked evidence, no source text or picture, delete within 2 s and not recoverable. **Deviation**: an encrypted file instead of encrypted SQLite (see Complexity Tracking). | ✅ with one justified deviation |
| VII. Engineering quality | Masking and retention unit-tested; S04/S06 widget tests; S02→S03→S04 and S06 integration tests. `flutter analyze` clean. | ✅ |
| VIII. MVP scope | Builds S04 and the S06 history controls, which are MVP. No search (FR-20), statistics or chat, not even inactive buttons. | ✅ |
| IX. Incremental, verified | Delivered in story order (P1 save → P1 view → P2 delete → P2 settings → P3 expiry), each independently testable. | ✅ |
| Third-party packages | Two packages, each mapped to FR-005 / Constitution VI, pinned, permissive licences. | ✅ |
| Logging | No report content, hostnames or URLs in logs; errors reported by code only. | ✅ |

**Result**: PASS, with one deviation recorded below.

## Project Structure

### Documentation (this feature)

```text
specs/012-check-history/
├── spec.md
├── plan.md              # this file
├── research.md          # R1–R8
├── data-model.md        # SavedReport, SavedFinding, HistorySettings
├── quickstart.md        # setup + manual checks H1–H12
├── contracts/
│   ├── history-repository.md
│   └── screens.md
├── checklists/requirements.md
└── tasks.md             # /speckit-tasks
```

### Source Code (repository root)

```text
lib/
├── domain/history/
│   ├── saved_report.dart          # SavedReport, SavedFinding, InputKind
│   ├── history_masking.dart       # mask free text, drop hostnames (pure)
│   ├── retention.dart             # 30-day rule (pure)
│   └── history_repository.dart    # interface + HistoryFilter
├── data/history/
│   ├── history_codec.dart         # JSON <-> SavedReport
│   ├── history_cipher.dart        # AES-256-GCM, key from KeyStore
│   ├── key_store.dart             # interface + secure-storage implementation
│   └── file_history_repository.dart
└── features/history/
    ├── history_providers.dart     # repository, settings, archiver, count
    ├── history_settings.dart      # saveHistory + first-launch flag (prefs)
    ├── report_archiver.dart       # saves DoneState reports when saving is on
    ├── history_screen.dart        # S04
    ├── saved_report_screen.dart   # S04 → saved report
    ├── privacy_settings_screen.dart # S06
    └── first_launch_notice.dart
test/
├── domain/history/  (masking, retention)
├── data/history/    (repository, cipher with fake key store)
└── features/history/ (widget tests)
integration_test/history_flow_test.dart
```

Edits to existing files: `lib/app.dart` (routes `/history`, `/history/:id`,
`/settings`), `lib/features/home/home_screen.dart` (count, History and Settings entries,
replaces the "results not saved" notice), `lib/main.dart` (open the repository and purge
before the first frame), `lib/l10n/app_he.arb` + `app_en.arb`, `pubspec.yaml`.

**Structure Decision**: follows the existing layering (`domain/`, `data/`, `features/`)
so history logic is testable without Flutter widgets or the Keystore.

## Complexity Tracking

| Deviation | Why Needed | Simpler Alternative Rejected Because |
|-----------|------------|-------------------------------------|
| Constitution's Platform constraints name "Encrypted SQLite (or equivalent)"; this plan uses an encrypted file (the "equivalent"). | Volume is small (30-day retention, typically tens of reports, tested at 100), queries are simple (filter by level and date), and one AES-GCM file gives encryption, atomic writes and crypto-erase with one pure-Dart package. | SQLCipher (`sqflite_sqlcipher`) adds a native library of several MB per ABI and a native build step for no query we need. Plain SQLite breaks the encryption rule. |
