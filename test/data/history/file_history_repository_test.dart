import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/data/history/file_history_repository.dart';
import 'package:phishguard/data/history/key_store.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';
import 'package:phishguard/domain/history/saved_report.dart';

SavedReport report(String id, DateTime at) => SavedReport(
  id: id,
  checkedAt: at,
  inputKind: InputKind.pasted,
  riskLevel: RiskLevel.medium,
  reasons: const <SavedFinding>[
    SavedFinding(category: 'urgency', text: 'distinctive-reason-words'),
  ],
  recommendedActions: const <String>['Verify in the official app'],
  limitations: const <String>[],
  linkSignals: const <String>[],
  modelVersion: 'm',
  policyVersion: 'p',
);

void main() {
  late Directory dir;
  late InMemoryKeyStore keys;
  final now = DateTime(2026, 12, 16, 12);

  FileHistoryRepository repo() =>
      FileHistoryRepository(directory: dir, keyStore: keys, clock: () => now);
  File file() => File('${dir.path}/${FileHistoryRepository.fileName}');

  setUp(() {
    dir = Directory.systemTemp.createTempSync('history_test');
    keys = InMemoryKeyStore();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('saves and reloads, newest first', () async {
    final a = repo();
    await a.open();
    await a.save(report('old', now.subtract(const Duration(days: 2))));
    await a.save(report('new', now.subtract(const Duration(hours: 1))));

    final b = repo();
    await b.open();
    expect(b.reports.map((r) => r.id), <String>['new', 'old']);
  });

  test('the file holds no plaintext', () async {
    final a = repo();
    await a.open();
    await a.save(report('x', now));
    final raw = latin1.decode(file().readAsBytesSync());
    expect(raw, isNot(contains('distinctive-reason-words')));
    expect(raw, isNot(contains('urgency')));
  });

  test('delete removes one report and persists', () async {
    final a = repo();
    await a.open();
    await a.save(report('keep', now));
    await a.save(report('drop', now));
    await a.delete('drop');

    final b = repo();
    await b.open();
    expect(b.reports.map((r) => r.id), <String>['keep']);
  });

  test('delete all removes the file and rotates the key', () async {
    final a = repo();
    await a.open();
    await a.save(report('x', now));
    final oldBytes = file().readAsBytesSync();
    final oldKey = await keys.read();

    await a.deleteAll();
    expect(a.reports, isEmpty);
    expect(file().existsSync(), isFalse);
    expect(await keys.read(), isNot(equals(oldKey)));

    // Old bytes put back on disk can't be read with the new key.
    file().writeAsBytesSync(oldBytes);
    final b = repo();
    await b.open();
    expect(b.reports, isEmpty);
    expect(b.historyWasReset, isTrue);
  });

  test('a corrupt file starts an empty history', () async {
    file().writeAsBytesSync(<int>[1, 2, 3, 4, 5]);
    final a = repo();
    await a.open();
    expect(a.reports, isEmpty);
    expect(a.historyWasReset, isTrue);
    expect(file().existsSync(), isFalse);
  });

  test('purges reports older than 30 days on open and on save', () async {
    final a = repo();
    await a.open();
    await a.save(
      report('old', now.subtract(const Duration(days: 20))),
      now: now,
    );

    // Eleven days later the report is 31 days old.
    final later = now.add(const Duration(days: 11));
    final b = repo();
    await b.open(now: later);
    expect(b.reports, isEmpty);

    final c = repo();
    await c.open(now: now);
    await c.save(
      report('stale', now.subtract(const Duration(days: 40))),
      now: now,
    );
    expect(c.reports, isEmpty);
  });

  test('watch emits after changes', () async {
    final a = repo();
    await a.open();
    final next = a.watch().first;
    await a.save(report('x', now));
    expect((await next).single.id, 'x');
  });
}
