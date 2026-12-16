# Contract: HistoryRepository

Domain interface in `lib/domain/history/history_repository.dart`. Screens and the archiver
depend only on this; the file + cipher implementation lives in `lib/data/history/`.

```dart
abstract interface class HistoryRepository {
  /// Loads the history and purges expired reports (FR-013). Safe to call twice.
  Future<void> open({DateTime? now});

  /// All saved reports, newest first.
  List<SavedReport> get reports;

  /// Emits after every change (save, delete, purge).
  Stream<List<SavedReport>> watch();

  /// Saves one report (already masked) and purges expired ones in the same write.
  Future<void> save(SavedReport report, {DateTime? now});

  /// Deletes one report and its findings. Completes in < 2 s (NFR-07).
  Future<void> delete(String id);

  /// Deletes everything and rotates the encryption key (crypto-erase).
  Future<void> deleteAll();
}
```

Guarantees:
- Every write is atomic (temp file + rename).
- No method logs report content.
- A file that can't be decrypted is removed and the history starts empty; `open` returns
  normally and the `historyWasReset` flag is set for the UI to explain.
- `reports` never contains an item older than 30 days after `open` or `save`.

Pure helpers (domain, unit-tested):
- `SavedReport fromRiskReport(RiskReport r, InputKind kind, {required String id})` — applies
  `maskForHistory` to every free-text field and keeps only URL flags.
- `String maskForHistory(String s)` — emails, phones, digit runs, URLs and hostnames.
- `List<SavedReport> purgeExpired(List<SavedReport> r, DateTime now)` — 30-day rule.
- `List<SavedReport> applyFilter(List<SavedReport> r, HistoryFilter f)`.
