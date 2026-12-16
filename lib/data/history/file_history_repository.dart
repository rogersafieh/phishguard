/// The encrypted, app-private history file (Feature 012, research R1, R4).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:phishguard/data/history/history_cipher.dart';
import 'package:phishguard/data/history/key_store.dart';
import 'package:phishguard/domain/history/history_repository.dart';
import 'package:phishguard/domain/history/retention.dart';
import 'package:phishguard/domain/history/saved_report.dart';

/// Stores the history as one encrypted file in an app-private directory.
///
/// Writes are atomic (temporary file + rename). "Delete all" deletes the file
/// and rotates the key, so any old bytes left on flash can't be decrypted.
/// Nothing here logs report content.
class FileHistoryRepository implements HistoryRepository {
  /// Creates a repository storing its file in [directory].
  FileHistoryRepository({
    required Directory directory,
    required this._keyStore,
    DateTime Function()? clock,
  }) : _file = File('${directory.path}/$fileName'),
       _clock = clock ?? DateTime.now;

  /// Name of the history file.
  static const String fileName = 'history.v1.bin';

  final File _file;
  final KeyStore _keyStore;
  final DateTime Function() _clock;
  final HistoryCipher _cipher = HistoryCipher();
  final StreamController<List<SavedReport>> _changes =
      StreamController<List<SavedReport>>.broadcast();

  List<SavedReport> _reports = const <SavedReport>[];
  bool _opened = false;
  bool _wasReset = false;
  Future<void> _queue = Future<void>.value();

  @override
  List<SavedReport> get reports => List.unmodifiable(_reports);

  @override
  bool get historyWasReset => _wasReset;

  @override
  Stream<List<SavedReport>> watch() => _changes.stream;

  @override
  Future<void> open({DateTime? now}) => _serial(() async {
    if (!_opened) {
      _reports = await _load();
      _opened = true;
    }
    final kept = purgeExpired(_reports, now ?? _clock());
    if (kept.length != _reports.length) {
      _reports = kept;
      await _write();
    } else {
      _reports = kept;
    }
    _emit();
  });

  @override
  Future<void> save(SavedReport report, {DateTime? now}) => _serial(() async {
    _reports = purgeExpired(<SavedReport>[
      report,
      ..._reports.where((r) => r.id != report.id),
    ], now ?? _clock());
    await _write();
    _emit();
  });

  @override
  Future<void> delete(String id) => _serial(() async {
    _reports = _reports.where((r) => r.id != id).toList(growable: false);
    await _write();
    _emit();
  });

  @override
  Future<void> deleteAll() => _serial(() async {
    _reports = const <SavedReport>[];
    await _deleteFile();
    await _keyStore.rotate();
    _emit();
  });

  /// Closes the change stream.
  Future<void> dispose() => _changes.close();

  Future<List<SavedReport>> _load() async {
    if (!_file.existsSync()) {
      return const <SavedReport>[];
    }
    final key = await _keyStore.read();
    if (key == null) {
      return await _reset();
    }
    try {
      final plain = await _cipher.decrypt(await _file.readAsBytes(), key);
      final json = jsonDecode(utf8.decode(plain)) as Map<String, Object?>;
      return (json['reports']! as List<Object?>)
          .map((e) => SavedReport.fromJson(e! as Map<String, Object?>))
          .toList(growable: false);
    } on Object {
      // Wrong key, tampering or a corrupt file: start empty rather than
      // crash or show garbage. The reason is never logged with content.
      return await _reset();
    }
  }

  Future<List<SavedReport>> _reset() async {
    _wasReset = true;
    await _deleteFile();
    await _keyStore.rotate();
    return const <SavedReport>[];
  }

  Future<void> _write() async {
    if (_reports.isEmpty) {
      await _deleteFile();
      return;
    }
    final key = await _keyStore.read() ?? await _keyStore.rotate();
    final plain = utf8.encode(
      jsonEncode(<String, Object?>{
        'v': 1,
        'reports': _reports.map((r) => r.toJson()).toList(growable: false),
      }),
    );
    final bytes = await _cipher.encrypt(plain, key);
    final temp = File('${_file.path}.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(_file.path);
  }

  Future<void> _deleteFile() async {
    for (final f in <File>[_file, File('${_file.path}.tmp')]) {
      if (f.existsSync()) {
        await f.delete();
      }
    }
  }

  void _emit() {
    if (!_changes.isClosed) {
      _changes.add(reports);
    }
  }

  // Runs operations one at a time, so two quick saves can't interleave.
  Future<void> _serial(Future<void> Function() action) {
    final next = _queue.then((_) => action());
    _queue = next.catchError((Object _) {});
    return next;
  }
}
